Map<String, dynamic> conError(
  int id,
  String cliente,
  int tipo,
  int numero,
  int dia,
  double total, {
  String errores = 'Error de conexion con el serviodr de MH, favor intentarlo nuevamente mas tarde',
  String? lote,
  int idCliente = 12,
}) => {
  'id_factura': id, 'numero_factura': '$numero'.padLeft(10, '0'), 'cliente': cliente, 'id_cliente': idCliente, //
  'fecha_creacion': '2026-12-${dia}T15:00:00-06:00', 'total': total, 'dte_errores': errores, 'estado': 'ACTIVO',
  'Bloque': {
    'Tipo': {
      'nombre': switch (tipo) {
        1 => 'Factura',
        2 => 'Comprobante de crédito fiscal',
        _ => 'Nota de Crédito',
      },
      'codigo': switch (tipo) {
        1 => '01',
        2 => '03',
        _ => '05',
      },
    },
  },
  'ContingenciasDetalle': [
    if (lote != null)
      {
        'Contingencias': {'json_lote': lote},
      },
  ],
};

final roble = conError(
  30,
  'Distribuidora El Roble',
  2,
  319,
  28,
  11.77, //
  errores: 'Observación de ejemplo: el campo receptor/nrc no es válido<br>&nbsp;<br>',
);
final marta = conError(29, 'Marta Quintanilla', 1, 1021, 28, 33.90, idCliente: 1);
final carlos = conError(28, 'Carlos Menjívar', 1, 1020, 27, 56.50, lote: '');
final hotel = conError(27, 'Hotel Brisas del Lago', 2, 315, 26, 113, lote: '{"estado":"RECIBIDO"}');

Map<String, dynamic> listadoErrores(List<Map<String, dynamic>> facturas) => {
  'facturas': facturas,
  'motivos': [
    for (final (i, n) in const [
      'No disponibilidad de sistema del MH',
      'No disponibilidad de sistema del emisor',
      'Falla en el suministro de servicio de Internet del Emisor',
    ].indexed)
      {'id_tipo_contingencia': i + 1, 'nombre': n},
  ],
};
