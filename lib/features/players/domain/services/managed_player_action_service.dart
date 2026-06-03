import 'dart:convert';
import 'dart:math';

import 'package:drift/drift.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../../core/database/app_database.dart' as db;
import '../entities/player.dart' as domain;
import '../../../transfers/domain/services/transfer_engine.dart';

enum ManagedPlayerActionType { renewContract, suggestTransfer, suggestLoan }

class ManagedPlayerActionOpportunity {
  const ManagedPlayerActionOpportunity({
    required this.type,
    required this.title,
    required this.subtitle,
    required this.playerInclination,
    required this.clubInclination,
    required this.successChance,
    required this.blockedReason,
  });

  final ManagedPlayerActionType type;
  final String title;
  final String subtitle;
  final int playerInclination;
  final int clubInclination;
  final int successChance;
  final String? blockedReason;

  bool get isAvailable => blockedReason == null;
}

class PendingManagedPlayerAction {
  const PendingManagedPlayerAction({
    required this.id,
    required this.playerId,
    required this.type,
    required this.season,
    required this.week,
    required this.baseChance,
  });

  final String id;
  final int playerId;
  final ManagedPlayerActionType type;
  final int season;
  final int week;
  final int baseChance;

  Map<String, dynamic> toJson() => {
    'id': id,
    'playerId': playerId,
    'type': type.name,
    'season': season,
    'week': week,
    'baseChance': baseChance,
  };

  static PendingManagedPlayerAction fromJson(Map<String, dynamic> json) {
    return PendingManagedPlayerAction(
      id: json['id'] as String,
      playerId: json['playerId'] as int,
      type: ManagedPlayerActionType.values.firstWhere(
        (value) => value.name == json['type'],
      ),
      season: json['season'] as int,
      week: json['week'] as int,
      baseChance: json['baseChance'] as int,
    );
  }
}

class ActiveLoanAgreement {
  const ActiveLoanAgreement({
    required this.playerId,
    required this.originClubId,
    required this.loanClubId,
    required this.returnSeason,
    required this.returnWeek,
    required this.originalWeeklySalary,
    required this.originalEndDateIso,
    required this.originalReleaseClause,
  });

  final int playerId;
  final int originClubId;
  final int loanClubId;
  final int returnSeason;
  final int returnWeek;
  final int originalWeeklySalary;
  final String originalEndDateIso;
  final int? originalReleaseClause;

  Map<String, dynamic> toJson() => {
    'playerId': playerId,
    'originClubId': originClubId,
    'loanClubId': loanClubId,
    'returnSeason': returnSeason,
    'returnWeek': returnWeek,
    'originalWeeklySalary': originalWeeklySalary,
    'originalEndDateIso': originalEndDateIso,
    'originalReleaseClause': originalReleaseClause,
  };

  static ActiveLoanAgreement fromJson(Map<String, dynamic> json) {
    return ActiveLoanAgreement(
      playerId: json['playerId'] as int,
      originClubId: json['originClubId'] as int,
      loanClubId: json['loanClubId'] as int,
      returnSeason: json['returnSeason'] as int,
      returnWeek: json['returnWeek'] as int,
      originalWeeklySalary: json['originalWeeklySalary'] as int,
      originalEndDateIso: json['originalEndDateIso'] as String,
      originalReleaseClause: json['originalReleaseClause'] as int?,
    );
  }
}

class ManagedPlayerActionOffer {
  const ManagedPlayerActionOffer({
    required this.id,
    required this.playerId,
    required this.playerName,
    required this.type,
    required this.baseChance,
    required this.partnerClubId,
    required this.partnerClubName,
    required this.currentClubId,
    required this.currentClubName,
    required this.currentWeeklySalary,
    required this.suggestedWeeklySalary,
    required this.suggestedYears,
    required this.suggestedReleaseClause,
    required this.suggestedFee,
    required this.loanDurationWeeks,
    required this.linkedNeedId,
    required this.playerRelationshipScore,
    required this.clubRelationshipScore,
    required this.fitScore,
    required this.financialScore,
  });

  final String id;
  final int playerId;
  final String playerName;
  final ManagedPlayerActionType type;
  final int baseChance;
  final int? partnerClubId;
  final String? partnerClubName;
  final int currentClubId;
  final String currentClubName;
  final int currentWeeklySalary;
  final int suggestedWeeklySalary;
  final int suggestedYears;
  final int suggestedReleaseClause;
  final int suggestedFee;
  final int loanDurationWeeks;
  final int? linkedNeedId;
  final int playerRelationshipScore;
  final int clubRelationshipScore;
  final int fitScore;
  final int financialScore;
}

class _ClubOpportunity {
  const _ClubOpportunity({
    required this.club,
    required this.needId,
    required this.fitScore,
    required this.financialScore,
    required this.suggestedFee,
    required this.suggestedSalary,
    required this.suggestedYears,
    required this.loanWeeks,
  });

  final db.Club club;
  final int? needId;
  final int fitScore;
  final int financialScore;
  final int suggestedFee;
  final int suggestedSalary;
  final int suggestedYears;
  final int loanWeeks;
}

class ManagedPlayerActionService {
  ManagedPlayerActionService(this.database, {TransferEngine? transferEngine})
    : _transferEngine = transferEngine ?? TransferEngine(database);

  final db.AppDatabase database;
  final TransferEngine _transferEngine;
  final Random _random = Random();

  static const String _pendingKey = 'managed_player_pending_actions_v1';
  static const String _loansKey = 'managed_player_active_loans_v1';

  Future<List<ManagedPlayerActionOpportunity>> getOpportunities(
    domain.Player player,
  ) async {
    final pending = await getPendingForPlayer(player.id);
    final activeLoan = await getActiveLoanForPlayer(player.id);
    final playerRelationship = await _relationshipScore(
      fromId: 1,
      toId: player.id,
      fromType: 'Agent',
      toType: 'Player',
    );

    if (player.clubId == null) {
      return const [];
    }

    final club = await _clubById(player.clubId!);
    if (club == null) {
      return const [];
    }

    final clubRelationship = await _relationshipScore(
      fromId: 1,
      toId: club.id,
      fromType: 'Agent',
      toType: 'Club',
    );
    final contract = await _clubContract(player.id);
    final squad = await _playersByClub(club.id);
    final clubAverageCa = squad.isEmpty
        ? player.ca
        : squad.map((p) => p.ca).reduce((a, b) => a + b) / squad.length;
    final sameRoleCount = squad
        .where(
          (p) =>
              _positionCategory(p.position) ==
              _positionCategory(player.position),
        )
        .length;
    final weeksToExpiry = contract == null
        ? 52
        : max(0, contract.endDate.difference(DateTime.now()).inDays ~/ 7);

    final baseBlockedReason = pending != null
        ? 'Bu oyuncu için zaten gelecek hafta bekleyen bir aksiyon var.'
        : activeLoan != null
        ? 'Oyuncu şu anda kiralık. Dönüşü beklemek gerekiyor.'
        : null;

    final renewalPlayer =
        (52 +
                ((playerRelationship - 50) * 0.55).round() +
                (weeksToExpiry <= 20 ? 10 : 0) +
                (player.age >= 23 && player.age <= 29 ? 8 : -4) +
                ((player.ca >= clubAverageCa ? 4 : -4)))
            .clamp(10, 95)
            .toInt();
    final renewalClub =
        (50 +
                ((clubRelationship - 50) * 0.35).round() +
                (player.ca >= clubAverageCa ? 16 : -10) +
                (player.age <= 30 ? 10 : -8) +
                (weeksToExpiry <= 20 ? 8 : 0))
            .clamp(10, 95)
            .toInt();

    final transferPlayer =
        (42 +
                ((playerRelationship - 50) * 0.25).round() +
                (club.reputation < player.reputation ? 12 : -4) +
                (player.age >= 24 && player.age <= 29 ? 8 : 0) +
                ((player.pa - player.ca) >= 8 ? 10 : -2))
            .clamp(10, 95)
            .toInt();
    final transferClub =
        (38 +
                ((clubRelationship - 50) * 0.30).round() +
                (club.transferBudget < player.marketValue ? 14 : 0) +
                (player.age >= 28 ? 12 : 0) +
                ((player.pa - player.ca) <= 4 ? 10 : -6))
            .clamp(10, 95)
            .toInt();

    final loanPlayer =
        (40 +
                ((playerRelationship - 50) * 0.30).round() +
                (player.age <= 23 ? 22 : -18) +
                ((player.pa - player.ca) >= 9 ? 18 : -8))
            .clamp(5, 95)
            .toInt();
    final loanClub =
        (35 +
                ((clubRelationship - 50) * 0.25).round() +
                (player.age <= 23 ? 18 : -15) +
                (player.ca < (clubAverageCa - 1.5) ? 16 : -8) +
                (sameRoleCount >= 4 ? 10 : -5))
            .clamp(5, 95)
            .toInt();

    return [
      ManagedPlayerActionOpportunity(
        type: ManagedPlayerActionType.renewContract,
        title: 'Sözleşme yenile',
        subtitle:
            'Oyuncunun ve kulübün masaya gelme isteğine göre yeni kontrat hazırlığı başlat.',
        playerInclination: renewalPlayer,
        clubInclination: renewalClub,
        successChance: _overallChance(renewalPlayer, renewalClub),
        blockedReason: baseBlockedReason,
      ),
      ManagedPlayerActionOpportunity(
        type: ManagedPlayerActionType.suggestTransfer,
        title: 'Transfer öner',
        subtitle:
            'Oyuncu için daha büyük ya da daha uygun bir kulübe satış zemini oluşturmaya çalış.',
        playerInclination: transferPlayer,
        clubInclination: transferClub,
        successChance: _overallChance(transferPlayer, transferClub),
        blockedReason: baseBlockedReason,
      ),
      ManagedPlayerActionOpportunity(
        type: ManagedPlayerActionType.suggestLoan,
        title: 'Kiralık öner',
        subtitle:
            'Özellikle genç oyuncular için süre ve gelişim odaklı bir kiralık penceresi aç.',
        playerInclination: loanPlayer,
        clubInclination: loanClub,
        successChance: _overallChance(loanPlayer, loanClub),
        blockedReason: baseBlockedReason,
      ),
    ];
  }

  Future<PendingManagedPlayerAction?> getPendingForPlayer(int playerId) async {
    final items = await _readPendingActions();
    return items.where((item) => item.playerId == playerId).firstOrNull;
  }

  Future<ActiveLoanAgreement?> getActiveLoanForPlayer(int playerId) async {
    final items = await _readActiveLoans();
    return items.where((item) => item.playerId == playerId).firstOrNull;
  }

  Future<void> schedulePendingAction({
    required int playerId,
    required ManagedPlayerActionType type,
    required int currentSeason,
    required int currentWeek,
    required int baseChance,
  }) async {
    final existing = await getPendingForPlayer(playerId);
    if (existing != null) return;

    final next = _advanceWeek(currentSeason, currentWeek, 1);
    final items = await _readPendingActions();
    items.add(
      PendingManagedPlayerAction(
        id: '${DateTime.now().microsecondsSinceEpoch}_$playerId',
        playerId: playerId,
        type: type,
        season: next.$1,
        week: next.$2,
        baseChance: baseChance,
      ),
    );
    await _writePendingActions(items);
  }

  Future<List<ManagedPlayerActionOffer>> collectDueOffers({
    required int season,
    required int week,
  }) async {
    final items = await _readPendingActions();
    final due = items
        .where((item) => item.season == season && item.week == week)
        .toList();
    if (due.isEmpty) return const [];

    final remaining = items.where((item) => !due.contains(item)).toList();
    await _writePendingActions(remaining);

    final offers = <ManagedPlayerActionOffer>[];
    for (final item in due) {
      final player = await _playerById(item.playerId);
      if (player == null || player.agentId != 1 || player.clubId == null) {
        continue;
      }

      final offer = await _buildOfferForPending(item, player, season, week);
      if (offer != null) {
        offers.add(offer);
      }
    }

    return offers;
  }

  Future<List<String>> processLoanReturns({
    required int season,
    required int week,
  }) async {
    final loans = await _readActiveLoans();
    if (loans.isEmpty) return const [];

    final messages = <String>[];
    final remaining = <ActiveLoanAgreement>[];
    for (final loan in loans) {
      if (!_isDueOrPast(loan.returnSeason, loan.returnWeek, season, week)) {
        remaining.add(loan);
        continue;
      }

      final player = await _playerById(loan.playerId);
      if (player == null) {
        continue;
      }

      await (database.update(database.players)
            ..where((t) => t.id.equals(player.id)))
          .write(db.PlayersCompanion(clubId: Value(loan.originClubId)));

      await (database.update(
        database.clubContracts,
      )..where((t) => t.playerId.equals(player.id))).write(
        db.ClubContractsCompanion(
          clubId: Value(loan.originClubId),
          weeklySalary: Value(loan.originalWeeklySalary),
          endDate: Value(DateTime.parse(loan.originalEndDateIso)),
          releaseClause: Value(loan.originalReleaseClause),
          status: const Value('active'),
        ),
      );

      await database
          .into(database.transfers)
          .insert(
            db.TransfersCompanion(
              playerId: Value(player.id),
              fromClubId: Value(loan.loanClubId),
              toClubId: Value(loan.originClubId),
              date: Value(DateTime.now()),
              feeAmount: const Value(0),
              type: const Value('Loan Return'),
              season: Value(season),
              week: Value(week),
            ),
          );

      final originClub = await _clubById(loan.originClubId);
      messages.add(
        '${player.name}, ${originClub?.name ?? 'asıl kulübüne'} kiralık döneminin ardından geri döndü.',
      );
    }

    await _writeActiveLoans(remaining);
    return messages;
  }

  int calculateNegotiationChance({
    required ManagedPlayerActionOffer offer,
    required int salary,
    required int years,
    required int fee,
    required int releaseClause,
    required int loanWeeks,
  }) {
    double chance =
        (offer.baseChance +
                ((offer.playerRelationshipScore - 50) * 0.10) +
                ((offer.clubRelationshipScore - 50) * 0.08) +
                ((offer.fitScore - 50) * 0.12) +
                ((offer.financialScore - 50) * 0.06))
            .toDouble();

    switch (offer.type) {
      case ManagedPlayerActionType.renewContract:
        final salaryRatio = salary / max(offer.suggestedWeeklySalary, 1);
        final clauseRatio =
            releaseClause / max(offer.suggestedReleaseClause, 1);
        chance -= (salaryRatio - 1.0) * 45;
        chance += (1.0 - salaryRatio).clamp(0.0, 0.15) * 12;
        chance -= (years - offer.suggestedYears).abs() * 4.5;
        chance -= (1.0 - clauseRatio).clamp(0.0, 0.40) * 18;
        chance += (clauseRatio - 1.0).clamp(0.0, 0.35) * 8;
        break;
      case ManagedPlayerActionType.suggestTransfer:
        final feeRatio = fee / max(offer.suggestedFee, 1);
        final salaryRatio = salary / max(offer.suggestedWeeklySalary, 1);
        chance -= (feeRatio - 1.0) * 55;
        chance += (1.0 - feeRatio).clamp(0.0, 0.20) * 10;
        chance -= (salaryRatio - 1.0) * 35;
        chance -= (years - offer.suggestedYears).abs() * 3.5;
        break;
      case ManagedPlayerActionType.suggestLoan:
        final feeRatio = fee / max(offer.suggestedFee, 1);
        final salaryRatio = salary / max(offer.suggestedWeeklySalary, 1);
        chance -= (feeRatio - 1.0) * 42;
        chance += (1.0 - feeRatio).clamp(0.0, 0.25) * 8;
        chance -= (salaryRatio - 1.0) * 32;
        chance -= (loanWeeks - offer.loanDurationWeeks).abs() * 1.5;
        break;
    }

    return chance.round().clamp(8, 95);
  }

  Future<bool> submitRenewal({
    required ManagedPlayerActionOffer offer,
    required int salary,
    required int years,
    required int releaseClause,
    required int season,
    required int week,
  }) async {
    final chance = calculateNegotiationChance(
      offer: offer,
      salary: salary,
      years: years,
      fee: 0,
      releaseClause: releaseClause,
      loanWeeks: 0,
    );
    final accepted = _random.nextInt(100) < chance;
    if (!accepted) return false;

    final currentContract = await _clubContract(offer.playerId);
    if (currentContract == null) return false;

    final now = DateTime.now();
    await (database.update(
      database.clubContracts,
    )..where((t) => t.playerId.equals(offer.playerId))).write(
      db.ClubContractsCompanion(
        clubId: Value(currentContract.clubId),
        weeklySalary: Value(salary),
        startDate: Value(now),
        endDate: Value(now.add(Duration(days: 365 * years))),
        releaseClause: Value(releaseClause),
        status: const Value('active'),
      ),
    );

    await _adjustRelationshipsAfterSuccess(
      playerId: offer.playerId,
      clubId: offer.currentClubId,
      playerDelta: 4,
      clubDelta: 2,
    );

    return true;
  }

  Future<bool> submitTransfer({
    required ManagedPlayerActionOffer offer,
    required int fee,
    required int salary,
    required int years,
    required int season,
    required int week,
  }) async {
    final chance = calculateNegotiationChance(
      offer: offer,
      salary: salary,
      years: years,
      fee: fee,
      releaseClause: 0,
      loanWeeks: 0,
    );
    final accepted = _random.nextInt(100) < chance;
    if (!accepted || offer.partnerClubId == null) return false;

    final player = await _playerById(offer.playerId);
    if (player == null || player.clubId == null) return false;

    final needId =
        offer.linkedNeedId ??
        await database
            .into(database.transferNeeds)
            .insert(
              db.TransferNeedsCompanion(
                clubId: Value(offer.partnerClubId!),
                type: const Value('buy'),
                targetPosition: Value(_positionCategory(player.position)),
                minAge: Value(max(18, player.age - 2)),
                maxAge: Value(player.age + 3),
                minCa: Value(player.ca.floor()),
                maxTransferBudget: Value(max(fee + 50000, offer.suggestedFee)),
                maxWeeklySalary: Value(
                  max(salary + 500, offer.suggestedWeeklySalary),
                ),
                isFulfilled: const Value(false),
              ),
            );

    await _transferEngine.createManualOffer(
      needId: needId,
      playerId: player.id,
      fromClubId: offer.partnerClubId!,
      toClubId: player.clubId!,
      amount: fee,
      wage: salary,
      years: years,
      season: season,
      week: week,
      accepted: true,
    );

    await _adjustRelationshipsAfterSuccess(
      playerId: player.id,
      clubId: offer.partnerClubId!,
      playerDelta: 3,
      clubDelta: 3,
    );

    return true;
  }

  Future<bool> submitLoan({
    required ManagedPlayerActionOffer offer,
    required int fee,
    required int salary,
    required int durationWeeks,
    required int season,
    required int week,
  }) async {
    final chance = calculateNegotiationChance(
      offer: offer,
      salary: salary,
      years: 0,
      fee: fee,
      releaseClause: 0,
      loanWeeks: durationWeeks,
    );
    final accepted = _random.nextInt(100) < chance;
    if (!accepted || offer.partnerClubId == null) return false;

    final player = await _playerById(offer.playerId);
    final currentContract = await _clubContract(offer.playerId);
    if (player == null || currentContract == null) return false;

    final returnDate = _advanceWeek(season, week, durationWeeks);

    await (database.update(database.players)
          ..where((t) => t.id.equals(player.id)))
        .write(db.PlayersCompanion(clubId: Value(offer.partnerClubId!)));

    await (database.update(
      database.clubContracts,
    )..where((t) => t.playerId.equals(player.id))).write(
      db.ClubContractsCompanion(
        clubId: Value(offer.partnerClubId!),
        weeklySalary: Value(salary),
        status: const Value('active'),
      ),
    );

    await database
        .into(database.transfers)
        .insert(
          db.TransfersCompanion(
            playerId: Value(player.id),
            fromClubId: Value(offer.currentClubId),
            toClubId: Value(offer.partnerClubId!),
            date: Value(DateTime.now()),
            feeAmount: Value(fee.toDouble()),
            type: const Value('Loan'),
            season: Value(season),
            week: Value(week),
          ),
        );

    final loans = await _readActiveLoans();
    loans.add(
      ActiveLoanAgreement(
        playerId: player.id,
        originClubId: offer.currentClubId,
        loanClubId: offer.partnerClubId!,
        returnSeason: returnDate.$1,
        returnWeek: returnDate.$2,
        originalWeeklySalary: currentContract.weeklySalary,
        originalEndDateIso: currentContract.endDate.toIso8601String(),
        originalReleaseClause: currentContract.releaseClause,
      ),
    );
    await _writeActiveLoans(loans);

    await _adjustRelationshipsAfterSuccess(
      playerId: player.id,
      clubId: offer.partnerClubId!,
      playerDelta: 4,
      clubDelta: 2,
    );
    return true;
  }

  Future<ManagedPlayerActionOffer?> _buildOfferForPending(
    PendingManagedPlayerAction pending,
    db.Player player,
    int season,
    int week,
  ) async {
    final currentClub = player.clubId == null
        ? null
        : await _clubById(player.clubId!);
    final currentContract = await _clubContract(player.id);
    if (currentClub == null || currentContract == null) return null;
    final playerRelationship = await _relationshipScore(
      fromId: 1,
      toId: player.id,
      fromType: 'Agent',
      toType: 'Player',
    );
    final clubRelationship = await _relationshipScore(
      fromId: 1,
      toId: currentClub.id,
      fromType: 'Agent',
      toType: 'Club',
    );

    switch (pending.type) {
      case ManagedPlayerActionType.renewContract:
        return ManagedPlayerActionOffer(
          id: pending.id,
          playerId: player.id,
          playerName: player.name,
          type: pending.type,
          baseChance: pending.baseChance,
          partnerClubId: currentClub.id,
          partnerClubName: currentClub.name,
          currentClubId: currentClub.id,
          currentClubName: currentClub.name,
          currentWeeklySalary: currentContract.weeklySalary,
          suggestedWeeklySalary: max(
            currentContract.weeklySalary,
            (currentContract.weeklySalary * (1.04 + (pending.baseChance / 220)))
                .round(),
          ),
          suggestedYears: (2 + (pending.baseChance / 28).floor()).clamp(2, 5),
          suggestedReleaseClause: max(
            player.marketValue,
            (player.marketValue * (1.45 + ((100 - pending.baseChance) / 180)))
                .round(),
          ),
          suggestedFee: 0,
          loanDurationWeeks: 0,
          linkedNeedId: null,
          playerRelationshipScore: playerRelationship,
          clubRelationshipScore: clubRelationship,
          fitScore: 72 + (pending.baseChance ~/ 5),
          financialScore: 65,
        );
      case ManagedPlayerActionType.suggestTransfer:
        final clubOpportunity = await _pickTransferDestinationClub(
          currentClub: currentClub,
          player: player,
        );
        if (clubOpportunity == null) return null;
        return ManagedPlayerActionOffer(
          id: pending.id,
          playerId: player.id,
          playerName: player.name,
          type: pending.type,
          baseChance: pending.baseChance,
          partnerClubId: clubOpportunity.club.id,
          partnerClubName: clubOpportunity.club.name,
          currentClubId: currentClub.id,
          currentClubName: currentClub.name,
          currentWeeklySalary: currentContract.weeklySalary,
          suggestedWeeklySalary: clubOpportunity.suggestedSalary,
          suggestedYears: clubOpportunity.suggestedYears,
          suggestedReleaseClause: 0,
          suggestedFee: clubOpportunity.suggestedFee,
          loanDurationWeeks: 0,
          linkedNeedId: clubOpportunity.needId,
          playerRelationshipScore: playerRelationship,
          clubRelationshipScore: await _relationshipScore(
            fromId: 1,
            toId: clubOpportunity.club.id,
            fromType: 'Agent',
            toType: 'Club',
          ),
          fitScore: clubOpportunity.fitScore,
          financialScore: clubOpportunity.financialScore,
        );
      case ManagedPlayerActionType.suggestLoan:
        final clubOpportunity = await _pickLoanDestinationClub(
          currentClub: currentClub,
          player: player,
        );
        if (clubOpportunity == null) return null;
        return ManagedPlayerActionOffer(
          id: pending.id,
          playerId: player.id,
          playerName: player.name,
          type: pending.type,
          baseChance: pending.baseChance,
          partnerClubId: clubOpportunity.club.id,
          partnerClubName: clubOpportunity.club.name,
          currentClubId: currentClub.id,
          currentClubName: currentClub.name,
          currentWeeklySalary: currentContract.weeklySalary,
          suggestedWeeklySalary: clubOpportunity.suggestedSalary,
          suggestedYears: 0,
          suggestedReleaseClause: 0,
          suggestedFee: clubOpportunity.suggestedFee,
          loanDurationWeeks: clubOpportunity.loanWeeks,
          linkedNeedId: null,
          playerRelationshipScore: playerRelationship,
          clubRelationshipScore: await _relationshipScore(
            fromId: 1,
            toId: clubOpportunity.club.id,
            fromType: 'Agent',
            toType: 'Club',
          ),
          fitScore: clubOpportunity.fitScore,
          financialScore: clubOpportunity.financialScore,
        );
    }
  }

  Future<_ClubOpportunity?> _pickTransferDestinationClub({
    required db.Club currentClub,
    required db.Player player,
  }) async {
    final buyNeeds =
        await (database.select(database.transferNeeds)
              ..where((t) => t.type.equals('buy'))
              ..where((t) => t.isFulfilled.equals(false)))
            .get();
    if (buyNeeds.isEmpty) return null;

    final positionCategory = _positionCategory(player.position);
    final clubIds = buyNeeds.map((need) => need.clubId).toSet().toList();
    final clubs = await (database.select(
      database.clubs,
    )..where((t) => t.id.isIn(clubIds))).get();
    final clubMap = {for (final club in clubs) club.id: club};
    final opportunities = <_ClubOpportunity>[];

    for (final need in buyNeeds) {
      final club = clubMap[need.clubId];
      if (club == null || club.id == currentClub.id) continue;
      if (need.targetPosition != null &&
          need.targetPosition != positionCategory) {
        continue;
      }
      if (need.minAge != null && player.age < need.minAge!) continue;
      if (need.maxAge != null && player.age > need.maxAge!) continue;
      if (need.minCa != null && player.ca < need.minCa!) continue;
      if (need.maxTransferBudget != null &&
          need.maxTransferBudget! < (player.marketValue * 0.75)) {
        continue;
      }
      if (need.maxWeeklySalary != null &&
          need.maxWeeklySalary! < (max(2000, player.marketValue ~/ 220))) {
        continue;
      }

      final ageFit = 100 - ((player.age - 25).abs() * 4);
      final qualityFit = need.minCa == null
          ? 74
          : (70 + ((player.ca - need.minCa!).clamp(0, 12) * 2));
      final budgetFit = need.maxTransferBudget == null
          ? 68
          : ((need.maxTransferBudget! / max(player.marketValue, 1)) * 52)
                .round()
                .clamp(45, 96);
      final salaryFit = need.maxWeeklySalary == null
          ? 68
          : ((need.maxWeeklySalary! / max(1, player.marketValue ~/ 220)) * 45)
                .round()
                .clamp(42, 94);
      final reputationFit = (74 - (club.reputation - player.reputation).abs())
          .clamp(48, 88);
      final int fitScore =
          ((ageFit * 0.15) +
                  (qualityFit * 0.30) +
                  (budgetFit * 0.20) +
                  (salaryFit * 0.15) +
                  (reputationFit * 0.20))
              .round()
              .clamp(45, 96)
              .toInt();
      final int financialScore = ((budgetFit + salaryFit) / 2)
          .round()
          .clamp(45, 96)
          .toInt();
      final suggestedFee = min(
        need.maxTransferBudget ?? player.marketValue,
        (player.marketValue * (1.02 + (fitScore / 280))).round(),
      ).toInt();
      final suggestedSalary = min(
        need.maxWeeklySalary ?? (player.marketValue ~/ 180),
        max(
          club.wageBudget.toInt() ~/ 120,
          (club.wageBudget.toInt() ~/ 220) +
              (player.marketValue ~/ 260) +
              (fitScore * 18),
        ),
      ).clamp(max(2500, club.wageBudget.toInt() ~/ 400), 9999999).toInt();
      final suggestedYears = player.age <= 23
          ? 5
          : player.age <= 27
          ? 4
          : 3;

      opportunities.add(
        _ClubOpportunity(
          club: club,
          needId: need.id,
          fitScore: fitScore,
          financialScore: financialScore,
          suggestedFee: suggestedFee,
          suggestedSalary: suggestedSalary,
          suggestedYears: suggestedYears,
          loanWeeks: 0,
        ),
      );
    }

    return _pickOpportunity(opportunities);
  }

  Future<_ClubOpportunity?> _pickLoanDestinationClub({
    required db.Club currentClub,
    required db.Player player,
  }) async {
    final clubs = await database.select(database.clubs).get();
    final positionCategory = _positionCategory(player.position);
    final opportunities = <_ClubOpportunity>[];

    for (final club in clubs) {
      if (club.id == currentClub.id) continue;
      if (club.reputation > currentClub.reputation + 4) continue;

      final squad = await _playersByClub(club.id);
      if (squad.isEmpty) continue;

      final sameCategory = squad
          .where((p) => _positionCategory(p.position) == positionCategory)
          .toList();
      final categoryAverage = sameCategory.isEmpty
          ? 0.0
          : sameCategory.map((p) => p.ca).reduce((a, b) => a + b) /
                sameCategory.length;
      final squadAverage =
          squad.map((p) => p.ca).reduce((a, b) => a + b) / squad.length;
      final shortage = max(
        0,
        (TransferEngine.minimumPlayersByCategory[positionCategory] ?? 3) -
            sameCategory.length,
      );
      final improvement = (player.ca - categoryAverage).clamp(-10, 18);
      final youthFit = player.age <= 23 ? 18 : 6;
      final int needScore =
          (48 +
                  (shortage * 16) +
                  (improvement * 1.8).round() +
                  youthFit +
                  (categoryAverage < squadAverage ? 8 : 0))
              .clamp(35, 97)
              .toInt();
      if (needScore < 58) continue;

      final salaryCapacity = max(2000, club.wageBudget.toInt() ~/ 240);
      final int financialScore =
          ((salaryCapacity / max(1, player.marketValue ~/ 260)) * 42)
              .round()
              .clamp(40, 90)
              .toInt();
      final suggestedSalary = min(
        max(club.wageBudget.toInt() ~/ 500, _currentContractFloor(player)),
        max(
          2000,
          ((player.marketValue ~/ 350) + (financialScore * 12)).round(),
        ),
      ).toInt();
      final suggestedFee = max(
        8000,
        (player.marketValue * (0.02 + (needScore / 2200))).round(),
      ).toInt();
      final loanWeeks = player.age <= 21 ? 24 : 16;

      opportunities.add(
        _ClubOpportunity(
          club: club,
          needId: null,
          fitScore: needScore,
          financialScore: financialScore,
          suggestedFee: suggestedFee,
          suggestedSalary: suggestedSalary,
          suggestedYears: 0,
          loanWeeks: loanWeeks,
        ),
      );
    }

    return _pickOpportunity(opportunities);
  }

  _ClubOpportunity? _pickOpportunity(List<_ClubOpportunity> opportunities) {
    if (opportunities.isEmpty) return null;
    opportunities.sort((a, b) {
      final aScore = (a.fitScore * 0.65) + (a.financialScore * 0.35);
      final bScore = (b.fitScore * 0.65) + (b.financialScore * 0.35);
      return bScore.compareTo(aScore);
    });
    final shortList = opportunities.take(min(4, opportunities.length)).toList();
    return shortList[_random.nextInt(shortList.length)];
  }

  Future<db.Player?> _playerById(int playerId) {
    return (database.select(
      database.players,
    )..where((t) => t.id.equals(playerId))).getSingleOrNull();
  }

  Future<db.Club?> _clubById(int clubId) {
    return (database.select(
      database.clubs,
    )..where((t) => t.id.equals(clubId))).getSingleOrNull();
  }

  Future<db.ClubContract?> _clubContract(int playerId) {
    return (database.select(
      database.clubContracts,
    )..where((t) => t.playerId.equals(playerId))).getSingleOrNull();
  }

  Future<List<db.Player>> _playersByClub(int clubId) {
    return (database.select(
      database.players,
    )..where((t) => t.clubId.equals(clubId))).get();
  }

  Future<int> _relationshipScore({
    required int fromId,
    required int toId,
    required String fromType,
    required String toType,
  }) async {
    final row =
        await (database.select(database.relationships)
              ..where((t) => t.fromId.equals(fromId))
              ..where((t) => t.toId.equals(toId))
              ..where((t) => t.fromType.equals(fromType))
              ..where((t) => t.toType.equals(toType)))
            .getSingleOrNull();
    return row?.score ?? 50;
  }

  String _positionCategory(String position) {
    return TransferEngine.positionCategories[position] ?? 'MID';
  }

  int _currentContractFloor(db.Player player) {
    return max(1800, player.marketValue ~/ 420);
  }

  int _overallChance(int playerInclination, int clubInclination) {
    return ((playerInclination * 0.48) + (clubInclination * 0.52))
        .round()
        .clamp(10, 92)
        .toInt();
  }

  (int, int) _advanceWeek(int season, int week, int delta) {
    var nextSeason = season;
    var nextWeek = week;

    for (int i = 0; i < delta; i++) {
      nextWeek++;
      if (nextWeek > 52) {
        nextWeek = 1;
        nextSeason++;
      }
    }

    return (nextSeason, nextWeek);
  }

  bool _isDueOrPast(
    int targetSeason,
    int targetWeek,
    int currentSeason,
    int currentWeek,
  ) {
    if (currentSeason > targetSeason) return true;
    if (currentSeason == targetSeason && currentWeek >= targetWeek) return true;
    return false;
  }

  Future<void> _adjustRelationshipsAfterSuccess({
    required int playerId,
    required int clubId,
    required int playerDelta,
    required int clubDelta,
  }) async {
    await _upsertRelationship(
      fromId: 1,
      toId: playerId,
      fromType: 'Agent',
      toType: 'Player',
      delta: playerDelta,
    );
    await _upsertRelationship(
      fromId: 1,
      toId: clubId,
      fromType: 'Agent',
      toType: 'Club',
      delta: clubDelta,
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
            db.RelationshipsCompanion(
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
      db.RelationshipsCompanion(
        score: Value((existing.score + delta).clamp(0, 100).toInt()),
      ),
    );
  }

  Future<List<PendingManagedPlayerAction>> _readPendingActions() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_pendingKey);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .map(
          (item) =>
              PendingManagedPlayerAction.fromJson(item as Map<String, dynamic>),
        )
        .toList();
  }

  Future<void> _writePendingActions(
    List<PendingManagedPlayerAction> items,
  ) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _pendingKey,
      jsonEncode(items.map((item) => item.toJson()).toList()),
    );
  }

  Future<List<ActiveLoanAgreement>> _readActiveLoans() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_loansKey);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .map(
          (item) => ActiveLoanAgreement.fromJson(item as Map<String, dynamic>),
        )
        .toList();
  }

  Future<void> _writeActiveLoans(List<ActiveLoanAgreement> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _loansKey,
      jsonEncode(items.map((item) => item.toJson()).toList()),
    );
  }
}
