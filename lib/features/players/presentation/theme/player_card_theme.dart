import 'package:flutter/material.dart';

/// Oyuncunun overall (CA) aralığına göre bilgi dialog'unun rengini belirler.
///
/// Aralıklar mevcut yetenek ölçeğine (CA ~58-99) göre ayarlanmıştır; böylece
/// beş tema da oyun içinde görünür olur:
///
/// * `CA < 66`  → gri
/// * `66-70`    → sarı
/// * `71-75`    → kırmızı
/// * `76-80`    → mor
/// * `CA >= 81` → siyah
class PlayerCardTheme {
  /// Dialog'da gösterilen tema adı (ör. "PURPLE").
  final String label;

  /// Vurgu rengi: başlık çerçevesi, sekme göstergesi, butonlar, barlar.
  final Color accent;

  /// Dialog gövdesinin arka plan rengi.
  final Color background;

  /// Header gradyanının başlangıç ve bitiş renkleri.
  final Color headerStart;
  final Color headerEnd;

  const PlayerCardTheme({
    required this.label,
    required this.accent,
    required this.background,
    required this.headerStart,
    required this.headerEnd,
  });

  static PlayerCardTheme forOverall(int overall) {
    if (overall >= 81) return black;
    if (overall >= 76) return purple;
    if (overall >= 71) return red;
    if (overall >= 66) return yellow;
    return gray;
  }

  static const PlayerCardTheme gray = PlayerCardTheme(
    label: 'GRAY',
    accent: Color(0xFFB0BEC5),
    background: Color(0xFF23282B),
    headerStart: Color(0xFF3E4A50),
    headerEnd: Color(0xFF121517),
  );

  static const PlayerCardTheme yellow = PlayerCardTheme(
    label: 'YELLOW',
    accent: Color(0xFFFFD54F),
    background: Color(0xFF2A2414),
    headerStart: Color(0xFF7A5C00),
    headerEnd: Color(0xFF171206),
  );

  static const PlayerCardTheme red = PlayerCardTheme(
    label: 'RED',
    accent: Color(0xFFFF6B6B),
    background: Color(0xFF2A1618),
    headerStart: Color(0xFF7E1D22),
    headerEnd: Color(0xFF170B0C),
  );

  static const PlayerCardTheme purple = PlayerCardTheme(
    label: 'PURPLE',
    accent: Color(0xFFC49BFF),
    background: Color(0xFF231A2F),
    headerStart: Color(0xFF4E2A80),
    headerEnd: Color(0xFF150E1E),
  );

  static const PlayerCardTheme black = PlayerCardTheme(
    label: 'BLACK',
    accent: Color(0xFFE6E6E6),
    background: Color(0xFF0A0A0A),
    headerStart: Color(0xFF000000),
    headerEnd: Color(0xFF1F1F1F),
  );

  /// Oyuncunun mevkisini kart arka planında kullanılan üç ana gruba ayırır.
  static PlayerPositionGroup positionGroup(String position) {
    final p = position.trim().toUpperCase();
    if (p.isEmpty) return PlayerPositionGroup.unknown;

    if (p == 'GK' || p.startsWith('GK')) return PlayerPositionGroup.goalkeeper;

    // DMC/DM defensif orta saha sayılır; "D" ile başlasa da orta saha grubuna
    // girer.
    if (p == 'DM' || p == 'DMC' || p.startsWith('DM')) {
      return PlayerPositionGroup.midfielder;
    }

    if (p.startsWith('D') ||
        p == 'CB' ||
        p == 'LB' ||
        p == 'RB' ||
        p.contains('WB')) {
      return PlayerPositionGroup.defender;
    }

    if (p == 'ST' ||
        p == 'CF' ||
        p == 'FW' ||
        p == 'FWD' ||
        p.startsWith('LW') ||
        p.startsWith('RW')) {
      return PlayerPositionGroup.forward;
    }

    // MC, MR, ML, AMC, AML, AMR ...
    if (p.contains('M')) return PlayerPositionGroup.midfielder;

    return PlayerPositionGroup.unknown;
  }

  /// Mevki grubunun temel rengi.
  ///
  /// * Defans → yeşil
  /// * Orta saha → sarı-turuncu
  /// * Forvet → kırmızı
  /// * Kaleci → açık mavi (ayırt edilebilmesi için)
  static Color positionColor(String position) {
    switch (positionGroup(position)) {
      case PlayerPositionGroup.goalkeeper:
        return const Color(0xFF4FC3F7);
      case PlayerPositionGroup.defender:
        return const Color(0xFF4ADE80);
      case PlayerPositionGroup.midfielder:
        return const Color(0xFFF59E0B);
      case PlayerPositionGroup.forward:
        return const Color(0xFFF87171);
      case PlayerPositionGroup.unknown:
        return const Color(0xFFB0BEC5);
    }
  }

  /// Liste satırlarında kullanılan hafif saydam mevki rengi.
  static Color positionTint(String position, {double alpha = 0.14}) {
    return positionColor(position).withValues(alpha: alpha);
  }

  /// Overall'a göre hafif gölgeli kenarlık ve mevki renkli arka plan.
  ///
  /// [base] satırın mevcut arka plan rengidir; mevki rengi bunun üzerine
  /// hafifçe karıştırılır. Kenarlık ve dış gölge overall temasının vurgu
  /// rengini kullanır.
  static BoxDecoration rowDecoration({
    required String position,
    required int overall,
    double borderRadius = 12,
    Color base = const Color(0x14FFFFFF),
    double borderAlpha = 0.40,
    double glowAlpha = 0.18,
    double glowBlur = 10,
  }) {
    final theme = forOverall(overall);
    return BoxDecoration(
      color: Color.alphaBlend(positionTint(position), base),
      borderRadius: BorderRadius.circular(borderRadius),
      border: Border.all(
        color: theme.accent.withValues(alpha: borderAlpha),
        width: 1,
      ),
      boxShadow: [
        BoxShadow(
          color: theme.accent.withValues(alpha: glowAlpha),
          blurRadius: glowBlur,
          spreadRadius: 0.5,
        ),
      ],
    );
  }
}

/// Kart arka plan rengini belirleyen mevki grupları.
enum PlayerPositionGroup { goalkeeper, defender, midfielder, forward, unknown }
