import '../core/material.dart';

extension CineThemeContext on BuildContext {
  CineColors get cine {
    final theme = Theme.of(this);
    return theme.extension<CineColors>() ??
        CineColors.forBrightness(theme.brightness);
  }
}

@immutable
class CineColors extends ThemeExtension<CineColors> {
  const CineColors({
    required this.canvas,
    required this.surface,
    required this.elevated,
    required this.outline,
    required this.ink,
    required this.muted,
    required this.accent,
    required this.onAccent,
    required this.gold,
    required this.watched,
    required this.liked,
    required this.loved,
    required this.danger,
    required this.selection,
    required this.selectionBorder,
    required this.viewer,
    required this.hover,
  });

  final Color canvas;
  final Color surface;
  final Color elevated;
  final Color outline;
  final Color ink;
  final Color muted;
  final Color accent;
  final Color onAccent;
  final Color gold;
  final Color watched;
  final Color liked;
  final Color loved;
  final Color danger;
  final Color selection;
  final Color selectionBorder;
  final Color viewer;
  final Color hover;

  // Full-bleed photography always carries bright type on a dark scrim.
  static const scrim = Color(0xFF090C13);
  static const barrier = Color(0xB0090C13);

  static CineColors forBrightness(Brightness brightness) =>
      brightness == Brightness.light ? light : dark;

  static const dark = CineColors(
    canvas: Color(0xFF090D16),
    surface: Color(0xFF121B2A),
    elevated: Color(0xFF1B273A),
    outline: Color(0xFF2F405A),
    ink: Color(0xFFF4F6FC),
    muted: Color(0xFFAAB6C9),
    accent: Color(0xFF81AEFF),
    onAccent: Color(0xFF071426),
    gold: Color(0xFFF5CC83),
    watched: Color(0xFF70D8B1),
    liked: Color(0xFFFFB767),
    loved: Color(0xFFFF86AD),
    danger: Color(0xFFFF9C9F),
    selection: Color(0xFF192E50),
    selectionBorder: Color(0xFF294B7D),
    viewer: Color(0xFF080B11),
    hover: Color(0xFF9CAFCB),
  );

  static const light = CineColors(
    canvas: Color(0xFFF6F2EA),
    surface: Color(0xFFFFFDF8),
    elevated: Color(0xFFEEE9E0),
    outline: Color(0xFFD4CDC1),
    ink: Color(0xFF201E29),
    muted: Color(0xFF605B62),
    accent: Color(0xFF324DA5),
    onAccent: Color(0xFFFFFFFF),
    gold: Color(0xFF894D09),
    watched: Color(0xFF006848),
    liked: Color(0xFF9A4903),
    loved: Color(0xFFB11951),
    danger: Color(0xFFAB2131),
    selection: Color(0xFFE3E8FC),
    selectionBorder: Color(0xFFABBCEB),
    viewer: Color(0xFFEAE5DC),
    hover: Color(0xFF514B63),
  );

  @override
  CineColors copyWith({
    Color? canvas,
    Color? surface,
    Color? elevated,
    Color? outline,
    Color? ink,
    Color? muted,
    Color? accent,
    Color? onAccent,
    Color? gold,
    Color? watched,
    Color? liked,
    Color? loved,
    Color? danger,
    Color? selection,
    Color? selectionBorder,
    Color? viewer,
    Color? hover,
  }) => CineColors(
    canvas: canvas ?? this.canvas,
    surface: surface ?? this.surface,
    elevated: elevated ?? this.elevated,
    outline: outline ?? this.outline,
    ink: ink ?? this.ink,
    muted: muted ?? this.muted,
    accent: accent ?? this.accent,
    onAccent: onAccent ?? this.onAccent,
    gold: gold ?? this.gold,
    watched: watched ?? this.watched,
    liked: liked ?? this.liked,
    loved: loved ?? this.loved,
    danger: danger ?? this.danger,
    selection: selection ?? this.selection,
    selectionBorder: selectionBorder ?? this.selectionBorder,
    viewer: viewer ?? this.viewer,
    hover: hover ?? this.hover,
  );

  @override
  CineColors lerp(CineColors? other, double t) {
    if (other == null || other == this) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return CineColors(
      canvas: mix(canvas, other.canvas),
      surface: mix(surface, other.surface),
      elevated: mix(elevated, other.elevated),
      outline: mix(outline, other.outline),
      ink: mix(ink, other.ink),
      muted: mix(muted, other.muted),
      accent: mix(accent, other.accent),
      onAccent: mix(onAccent, other.onAccent),
      gold: mix(gold, other.gold),
      watched: mix(watched, other.watched),
      liked: mix(liked, other.liked),
      loved: mix(loved, other.loved),
      danger: mix(danger, other.danger),
      selection: mix(selection, other.selection),
      selectionBorder: mix(selectionBorder, other.selectionBorder),
      viewer: mix(viewer, other.viewer),
      hover: mix(hover, other.hover),
    );
  }
}
