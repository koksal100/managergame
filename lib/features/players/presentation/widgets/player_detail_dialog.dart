import 'dart:ui'; // ImageFilter için gerekli
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/providers/database_provider.dart';
import '../../../../core/providers/repository_providers.dart';
import '../../../../core/providers/game_date_provider.dart';
import '../../../agents/providers/user_agent_provider.dart';
import '../providers/managed_player_action_provider.dart';
import '../../domain/services/managed_player_action_service.dart';
import '../../domain/entities/player.dart';
import '../../../contracts/providers/contract_provider.dart';
import '../theme/player_card_theme.dart';
import 'negotiation_game_dialog.dart';
import 'player_face_image.dart';
import 'player_history_tab.dart';

class PlayerDetailDialog extends ConsumerStatefulWidget {
  final Player player;

  const PlayerDetailDialog({super.key, required this.player});

  static const Color _dangerColor = Colors.redAccent;

  @override
  ConsumerState<PlayerDetailDialog> createState() => _PlayerDetailDialogState();
}

class _PlayerDetailDialogState extends ConsumerState<PlayerDetailDialog> {
  Player get player => widget.player;
  Color get _dangerColor => PlayerDetailDialog._dangerColor;

  /// Overall aralığına göre dialog teması (gri/sarı/kırmızı/mor/siyah).
  PlayerCardTheme get _theme => PlayerCardTheme.forOverall(player.ca.round());
  Color get _cardBg => _theme.background;
  Color get _accentColor => _theme.accent;

  @override
  Widget build(BuildContext context) {
    final isMyPlayer = player.agentId == 1;
    final tabCount = isMyPlayer ? 3 : 2;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(16),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10), // Buzlu cam efekti
          child: Container(
            constraints: const BoxConstraints(maxWidth: 400, maxHeight: 650),
            decoration: BoxDecoration(
              color: _cardBg,
              border: Border.all(color: _accentColor.withOpacity(0.35)),
              boxShadow: [
                BoxShadow(
                  color: _accentColor.withOpacity(0.18),
                  blurRadius: 30,
                  spreadRadius: 5,
                ),
              ],
            ),
            child: DefaultTabController(
              length: tabCount,
              child: Column(
                children: [
                  // 1. Header Area
                  _buildHeader(player),

                  // Tab Bar
                  _buildTabBar(isMyPlayer),

                  // 2. Tab Content
                  Expanded(
                    child: TabBarView(
                      children: _buildTabViews(ref, isMyPlayer),
                    ),
                  ),

                  // 3. Bottom Actions
                  _buildActionButtons(context, ref),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildTabBar(bool isMyPlayer) {
    return TabBar(
      indicatorColor: _accentColor,
      labelColor: Colors.white,
      unselectedLabelColor: Colors.white54,
      indicatorSize: TabBarIndicatorSize.label,
      tabs: [
        const Tab(text: "Overview"),
        if (isMyPlayer) const Tab(text: "Actions"),
        const Tab(text: "History"),
      ],
    );
  }

  List<Widget> _buildTabViews(WidgetRef ref, bool isMyPlayer) {
    return [
      _buildOverviewTab(ref),
      if (isMyPlayer) _buildActionsTab(ref),
      PlayerHistoryTab(player: player),
    ];
  }

  Widget _buildOverviewTab(WidgetRef ref) {
    final currentSeason = ref.watch(gameDateProvider).season;

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Temel Bilgiler Kartı
          _buildInfoCard([
            _buildStatRow('Age', '${player.age}', icon: Icons.cake),
            _buildStatRow(
              'Position',
              player.positionsDesc?.isNotEmpty == true
                  ? '${player.position} (${player.positionsDesc})'
                  : player.position,
              icon: Icons.sports_soccer,
            ),
            _buildStatRow(
              'Nationality',
              player.nationality ?? 'Unknown',
              icon: Icons.public,
            ),
            _buildStatRow(
              'Market Value',
              _formatCurrency(player.marketValue),
              icon: Icons.monetization_on,
              valueColor: _accentColor,
            ),
            _buildStatRow(
              'Reputation',
              '${player.reputation} / 100',
              icon: Icons.trending_up,
            ),
          ]),

          const SizedBox(height: 20),
          _buildSectionTitle('Stats'),
          const SizedBox(height: 10),
          _buildSeasonStatsCard(ref, currentSeason),

          const SizedBox(height: 20),
          _buildSectionTitle('Scout Report'),
          const SizedBox(height: 10),

          // Yetenek Barları (FM Style)
          _buildAbilityBar('Current Ability', player.ca),
          const SizedBox(height: 8),
          _buildAbilityBar(
            'Potential Ability',
            player.pa.toDouble(),
            isPotential: true,
          ),

          if (player.attack != null) ...[
            const SizedBox(height: 16),
            _buildSectionTitle('Attributes'),
            const SizedBox(height: 10),
            _buildAttributeBar('Attacking', player.attack!),
            const SizedBox(height: 8),
            _buildAttributeBar('Defending', player.defense ?? 0),
            const SizedBox(height: 8),
            _buildAttributeBar('Physical', player.physical ?? 0),
            const SizedBox(height: 8),
            _buildAttributeBar('Goalkeeping', player.goalkeeping ?? 0),
          ],

          const SizedBox(height: 20),
          _buildSectionTitle('Career Info'),
          const SizedBox(height: 10),

          // Kulüp ve Menajer Bilgisi
          _buildClubRow(ref),
          const SizedBox(height: 8),
          _buildAgentRow(ref),
        ],
      ),
    );
  }

  Widget _buildSeasonStatsCard(WidgetRef ref, int season) {
    return FutureBuilder<_SeasonStats>(
      future: _loadSeasonStats(ref, season),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.05),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Center(
              child: CircularProgressIndicator(color: _accentColor),
            ),
          );
        }

        final stats = snapshot.data!;
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.05),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Expanded(child: _buildMiniStat('Matches', '${stats.matches}')),
              Expanded(child: _buildMiniStat('Goals', '${stats.goals}')),
              Expanded(child: _buildMiniStat('Assists', '${stats.assists}')),
              Expanded(
                child: _buildMiniStat(
                  'Rating',
                  stats.matches == 0
                      ? '-'
                      : stats.averageRating.toStringAsFixed(2),
                  valueColor: stats.averageRating >= 7.2
                      ? Colors.greenAccent
                      : stats.averageRating >= 6.8
                      ? Colors.amberAccent
                      : Colors.white,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildActionsTab(WidgetRef ref) {
    final actionService = ref.watch(managedPlayerActionServiceProvider);

    return FutureBuilder<List<ManagedPlayerActionOpportunity>>(
      future: actionService.getOpportunities(player),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return Center(child: CircularProgressIndicator(color: _accentColor));
        }

        final actions = snapshot.data ?? const [];
        return SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildSectionTitle('Player Management'),
              const SizedBox(height: 10),
              Text(
                'Oyuncunun kulüp geleceğini ve sözleşme yönünü sen şekillendirirsin. Önce zemini hazırla, sonra gelecek hafta masaya teklif gelsin.',
                style: TextStyle(
                  color: Colors.white.withOpacity(0.65),
                  fontSize: 13,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 16),
              ...actions.map(
                (action) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _buildManagedActionCard(context, ref, action),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // --- WIDGET BUILDERS ---

  Widget _buildHeader(Player player) {
    return Stack(
      children: [
        Container(
          height: 120,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [_theme.headerStart, _theme.headerEnd],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        Positioned(
          top: -20,
          right: -20,
          child: Icon(
            Icons.shield,
            size: 150,
            color: _accentColor.withOpacity(0.08),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            children: [
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: _accentColor, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: _accentColor.withOpacity(0.3),
                      blurRadius: 10,
                    ),
                  ],
                ),
                child: CircleAvatar(
                  radius: 35,
                  // Portrenin arkası oyuncunun mevkisine göre hafifçe renklenir.
                  backgroundColor: PlayerCardTheme.positionTint(
                    player.position,
                    alpha: 0.35,
                  ),
                  child: ClipOval(
                    child: PlayerFaceAvatar(player: player, size: 70),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      player.name,
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        height: 1.1,
                      ),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 2,
                    ),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: _accentColor.withOpacity(0.14),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: _accentColor.withOpacity(0.35),
                        ),
                      ),
                      child: Text(
                        '${player.ca.round()} OVR  •  ${_theme.label}',
                        style: TextStyle(
                          color: _accentColor,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildInfoCard(List<Widget> children) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(children: children),
    );
  }

  Widget _buildStatRow(
    String label,
    String value, {
    IconData? icon,
    Color? valueColor,
    Widget? trailing,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 16, color: Colors.white54),
            const SizedBox(width: 8),
          ],
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withOpacity(0.6),
              fontSize: 13,
            ),
          ),
          const Spacer(),
          Text(
            value,
            style: TextStyle(
              color: valueColor ?? Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing],
        ],
      ),
    );
  }

  Widget _buildAbilityBar(
    String label,
    double value, {
    bool isPotential = false,
  }) {
    final double percentage = (value / 100).clamp(0.0, 1.0);
    final Color barColor = isPotential ? Colors.amber : _accentColor;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
            Text(
              "${value.toStringAsFixed(1)}/100",
              style: TextStyle(
                color: barColor,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: percentage,
            backgroundColor: Colors.grey.shade800,
            color: barColor,
            minHeight: 8,
          ),
        ),
      ],
    );
  }

  Widget _buildAttributeBar(String label, double value) {
    final double percentage = (value / 20).clamp(0.0, 1.0);
    final Color barColor = value >= 15
        ? Colors.greenAccent
        : (value >= 10 ? Colors.blueAccent : Colors.orangeAccent);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
            Text(
              '${value.toStringAsFixed(1)}/20',
              style: TextStyle(
                color: barColor,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: percentage,
            backgroundColor: Colors.grey.shade800,
            color: barColor,
            minHeight: 6,
          ),
        ),
      ],
    );
  }

  Widget _buildMiniStat(String label, String value, {Color? valueColor}) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(color: Colors.white.withOpacity(0.55), fontSize: 11),
        ),
        const SizedBox(height: 6),
        Text(
          value,
          style: TextStyle(
            color: valueColor ?? Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title.toUpperCase(),
      style: TextStyle(
        color: _accentColor.withOpacity(0.8),
        fontSize: 11,
        fontWeight: FontWeight.w800,
        letterSpacing: 1.5,
      ),
    );
  }

  Widget _buildClubRow(WidgetRef ref) {
    final clubFuture = player.clubId != null
        ? ref.watch(clubRepositoryProvider).getClubById(player.clubId!)
        : null;

    return _buildInteractiveRow(
      ref: ref,
      icon: Icons.shield_outlined,
      label: 'Club',
      futureValue: clubFuture == null
          ? Future.value('Free Agent')
          : clubFuture.then((res) => res.fold((l) => 'Unknown', (r) => r.name)),
      onTap: () async {
        if (player.clubId == null) return;
        final contract = await ref.read(
          playerClubContractProvider(player.id).future,
        );
        if (contract != null && ref.context.mounted) {
          _showContractDetails(ref.context, "Club Contract", [
            MapEntry("Weekly Salary", _formatCurrency(contract.weeklySalary)),
            MapEntry(
              "Duration",
              "${_formatDate(contract.startDate)} - ${_formatDate(contract.endDate)}",
            ),
            if (contract.releaseClause != null)
              MapEntry(
                "Release Clause",
                _formatCurrency(contract.releaseClause!),
              ),
          ]);
        }
      },
    );
  }

  Widget _buildAgentRow(WidgetRef ref) {
    return _buildInteractiveRow(
      ref: ref,
      icon: Icons.person_outline,
      label: 'Agent',
      // Burası gerçek Agent adı çekmek için güncellenmeli, şimdilik statik
      futureValue: Future.value(
        player.agentId == 1
            ? 'You (My Agency)'
            : (player.agentId != null ? 'Other Agent' : 'None'),
      ),
      onTap: () async {
        if (player.agentId == null) return;
        final contract = await ref.read(
          playerAgentContractProvider(player.id).future,
        );
        if (contract != null && ref.context.mounted) {
          _showContractDetails(ref.context, "Agent Contract", [
            MapEntry("Fee Percentage", "%${contract.feePercentage}"),
            MapEntry(
              "Duration",
              "${_formatDate(contract.startDate)} - ${_formatDate(contract.endDate)}",
            ),
          ]);
        }
      },
    );
  }

  Widget _buildInteractiveRow({
    required WidgetRef ref,
    required IconData icon,
    required String label,
    required Future<String> futureValue,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.05),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Colors.white.withOpacity(0.05)),
          ),
          child: Row(
            children: [
              Icon(icon, color: Colors.grey, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.5),
                        fontSize: 11,
                      ),
                    ),
                    FutureBuilder<String>(
                      future: futureValue,
                      builder: (context, snapshot) {
                        return Text(
                          snapshot.data ?? '...',
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        );
                      },
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: Colors.white24, size: 18),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionButtons(BuildContext context, WidgetRef ref) {
    final bool isMyPlayer = player.agentId == 1;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _cardBg,
        border: Border(top: BorderSide(color: _accentColor.withOpacity(0.25))),
      ),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white70,
                side: BorderSide(color: Colors.white.withOpacity(0.2)),
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('Close'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: ElevatedButton(
              onPressed: () => isMyPlayer
                  ? _handleTerminate(context, ref)
                  : _handleNegotiation(context, ref),
              style: ElevatedButton.styleFrom(
                backgroundColor: isMyPlayer
                    ? _dangerColor.withOpacity(0.2)
                    : _accentColor,
                foregroundColor: isMyPlayer ? _dangerColor : Colors.black,
                elevation: isMyPlayer ? 0 : 5,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                isMyPlayer ? 'Terminate Contract' : 'Offer Representation',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildManagedActionCard(
    BuildContext context,
    WidgetRef ref,
    ManagedPlayerActionOpportunity action,
  ) {
    final blocked = action.blockedReason != null;
    final accent = _actionColor(action.type);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: blocked ? Colors.white10 : accent.withOpacity(0.25),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: accent.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(_actionIcon(action.type), color: accent, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      action.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      action.subtitle,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.62),
                        fontSize: 12,
                        height: 1.3,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildInclinationStat(
                  'Oyuncu',
                  action.playerInclination,
                  accent,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildInclinationStat(
                  'Kulüp',
                  action.clubInclination,
                  accent,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildInclinationStat(
                  'Şans',
                  action.successChance,
                  accent,
                ),
              ),
            ],
          ),
          if (blocked) ...[
            const SizedBox(height: 12),
            Text(
              action.blockedReason!,
              style: const TextStyle(color: Colors.orangeAccent, fontSize: 12),
            ),
          ],
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: blocked
                  ? null
                  : () => _handleManagedAction(context, ref, action),
              style: ElevatedButton.styleFrom(
                backgroundColor: blocked ? Colors.white10 : accent,
                foregroundColor: blocked ? Colors.white38 : Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                blocked ? 'Şu an beklemede' : 'Zemin hazırla',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInclinationStat(String label, int value, Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.18),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(
              color: Colors.white.withOpacity(0.48),
              fontSize: 11,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '%$value',
            style: TextStyle(
              color: accent,
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }

  // --- LOGIC METHODS (Code Separation) ---

  Future<void> _handleTerminate(BuildContext context, WidgetRef ref) async {
    final notifier = ref.read(userAgentProvider.notifier);

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF2C2C2C),
        title: const Text(
          "Terminate Contract?",
          style: TextStyle(color: Colors.white),
        ),
        content: Text(
          "Are you sure you want to release ${player.name}? This cannot be undone.",
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              "Terminate",
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await notifier.releasePlayer(player.id);
      if (context.mounted) {
        Navigator.of(context).pop(); // Close Dialog
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${player.name} released.'),
            backgroundColor: Colors.orangeAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _handleNegotiation(BuildContext context, WidgetRef ref) async {
    final notifier = ref.read(userAgentProvider.notifier);

    // 1. Check Capacity
    if (!await notifier.checkCapacity()) {
      if (context.mounted) _showSnack(context, 'Capacity Full!', isError: true);
      return;
    }

    // 2. Check Offer Limit
    if (!await notifier.checkCanMakeOffer()) {
      if (context.mounted)
        _showSnack(context, 'Weekly Offer Limit Reached!', isError: true);
      return;
    }

    // 3. Play Game
    await notifier.incrementOfferCount();
    final userAgent = ref.read(userAgentProvider).value;
    final managerRep = userAgent?.reputation ?? 0;

    if (!context.mounted) return;

    final success = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => NegotiationGameDialog(
        playerReputation: player.reputation,
        managerReputation: managerRep,
        playerName: player.name,
      ),
    );

    if (success != true) {
      if (context.mounted)
        _showSnack(context, 'Negotiation Failed.', isError: true);
      return;
    }

    // 4. Sign Player
    final error = await notifier.signPlayer(player.id);
    if (context.mounted) {
      if (error != null) {
        _showSnack(context, error, isError: true);
      } else {
        Navigator.of(context).pop(); // Close Main Dialog
        _showSnack(
          context,
          'Success! ${player.name} joined your agency.',
          isError: false,
        );
      }
    }
  }

  Future<void> _handleManagedAction(
    BuildContext context,
    WidgetRef ref,
    ManagedPlayerActionOpportunity action,
  ) async {
    if (!action.isAvailable) {
      _showSnack(context, action.blockedReason!, isError: true);
      return;
    }

    final currentGameTime = ref.read(gameDateProvider);
    final userAgent = ref.read(userAgentProvider).value;
    final managerRep = userAgent?.reputation ?? 50;
    final simulatedResistance = (managerRep + (70 - action.successChance))
        .clamp(5, 99)
        .toInt();

    final success = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => NegotiationGameDialog(
        playerReputation: simulatedResistance,
        managerReputation: managerRep,
        playerName: player.name,
      ),
    );

    if (success != true) {
      if (context.mounted) {
        _showSnack(context, 'Aksiyon zemini kurulamadı.', isError: true);
      }
      return;
    }

    await ref
        .read(managedPlayerActionServiceProvider)
        .schedulePendingAction(
          playerId: player.id,
          type: action.type,
          currentSeason: currentGameTime.season,
          currentWeek: currentGameTime.week,
          baseChance: action.successChance,
        );

    if (context.mounted) {
      setState(() {});
      _showSnack(
        context,
        'Başarılı. ${_actionTypeLabel(action.type)} için teklif gelecek hafta masaya düşecek.',
      );
    }
  }

  void _showSnack(
    BuildContext context,
    String message, {
    bool isError = false,
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.redAccent : Colors.teal,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  void _showContractDetails(
    BuildContext context,
    String title,
    List<MapEntry<String, String>> details,
  ) {
    showModalBottomSheet(
      context: context,
      backgroundColor: _cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (c) => Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                color: _accentColor,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            Divider(color: _accentColor.withOpacity(0.25), height: 30),
            ...details.map(
              (e) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(e.key, style: const TextStyle(color: Colors.white60)),
                    Text(
                      e.value,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  // --- FORMATTERS ---

  Future<_SeasonStats> _loadSeasonStats(WidgetRef ref, int season) async {
    final database = ref.read(appDatabaseProvider);
    final rows =
        await (database.select(database.performances)
              ..where((t) => t.playerId.equals(player.id))
              ..where((t) => t.season.equals(season)))
            .get();

    if (rows.isEmpty) {
      return const _SeasonStats(
        matches: 0,
        goals: 0,
        assists: 0,
        averageRating: 0,
      );
    }

    final matches = rows.length;
    final goals = rows.fold<int>(0, (sum, row) => sum + row.goals);
    final assists = rows.fold<int>(0, (sum, row) => sum + row.assists);
    final averageRating =
        rows.fold<double>(0, (sum, row) => sum + row.rating) / matches;

    return _SeasonStats(
      matches: matches,
      goals: goals,
      assists: assists,
      averageRating: averageRating,
    );
  }

  String _formatCurrency(int value) {
    if (value >= 1000000) {
      double millions = value / 1000000;
      return '€${millions.toStringAsFixed(millions.truncateToDouble() == millions ? 0 : 1)}M';
    } else if (value >= 1000) {
      return '€${(value / 1000).toStringAsFixed(0)}K';
    }
    return '€$value';
  }

  String _formatDate(DateTime date) => "${date.day}/${date.month}/${date.year}";

  Color _actionColor(ManagedPlayerActionType type) {
    switch (type) {
      case ManagedPlayerActionType.renewContract:
        return Colors.tealAccent;
      case ManagedPlayerActionType.suggestTransfer:
        return Colors.amberAccent;
      case ManagedPlayerActionType.suggestLoan:
        return Colors.lightBlueAccent;
    }
  }

  IconData _actionIcon(ManagedPlayerActionType type) {
    switch (type) {
      case ManagedPlayerActionType.renewContract:
        return Icons.assignment_turned_in_rounded;
      case ManagedPlayerActionType.suggestTransfer:
        return Icons.swap_horiz_rounded;
      case ManagedPlayerActionType.suggestLoan:
        return Icons.flight_takeoff_rounded;
    }
  }

  String _actionTypeLabel(ManagedPlayerActionType type) {
    switch (type) {
      case ManagedPlayerActionType.renewContract:
        return 'sözleşme yenileme';
      case ManagedPlayerActionType.suggestTransfer:
        return 'transfer';
      case ManagedPlayerActionType.suggestLoan:
        return 'kiralık';
    }
  }
}

class _SeasonStats {
  const _SeasonStats({
    required this.matches,
    required this.goals,
    required this.assists,
    required this.averageRating,
  });

  final int matches;
  final int goals;
  final int assists;
  final double averageRating;
}
