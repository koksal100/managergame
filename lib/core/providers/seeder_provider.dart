import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'database_provider.dart';
import '../seeder/game_seeder.dart';

final gameSeederProvider = Provider<GameSeeder>((ref) {
  final database = ref.watch(appDatabaseProvider);
  return GameSeeder(database);
});

final initializationProvider = FutureProvider<void>((ref) async {
  final seeder = ref.watch(gameSeederProvider);
  // Simple check: if no countries, assume empty and seed
  final countries = await seeder.database
      .select(seeder.database.countries)
      .get();
  if (countries.isEmpty) {
    await seeder.seed();
    await seeder.seedFixtures();
  } else {
    // Ensure fixtures are seeded even if DB exists
    await seeder.seedFixtures();
    // Ensure user agent exists for upgraded saves
    await seeder.seedUserAgent();
  }

  // Eski sürümde pozisyon eşlemesi eksik olduğu için tüm satın alma
  // ihtiyaçları yanlışlıkla "DEF" olarak üretilmişti. Böyle bir kayıt varsa
  // ihtiyaçları ve bekleyen teklifleri temizle; bir sonraki simülasyonda
  // doğru pozisyonlarla yeniden üretilecekler.
  final needs = await seeder.database
      .select(seeder.database.transferNeeds)
      .get();
  final buyNeeds = needs.where((need) => need.type == 'buy').toList();
  if (buyNeeds.length > 10 &&
      buyNeeds.every((need) => need.targetPosition == 'DEF')) {
    await seeder.database.delete(seeder.database.transferNeeds).go();
    await seeder.database.delete(seeder.database.transferOffers).go();
  }
});
