import 'package:flutter_test/flutter_test.dart';
import 'package:viaje_en_comun/features/expenses/domain/money.dart';

void main() {
  test('reparte los céntimos sobrantes en orden de selección', () {
    expect(equalShares(1000, 3), [334, 333, 333]);
    expect(equalShares(1, 3), [1, 0, 0]);
  });

  test('rechaza repartos incorrectos e importes fuera del rango', () {
    expect(validShares(2000, [1000, 999]), isFalse);
    expect(validShares(2000, [2001, -1]), isFalse);
    expect(validShares(2000, [890, 1110]), isTrue);
    expect(parseCents('10,01'), 1001);
    expect(parseCents('21474836,47'), 2147483647);
    expect(parseCents('21474836,48'), isNull);
    expect(parseCents('1,999'), isNull);
    expect(parseCents('15,00', maxCents: 1500), 1500);
    expect(parseCents('15,01', maxCents: 1500), isNull);
  });

  test('el ejemplo de Lisboa suma 150 euros y saldo cero', () {
    final result = balances([
      'Ana',
      'Marcos',
      'Lucía'
    ], [
      (
        payer: 'Ana',
        cents: 12000,
        shares: [
          (user: 'Ana', cents: 4000),
          (user: 'Marcos', cents: 4000),
          (user: 'Lucía', cents: 4000),
        ]
      ),
      (
        payer: 'Marcos',
        cents: 3000,
        shares: [(user: 'Marcos', cents: 1500), (user: 'Lucía', cents: 1500)]
      ),
    ]);
    expect(result.values.map((v) => v.net), [8000, -2500, -5500]);
    expect(result.values.map((v) => v.paid).reduce((a, b) => a + b), 15000);
    expect(result.values.map((v) => v.net).reduce((a, b) => a + b), 0);
  });
}
