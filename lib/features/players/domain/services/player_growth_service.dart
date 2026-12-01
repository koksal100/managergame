import 'package:drift/drift.dart';
import '../../../../core/database/app_database.dart';
import 'player_value_calculator.dart';

class PlayerGrowthService {
  final AppDatabase database;

  PlayerGrowthService(this.database);

  /// Run player growth cycle if applicable for the current week.
  Future<void> processGrowthCycle(int season, int currentWeek) async {
    if (currentWeek <= 1) {
      return;
    }

    final players = await database.select(database.players).get();
    final performances =
        await (database.select(database.performances)
              ..where((p) => p.season.equals(season))
              ..where((p) => p.week.isSmallerThanValue(currentWeek)))
            .get();

    final Map<int, List<int>> weeksByPlayer = {};
    for (var p in performances) {
      weeksByPlayer.putIfAbsent(p.playerId, () => []).add(p.week);
    }

    for (var player in players) {
      final playedWeeks = weeksByPlayer[player.id] ?? const <int>[];
      if (playedWeeks.isEmpty) {
        continue;
      }

      final recencyWindow = _recencyWindowForAge(player.age);
      final requiredMatches = _requiredMatchesForAge(player.age);
      final lastPlayedWeek = playedWeeks.reduce((a, b) => a > b ? a : b);
      final weeksSinceLastMatch = currentWeek - lastPlayedWeek;
      final windowStart = currentWeek - recencyWindow;
      final recentMatches = playedWeeks
          .where((week) => week >= windowStart && week < currentWeek)
          .length;

      double change = 0.0;
      if (weeksSinceLastMatch <= recencyWindow &&
          recentMatches >= requiredMatches) {
        final recencyMultiplier =
            1.0 -
            (((weeksSinceLastMatch - 1).clamp(0, recencyWindow)) /
                (recencyWindow * 2));
        change = _growthRateForAge(player.age) * recencyMultiplier;
      }

      double newCa = player.ca + change;
      if (newCa > player.pa) newCa = player.pa.toDouble();
      if (newCa > 99) newCa = 99.0;

      if (change > 0) {
        final newVal = PlayerValueCalculator.calculateMarketValue(
          newCa,
          player.age,
          player.position,
          pa: player.pa,
        );

        await (database.update(
          database.players,
        )..where((t) => t.id.equals(player.id))).write(
          PlayersCompanion(
            ca: Value(newCa),
            marketValue: Value(newVal),
            reputation: Value(newCa.round()), // Rep synonymous with CA often
          ),
        );

        await database
            .into(database.currentAbilityHistories)
            .insert(
              CurrentAbilityHistoriesCompanion(
                playerId: Value(player.id),
                season: Value(season),
                week: Value(currentWeek),
                ca: Value(newCa),
              ),
            );

        await database
            .into(database.valueHistories)
            .insert(
              ValueHistoriesCompanion(
                playerId: Value(player.id),
                season: Value(season),
                week: Value(currentWeek),
                value: Value(newVal.toDouble()),
              ),
            );
      }
    }
  }

  int _recencyWindowForAge(int age) {
    if (age <= 18) return 3;
    if (age <= 21) return 4;
    if (age <= 24) return 5;
    if (age <= 27) return 6;
    if (age <= 30) return 7;
    return 8;
  }

  int _requiredMatchesForAge(int age) {
    if (age <= 18) return 1;
    if (age <= 21) return 2;
    if (age <= 24) return 2;
    if (age <= 27) return 3;
    if (age <= 30) return 3;
    return 4;
  }

  double _growthRateForAge(int age) {
    if (age <= 18) return 0.14;
    if (age <= 21) return 0.10;
    if (age <= 24) return 0.07;
    if (age <= 27) return 0.04;
    if (age <= 30) return 0.02;
    return 0.0;
  }
}
