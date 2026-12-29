import 'package:flutter/widgets.dart';

import '../../nucleo/formatos.dart';
import 'datos_clientes.dart';

enum PasoCliente {
  identificacion('Identificación'),
  contacto('Contacto'),
  fiscal('Fiscal'),
  ubicacion('Ubicación'),
  credito('Crédito');

  const PasoCliente(this.nombre);

  final String nombre;
}

/// Lo que se escribe en el formulario de cliente, con sus reglas.
class FormularioCliente {
  FormularioCliente(this.original) {
    final j = original?.json;
    if (j == null) return;
    idDocumento = aEntero(j['id_tipo_documento']);
    idActividad = aEntero(j['id_actividad_economica']);
    idTipo = aEntero(j['id_tipo_cliente']);
    idPais = aEntero(j['id_pais']);
    idDistrito = aEntero(j['id_distrito']);
    // Los registros con distrito y sin municipio se completan desde el distrito.
    idDepartamento = _primero(j['Municipio']?['id_departamento'], j['Distrito']?['id_departamento']);
    idMunicipio = _primero(j['id_municipio'], j['Distrito']?['id_municipio']);
    municipio = aTexto(j['Municipio']?['nombre']);
    retiene = j['retencion'] == true;
    conCredito = aEntero(j['credito']) == 1;
    if (aEntero(j['dias_credito']) > 0) dias = aNumero(j['dias_credito']);
    montoMaximo = aNumero(j['monto_maximo_credito']);
  }

  static const _elSalvador = 57;
  static int _primero(dynamic a, dynamic b) => aEntero(a) > 0 ? aEntero(a) : aEntero(b);

  /// `null` al crear.
  final Cliente? original;

  late final nombre = _campo('nombre');
  late final nombreComercial = _campo('razon_social');
  late final documento = _campo('dui');
  late final correo = _campo('correo');
  late final correosExtras = _campo('correos_extras');
  late final telefono = _campo('telefono');
  late final contacto = _campo('contacto');
  late final responsable = _campo('responsable_receptor');
  late final documentoResponsable = _campo('documento_responsable');
  late final nrc = _campo('registro_nrc');
  late final direccion = _campo('direccion');
  late final nota = _campo('nota');

  final _campos = <String, TextEditingController>{};
  TextEditingController _campo(String clave) =>
      _campos[clave] = TextEditingController(text: aTexto(original?.json[clave]));

  // En todos, 0 = sin elegir.
  int idDocumento = 0;
  int idActividad = 0;
  int idTipo = 0;
  int idPais = _elSalvador;
  int idDistrito = 0;
  int idDepartamento = 0;
  int idMunicipio = 0;
  String municipio = '';
  bool retiene = false;
  bool conCredito = false;
  double dias = 30;

  /// 0 = sin límite.
  double montoMaximo = 0;

  /// Completa departamento y municipio.
  void elegirDistrito(Distrito d) {
    idDistrito = d.id;
    idDepartamento = d.idDepartamento;
    idMunicipio = d.idMunicipio;
    municipio = d.municipio;
  }

  /// El municipio era del departamento anterior; el distrito se quita si no es del nuevo.
  void elegirDepartamento(int id, List<Distrito> distritos) {
    if (id == idDepartamento) return;
    idDepartamento = id;
    idMunicipio = 0;
    municipio = '';
    _quitarDistritoAjeno(distritos);
  }

  void elegirMunicipio((int, String) elegido, List<Distrito> distritos) {
    idMunicipio = elegido.$1;
    municipio = elegido.$2;
    _quitarDistritoAjeno(distritos);
  }

  void _quitarDistritoAjeno(List<Distrito> distritos) {
    final d = distritos.where((d) => d.id == idDistrito).firstOrNull;
    if (d != null && !d.esDe(departamento: idDepartamento, municipio: idMunicipio)) idDistrito = 0;
  }

  String? get errorNombre => nombre.text.trim().isEmpty ? 'Por favor ingrese un nombre válido.' : null;

  String? get errorCorreo {
    final c = correo.text.trim();
    return c.isEmpty || esCorreo(c) ? null : 'Por favor ingrese un correo válido.';
  }

  String? get errorCorreosExtras {
    final lista = correosExtras.text.split(';').map((c) => c.trim()).where((c) => c.isNotEmpty);
    if (lista.length > 10) return 'Has superado el máximo de 10 correos.';
    return lista.every(esCorreo)
        ? null
        : 'Uno o más correos no tienen un formato válido. Verifica los valores separados por ;.';
  }

  String? get errorDias => conCredito && dias < 1 ? 'Ingrese un número entero de días mayor a 0.' : null;

  bool esValido(PasoCliente paso) => switch (paso) {
    PasoCliente.identificacion => errorNombre == null,
    PasoCliente.contacto => errorCorreo == null && errorCorreosExtras == null,
    PasoCliente.credito => errorDias == null,
    _ => true,
  };

  PasoCliente? get primerPasoInvalido => PasoCliente.values.where((p) => !esValido(p)).firstOrNull;

  Map<String, dynamic> paraEnviar() {
    // Se leen todos aunque no se haya abierto su paso.
    [
      nombre, nombreComercial, documento, correo, correosExtras, telefono, //
      contacto, responsable, documentoResponsable, nrc, direccion, nota,
    ];
    return {
      for (final MapEntry(:key, :value) in _campos.entries) key: value.text.trim(),
      // Hacienda rechaza el documento si el nombre comercial va vacío; `null` sí lo admite.
      if (nombreComercial.text.trim().isEmpty) 'razon_social': null,
      // La app no los edita: se devuelven como estaban para que el servidor no los borre.
      'giro': aTexto(original?.json['giro']),
      'nit': aTexto(original?.json['nit']),
      'tipo_precio': aTexto(original?.json['tipo_precio']),
      'id_tipo_documento': idDocumento,
      'id_actividad_economica': idActividad,
      'id_tipo_cliente': idTipo,
      'id_pais': idPais,
      'id_distrito': idDistrito,
      'id_municipio': idMunicipio,
      'retencion_1': retiene ? 1 : 0,
      'credito': conCredito ? 1 : 0,
      'dias_credito': conCredito ? dias.toInt() : 0,
      'monto_maximo_credito': conCredito ? montoMaximo : 0,
    };
  }

  void cerrar() {
    for (final c in _campos.values) {
      c.dispose();
    }
  }
}
