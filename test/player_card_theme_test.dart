import 'package:flutter_test/flutter_test.dart';
import 'package:managergame/features/players/presentation/theme/player_card_theme.dart';

void main() {
  test('Overall aralıkları beş ayrı renk temasına eşlenir', () {
    expect(PlayerCardTheme.forOverall(58).label, 'GRAY');
    expect(PlayerCardTheme.forOverall(65).label, 'GRAY');
    expect(PlayerCardTheme.forOverall(66).label, 'YELLOW');
    expect(PlayerCardTheme.forOverall(70).label, 'YELLOW');
    expect(PlayerCardTheme.forOverall(71).label, 'RED');
    expect(PlayerCardTheme.forOverall(75).label, 'RED');
    expect(PlayerCardTheme.forOverall(76).label, 'PURPLE');
    expect(PlayerCardTheme.forOverall(80).label, 'PURPLE');
    expect(PlayerCardTheme.forOverall(81).label, 'BLACK');
    expect(PlayerCardTheme.forOverall(96).label, 'BLACK');
  });

  test('Tema arka planları ve vurgu renkleri birbirinden farklıdır', () {
    final themes = [
      PlayerCardTheme.gray,
      PlayerCardTheme.yellow,
      PlayerCardTheme.red,
      PlayerCardTheme.purple,
      PlayerCardTheme.black,
    ];

    expect(themes.map((theme) => theme.accent).toSet(), hasLength(5));
    expect(themes.map((theme) => theme.background).toSet(), hasLength(5));
  });

  test('Mevkiler kart renk gruplarına doğru eşlenir', () {
    expect(PlayerCardTheme.positionGroup('GK'), PlayerPositionGroup.goalkeeper);
    expect(PlayerCardTheme.positionGroup('DC'), PlayerPositionGroup.defender);
    expect(PlayerCardTheme.positionGroup('DR'), PlayerPositionGroup.defender);
    expect(PlayerCardTheme.positionGroup('DL'), PlayerPositionGroup.defender);
    expect(PlayerCardTheme.positionGroup('MC'), PlayerPositionGroup.midfielder);
    expect(
      PlayerCardTheme.positionGroup('DMC'),
      PlayerPositionGroup.midfielder,
    );
    expect(
      PlayerCardTheme.positionGroup('AMC'),
      PlayerPositionGroup.midfielder,
    );
    expect(PlayerCardTheme.positionGroup('ST'), PlayerPositionGroup.forward);
    expect(PlayerCardTheme.positionGroup(''), PlayerPositionGroup.unknown);

    // Defans yeşil, orta saha sarı-turuncu, forvet kırmızı olmalı.
    expect(PlayerCardTheme.positionColor('DC').green, greaterThan(200));
    expect(PlayerCardTheme.positionColor('MC').red, greaterThan(200));
    expect(PlayerCardTheme.positionColor('ST').red, greaterThan(200));
  });

  test('Mevki rengi hafif saydam olarak döner', () {
    final tint = PlayerCardTheme.positionTint('DC');
    expect(tint.a, closeTo(0.30, 0.01));
    expect(tint.green, PlayerCardTheme.positionColor('DC').green);
  });
}
