import 'apoyo.dart';

Map<String, dynamic> filaCliente(int id, String nombre, {String correo = '', String telefono = ''}) => {
  'id_cliente': id, 'nombre': nombre, 'correo': correo, 'telefono': telefono, 'razon_social': '', //
};

final clientes = [
  filaCliente(12, 'Distribuidora El Roble', correo: 'compras@elroble.test', telefono: '2222-0000'),
  filaCliente(11, 'Ana Lucía Portillo', telefono: '7000-0000'),
  filaCliente(10, 'Panadería San Miguel', correo: 'pan@sanmiguel.test'),
  filaCliente(9, 'Carlos Menjívar'),
];

Map<String, dynamic> listaClientes(List<Map<String, dynamic>> filas, {int? total}) => {
  'data': filas,
  'pagination': {'page': 1, 'limit': 20, 'totalRecords': total ?? filas.length, 'totalPages': 1},
};

/// Cliente con todos los campos, incluidos los que la app no edita.
const roble = {
  'id_cliente': 12, 'nombre': 'Distribuidora El Roble', 'razon_social': 'El Roble', //
  'dui': '0000-000000-000-0', 'nit': '1111-111111-111-1', 'id_tipo_documento': 1,
  'giro': 'Giro antiguo', 'tipo_precio': 'MAYOREO', 'registro_nrc': '000000-0',
  'correo': 'compras@elroble.test', 'correos_extras': '', 'telefono': '2222-0000',
  'contacto': 'Compras', 'responsable_receptor': '', 'documento_responsable': '',
  'id_actividad_economica': 5, 'id_tipo_cliente': 1, 'retencion': true, 'id_pais': 57,
  'id_municipio': 21, 'id_distrito': 210, 'direccion': 'Calle Ejemplo 10',
  'credito': 1, 'dias_credito': 15, 'monto_maximo_credito': '2500.00', 'nota': '',
  'Municipio': {'id_municipio': 21, 'nombre': 'San Salvador Centro', 'id_departamento': 6},
  'Distrito': {'id_distrito': 210, 'nombre': 'SAN SALVADOR', 'id_departamento': 6, 'id_municipio': 21},
};

const ana = {
  'id_cliente': 11, 'nombre': 'Ana Lucía Portillo', 'dui': '00000000-0', 'id_tipo_documento': 2, //
  'telefono': '7000-0000', 'direccion': '', 'contacto': '', 'credito': 0, 'dias_credito': 0, 'id_pais': 57,
  'retencion': false, 'monto_maximo_credito': '0',
};

Map<String, dynamic> _documento(int id, String tipo, String numero, double total, String dia, String estado) => {
  'id_factura': id, 'numero_factura': numero, 'total': total, 'fecha_creacion': '2026-12-${dia}T15:30:00.000Z', //
  'estado': estado == 'ANULADA' ? 'ANULADA' : 'ACTIVO', 'estado_pago': estado == 'ANULADA' ? 'PENDIENTE' : estado,
  'fecha_de_pago': '2027-01-10T15:30:00.000Z', 'cliente': 'Distribuidora El Roble',
  'Bloque': {
    'Tipo': {'nombre': tipo},
  },
};

final historial = [
  _documento(40, 'Comprobante de crédito fiscal', '0000000318', 565, '28', 'PENDIENTE'),
  _documento(39, 'Factura', '0000001010', 45.5, '20', 'PAGADO'),
  _documento(38, 'Factura', '0000001002', 12, '15', 'ANULADA'),
];

const catalogosCliente = {
  'departaments': [
    {'id_departamento': 6, 'nombre': 'San Salvador'},
    {'id_departamento': 2, 'nombre': 'Santa Ana'},
  ],
  'tiposCliente': [
    {'id_tipo_cliente': 1, 'nombre': 'Grandes'},
    {'id_tipo_cliente': 3, 'nombre': 'Otros'},
  ],
  'tiposIdentificacion': [
    {'id_tipo_documento': 1, 'nombre': 'NIT'},
    {'id_tipo_documento': 2, 'nombre': 'DUI '},
  ],
  'actividadEconomica': [
    {'id_actividad': 5, 'nombre': 'Venta al por mayor de alimentos'},
    {'id_actividad': 6, 'nombre': 'Elaboración de productos de panadería'},
  ],
  'paises': [
    {'id_pais': 57, 'valor': 'EL SALVADOR'},
    {'id_pais': 80, 'valor': 'GUATEMALA'},
  ],
};

Map<String, dynamic> _distrito(int id, String nombre, int dep, String nombreDep, int mun, String nombreMun) => {
  'id_distrito': id, 'nombre': nombre, 'id_departamento': dep, 'id_municipio': mun, //
  'Municipio': {'nombre': nombreMun}, 'Departamentos': {'nombre': nombreDep},
};

void prepararClientes(Entorno e) {
  e.servidor
    ..responder('GET /facturacion/cliente', listaClientes(clientes))
    ..responder('GET /facturacion/cliente/12', roble)
    ..responder('GET /facturacion/cliente/11', ana)
    ..responder('GET /facturacion/cliente/facturas/12', {
      'cliente': {...roble, 'Facturas': historial},
    })
    ..responder('GET /facturacion/cliente/facturas/11', {
      'cliente': {...ana, 'Facturas': <dynamic>[]},
    })
    ..responder('GET /facturacion/cxc/estado-cuenta/12', {
      'resumen': {'total_pendiente': 365},
    })
    ..responder('GET /facturacion/cxc/estado-cuenta/11', {
      'resumen': {'total_pendiente': 0},
    })
    ..responder('GET /facturacion/cliente/catalogo', catalogosCliente)
    ..responder('GET /facturacion/factura/obtener_distritos', [
      _distrito(210, 'SAN SALVADOR', 6, 'San Salvador', 21, 'San Salvador Centro'),
      _distrito(220, 'ILOPANGO', 6, 'San Salvador', 22, 'San Salvador Este'),
      _distrito(30, 'SANTA ANA', 2, 'Santa Ana', 3, 'Santa Ana Centro'),
    ])
    ..responder('GET /facturacion/factura/obtener_municipios/6', [
      {'id_municipio': 21, 'nombre': 'San Salvador Centro'},
      {'id_municipio': 22, 'nombre': 'San Salvador Este'},
    ])
    ..responder('GET /facturacion/factura/obtener_municipios/2', [
      {'id_municipio': 3, 'nombre': 'Santa Ana Centro'},
    ]);
}
