import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:managergame/core/database/app_database.dart';
import 'package:managergame/core/seeder/game_seeder.dart';
import 'package:managergame/features/transfers/domain/services/transfer_engine.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues({});

  test('Seed pozisyon kodları transfer kategorilerine doğru eşlenir', () {
    expect(TransferEngine.positionCategories['GK'], 'GK');
    expect(TransferEngine.positionCategories['DC'], 'DEF');
    expect(TransferEngine.positionCategories['DR'], 'DEF');
    expect(TransferEngine.positionCategories['DL'], 'DEF');
    expect(TransferEngine.positionCategories['DMC'], 'MID');
    expect(TransferEngine.positionCategories['MC'], 'MID');
    expect(TransferEngine.positionCategories['AMC'], 'MID');
    expect(TransferEngine.positionCategories['MR'], 'MID');
    expect(TransferEngine.positionCategories['ST'], 'FWD');
  });

  test(
    'AI transfer motoru ihtiyaç üretir, teklif oluşturur ve transferi tamamlar',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);

      final seeder = GameSeeder(
        db,
        assetLoader: (path) async => File(path).readAsString(),
      );
      await seeder.seed();

      final engine = TransferEngine(db);
      await engine.generateAllClubNeeds();

      final buyNeeds = await (db.select(
        db.transferNeeds,
      )..where((t) => t.type.equals('buy'))).get();
      expect(buyNeeds, hasLength(192));

      // Tüm ihtiyaçlar aynı pozisyona (ör. sadece DEF) yönelmemeli.
      final targets = buyNeeds.map((need) => need.targetPosition).toSet();
      expect(targets.length, greaterThan(1));

      await engine.processOfferCreation(1, 1);
      final offers = await db.select(db.transferOffers).get();
      expect(offers, isNotEmpty);

      // Bir sonraki hafta teklifler değerlendirilir ve en az bir transfer
      // tamamlanır; böylece transfer geçmişi de dolar.
      await engine.evaluateOffers(1, 2);
      final transfers = await db.select(db.transfers).get();
      expect(transfers, isNotEmpty);
      expect(transfers.first.type, 'Permanent');
    },
    timeout: const Timeout(Duration(minutes: 10)),
  );
}
