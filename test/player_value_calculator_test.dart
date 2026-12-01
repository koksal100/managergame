import 'package:flutter_test/flutter_test.dart';
import 'package:managergame/features/players/domain/services/player_value_calculator.dart';

void main() {
  test('Piyasa değerleri 6 kat ölçeklenir', () {
    // CA 70, yaş 25, orta saha: taban 1.150.000 € ve çarpanlar 1.
    expect(PlayerValueCalculator.marketMultiplier, 6);
    expect(PlayerValueCalculator.calculateMarketValue(70, 25, 'CM'), 6900000);
  });

  test('Maaş, 6 katına çıkarılmış değerin 1/200 üzerinden hesaplanır', () {
    final value = PlayerValueCalculator.calculateMarketValue(70, 25, 'CM');
    expect((value / 200).round(), 34500);
  });
}
