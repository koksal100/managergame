import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:managergame/core/error/failures.dart';
import 'package:managergame/core/providers/repository_providers.dart';
import 'package:managergame/features/players/domain/entities/player.dart';
import 'package:managergame/features/players/domain/entities/player_face.dart';
import 'package:managergame/features/players/domain/entities/player_filter.dart';
import 'package:managergame/features/players/domain/entities/player_history.dart';
import 'package:managergame/features/players/domain/repositories/player_repository.dart';
import 'package:managergame/features/players/presentation/theme/player_card_theme.dart';
import 'package:managergame/features/players/presentation/widgets/player_face_image.dart';

void main() {
  testWidgets('Liste satırlarındaki yüzler yalnızca görünür satırlar için '
      'veritabanından okunur', (tester) async {
    final repository = _CountingPlayerRepository();
    final players = List.generate(
      500,
      (index) => Player(
        id: index + 1,
        name: 'Player $index',
        age: 24,
        position: 'ST',
        ca: 70,
        pa: 80,
        reputation: 0,
        marketValue: 1000000,
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [playerRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 400,
              child: ListView.builder(
                itemExtent: 60,
                itemCount: players.length,
                itemBuilder: (context, index) =>
                    PlayerFaceThumb(player: players[index], size: 40),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    // 500 oyuncunun tamamı değil, yalnızca ekranda/önbellekte olan birkaç
    // satır için yüz isteği yapılmalı.
    expect(repository.faceCalls, greaterThan(0));
    expect(repository.faceCalls, lessThan(30));

    final callsBeforeScroll = repository.faceCalls;

    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.pump();
    await tester.pump();

    // Kaydırınca yeni satırlar için yüz isteği eklenir.
    expect(repository.faceCalls, greaterThan(callsBeforeScroll));
    expect(repository.faceCalls, lessThan(80));
  });

  testWidgets('Portre dikdörtgeni mevki rengiyle boyanır ve overall ışığı '
      'alır', (tester) async {
    Future<BoxDecoration> decorationFor(Player player) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            playerRepositoryProvider.overrideWithValue(
              _CountingPlayerRepository(),
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Center(child: PlayerFaceThumb(player: player, size: 40)),
            ),
          ),
        ),
      );
      await tester.pump();

      final container = tester.widget<Container>(
        find
            .descendant(
              of: find.byType(PlayerFaceThumb),
              matching: find.byType(Container),
            )
            .first,
      );
      return container.decoration! as BoxDecoration;
    }

    final defender = Player(
      id: 1,
      name: 'Defender',
      age: 24,
      position: 'DC',
      ca: 70,
      pa: 80,
      reputation: 0,
      marketValue: 1000000,
    );
    final forward = Player(
      id: 2,
      name: 'Forward',
      age: 22,
      position: 'ST',
      ca: 85,
      pa: 90,
      reputation: 0,
      marketValue: 1000000,
    );

    final defenderCard = await decorationFor(defender);
    expect(defenderCard.color, PlayerCardTheme.positionTint('DC'));
    expect(
      (defenderCard.border! as Border).top.color,
      PlayerCardTheme.yellow.accent.withValues(alpha: 0.65),
    );
    expect(defenderCard.boxShadow, isNotEmpty);

    final forwardCard = await decorationFor(forward);
    expect(forwardCard.color, PlayerCardTheme.positionTint('ST'));
    expect(
      (forwardCard.border! as Border).top.color,
      PlayerCardTheme.black.accent.withValues(alpha: 0.65),
    );
  });
}

class _CountingPlayerRepository implements PlayerRepository {
  int faceCalls = 0;

  @override
  Future<Either<Failure, PlayerFace?>> getPlayerFace(int playerId) async {
    faceCalls++;
    return const Right<Failure, PlayerFace?>(null);
  }

  @override
  Future<Either<Failure, List<Player>>> getPlayers({PlayerFilter? filter}) =>
      throw UnimplementedError();

  @override
  Future<Either<Failure, List<Player>>> getPlayersByClubId(int clubId) =>
      throw UnimplementedError();

  @override
  Future<Either<Failure, List<Player>>> getPlayersByAgentId(int agentId) =>
      throw UnimplementedError();

  @override
  Future<Either<Failure, Player>> getPlayerById(int id) =>
      throw UnimplementedError();

  @override
  Future<Either<Failure, int>> createPlayer(Player player) =>
      throw UnimplementedError();

  @override
  Future<Either<Failure, void>> updatePlayer(Player player) =>
      throw UnimplementedError();

  @override
  Future<Either<Failure, void>> deletePlayer(int id) =>
      throw UnimplementedError();

  @override
  Future<Either<Failure, List<PlayerValueHistory>>> getValueHistory(
    int playerId,
  ) => throw UnimplementedError();

  @override
  Future<Either<Failure, List<PlayerCaHistory>>> getCaHistory(int playerId) =>
      throw UnimplementedError();
}
