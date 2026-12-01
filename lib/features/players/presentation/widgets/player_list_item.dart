import 'package:flutter/material.dart';
import '../../domain/entities/player.dart';
import '../theme/player_card_theme.dart';
import 'player_face_image.dart';

class PlayerListItem extends StatelessWidget {
  final Player player;
  final VoidCallback? onTap;

  const PlayerListItem({super.key, required this.player, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: PlayerCardTheme.rowDecoration(
        position: player.position,
        overall: player.ca.round(),
        borderRadius: 12,
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: ListTile(
          leading: PlayerFaceThumb(player: player, size: 44),
          title: Text(
            player.name,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          subtitle: Text(
            "${player.position} • Age: ${player.age} • OVR: ${player.ca}",
            style: TextStyle(color: Colors.white.withValues(alpha: 0.7)),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: Text(
            _formatCurrency(player.marketValue),
            style: const TextStyle(
              color: Colors.amberAccent,
              fontWeight: FontWeight.bold,
            ),
          ),
          onTap: onTap,
        ),
      ),
    );
  }

  String _formatCurrency(int value) {
    if (value >= 1000000) {
      return '€${(value / 1000000).toStringAsFixed(1)}M';
    } else if (value >= 1000) {
      return '€${(value / 1000).toStringAsFixed(0)}K';
    }
    return '€$value';
  }
}
