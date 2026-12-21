import '../models/watchlist_item.dart';
import 'entity_ref.dart';

enum CatalogueSort {
  popularity('Popularity', 'popularity.desc'),
  rating('Rating', 'vote_average.desc'),
  release('Newest', 'primary_release_date.desc'),
  oldest('Oldest', 'primary_release_date.asc'),
  upcoming('Upcoming first', 'primary_release_date.asc');

  const CatalogueSort(this.label, this.movieValue);
  final String label;
  final String movieValue;

  String valueFor(MediaKind kind) => kind == MediaKind.tv
      ? movieValue.replaceFirst('primary_release_date', 'first_air_date')
      : movieValue;
}

enum Availability { all, released, upcoming }

enum ViewingFilter {
  unmarked('Unmarked'),
  wantToWatch('Want to Watch'),
  watched('All watched'),
  watchedOnly('Watched only'),
  likedIt('Liked It'),
  lovedIt('Loved It');

  const ViewingFilter(this.label);
  final String label;

  bool matches(WatchStatus status) => switch (this) {
    watched => status.countsAsWatched,
    watchedOnly => status == WatchStatus.watched,
    _ => status.name == name,
  };
}

String isoDay(DateTime day) => day.toIso8601String().split('T').first;

/// Accept whole years at either end, inclusive. Reject normalized dates like Feb 31.
DateTime? discoveryDate(String? input, {bool end = false}) {
  if (input == null ||
      !RegExp(r'^[1-9]\d{3}(-\d{2}-\d{2})?$').hasMatch(input)) {
    return null;
  }
  final raw = input.length == 4 ? '$input-${end ? '12-31' : '01-01'}' : input;
  final parsed = DateTime.tryParse(raw);
  return parsed != null && isoDay(parsed) == raw ? parsed : null;
}

const defaultDiscovery = DiscoveryQuery();

class DiscoveryQuery {
  const DiscoveryQuery({
    this.kind = MediaKind.movie,
    this.genres = const {},
    this.matchAll = false,
    this.year,
    this.from,
    this.until,
    this.availability = Availability.all,
    this.minimumRating,
    this.maximumRating,
    this.language,
    this.country,
    this.minimumRuntime,
    this.maximumRuntime,
    this.viewing,
    this.sort = CatalogueSort.popularity,
  });

  final MediaKind kind;
  final Set<int> genres;
  final bool matchAll;
  // Retain exact-year search links from older versions.
  final int? year;
  final DateTime? from, until;
  final Availability availability;
  final double? minimumRating, maximumRating;
  final String? language, country;
  final int? minimumRuntime, maximumRuntime;
  final ViewingFilter? viewing;
  final CatalogueSort sort;

  factory DiscoveryQuery.fromParams(Map<String, String> params) {
    int? positive(String? raw) {
      final n = int.tryParse(raw ?? '');
      return n != null && n > 0 ? n : null;
    }

    double? score(String key) {
      final n = double.tryParse(params[key] ?? '');
      return n != null && n >= 0 && n <= 10 ? n : null;
    }

    String? code(String key) {
      final value = params[key] ?? '';
      return RegExp(r'^[A-Za-z]{2}$').hasMatch(value) ? value : null;
    }

    T? selected<T extends Enum>(List<T> values, String key) =>
        values.where((v) => v.name == params[key]).firstOrNull;
    final sort =
        selected(CatalogueSort.values, 'sort') ?? CatalogueSort.popularity;
    final genres = (params['genre'] ?? '')
        .split(',')
        .map(positive)
        .whereType<int>()
        .toSet();
    return DiscoveryQuery(
      kind: MediaKind.parse(params['kind']) ?? MediaKind.movie,
      genres: Set.unmodifiable(genres),
      matchAll: genres.length > 1 && params['match'] == 'all',
      year: discoveryDate(params['year'])?.year,
      from: discoveryDate(params['from']),
      until: discoveryDate(params['until'], end: true),
      availability: sort == CatalogueSort.upcoming
          ? Availability.upcoming
          : selected(Availability.values, 'availability') ?? Availability.all,
      minimumRating: score('rating'),
      maximumRating: score('maxRating'),
      language: code('language')?.toLowerCase(),
      country: code('country')?.toUpperCase(),
      minimumRuntime: positive(params['minRuntime']),
      maximumRuntime: positive(params['maxRuntime']),
      viewing: selected(ViewingFilter.values, 'viewing'),
      sort: sort,
    );
  }

  Map<String, String> get params => {
    'kind': kind.name,
    if (genres.isNotEmpty) 'genre': genres.join(','),
    if (genres.length > 1 && matchAll) 'match': 'all',
    if (year != null) 'year': '$year',
    if (from != null) 'from': isoDay(from!),
    if (until != null) 'until': isoDay(until!),
    if (availability != Availability.all) 'availability': availability.name,
    if (minimumRating != null) 'rating': '$minimumRating',
    if (maximumRating != null) 'maxRating': '$maximumRating',
    'language': ?language,
    'country': ?country,
    if (minimumRuntime != null) 'minRuntime': '$minimumRuntime',
    if (maximumRuntime != null) 'maxRuntime': '$maximumRuntime',
    if (viewing != null) 'viewing': viewing!.name,
    if (sort != CatalogueSort.popularity) 'sort': sort.name,
  };

  DiscoveryQuery update(Map<String, String?> changes) {
    final next = params;
    changes.forEach((key, value) {
      if (value == null) {
        next.remove(key);
      } else {
        next[key] = value;
      }
    });
    return DiscoveryQuery.fromParams(next);
  }

  DiscoveryQuery forKind(MediaKind next) =>
      next == kind ? this : update({'kind': next.name, 'genre': null});

  /// One calendar boundary per query, with today treated as released.
  Map<String, String>? serverParams(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final field = kind == MediaKind.tv
        ? 'first_air_date'
        : 'primary_release_date';
    var start = from;
    var end = until;
    if (availability == Availability.upcoming ||
        sort == CatalogueSort.upcoming) {
      if (start == null || start.isBefore(tomorrow)) start = tomorrow;
    } else if (availability == Availability.released) {
      if (end == null || end.isAfter(today)) end = today;
    }
    if (start != null && end != null && start.isAfter(end)) return null;
    return {
      'include_adult': 'false',
      'sort_by': sort.valueFor(kind),
      if (genres.isNotEmpty) 'with_genres': genres.join(matchAll ? ',' : '|'),
      if (year != null)
        (kind == MediaKind.tv ? 'first_air_date_year' : 'primary_release_year'):
            '$year',
      if (start != null) '$field.gte': isoDay(start),
      if (end != null) '$field.lte': isoDay(end),
      if (minimumRating != null) 'vote_average.gte': '$minimumRating',
      if (maximumRating != null) 'vote_average.lte': '$maximumRating',
      'with_original_language': ?language,
      'with_origin_country': ?country,
      if (minimumRuntime != null) 'with_runtime.gte': '$minimumRuntime',
      if (maximumRuntime != null) 'with_runtime.lte': '$maximumRuntime',
    };
  }
}
