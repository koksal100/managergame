import 'dart:convert';
import 'dart:math';
import 'package:flutter/services.dart';

import '../../../matches/domain/entities/match.dart';
import '../../../matches/domain/repositories/match_repository.dart';
import '../../../performances/domain/entities/performance.dart';
import '../../../performances/domain/repositories/performance_repository.dart';
import '../../../clubs/domain/repositories/club_repository.dart';
import '../../../players/domain/repositories/player_repository.dart';
import '../../../players/domain/services/player_growth_service.dart';
import '../../../office/domain/repositories/office_repository.dart';
import '../../../agents/domain/repositories/agent_repository.dart';

class SimulationService {
  final MatchRepository _matchRepository;
  final PerformanceRepository _performanceRepository;
  final ClubRepository _clubRepository; // Need to fetch clubs to map Name -> ID
  final PlayerRepository _playerRepository; // Need to fetch players for stats
  final PlayerGrowthService _playerGrowthService;
  final OfficeRepository _officeRepository;
  final AgentRepository _agentRepository;

  Map<String, dynamic>? _fixtureData;
  Map<String, int>? _clubIdCache;

  SimulationService({
    required MatchRepository matchRepository,
    required PerformanceRepository performanceRepository,
    required ClubRepository clubRepository,
    required PlayerRepository playerRepository,
    required PlayerGrowthService playerGrowthService,
    required OfficeRepository officeRepository,
    required AgentRepository agentRepository,
  }) : _matchRepository = matchRepository,
       _performanceRepository = performanceRepository,
       _clubRepository = clubRepository,
       _playerRepository = playerRepository,
       _playerGrowthService = playerGrowthService,
       _officeRepository = officeRepository,
       _agentRepository = agentRepository;

  static const Map<String, double> _goalPositionWeights = {
    'ST': 2.8,
    'FWD': 2.8,
    'AML': 2.1,
    'AMR': 2.1,
    'AMC': 2.0,
    'LW': 2.0,
    'RW': 2.0,
    'ML': 1.4,
    'MR': 1.4,
    'AM': 1.7,
    'MC': 1.2,
    'CM': 1.2,
    'DMC': 0.8,
    'DM': 0.8,
    'DC': 0.55,
    'CB': 0.55,
    'DL': 0.5,
    'DR': 0.5,
    'LB': 0.5,
    'RB': 0.5,
    'DEF': 0.55,
    'GK': 0.08,
  };

  static const Map<String, double> _assistPositionWeights = {
    'AMC': 2.4,
    'AML': 2.1,
    'AMR': 2.1,
    'LW': 2.0,
    'RW': 2.0,
    'AM': 2.0,
    'ML': 1.8,
    'MR': 1.8,
    'MC': 1.6,
    'CM': 1.6,
    'ST': 1.1,
    'FWD': 1.1,
    'DMC': 1.0,
    'DM': 1.0,
    'DL': 0.9,
    'DR': 0.9,
    'LB': 0.9,
    'RB': 0.9,
    'DC': 0.5,
    'CB': 0.5,
    'GK': 0.05,
  };

  Future<void> _loadFixtureIfNeeded() async {
    if (_fixtureData != null) return;
    final jsonString = await rootBundle.loadString('assets/data/fixture.json');
    _fixtureData = json.decode(jsonString);
  }

  Future<void> _buildClubIdCacheIfNeeded() async {
    if (_clubIdCache != null) return;
    _clubIdCache = {};

    // Fetch all clubs to build cache
    final result = await _clubRepository.getClubs();
    result.fold((failure) => null, (clubs) {
      for (var club in clubs) {
        _clubIdCache![club.name] = club.id;
      }
    });
  }

  Future<int?> _getClubId(String teamName) async {
    // 1. Check Cache
    if (_clubIdCache != null && _clubIdCache!.containsKey(teamName)) {
      return _clubIdCache![teamName];
    }

    // 2. Fetch if missing
    final result = await _clubRepository.searchClubs(teamName);
    return result.fold(
      (failure) {
        return null;
      },
      (clubs) {
        if (clubs.isNotEmpty) {
          // Exact match check
          final club = clubs.firstWhere(
            (c) => c.name == teamName,
            orElse: () => clubs.first,
          );
          if (_clubIdCache != null) _clubIdCache![teamName] = club.id;
          return club.id;
        }
        return null;
      },
    );
  }

  Future<void> simulateWeek(int season, int week) async {
    await _loadFixtureIfNeeded();
    await _buildClubIdCacheIfNeeded();

    final weekKey = week.toString();
    if (_fixtureData == null || !_fixtureData!.containsKey(weekKey)) {
      return;
    }

    final weekData = _fixtureData![weekKey];
    final type = weekData['type'];

    if (type == "Match Week" || type == "League Match") {
      await _simulateMatches(season, week, weekData['matches']);

      // --- STAFF COST DEDUCTION (User Agent ID 1) ---
      // Calculate total cost
      final staffResult = await _officeRepository.getStaff(1);
      staffResult.fold((l) => null, (staffList) async {
        int totalCost = staffList.fold(0, (sum, s) => sum + s.totalWeeklyCost);
        if (totalCost > 0) {
          // Fetch agent to get current balance
          final agentResult = await _agentRepository.getAgentById(1);
          agentResult.fold((l) => null, (agent) async {
            final newBalance = agent.balance - totalCost;
            await _agentRepository.updateAgent(
              agent.copyWith(balance: newBalance),
            );
          });
        }
      });
    }
  }

  Future<void> _simulateMatches(
    int season,
    int week,
    Map<String, dynamic> leagueMatches,
  ) async {
    final random = Random();

    // Step 0: Check for Existing Unplayed Matches (Seeded Fixtures)
    List<Match> existingMatches = await _matchRepository.getMatchesByWeek(
      season,
      week,
    );
    List<Match> matchesToProcess = [];

    if (existingMatches.isNotEmpty) {
      List<Match> updatedMatches = [];

      for (var match in existingMatches) {
        if (!match.isPlayed) {
          final updatedMatch = Match(
            id: match.id,
            homeClubId: match.homeClubId,
            awayClubId: match.awayClubId,
            homeScore: _simulateScore(random),
            awayScore: _simulateScore(random),
            season: match.season,
            week: match.week,
            isPlayed: true,
          );
          updatedMatches.add(updatedMatch);
          matchesToProcess.add(updatedMatch);
        } else {
          matchesToProcess.add(
            match,
          ); // Already played, just add to processing list for performers
        }
      }

      if (updatedMatches.isNotEmpty) {
        await _matchRepository.updateMatches(updatedMatches);
      }
    } else {
      // Step 1: Fallback - Generate Match objects (If not seeded)

      List<Match> preparedMatches = [];
      for (final leagueName in leagueMatches.keys) {
        final matches = List<Map<String, dynamic>>.from(
          leagueMatches[leagueName],
        );

        for (final matchPair in matches) {
          final homeTeamName = matchPair['home'];
          final awayTeamName = matchPair['away'];

          final homeId = await _getClubId(homeTeamName);
          final awayId = await _getClubId(awayTeamName);

          if (homeId != null && awayId != null) {
            preparedMatches.add(
              Match(
                id: 0,
                homeClubId: homeId,
                awayClubId: awayId,
                homeScore: _simulateScore(random),
                awayScore: _simulateScore(random),
                season: season,
                week: week,
                isPlayed: true,
              ),
            );
          }
        }
      }

      // Step 2: Batch Save Matches
      if (preparedMatches.isNotEmpty) {
        await _matchRepository.saveMatches(preparedMatches);

        // Fetch back to get IDs
        matchesToProcess = await _matchRepository.getMatchesByWeek(
          season,
          week,
        );
      }
    }

    // Step 4: Generate Performances
    List<Performance> preparedPerformances = [];

    for (final match in matchesToProcess) {
      // Only generate stats if we just played it (or if performances missing? check later)
      // For now, assume if isPlayed is true, we should have generated stats.
      // But if we just updated it, we definitely need stats.
      // If it was ALREADY played, we shouldn't regenerate stats.

      // Check if we updated this match?
      // Logic: If 'existingMatches' was used, we only generate stats for the ones we updated.
      // Simplify: Generate stats only if PERFORMANCES DON'T EXIST?
      // Or simpler: Only generate for matches we just simulated (updatedMatches or preparedMatches).

      // Let's filter matchesToProcess to only those we handled.
      // Note: For simplicity in this edit, I will regenerate checks.
      // Actually, if I just updated the score, I MUST generate performance stats now.
      // If it was already played, performances exist.

      // So:
      bool needsStats = true;
      // If it came from `existingMatches` AND `isPlayed` was ALREADY true, skip.
      if (existingMatches.any((em) => em.id == match.id && em.isPlayed)) {
        needsStats = false;
      }

      if (needsStats) {
        // Generate stats for Home Team
        final homePlayers = await _getBest11(match.homeClubId);
        _distributeStats(
          preparedPerformances,
          homePlayers,
          match.id,
          match.homeScore!,
          random,
          season,
          week,
        );

        // Generate stats for Away Team
        final awayPlayers = await _getBest11(match.awayClubId);
        _distributeStats(
          preparedPerformances,
          awayPlayers,
          match.id,
          match.awayScore!,
          random,
          season,
          week,
        );
      }
    }

    // Step 5: Batch Save Performances
    if (preparedPerformances.isNotEmpty) {
      await _performanceRepository.savePerformances(preparedPerformances);
    }

    // Step 6: Process Player Growth (if applicable)
    await _playerGrowthService.processGrowthCycle(season, week);
  }

  void _distributeStats(
    List<Performance> performances,
    List<dynamic> players,
    int matchId,
    int teamGoals,
    Random r,
    int season,
    int week,
  ) {
    if (players.isEmpty) return;

    // Track goals and assists
    Map<int, int> playerGoals = {for (var p in players) p.id: 0};
    Map<int, int> playerAssists = {for (var p in players) p.id: 0};

    // Distribute goals and assists
    for (int i = 0; i < teamGoals; i++) {
      // 1. Goal Scorer
      final scorer = _pickWeightedPlayer(
        players,
        r,
        playerGoals,
        _goalPositionWeights,
        baseAbilityFactor: 0.018,
        streakBonus: 0.45,
      );
      playerGoals[scorer.id] = playerGoals[scorer.id]! + 1;

      // 2. Assist (70% chance)
      if (r.nextDouble() < 0.7 && players.length > 1) {
        final assister = _pickWeightedPlayer(
          players.where((p) => p.id != scorer.id).toList(),
          r,
          playerAssists,
          _assistPositionWeights,
          baseAbilityFactor: 0.012,
          streakBonus: 0.2,
        );

        playerAssists[assister.id] = playerAssists[assister.id]! + 1;
      }
    }

    for (var player in players) {
      final goals = playerGoals[player.id]!;
      final assists = playerAssists[player.id]!;

      performances.add(
        Performance(
          id: 0,
          matchId: matchId,
          playerId: player.id,
          minutesPlayed: 90,
          goals: goals,
          assists: assists,
          yellowCards: r.nextInt(20) == 0 ? 1 : 0,
          redCards: 0,
          rating:
              6.0 +
              r.nextDouble() * 4.0 +
              (goals * 0.5) +
              (assists * 0.3), // Bonus rating
          season: season,
          week: week,
        ),
      );
    }
  }

  int _simulateScore(Random r) {
    // Weights: 0 (30%), 1 (30%), 2 (20%), 3 (10%), 4+ (10%)
    final roll = r.nextInt(100);
    if (roll < 30) return 0;
    if (roll < 60) return 1;
    if (roll < 80) return 2;
    if (roll < 90) return 3;
    return 3 + r.nextInt(3);
  }

  Future<List<dynamic>> _getBest11(int clubId) async {
    final result = await _playerRepository.getPlayersByClubId(clubId);
    return result.fold((failure) => [], (players) {
      // Sort by CA (Current Ability) descending
      // Assuming implementation already sorts by CA (checking PlayerRepositoryImpl: yes strictly creates secondary sort by CA)
      // But to be sure:
      players.sort((a, b) => b.ca.compareTo(a.ca));
      return players.take(11).toList();
    });
  }

  dynamic _pickWeightedPlayer(
    List<dynamic> players,
    Random r,
    Map<int, int> eventCounts,
    Map<String, double> positionWeights, {
    required double baseAbilityFactor,
    required double streakBonus,
  }) {
    if (players.length == 1) return players.first;

    final weights = <double>[];
    double totalWeight = 0;

    for (final player in players) {
      final positionWeight = positionWeights[player.position] ?? 1.0;
      final abilityWeight = 1.0 + (player.ca * baseAbilityFactor);
      final momentumWeight =
          1.0 + ((eventCounts[player.id] ?? 0) * streakBonus);
      final total = positionWeight * abilityWeight * momentumWeight;
      weights.add(total);
      totalWeight += total;
    }

    double roll = r.nextDouble() * totalWeight;
    for (int i = 0; i < players.length; i++) {
      roll -= weights[i];
      if (roll <= 0) {
        return players[i];
      }
    }

    return players.last;
  }
}
