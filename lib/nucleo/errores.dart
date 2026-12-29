/// Error de una petición, con un mensaje que se puede mostrar.
class ErrorApi implements Exception {
  const ErrorApi(this.mensaje, {this.codigo, this.dudoso = false});

  static const sinConexion = 'No hay conexión. Inténtalo de nuevo.';
  static const delServidor = 'Ocurrió un problema en el servidor. Inténtalo de nuevo.';

  final String mensaje;

  /// Código HTTP; `null` si no hubo respuesta.
  final int? codigo;

  /// La petición pudo procesarse aunque no se recibió una respuesta clara. Importa al cobrar.
  final bool dudoso;

  bool get esDeConexion => codigo == null;

  @override
  String toString() => mensaje;
}

/// Mensaje para mostrar de cualquier error.
String mensajeDe(Object error) => error is ErrorApi ? error.mensaje : 'Algo salió mal. Inténtalo de nuevo.';
