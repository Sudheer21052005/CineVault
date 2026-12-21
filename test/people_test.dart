import 'dart:async';
import 'dart:convert';

import 'package:cinevault/app/route_contract.dart';
import 'package:cinevault/catalogue/catalogue_repository.dart';
import 'package:cinevault/catalogue/entity_ref.dart';
import 'package:cinevault/catalogue/knowledge_models.dart';
import 'package:cinevault/catalogue/people.dart';
import 'package:cinevault/core/network/tmdb_transport.dart';
import 'package:cinevault/core/performance.dart';
import 'package:cinevault/models/media.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('People search, department and unknown routes round trip', () {
    const route = PeopleRoute(
      query: 'Ana & Bo',
      profession: Profession.writing,
    );
    expect(parseCineRoute(route.uri).uri, route.uri);
    expect(
      parseCineRoute(Uri.parse('/discover/people?profession=bogus')).uri.path,
      '/discover/people',
    );
  });

  test('Known For separates premieres and protects career work from hype and incidental credits', () {
    Json film(
      int id,
      String role, {
      int order = 0,
      int votes = 20000,
      double popularity = 200000,
    }) => {
      'media_type': 'movie',
      'title': 'Movie $id',
      'id': id,
      'vote_average': 8.4,
      'order': order,
      'vote_count': votes,
      'popularity': popularity,
      'character': role,
      'release_date': '2000-01-01',
    };
    final credits = readFilmography({
      'cast': [
        film(1, 'Lead', popularity: 1),
        film(2, 'Lead', votes: 12),
        film(3, 'Cameo'),
        film(4, 'Self - interview'),
        film(5, 'Villain (archive footage)'),
        film(6, 'Bystander', order: 35),
        {...film(7, 'Star'), 'release_date': '2031-01-01'},
        {...film(8, 'Lead'), 'release_date': '2030-02-02', 'vote_count': 900},
      ],
    })!;
    final ranked = rankKnownFor(
      credits,
      department: 'Acting',
      today: DateTime(2030, 2, 2),
      featured: {
        (kind: EntityKind.movie, id: 7),
        (kind: EntityKind.movie, id: 6),
      },
    );
    expect(ranked.first.title.id, 1);
    expect(ranked.map((c) => c.title.id), isNot(contains(7)));
    expect(ranked.take(3).map((c) => c.title.id), unorderedEquals([1, 2, 8]));
    expect(
      const FilmographyFilter(sort: FilmSort.newest)
          .apply(credits)
          .first
          .title
          .id,
      7,
    );
    expect(credits.first.title.id, 1);
  });

  test(
    'director, writer and actor-director use their strongest relevant role',
    () {
      final credits = readFilmography({
        'cast': [
          {
            'media_type': 'movie',
            'id': 1,
            'character': 'Self',
            'vote_count': 4000,
            'vote_average': 8.0,
          },
        ],
        'crew': [
          for (final (id, job) in [
            (1, 'Director'),
            (2, 'Screenplay'),
            (3, 'Executive Producer'),
            (1, 'Producer'),
          ])
            {
              'media_type': 'movie',
              'id': id,
              'job': job,
              'vote_count': 4000,
              'vote_average': 8.0,
            },
        ],
      })!;
      expect(rankKnownFor(credits, department: 'Directing').first.title.id, 1);
      expect(rankKnownFor(credits, department: 'Writing').first.title.id, 2);
      expect(rankKnownFor(credits, department: 'Production').first.title.id, 1);
      expect(credits.length, 3);
    },
  );

  test('typed productions count once per collaborator and filters apply to shared jobs', () async {
    const movie = Media(id: 1, type: 'movie', title: 'Film');
    const series = Media(id: 1, type: 'tv', title: 'Series');
    final scan = CollaborationScan(10, [movie, series, movie], (
      ref, {
      required refresh,
    }) async {
      return readCredits(
        [
          {'id': 10, 'name': 'Subject'},
          {
            'id': 12,
            'name': 'Performer',
            'roles': [
              {'character': 'One'},
              {'character': 'Two'},
            ],
          },
        ],
        [
          if (ref.kind == EntityKind.movie) ...[
            {'id': 12, 'name': 'Performer', 'job': 'Director'},
            {'id': 11, 'name': 'Writer', 'job': 'Screenplay'},
          ],
        ],
      )!;
    });
    addTearDown(scan.dispose);
    await scan.loadMore();
    expect(scan.complete, isTrue);
    expect(scan.checked, 2);
    final rows = scan.ranked();
    expect(rows.map((r) => r.person.ref.id), [12, 11]);
    expect(rows.first.shared, [movie, series]);
    expect(scan.ranked(profession: Profession.directing).single.shared, [
      movie,
    ]);
    expect(
      scan
          .ranked(profession: Profession.acting, kind: MediaKind.tv)
          .single
          .shared,
      [series],
    );
    expect(
      scan.ranked(profession: Profession.writing, kind: MediaKind.tv),
      isEmpty,
    );
  });

  test('batch progress, bounded requests, retry only failed credits and cancellation', () async {
    final titles = [
      for (int i = 1; i <= 15; i++)
        Media(id: i, type: 'movie', title: 'Movie $i'),
    ];
    final attempts = <int>[];
    var active = 0;
    final scan = CollaborationScan(7, titles, (ref, {required refresh}) async {
      attempts.add(ref.id);
      active++;
      expect(active, lessThanOrEqualTo(3));
      await Future<void>.delayed(Duration.zero);
      active--;
      if (ref.id == 4 && !refresh) throw StateError('unavailable');
      return [];
    });
    addTearDown(scan.dispose);
    final states = <int>[];
    scan.addListener(() => states.add(scan.checked));
    await Future.wait([scan.loadMore(), scan.loadMore()]);
    expect(states, [0, 3, 5, 8, 11]);
    expect(scan.remaining, 3);
    expect(scan.failed, 1);
    await scan.loadMore();
    expect(scan.complete, isFalse);
    await scan.loadMore(retry: true);
    expect(scan.complete, isTrue);
    expect(attempts, [for (int i = 1; i <= 15; i++) i, 4]);
    final gate = Completer<List<PersonCredit>>();
    int started = 0;
    final leaving = CollaborationScan(7, titles, (ref, {required refresh}) {
      started++;
      return gate.future;
    });
    final pending = leaving.loadMore();
    leaving.dispose();
    gate.complete([]);
    await pending;
    expect(started, 3);
  });

  test('shared transport coalesces concurrent title scans, reuses credits and rejects incomplete metadata', () async {
    final paths = <String>[];
    final transport = TmdbTransport(
      credential: () async => 'fixture-only',
      performance: AppPerformance(),
      client: MockClient((request) async {
        paths.add(request.url.path);
        return http.Response(
          jsonEncode({
            'cast': [],
            if (request.url.path.contains('movie')) 'crew': [],
          }),
          200,
        );
      }),
    );
    addTearDown(transport.close);
    final repo = CatalogueRepository(transport);
    const movie = (kind: EntityKind.movie, id: 1);
    await Future.wait([
      repo.productionCredits(movie, refresh: false),
      repo.productionCredits(movie, refresh: false),
    ]);
    await repo.productionCredits(movie, refresh: false);
    expect(paths, ['/3/movie/1/credits']);
    await expectLater(
      repo.productionCredits((kind: EntityKind.tv, id: 1), refresh: false),
      throwsA(isA<TmdbException>()),
    );
    expect(paths.last, '/3/tv/1/aggregate_credits');
  });
}
