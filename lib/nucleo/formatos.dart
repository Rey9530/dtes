import 'package:flutter/widgets.dart' show StringCharacters;
import 'package:intl/intl.dart';

final _miles = NumberFormat('#,##0.00', 'en_US');
final _fecha = DateFormat('dd/MM/yyyy');
final _hora = DateFormat('HH:mm');
final _iso = DateFormat('yyyy-MM-dd');

/// `$1,234.56`; los negativos llevan el signo delante: `−$0.11`.
String dinero(num valor) {
  final monto = _miles.format(valor.abs());
  return valor < 0 && monto != '0.00' ? '−\$$monto' : '\$$monto';
}

String fecha(DateTime f) => _fecha.format(f);
String hora(DateTime f) => _hora.format(f);
String fechaHora(DateTime f) => '${fecha(f)} · ${hora(f)}';

/// `AAAA-MM-DD`, como lo espera la API.
String fechaIso(DateTime f) => _iso.format(f);

/// La API devuelve los números a veces como texto.
double aNumero(dynamic v) => switch (v) {
  num() => v.toDouble(),
  String() => double.tryParse(v) ?? 0,
  _ => 0,
};

int aEntero(dynamic v) => aNumero(v).toInt();

String aTexto(dynamic v) => v == null ? '' : '$v'.trim();

/// Los días de venta se cortan en hora de El Salvador (UTC−6, sin horario de verano), esté donde esté el teléfono.
DateTime _enElSalvador(DateTime f) => f.toUtc().subtract(const Duration(hours: 6));

/// Momento que guardó el servidor, en hora de El Salvador.
DateTime? aFecha(dynamic v) {
  final f = v is String ? DateTime.tryParse(v) : null;
  return f == null ? null : _enElSalvador(f);
}

DateTime ahora() => _enElSalvador(DateTime.now());

/// Hoy, sin hora.
DateTime hoy() {
  final a = ahora();
  return DateTime(a.year, a.month, a.day);
}

/// `28 dic 2026`
String fechaLarga(DateTime f) => '${f.day} ${_meses[f.month - 1]} ${f.year}';
const _meses = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];

/// `19.28%`
String porcentaje(num valor, {int decimales = 2}) => '${valor.toStringAsFixed(decimales)}%';

/// `1 factura`, `5 facturas`
String cuantos(int n, String uno, String varios) => '$n ${n == 1 ? uno : varios}';

/// Número de documento sin los ceros de la izquierda.
String sinCeros(String numero) => numero.replaceFirst(RegExp(r'^0+(?=.)'), '');

/// Hacienda y el servidor devuelven sus observaciones con etiquetas HTML.
String sinHtml(String html) => html
    .replaceAll(RegExp(r'<\s*(br|/p|/li|/div|/tr|/h\d)[^>]*>', caseSensitive: false), '\n')
    .replaceAll(RegExp(r'<[^>]*>'), ' ')
    .replaceAll('&nbsp;', ' ')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&#39;', "'")
    .replaceAll('&amp;', '&')
    .split('\n')
    .map((linea) => linea.replaceAll(RegExp(r'\s+'), ' ').trim())
    .where((linea) => linea.isNotEmpty)
    .join('\n');

bool esCorreo(String v) => RegExp(r'^[^\s@;,]+@[^\s@;,]+\.[^\s@;,.]{2,}$').hasMatch(v.trim());

/// `2`, `1.5`: sin ceros de más.
String cantidadLegible(num n) => n == n.roundToDouble() ? n.toStringAsFixed(0) : '${(n * 10000).round() / 10000}';

/// Para buscar: sin tildes, en minúsculas y con un solo espacio entre palabras.
String simplificar(String v) {
  const con = 'áàäâéèëêíìïîóòöôúùüûñ', sin = 'aaaaeeeeiiiioooouuuun';
  return v
      .toLowerCase()
      .split('')
      .map((c) => con.contains(c) ? sin[con.indexOf(c)] : c)
      .join()
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ');
}

/// Primera letra de un nombre, para el círculo que lo acompaña.
String inicial(String nombre) => nombre.trim().isEmpty ? '?' : nombre.trim().characters.first.toUpperCase();
