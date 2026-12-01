import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
// Import tables
import '../../features/office/domain/entities/office_staff.dart';
import '../../features/players/data/datasources/tables/players_table.dart';
import '../../features/players/data/datasources/tables/player_faces_table.dart';
import '../../features/clubs/data/datasources/tables/clubs_table.dart';
import '../../features/agents/data/datasources/tables/agents_table.dart';
import '../../features/leagues/data/datasources/tables/leagues_table.dart';
import '../../features/contracts/data/datasources/tables/agent_contracts_table.dart';
import '../../features/contracts/data/datasources/tables/club_contracts_table.dart';
import '../../features/transfers/data/datasources/tables/transfers_table.dart';
import '../../features/transfers/data/datasources/tables/transfer_needs_table.dart';
import '../../features/transfers/data/datasources/tables/transfer_offers_table.dart';
import '../../features/players/data/datasources/tables/value_histories_table.dart';
import '../../features/players/data/datasources/tables/current_ability_histories_table.dart';
import '../../features/relationships/data/datasources/tables/relationships_table.dart';
import '../../features/countries/data/datasources/tables/countries_table.dart';

import '../../features/matches/data/datasources/tables/matches_table.dart';
import '../../features/performances/data/datasources/tables/performances_table.dart';
import '../../features/office/data/datasources/tables/agent_staffs_table.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    Players,
    PlayerFaces,
    Clubs,
    Agents,
    Leagues,
    AgentContracts,
    ClubContracts,
    AgentStaffs,
    Transfers,
    TransferNeeds,
    TransferOffers,
    ValueHistories,
    CurrentAbilityHistories,
    Relationships,
    Countries,
    Matches,
    Performances,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  /// Testlerde bellek içi veritabanı ile çalışmak için.
  AppDatabase.forTesting(QueryExecutor executor) : super(executor);

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) async {
      await m.createAll();
    },
    onUpgrade: (m, from, to) async {
      // Geliştirme aşaması: şema değişince temiz bir seed ile başla.
      // Veri kaybı istemiyorsan burayı gerçek migration'a çevir.
      await m.database.customStatement('PRAGMA foreign_keys = OFF');
      for (final table in allTables) {
        await m.database.customStatement(
          'DROP TABLE IF EXISTS "${table.actualTableName}"',
        );
      }
      await m.createAll();
      await m.database.customStatement('PRAGMA foreign_keys = ON');
    },
  );
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'db.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
