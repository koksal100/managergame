import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:drift/drift.dart';
import '../../../../core/providers/database_provider.dart';
import '../../../../core/providers/game_date_provider.dart';
import '../../../../core/providers/repository_providers.dart';
import '../../../players/domain/services/player_growth_service.dart';
import '../../../transfers/domain/services/transfer_engine.dart';
import '../../domain/services/simulation_service.dart';
import '../../../office/providers/office_provider.dart';
import '../../../agents/providers/agent_provider.dart';

final simulationServiceProvider = Provider<SimulationService>((ref) {
  final database = ref.watch(appDatabaseProvider);
  return SimulationService(
    matchRepository: ref.watch(matchRepositoryProvider),
    performanceRepository: ref.watch(performanceRepositoryProvider),
    clubRepository: ref.watch(clubRepositoryProvider),
    playerRepository: ref.watch(playerRepositoryProvider),
    playerGrowthService: PlayerGrowthService(database),
    officeRepository: ref.watch(officeRepositoryProvider),
    agentRepository: ref.watch(agentRepositoryProvider),
  );
});

final tickerMatchesProvider = FutureProvider<List<String>>((ref) async {
  final database = ref.watch(appDatabaseProvider);
  final currentGameTime = ref.watch(gameDateProvider);
  final currentSeason = currentGameTime.season;
  final currentWeek = currentGameTime.week;

  final clubRepo = ref.watch(clubRepositoryProvider);
  final clubsResult = await clubRepo.getClubs();

  final clubsMap = clubsResult.fold(
    (l) => <int, String>{},
    (r) => {for (var c in r) c.id: c.name},
  );

  final targetWeek = currentWeek > 1 ? currentWeek - 1 : 1;
  final matchRepo = ref.watch(matchRepositoryProvider);
  final allMatches = await matchRepo.getMatchesByWeek(
    currentSeason,
    targetWeek,
  );
  final playedMatches = allMatches.where((m) => m.isPlayed).toList()..shuffle();

  final matchMessages = playedMatches.take(20).map((m) {
    final homeName = clubsMap[m.homeClubId] ?? '?';
    final awayName = clubsMap[m.awayClubId] ?? '?';
    return '${homeName.toUpperCase()} ${m.homeScore}-${m.awayScore} ${awayName.toUpperCase()}';
  }).toList();

  if (!TransferEngine.isTransferWindow(currentWeek)) {
    return matchMessages;
  }

  int transferWindowStartWeek = currentWeek >= 29 ? 29 : 1;
  final recentTransfers =
      await (database.select(database.transfers)
            ..where((t) => t.season.equals(currentSeason))
            ..where((t) => t.week.isBiggerOrEqualValue(transferWindowStartWeek))
            ..orderBy([
              (t) => OrderingTerm(
                expression: t.feeAmount,
                mode: OrderingMode.desc,
              ),
              (t) => OrderingTerm(expression: t.week, mode: OrderingMode.desc),
            ])
            ..limit(30))
          .get();

  if (recentTransfers.isEmpty) {
    return matchMessages.isEmpty
        ? ['TRANSFER WINDOW OPEN', 'SCOUTING ACTIVE', 'MARKET MOVING']
        : matchMessages;
  }

  final playerIds = recentTransfers.map((t) => t.playerId).toSet().toList();
  final players = playerIds.isEmpty
      ? <dynamic>[]
      : await (database.select(
          database.players,
        )..where((p) => p.id.isIn(playerIds))).get();
  final playerMap = {for (final p in players) p.id: p};

  final transferMessages = recentTransfers.map((t) {
    final player = playerMap[t.playerId];
    final fromName = clubsMap[t.fromClubId] ?? '?';
    final toName = clubsMap[t.toClubId] ?? '?';
    final playerName = player?.name ?? 'UNKNOWN PLAYER';
    final feeText = _formatTickerCurrency(t.feeAmount.toInt());
    return '$playerName $fromName > $toName $feeText';
  }).toList();

  const interludeMessages = [
    'TRANSFER WINDOW OPEN',
    'PREPARE YOUR TEAM',
    'SCOUTING ACTIVE',
    'MARKET MOVING FAST',
  ];

  final mixed = <String>[];
  for (int i = 0; i < transferMessages.length; i++) {
    mixed.add(transferMessages[i]);
    if ((i + 1) % 10 == 0) {
      final interludeIndex = (((i + 1) ~/ 10) - 1) % interludeMessages.length;
      mixed.add(interludeMessages[interludeIndex]);
    }
  }

  if (mixed.isEmpty) {
    return matchMessages.isEmpty ? interludeMessages : matchMessages;
  }

  return mixed;
});

String _formatTickerCurrency(int value) {
  if (value >= 1000000) {
    return '€${(value / 1000000).toStringAsFixed(1)}M';
  }
  if (value >= 1000) {
    return '€${(value / 1000).toStringAsFixed(0)}K';
  }
  return '€$value';
}
