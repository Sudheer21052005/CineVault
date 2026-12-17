import 'package:hive/hive.dart';

enum WatchStatus {
  unmarked('unmarked'),
  wantToWatch('planToWatch'),
  watched('watched', countsAsWatched: true),
  likedIt('likedIt', countsAsWatched: true),
  lovedIt('lovedIt', countsAsWatched: true);

  const WatchStatus(this.storageKey, {this.countsAsWatched = false});

  // Stable across Hive and v1 backups, independent of UI labels.
  final String storageKey;
  final bool countsAsWatched;

  /// Suggest today only on entry into a watched state. Changing a reaction
  /// preserves both historical dates and dates the user explicitly cleared.
  DateTime? watchedDateFrom(WatchStatus previous, DateTime? date) =>
      date ??
      (countsAsWatched && !previous.countsAsWatched ? DateTime.now() : null);

  static WatchStatus? tryParse(Object? value) {
    // An unfinished title is still saved. Episode marks live separately.
    if (value == 'watching' || value == 'currentlyWatching') return wantToWatch;
    for (final status in values) {
      if (value == status.storageKey || value == status.name) return status;
    }
    return null;
  }
}

WatchStatus watchStatusFromString(String value) =>
    WatchStatus.tryParse(value) ?? WatchStatus.wantToWatch;

class WatchlistItem {
  WatchlistItem({
    required this.id,
    required this.type,
    required this.title,
    this.posterPath,
    this.rating = 0,
    this.status = WatchStatus.wantToWatch,
    this.userRating,
    this.notes = '',
    this.review = '',
    List<String> genres = const [],
    this.dateWatched,
    DateTime? addedAt,
  }) : addedAt = addedAt ?? DateTime.now(),
       genres = List.unmodifiable(genres);

  final int id;
  final String type;
  final String title;
  final String? posterPath;
  final double rating;
  final WatchStatus status;
  final double? userRating;
  final String notes;
  final String review;
  final List<String> genres;
  final DateTime? dateWatched;
  final DateTime addedAt;

  String get key => '$type-$id';
}

class WatchlistItemAdapter extends TypeAdapter<WatchlistItem> {
  @override
  final int typeId = 1;

  @override
  WatchlistItem read(BinaryReader reader) {
    final id = reader.readInt();
    final type = reader.readString();
    final title = reader.readString();
    final posterPath = reader.readString();
    final rating = reader.readDouble();
    final status = reader.readString();
    final userRating = reader.read();
    final notes = reader.readString();
    final addedAt = reader.readInt();
    var review = '';
    var genres = <String>[];
    DateTime? dateWatched;
    if (reader.availableBytes > 0) review = reader.readString();
    if (reader.availableBytes > 0) {
      final rawGenres = reader.read();
      if (rawGenres is List) genres = rawGenres.whereType<String>().toList();
    }
    if (reader.availableBytes > 0) {
      final watchedAt = reader.read();
      if (watchedAt is int) {
        dateWatched = DateTime.fromMillisecondsSinceEpoch(watchedAt);
      }
    }
    return WatchlistItem(
      id: id,
      type: type,
      title: title,
      posterPath: posterPath.isEmpty ? null : posterPath,
      rating: rating,
      status: watchStatusFromString(status),
      userRating: (userRating as num?)?.toDouble(),
      notes: notes,
      addedAt: DateTime.fromMillisecondsSinceEpoch(addedAt),
      review: review,
      genres: genres,
      dateWatched: dateWatched,
    );
  }

  @override
  void write(BinaryWriter writer, WatchlistItem item) {
    writer
      ..writeInt(item.id)
      ..writeString(item.type)
      ..writeString(item.title)
      ..writeString(item.posterPath ?? '')
      ..writeDouble(item.rating)
      ..writeString(item.status.storageKey)
      ..write(item.userRating)
      ..writeString(item.notes)
      ..writeInt(item.addedAt.millisecondsSinceEpoch)
      ..writeString(item.review)
      ..write(item.genres)
      ..write(item.dateWatched?.millisecondsSinceEpoch);
  }
}
