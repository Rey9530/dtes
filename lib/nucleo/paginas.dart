import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Filas cargadas de una lista que llega por páginas.
class Paginas<T, R> {
  const Paginas(this.filas, this.registros, this.resumen, {this.pagina = 1, this.falloAlContinuar});

  final List<T> filas;

  /// Total en el servidor.
  final int registros;

  /// Datos que acompañan a la lista, como los totales; `null` si no hay.
  final R resumen;
  final int pagina;

  /// Error al pedir la página siguiente; lo ya cargado se conserva.
  final Object? falloAlContinuar;

  bool get hayMas => filas.length < registros;
}

/// Lista que pide la página siguiente al llegar al final.
abstract class ControlPaginas<T, R> extends AsyncNotifier<Paginas<T, R>> {
  static const porPagina = 20;
  bool _continuando = false;

  /// Filas de una página, total de registros y resumen.
  Future<(List<T>, int, R)> pedir(int pagina);
  int idDe(T fila);

  Future<Paginas<T, R>> primera() async {
    final (filas, registros, resumen) = await pedir(1);
    return Paginas(filas, registros, resumen);
  }

  Future<void> continuar() async {
    final actual = state.value;
    if (_continuando || state.isLoading || actual == null || !actual.hayMas) return;
    _continuando = true;
    Paginas<T, R> nueva;
    try {
      final (filas, registros, resumen) = await pedir(actual.pagina + 1);
      final vistas = {for (final f in actual.filas) idDe(f)};
      nueva = Paginas(
        // Si entró un registro nuevo, las páginas se corren y puede repetirse alguno.
        [...actual.filas, ...filas.where((f) => !vistas.contains(idDe(f)))],
        filas.isEmpty ? actual.filas.length : registros,
        resumen,
        pagina: actual.pagina + 1,
      );
    } on Object catch (e) {
      nueva = Paginas(actual.filas, actual.registros, actual.resumen, pagina: actual.pagina, falloAlContinuar: e);
    }
    _continuando = false;
    // Si mientras tanto cambió el filtro, este resultado ya no sirve.
    if (ref.mounted && identical(state.value, actual) && !state.isLoading) state = AsyncData(nueva);
  }
}
