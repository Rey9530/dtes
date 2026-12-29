import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'configuracion.dart';
import 'errores.dart';

final apiProvider = Provider<Api>((ref) => Api());

/// Cliente de la API. Devuelve el contenido de `data` y convierte cualquier falla en [ErrorApi].
class Api {
  Api({Dio? dio})
    : _dio =
          dio ??
          Dio(BaseOptions(baseUrl: urlApi, connectTimeout: const Duration(seconds: 15), receiveTimeout: esperaNormal));

  static const esperaNormal = Duration(seconds: 40);

  /// Emitir, reenviar y anular esperan a Hacienda.
  static const esperaHacienda = Duration(minutes: 2);

  final Dio _dio;

  /// Los asigna la sesión.
  String? token;
  void Function()? alCaducar;
  void Function()? alSuspender;

  Future<dynamic> get(String ruta, {Map<String, dynamic>? consulta, Duration espera = esperaNormal}) =>
      _pedir('GET', ruta, consulta: consulta, espera: espera);

  Future<dynamic> post(String ruta, [Object? cuerpo, Duration espera = esperaNormal]) =>
      _pedir('POST', ruta, cuerpo: cuerpo, espera: espera);

  Future<dynamic> put(String ruta, [Object? cuerpo]) => _pedir('PUT', ruta, cuerpo: cuerpo);

  Future<dynamic> delete(String ruta, {Map<String, dynamic>? consulta, Duration espera = esperaNormal}) =>
      _pedir('DELETE', ruta, consulta: consulta, espera: espera);

  Future<dynamic> _pedir(
    String metodo,
    String ruta, {
    Object? cuerpo,
    Map<String, dynamic>? consulta,
    Duration espera = esperaNormal,
  }) async {
    final usado = token;
    try {
      final respuesta = await _dio.request<dynamic>(
        ruta,
        data: cuerpo,
        queryParameters: consulta,
        options: Options(
          method: metodo,
          receiveTimeout: espera,
          headers: {if (usado != null) 'Authorization': 'Bearer $usado'},
        ),
      );
      final contenido = respuesta.data;
      return contenido is Map ? contenido['data'] : contenido;
    } on DioException catch (e) {
      // Una respuesta tardía de una sesión anterior no debe cerrar la actual.
      if (usado != null && usado == token) {
        if (e.response?.statusCode == 401) alCaducar?.call();
        if (e.response?.statusCode == 402) alSuspender?.call();
      }
      throw _convertir(e);
    }
  }

  static ErrorApi _convertir(DioException e) {
    final respuesta = e.response;
    if (respuesta == null) return ErrorApi(ErrorApi.sinConexion, dudoso: !_nuncaSalio(e));
    final codigo = respuesta.statusCode ?? 0;
    return ErrorApi(_mensaje(respuesta.data, codigo), codigo: codigo, dudoso: codigo >= 500);
  }

  /// No se llegó a conectar, así que el servidor no recibió nada.
  static bool _nuncaSalio(DioException e) {
    if (e.type == DioExceptionType.connectionTimeout) return true;
    final causa = e.error;
    // Sin dirección, red inalcanzable, conexión rechazada o equipo inalcanzable.
    return causa is SocketException && const {7, 8, 101, 111, 113, 61}.contains(causa.osError?.errorCode);
  }

  static String _mensaje(dynamic contenido, int codigo) {
    final mensaje = contenido is Map ? contenido['message'] : null;
    final texto = switch (mensaje) {
      List() => mensaje.join('\n'),
      String() => mensaje,
      _ => '',
    };
    if (texto.isEmpty || const {'Internal server error', 'Error revise logs'}.contains(texto)) {
      return ErrorApi.delServidor;
    }
    return texto;
  }
}
