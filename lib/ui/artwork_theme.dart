import '../core/material.dart';
import 'artwork_palette.dart';
import 'design_system.dart';

/// Only the canonical images selected by the detail page can color its UI.
/// Galleries, related posters and late completions never compete for the tint.
class ArtworkTheme extends StatefulWidget {
  const ArtworkTheme({
    required this.primary,
    this.poster,
    this.paintBackground = true,
    required this.child,
    super.key,
  });

  final String? primary, poster;
  final bool paintBackground;
  final Widget child;

  static final cache = PaletteCache();

  static bool surrounds(BuildContext context) =>
      context.findAncestorStateOfType<_ArtworkThemeState>() != null;

  static void publish(
    BuildContext context,
    String path,
    ArtworkPalette palette,
  ) => context.findAncestorStateOfType<_ArtworkThemeState>()?.accept(
    path,
    palette,
  );

  @override
  State<ArtworkTheme> createState() => _ArtworkThemeState();
}

class _ArtworkThemeState extends State<ArtworkTheme> {
  late ArtworkPalette? _primary = ArtworkTheme.cache[widget.primary];
  late ArtworkPalette? _poster = ArtworkTheme.cache[widget.poster];

  @override
  void didUpdateWidget(ArtworkTheme oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.primary != oldWidget.primary) {
      _primary = ArtworkTheme.cache[widget.primary];
    }
    if (widget.poster != oldWidget.poster) {
      _poster = ArtworkTheme.cache[widget.poster];
    }
  }

  void accept(String path, ArtworkPalette palette) {
    if (!mounted) return;
    if (path == widget.primary && palette != _primary) {
      setState(() => _primary = palette);
    } else if (path == widget.poster && palette != _poster) {
      setState(() => _poster = palette);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = ArtworkPalette.combine(_primary, _poster);
    final colors =
        palette?.adapt(context.cine, theme.brightness) ?? context.cine;
    final duration = cineMotion(context, 280);
    return Theme(
      data: theme.copyWith(
        extensions: [colors],
        chipTheme: theme.chipTheme.copyWith(
          backgroundColor: colors.surface,
          selectedColor: colors.selection,
          checkmarkColor: colors.accent,
          side: BorderSide(color: colors.outline),
        ),
        colorScheme: theme.colorScheme.copyWith(
          primary: colors.accent,
          onPrimary: colors.onAccent,
          secondaryContainer: colors.surface,
          onSecondaryContainer: colors.accent,
          surface: colors.surface,
          onSurfaceVariant: colors.muted,
          outline: colors.outline,
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: theme.outlinedButtonTheme.style?.copyWith(
            side: WidgetStatePropertyAll(
              BorderSide(color: colors.selectionBorder),
            ),
          ),
        ),
      ),
      child: AnimatedContainer(
        duration: duration,
        decoration: widget.paintBackground
            ? BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [colors.elevated, colors.selection, colors.canvas],
                  stops: const [0, .49, 1],
                ),
              )
            : null,
        child: widget.child,
      ),
    );
  }
}
