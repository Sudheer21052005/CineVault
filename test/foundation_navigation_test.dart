import 'package:cinevault/app/application.dart';
import 'package:cinevault/app/route_contract.dart';
import 'package:cinevault/catalogue/catalogue_repository.dart';
import 'package:cinevault/catalogue/entity_ref.dart';
import 'package:cinevault/core/material.dart';
import 'package:cinevault/core/network/tmdb_transport.dart';
import 'package:cinevault/core/performance.dart';
import 'package:cinevault/library/library_repository.dart';
import 'package:cinevault/library/personal_library.dart';
import 'package:cinevault/models/watchlist_item.dart';
import 'package:cinevault/providers/watchlist_provider.dart';
import 'package:cinevault/ui/catalogue_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:http/testing.dart';

import 'support/memory_library_store.dart';
import 'support/tmdb_fixture.dart';

void main() {
  testWidgets(
    'tablet Discover validates dates, switches media and clears the upcoming preset',
    (tester) async {
      await _mount(tester);
      tester.view.physicalSize = const Size(820, 950);
      await tester.binding.handlePushRoute('/discover/upcoming-movies');
      await tester.pumpAndSettle();
      Future<void> tap(Finder target) async {
        await tester.ensureVisible(target);
        await tester.pumpAndSettle();
        await tester.tap(target);
        await tester.pumpAndSettle();
      }

      await tap(find.widgetWithText(SegmentedButton<MediaKind>, 'TV Shows'));
      expect(find.text('Upcoming TV Shows'), findsWidgets);
      await tap(find.text('Filters'));
      await tester.enterText(find.byType(TextFormField).at(1), '1900');
      await tap(find.text('Apply filters'));
      expect(find.text('Choose a future end'), findsOneWidget);
      await tap(find.text('Reset'));
      await tap(find.widgetWithText(FilterChip, 'Drama'));
      await tester.enterText(find.byType(TextFormField).at(2), '30');
      await tester.enterText(find.byType(TextFormField).at(3), '55');
      await tap(find.text('Apply filters'));
      expect(find.text('30–55 min'), findsOneWidget);
      expect(find.text('Breaking Bad'), findsOneWidget);
      expect(find.text('Advanced Discover'), findsWidgets);
      await tap(find.text('Clear all'));
      expect(find.text('30–55 min'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  for (final width in [1440.0, 390.0]) {
    testWidgets(
      'appearance preserves filtered results, scroll and details at $width',
      (tester) async {
        final harness = await _mount(tester);
        tester.view.physicalSize = Size(width, 710);
        tester.platformDispatcher.platformBrightnessTestValue =
            Brightness.light;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        await tester.binding.handlePushRoute(
          '/discover/advanced?kind=movie&genre=28&from=1925',
        );
        await tester.pumpAndSettle();
        final appearance = find.byTooltip('Appearance');
        Brightness current() => Theme.of(tester.element(appearance)).brightness;
        Future<void> select(String mode) async {
          await tester.tap(appearance);
          await tester.pumpAndSettle();
          await tester.tap(find.text(mode).last);
          await tester.pumpAndSettle();
        }

        expect(current(), Brightness.dark);
        final card = find.byWidgetPredicate(
          (w) => w is PosterCard && w.media.id == 27205,
        );
        await tester.ensureVisible(card);
        await tester.pumpAndSettle();
        final position = tester.getTopLeft(card);
        final requests = harness.tmdb.paths
            .where((p) => p == '/3/discover/movie')
            .length;
        await select('Light');
        expect(current(), Brightness.light);
        expect(tester.getTopLeft(card), position);
        expect(
          harness.tmdb.paths.where((p) => p == '/3/discover/movie').length,
          requests,
        );
        await tester.tap(card);
        await tester.pumpAndSettle();
        await select('System');
        tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
        await tester.pumpAndSettle();
        expect(current(), Brightness.dark);
        expect(find.text('Runtime: 148 minutes'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(card), position);
        // At phone widths the chip row can be outside the sliver cache.
        Scrollable.of(tester.element(card)).position.jumpTo(0);
        await tester.pumpAndSettle();
        expect(find.text('From 1925-01-01'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Advanced Discover filters, back navigation and Quick Log at $width',
      (tester) async {
        final store = MemoryLibraryStore();
        final harness = await _mount(tester, store: store);
        tester.view.physicalSize = Size(width, 844);
        await tester.binding.handlePushRoute('/discover');
        await tester.pumpAndSettle();
        Future<void> tap(Finder finder) async {
          await tester.ensureVisible(finder);
          await tester.pumpAndSettle();
          await tester.tap(finder);
          await tester.pumpAndSettle();
        }

        await tap(find.text('Advanced Discover').last);
        await tap(find.text('Filters'));
        await tap(find.widgetWithText(FilterChip, 'Action'));
        await tap(find.widgetWithText(FilterChip, 'Science Fiction'));
        await tap(find.widgetWithText(ChoiceChip, 'Match All'));
        await tester.enterText(find.byType(TextFormField).first, '1925');
        await tester.enterText(find.byType(TextFormField).at(1), '2040');
        await tap(find.widgetWithText(ChoiceChip, 'Unmarked'));
        await tap(find.text('Apply filters'));
        expect(find.text('Match All'), findsOneWidget);
        expect(find.text('From 1925-01-01'), findsOneWidget);
        expect(find.text('Through 2040-12-31'), findsOneWidget);
        await tap(find.byTooltip('Remove Action'));
        expect(find.text('Match All'), findsNothing);
        final card = find.byWidgetPredicate(
          (w) => w is PosterCard && w.media.id == 27205,
        );
        await tester.ensureVisible(card);
        await tester.pumpAndSettle();
        final y = tester.getTopLeft(card).dy;
        final requests = harness.tmdb.paths
            .where((v) => v == '/3/discover/movie')
            .length;
        await tester.tap(card);
        await tester.pumpAndSettle();
        expect(find.text('Runtime: 148 minutes'), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(tester.getTopLeft(card).dy, closeTo(y, .1));
        expect(
          harness.tmdb.paths.where((v) => v == '/3/discover/movie'),
          hasLength(requests),
        );
        expect(find.text('Science Fiction'), findsOneWidget);
        await tap(find.text('Quick Log'));
        await tap(card);
        expect(store.titles.values.single.status, WatchStatus.watched);
        expect(card, findsNothing);
        await tap(find.text('Undo'));
        expect(card, findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('Quick Log, Undo, reactions and Search reselect at $width', (
      tester,
    ) async {
      final store = MemoryLibraryStore();
      final harness = await _mount(tester, store: store);
      tester.view.physicalSize = Size(width, 844);
      await tester.binding.handlePushRoute('/search?q=Inception&scope=movie');
      await tester.pumpAndSettle();
      final field = find.byType(TextField);
      final nav = find.descendant(
        of: find.byKey(
          ValueKey(width < 600 ? 'mobile-bottom-nav' : 'desktop-sidebar'),
        ),
        matching: find.text('Search'),
      );
      final card = find.byWidgetPredicate(
        (w) => w is PosterCard && w.media.id == 27205,
      );
      Future<void> tap(Finder finder) async {
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await tap(nav);
      expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
      tester.testTextInput.hide();
      expect(tester.testTextInput.isVisible, isFalse);
      await tap(nav);
      expect(tester.testTextInput.isVisible, isTrue);
      expect(tester.widget<TextField>(field).controller!.text, 'Inception');
      expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Movies'))
            .selected,
        isTrue,
      );
      expect(
        harness.tmdb.paths.where((path) => path == '/3/search/movie'),
        hasLength(1),
      );
      await tap(
        width < 600 ? find.byTooltip('Quick Log') : find.text('Quick Log'),
      );
      await tap(card);
      expect(store.titles['movie-27205']?.status, WatchStatus.watched);
      expect(find.text('Watched · Inception'), findsOneWidget);
      await tap(find.text('Undo'));
      expect(store.titles, isEmpty);
      await tap(card);
      await tap(find.byTooltip('Change status for Inception · Watched'));
      await tap(find.widgetWithText(MenuItemButton, 'Loved It'));
      expect(store.titles.values.single.status, WatchStatus.lovedIt);
      await tap(
        width < 600
            ? find.byTooltip('Exit Quick Log')
            : find.text('Exit Quick Log'),
      );
      await tap(card);
      expect(
        find.byTooltip('Viewing status for Inception · Loved It'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('My Library opens personal tools and statistics at $width', (
      tester,
    ) async {
      final personal = PersonalLibrary(_EmptyPersonalStore());
      addTearDown(personal.dispose);
      await _mount(tester, personal: personal);
      tester.view.physicalSize = Size(width, 844);
      await tester.binding.handlePushRoute('/library/watchlist');
      await tester.pumpAndSettle();
      for (final (label, marker) in [
        ('Diary', 'Your diary is empty.'),
        ('Lists', 'Create a list'),
        ('TV progress', 'No episode progress yet.'),
      ]) {
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(find.text(marker), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }
      await tester.tap(find.widgetWithText(TextButton, 'Statistics'));
      await tester.pumpAndSettle();
      expect(find.text('Your library and viewing activity.'), findsOneWidget);
    });

    testWidgets(
      'Home, Discover and Search share interactive badges at $width',
      (tester) async {
        final store = MemoryLibraryStore();
        await _mount(tester, store: store);
        tester.view.physicalSize = Size(width, 844);
        await tester.pumpAndSettle();

        final card = find.byWidgetPredicate(
          (widget) =>
              widget is PosterCard &&
              widget.media.id == 27205 &&
              (widget.heroTag.startsWith('feed-trending-') ||
                  widget.heroTag.startsWith('search-')),
        );
        Future<void> revealCard() async {
          await tester.scrollUntilVisible(
            card,
            240,
            scrollable: find.byType(Scrollable).first,
          );
          await tester.pumpAndSettle();
        }

        await revealCard();
        expect(
          find.byTooltip('Change status for Inception · Unmarked'),
          findsNothing,
        );
        await tester.longPress(card);
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(MenuItemButton, 'Want to Watch'));
        await tester.pumpAndSettle();
        expect(store.titles['movie-27205']?.status, WatchStatus.wantToWatch);

        await tester.binding.handlePushRoute('/discover');
        await tester.pumpAndSettle();
        await revealCard();
        await tester.tap(
          find.descendant(
            of: card,
            matching: find.byTooltip(
              'Change status for Inception · Want to Watch',
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(MenuItemButton, 'Loved It'));
        await tester.pumpAndSettle();
        expect(store.titles['movie-27205']?.status, WatchStatus.lovedIt);

        await tester.binding.handlePushRoute('/search?q=Inception&scope=movie');
        await tester.pumpAndSettle();
        expect(
          find.byTooltip('Change status for Inception · Loved It'),
          findsOneWidget,
        );
        await tester.tap(card);
        await tester.pumpAndSettle();
        expect(
          find.byTooltip('Viewing status for Inception · Loved It'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Library shelves, reactions, search, sort and views at $width',
      (tester) async {
        final store = MemoryLibraryStore();
        for (final (index, (type, title, status)) in [
          ('movie', 'Arrival', WatchStatus.wantToWatch),
          ('movie', 'Inception', WatchStatus.lovedIt),
          ('movie', 'Gravity', WatchStatus.watched),
          ('tv', 'Dark', WatchStatus.likedIt),
          ('tv', 'Saved notes', WatchStatus.unmarked),
        ].indexed) {
          final item = WatchlistItem(
            id: index + 1,
            type: type,
            title: title,
            status: status,
            notes: 'Notes',
          );
          store.titles[item.key] = item;
        }
        await _mount(tester, store: store);
        tester.view.physicalSize = Size(width, 844);
        await tester.binding.handlePushRoute('/library/watchlist');
        await tester.pumpAndSettle();
        Future<void> tap(Finder target) async {
          await tester.ensureVisible(target);
          await tester.pumpAndSettle();
          await tester.tap(target);
          await tester.pumpAndSettle();
        }

        expect(find.text('Arrival'), findsOneWidget);
        await tap(find.text('Watched'));
        expect(find.text('Movies · 2'), findsOneWidget);
        expect(find.text('TV shows · 1'), findsOneWidget);
        await tap(find.widgetWithText(ChoiceChip, 'Watched'));
        expect(find.text('Gravity'), findsOneWidget);
        expect(find.text('Dark'), findsNothing);
        await tap(find.widgetWithText(ChoiceChip, 'All'));
        await tap(find.text('TV shows · 1'));
        expect(find.text('Dark'), findsOneWidget);
        expect(find.text('Inception'), findsNothing);
        await tap(find.text('All media'));
        await tap(find.byTooltip('List view'));
        await tap(find.byTooltip('Sort by Recently added'));
        await tap(
          find.ancestor(
            of: find.text('Title A–Z'),
            matching: find.bySubtype<CheckedPopupMenuItem>(),
          ),
        );
        expect(find.byTooltip('Sort by Title A–Z'), findsOneWidget);
        expect(
          tester.getTopLeft(find.text('Dark')).dy,
          lessThan(tester.getTopLeft(find.text('Gravity')).dy),
        );
        await tester.enterText(find.byType(TextField), 'ince');
        await tester.pumpAndSettle();
        expect(find.text('Inception'), findsOneWidget);
        expect(find.text('Gravity'), findsNothing);
        await tap(find.byTooltip('Change status for Inception · Loved It'));
        await tap(find.widgetWithText(MenuItemButton, 'Want to Watch'));
        expect(find.text('Inception'), findsNothing);
        await tap(find.byTooltip('Clear library search'));
        await tap(find.text('Unmarked'));
        expect(find.text('Saved notes'), findsOneWidget);
        await tap(find.text('Want to Watch'));
        await tap(find.byTooltip('Grid view'));
        expect(
          find.byTooltip('Change status for Inception · Want to Watch'),
          findsOneWidget,
        );
      },
    );
  }

  testWidgets('detail selection and watchlist edits share the same status', (
    tester,
  ) async {
    final store = MemoryLibraryStore();
    await _mount(tester, store: store);
    await tester.binding.handlePushRoute('/movie/27205');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Viewing status for Inception · Unmarked'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Liked It'));
    await tester.pumpAndSettle();
    expect(store.titles['movie-27205']?.status, WatchStatus.likedIt);
    await tester.binding.handlePushRoute('/library/watchlist');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Liked It'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Options for Inception'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Viewing status for Inception · Liked It'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(MenuItemButton, 'Loved It'));
    await tester.pumpAndSettle();
    expect(store.titles['movie-27205']?.status, WatchStatus.likedIt);
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    expect(find.text('No saved titles match these filters.'), findsOneWidget);
    await tester.binding.handlePushRoute('/movie/27205');
    await tester.pumpAndSettle();
    expect(
      find.byTooltip('Viewing status for Inception · Loved It'),
      findsOneWidget,
    );
  });

  testWidgets('desktop navigation remains exposed beside a nested route', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    try {
      await _mount(tester);
      expect(find.bySemanticsLabel('About CineVault'), findsOneWidget);
      await tester.tap(find.text('Now Playing').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Inception').first);
      await tester.pumpAndSettle();
      expect(find.text('Runtime: 148 minutes'), findsOneWidget);
      expect(find.bySemanticsLabel('About CineVault'), findsOneWidget);
    } finally {
      semantics.dispose();
    }
  });

  test(
    'route contract validates IDs and round trips nested entity/discovery URLs',
    () {
      final season =
          parseCineRoute(Uri.parse('/tv/1396/season/0')) as SeasonRoute;
      expect(season.ref, (seriesId: 1396, seasonNumber: 0));
      for (final path in [
        '/movie/27205',
        '/tv/1396',
        '/person/525',
        '/person/525/filmography',
        '/collection/10',
        '/company/260',
        '/keyword/18',
        '/network/10',
        '/genre/tv/10759',
        '/tv/1396/season/1/episode/2',
        '/search?q=Inception&scope=movie',
        '/search?mode=discover&kind=tv&genre=10759&year=2026&rating=8.0&sort=release',
      ]) {
        expect(parseCineRoute(Uri.parse(path)).uri.toString(), path);
      }
      for (final path in [
        '/movie/0',
        '/tv/1/season/-1',
        '/tv/1/season/0/episode/0',
        '/person/no',
      ]) {
        expect(parseCineRoute(Uri.parse(path)), isA<UnknownRoute>());
      }
      final movie = parseCineRoute(Uri.parse('/movie/1396')) as TitleRoute;
      final tv = parseCineRoute(Uri.parse('/tv/1396')) as TitleRoute;
      expect(movie.ref, (kind: EntityKind.movie, id: 1396));
      expect(movie.ref, isNot(tv.ref));
    },
  );

  testWidgets(
    'Home is immediate, inactive feeds stay lazy, and nested Back returns to origin',
    (tester) async {
      final harness = await _mount(tester);
      expect(find.text('CineVault'), findsOneWidget);
      expect(
        harness.events.map((event) => event.event),
        contains(PerfEvent.startupShell),
      );
      expect(harness.tmdb.paths, isNot(contains('/3/tv/popular')));

      await tester.tap(find.text('Now Playing').first);
      await tester.pumpAndSettle();
      expect(find.text('Films in theatrical release.'), findsOneWidget);
      await tester.tap(find.text('Inception').first);
      await tester.pumpAndSettle();
      expect(find.text('Runtime: 148 minutes'), findsOneWidget);
      expect(harness.tmdb.paths, isNot(contains('/3/movie/27205/similar')));
      expect(harness.tmdb.paths, isNot(contains('/3/movie/27205/images')));
      await tester.ensureVisible(find.text('Related'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Related'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('The Dark Knight').first,
        260,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('The Dark Knight').first);
      await tester.pumpAndSettle();
      expect(find.text('Runtime: 152 minutes'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Similar movies'), findsOneWidget);
      expect(find.text('The Dark Knight').first.hitTestable(), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Films in theatrical release.'), findsOneWidget);
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('CineVault'), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(
        harness.tmdb.paths.where((path) => path == '/3/movie/27205'),
        hasLength(1),
      );
    },
  );

  testWidgets(
    'search, clear and scoped results stay reachable when the library fails',
    (tester) async {
      final store = MemoryLibraryStore()..failOpen = true;
      final harness = await _mount(tester, store: store);
      await tester.tap(find.text('Search').first);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Inception');
      await tester.pump(const Duration(milliseconds: 310));
      await tester.pumpAndSettle();
      expect(find.text('Inception'), findsWidgets);
      expect(harness.tmdb.paths, contains('/3/search/multi'));
      expect(
        harness.events.map((event) => event.event),
        contains(PerfEvent.searchResults),
      );

      await tester.tap(find.byTooltip('Clear search'));
      await tester.pumpAndSettle();
      expect(
        find.text('Search the TMDB catalogue to find your next story.'),
        findsOneWidget,
      );
      await tester.tap(find.text('My Library').first);
      await tester.pumpAndSettle();
      expect(find.text('Unable to open your local watchlist.'), findsOneWidget);
      store.failOpen = false;
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(find.text('Movies · 0'), findsOneWidget);
      expect(find.text('TV shows · 0'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'keyboard search and all breakpoint shells preserve the search query',
    (tester) async {
      await _mount(tester);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyK);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(find.byType(TextField)).focusNode?.hasFocus,
        isTrue,
      );
      await tester.enterText(find.byType(TextField), 'Inception');
      await tester.pump(const Duration(milliseconds: 320));
      await tester.pumpAndSettle();
      for (final width in [320, 390, 599, 600, 768, 1023, 1024, 1440]) {
        tester.view.physicalSize = Size(width.toDouble(), 900);
        await tester.pumpAndSettle();
        final layout = width < 600
            ? 'mobile-bottom-nav'
            : width < 1024
            ? 'tablet-rail'
            : 'desktop-sidebar';
        expect(
          find.byKey(ValueKey(layout)),
          findsOneWidget,
          reason: 'Navigation at $width',
        );
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller?.text,
          'Inception',
        );
        expect(tester.takeException(), isNull, reason: 'Layout at $width');
      }
    },
  );

  testWidgets('compact views lay out at 200 percent text', (tester) async {
    final errorHandler = FlutterError.onError;
    final errors = <FlutterErrorDetails>[];
    FlutterError.onError = (details) {
      errors.add(details);
      errorHandler?.call(details);
    };
    addTearDown(() => FlutterError.onError = errorHandler);
    await _mount(tester);
    tester.view.physicalSize = const Size(320, 740);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    for (final path in [
      '/',
      '/discover',
      '/discover/movies',
      '/discover/tv',
      '/discover/now-playing',
      '/discover/advanced?kind=movie&genre=28,878&match=all&from=1920&until=2035&viewing=unmarked',
      '/discover/upcoming-tv',
      '/search?q=Inception',
      '/movie/27205',
      '/library/watchlist',
      '/library/stats',
    ]) {
      await tester.binding.handlePushRoute(path);
      await tester.pumpAndSettle();
      if (path.startsWith('/discover/advanced')) {
        await Scrollable.ensureVisible(
          tester.element(find.text('Filters')),
          alignment: .4,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Filters'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Close filters'));
        await tester.pumpAndSettle();
      }
      expect(
        tester.takeException(),
        isNull,
        reason: <String>[
          path,
          for (final error in errors) error.toDiagnosticsNode().toStringDeep(),
        ].join('\n'),
      );
    }
  });
}

class _EmptyPersonalStore implements PersonalStore {
  @override
  Future<String?> read() async => null;
  @override
  Future<void> write(String snapshot) async {}
}

Future<({TmdbFixture tmdb, List<PerfSample> events})> _mount(
  WidgetTester tester, {
  MemoryLibraryStore? store,
  PersonalLibrary? personal,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1440, 900);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final events = <PerfSample>[];
  final performance = AppPerformance(sink: events.add);
  final tmdb = TmdbFixture();
  final transport = TmdbTransport(
    credential: () async => 'fixture-only',
    performance: performance,
    client: MockClient(tmdb.respond),
  );
  final provider = WatchlistProvider(
    LibraryRepository(store ?? MemoryLibraryStore()),
    performance,
  );
  addTearDown(transport.close);
  addTearDown(provider.dispose);
  await tester.pumpWidget(
    CineVaultApp(
      catalogue: CatalogueRepository(transport),
      watchlist: provider,
      personal: personal,
      performance: performance,
      startupWatch: Stopwatch()..start(),
    ),
  );
  await tester.pumpAndSettle();
  return (tmdb: tmdb, events: events);
}
