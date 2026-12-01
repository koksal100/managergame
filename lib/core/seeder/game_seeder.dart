import 'dart:convert';
import 'dart:math';
import 'package:flutter/services.dart' show rootBundle;
import 'package:drift/drift.dart';
import '../database/app_database.dart';
import '../../features/players/domain/services/player_value_calculator.dart';
import 'dtos.dart';

class GameSeeder {
  final AppDatabase database;
  final Random _random = Random();
  final Future<String> Function(String path)? _assetLoader;

  GameSeeder(this.database, {Future<String> Function(String path)? assetLoader})
    : _assetLoader = assetLoader;

  // Cache for agents to assign to players
  List<AgentsCompanion> _cachedAgents = [];

  static const String _playersSeedPath = 'assets/data/players_seed.json';

  Future<void> seed() async {
    // 1. Load JSONs
    final countriesJson = await _loadJson('assets/data/countries.json');
    final nationsJson = await _loadJson('assets/data/nations.json');
    final leaguesJson = await _loadJson('assets/data/leagues.json');
    final teamsJson = await _loadJson('assets/data/teams.json');

    final countryDTOs = (countriesJson as List)
        .map((e) => CountryDTO.fromJson(e))
        .toList();
    final leagueDTOs = (leaguesJson as List)
        .map((e) => LeagueDTO.fromJson(e))
        .toList();
    final teamDTOs = (teamsJson as List)
        .map((e) => TeamDTO.fromJson(e))
        .toList();

    // 2. Seed Countries (league countries first, then all player nations)
    await _seedCountries(countryDTOs);
    await _seedMissingNations(nationsJson as List<dynamic>);

    // 3. Seed Agents (Rivals) & User - BEFORE Players
    await _seedAgents(); // Populates _cachedAgents
    await seedUserAgent();

    // 4. Seed Leagues, Clubs and the prepared player dataset.
    await database.transaction(() async {
      final clubIds = await _seedLeaguesAndClubs(leagueDTOs, teamDTOs);
      await _seedPlayers(clubIds);
    });
  }

  Future<void> _seedAgents() async {
    // Check if we already seeded rivals (check ID 2)
    final existingRival = await (database.select(
      database.agents,
    )..where((tbl) => tbl.id.equals(2))).getSingleOrNull();

    if (existingRival != null) {
      // If already seeded, load into cache for player assignment
      final allAgents = await database.select(database.agents).get();
      _cachedAgents = allAgents
          .map(
            (a) => AgentsCompanion(
              id: Value(a.id),
              name: Value(a.name),
              reputation: Value(a.reputation),
            ),
          )
          .toList();
      return;
    }

    final agentsJson = await _loadJson('assets/data/agents.json');
    final List<dynamic> agentsList = agentsJson as List;
    final List<AgentsCompanion> newAgents = [];

    int currentId = 2; // Start from ID 2 (ID 1 is User)

    for (var agentData in agentsList) {
      final name = agentData['name'];
      final reputation = agentData['reputation'] as int;

      final level = (reputation / 5).clamp(1, 60).toInt();
      final balance = (reputation * 100000.0) + (_random.nextInt(5000000));
      final negotiation = (reputation / 10).round() + _random.nextInt(5);
      final scouting = (reputation / 10).round() + _random.nextInt(5);

      final companion = AgentsCompanion(
        id: Value(currentId),
        name: Value(name),
        balance: Value(balance),
        reputation: Value(reputation),
        negotiationSkill: Value(negotiation.clamp(1, 20)),
        scoutingSkill: Value(scouting.clamp(1, 20)),
        level: Value(level),
      );

      newAgents.add(companion);
      currentId++;
    }

    // Batch Insert
    await database.batch((batch) {
      batch.insertAll(database.agents, newAgents);
    });

    _cachedAgents = newAgents;
  }

  Future<void> seedUserAgent() async {
    final userAgent = await (database.select(
      database.agents,
    )..where((tbl) => tbl.id.equals(1))).getSingleOrNull();
    if (userAgent == null) {
      await database
          .into(database.agents)
          .insert(
            AgentsCompanion(
              id: const Value(1),
              name: const Value("Player One"),
              balance: const Value(0.0),
              reputation: const Value(0),
              negotiationSkill: const Value(10), // Base stats
              scoutingSkill: const Value(10),
              level: const Value(1),
            ),
          );
    }
  }

  Future<dynamic> _loadJson(String path) async {
    final String response = _assetLoader != null
        ? await _assetLoader(path)
        : await rootBundle.loadString(path);
    return json.decode(response);
  }

  Future<void> _seedCountries(List<CountryDTO> dtos) async {
    await database.batch((batch) {
      batch.insertAll(
        database.countries,
        dtos
            .map(
              (dto) => CountriesCompanion(
                name: Value(dto.name),
                code: Value(dto.code),
                reputation: Value(dto.reputation),
              ),
            )
            .toList(),
      );
    });
  }

  /// Lig ülkeleri dışında kalan oyuncu milliyetlerini de `countries` tablosuna
  /// ekler. Böylece milliyet seçimleri/ülke listeleri tüm veri setini kapsar.
  Future<void> _seedMissingNations(List<dynamic> nations) async {
    final existing = await database.select(database.countries).get();
    final knownNames = existing.map((country) => country.name).toSet();

    final additions = <CountriesCompanion>[];
    for (final raw in nations) {
      final nation = raw as Map<String, dynamic>;
      final name = nation['name'] as String;
      if (knownNames.contains(name)) continue;

      final letters = name.replaceAll(RegExp(r'[^A-Za-z]'), '').toUpperCase();
      final code = letters.padRight(3, 'X').substring(0, 3);

      additions.add(
        CountriesCompanion(
          name: Value(name),
          code: Value(code),
          reputation: const Value(0),
        ),
      );
    }

    if (additions.isEmpty) return;
    await database.batch((batch) {
      batch.insertAll(database.countries, additions);
    });
  }

  /// Returns a map of club name -> database id.
  Future<Map<String, int>> _seedLeaguesAndClubs(
    List<LeagueDTO> leagues,
    List<TeamDTO> teams,
  ) async {
    final clubIds = <String, int>{};

    for (var leagueDto in leagues) {
      // Find Country ID
      final country =
          await (database.select(database.countries)
                ..where((tbl) => tbl.name.equals(leagueDto.nationality)))
              .getSingleOrNull();

      if (country == null) continue;

      // Create League
      final leagueId = await database
          .into(database.leagues)
          .insert(
            LeaguesCompanion(
              name: Value(leagueDto.name),
              countryId: Value(country.id),
              reputation: Value(leagueDto.reputation),
            ),
          );

      // Create Clubs for this League
      for (var teamName in leagueDto.teamNames) {
        // Find matching team details or use default
        var teamDetail = teams.firstWhere(
          (t) => t.name == teamName,
          orElse: () => TeamDTO(
            name: teamName,
            reputation: (leagueDto.reputation * 0.9).toInt(),
            wageBudget: 10000000,
            transferBudget: 5000000,
          ),
        );

        final clubId = await database
            .into(database.clubs)
            .insert(
              ClubsCompanion(
                name: Value(teamDetail.name),
                leagueId: Value(leagueId),
                reputation: Value(teamDetail.reputation),
                wageBudget: Value(teamDetail.wageBudget),
                transferBudget: Value(teamDetail.transferBudget),
              ),
            );

        clubIds[teamDetail.name] = clubId;
      }
    }

    return clubIds;
  }

  Future<void> _seedPlayers(Map<String, int> clubIds) async {
    final seedJson = await _loadJson(_playersSeedPath);
    final List<dynamic> records = seedJson as List;
    final now = DateTime.now();

    final players = <PlayersCompanion>[];
    final faces = <PlayerFacesCompanion>[];
    final clubContracts = <ClubContractsCompanion>[];
    final agentContracts = <AgentContractsCompanion>[];
    final valueHistories = <ValueHistoriesCompanion>[];
    final caHistories = <CurrentAbilityHistoriesCompanion>[];

    var nextPlayerId = 1;

    for (final raw in records) {
      final record = raw as Map<String, dynamic>;
      final clubName = record['club'] as String;
      final clubId = clubIds[clubName];
      if (clubId == null) {
        throw StateError('Seed oyuncusunun kulübü bulunamadı: $clubName');
      }

      final uid = record['uid'] as int;
      final age = record['age'] as int;
      final ca = (record['ca'] as num).toDouble();
      final pa = record['pa'] as int;
      final position = record['position'] as String;

      final marketValue = PlayerValueCalculator.calculateMarketValue(
        ca,
        age,
        position,
        pa: pa,
      );

      final playerId = nextPlayerId++;

      final assignedAgentId = _pickAgentId(ca.round());

      players.add(
        PlayersCompanion(
          id: Value(playerId),
          name: Value(record['name'] as String),
          age: Value(age),
          clubId: Value(clubId),
          agentId: Value(assignedAgentId),
          position: Value(position),
          ca: Value(ca),
          pa: Value(pa),
          reputation: Value(ca.round()),
          marketValue: Value(marketValue),
          uid: Value(uid),
          nationalityId: Value(record['nationId'] as int),
          nationality: Value(record['nationality'] as String),
          positionsDesc: Value(record['positionsDesc'] as String),
          attack: Value((record['attack'] as num).toDouble()),
          defense: Value((record['defense'] as num).toDouble()),
          physical: Value((record['physical'] as num).toDouble()),
          goalkeeping: Value((record['goalkeeping'] as num).toDouble()),
        ),
      );

      faces.add(
        PlayerFacesCompanion(
          playerId: Value(playerId),
          skinTone: Value(record['skinTone'] as String),
          faceType: Value(record['faceType'] as String),
          chinType: Value(record['chinType'] as String),
          faceBuild: Value(record['faceBuild'] as String),
          eyeShape: Value(record['eyeShape'] as String),
          eyeSpacing: Value(record['eyeSpacing'] as String),
          eyebrowType: Value(record['eyebrowType'] as String),
          noseType: Value(record['noseType'] as String),
          mouthType: Value(record['mouthType'] as String),
          earType: Value(record['earType'] as String),
          hairStyle: Value(record['hairStyle'] as String),
          hairColor: Value(record['hairColor'] as String),
          beardType: Value(record['beardType'] as String),
          beardColor: Value(record['beardColor'] as String),
          bodyBuild: Value(record['bodyBuild'] as String),
          freckles: Value(record['freckles'] as String),
          eyeColor: Value(record['eyeColor'] as String),
          mole: Value(record['mole'] as String?),
          scar: Value(record['scar'] as String?),
        ),
      );

      // --- CONTRACT GENERATION ---
      final contractRandom = Random(uid);
      final weeklySalary = max(500, (marketValue / 200).round());
      final contractYears = 1 + contractRandom.nextInt(5);
      final endDate = now.add(Duration(days: 365 * contractYears));

      clubContracts.add(
        ClubContractsCompanion(
          clubId: Value(clubId),
          playerId: Value(playerId),
          weeklySalary: Value(weeklySalary),
          startDate: Value(now),
          endDate: Value(endDate),
          status: const Value('active'),
          releaseClause: Value((marketValue * 1.5).round()),
        ),
      );

      if (assignedAgentId != null) {
        agentContracts.add(
          AgentContractsCompanion(
            agentId: Value(assignedAgentId),
            playerId: Value(playerId),
            startDate: Value(now),
            endDate: Value(now.add(const Duration(days: 365 * 2))),
            feePercentage: const Value(10.0),
            wage: const Value(0.0),
            releaseClause: const Value(0.0),
            status: const Value('Active'),
          ),
        );
      }

      valueHistories.add(
        ValueHistoriesCompanion(
          playerId: Value(playerId),
          season: const Value(1),
          week: const Value(1),
          value: Value(marketValue.toDouble()),
        ),
      );

      caHistories.add(
        CurrentAbilityHistoriesCompanion(
          playerId: Value(playerId),
          season: const Value(1),
          week: const Value(1),
          ca: Value(ca),
        ),
      );
    }

    await _insertChunked(database.players, players);
    await _insertChunked(database.playerFaces, faces);
    await _insertChunked(database.clubContracts, clubContracts);
    await _insertChunked(database.agentContracts, agentContracts);
    await _insertChunked(database.valueHistories, valueHistories);
    await _insertChunked(database.currentAbilityHistories, caHistories);
  }

  Future<void> _insertChunked<T extends Object>(
    TableInfo table,
    List<Insertable<T>> rows, {
    int chunkSize = 500,
  }) async {
    for (var i = 0; i < rows.length; i += chunkSize) {
      final end = min(i + chunkSize, rows.length);
      final chunk = rows.sublist(i, end);
      await database.batch((batch) {
        batch.insertAll(table, chunk);
      });
    }
  }

  /// Weighted random agent pick. Players prefer agents slightly better than
  /// themselves; ideal target is `agentRep == ca + 5`.
  int? _pickAgentId(int ca) {
    // 5% chance of no agent (free agent in terms of representation).
    if (_random.nextInt(100) < 5) return null;
    if (_cachedAgents.isEmpty) return null;

    final weights = <int, double>{};
    double totalWeight = 0;

    for (final agent in _cachedAgents) {
      final agentRep = agent.reputation.value;
      final distance = (agentRep - (ca + 5)).abs().toDouble();
      final weight = 100000.0 / pow(distance + 20.0, 2.0);
      weights[agent.id.value] = weight;
      totalWeight += weight;
    }

    final randomPoint = _random.nextDouble() * totalWeight;
    double currentSum = 0;

    for (final entry in weights.entries) {
      currentSum += entry.value;
      if (currentSum >= randomPoint) return entry.key;
    }

    return _cachedAgents.first.id.value;
  }

  Future<void> seedFixtures() async {
    final fixtureJson = await _loadJson('assets/data/fixture.json');
    final Map<String, dynamic> fixtureData =
        fixtureJson as Map<String, dynamic>;

    // Build Cache
    final clubs = await database.select(database.clubs).get();
    final clubCache = {for (var c in clubs) c.name: c.id};

    for (var weekStr in fixtureData.keys) {
      final week = int.tryParse(weekStr) ?? 0;
      if (week == 0) continue;

      // Check if week is seeded
      final existingMatches = await (database.select(
        database.matches,
      )..where((tbl) => tbl.week.equals(week))).get();
      if (existingMatches.isNotEmpty) {
        // Assume seeded or played
        continue;
      }

      final weekData = fixtureData[weekStr];
      if (weekData['type'] == 'Match Week' ||
          weekData['type'] == 'League Match') {
        final matchesMap = weekData['matches'] as Map<String, dynamic>;

        List<MatchesCompanion> newMatches = [];
        for (var leagueName in matchesMap.keys) {
          final matches = matchesMap[leagueName] as List;
          for (var m in matches) {
            final homeName = m['home'];
            final awayName = m['away'];
            final homeId = clubCache[homeName];
            final awayId = clubCache[awayName];

            if (homeId != null && awayId != null) {
              newMatches.add(
                MatchesCompanion(
                  homeClubId: Value(homeId),
                  awayClubId: Value(awayId),
                  season: Value(1), // Default Season 1
                  week: Value(week),
                  isPlayed: Value(false),
                  homeScore: const Value(null),
                  awayScore: const Value(null),
                ),
              );
            }
          }
        }

        if (newMatches.isNotEmpty) {
          await database.batch((batch) {
            batch.insertAll(database.matches, newMatches);
          });
        }
      }
    }
  }
}
