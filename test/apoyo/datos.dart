import 'dart:convert';

import 'apoyo.dart';

/// Datos ficticios, los mismos que usan los lienzos del diseño.

const indicadores = {
  'ventasHoy': 830, 'ventasMes': 12730.41, 'transaccionesHoy': 5, 'transaccionesMes': 193, //
  'ivaHoy': 107.90, 'ventaBrutaHoy': 937.90, 'ivaMes': 1654.95, 'ventaBrutaMes': 14385.36,
  'ticketBrutoHoy': 187.58, 'crecimientoMensualBruto': 8.4,
};

const porCobrar = {
  'totalPendiente': 4820.50, 'totalVencido': 1265.75, 'proximosVencimientos': 930.25, 'numeroFacturasPendientes': 12, //
};

String _cuando(int dia, String hora) => '2026-12-${'$dia'.padLeft(2, '0')}T$hora:00-06:00';

Map<String, dynamic> fila(
  int id,
  String cliente,
  int tipo,
  String numero,
  String hora,
  double total, {
  bool anulada = false,
}) => {
  'id_factura': id,
  'numero_factura': numero.padLeft(10, '0'),
  'cliente': cliente,
  'fecha_creacion': _cuando(28, hora),
  'total': total,
  'estado': anulada ? 'ANULADA' : 'ACTIVO',
  'Bloque': {
    'Tipo': {'nombre': tipo == 1 ? 'Factura' : 'Comprobante de crédito fiscal'},
  },
};

final filas = [
  fila(1, 'Ana Lucía Portillo', 1, '1024', '15:28', 13.04),
  fila(2, 'Distribuidora El Roble', 2, '318', '14:52', 226),
  fila(3, 'Carlos Menjívar', 1, '1023', '13:40', 45.20),
  fila(4, 'Ferretería La Ceiba', 2, '317', '12:15', 339, anulada: true),
  fila(5, 'Marta Quintanilla', 1, '1022', '11:05', 122.56),
  fila(6, 'Hotel Brisas del Lago', 2, '316', '09:30', 531.10),
];

Map<String, dynamic> listado(List<Map<String, dynamic>> filas, {int? registros}) => {
  'data': filas,
  'pagination': {'totalRecords': registros ?? filas.length},
  'contadores': {
    'total_facturado': 937.90, 'total_facturas': 5, //
    'total_consumidor_final': 180.80, 'total_facturas_consumidor_final': 3,
    'total_credito_fiscal': 757.10, 'total_facturas_credito_fiscal': 2,
    'total_otras_ventas': 0, 'total_facturas_otras_ventas': 0,
    'total_anuladas': 339, 'total_facturas_anuladas': 1,
  },
};

Map<String, dynamic> factura({bool anulada = false, String correo = 'pagos@elroble.test'}) => {
  'id_factura': 2,
  'numero_factura': '0000000318',
  'fecha_creacion': _cuando(28, '14:52'),
  'cliente': 'Distribuidora El Roble',
  'nit': '0000-000000-000-0',
  'no_registro': '000000-0',
  'transferencia': 226,
  'efectivo': 0,
  'estado_pago': 'PAGADO',
  'subtotal': 200,
  'iva': 26,
  'total': 226,
  'estado': anulada ? 'ANULADA' : 'ACTIVO',
  'dte_json': jsonEncode({
    'identificacion': {
      'ambiente': '00', 'numeroControl': 'DTE-03-M001P001-000000000000318', 'tipoModelo': 1, 'tipoOperacion': 1, //
      'codigoGeneracion': '00000000-0000-4000-8000-000000005007', 'fecEmi': '2026-12-28',
    },
    'emisor': {
      'nombreComercial': 'Café Ejemplo',
      'nit': '0000',
      'direccion': {'complemento': 'San Salvador'},
    },
    'resumen': {'totalLetras': 'DOSCIENTOS VEINTISÉIS DÓLARES'},
  }),
  'response_dte_json': jsonEncode({'selloRecibido': 'SELLOFICTICIO000000000000000000000000000'}),
  'FacturasDetalle': [
    {'nombre': 'Almuerzo ejecutivo', 'cantidad': 20, 'precio_unitario': 5, 'total': 100},
    {'nombre': 'Detergente 1 kg', 'cantidad': 25, 'precio_unitario': 4, 'total': 100},
  ],
  'Bloque': {
    'Tipo': {'nombre': 'Comprobante de crédito fiscal', 'codigo': '03'},
  },
  'Cliente': {'correo': correo, 'correos_extras': 'contabilidad@elroble.test'},
};

/// Respuestas correctas de las pantallas principales.
void prepararServidor(Entorno e, {int errores = 4}) => e.servidor
  ..responder('GET /facturacion/graficas/dashboard-kpis', indicadores)
  ..responder('GET /facturacion/graficas/cuentas-por-cobrar', porCobrar)
  ..responder('GET /facturacion/factura/listado_error_dte', {
    'facturas': List.filled(errores, <String, dynamic>{}),
    'motivos': <dynamic>[],
  })
  ..responder('GET /facturacion/factura/obtener_listado_facturas', listado(filas))
  ..responder('GET /facturacion/sucursales', {
    'registros': [
      {'id_sucursal': 1, 'nombre': 'Casa Matriz'},
    ],
  })
  ..responder('GET /facturacion/factura/tipos-invalidacion', [
    {'id_tipo_invalidacion': 2, 'nombre': 'Rescindir de la operación realizada'},
  ])
  ..responder('GET /facturacion/factura/2', factura());
