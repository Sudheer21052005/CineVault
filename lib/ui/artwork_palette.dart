import 'dart:math' as math;
import 'dart:typed_data';

import '../core/material.dart';
import 'cine_colors.dart';

/// Raw swatches are independent of device brightness and decode dimensions.
@immutable
class ArtworkPalette {
  const ArtworkPalette(this.dominant, this.companion, this.highlight);

  final Color dominant;
  final Color companion;
  final Color highlight;

  static double _distance(Color a, Color b) {
    final r = a.r - b.r, g = a.g - b.g, blue = a.b - b.b;
    return r * r + g * g + blue * blue;
  }

  static double _chroma(Color color) =>
      math.max(color.r, math.max(color.g, color.b)) -
      math.min(color.r, math.min(color.g, color.b));

  /// Group nearby pixels in RGB space. Retain the original means, including
  /// muted portraits and monochrome frames, without snapping hues to a wheel.
  static ArtworkPalette? extract(Uint8List rgba) {
    final bins = <int, _Cluster>{};
    for (int i = 0; i + 3 < rgba.length; i += 4) {
      if (rgba[i + 3] < 160) continue;
      final r = rgba[i], g = rgba[i + 1], b = rgba[i + 2];
      final key = (r >> 4) << 8 | (g >> 4) << 4 | (b >> 4);
      (bins[key] ??= _Cluster()).add(r, g, b);
    }
    if (bins.isEmpty) return null;
    final samples = bins.values.toList();
    // Merge nearby bins in population order to avoid choosing three variants
    // of the same large patch of color.
    samples.sort((a, b) => b.count.compareTo(a.count));
    final groups = <_Cluster>[];
    for (final sample in samples) {
      final color = sample.mean;
      final match = groups
          .where((group) => _distance(group.mean, color) < .043)
          .firstOrNull;
      if (match == null) {
        groups.add(sample);
      } else {
        match.add(sample.r, sample.g, sample.b, sample.count);
      }
    }
    Color pick(double Function(Color) score) {
      double best = -1;
      Color winner = groups.first.mean;
      for (final group in groups) {
        final value = math.sqrt(group.count) * score(group.mean);
        if (value > best) {
          best = value;
          winner = group.mean;
        }
      }
      return winner;
    }

    final base = pick((c) => .10 + _chroma(c));
    final second = pick((c) => (.14 + _chroma(c)) * _distance(base, c));
    final bright = pick(
      (c) => math.pow(_chroma(c), 2).toDouble() * (1 + _distance(base, c)),
    );
    return ArtworkPalette(base, second, bright);
  }

  /// A backdrop owns the main field. A poster can supply a contrasting edge
  /// and accent regardless of which file finishes decoding first.
  static ArtworkPalette? combine(
    ArtworkPalette? backdrop,
    ArtworkPalette? poster,
  ) {
    if (backdrop == null) return poster;
    if (poster == null || identical(backdrop, poster)) return backdrop;
    final edge =
        _distance(backdrop.dominant, poster.dominant) > .07 &&
            _chroma(poster.dominant) > .08
        ? poster.dominant
        : backdrop.companion;
    return ArtworkPalette(
      backdrop.dominant,
      edge,
      _chroma(poster.highlight) > .15 ? poster.highlight : backdrop.highlight,
    );
  }

  CineColors adapt(CineColors base, Brightness brightness) {
    final light = brightness == Brightness.light;
    Color tone(Color raw, double level) {
      final hsl = HSLColor.fromColor(raw);
      final chroma = _chroma(raw);
      // Respect silver-screen photography. Near-black noise is not a hue.
      final saturation = chroma < .055
          ? chroma
          : (.29 + .55 * hsl.saturation + .2 * chroma).clamp(0.0, .90);
      return HSLColor.fromAHSL(1, hsl.hue, saturation, level).toColor();
    }

    final field = tone(dominant, light ? .86 : .17);
    final edge = tone(companion, light ? .89 : .14);
    final panel = tone(dominant, light ? .967 : .105);
    final target = light ? Colors.black : Colors.white;
    Color readable(Color candidate) {
      for (final bg in [field, edge, panel, base.canvas]) {
        // Mid-transition surfaces can temporarily have no compliant tone.
        for (var step = 0; step < 28 && contrast(candidate, bg) < 4.6; step++) {
          candidate = Color.lerp(candidate, target, .08)!;
        }
      }
      return candidate;
    }

    final accent = readable(tone(highlight, light ? .36 : .72));
    return base.copyWith(
      surface: panel,
      elevated: field,
      selection: edge,
      selectionBorder: Color.lerp(field, accent, .52),
      outline: Color.lerp(panel, accent, .29),
      muted: readable(Color.lerp(base.muted, base.ink, .28)!),
      accent: accent,
      onAccent: light ? Colors.white : Colors.black,
      gold: readable(base.gold),
    );
  }

  static double contrast(Color a, Color b) {
    final x = a.computeLuminance() + .05, y = b.computeLuminance() + .05;
    return math.max(x, y) / math.min(x, y);
  }
}

class _Cluster {
  int r = 0, g = 0, b = 0, count = 0;
  Color? _mean;
  Color get mean =>
      _mean ??= Color.fromARGB(255, r ~/ count, g ~/ count, b ~/ count);

  void add(int red, int green, int blue, [int weight = 1]) {
    count += weight;
    r += red;
    g += green;
    b += blue;
    _mean = null;
  }
}

class PaletteCache {
  PaletteCache({this.capacity = 96}) : assert(capacity > 0);
  final int capacity;
  final _byPath = <String, ArtworkPalette>{};

  ArtworkPalette? operator [](String? path) {
    if (path == null) return null;
    final hit = _byPath.remove(path);
    if (hit != null) _byPath[path] = hit;
    return hit;
  }

  ArtworkPalette remember(String path, ArtworkPalette palette) {
    final existing = this[path];
    if (existing != null) return existing;
    if (_byPath.length >= capacity) _byPath.remove(_byPath.keys.first);
    return _byPath[path] = palette;
  }
}
