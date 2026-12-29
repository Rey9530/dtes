import 'package:flutter_test/flutter_test.dart';
import 'package:helixsys_erp/nucleo/formatos.dart';

void main() {
  test('dinero', () {
    expect(dinero(1234.5), r'$1,234.50');
    expect(dinero(-0.11), r'−$0.11');
    expect(dinero(-0.001), r'$0.00');
  });

  test('números que llegan como texto o vacíos', () {
    expect(aNumero('13.0400'), 13.04);
    expect(aNumero(null), 0);
    expect(aEntero('5'), 5);
  });

  test('observaciones de Hacienda sin HTML', () {
    expect(
      sinHtml('<ul><li>[receptor.nrc]&nbsp;no  válido</li><li>Total &lt; 0</li></ul><script>'),
      '[receptor.nrc] no válido\nTotal < 0',
    );
  });

  test('correos', () {
    expect(esCorreo(' ana@demo.com '), isTrue);
    expect(esCorreo('ana@'), isFalse);
    expect(esCorreo('ana@demo'), isFalse);
    expect(esCorreo('a@b.com;c@d.com'), isFalse);
  });
}
