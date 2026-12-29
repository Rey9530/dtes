import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../nucleo/api.dart';
import '../../nucleo/formatos.dart';
import '../../nucleo/paginas.dart';
import '../../nucleo/sesion.dart';
import '../facturas/datos_facturas.dart';
import '../vender/venta.dart' show MetodoPago;

class Abono {
  Abono.deJson(Map<String, dynamic> j)
    : id = aEntero(j['id_abono']),
      fecha = aFecha(j['fecha_abono']),
      monto = aNumero(j['monto_abono']),
      metodo = aTexto(j['Metodo']?['nombre']),
      comprobante = aTexto(j['referencia_pago']),
      nota = aTexto(j['comentario']),
      usuario = '${aTexto(j['Usuarios']?['nombres'])} ${aTexto(j['Usuarios']?['apellidos'])}'.trim();

  final int id;
  final DateTime? fecha;
  final double monto;
  final String metodo;
  final String comprobante;
  final String nota;
  final String usuario;
}

/// Factura a crédito con saldo.
class CuentaPorCobrar {
  CuentaPorCobrar.deJson(Map<String, dynamic> j)
    : id = aEntero(j['id_factura']),
      idCliente = aEntero(j['id_cliente']),
      cliente = nombreCliente(j['cliente']),
      tipo = nombreDocumento(aTexto(j['Bloque']?['Tipo']?['nombre'])),
      numero = aTexto(j['numero_factura']),
      emision = aFecha(j['fecha_creacion']),
      vence = aFecha(j['fecha_de_pago']),
      total = aNumero(j['total']),
      control = aTexto(j['numero_control']),
      codigo = aTexto(j['codigo_generacion']),
      sello = aTexto(j['sello_recibido']),
      // Los más recientes primero.
      abonos = [
        for (final a in (j['AbonoCpc'] as List? ?? const []).reversed)
          if (a['estado'] != 'INACTIVO') Abono.deJson(a),
      ];

  final int id;
  final int idCliente;
  final String cliente;
  final String tipo;
  final String numero;
  final DateTime? emision;
  final DateTime? vence;
  final double total;
  final String control;
  final String codigo;
  final String sello;
  final List<Abono> abonos;

  double get abonado => _centavos(abonos.fold(0, (s, a) => s + a.monto));
  double get saldo => _centavos(total - abonado);

  static double _centavos(double v) => (v * 100).round() / 100;

  /// Días de calendario que faltan; negativo si ya venció.
  int? get diasParaVencer {
    final v = vence, h = hoy();
    if (v == null) return null;
    return DateTime.utc(v.year, v.month, v.day).difference(DateTime.utc(h.year, h.month, h.day)).inDays;
  }
}

/// Texto y código que entiende el servidor.
enum OrdenCobros {
  emision('fecha', 'Fecha de emisión'),
  cliente('cliente', 'Cliente'),
  control('numero_control', 'Número de control');

  const OrdenCobros(this.codigo, this.nombre);

  final String codigo;
  final String nombre;
}

@immutable
class FiltroCobros {
  const FiltroCobros({this.cliente, this.sucursal, this.orden = OrdenCobros.emision, this.ascendente = true});

  final (int, String)? cliente;

  /// `null` = todas.
  final (int, String)? sucursal;
  final OrdenCobros orden;
  final bool ascendente;

  FiltroCobros deCliente((int, String)? c) =>
      FiltroCobros(cliente: c, sucursal: sucursal, orden: orden, ascendente: ascendente);

  /// Oculta cuentas; el orden no cuenta.
  bool get limita => cliente != null || sucursal != null;

  String get descripcion => switch (orden) {
    OrdenCobros.emision => ascendente ? 'Más antiguas primero' : 'Más recientes primero',
    OrdenCobros.cliente => ascendente ? 'Cliente, de la A a la Z' : 'Cliente, de la Z a la A',
    OrdenCobros.control => ascendente ? 'N.º de control ascendente' : 'N.º de control descendente',
  };
}

final filtroCobrosProvider = NotifierProvider.autoDispose<ControlFiltroCobros, FiltroCobros>(ControlFiltroCobros.new);

class ControlFiltroCobros extends Notifier<FiltroCobros> {
  @override
  FiltroCobros build() => const FiltroCobros();

  void aplicar(FiltroCobros filtro) => state = filtro;
}

/// El resumen es el saldo de todo el filtro, no solo de lo cargado.
typedef ListaCobros = Paginas<CuentaPorCobrar, double>;

final cobrosProvider = AsyncNotifierProvider.autoDispose<ControlCobros, ListaCobros>(ControlCobros.new);

class ControlCobros extends ControlPaginas<CuentaPorCobrar, double> {
  @override
  Future<ListaCobros> build() {
    ref
      ..watch(cambiosProvider)
      ..watch(filtroCobrosProvider);
    return primera();
  }

  @override
  int idDe(CuentaPorCobrar fila) => fila.id;

  @override
  Future<(List<CuentaPorCobrar>, int, double)> pedir(int pagina) {
    final f = ref.read(filtroCobrosProvider);
    return ref
        .read(servicioCobrosProvider)
        .listar(
          cliente: f.cliente?.$1 ?? 0,
          sucursal: f.sucursal?.$1 ?? 0,
          orden: f.orden,
          ascendente: f.ascendente,
          pagina: pagina,
          limite: ControlPaginas.porPagina,
        );
  }
}

/// Una cuenta con sus abonos al día; `null` si ya no tiene saldo.
final cuentaProvider = FutureProvider.autoDispose.family<CuentaPorCobrar?, ({int id, int cliente})>((ref, c) async {
  ref.watch(cambiosProvider);
  final servicio = ref.read(servicioCobrosProvider);
  // El servidor no permite pedir una sola: se busca entre las del cliente.
  const limite = 200;
  for (var pagina = 1; ; pagina++) {
    final (filas, total, _) = await servicio.listar(cliente: c.cliente, pagina: pagina, limite: limite);
    final hallada = filas.where((f) => f.id == c.id).firstOrNull;
    if (hallada != null || filas.isEmpty || pagina * limite >= total) return hallada;
  }
});

/// Con qué se puede pagar. «Crédito» no: dejaría la factura pagada sin haber cobrado.
final metodosCobroProvider = FutureProvider.autoDispose<List<(int, String)>>((ref) async {
  final datos = await ref.read(apiProvider).get('/facturacion/factura/obtener_metodos_pago');
  return [
    for (final m in datos as List)
      if (aEntero(m['id_metodo_pago']) != MetodoPago.credito) (aEntero(m['id_metodo_pago']), aTexto(m['nombre'])),
  ];
});

final servicioCobrosProvider = Provider<ServicioCobros>((ref) => ServicioCobros(ref.read(apiProvider)));

class ServicioCobros {
  const ServicioCobros(this._api);

  final Api _api;

  /// Filas, total de registros y saldo de todo el filtro.
  Future<(List<CuentaPorCobrar>, int, double)> listar({
    required int cliente,
    int sucursal = 0,
    OrdenCobros orden = OrdenCobros.emision,
    bool ascendente = true,
    required int pagina,
    required int limite,
  }) async {
    final datos = await _api.get(
      '/facturacion/cxc/listado-cxc',
      consulta: {
        'id_cliente': cliente,
        'id_sucursal': sucursal,
        'orden_por': orden.codigo,
        'orden_dir': ascendente ? 'asc' : 'desc',
        'page': pagina,
        'limit': limite,
      },
    );
    return (
      [for (final j in datos['data'] as List) CuentaPorCobrar.deJson(j)],
      aEntero(datos['total']),
      aNumero(datos['monto_total']),
    );
  }

  /// Devuelve `true` si la factura quedó pagada.
  Future<bool> pagar(
    int idFactura, {
    required bool total,
    required double monto,
    required int metodo,
    required String comprobante,
    required String nota,
  }) async {
    final mensaje = await _api.post('/facturacion/cxc/pagar-cxc-uno', {
      'idsFacturas': [idFactura],
      'tipo_pago': total ? 1 : 2,
      'monto_pago': monto,
      'metodo_pago': metodo,
      'numero_comprobante': comprobante,
      'nota': nota,
    });
    // Un abono parcial que cubre el saldo también la marca como pagada; solo lo dice en el texto.
    return total || aTexto(mensaje).contains('marcada como pagada');
  }

  Future<void> anularAbono(int idAbono, String motivo) =>
      _api.post('/facturacion/cxc/anular-abono', {'id_abono': idAbono, 'motivo': motivo});
}
