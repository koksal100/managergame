import 'package:drift/drift.dart';
import 'players_table.dart';

/// Oyuncunun piksel-art yüzünü çizmek için gereken fiziksel özellikler.
/// `assets/drawFaces.py` içindeki CSV kolonlarıyla 1:1 eşleşir.
class PlayerFaces extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get playerId => integer().references(Players, #id)();

  TextColumn get skinTone => text()();
  TextColumn get faceType => text()();
  TextColumn get chinType => text()();
  TextColumn get faceBuild => text()();
  TextColumn get eyeShape => text()();
  TextColumn get eyeSpacing => text()();
  TextColumn get eyebrowType => text()();
  TextColumn get noseType => text()();
  TextColumn get mouthType => text()();
  TextColumn get earType => text()();
  TextColumn get hairStyle => text()();
  TextColumn get hairColor => text()();
  TextColumn get beardType => text()();
  TextColumn get beardColor => text()();
  TextColumn get bodyBuild => text()();
  TextColumn get freckles => text()();
  TextColumn get eyeColor => text()();
  TextColumn get mole => text().nullable()();
  TextColumn get scar => text().nullable()();

  @override
  List<Set<Column>> get uniqueKeys => [
    {playerId},
  ];
}
