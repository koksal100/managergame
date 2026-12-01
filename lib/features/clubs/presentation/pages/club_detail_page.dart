import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../players/presentation/providers/player_provider.dart';
import '../../../players/presentation/theme/player_card_theme.dart';
import '../../../players/presentation/widgets/player_detail_dialog.dart';
import '../../../players/presentation/widgets/player_face_image.dart';
import '../widgets/club_transfer_history.dart';
import '../../providers/club_provider.dart';

class ClubDetailPage extends ConsumerStatefulWidget {
  final int clubId;
  final String clubName;

  const ClubDetailPage({
    super.key,
    required this.clubId,
    required this.clubName,
  });

  @override
  ConsumerState<ClubDetailPage> createState() => _ClubDetailPageState();
}

class _ClubDetailPageState extends ConsumerState<ClubDetailPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  Widget build(BuildContext context) {
    // We can try to find the club from the list of all clubs if it's cached?
    // Or just fetch it.

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(
          widget.clubName,
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.tealAccent,
          labelColor: Colors.tealAccent,
          unselectedLabelColor: Colors.white70,
          tabs: const [
            Tab(text: "SQUAD"),
            Tab(text: "TRANSFERS"),
          ],
        ),
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Background
          Image.asset('assets/images/background.png', fit: BoxFit.cover),
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Colors.black.withOpacity(0.7),
                  Colors.black.withOpacity(0.9),
                ],
              ),
            ),
          ),

          // Content
          Padding(
            padding: EdgeInsets.only(
              top: MediaQuery.of(context).padding.top + kToolbarHeight + 50,
            ),
            child: Column(
              children: [
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [_buildSquadTab(), _buildTransfersTab()],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTransfersTab() {
    return Column(
      children: [
        _buildBudgetHeader(),
        Expanded(child: ClubTransferHistory(clubId: widget.clubId)),
      ],
    );
  }

  Widget _buildBudgetHeader() {
    final clubAsync = ref.watch(clubByIdProvider(widget.clubId));

    return clubAsync.when(
      data: (club) => Container(
        padding: const EdgeInsets.all(16),
        color: Colors.black45,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _buildInfoItem(
              "Transfer Budget",
              _formatCurrency(club.transferBudget.toInt()),
            ),
            _buildInfoItem(
              "Wage Budget",
              "${_formatCurrency(club.wageBudget.toInt())}/w",
            ),
          ],
        ),
      ),
      loading: () => Container(
        padding: const EdgeInsets.all(16),
        color: Colors.black45,
        child: const Center(child: CircularProgressIndicator()),
      ),
      error: (_, __) => const SizedBox.shrink(),
    );
  }

  Widget _buildInfoItem(String label, String value) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: Colors.greenAccent,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
      ],
    );
  }

  Widget _buildSquadTab() {
    final playersAsync = ref.watch(playersByClubProvider(widget.clubId));

    return playersAsync.when(
      data: (players) {
        if (players.isEmpty) {
          return const Center(
            child: Text(
              'No players found',
              style: TextStyle(color: Colors.white),
            ),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: players.length,
          itemBuilder: (context, index) {
            final player = players[index];
            return GestureDetector(
              onTap: () {
                showDialog(
                  context: context,
                  builder: (context) => PlayerDetailDialog(player: player),
                );
              },
              child: Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: PlayerCardTheme.rowDecoration(
                  position: player.position,
                  overall: player.ca.round(),
                  borderRadius: 8,
                  base: Colors.white.withValues(alpha: 0.05),
                ),
                child: Row(
                  children: [
                    // Player Portrait (lazy — yalnızca görünür satırda çizilir)
                    PlayerFaceThumb(player: player, size: 40),
                    const SizedBox(width: 14),

                    // Name and Age
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            player.name,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                            ),
                          ),
                          Text(
                            '${player.position} • Age: ${player.age} | Rat: ${player.ca} | Val: ${_formatCurrency(player.marketValue)}',
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.6),
                              fontSize: 12,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),

                    const Icon(
                      Icons.info_outline,
                      color: Colors.white54,
                      size: 20,
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
      loading: () =>
          const Center(child: CircularProgressIndicator(color: Colors.teal)),
      error: (err, stack) => Center(
        child: Text(
          'Error: $err',
          style: const TextStyle(color: Colors.redAccent),
        ),
      ),
    );
  }

  String _formatCurrency(int value) {
    if (value >= 1000000) {
      double millions = value / 1000000;
      return '€${millions.toStringAsFixed(millions.truncateToDouble() == millions ? 0 : 1)}M';
    } else if (value >= 1000) {
      return '€${(value / 1000).toStringAsFixed(0)}K';
    } else {
      return '€$value';
    }
  }
}
