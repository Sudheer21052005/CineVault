import '../models/media.dart';
import '../models/watchlist_item.dart';

typedef LibraryEdit = ({
  WatchStatus status,
  double? rating,
  String notes,
  String review,
  DateTime? watchedDate,
});

typedef LibrarySnapshot = ({
  List<WatchlistItem> items,
  Set<String> achievements,
});

abstract interface class LibraryStore {
  Future<LibrarySnapshot> open();
  Future<void> put(WatchlistItem item);
  Future<void> delete(String key);
  Future<void> unlock(String id);
}

/// Title status is independent of diary events, episode marks and favorites.
/// Reads reflect committed writes only. Missing titles are unmarked.
abstract interface class ViewingStatuses {
  WatchStatus statusOf(int id, String type);
  Future<void> setStatus(Media media, WatchStatus status);
  Iterable<WatchlistItem> itemsForStatus(WatchStatus? status);
  int get watchedCount;
  Map<WatchStatus, int> get statusCounts;
}

class LibraryRepository implements ViewingStatuses {
  LibraryRepository(this._store);

  final LibraryStore _store;
  final _items = <String, WatchlistItem>{};
  final _achievements = <String>{};
  Future<void> _queued = Future.value();
  bool ready = false;
  bool achievementsNeedRetry = false;

  List<WatchlistItem> get items => List.unmodifiable(_items.values);
  Set<String> get achievements => Set.unmodifiable(_achievements);
  WatchlistItem? find(int id, String type) => _items['$type-$id'];

  @override
  WatchStatus statusOf(int id, String type) =>
      find(id, type)?.status ?? WatchStatus.unmarked;

  @override
  Iterable<WatchlistItem> itemsForStatus(WatchStatus? status) =>
      _items.values.where((item) => status == null || item.status == status);

  // Count the keyed title records, never diary entries or status transitions.
  Iterable<WatchlistItem> get _watched =>
      _items.values.where((item) => item.status.countsAsWatched);

  @override
  int get watchedCount => _watched.length;

  @override
  Map<WatchStatus, int> get statusCounts {
    final counts = {for (final status in WatchStatus.values) status: 0};
    for (final item in _items.values) {
      counts[item.status] = counts[item.status]! + 1;
    }
    return counts;
  }

  // A failed mutation must complete for its caller without breaking the queue.
  Future<void> _serialize(Future<void> Function() operation) {
    final next = _queued.then((_) => operation());
    _queued = next.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return next;
  }

  Future<void> initialize() => _serialize(() async {
    if (!ready) {
      final snapshot = await _store.open();
      _items
        ..clear()
        ..addEntries(snapshot.items.map((item) => MapEntry(item.key, item)));
      _achievements
        ..clear()
        ..addAll(snapshot.achievements);
      ready = true;
    }
    await _reconcileAchievements();
  });

  Future<void> save(Media media) =>
      _setStatus(media, WatchStatus.wantToWatch, onlyIfUnmarked: true);

  @override
  Future<void> setStatus(Media media, WatchStatus status) =>
      _setStatus(media, status);

  Future<void> _setStatus(
    Media media,
    WatchStatus status, {
    bool onlyIfUnmarked = false,
  }) => _serialize(() async {
    _requireReady();
    if (media.id <= 0 || (media.type != 'movie' && media.type != 'tv')) {
      throw ArgumentError('Expected a movie or TV show.');
    }
    final current = _items[media.key];
    final previous = current?.status ?? WatchStatus.unmarked;
    if ((onlyIfUnmarked && previous != WatchStatus.unmarked) ||
        previous == status) {
      return;
    }
    await _commitTitle(
      WatchlistItem(
        id: media.id,
        type: media.type,
        title: current?.title ?? media.title,
        posterPath: current?.posterPath ?? media.posterPath,
        rating: current?.rating ?? media.rating,
        genres: current?.genres ?? media.genres,
        addedAt: current?.addedAt,
        status: status,
        userRating: current?.userRating,
        notes: current?.notes ?? '',
        review: current?.review ?? '',
        dateWatched: status.watchedDateFrom(previous, current?.dateWatched),
      ),
    );
  });

  Future<void> update(WatchlistItem original, LibraryEdit edit) => _serialize(
    () async {
      _requireReady();
      final current = _items[original.key];
      if (current == null || current.addedAt != original.addedAt) {
        throw const LibraryEditConflict();
      }
      // Merge changed fields from the edit with the latest persisted snapshot.
      // Nullable fields are compared by value so an explicit clear is retained.
      final next = WatchlistItem(
        id: current.id,
        type: current.type,
        title: current.title,
        posterPath: current.posterPath,
        rating: current.rating,
        genres: current.genres,
        addedAt: current.addedAt,
        status: edit.status == original.status ? current.status : edit.status,
        userRating: edit.rating == original.userRating
            ? current.userRating
            : edit.rating,
        notes: edit.notes == original.notes ? current.notes : edit.notes,
        review: edit.review == original.review ? current.review : edit.review,
        dateWatched: edit.watchedDate == original.dateWatched
            ? current.dateWatched
            : edit.watchedDate,
      );
      await _commitTitle(next);
    },
  );

  Future<void> _commitTitle(WatchlistItem next) async {
    // Clearing a mark must never delete a personal annotation or date.
    if (next.status == WatchStatus.unmarked &&
        next.userRating == null &&
        next.notes.isEmpty &&
        next.review.isEmpty &&
        next.dateWatched == null) {
      await _store.delete(next.key);
      _items.remove(next.key);
    } else {
      await _store.put(next);
      _items[next.key] = next;
    }
    await _reconcileAchievements();
  }

  Future<void> remove(WatchlistItem item) => _serialize(() async {
    _requireReady();
    if (_items[item.key]?.addedAt != item.addedAt) return;
    await _store.delete(item.key);
    _items.remove(item.key);
    await _reconcileAchievements();
  });

  void _requireReady() {
    if (!ready) throw StateError('The watchlist is not available.');
  }

  Future<void> mergeBackup(LibrarySnapshot snapshot) => _serialize(() async {
    _requireReady();
    for (final item in snapshot.items) {
      if (_items.containsKey(item.key)) continue;
      await _store.put(item);
      _items[item.key] = item;
    }
    for (final id in snapshot.achievements) {
      if (_achievements.contains(id)) continue;
      await _store.unlock(id);
      _achievements.add(id);
    }
    await _reconcileAchievements();
  });

  Future<void> _reconcileAchievements() async {
    final watched = _watched.toList();
    final rules = {
      'first-watch': watched.isNotEmpty,
      'ten-watched': watched.length >= 10,
      'genre-explorer':
          watched.expand((item) => item.genres).toSet().length >= 5,
      'movie-marathon':
          watched
              .where((item) => item.type == 'movie' && item.dateWatched != null)
              .length >=
          3,
      'tv-completion': watched.any((item) => item.type == 'tv'),
    };
    achievementsNeedRetry = false;
    for (final entry in rules.entries) {
      if (!entry.value || _achievements.contains(entry.key)) continue;
      try {
        await _store.unlock(entry.key);
        _achievements.add(entry.key);
      } catch (_) {
        // The title write has already committed. Repair the derived index on
        // explicit retry, the next mutation, or the next startup.
        achievementsNeedRetry = true;
      }
    }
  }
}

class LibraryEditConflict implements Exception {
  const LibraryEditConflict();
}
