import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../nucleo/api.dart';
import '../../nucleo/formatos.dart';
import '../../nucleo/sesion.dart';
import '../facturas/datos_facturas.dart';

/// Factura guardada que Hacienda no ha aceptado.
class FacturaConError {
  FacturaConError.deJson(Map<String, dynamic> j)
    : id = aEntero(j['id_factura']),
      numero = aTexto(j['numero_factura']),
      tipo = nombreDocumento(aTexto(j['Bloque']?['Tipo']?['nombre'])),
      codigoTipo = aTexto(j['Bloque']?['Tipo']?['codigo']),
      cliente = nombreCliente(j['cliente']),
      idCliente = aEntero(j['id_cliente']),
      fecha = aFecha(j['fecha_creacion']),
      total = aNumero(j['total']),
      _errores = sinHtml(aTexto(j['dte_errores'])),
      anexada = _contingencias(j).isNotEmpty,
      procesando = _contingencias(j).any((c) => aTexto(c['Contingencias']?['json_lote']).isNotEmpty);

  static List<dynamic> _contingencias(Map<String, dynamic> j) => j['ContingenciasDetalle'] as List? ?? const [];

  final int id;
  final String numero;
  final String tipo;
  final String codigoTipo;
  final String cliente;
  final int idCliente;
  final DateTime? fecha;
  final double total;
  final String _errores;

  /// Ya forma parte de una contingencia: solo se puede reenviar.
  final bool anexada;

  /// Hacienda recibió su lote y falta el resultado: no se puede hacer nada.
  final bool procesando;

  /// Falló el envío, no los datos. El servidor guarda siempre el mismo texto, con sus erratas.
  bool get fueConexion => _errores.isEmpty || simplificar(_errores).startsWith('error de conexion');

  String get observaciones =>
      fueConexion ? 'Error de conexión con el servidor de Hacienda. Inténtalo de nuevo más tarde.' : _errores;

  /// El cliente 1 es el comodín de las ventas sin cliente; no tiene ficha.
  bool get tieneCliente => idCliente > 1;

  /// El lote de contingencia solo arma facturas y créditos fiscales.
  bool get admiteContingencia => !anexada && const {'01', '03'}.contains(codigoTipo);

  /// `Crédito fiscal 319`
  String get nombre => '$tipo ${sinCeros(numero)}';
}

class ConErrores {
  ConErrores.deJson(Map<String, dynamic> j)
    : facturas = [for (final f in j['facturas'] as List) FacturaConError.deJson(f)],
      motivos = [for (final m in j['motivos'] as List) (aEntero(m['id_tipo_contingencia']), aTexto(m['nombre']))];

  final List<FacturaConError> facturas;

  /// Tipos de contingencia de Hacienda.
  final List<(int, String)> motivos;

  FacturaConError? get masReciente => facturas.isEmpty ? null : facturas.reduce((a, b) => a.id > b.id ? a : b);
}

final erroresProvider = FutureProvider.autoDispose<ConErrores>((ref) async {
  ref.watch(cambiosProvider);
  return ConErrores.deJson(await ref.read(apiProvider).get('/facturacion/factura/listado_error_dte'));
});

/// Resultado de la última acción, que se muestra sobre la lista: título y detalle.
final resultadoErroresProvider = NotifierProvider<ControlResultado, (String, String?)?>(ControlResultado.new);

class ControlResultado extends Notifier<(String, String?)?> {
  @override
  (String, String?)? build() => null;

  void mostrar(String titulo, [String? detalle]) => state = (titulo, detalle);
  void quitar() => state = null;
}

/// Lo que se declara en el evento de contingencia.
class Contingencia {
  const Contingencia({required this.inicio, required this.fin, required this.tipo, required this.motivo});

  final DateTime inicio;
  final DateTime fin;
  final int tipo;
  final String motivo;
}

final servicioErroresProvider = Provider<ServicioErrores>((ref) => ServicioErrores(ref.read(apiProvider)));

class ServicioErrores {
  const ServicioErrores(this._api);

  final Api _api;

  /// Vuelve a generar y enviar el DTE. Devuelve las observaciones, o vacío si Hacienda lo aceptó.
  Future<String> reenviar(int id) async =>
      _observaciones(await _api.get('/facturacion/factura/resend_dte/$id', espera: Api.esperaHacienda));

  /// Anulación interna: Hacienda no conoce el documento.
  Future<void> anular(int id) => _api.delete('/facturacion/factura/anular_factura_sin_dte/$id');

  /// Devuelve las observaciones, o vacío si Hacienda recibió el evento.
  Future<String> crearContingencia(Contingencia c, List<int> facturas) async => _observaciones(
    await _api.post('/facturacion/factura/crear/contingencia', {
      'fecha_inicio': fechaIso(c.inicio),
      'hora_inicio': hora(c.inicio),
      'fecha_fin': fechaIso(c.fin),
      'hora_fin': hora(c.fin),
      'tipo': c.tipo,
      'motivo': c.motivo,
      'facturas': facturas,
    }, Api.esperaHacienda),
  );

  /// Aceptado = objeto con la respuesta de Hacienda; rechazado = texto con HTML.
  static String _observaciones(dynamic datos) {
    if (datos is! String) return '';
    final limpio = sinHtml(datos);
    return limpio.isEmpty ? 'Hacienda no indicó el motivo.' : limpio;
  }
}
