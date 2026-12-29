import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../nucleo/api.dart';
import '../../nucleo/formatos.dart';
import '../../nucleo/sesion.dart';

/// Nombre corto del documento, como lo usa el diseño.
String nombreDocumento(String nombre) => switch (nombre.trim().toLowerCase()) {
  'comprobante de crédito fiscal' => 'Crédito fiscal',
  'nota de debito' => 'Nota de débito',
  _ => nombre.trim(),
};

String nombreCliente(dynamic nombre) => aTexto(nombre).isEmpty ? 'Sin cliente' : aTexto(nombre);

/// Una fila del listado.
class FilaFactura {
  FilaFactura.deJson(Map<String, dynamic> j)
    : id = aEntero(j['id_factura']),
      numero = aTexto(j['numero_factura']),
      tipo = nombreDocumento(aTexto(j['Bloque']?['Tipo']?['nombre'])),
      cliente = nombreCliente(j['cliente']),
      fecha = aFecha(j['fecha_creacion']),
      total = aNumero(j['total']),
      anulada = j['estado'] == 'ANULADA';

  final int id;
  final String numero;
  final String tipo;
  final String cliente;
  final DateTime? fecha;
  final double total;
  final bool anulada;
}

/// Totales del rango. No dependen de la búsqueda ni del estado.
class ResumenFacturas {
  ResumenFacturas.deJson(Map<String, dynamic> j)
    : total = ParteResumen(j, 'facturado', ''),
      consumidorFinal = ParteResumen(j, 'consumidor_final', '_consumidor_final'),
      creditoFiscal = ParteResumen(j, 'credito_fiscal', '_credito_fiscal'),
      otras = ParteResumen(j, 'otras_ventas', '_otras_ventas'),
      anuladas = ParteResumen(j, 'anuladas', '_anuladas');

  final ParteResumen total;
  final ParteResumen consumidorFinal;
  final ParteResumen creditoFiscal;
  final ParteResumen otras;
  final ParteResumen anuladas;
}

class ParteResumen {
  ParteResumen(Map<String, dynamic> j, String monto, String cantidad)
    : monto = aNumero(j['total_$monto']),
      cantidad = aEntero(j['total_facturas$cantidad']);

  final double monto;
  final int cantidad;
}

class ListaFacturas {
  const ListaFacturas(this.filas, this.resumen, this.registros, {this.pagina = 1, this.falloAlContinuar});

  final List<FilaFactura> filas;
  final ResumenFacturas resumen;
  final int registros;
  final int pagina;

  /// Error al pedir la página siguiente; lo ya cargado se conserva.
  final Object? falloAlContinuar;

  bool get hayMas => filas.length < registros;
}

@immutable
class FiltroFacturas {
  const FiltroFacturas({required this.desde, required this.hasta, this.sucursal, this.estado = '', this.busqueda = ''});

  final DateTime desde;
  final DateTime hasta;

  /// `null` = todas.
  final (int, String)? sucursal;

  /// Vacío, `ACTIVO` o `ANULADA`.
  final String estado;
  final String busqueda;

  FiltroFacturas buscando(String texto) =>
      FiltroFacturas(desde: desde, hasta: hasta, sucursal: sucursal, estado: estado, busqueda: texto);

  bool get esDeHoy => desde == hoy() && hasta == hoy();
}

final filtroFacturasProvider = NotifierProvider.autoDispose<ControlFiltro, FiltroFacturas>(ControlFiltro.new);

class ControlFiltro extends Notifier<FiltroFacturas> {
  @override
  FiltroFacturas build() => FiltroFacturas(desde: hoy(), hasta: hoy());

  void aplicar(FiltroFacturas filtro) => state = filtro;
}

final facturasProvider = AsyncNotifierProvider.autoDispose<ControlFacturas, ListaFacturas>(ControlFacturas.new);

class ControlFacturas extends AsyncNotifier<ListaFacturas> {
  static const _porPagina = 20;
  bool _continuando = false;

  @override
  Future<ListaFacturas> build() {
    ref.watch(cambiosProvider);
    return _pedir(ref.watch(filtroFacturasProvider), 1);
  }

  Future<ListaFacturas> _pedir(FiltroFacturas f, int pagina) async {
    final datos = await ref
        .read(apiProvider)
        .get(
          '/facturacion/factura/obtener_listado_facturas',
          consulta: {
            'desde': fechaIso(f.desde),
            'hasta': fechaIso(f.hasta),
            'sucursal': f.sucursal?.$1 ?? 0,
            'page': pagina,
            'limit': _porPagina,
            'search': f.busqueda,
            'estado': f.estado,
          },
        );
    return ListaFacturas(
      [for (final j in datos['data'] as List) FilaFactura.deJson(j)],
      ResumenFacturas.deJson(datos['contadores']),
      aEntero(datos['pagination']['totalRecords']),
      pagina: pagina,
    );
  }

  /// Pide la página siguiente al llegar al final de la lista.
  Future<void> continuar() async {
    final actual = state.value;
    if (_continuando || state.isLoading || actual == null || !actual.hayMas) return;
    _continuando = true;
    ListaFacturas nueva;
    try {
      final pagina = await _pedir(ref.read(filtroFacturasProvider), actual.pagina + 1);
      final vistas = {for (final f in actual.filas) f.id};
      nueva = ListaFacturas(
        // Si entró una factura nueva, las páginas se corren y puede repetirse alguna.
        [...actual.filas, ...pagina.filas.where((f) => !vistas.contains(f.id))],
        pagina.resumen,
        pagina.filas.isEmpty ? actual.filas.length : pagina.registros,
        pagina: pagina.pagina,
      );
    } on Object catch (e) {
      nueva = ListaFacturas(actual.filas, actual.resumen, actual.registros, pagina: actual.pagina, falloAlContinuar: e);
    }
    _continuando = false;
    // Si mientras tanto cambió el filtro, este resultado ya no sirve.
    if (ref.mounted && identical(state.value, actual) && !state.isLoading) state = AsyncData(nueva);
  }
}

final sucursalesProvider = FutureProvider.autoDispose<List<(int, String)>>((ref) async {
  final datos = await ref.read(apiProvider).get('/facturacion/sucursales');
  return [for (final s in datos['registros'] as List) (aEntero(s['id_sucursal']), aTexto(s['nombre']))];
});

class LineaFactura {
  LineaFactura.deJson(Map<String, dynamic> j)
    : nombre = aTexto(j['nombre']),
      codigo = aTexto(j['codigo']),
      nota = aTexto(j['nota']),
      cantidad = aNumero(j['cantidad']),
      precio = aNumero(j['precio_unitario']),
      descuento = aNumero(j['descuento']),
      total = aNumero(j['total']);

  final String nombre;
  final String codigo;
  final String nota;
  final double cantidad;
  final double precio;
  final double descuento;
  final double total;
}

/// Una factura completa.
class Factura {
  Factura.deJson(Map<String, dynamic> j)
    : id = aEntero(j['id_factura']),
      numero = aTexto(j['numero_factura']),
      tipo = nombreDocumento(aTexto(j['Bloque']?['Tipo']?['nombre'])),
      ivaIncluido = j['Bloque']?['Tipo']?['codigo'] == '01',
      fecha = aFecha(j['fecha_creacion']),
      cliente = nombreCliente(j['cliente']),
      nit = aTexto(j['nit']).isNotEmpty ? aTexto(j['nit']) : aTexto(j['Cliente']?['dui']),
      nrc = aTexto(j['no_registro']),
      correo = aTexto(j['Cliente']?['correo']),
      correosExtras = aTexto(
        j['Cliente']?['correos_extras'],
      ).split(RegExp(r'[;,\s]+')).where((c) => c.isNotEmpty).toList(),
      anulada = j['estado'] == 'ANULADA',
      pagada = j['estado_pago'] == 'PAGADO',
      subtotal = aNumero(j['subtotal']),
      descuento = aNumero(j['descuento']),
      iva = aNumero(j['iva']),
      retencion = aNumero(j['iva_retenido']),
      percepcion = aNumero(j['iva_percivido']),
      renta = aNumero(j['renta_retenido']),
      total = aNumero(j['total']),
      diasCredito = aEntero(j['dias_credito']),
      pagos = {
        for (final (campo, nombre) in const [
          ('efectivo', 'Efectivo'),
          ('tarjeta', 'Tarjeta'),
          ('cheque', 'Cheque'),
          ('transferencia', 'Transferencia'),
          ('credito', 'Crédito'),
        ])
          if (aNumero(j[campo]) > 0) nombre: aNumero(j[campo]),
      },
      lineas = [for (final l in j['FacturasDetalle'] as List? ?? const []) LineaFactura.deJson(l)],
      dte = _json(j['dte_json']),
      sello = aTexto(_json(j['response_dte_json'])?['selloRecibido']);

  static Map<String, dynamic>? _json(dynamic v) {
    if (v is! String || v.isEmpty) return null;
    try {
      return jsonDecode(v) as Map<String, dynamic>?;
    } on Object {
      return null;
    }
  }

  final int id;
  final String numero;
  final String tipo;

  /// En Factura los precios ya llevan IVA; en Crédito fiscal se suma aparte.
  final bool ivaIncluido;
  final DateTime? fecha;
  final String cliente;
  final String nit;
  final String nrc;
  final String correo;
  final List<String> correosExtras;
  final bool anulada;
  final bool pagada;
  final double subtotal;
  final double descuento;
  final double iva;
  final double retencion;
  final double percepcion;
  final double renta;
  final double total;
  final int diasCredito;
  final Map<String, double> pagos;
  final List<LineaFactura> lineas;

  /// Documento enviado a Hacienda; `null` en empresas sin facturación electrónica.
  final Map<String, dynamic>? dte;
  final String sello;

  bool get esElectronica => dte != null && sello.isNotEmpty;
  String get numeroControl => aTexto(dte?['identificacion']?['numeroControl']);
  String get codigoGeneracion => aTexto(dte?['identificacion']?['codigoGeneracion']);

  /// Nombre de los archivos que se comparten.
  String get nombreArchivo => codigoGeneracion.isEmpty ? 'factura-$numero' : codigoGeneracion;
}

final facturaProvider = FutureProvider.autoDispose.family<Factura, int>((ref, id) async {
  ref.watch(cambiosProvider);
  final datos = await ref.read(apiProvider).get('/facturacion/factura/$id');
  return Factura.deJson(datos);
});

final tiposInvalidacionProvider = FutureProvider.autoDispose<List<(int, String)>>((ref) async {
  final datos = await ref.read(apiProvider).get('/facturacion/factura/tipos-invalidacion') as List;
  return [for (final t in datos) (aEntero(t['id_tipo_invalidacion']), aTexto(t['nombre']))];
});

final servicioFacturasProvider = Provider<ServicioFacturas>((ref) => ServicioFacturas(ref.read(apiProvider)));

class ServicioFacturas {
  const ServicioFacturas(this._api);

  final Api _api;

  Future<Uint8List> pdf(int id) => _pdf('/pdf-dte/generate-pdf/$id');
  Future<Uint8List> pdfInvalidacion(int id) => _pdf('/pdf-dte/generate-pdf-invalidacion/$id');

  Future<Uint8List> _pdf(String ruta) async => base64Decode(await _api.get(ruta, espera: Api.esperaHacienda) as String);

  /// DTE firmado y con sello.
  Future<Uint8List> json(int id) async =>
      utf8.encode(const JsonEncoder.withIndent('  ').convert(await _api.get('/pdf-dte/generate-json/$id')));

  /// `false` si el cliente no tiene un correo válido: el servidor responde bien, pero sin datos.
  Future<bool> reenviarCorreo(int id) async =>
      await _api.get('/facturacion/factura/resend_email/$id', espera: Api.esperaHacienda) != null;

  /// Devuelve las observaciones de Hacienda, o vacío si quedó anulada.
  Future<String> anular(int id, {required int tipo, required String motivo}) async => sinHtml(
    aTexto(
      await _api.delete(
        '/facturacion/factura/anular_factura/$id',
        consulta: {'tipeInvalidation': tipo, 'motiveInvalidation': motivo},
        espera: Api.esperaHacienda,
      ),
    ),
  );
}
