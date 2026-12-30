import 'package:flutter/material.dart';

enum PlayerBackgroundStyle {
  gradient(
    'Color Gradient',
    'Smooth top-to-bottom gradient from album artwork',
  ),
  ambientBlur('Ambient Blur', 'Blurred album artwork with soft drifting color'),
  solid('Solid AMOLED', 'Pure black background with no color tint');

  const PlayerBackgroundStyle(this.label, this.subtitle);
  final String label;
  final String subtitle;
}

/// Audenic design tokens — obsidian surfaces, warm ivory type, and a
/// champagne-gold signature accent for a refined, premium feel.
@immutable
class AudenicPalette {
  const AudenicPalette({
    required this.isDark,
    required this.canvas,
    required this.surface,
    required this.subtle,
    required this.border,
    required this.inputBorder,
    required this.textPrimary,
    required this.textBody,
    required this.textMuted,
    required this.iconIdle,
    required this.iconActive,
    required this.toastBg,
    required this.toastText,
    required this.brandAccent,
    required this.brandAccentPressed,
    required this.onAccent,
    this.accentSoft = const Color(0x26E8C17B),
    this.accentGlow = const Color(0x40E8C17B),
    this.heroTop = const Color(0xFF1C1710),
    this.heroBottom = const Color(0xFF0A0A0D),
    this.radiusScale = 1.0,
  });

  final bool isDark;
  final Color canvas;
  final Color surface;
  final Color subtle;
  final Color border;
  final Color inputBorder;
  final Color textPrimary;
  final Color textBody;
  final Color textMuted;
  final Color iconIdle;
  final Color iconActive;
  final Color toastBg;
  final Color toastText;
  final Color brandAccent;
  final Color brandAccentPressed;
  final Color onAccent;
  final Color accentSoft;
  final Color accentGlow;
  final Color heroTop;
  final Color heroBottom;
  final double radiusScale;

  static const amoledDark = AudenicPalette(
    isDark: true,
    canvas: Color(0xFF07080B),
    surface: Color(0xFF111318),
    subtle: Color(0xFF1A1D25),
    border: Color(0xFF252934),
    inputBorder: Color(0xFF343A48),
    textPrimary: Color(0xFFF8F6F1),
    textBody: Color(0xFFD8D7D2),
    textMuted: Color(0xFF999DA8),
    iconIdle: Color(0xFF727784),
    iconActive: Color(0xFFF8F6F1),
    toastBg: Color(0xFF1B1E26),
    toastText: Color(0xFFF8F6F1),
    brandAccent: Color(0xFFE8C17B),
    brandAccentPressed: Color(0xFFD5AC64),
    onAccent: Color(0xFF16120A),
    accentSoft: Color(0x26E8C17B),
    accentGlow: Color(0x3DE8C17B),
    heroTop: Color(0xFF21190F),
    heroBottom: Color(0xFF0A0B0F),
  );

  static const light = AudenicPalette(
    isDark: false,
    canvas: Color(0xFFF7F6F3),
    surface: Color(0xFFFFFFFF),
    subtle: Color(0xFFEFEDE8),
    border: Color(0xFFE3DFD6),
    inputBorder: Color(0xFFCEC8BB),
    textPrimary: Color(0xFF17161A),
    textBody: Color(0xFF3D3B42),
    textMuted: Color(0xFF6F6D76),
    iconIdle: Color(0xFF98959E),
    iconActive: Color(0xFF48454E),
    toastBg: Color(0xFF1B1A1E),
    toastText: Color(0xFFF8F6F1),
    brandAccent: Color(0xFFB38336),
    brandAccentPressed: Color(0xFF9A6E29),
    onAccent: Color(0xFFFFFFFF),
    accentSoft: Color(0x22B38336),
    accentGlow: Color(0x30B38336),
    heroTop: Color(0xFFF5ECD9),
    heroBottom: Color(0xFFF7F6F3),
  );

  Color albumTintOverlay(Color color) =>
      color.withValues(alpha: isDark ? 0.42 : 0.18);

  static const double radiusCompact = 8;
  static const double radiusControl = 12;
  static const double radiusCard = 18;
  static const double radiusSheet = 24;
}

class AudenicThemeExtension extends ThemeExtension<AudenicThemeExtension> {
  const AudenicThemeExtension(this.palette);

  final AudenicPalette palette;

  @override
  AudenicThemeExtension copyWith({AudenicPalette? palette}) {
    return AudenicThemeExtension(palette ?? this.palette);
  }

  @override
  AudenicThemeExtension lerp(ThemeExtension<AudenicThemeExtension>? other, double t) {
    if (other is! AudenicThemeExtension) return this;
    return t < 0.5 ? this : other;
  }
}

extension AudenicPaletteContext on BuildContext {
  AudenicPalette get palette =>
      Theme.of(this).extension<AudenicThemeExtension>()?.palette ??
      AudenicPalette.amoledDark;
}
