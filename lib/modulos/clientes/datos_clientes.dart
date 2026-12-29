import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../nucleo/api.dart';
import '../../nucleo/formatos.dart';
import '../../nucleo/paginas.dart';
import '../../nucleo/sesion.dart';
import '../facturas/datos_facturas.dart';

class FilaCliente {
  FilaCliente.deJson(Map<String, dynamic> j)
    : id = aEntero(j['id_cliente']),
      nombre = aTexto(j['nombre']),
      correo = aTexto(j['correo']),
      telefono = aTexto(j['telefono']);

  final int id;
  final String nombre;
  final String correo;
  final String telefono;
}

/// El servidor ignora las búsquedas más cortas y devuelve todos los clientes.
const minimoBusqueda = 4;

final busquedaClientesProvider = NotifierProvider.autoDispose<ControlBusqueda, String>(ControlBusqueda.new);

class ControlBusqueda extends Notifier<String> {
  @override
  String build() => '';

  void buscar(String texto) {
    final limpio = texto.trim().replaceAll(RegExp(r'\s+'), ' ');
    state = limpio.length < minimoBusqueda ? '' : limpio;
  }
}

final clientesProvider = AsyncNotifierProvider.autoDispose<ControlClientes, Paginas<FilaCliente, void>>(ControlClientes.new);

class ControlClientes extends ControlPaginas<FilaCliente, void> {
  @override
  Future<Paginas<FilaCliente, void>> build() {
    ref
      ..watch(cambiosProvider)
      ..watch(busquedaClientesProvider);
    return primera();
  }

  @override
  int idDe(FilaCliente fila) => fila.id;

  @override
  Future<(List<FilaCliente>, int, void)> pedir(int pagina) async {
    final datos = await ref
        .read(apiProvider)
        .get(
          '/facturacion/cliente',
          consulta: {
            'pagina': pagina,
            'registrosXpagina': ControlPaginas.porPagina,
            'query': ref.read(busquedaClientesProvider),
          },
        );
    return (
      [for (final c in datos['data'] as List) FilaCliente.deJson(c)],
      aEntero(datos['pagination']['totalRecords']),
      null,
    );
  }
}

/// Un cliente completo. [json] conserva lo que la app no edita, para no borrarlo al guardar.
class Cliente {
  Cliente.deJson(this.json)
    : id = aEntero(json['id_cliente']),
      nombre = aTexto(json['nombre']),
      nrc = aTexto(json['registro_nrc']),
      correo = aTexto(json['correo']),
      telefono = aTexto(json['telefono']),
      idActividad = aEntero(json['id_actividad_economica']);

  final Map<String, dynamic> json;
  final int id;
  final String nombre;
  final String nrc;
  final String correo;
  final String telefono;
  final int idActividad;

  /// El número está en `dui` sea cual sea su tipo; los registros antiguos lo tienen en `nit`.
  String get documento {
    final numero = aTexto(json['dui']);
    if (numero.isEmpty) return aTexto(json['nit']).isEmpty ? '' : 'NIT ${aTexto(json['nit'])}';
    return switch (aEntero(json['id_tipo_documento'])) {
      1 => 'NIT $numero',
      2 => 'DUI $numero',
      4 => 'Pasaporte $numero',
      5 => 'Carné $numero',
      _ => 'Documento $numero',
    };
  }

  String get direccion =>
      [aTexto(json['direccion']), aTexto(json['Municipio']?['nombre'])].where((t) => t.isNotEmpty).join(', ');
}

final clienteProvider = FutureProvider.autoDispose.family<Cliente, int>((ref, id) async {
  ref.watch(cambiosProvider);
  return Cliente.deJson(((await ref.read(apiProvider).get('/facturacion/cliente/$id')) as Map).cast());
});

/// Documento del historial de un cliente.
class DocumentoCliente extends FilaFactura {
  DocumentoCliente.deJson(super.j)
    : pagado = j['estado_pago'] == 'PAGADO',
      // Al pagarse, esta fecha pasa a ser la del pago.
      vence = aFecha(j['fecha_de_pago']),
      super.deJson();

  final bool pagado;
  final DateTime? vence;
}

final documentosClienteProvider = FutureProvider.autoDispose.family<List<DocumentoCliente>, int>((ref, id) async {
  ref.watch(cambiosProvider);
  final datos = await ref.read(apiProvider).get('/facturacion/cliente/facturas/$id');
  return [for (final f in datos['cliente']['Facturas'] as List) DocumentoCliente.deJson(f)];
});

/// Lo que debe, según cuentas por cobrar.
final saldoClienteProvider = FutureProvider.autoDispose.family<double, int>((ref, id) async {
  ref.watch(cambiosProvider);
  final datos = await ref.read(apiProvider).get('/facturacion/cxc/estado-cuenta/$id');
  return aNumero(datos['resumen']['total_pendiente']);
});

class Distrito {
  Distrito.deJson(Map<String, dynamic> j)
    : id = aEntero(j['id_distrito']),
      nombre = aTexto(j['nombre']),
      idDepartamento = aEntero(j['id_departamento']),
      idMunicipio = aEntero(j['id_municipio']),
      municipio = aTexto(j['Municipio']?['nombre']),
      departamento = aTexto(j['Departamentos']?['nombre']);

  final int id;
  final String nombre;
  final int idDepartamento;

  /// 0 si no está ligado a un municipio.
  final int idMunicipio;
  final String municipio;
  final String departamento;

  /// Un municipio sin elegir no lo invalida: al guardar se toma el del distrito.
  bool esDe({required int departamento, required int municipio}) =>
      departamento == idDepartamento && (municipio == 0 || idMunicipio == 0 || municipio == idMunicipio);
}

/// Listas del formulario. Cambian muy poco: se piden una vez por sesión.
class CatalogosCliente {
  const CatalogosCliente({
    required this.departamentos,
    required this.tipos,
    required this.documentos,
    required this.actividades,
    required this.paises,
    required this.distritos,
  });

  final List<(int, String)> departamentos;
  final List<(int, String)> tipos;
  final List<(int, String)> documentos;
  final List<(int, String)> actividades;
  final List<(int, String)> paises;
  final List<Distrito> distritos;
}

List<(int, String)> _pares(dynamic lista, String id, [String nombre = 'nombre']) => [
  for (final e in lista as List) (aEntero(e[id]), aTexto(e[nombre])),
];

final catalogosClienteProvider = FutureProvider<CatalogosCliente>((ref) async {
  final api = ref.read(apiProvider);
  final [datos, distritos] = await Future.wait([
    api.get('/facturacion/cliente/catalogo'),
    api.get('/facturacion/factura/obtener_distritos'),
  ]);
  return CatalogosCliente(
    departamentos: _pares(datos['departaments'], 'id_departamento'),
    tipos: _pares(datos['tiposCliente'], 'id_tipo_cliente'),
    documentos: _pares(datos['tiposIdentificacion'], 'id_tipo_documento'),
    actividades: _pares(datos['actividadEconomica'], 'id_actividad'),
    paises: _pares(datos['paises'], 'id_pais', 'valor'),
    distritos: [for (final d in distritos as List) Distrito.deJson(d)],
  );
});

final municipiosProvider = FutureProvider.autoDispose.family<List<(int, String)>, int>(
  (ref, departamento) async => _pares(
    await ref.read(apiProvider).get('/facturacion/factura/obtener_municipios/$departamento'),
    'id_municipio',
  ),
);

final servicioClientesProvider = Provider<ServicioClientes>((ref) => ServicioClientes(ref.read(apiProvider)));

class ServicioClientes {
  const ServicioClientes(this._api);

  final Api _api;

  /// Crea si [id] es `null`. Devuelve el cliente guardado.
  Future<Map<String, dynamic>> guardar(int? id, Map<String, dynamic> datos) async =>
      ((id == null
                  ? await _api.post('/facturacion/cliente', datos)
                  : await _api.put('/facturacion/cliente/$id', datos))
              as Map)
          .cast();

  Future<Uint8List> estadoCuenta(int id) async => base64Decode(
    await _api.post('/facturacion/cxc/estado-cuenta-pdf', {'id_cliente': id}, Api.esperaHacienda) as String,
  );
}
