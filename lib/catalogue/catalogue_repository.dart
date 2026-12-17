import '../core/network/tmdb_transport.dart';
import '../core/performance.dart';
import '../models/media.dart';
import 'entity_ref.dart';
import 'discovery.dart';
import 'knowledge_models.dart';
import 'people.dart';

export 'discovery.dart';

enum SearchScope { all, movie, tv, person, collection, company, keyword }

enum KnowledgeSection {
  credits('credits'),
  videos('videos'),
  images('images'),
  reviews('reviews'),
  providers('watch/providers'),
  releases('release_dates'),
  ratings('content_ratings'),
  translations('translations'),
  alternateTitles('alternative_titles');

  const KnowledgeSection(this.path);
  final String path;
}

enum CatalogueFeed {
  trending(
    'Trending this week',
    '/trending/movie/week',
    MediaKind.movie,
    PerfArea.trending,
  ),
  popular(
    'Popular movies',
    '/movie/popular',
    MediaKind.movie,
    PerfArea.popular,
  ),
  nowPlaying(
    'Now playing',
    '/movie/now_playing',
    MediaKind.movie,
    PerfArea.releaseFeed,
  ),
  recent(
    'Recently released',
    '/discover/movie',
    MediaKind.movie,
    PerfArea.releaseFeed,
  ),
  upcoming(
    'Upcoming Movies',
    '/discover/movie',
    MediaKind.movie,
    PerfArea.releaseFeed,
  ),
  upcomingTv(
    'Upcoming TV Shows',
    '/discover/tv',
    MediaKind.tv,
    PerfArea.tvFeed,
  ),
  topRated(
    'Top rated movies',
    '/movie/top_rated',
    MediaKind.movie,
    PerfArea.releaseFeed,
  ),
  tvPopular('Popular TV shows', '/tv/popular', MediaKind.tv, PerfArea.tvFeed),
  tvToday('Airing today', '/tv/airing_today', MediaKind.tv, PerfArea.tvFeed),
  tvOnAir('On the air', '/tv/on_the_air', MediaKind.tv, PerfArea.tvFeed),
  tvTopRated('Top rated', '/tv/top_rated', MediaKind.tv, PerfArea.tvFeed);

  const CatalogueFeed(this.label, this.path, this.kind, this.operation);
  final String label;
  final String path;
  final MediaKind kind;
  final PerfArea operation;
}

typedef Genre = ({int id, String name});
typedef PageLoader = CatalogueLoader<Media>;
typedef CatalogueLoader<T extends CatalogueItem> =
    Future<CataloguePage<T>> Function(int page, {required bool refresh});

typedef TmdbPage = CataloguePage<Media>;

class CataloguePage<T extends CatalogueItem> {
  const CataloguePage({
    required this.items,
    required this.page,
    required this.totalPages,
    required this.totalResults,
  });

  final List<T> items;
  final int page;
  final int totalPages;
  final int totalResults;

  bool get hasMore => page < totalPages && page < 500;
}

class CatalogueRepository {
  CatalogueRepository(this.transport, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final TmdbTransport transport;
  final DateTime Function() _now;
  static const imageBase = 'https://image.tmdb.org/t/p/w500';
  static const backdropBase = 'https://image.tmdb.org/t/p/w1280';
  static const _detailTtl = Duration(hours: 24);

  PageLoader feedLoader(CatalogueFeed feed) =>
      (page, {required refresh}) =>
          browseFeed(feed, page: page, refresh: refresh);

  Future<TmdbPage> browseFeed(
    CatalogueFeed feed, {
    int page = 1,
    bool refresh = false,
  }) async {
    final today = _now();
    final query = switch (feed) {
      CatalogueFeed.recent => DiscoveryQuery(
        from: DateTime(today.year, today.month, today.day - 89),
        availability: Availability.released,
      ).serverParams(today)!,
      CatalogueFeed.upcoming || CatalogueFeed.upcomingTv => DiscoveryQuery(
        kind: feed.kind,
        availability: Availability.upcoming,
      ).serverParams(today)!,
      _ => const <String, String>{},
    };
    return _page(
      feed.path,
      feed.operation,
      page,
      kind: feed.kind,
      query: query,
      refresh: refresh,
    );
  }

  Future<TmdbPage> search(
    String text,
    SearchScope scope, {
    int page = 1,
    bool refresh = false,
  }) => _page(
    '/search/${scope == SearchScope.all ? 'multi' : scope.name}',
    PerfArea.textSearch,
    page,
    kind: MediaKind.parse(scope.name),
    query: {'query': text.trim(), 'include_adult': 'false'},
    ttl: const Duration(minutes: 5),
    refresh: refresh,
  );

  Future<CataloguePage<SearchHit>> universalSearch(
    String term,
    SearchScope scope, {
    int page = 1,
    bool refresh = false,
  }) async {
    final lookup = externalReference(term);
    if (lookup != null) {
      final result = await transport.get(
        '/find/${lookup.value}',
        operation: PerfArea.textSearch,
        query: {'external_source': lookup.source},
        ttl: const Duration(minutes: 5),
        refresh: refresh,
      );
      final hits = <SearchHit>[
        for (final kind in [EntityKind.movie, EntityKind.tv, EntityKind.person])
          if (scope == SearchScope.all || scope.name == kind.name)
            for (final entry in objects(result['${kind.name}_results']))
              ?_searchHit(entry, kind.name),
        if (scope == SearchScope.all || scope == SearchScope.tv) ...[
          for (final entry in objects(result['tv_season_results']))
            ?_findTv(entry, episode: false),
          for (final entry in objects(result['tv_episode_results']))
            ?_findTv(entry, episode: true),
        ],
      ];
      return CataloguePage(
        items: hits,
        page: 1,
        totalPages: 1,
        totalResults: hits.length,
      );
    }
    final result = await transport.get(
      '/search/${scope == SearchScope.all ? 'multi' : scope.name}',
      operation: PerfArea.textSearch,
      query: {
        'query': term.trim(),
        'page': '$page',
        if (scope != SearchScope.company && scope != SearchScope.keyword)
          'include_adult': 'false',
      },
      ttl: const Duration(minutes: 5),
      refresh: refresh,
    );
    final hits = [
      for (final entry in _array(result['results']))
        ?_searchHit(
          entry,
          scope == SearchScope.all ? text(entry['media_type']) : scope.name,
        ),
    ];
    return CataloguePage(
      items: hits,
      page: integer(result['page']) ?? page,
      totalPages: integer(result['total_pages']) ?? page,
      totalResults: integer(result['total_results']) ?? hits.length,
    );
  }

  SearchHit? _searchHit(Json entry, String? type) {
    if (entry['adult'] == true) return null;
    final kind = EntityKind.values
        .where((value) => value.name == type)
        .firstOrNull;
    if (kind == null) return null;
    if (kind == EntityKind.movie || kind == EntityKind.tv) {
      final media = Media.fromJson(entry, forcedType: kind.name);
      return media.id > 0 ? SearchHit.title(media) : null;
    }
    final link = EntityLink.read(entry, kind);
    return link == null ? null : SearchHit.entity(link);
  }

  SearchHit? _findTv(Json entry, {required bool episode}) {
    final show = integer(entry['show_id']);
    final season = integer(entry['season_number']);
    final number = integer(entry['episode_number']);
    final name = text(entry['name']);
    if (show == null ||
        show <= 0 ||
        season == null ||
        season < 0 ||
        name == null) {
      return null;
    }
    final link = EntityLink(
      (kind: EntityKind.tv, id: show),
      name,
      caption: episode ? 'Season $season · Episode $number' : 'Season $season',
      image: text(entry[episode ? 'still_path' : 'poster_path']),
    );
    if (!episode) {
      return SearchHit.season(link, (seriesId: show, seasonNumber: season));
    }
    return number == null || number <= 0
        ? null
        : SearchHit.episode(link, (
            seriesId: show,
            seasonNumber: season,
            episodeNumber: number,
          ));
  }

  Future<TmdbPage> discover(
    DiscoveryQuery filters, {
    int page = 1,
    bool refresh = false,
  }) {
    final query = filters.serverParams(_now());
    if (query == null) {
      return Future.value(
        TmdbPage(items: const [], page: page, totalPages: 0, totalResults: 0),
      );
    }
    return _page(
      '/discover/${filters.kind.name}',
      PerfArea.discover,
      page,
      kind: filters.kind,
      query: query,
      refresh: refresh,
    );
  }

  Future<Map<String, String>> origins({required bool countries}) async {
    final data = await transport.get(
      countries ? '/configuration/countries' : '/configuration/languages',
      operation: PerfArea.discover,
      ttl: const Duration(days: 30),
    );
    return {
      for (final row in _array(data['results']))
        if (row[countries ? 'iso_3166_1' : 'iso_639_1'] case final String code)
          if (row['english_name'] case final String name when name.isNotEmpty)
            code: name,
    };
  }

  Future<List<Genre>> genres(MediaKind kind, {bool refresh = false}) async {
    final data = await transport.get(
      '/genre/${kind.name}/list',
      operation: PerfArea.genres,
      ttl: const Duration(days: 7),
      refresh: refresh,
    );
    return [
      for (final genre in _array(data['genres']))
        if (genre['id'] case final int id when id > 0)
          if (genre['name'] case final String name when name.isNotEmpty)
            (id: id, name: name),
    ];
  }

  Future<Media> details(EntityRef ref, {bool refresh = false}) async =>
      (await titleKnowledge(ref, refresh: refresh)).media;

  Future<TitleKnowledge> titleKnowledge(
    EntityRef ref, {
    bool refresh = false,
  }) async {
    final kind = MediaKind.parse(ref.kind.name);
    if (kind == null) throw const TmdbException(TmdbErrorKind.rejected);
    final data = await transport.get(
      '/${kind.name}/${ref.id}',
      operation: PerfArea.titleDetails,
      query: const {'append_to_response': 'external_ids,keywords'},
      ttl: _detailTtl,
      refresh: refresh,
    );
    final media = Media.fromJson(data, forcedType: kind.name);
    if (media.ref != ref) {
      throw const TmdbException(TmdbErrorKind.invalidResponse);
    }
    return TitleKnowledge(media, data);
  }

  Future<Json> entity(EntityRef ref, {bool refresh = false}) => _knowledge(
    '/${ref.kind.name}/${ref.id}',
    query: ref.kind == EntityKind.person
        ? const {'append_to_response': 'external_ids'}
        : const {},
    refresh: refresh,
  );

  Future<Json> filmography(int personId, {bool refresh = false}) =>
      _knowledge('/person/$personId/combined_credits', refresh: refresh);

  Future<List<PersonCredit>> productionCredits(
    EntityRef ref, {
    required bool refresh,
  }) async {
    final data = await section(ref, KnowledgeSection.credits, refresh: refresh);
    if (data['cast'] is! List ||
        data['crew'] is! List ||
        (data['id'] != null && data['id'] != ref.id)) {
      throw const TmdbException(TmdbErrorKind.invalidResponse);
    }
    return readCredits(data['cast'], data['crew'])!;
  }

  Future<CataloguePage<SearchHit>> people(
    String term,
    Profession? profession, {
    required int page,
    required bool refresh,
  }) async {
    if (term.trim().isNotEmpty) {
      final results = await universalSearch(
        term,
        SearchScope.person,
        page: page,
        refresh: refresh,
      );
      if (profession == null) return results;
      return CataloguePage(
        items: results.items
            .where(
              (item) =>
                  item.entity?.caption != null &&
                  Profession.fromDepartment(item.entity?.caption) == profession,
            )
            .toList(),
        page: results.page,
        totalPages: results.totalPages,
        totalResults: results.totalResults,
      );
    }
    if (profession == null || profession == Profession.acting) {
      final data = await transport.get(
        '/person/popular',
        operation: PerfArea.discover,
        query: {'page': '$page'},
        refresh: refresh,
      );
      final items = [
        for (final entry in _array(data['results']))
          if (profession == null || entry['known_for_department'] == 'Acting')
            ?_searchHit(entry, 'person'),
      ];
      return CataloguePage(
        items: items,
        page: page,
        totalPages: integer(data['total_pages']) ?? page,
        totalResults: integer(data['total_results']) ?? items.length,
      );
    }

    // Popular people skews heavily toward actors. Browse actual crew jobs from
    // four top-rated films at a time instead of scanning hundreds of people.
    const chunk = 4;
    const chunksPerPage = 20 ~/ chunk;
    final movies = await browseFeed(
      CatalogueFeed.topRated,
      page: 1 + (page - 1) ~/ chunksPerPage,
      refresh: refresh,
    );
    final offset = (page - 1) % chunksPerPage * chunk;
    final credits = await Future.wait(
      movies.items
          .skip(offset)
          .take(chunk)
          .map((title) => productionCredits(title.ref, refresh: refresh)),
    );
    final matches = <int, SearchHit>{};
    for (final group in credits) {
      for (final entry in group) {
        final job = entry.roles
            .where((role) => Profession.fromRole(role) == profession)
            .firstOrNull;
        if (job == null) continue;
        final person = entry.person;
        matches.putIfAbsent(
          person.ref.id,
          () => SearchHit.entity(
            EntityLink(
              person.ref,
              person.name,
              image: person.image,
              caption: job.role,
            ),
          ),
        );
      }
    }
    final last = !movies.hasMore && offset + chunk >= movies.items.length;
    return CataloguePage(
      items: [
        ...matches.values.where((hit) => hit.entity?.image != null),
        ...matches.values.where((hit) => hit.entity?.image == null),
      ],
      page: page,
      totalPages: last ? page : movies.totalPages * chunksPerPage,
      totalResults: matches.length,
    );
  }

  Future<Set<EntityRef>> personKnownFor(EntityRef ref, String name) async {
    try {
      final results = await universalSearch(name, SearchScope.person);
      for (final hit in results.items) {
        if (hit.entity case final person? when person.ref == ref) {
          return person.knownFor;
        }
      }
    } on TmdbException {
      // Combined credits can still rank the shelf when search is unavailable.
    }
    return const {};
  }

  Future<Json> season(SeasonRef ref, {bool refresh = false}) => _knowledge(
    '/tv/${ref.seriesId}/season/${ref.seasonNumber}',
    query: const {'append_to_response': 'external_ids'},
    refresh: refresh,
  );

  Future<Json> episode(EpisodeRef ref, {bool refresh = false}) => _knowledge(
    '/tv/${ref.seriesId}/season/${ref.seasonNumber}/episode/${ref.episodeNumber}',
    query: const {'append_to_response': 'external_ids'},
    refresh: refresh,
  );

  Future<Json> seasonCredits(SeasonRef ref, {bool refresh = false}) =>
      _knowledge(
        '/tv/${ref.seriesId}/season/${ref.seasonNumber}/aggregate_credits',
        refresh: refresh,
      );

  Future<Json> section(
    EntityRef ref,
    KnowledgeSection section, {
    int page = 1,
    bool refresh = false,
  }) => _knowledge(
    '/${ref.kind.name}/${ref.id}/${section == KnowledgeSection.credits && ref.kind == EntityKind.tv ? 'aggregate_credits' : section.path}',
    ttl: section == KnowledgeSection.providers
        ? const Duration(hours: 6)
        : _detailTtl,
    query: {
      if (section == KnowledgeSection.reviews) 'page': '$page',
      if (section == KnowledgeSection.images)
        'include_image_language': 'en,null',
    },
    refresh: refresh,
  );

  Future<Json> episodeImages(
    EpisodeRef ref, {
    bool refresh = false,
  }) => _knowledge(
    '/tv/${ref.seriesId}/season/${ref.seasonNumber}/episode/${ref.episodeNumber}/images',
    query: const {'include_image_language': 'en,null'},
    refresh: refresh,
  );

  Future<Json> watchRegions({bool refresh = false}) => _knowledge(
    '/watch/providers/regions',
    ttl: const Duration(days: 7),
    refresh: refresh,
  );

  Future<Json> _knowledge(
    String path, {
    Map<String, String> query = const {},
    Duration ttl = _detailTtl,
    required bool refresh,
  }) => transport.get(
    path,
    operation: PerfArea.entity,
    query: query,
    ttl: ttl,
    refresh: refresh,
  );

  PageLoader associated(MediaKind kind, {EntityRef? entity, GenreRef? genre}) {
    final filter = switch (entity?.kind) {
      EntityKind.company => 'with_companies',
      EntityKind.network => 'with_networks',
      EntityKind.keyword => 'with_keywords',
      _ => 'with_genres',
    };
    final id = entity?.id ?? genre!.id;
    return (page, {required refresh}) => _page(
      '/discover/${kind.name}',
      PerfArea.entity,
      page,
      kind: kind,
      query: {
        filter: '$id',
        'include_adult': 'false',
        'sort_by': 'popularity.desc',
      },
      refresh: refresh,
    );
  }

  Future<List<Media>> related(
    EntityRef ref, {
    bool recommended = false,
    bool refresh = false,
  }) async {
    final kind = MediaKind.parse(ref.kind.name);
    if (kind == null) throw const TmdbException(TmdbErrorKind.rejected);
    final operation = recommended ? PerfArea.recommendations : PerfArea.similar;
    final result = await _page(
      '/${kind.name}/${ref.id}/${operation.name}',
      operation,
      1,
      kind: null,
      defaultKind: kind,
      ttl: _detailTtl,
      refresh: refresh,
    );
    return result.items;
  }

  Future<List<Media>> upcomingFor({int? person, int? genre}) async {
    if (person == null && genre == null) return const [];
    final today = _now();
    final page = await _page(
      '/discover/movie',
      PerfArea.releaseFeed,
      1,
      kind: MediaKind.movie,
      query: {
        'include_adult': 'false',
        'sort_by': 'primary_release_date.asc',
        'primary_release_date.gte': isoDay(
          DateTime(today.year, today.month, today.day + 1),
        ),
        'primary_release_date.lte': isoDay(
          today.add(const Duration(days: 120)),
        ),
        if (person != null) 'with_people': '$person',
        if (genre != null) 'with_genres': '$genre',
      },
      refresh: false,
    );
    return page.items;
  }

  Future<TmdbPage> _page(
    String path,
    PerfArea operation,
    int page, {
    required MediaKind? kind,
    MediaKind? defaultKind,
    Map<String, String> query = const {},
    Duration ttl = const Duration(minutes: 15),
    required bool refresh,
  }) async {
    final data = await transport.get(
      path,
      operation: operation,
      query: {'page': '$page', ...query},
      ttl: ttl,
      refresh: refresh,
    );
    final items = <Media>[];
    for (final json in _array(data['results'])) {
      final itemKind =
          kind ??
          MediaKind.parse(
            json['media_type'] is String ? json['media_type'] as String : null,
          ) ??
          (json['media_type'] == null ? defaultKind : null);
      if (itemKind == null) continue;
      final media = Media.fromJson(json, forcedType: itemKind.name);
      if (media.id > 0) items.add(media);
    }
    return TmdbPage(
      items: List.unmodifiable(items),
      page: _int(data['page']) ?? page,
      totalPages: _int(data['total_pages']) ?? page,
      totalResults: _int(data['total_results']) ?? items.length,
    );
  }
}

Iterable<Map<String, dynamic>> _array(Object? value) {
  if (value is! List) throw const TmdbException(TmdbErrorKind.invalidResponse);
  return value.whereType<Map<String, dynamic>>();
}

int? _int(Object? value) => value is int ? value : null;
