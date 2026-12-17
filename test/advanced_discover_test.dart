import 'dart:convert';

import 'package:cinevault/app/route_contract.dart';
import 'package:cinevault/catalogue/catalogue_repository.dart';
import 'package:cinevault/catalogue/entity_ref.dart';
import 'package:cinevault/catalogue/paged_controller.dart';
import 'package:cinevault/core/material.dart';
import 'package:cinevault/core/network/tmdb_transport.dart';
import 'package:cinevault/core/performance.dart';
import 'package:cinevault/models/media.dart';
import 'package:cinevault/models/watchlist_item.dart';
import 'package:cinevault/ui/catalogue_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  final now = DateTime(2024, 12, 31, 23, 44);
  test('movie and TV filters round trip with inclusive ranges and local-only viewing status', () {
    for (final kind in MediaKind.values) {
      final query = DiscoveryQuery(
        kind: kind,
        genres: const {28, 18},
        from: DateTime(1901, 2, 3),
        until: DateTime(2048, 10, 12),
        minimumRating: 4.5,
        maximumRating: 9,
        country: 'IN',
        language: 'hi',
        minimumRuntime: 40,
        maximumRuntime: 190,
        sort: CatalogueSort.oldest,
        viewing: ViewingFilter.lovedIt,
      );
      final route = AdvancedRoute(query);
      final restored = parseCineRoute(route.uri) as AdvancedRoute;
      expect(restored.filters.params, query.params);
      final field = kind == MediaKind.movie
          ? 'primary_release_date'
          : 'first_air_date';
      expect(restored.filters.serverParams(now), {
        'include_adult': 'false',
        'sort_by': '$field.asc',
        'with_genres': '28|18',
        '$field.gte': '1901-02-03',
        '$field.lte': '2048-10-12',
        'vote_average.gte': '4.5',
        'vote_average.lte': '9.0',
        'with_origin_country': 'IN',
        'with_original_language': 'hi',
        'with_runtime.gte': '40',
        'with_runtime.lte': '190',
      });
      final all = query.update({'match': 'all', 'sort': 'rating'});
      expect(all.serverParams(now)!['with_genres'], '28,18');
      expect(all.serverParams(now)!['sort_by'], 'vote_average.desc');
      expect(all.update({'genre': '18'}).matchAll, isFalse);
    }
  });

  test('release boundaries include today once, keep future ranges and reject impossible days', () {
    expect(discoveryDate('1800'), DateTime(1800));
    expect(discoveryDate('2050', end: true), DateTime(2050, 12, 31));
    expect(discoveryDate('2023-02-29'), isNull);
    expect(discoveryDate('2024-02-29'), DateTime(2024, 2, 29));
    final released = DiscoveryQuery.fromParams({
      'availability': 'released',
      'until': '2030',
    });
    expect(
      released.serverParams(now)!['primary_release_date.lte'],
      '2024-12-31',
    );
    final future = released.update({
      'sort': 'upcoming',
      'from': '2040',
      'until': null,
    });
    expect(future.serverParams(now)!['primary_release_date.gte'], '2040-01-01');
    expect(future.serverParams(now)!['sort_by'], 'primary_release_date.asc');
    expect(future.update({'until': '2038'}).serverParams(now), isNull);
    for (final path in ['/discover/upcoming-tv', '/discover/upcoming-movies']) {
      final route = parseCineRoute(Uri.parse(path)) as AdvancedRoute;
      expect(route.uri.toString(), path);
      expect(route.filters.availability, Availability.upcoming);
      expect(
        route.filters.kind,
        path.endsWith('tv') ? MediaKind.tv : MediaKind.movie,
      );
    }
  });

  test(
    'release feeds keep unrated titles and request the actual next page',
    () async {
      final calls = <Uri>[];
      final transport = TmdbTransport(
        credential: () async => 'fixture-only',
        performance: AppPerformance(),
        client: MockClient((request) async {
          calls.add(request.url);
          if (request.url.path.endsWith('/languages')) {
            return http.Response(
              '[{"iso_639_1":"ta","english_name":"Tamil"}]',
              200,
            );
          }
          return http.Response(
            jsonEncode({
              'page': 2,
              'total_pages': 4,
              'results': [
                {
                  'id': 1,
                  'vote_count': 0,
                  'vote_average': 0,
                  'title': 'Soon',
                  'name': 'Soon',
                  'release_date': '2025-01-02',
                  'first_air_date': '2025-01-03',
                },
              ],
            }),
            200,
          );
        }),
      );
      addTearDown(transport.close);
      final repo = CatalogueRepository(transport, now: () => now);
      for (final feed in [
        CatalogueFeed.upcoming,
        CatalogueFeed.upcomingTv,
        CatalogueFeed.recent,
      ]) {
        final page = await repo.browseFeed(feed, page: 2);
        expect(page.items.single.rating, 0);
        final params = calls.last.queryParameters;
        expect(params['page'], '2');
        expect(params.containsKey('vote_count.gte'), isFalse);
        if (feed == CatalogueFeed.recent) {
          expect(params['primary_release_date.lte'], '2024-12-31');
        } else {
          final tv = feed == CatalogueFeed.upcomingTv;
          expect(
            params[tv ? 'first_air_date.gte' : 'primary_release_date.gte'],
            '2025-01-01',
          );
          expect(page.items.single.releaseDate, DateTime(2025, 1, tv ? 3 : 2));
        }
      }
      expect(calls, hasLength(3));
      expect(await repo.origins(countries: false), {'ta': 'Tamil'});
    },
  );

  test('status subsets and missing titles have distinct semantics', () {
    expect(WatchStatus.values.where(ViewingFilter.watched.matches), [
      WatchStatus.watched,
      WatchStatus.likedIt,
      WatchStatus.lovedIt,
    ]);
    expect(WatchStatus.values.where(ViewingFilter.watchedOnly.matches), [
      WatchStatus.watched,
    ]);
    final unmarked = LocalTitleFilter({'movie-3'}, true);
    expect(unmarked.accepts('tv-3'), isTrue);
    expect(unmarked.accepts('movie-3'), isFalse);
  });

  testWidgets(
    'sparse local pages stay searchable, retry without gaps and deduplicate',
    (tester) async {
      final pages = PagedController<Media>();
      addTearDown(pages.dispose);
      final calls = <int>[];
      pages.setQuery((n, {required refresh}) async {
        calls.add(n);
        if (n == 6 && !refresh) throw StateError('offline');
        return TmdbPage(
          page: n,
          totalPages: 20,
          totalResults: 20,
          items: [
            Media(id: n, type: 'movie', title: 'Title $n'),
            if (n >= 7) const Media(id: 6, type: 'movie', title: 'Title 6'),
          ],
        );
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PagedBrowseView(
              pages: pages,
              heroPrefix: 'qa',
              header: const Text('Filters'),
              emptyMessage: 'Empty',
              localFilter: LocalTitleFilter({'movie-6', 'movie-8'}, false),
              results: (items) => SliverToBoxAdapter(
                child: Text(items.map((e) => e.key).join(',')),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(calls, [1, 2, 3, 4, 5]);
      expect(find.text('Empty'), findsNothing);
      await tester.tap(find.text('Load more'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Retry loading more'));
      await tester.pumpAndSettle();
      expect(calls, [1, 2, 3, 4, 5, 6, 6, 7, 8]);
      expect(find.text('movie-6,movie-8'), findsOneWidget);
      expect(find.text('Load more'), findsNothing);
    },
  );
}
