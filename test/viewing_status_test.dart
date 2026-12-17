import 'dart:async';
import 'dart:convert';

import 'package:cinevault/core/material.dart';
import 'package:cinevault/core/performance.dart';
import 'package:cinevault/library/library_repository.dart';
import 'package:cinevault/library/personal_models.dart';
import 'package:cinevault/models/media.dart';
import 'package:cinevault/models/watchlist_item.dart';
import 'package:cinevault/providers/watchlist_provider.dart';
import 'package:cinevault/ui/design_system.dart';
import 'package:cinevault/ui/viewing_status.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/gestures.dart'
    show PointerDeviceKind, kSecondaryMouseButton;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:provider/provider.dart';

import 'support/memory_library_store.dart';

const movie = Media(id: 8, type: 'movie', title: 'Film');
const series = Media(id: 8, type: 'tv', title: 'Series');

void main() {
  late MemoryLibraryStore store;
  late WatchlistProvider library;

  Future<void> openLibrary() async {
    store = MemoryLibraryStore();
    library = WatchlistProvider(LibraryRepository(store), AppPerformance());
    await library.initialize();
    addTearDown(library.dispose);
  }

  test(
    'transitions are exclusive and watched totals count distinct typed IDs',
    () async {
      await openLibrary();
      expect(library.statusOf(8, 'movie'), WatchStatus.unmarked);
      await library.setStatus(movie, WatchStatus.unmarked);
      expect(store.puts, 0);
      await library.setStatus(series, WatchStatus.lovedIt);
      await library.setStatus(movie, WatchStatus.wantToWatch);
      expect(library.watchedCount, 1);
      for (final status in [
        WatchStatus.watched,
        WatchStatus.likedIt,
        WatchStatus.lovedIt,
      ]) {
        await library.setStatus(movie, status);
        await library.setStatus(movie, status);
        await library.save(movie);
        expect(library.watchedCount, 2);
        expect(library.statusOf(8, 'movie'), status);
        expect(library.statusOf(8, 'tv'), WatchStatus.lovedIt);
        expect(library.statusCounts.values.reduce((a, b) => a + b), 2);
        expect(
          library.itemsForStatus(status).map((item) => item.key),
          contains(movie.key),
        );
        expect(library.activityByDay.values.fold(0, (a, b) => a + b), 2);
      }
      expect(store.puts, 5);
      final day = library.find(8, 'movie')!.dateWatched;
      await library.setStatus(movie, WatchStatus.unmarked);
      await library.setStatus(series, WatchStatus.wantToWatch);
      expect(library.watchedCount, 0);
      expect(library.activityByDay, isEmpty);
      expect(library.find(8, 'movie')!.dateWatched, day);
      expect(library.unlockedAchievements, contains('tv-completion'));
    },
  );

  test(
    'clearing a plain bookmark removes it only after a successful write',
    () async {
      await openLibrary();
      await library.setStatus(movie, WatchStatus.wantToWatch);
      store.failDelete = true;
      await expectLater(
        library.setStatus(movie, WatchStatus.unmarked),
        throwsStateError,
      );
      expect(library.statusOf(8, 'movie'), WatchStatus.wantToWatch);
      store.failDelete = false;
      await library.setStatus(movie, WatchStatus.unmarked);
      expect(library.items, isEmpty);
      expect(store.titles, isEmpty);
    },
  );

  test(
    'queued status and stale annotation edits preserve each other',
    () async {
      await openLibrary();
      await library.save(movie);
      final original = library.items.single;
      final block = store.blockPut = Completer<void>();
      final writes = Future.wait([
        library.setStatus(movie, WatchStatus.likedIt),
        library.update(original, (
          status: original.status,
          rating: 3.5,
          notes: 'Notes',
          review: 'Review',
          watchedDate: null,
        )),
        library.setStatus(movie, WatchStatus.lovedIt),
      ]);
      await Future<void>.delayed(Duration.zero);
      expect(library.statusOf(8, 'movie'), WatchStatus.wantToWatch);
      block.complete();
      await writes;
      final item = library.items.single;
      expect(item.status, WatchStatus.lovedIt);
      expect(item.dateWatched, isNotNull);
      expect(
        (item.userRating, item.notes, item.review),
        (3.5, 'Notes', 'Review'),
      );
      expect(library.watchedCount, 1);
    },
  );

  test(
    'all five states round-trip in v1 JSON and keep CSV columns and keys',
    () async {
      await openLibrary();
      final records = [
        for (final (index, status) in WatchStatus.values.indexed)
          WatchlistItem(
            id: index + 1,
            type: 'movie',
            title: 'Film',
            notes: 'Note',
            status: status,
          ),
      ];
      final backup = LibraryBackup(PersonalState(), records, {});
      final parsed = LibraryBackup.fromJson(
        jsonDecode(jsonEncode(backup.toJson())),
      );
      expect(parsed.watchlist.map((item) => item.status), WatchStatus.values);
      final csv = parsed.toCsv().split('\r\n');
      expect(
        csv.first,
        '"Record","Title","Route","Date","Rating","Notes","Review","Status or list"',
      );
      expect(csv.skip(1).map((row) => row.split(',').last), [
        '"unmarked"',
        '"planToWatch"',
        '"watched"',
        '"likedIt"',
        '"lovedIt"',
      ]);
      await library.mergeBackup((
        items: [...parsed.watchlist, ...parsed.watchlist],
        achievements: {},
      ));
      expect(library.watchedCount, 3);
      expect(library.statusCounts.values, everyElement(1));
      expect(library.items, hasLength(5));
    },
  );

  testWidgets('status menu remains usable at 200 percent on a narrow phone', (
    tester,
  ) async {
    await openLibrary();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: library,
        child: MaterialApp(
          theme: cineTheme(),
          home: const Scaffold(
            body: Center(
              child: SizedBox(
                width: 260,
                child: TitleStatusSelector(media: movie),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Unmarked'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Want to Watch'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.bookmark_rounded), findsOneWidget);
    await tester.tap(find.text('Want to Watch'));
    await tester.pumpAndSettle();
    expect(find.text('Unmarked').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'unmarked posters support a keyboard menu, hover and secondary click',
    (tester) async {
      await openLibrary();
      var opened = false;
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: library,
          child: MaterialApp(
            theme: cineTheme(),
            home: Scaffold(
              body: Center(
                child: StatusPoster(
                  media: series,
                  focusableCard: true,
                  child: InkWell(
                    onTap: () => opened = true,
                    child: const SizedBox(width: 160, height: 240),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final poster = find.byType(StatusPoster);
      expect(find.byType(IconButton), findsNothing);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: tester.getCenter(poster));
      await tester.pumpAndSettle();
      expect(
        find.byTooltip('Change status for Series · Unmarked'),
        findsOneWidget,
      );
      await tester.tap(
        poster,
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await tester.pumpAndSettle();
      expect(find.byType(MenuItemButton), findsNWidgets(5));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await mouse.removePointer();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.contextMenu);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(MenuItemButton, 'Liked It'));
      await tester.pumpAndSettle();
      expect(library.statusOf(8, 'tv'), WatchStatus.likedIt);
      expect(opened, isFalse);
    },
  );

  testWidgets('two selectors reflect committed changes and keep TV separate', (
    tester,
  ) async {
    await openLibrary();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: library,
        child: MaterialApp(
          theme: cineTheme(),
          home: const Scaffold(
            body: Column(
              children: [
                TitleStatusSelector(media: movie),
                TitleStatusSelector(media: movie, compact: true),
                TitleStatusSelector(media: series),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(IconButton));
    await tester.pumpAndSettle();
    expect(find.byType(MenuItemButton), findsNWidgets(5));
    expect(find.text('Watching'), findsNothing);
    expect(find.byIcon(Icons.bookmark_rounded), findsOneWidget);
    expect(find.byIcon(Icons.thumb_up_rounded), findsOneWidget);
    expect(find.byIcon(Icons.favorite_rounded), findsNWidgets(3));
    await tester.tap(find.text('Loved It'));
    await tester.pumpAndSettle();
    expect(library.statusOf(8, 'movie'), WatchStatus.lovedIt);
    expect(
      find.byTooltip('Viewing status for Film · Loved It'),
      findsNWidgets(2),
    );
    expect(
      find.bySemanticsLabel('Viewing status for Film · Loved It'),
      findsOneWidget,
    );
    expect(
      find.byTooltip('Viewing status for Series · Unmarked'),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.favorite_rounded), findsNWidgets(4));
    store.failPut = true;
    await tester.tap(find.text('Loved It'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Watched'));
    await tester.pumpAndSettle();
    expect(
      find.text('Unable to save viewing status. Please retry.'),
      findsOneWidget,
    );
    expect(
      find.byTooltip('Viewing status for Film · Loved It'),
      findsNWidgets(2),
    );
  });
}
