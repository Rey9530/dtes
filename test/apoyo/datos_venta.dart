import 'apoyo.dart';
import 'datos.dart';

Map<String, dynamic> producto(
  int id,
  String codigo,
  String nombre,
  double conIva,
  int categoria, {
  bool exento = false,
}) => {
  'id_catalogo': id, 'id_categoria': categoria, 'codigo': codigo, 'codigo_barra': '750$id', //
  'nombre': '$codigo - $nombre', 'nombre_producto': nombre, 'exento_iva': exento,
  'precio_con_iva': conIva, 'precio_sin_iva': conIva / 1.13, 'Inventario': <dynamic>[],
};

final catalogo = {
  'categorias': [
    {'id_categoria': 1, 'nombre': 'Bebidas'},
    {'id_categoria': 2, 'nombre': 'Comidas'},
    {'id_categoria': 9, 'nombre': 'Vacía'},
  ],
  'items': [
    producto(2, 'BEB-002', 'Agua embotellada', 0.75, 1),
    producto(1, 'BEB-001', 'Café 250 ml', 1.75, 1),
    producto(3, 'BEB-003', 'Jugo natural', 2.25, 1),
    producto(4, 'COM-001', 'Almuerzo ejecutivo', 5.60, 2),
    producto(5, 'LIM-001', 'Detergente 1 kg', 4, 7),
  ],
};

const clienteAna = {
  'id_cliente': 11, 'nombre': 'Ana Lucía Portillo', 'nit': '0000-000000-000-0', 'credito': 0, 'retencion': false, //
};
const clienteRoble = {
  'id_cliente': 12, 'nombre': 'Distribuidora El Roble', 'nit': '0000-000000-000-0', 'registro_nrc': '000000-0', //
  'credito': 1, 'retencion': true, 'id_tipo_cliente': 1, 'direccion': 'San Salvador',
  'DTEActividadEconomica': {'nombre': 'Venta al por mayor'}, 'Municipio': {'id_municipio': 21},
};

void prepararVenta(Entorno e) {
  prepararServidor(e);
  e.servidor
    ..responder('GET /facturacion/sistema_data', {'impuesto': 0.13, 'id_tipo_contribuyente': 3})
    ..responder('GET /facturacion/bloques/factura/tipos', [
      {
        'id_tipo_factura': 1,
        'Bloques': [
          {'actual': 1024},
        ],
      },
      {
        'id_tipo_factura': 2,
        'Bloques': [
          {'actual': 319},
        ],
      },
      {'id_tipo_factura': 6, 'Bloques': <dynamic>[]},
    ])
    ..responder('GET /facturacion/factura/obtener_metodos_pago', [
      for (final (i, n) in ['Efectivo', 'Tarjeta', 'Cheque', 'Transferencia', 'Mixto', 'Credito', 'Puntos'].indexed)
        {'id_metodo_pago': i + 1, 'nombre': n},
    ])
    ..responder('GET /facturacion/descuentos/listar/activos', {
      'data': [
        {'id_descuento': 7, 'nombre': 'Cliente frecuente', 'porcentaje': 10},
      ],
      'total': 1,
    })
    ..responder('GET /facturacion/factura/catalogo-pos', catalogo)
    ..responder('POST /facturacion/factura/buscar/clientes', [clienteAna, clienteRoble])
    ..responder('POST /facturacion/factura', {'id_factura': 2, 'tipo_impresion': 'TICKET', 'estado': 'PROCESADO'});
}
