import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:cinevault/core/material.dart';
import 'package:cinevault/providers/appearance.dart';
import 'package:cinevault/ui/artwork_palette.dart';
import 'package:cinevault/ui/artwork_theme.dart';
import 'package:cinevault/ui/design_system.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

void main() {
  test(
    'appearance restores all modes and a selection during startup wins',
    () async {
      final dir = await Directory.systemTemp.createTemp('cinevault-appearance');
      Hive.init(dir.path);
      addTearDown(() async {
        await Hive.close();
        await dir.delete(recursive: true);
      });
      final box = await Hive.openBox<String>('appearance_preferences');
      await box.put('theme-mode', 'unknown');
      var preferences = AppearanceController(initializeHive: () async {});
      await preferences.ready;
      expect(preferences.mode, ThemeMode.dark);
      for (final mode in [ThemeMode.light, ThemeMode.system, ThemeMode.dark]) {
        await preferences.select(mode);
        preferences.dispose();
        await Hive.close();
        preferences = AppearanceController(initializeHive: () async {});
        await preferences.ready;
        expect(preferences.mode, mode);
      }
      preferences.dispose();
      final gate = Completer<void>();
      final early = AppearanceController(initializeHive: () => gate.future);
      await early.select(ThemeMode.light);
      gate.complete();
      await early.ready;
      expect(early.mode, ThemeMode.light);
      expect(
        Hive.box<String>('appearance_preferences').get('theme-mode'),
        'light',
      );
      early.dispose();
    },
  );

  test('appearance still works without local storage', () async {
    final preferences = AppearanceController(
      initializeHive: () async => throw StateError('unavailable'),
    );
    await preferences.ready;
    await preferences.select(ThemeMode.system);
    expect(preferences.mode, ThemeMode.system);
    preferences.dispose();
  });

  test('sampling preserves distinct swatches, ignoring transparent pixels', () {
    final rgba = Uint8List.fromList([
      for (int i = 0; i < 12; i++) ...[21, 183, 211, 255],
      for (int i = 0; i < 6; i++) ...[233, 41, 78, 255],
      for (int i = 0; i < 24; i++) ...[255, 255, 0, 0],
    ]);
    final result = ArtworkPalette.extract(rgba)!;
    expect(result.dominant, const Color(0xff15b7d3));
    expect(result.companion, const Color(0xffe9294e));
    expect(ArtworkPalette.extract(Uint8List(4)), isNull);
    final mono = ArtworkPalette.extract(Uint8List.fromList([70, 70, 70, 255]))!;
    expect(mono.dominant, mono.companion);
    expect(
      mono.adapt(CineColors.light, Brightness.light).elevated.r,
      mono.adapt(CineColors.light, Brightness.light).elevated.g,
    );
  });

  test('cache shares swatches by path and evicts the least recently used', () {
    final cache = PaletteCache(capacity: 2);
    const first = ArtworkPalette(Colors.teal, Colors.blue, Colors.yellow);
    const second = ArtworkPalette(Colors.red, Colors.orange, Colors.pink);
    cache.remember('one', first);
    cache.remember('two', second);
    expect(cache.remember('one', second), same(first));
    cache.remember('three', second);
    expect(cache['one'], same(first));
    expect(cache['two'], isNull);
    expect(ArtworkPalette.combine(null, second), same(second));
  });

  for (final brightness in Brightness.values) {
    test('theme and artwork foreground contrast in $brightness', () {
      final base = CineColors.forBrightness(brightness);
      void readable(Color a, Color b) => expect(
        ArtworkPalette.contrast(a, b),
        greaterThanOrEqualTo(4.5),
        reason: '$a on $b',
      );
      for (final bg in [base.surface, base.canvas, base.elevated]) {
        for (final fg in [
          base.ink,
          base.muted,
          base.gold,
          base.watched,
          base.liked,
          base.loved,
          base.accent,
          base.danger,
        ]) {
          readable(fg, bg);
        }
      }
      for (int hue = 0; hue < 360; hue += 10) {
        Color swatch(int offset) =>
            HSLColor.fromAHSL(1, (hue + offset) % 360.0, 1, .5).toColor();
        final c = ArtworkPalette(
          swatch(0),
          swatch(90),
          swatch(180),
        ).adapt(base, brightness);
        for (final bg in [c.surface, c.elevated, c.selection, c.canvas]) {
          for (final fg in [c.ink, c.accent, c.muted, c.gold]) {
            readable(fg, bg);
          }
        }
        readable(c.onAccent, c.accent);
      }
    });
  }

  testWidgets(
    'canonical artwork wins independent of order, stale galleries and theme',
    (tester) async {
      const poster = ArtworkPalette(Colors.red, Colors.yellow, Colors.pink);
      const backdrop = ArtworkPalette(Colors.blue, Colors.green, Colors.cyan);
      late BuildContext inside;
      Widget page(Brightness brightness) => MaterialApp(
        theme: cineTheme(brightness),
        home: ArtworkTheme(
          primary: 'back',
          poster: 'poster',
          child: Builder(
            builder: (context) {
              inside = context;
              return ColoredBox(color: context.cine.elevated);
            },
          ),
        ),
      );
      await tester.pumpWidget(page(Brightness.dark));
      ArtworkTheme.publish(inside, 'poster', poster);
      await tester.pumpAndSettle();
      ArtworkTheme.publish(inside, 'back', backdrop);
      await tester.pumpAndSettle();
      final palette = ArtworkPalette.combine(backdrop, poster)!;
      expect(
        inside.cine.elevated,
        palette.adapt(CineColors.dark, Brightness.dark).elevated,
      );
      ArtworkTheme.publish(inside, 'other', poster);
      await tester.pumpWidget(page(Brightness.light));
      await tester.pumpAndSettle();
      expect(
        inside.cine.elevated,
        palette.adapt(CineColors.light, Brightness.light).elevated,
      );
      expect(
        inside.cine.selection,
        palette.adapt(CineColors.light, Brightness.light).selection,
      );
    },
  );
}
