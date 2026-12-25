import 'package:akwe/core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('répartition de 100 000', () {
    final e = envelopes([Tx('1', 100000, DateTime(2026, 12, 1), 'x')]);
    expect(e, {'Dîme': 10000, 'Épargne': 40000, 'Besoins': 35000, 'Plaisir': 12000});
  });
  test('lecture de SMS', () {
    expect(parseSms('Vous avez reçu 100 000 FCFA de X')!.amount, 100000);
    expect(parseSms('Retrait de 3000 FCFA effectué')!.amount, -3000);
    expect(parseSms('Paiement échoué 500 FCFA'), isNull);
  });
}
