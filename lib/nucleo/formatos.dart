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

/// Momento que guardó el servidor, en la hora del teléfono.
DateTime? aFecha(dynamic v) => v is String ? DateTime.tryParse(v)?.toLocal() : null;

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
