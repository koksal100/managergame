import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:managergame/core/database/app_database.dart';
import 'package:managergame/core/seeder/game_seeder.dart';

void main() {
  test(
    'Seeder 4.800 oyuncuyu yüz, sözleşme ve geçmişleriyle birlikte yükler',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);

      final seeder = GameSeeder(
        db,
        assetLoader: (path) async => File(path).readAsString(),
      );
      await seeder.seed();

      final players = await db.select(db.players).get();
      final faces = await db.select(db.playerFaces).get();
      final countries = await db.select(db.countries).get();
      final clubContracts = await db.select(db.clubContracts).get();
      final agentContracts = await db.select(db.agentContracts).get();
      final valueHistories = await db.select(db.valueHistories).get();
      final caHistories = await db.select(db.currentAbilityHistories).get();

      expect(players, hasLength(4800));
      expect(faces, hasLength(4800));
      expect(countries, hasLength(208));
      expect(clubContracts, hasLength(4800));
      expect(valueHistories, hasLength(4800));
      expect(caHistories, hasLength(4800));
      expect(agentContracts.length, lessThanOrEqualTo(4800));

      // Her kulüpte tam 25 oyuncu olmalı.
      final byClub = <int, int>{};
      for (final player in players) {
        final clubId = player.clubId!;
        byClub[clubId] = (byClub[clubId] ?? 0) + 1;
      }
      expect(byClub, hasLength(192));
      expect(byClub.values.every((count) => count == 25), isTrue);

      // PID ve yüz eşleşmeleri birebir olmalı.
      final playerIds = players.map((p) => p.id).toSet();
      expect(faces.map((f) => f.playerId).toSet(), playerIds);
      expect(players.map((p) => p.uid).toSet(), hasLength(4800));

      // Milliyet ve detaylı pozisyon alanları dolu olmalı.
      expect(players.every((p) => p.nationality != null), isTrue);
      expect(players.every((p) => p.positionsDesc != null), isTrue);
      expect(players.every((p) => p.marketValue > 0), isTrue);

      // Maaş, 6 katına çıkarılmış piyasa değerinden (değer / 200) türetilir.
      final playersById = {for (final player in players) player.id: player};
      for (final contract in clubContracts) {
        final player = playersById[contract.playerId]!;
        final expected = (player.marketValue / 200).round();
        expect(contract.weeklySalary, expected < 500 ? 500 : expected);
      }
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
