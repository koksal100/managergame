import 'dart:async';
import 'dart:collection';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/repository_providers.dart';
import '../../domain/entities/player.dart';
import '../../domain/entities/player_face.dart';
import '../../domain/face/face_renderer.dart';
import '../theme/player_card_theme.dart';

/// Oyuncunun yüz özelliklerini veritabanından okur.
///
/// `autoDispose` sayesinde listeden çıkan satırların yüz verisi serbest
/// bırakılır; böylece uzun listelerde tüm oyuncuların verisi bellekte tutulmaz.
final playerFaceProvider = FutureProvider.autoDispose.family<PlayerFace?, int>((
  ref,
  playerId,
) async {
  final repository = ref.watch(playerRepositoryProvider);
  final result = await repository.getPlayerFace(playerId);
  return result.fold((_) => null, (face) => face);
});

/// Üretilen `ui.Image` nesnelerini oyuncu bazında önbelleğe alır.
///
/// Önbellek LRU olarak sınırlıdır: hızlıca yüzlerce satır kaydırılsa bile
/// yalnızca son [_maxEntries] görsel tutulur. Bu, listenin tamamının bir anda
/// çizilmesini/bellekte kalmasını engeller.
class PlayerFaceCache {
  PlayerFaceCache._();

  static const int _maxEntries = 160;

  static final LinkedHashMap<String, Future<ui.Image>> _images =
      LinkedHashMap<String, Future<ui.Image>>();

  static Future<ui.Image> imageFor(Player player, PlayerFace face) {
    final key = '${player.id}:${player.uid ?? player.id}:${player.age}';
    final cached = _images.remove(key);
    if (cached != null) {
      // En son kullanılan sondadır.
      _images[key] = cached;
      return cached;
    }

    final future = _render(face, player);
    _images[key] = future;
    while (_images.length > _maxEntries) {
      _images.remove(_images.keys.first);
    }
    return future;
  }

  static Future<ui.Image> _render(PlayerFace face, Player player) {
    final traits = FaceTraits.fromPlayerFace(
      face,
      age: player.age,
      uid: (player.uid ?? player.id).toString(),
    );
    final pixels = renderFacePixels(traits);
    final completer = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      pixels,
      faceGrid,
      faceGrid,
      ui.PixelFormat.rgba8888,
      completer.complete,
    );
    return completer.future;
  }
}

/// Piksel-art oyuncu portresi. Yüz verisi yoksa pozisyon harfli bir yedeğe
/// düşer; böylece elle eklenen oyuncular da boş görünmez.
class PlayerFaceAvatar extends ConsumerWidget {
  final Player player;
  final double size;

  const PlayerFaceAvatar({super.key, required this.player, this.size = 70});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncFace = ref.watch(playerFaceProvider(player.id));

    return asyncFace.when(
      data: (face) {
        if (face == null) return _fallback();
        return FutureBuilder<ui.Image>(
          future: PlayerFaceCache.imageFor(player, face),
          builder: (context, snapshot) {
            final image = snapshot.data;
            if (image == null) return _fallback();
            return SizedBox(
              width: size,
              height: size,
              child: RawImage(
                image: image,
                fit: BoxFit.cover,
                filterQuality: FilterQuality.none,
              ),
            );
          },
        );
      },
      loading: () => _fallback(),
      error: (_, _) => _fallback(),
    );
  }

  Widget _fallback() {
    return Container(
      width: size,
      height: size,
      color: Colors.grey.shade800,
      alignment: Alignment.center,
      child: Text(
        player.position,
        style: TextStyle(
          fontSize: size * 0.28,
          fontWeight: FontWeight.bold,
          color: Colors.white,
        ),
      ),
    );
  }
}

/// Liste satırlarının solunda kullanılan küçük, yuvarlatılmış portre.
///
/// Yalnızca satır `ListView.builder` tarafından kurulduğunda (yani ekrana
/// geldiğinde) yüz veritabanından okunur ve çizilir.
class PlayerFaceThumb extends StatelessWidget {
  final Player player;
  final double size;
  final double borderRadius;

  const PlayerFaceThumb({
    super.key,
    required this.player,
    this.size = 40,
    this.borderRadius = 8,
  });

  @override
  Widget build(BuildContext context) {
    // Arka plan oyuncunun mevkisine, kenarlık ve dış ışık overall'ına göre
    // renklenir. Gölge Container'ın dekorasyonunda çizildiği için
    // Clip.antiAlias tarafından kırpılmaz.
    final overallTheme = PlayerCardTheme.forOverall(player.ca.round());

    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        color: PlayerCardTheme.positionTint(player.position),
        border: Border.all(
          color: overallTheme.accent.withValues(alpha: 0.65),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: overallTheme.accent.withValues(alpha: 0.35),
            blurRadius: 7,
            spreadRadius: 0.5,
          ),
        ],
      ),
      child: PlayerFaceAvatar(player: player, size: size),
    );
  }
}
