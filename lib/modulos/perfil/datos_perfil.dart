import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../nucleo/api.dart';
import '../../nucleo/formatos.dart';

/// Datos propios de quien inició sesión.
class Perfil {
  Perfil.deJson(Map<String, dynamic> j)
    : nombres = aTexto(j['nombres']),
      apellidos = aTexto(j['apellidos']),
      usuario = aTexto(j['usuario']),
      dui = aTexto(j['dui']),
      sucursal = aTexto((j['Sucursales'] as Map?)?['nombre']),
      rol = aTexto((j['Roles'] as Map?)?['nombre']);

  final String nombres;
  final String apellidos;
  final String usuario;
  final String dui;
  final String sucursal;
  final String rol;
}

final perfilProvider = FutureProvider.autoDispose<Perfil>(
  (ref) async => Perfil.deJson(((await ref.read(apiProvider).get('/perfil')) as Map).cast()),
);

final servicioPerfilProvider = Provider((ref) => ServicioPerfil(ref.read(apiProvider)));

class ServicioPerfil {
  const ServicioPerfil(this._api);

  final Api _api;

  /// El servidor rechaza un DUI vacío; si no se envía, lo deja en blanco.
  Future<void> guardar({required String nombres, required String apellidos, required String dui}) =>
      _api.put('/perfil', {'nombres': nombres, 'apellidos': apellidos, if (dui.isNotEmpty) 'dui': dui});

  Future<void> cambiarClave({required String actual, required String nueva}) =>
      _api.put('/perfil/actualizar_clave', {'clave_actual': actual, 'clave_nueva': nueva, 'clave_confirmada': nueva});
}
