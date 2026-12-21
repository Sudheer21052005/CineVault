import 'dart:io';

import 'package:cinevault/catalogue/entity_ref.dart';
import 'package:cinevault/library/hive_library_store.dart';
import 'package:cinevault/library/library_repository.dart';
import 'package:cinevault/library/personal_models.dart';
import 'package:cinevault/library/viewing_statistics.dart';
import 'package:cinevault/models/media.dart';
import 'package:cinevault/models/watchlist_item.dart';
import 'package:cinevault/providers/browsing_preferences.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

import 'support/memory_library_store.dart';

void main() {
  final movie = Media.fromJson({
    'id': 42,
    'title': 'Film',
    'release_date': '1986-01-12',
    'original_language': 'en',
    'genre_ids': [18],
  });
  final show = Media.fromJson({
    'id': 42,
    'media_type': 'tv',
    'name': 'Series',
    'first_air_date': '2015-05-01',
    'original_language': 'hi',
    'genre_ids': [18, 80],
  });

  test(
    'rapid logs serialize and undo restores the exact pre-log entry',
    () async {
      final store = MemoryLibraryStore();
      final repository = LibraryRepository(store);
      await repository.initialize();
      final entries = await Future.wait([
        repository.quickLog(show),
        repository.quickLog(show),
      ]);
      expect(entries.last, isNull);
      expect(store.puts, 1);
      expect(repository.watchedCount, 1);
      await repository.undoQuickLog(entries.first!);
      expect(store.titles, isEmpty);
      await repository.save(movie);
      final before = store.titles.values.single;
      final log = await repository.quickLog(movie);
      expect(log!.after.dateWatched, isNotNull);
      await repository.undoQuickLog(log);
      expect(store.titles.values.single, same(before));
      final again = await repository.quickLog(movie);
      await repository.setStatus(movie, WatchStatus.lovedIt);
      expect(await repository.quickLog(movie), isNull);
      await expectLater(
        repository.undoQuickLog(again!),
        throwsA(isA<LibraryEditConflict>()),
      );
      expect(repository.items.single.status, WatchStatus.lovedIt);
      store.failPut = true;
      await expectLater(repository.quickLog(show), throwsStateError);
      expect(repository.watchedCount, 1);
    },
  );

  test('unique statistics use typed IDs and only enrich watched titles from personal records', () {
    final old = WatchlistItem(
      id: 42,
      type: 'movie',
      title: 'Film',
      status: WatchStatus.likedIt,
    );
    final tv = WatchlistItem(
      id: 42,
      type: 'tv',
      title: 'Series',
      status: WatchStatus.lovedIt,
      genres: ['Drama', 'Drama', 'Crime'],
      originalLanguage: 'hi',
      releaseYear: 2015,
    );
    final saved = PersonalTitle.media(movie);
    final stats = ViewingStatistics(
      [
        old,
        tv,
        old,
        tv,
        WatchlistItem(
          id: 10,
          type: 'movie',
          title: 'Unknown',
          status: WatchStatus.watched,
        ),
        WatchlistItem(id: 11, type: 'movie', title: 'Later', releaseYear: 2022),
        WatchlistItem(
          id: 12,
          type: 'tv',
          title: 'None',
          status: WatchStatus.unmarked,
        ),
      ],
      personal: PersonalState(favorites: {saved.key: saved}),
      genreNames: {(kind: MediaKind.movie, id: 18): 'Drama'},
    );
    expect((stats.watched, stats.movies, stats.shows), (3, 2, 1));
    expect((stats.liked, stats.loved, stats.want), (1, 1, 1));
    expect(stats.genres, {'Drama': 2, 'Crime': 1});
    expect(stats.withGenre, 2);
    expect(stats.years, {'1986': 1, '2015': 1});
    expect(stats.languages, {'Hindi': 1, 'English': 1});
  });

  test(
    'layout and Quick Log metadata survive Hive reopen and title backup',
    () async {
      final temp = await Directory.systemTemp.createTemp('cinevault-log-');
      addTearDown(() async {
        await Hive.close();
        Hive.resetAdapters();
        await temp.delete(recursive: true);
      });
      Hive.init(temp.path);
      Future<void> initialize() async {}
      Future<LibraryRepository> open() async {
        final repo = LibraryRepository(
          HiveLibraryStore(initializeHive: initialize),
        );
        await repo.initialize();
        return repo;
      }

      final prefs = BrowsingPreferences(initializeHive: initialize);
      expect(prefs.filmographyGrid, isTrue);
      await prefs.ready;
      await prefs.setFilmographyGrid(false);
      prefs.toggleQuickLog();
      final repo = await open();
      await repo.quickLog(show);
      prefs.dispose();
      await Hive.close();
      final restored = BrowsingPreferences(initializeHive: initialize);
      await restored.ready;
      expect(restored.filmographyGrid, isFalse);
      expect(restored.quickLogEnabled, isFalse);
      restored.dispose();
      final reopened = await open();
      final json = LibraryBackup(PersonalState(), reopened.items, {}).toJson();
      final item = LibraryBackup.fromJson(json).watchlist.single;
      expect(item.status, WatchStatus.watched);
      expect(item.releaseYear, 2015);
      expect(item.originalLanguage, 'hi');
      expect(item.genreIds, [18, 80]);
    },
  );
}
