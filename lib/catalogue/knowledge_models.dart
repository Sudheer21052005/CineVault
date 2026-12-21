import 'dart:math' as math;

import '../models/media.dart';
import 'entity_ref.dart';

typedef Json = Map<String, dynamic>;

Json? object(Object? value) => value is Json ? value : null;
Iterable<Json> objects(Object? value) =>
    value is List ? value.whereType<Json>() : const [];
String? text(Object? value) =>
    value is String && value.trim().isNotEmpty ? value.trim() : null;
int? integer(Object? value) => value is int ? value : null;
List<String> names(Object? value, String field) => [
  for (final item in objects(value)) ?text(item[field]),
];
List<String> strings(Object? value) => value is List
    ? value.whereType<String>().where((s) => s.trim().isNotEmpty).toList()
    : const [];

Uri? website(Object? value) {
  final uri = Uri.tryParse(text(value) ?? '');
  if (uri == null ||
      (uri.scheme != 'https' && uri.scheme != 'http') ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty) {
    return null;
  }
  return uri;
}

class EntityLink {
  const EntityLink(
    this.ref,
    this.name, {
    this.image,
    this.caption,
    this.knownFor = const {},
  });

  final EntityRef ref;
  final String name;
  final String? image;
  final String? caption;
  final Set<EntityRef> knownFor;

  static EntityLink? read(Json? source, EntityKind kind) {
    if (source == null) return null;
    final id = integer(source['id']);
    final name = text(source['name']) ?? text(source['original_name']);
    if (id == null || id <= 0 || name == null) return null;
    return EntityLink(
      (kind: kind, id: id),
      name,
      image:
          text(source['profile_path']) ??
          text(source['poster_path']) ??
          text(source['logo_path']),
      caption: text(source['known_for_department']),
      knownFor: kind == EntityKind.person
          ? {
              for (final title in objects(source['known_for']))
                if (MediaKind.parse(text(title['media_type']))
                    case final media?)
                  if (integer(title['id']) case final id? when id > 0)
                    (
                      kind: media == MediaKind.movie
                          ? EntityKind.movie
                          : EntityKind.tv,
                      id: id,
                    ),
            }
          : const {},
    );
  }

  static List<EntityLink> list(Object? source, EntityKind kind) => [
    for (final item in objects(source)) ?read(item, kind),
  ];
}

class SearchHit implements CatalogueItem {
  const SearchHit.title(Media title)
    : media = title,
      entity = null,
      season = null,
      episode = null;
  const SearchHit.entity(EntityLink link)
    : media = null,
      entity = link,
      season = null,
      episode = null;
  const SearchHit.season(EntityLink link, this.season)
    : media = null,
      entity = link,
      episode = null;
  const SearchHit.episode(EntityLink link, this.episode)
    : media = null,
      entity = link,
      season = null;

  final Media? media;
  final EntityLink? entity;
  final SeasonRef? season;
  final EpisodeRef? episode;

  @override
  String get key {
    if (season case (seriesId: final id, seasonNumber: final number)) {
      return 'tv-$id-season-$number';
    }
    if (episode case (
      seriesId: final id,
      seasonNumber: final season,
      episodeNumber: final number,
    )) {
      return 'tv-$id-season-$season-episode-$number';
    }
    return media?.key ?? '${entity!.ref.kind.name}-${entity!.ref.id}';
  }
}

typedef CreditRole = ({
  String? id,
  bool cast,
  String role,
  String? department,
  int? episodes,
  int? billing,
});

List<CreditRole> _roles(Json credit, {required bool cast}) {
  // Aggregate TV credits preserve the individual credit IDs and episode totals.
  final entries = credit[cast ? 'roles' : 'jobs'];
  return [
    for (final entry in entries is List ? objects(entries) : [credit])
      (
        id: text(entry['credit_id']),
        cast: cast,
        role:
            text(entry[cast ? 'character' : 'job']) ?? (cast ? 'Cast' : 'Crew'),
        department: text(entry['department']) ?? text(credit['department']),
        episodes: integer(entry['episode_count']),
        billing: cast
            ? integer(entry['order']) ?? integer(credit['order'])
            : null,
      ),
  ];
}

typedef PersonCredit = ({EntityLink person, List<CreditRole> roles});

List<PersonCredit>? readCredits(
  Object? cast,
  Object? crew, {
  bool crewFirst = false,
}) {
  if (cast is! List && crew is! List) return null;
  final people = <EntityRef, PersonCredit>{};
  void add(Object? entries, {required bool acting}) {
    for (final item in objects(entries)) {
      final person = EntityLink.read(item, EntityKind.person);
      if (person == null) continue;
      final entry = people.putIfAbsent(
        person.ref,
        () => (person: person, roles: []),
      );
      for (final role in _roles(item, cast: acting)) {
        if (!entry.roles.contains(role)) entry.roles.add(role);
      }
    }
  }

  if (crewFirst) add(crew, acting: false);
  add(cast, acting: true);
  if (!crewFirst) add(crew, acting: false);
  return List.unmodifiable(
    people.values.map(
      (entry) => (
        person: entry.person,
        roles: List<CreditRole>.unmodifiable(entry.roles),
      ),
    ),
  );
}

typedef FilmCredit = ({Media title, List<CreditRole> roles});

bool upcomingWork(Media title, DateTime now) {
  final date = title.releaseDate;
  if (date != null) return date.isAfter(DateTime(now.year, now.month, now.day));
  return title.releaseStatus == 'Planned' ||
      title.releaseStatus == 'In Production' ||
      title.releaseStatus == 'Post Production';
}

List<FilmCredit> rankKnownFor(
  List<FilmCredit> credits, {
  String? department,
  Set<EntityRef> featured = const {},
  DateTime? today,
}) {
  final now = today ?? DateTime.now();
  final scored = [
    for (final credit in credits)
      if (!upcomingWork(credit.title, now))
        (
          credit: credit,
          score: _recognition(
            credit,
            department,
            featured.contains(credit.title.ref),
          ),
        ),
  ];
  scored.sort((a, b) {
    final comparison = b.score.compareTo(a.score);
    return comparison != 0
        ? comparison
        : a.credit.title.key.compareTo(b.credit.title.key);
  });
  return [for (final row in scored) row.credit];
}

final _appearance = RegExp(
  r'\b(self|himself|herself|themselves|interviewee|interview|archive (?:footage|audio|material)|archival footage|uncredited|cameo|special guest|guest star|extra)\b|^guest$',
  caseSensitive: false,
);

// Shelf scoring is deliberately independent of FilmographyFilter. A single
// strongest role wins; multiple jobs never multiply a production's recognition.
double _recognition(FilmCredit credit, String? department, bool featured) {
  final title = credit.title;
  final votes = math.max(0, title.voteCount);
  // Reward sustained recognition without letting a short-lived popularity
  // spike or one perfect vote displace a prominent, well-established role.
  final audience =
      math.min(36.0, math.log(1 + votes) * 3.45) +
      (title.rating - 5).clamp(-3, 5) * 2.8 * votes / (votes + 250) +
      math.min(2.0, math.log(1 + math.max(0, title.popularity)) * .35);
  final talk = title.genreIds.contains(10767) || title.genreIds.contains(10763);
  double best = -100;
  for (final role in credit.roles) {
    final job = role.role.toLowerCase();
    final episodes = math.max(0, role.episodes ?? 0);
    final order = role.billing;
    final incidental = role.cast && (_appearance.hasMatch(job) || talk);
    final minor =
        role.cast &&
        ((order != null && order >= 15) || (!title.isMovie && episodes == 1));
    final (weight, discipline) = role.cast
        ? (order == null || order < 0 ? 16.0 : 34.0 / (1 + order / 5), 'acting')
        : switch (job) {
            'director' => (37.0, 'directing'),
            'creator' || 'series creator' => (37.0, 'writing'),
            'writer' || 'screenplay' || 'teleplay' => (33.0, 'writing'),
            'story' || 'author' || 'novel' => (23.0, 'writing'),
            'original music composer' => (32.0, 'sound'),
            'director of photography' => (32.0, 'camera'),
            'editor' => (31.0, 'editing'),
            'producer' => (24.0, 'production'),
            'executive producer' => (17.0, 'production'),
            _ => (10.0, role.department?.toLowerCase()),
          };
    final aligned =
        department != null && department.toLowerCase() == discipline;
    final recurring = title.isMovie || incidental || episodes < 2
        ? 0.0
        : math.min(18.0, math.log(episodes) * 5);
    final importance =
        weight +
        (aligned ? 16 : 0) +
        recurring -
        (minor ? 15 : 0) -
        (!title.isMovie && episodes == 1 ? 8 : 0);
    final score = incidental
        ? audience * .25 - 50
        : importance +
              audience * (minor ? .48 : 1) +
              (featured ? (minor ? 6 : 19) : 0);
    best = math.max(best, score);
  }
  return best;
}

final _incidentalCredit = RegExp(
  r'^(self|himself|herself|themselves|guest|special guest|talk show guest|host)(?:$|[\s(/–-])|\b(uncredited|archive footage)\b',
  caseSensitive: false,
);

double _roleContribution(Media title, CreditRole role, String? department) {
  final job = role.role.toLowerCase();
  final episodes = math.max(0, role.episodes ?? 0);
  final incidental = _incidentalCredit.hasMatch(job);
  final talk = title.genreIds.contains(10767) || title.genreIds.contains(10763);
  final aligned =
      department != null &&
      department.toLowerCase() ==
          (role.cast ? 'acting' : role.department?.toLowerCase());
  final billing = role.billing;
  final prominence = role.cast
      ? (billing != null && billing >= 0 ? 28 / (1 + billing / 4) : 9.0)
      : switch (job) {
          'director' ||
          'creator' ||
          'screenplay' ||
          'writer' ||
          'original music composer' => 24.0,
          'producer' ||
          'executive producer' ||
          'director of photography' ||
          'editor' => 16.0,
          _ => 6.0,
        };
  final recurring = title.isMovie || incidental || talk
      ? 0.0
      : math.min(31.0, math.log(episodes + 1) * 8);
  return prominence +
      recurring +
      (aligned ? 8 : 0) -
      (incidental ? 23 : 0) -
      (talk ? 24 : 0) -
      (!title.isMovie && episodes == 1 ? 8 : 0);
}

double _titleAttention(Media title, {bool emphasizePopularity = false}) {
  final votes = math.max(0, title.voteCount);
  final popularity = math.log(1 + math.max(0, title.popularity));
  return (emphasizePopularity
          ? math.min(30, popularity * 5)
          : math.min(12, popularity * 2)) +
      math.min(10, math.log(1 + votes)) +
      (title.rating - 5) * 3 * votes / (votes + 120);
}

List<FilmCredit>? readFilmography(Json source) {
  if (source['cast'] is! List && source['crew'] is! List) return null;
  final credits = <EntityRef, FilmCredit>{};
  for (final acting in [true, false]) {
    for (final item in objects(source[acting ? 'cast' : 'crew'])) {
      final kind = MediaKind.parse(text(item['media_type']));
      if (kind == null || item['adult'] == true) continue;
      final title = Media.fromJson(item, forcedType: kind.name);
      if (title.id <= 0) continue;
      final entry = credits.putIfAbsent(
        title.ref,
        () => (title: title, roles: []),
      );
      for (final role in _roles(item, cast: acting)) {
        if (!entry.roles.contains(role)) entry.roles.add(role);
      }
    }
  }
  return List.unmodifiable(
    credits.values.map(
      (entry) => (
        title: entry.title,
        roles: List<CreditRole>.unmodifiable(entry.roles),
      ),
    ),
  );
}

enum FilmSort {
  relevance('Relevance'),
  popularity('Popularity'),
  topRated('Highest rated'),
  lowRated('Lowest rated'),
  newest('Newest first'),
  oldest('Oldest first'),
  alphabetical('Title A–Z');

  const FilmSort(this.label);
  final String label;
}

class FilmographyFilter {
  const FilmographyFilter({
    this.kind,
    this.role,
    this.genre,
    this.year,
    this.minimumVotes = 0,
    this.sort = FilmSort.relevance,
  });

  final MediaKind? kind;
  final String? role;
  final GenreRef? genre;
  final int? year;
  final int minimumVotes;
  final FilmSort sort;

  bool matchesRole(CreditRole entry) => switch (role) {
    null => true,
    'cast' => entry.cast,
    'crew' => !entry.cast,
    final job => !entry.cast && entry.role == job,
  };

  CreditRole? primaryRole(FilmCredit credit, {String? department}) {
    CreditRole? best;
    var strongest = double.negativeInfinity;
    for (final entry in credit.roles.where(matchesRole)) {
      final score = _roleContribution(credit.title, entry, department);
      if (score > strongest) {
        best = entry;
        strongest = score;
      }
    }
    return best;
  }

  Iterable<FilmCredit> apply(List<FilmCredit> credits, {String? department}) {
    final filtered = credits.where((credit) {
      final title = credit.title;
      final scope = kind;
      final category = genre;
      return (scope == null || title.type == scope.name) &&
          (role == null || credit.roles.any(matchesRole)) &&
          (category == null ||
              (title.type == category.kind.name &&
                  title.genreIds.contains(category.id))) &&
          (year == null || title.releaseDate?.year == year) &&
          title.voteCount >= minimumVotes;
    }).toList();
    final scores = <EntityRef, double>{};
    if (sort == FilmSort.relevance || sort == FilmSort.popularity) {
      for (final credit in filtered) {
        final primary = primaryRole(credit, department: department);
        final contribution = primary == null
            ? 0.0
            : _roleContribution(credit.title, primary, department);
        scores[credit.title.ref] =
            contribution +
            _titleAttention(
              credit.title,
              emphasizePopularity: sort == FilmSort.popularity,
            );
      }
    }
    int compareKnown<T extends Comparable<T>>(
      T? a,
      T? b, {
      bool descending = false,
    }) {
      if (a == null) return b == null ? 0 : 1;
      if (b == null) return -1;
      return descending ? b.compareTo(a) : a.compareTo(b);
    }

    int byName(Media a, Media b) =>
        a.title.toLowerCase().compareTo(b.title.toLowerCase());
    double? rating(Media item) => item.voteCount > 0 ? item.rating : null;
    filtered.sort((left, right) {
      final a = left.title;
      final b = right.title;
      final result = switch (sort) {
        FilmSort.relevance ||
        FilmSort.popularity => scores[b.ref]!.compareTo(scores[a.ref]!),
        FilmSort.topRated => compareKnown<num>(
          rating(a),
          rating(b),
          descending: true,
        ),
        FilmSort.lowRated => compareKnown<num>(rating(a), rating(b)),
        FilmSort.newest => compareKnown(
          a.releaseDate,
          b.releaseDate,
          descending: true,
        ),
        FilmSort.oldest => compareKnown(a.releaseDate, b.releaseDate),
        FilmSort.alphabetical => byName(a, b),
      };
      if (result != 0) return result;
      final names = byName(a, b);
      return names != 0 ? names : a.key.compareTo(b.key);
    });
    return filtered;
  }
}

class TitleKnowledge {
  TitleKnowledge(this.media, this.data);

  final Media media;
  final Json data;

  EntityLink? get collection => EntityLink.read(
    object(data['belongs_to_collection']),
    EntityKind.collection,
  );
  List<EntityLink> get companies =>
      EntityLink.list(data['production_companies'], EntityKind.company);
  List<EntityLink> get networks =>
      EntityLink.list(data['networks'], EntityKind.network);
  List<EntityLink> get creators =>
      EntityLink.list(data['created_by'], EntityKind.person);
  List<EntityLink>? get keywords {
    final container = object(data['keywords']);
    final list = container?[media.isMovie ? 'keywords' : 'results'];
    return list is List ? EntityLink.list(list, EntityKind.keyword) : null;
  }

  Iterable<Json> get seasons => objects(data['seasons']);
  Json? get externalIds => object(data['external_ids']);
}

typedef ExternalReference = ({String source, String value});

ExternalReference? externalReference(String term) {
  final input = term.trim();
  final external = RegExp(r'^(tt|nm)\d+$', caseSensitive: false);
  if (external.hasMatch(input)) {
    return (source: 'imdb_id', value: input.toLowerCase());
  }
  final colon = input.indexOf(':');
  if (colon <= 0) return null;
  final source = input.substring(0, colon).toLowerCase();
  final value = input.substring(colon + 1).trim();
  final valid = switch (source) {
    'imdb' => external.hasMatch(value),
    'tvdb' || 'tvrage' => RegExp(r'^[1-9]\d*$').hasMatch(value),
    'wikidata' => RegExp(r'^Q[1-9]\d*$', caseSensitive: false).hasMatch(value),
    'facebook' ||
    'instagram' ||
    'twitter' => RegExp(r'^[a-zA-Z0-9_.]{1,100}$').hasMatch(value),
    _ => false,
  };
  if (!valid) return null;
  return (
    source: '${source}_id',
    value: switch (source) {
      'imdb' => value.toLowerCase(),
      'wikidata' => value.toUpperCase(),
      _ => value,
    },
  );
}
