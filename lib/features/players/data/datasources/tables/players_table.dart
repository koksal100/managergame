import 'package:drift/drift.dart';
import '../../../../clubs/data/datasources/tables/clubs_table.dart';
import '../../../../agents/data/datasources/tables/agents_table.dart';

class Players extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  IntColumn get age => integer()();
  // Foreign Key definitions:
  IntColumn get clubId => integer().nullable().references(Clubs, #id)();
  IntColumn get agentId => integer().nullable().references(Agents, #id)();
  TextColumn get position => text()();
  RealColumn get ca => real()(); // Current Ability
  IntColumn get pa => integer()(); // Potential Ability
  IntColumn get reputation => integer()();
  IntColumn get marketValue => integer()();

  // Seed/source identity and extra player data (all nullable for backwards
  // compatibility with manually created players).
  IntColumn get uid => integer().nullable()();
  IntColumn get nationalityId => integer().nullable()();
  TextColumn get nationality => text().nullable()();
  TextColumn get positionsDesc => text().nullable()();
  RealColumn get attack => real().nullable()();
  RealColumn get defense => real().nullable()();
  RealColumn get physical => real().nullable()();
  RealColumn get goalkeeping => real().nullable()();

  @override
  List<Set<Column>> get uniqueKeys => [
    {uid},
  ];
}
