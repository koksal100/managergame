import 'dart:math';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/database/app_database.dart';
import '../../../../core/providers/database_provider.dart';
import '../../agents/domain/services/agency_progression_service.dart';
import '../../players/domain/services/player_value_calculator.dart';
import '../../transfers/domain/services/transfer_engine.dart';

final weeklyDecisionServiceProvider = Provider<WeeklyDecisionService>((ref) {
  return WeeklyDecisionService(ref.watch(appDatabaseProvider));
});

enum WeeklyDecisionCategory {
  finance,
  playerDevelopment,
  playerRelationship,
  clubRelationship,
  reputation,
  riskManagement,
}

enum DecisionSeasonPhase { earlySeason, midSeason, seasonRunIn }

class WeeklyDecisionService {
  WeeklyDecisionService(this.database);

  final AppDatabase database;
  final Random _random = Random();

  static const String _lastCategoryKey = 'weekly_decision_last_category';

  Future<WeeklyDecision?> maybeGenerateDecision(int season, int week) async {
    if (TransferEngine.isTransferWindow(week)) return null;
    if (_random.nextDouble() > 0.69) return null;

    final userAgent = await (database.select(
      database.agents,
    )..where((t) => t.id.equals(1))).getSingleOrNull();
    if (userAgent == null) return null;

    final managedPlayers = await (database.select(
      database.players,
    )..where((t) => t.agentId.equals(1))).get();

    final player = managedPlayers.isEmpty
        ? null
        : managedPlayers[_random.nextInt(managedPlayers.length)];
    final club = player?.clubId == null
        ? null
        : await (database.select(
            database.clubs,
          )..where((t) => t.id.equals(player!.clubId!))).getSingleOrNull();

    final phase = _resolvePhase(week);
    final templates = _buildTemplatesForPhase(
      phase: phase,
      userAgent: userAgent,
      player: player,
      club: club,
      season: season,
      week: week,
    );
    if (templates.isEmpty) return null;

    final prefs = await SharedPreferences.getInstance();
    final lastCategoryName = prefs.getString(_lastCategoryKey);
    final lastCategory = WeeklyDecisionCategory.values.where((category) {
      return category.name == lastCategoryName;
    }).firstOrNull;

    var candidatePool = templates;
    final nonRepeating = templates
        .where((decision) => decision.category != lastCategory)
        .toList();
    if (nonRepeating.isNotEmpty) {
      candidatePool = nonRepeating;
    }

    final decision = candidatePool[_random.nextInt(candidatePool.length)];
    await prefs.setString(_lastCategoryKey, decision.category.name);
    return decision;
  }

  Future<void> applyDecisionOption(WeeklyDecisionOption option) async {
    final agent = await (database.select(
      database.agents,
    )..where((t) => t.id.equals(1))).getSingleOrNull();
    if (agent == null) return;

    final nextReputation = (agent.reputation + option.reputationDelta).clamp(
      0,
      100,
    );

    await (database.update(
      database.agents,
    )..where((t) => t.id.equals(1))).write(
      AgentsCompanion(
        balance: Value(agent.balance + option.balanceDelta),
        reputation: Value(nextReputation),
      ),
    );

    final progressionService = AgencyProgressionService(database);
    if (option.xpDelta != 0) {
      await progressionService.addXp(agentId: 1, amount: option.xpDelta);
    }

    if (option.playerId != null) {
      final player = await (database.select(
        database.players,
      )..where((t) => t.id.equals(option.playerId!))).getSingleOrNull();
      if (player != null) {
        final nextCa = (player.ca + option.playerCaDelta).clamp(
          1.0,
          player.pa.toDouble(),
        );
        final nextValue = PlayerValueCalculator.calculateMarketValue(
          nextCa,
          player.age,
          player.position,
          pa: player.pa,
        );
        await (database.update(
          database.players,
        )..where((t) => t.id.equals(player.id))).write(
          PlayersCompanion(
            ca: Value(nextCa),
            reputation: Value(nextCa.round()),
            marketValue: Value(nextValue),
          ),
        );

        await _upsertRelationship(
          fromId: 1,
          toId: player.id,
          fromType: 'Agent',
          toType: 'Player',
          delta: option.playerRelationshipDelta,
        );
      }
    }

    if (option.clubId != null) {
      await _upsertRelationship(
        fromId: 1,
        toId: option.clubId!,
        fromType: 'Agent',
        toType: 'Club',
        delta: option.clubRelationshipDelta,
      );
    }
  }

  List<WeeklyDecision> _buildTemplatesForPhase({
    required DecisionSeasonPhase phase,
    required Agent userAgent,
    required Player? player,
    required Club? club,
    required int season,
    required int week,
  }) {
    switch (phase) {
      case DecisionSeasonPhase.earlySeason:
        return [
          _buildAgencyEducationDecision(userAgent),
          if (player != null) _buildSeasonPlanDecision(userAgent, player, club),
          if (player != null) _buildSponsorDecision(userAgent, player, club),
        ];
      case DecisionSeasonPhase.midSeason:
        return [
          if (player != null)
            _buildPerformanceBonusDecision(userAgent, player, club),
          _buildNetworkingDecision(userAgent, club),
          if (player != null)
            _buildRestVsExposureDecision(userAgent, player, club),
          if (player != null) _buildRecoveryDecision(userAgent, player, club),
        ];
      case DecisionSeasonPhase.seasonRunIn:
        return [
          _buildAwardCircuitDecision(userAgent, season, week),
          if (player != null)
            _buildLoyaltyBonusDecision(userAgent, player, club),
          _buildAgencyEducationDecision(userAgent),
        ];
    }
  }

  DecisionSeasonPhase _resolvePhase(int week) {
    if (week <= 12) {
      return DecisionSeasonPhase.earlySeason;
    }
    if (week >= 45) {
      return DecisionSeasonPhase.seasonRunIn;
    }
    return DecisionSeasonPhase.midSeason;
  }

  WeeklyDecision _buildSponsorDecision(Agent agent, Player player, Club? club) {
    final sponsorMoney = 180000 + (agent.reputation * 1800);
    return WeeklyDecision(
      category: WeeklyDecisionCategory.finance,
      phase: DecisionSeasonPhase.earlySeason,
      title: 'Sponsor Çekimi',
      description:
          '${player.name} için ticari çekim teklifi geldi. Nakit akışı iyi olabilir ama oyuncunun haftalık odağı bozulabilir.',
      options: [
        WeeklyDecisionOption(
          label: 'Anlaşmayı kabul et',
          balanceDelta: sponsorMoney,
          playerId: player.id,
          playerRelationshipDelta: -4,
        ),
        WeeklyDecisionOption(
          label: 'Oyuncuyu koru',
          balanceDelta: -50000,
          playerId: player.id,
          playerCaDelta: 0.06,
        ),
      ],
    );
  }

  WeeklyDecision _buildPerformanceBonusDecision(
    Agent agent,
    Player player,
    Club? club,
  ) {
    final bonusCost = 120000 + (player.ca.round() * 1200);
    return WeeklyDecision(
      category: WeeklyDecisionCategory.playerRelationship,
      phase: DecisionSeasonPhase.midSeason,
      title: 'Performans Bonusu',
      description:
          '${player.name} daha agresif bir bonus paketi istiyor. Kabul edersen bağlılık artabilir ama kasa etkilenir.',
      options: [
        WeeklyDecisionOption(
          label: 'Bonusu ver',
          balanceDelta: -bonusCost,
          playerId: player.id,
          playerRelationshipDelta: 7,
        ),
        WeeklyDecisionOption(
          label: 'Sert pazarlık yap',
          playerId: player.id,
          playerRelationshipDelta: -6,
          clubId: club?.id,
          clubRelationshipDelta: 3,
        ),
      ],
    );
  }

  WeeklyDecision _buildNetworkingDecision(Agent agent, Club? club) {
    final eventCost = 160000 + (agent.reputation * 1500);
    return WeeklyDecision(
      category: WeeklyDecisionCategory.clubRelationship,
      phase: DecisionSeasonPhase.midSeason,
      title: 'Yönetici Ağı',
      description:
          'Ligde etkili isimlerle pahalı bir networking fırsatı doğdu. Kısa vadede masraflı ama kulüp ilişkilerini güçlendirebilir.',
      options: [
        WeeklyDecisionOption(
          label: 'Katıl',
          balanceDelta: -eventCost,
          clubId: club?.id,
          clubRelationshipDelta: 5,
        ),
        WeeklyDecisionOption(
          label: 'Pas geç',
          balanceDelta: 90000 + (agent.level * 3500),
          clubId: club?.id,
          clubRelationshipDelta: -2,
        ),
      ],
    );
  }

  WeeklyDecision _buildRestVsExposureDecision(
    Agent agent,
    Player player,
    Club? club,
  ) {
    final appearanceMoney = 150000 + (agent.reputation * 1700);
    return WeeklyDecision(
      category: WeeklyDecisionCategory.playerDevelopment,
      phase: DecisionSeasonPhase.midSeason,
      title: 'Basın Günü',
      description:
          '${player.name} için yoğun ilgi var. Oyuncuyu öne çıkarmak değer yaratabilir ama fiziksel ve zihinsel yükü artar.',
      options: [
        WeeklyDecisionOption(
          label: 'Görünürlüğü artır',
          balanceDelta: appearanceMoney,
          playerId: player.id,
          playerCaDelta: -0.04,
        ),
        WeeklyDecisionOption(
          label: 'Dinlenmesini sağla',
          reputationDelta: -1,
          playerId: player.id,
          playerCaDelta: 0.05,
        ),
      ],
    );
  }

  WeeklyDecision _buildAgencyEducationDecision(Agent agent) {
    final workshopCost = 180000 + (agent.level * 2500);
    return WeeklyDecision(
      category: WeeklyDecisionCategory.reputation,
      phase: DecisionSeasonPhase.earlySeason,
      title: 'Ajans Atölyesi',
      description:
          'Kendi ekibin için eğitim kampı düzenleyebilirsin. Hemen para yakar ama uzun vadede profilini yükseltebilir.',
      options: [
        WeeklyDecisionOption(
          label: 'Eğitime yatırım yap',
          balanceDelta: -workshopCost,
          xpDelta: 18,
        ),
        WeeklyDecisionOption(
          label: 'Bütçeyi koru',
          balanceDelta: 70000 + (agent.level * 2000),
          reputationDelta: -1,
        ),
      ],
    );
  }

  WeeklyDecision _buildSeasonPlanDecision(
    Agent agent,
    Player player,
    Club? club,
  ) {
    final showcaseMoney = 140000 + (agent.reputation * 1200);
    return WeeklyDecision(
      category: WeeklyDecisionCategory.playerDevelopment,
      phase: DecisionSeasonPhase.earlySeason,
      title: 'Sezon Planı',
      description:
          '${player.name} için sezon başı planını seçmen gerekiyor. Daha parlak vitrin mi, daha sakin gelişim yolu mu?',
      options: [
        WeeklyDecisionOption(
          label: 'Gelişim odaklı plan',
          balanceDelta: -70000,
          playerId: player.id,
          playerCaDelta: 0.07,
        ),
        WeeklyDecisionOption(
          label: 'Vitrin odaklı plan',
          balanceDelta: showcaseMoney,
          playerId: player.id,
          playerCaDelta: -0.03,
        ),
      ],
    );
  }

  WeeklyDecision _buildRecoveryDecision(
    Agent agent,
    Player player,
    Club? club,
  ) {
    final pushMoney = 120000 + (agent.reputation * 1000);
    return WeeklyDecision(
      category: WeeklyDecisionCategory.riskManagement,
      phase: DecisionSeasonPhase.midSeason,
      title: 'Toparlanma Haftası',
      description:
          '${player.name} arka arkaya yoğun süreler aldı. Bu noktada yüklenmeye devam etmek mi, kontrollü toparlanma mı daha doğru?',
      options: [
        WeeklyDecisionOption(
          label: 'Toparlanma penceresi aç',
          reputationDelta: -1,
          playerId: player.id,
          playerCaDelta: 0.05,
        ),
        WeeklyDecisionOption(
          label: 'Takvimi zorla',
          balanceDelta: pushMoney,
          playerId: player.id,
          playerRelationshipDelta: -5,
        ),
      ],
    );
  }

  WeeklyDecision _buildAwardCircuitDecision(Agent agent, int season, int week) {
    final circuitCost = 160000 + (agent.reputation * 1500);
    final safeMoney = 110000 + (agent.level * 2200);
    return WeeklyDecision(
      category: WeeklyDecisionCategory.reputation,
      phase: DecisionSeasonPhase.seasonRunIn,
      title: 'Ödül Turu',
      description:
          'Sezon sonu yaklaşırken ajans vitrinini büyütecek ödül ve medya programları açıldı. Yatırım yaparsan profile etkisi büyük olabilir.',
      options: [
        WeeklyDecisionOption(
          label: 'Büyük sahneye çık',
          balanceDelta: -circuitCost,
          reputationDelta: 3,
        ),
        WeeklyDecisionOption(
          label: 'Temkinli kal',
          balanceDelta: safeMoney,
          reputationDelta: -1,
        ),
      ],
    );
  }

  WeeklyDecision _buildLoyaltyBonusDecision(
    Agent agent,
    Player player,
    Club? club,
  ) {
    final loyaltyCost =
        140000 + ((player.pa - player.ca).round().clamp(0, 20) * 9000);
    final holdMoney = 90000 + (agent.reputation * 900);
    return WeeklyDecision(
      category: WeeklyDecisionCategory.playerRelationship,
      phase: DecisionSeasonPhase.seasonRunIn,
      title: 'Sadakat Bonusu',
      description:
          '${player.name} sezon sonuna girerken senden net bir bağlılık mesajı bekliyor. Bu, ilişkiyi güçlendirebilir ama kasayı zorlar.',
      options: [
        WeeklyDecisionOption(
          label: 'Bonusu onayla',
          balanceDelta: -loyaltyCost,
          playerId: player.id,
          playerRelationshipDelta: 8,
        ),
        WeeklyDecisionOption(
          label: 'Beklemeye al',
          balanceDelta: holdMoney,
          playerId: player.id,
          playerRelationshipDelta: -5,
        ),
      ],
    );
  }

  Future<void> _upsertRelationship({
    required int fromId,
    required int toId,
    required String fromType,
    required String toType,
    required int delta,
  }) async {
    if (delta == 0) return;

    final existing =
        await (database.select(database.relationships)
              ..where((t) => t.fromId.equals(fromId))
              ..where((t) => t.toId.equals(toId))
              ..where((t) => t.fromType.equals(fromType))
              ..where((t) => t.toType.equals(toType)))
            .getSingleOrNull();

    if (existing == null) {
      await database
          .into(database.relationships)
          .insert(
            RelationshipsCompanion(
              fromId: Value(fromId),
              toId: Value(toId),
              fromType: Value(fromType),
              toType: Value(toType),
              score: Value((50 + delta).clamp(0, 100).toInt()),
            ),
          );
      return;
    }

    await (database.update(
      database.relationships,
    )..where((t) => t.id.equals(existing.id))).write(
      RelationshipsCompanion(
        score: Value((existing.score + delta).clamp(0, 100).toInt()),
      ),
    );
  }
}

class WeeklyDecision {
  const WeeklyDecision({
    required this.category,
    required this.phase,
    required this.title,
    required this.description,
    required this.options,
  });

  final WeeklyDecisionCategory category;
  final DecisionSeasonPhase phase;
  final String title;
  final String description;
  final List<WeeklyDecisionOption> options;

  String get categoryLabel {
    switch (category) {
      case WeeklyDecisionCategory.finance:
        return 'FİNANS';
      case WeeklyDecisionCategory.playerDevelopment:
        return 'OYUNCU GELİŞİMİ';
      case WeeklyDecisionCategory.playerRelationship:
        return 'OYUNCU İLİŞKİSİ';
      case WeeklyDecisionCategory.clubRelationship:
        return 'KULÜP İLİŞKİSİ';
      case WeeklyDecisionCategory.reputation:
        return 'İTİBAR';
      case WeeklyDecisionCategory.riskManagement:
        return 'RİSK YÖNETİMİ';
    }
  }
}

class WeeklyDecisionOption {
  WeeklyDecisionOption({
    required this.label,
    this.balanceDelta = 0,
    this.xpDelta = 0,
    this.reputationDelta = 0,
    this.playerId,
    this.playerCaDelta = 0,
    this.playerRelationshipDelta = 0,
    this.clubId,
    this.clubRelationshipDelta = 0,
  });

  final String label;
  final int balanceDelta;
  final int xpDelta;
  final int reputationDelta;
  final int? playerId;
  final double playerCaDelta;
  final int playerRelationshipDelta;
  final int? clubId;
  final int clubRelationshipDelta;

  String get summary {
    final parts = <String>[];

    if (balanceDelta != 0) {
      parts.add('${_signedMoney(balanceDelta)} Para');
    }
    if (xpDelta != 0) {
      parts.add('${_signedInt(xpDelta)} XP');
    }
    if (reputationDelta != 0) {
      parts.add('${_signedInt(reputationDelta)} İtibar');
    }
    if (playerCaDelta != 0) {
      parts.add('${_signedDouble(playerCaDelta)} Gelişim');
    }
    if (playerRelationshipDelta != 0) {
      parts.add('${_signedInt(playerRelationshipDelta)} Oyuncu İlişkisi');
    }
    if (clubRelationshipDelta != 0) {
      parts.add('${_signedInt(clubRelationshipDelta)} Kulüp İlişkisi');
    }

    return parts.join(' • ');
  }

  String _signedInt(int value) => value > 0 ? '+$value' : '$value';

  String _signedDouble(double value) {
    final fixed = value.abs().toStringAsFixed(2);
    return value > 0 ? '+$fixed' : '-$fixed';
  }

  String _signedMoney(int value) {
    final sign = value > 0 ? '+' : '-';
    final absValue = value.abs();
    if (absValue >= 1000000) {
      return '$sign€${(absValue / 1000000).toStringAsFixed(2)}M';
    }
    if (absValue >= 1000) {
      return '$sign€${(absValue / 1000).toStringAsFixed(0)}K';
    }
    return '$sign€$absValue';
  }
}
