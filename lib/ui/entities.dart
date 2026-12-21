import 'package:provider/provider.dart';

import '../app/navigation_scope.dart';
import '../app/route_contract.dart';
import '../catalogue/artwork_policy.dart';
import '../catalogue/catalogue_repository.dart';
import '../catalogue/entity_ref.dart';
import '../catalogue/knowledge_models.dart';
import '../catalogue/paged_controller.dart';
import '../catalogue/people.dart';
import 'collaborators.dart';
import '../core/material.dart';
import '../models/media.dart';
import '../providers/browsing_preferences.dart';
import 'quick_log.dart';
import '../library/personal_models.dart';
import 'artwork_theme.dart';
import 'catalogue_widgets.dart';
import 'design_system.dart';
import 'viewing_status.dart';
import 'graph_widgets.dart';
import 'media_sections.dart';
import 'personal_actions.dart';

class PersonPage extends StatelessWidget {
  const PersonPage({
    required this.ref,
    this.heroTag,
    this.portrait,
    this.previewName,
    super.key,
  });
  final String? heroTag, portrait, previewName;
  final EntityRef ref;

  @override
  Widget build(BuildContext context) {
    final repository = context.read<CatalogueRepository>();
    return GraphLoad<Json>(
      fullPage: true,
      loading: portrait == null
          ? null
          : (_) => CinePage(
              slivers: [
                CineSliver(
                  top: 23,
                  bottom: 17,
                  child: GraphHeader(
                    title: previewName ?? 'Person',
                    category: 'Person',
                    image: portrait,
                    artKind: ArtworkKind.profile,
                    heroTag: heroTag,
                  ),
                ),
                const CineSliver(child: CineSkeleton(height: 94)),
              ],
            ),
      load: ({required refresh}) => repository.entity(ref, refresh: refresh),
      builder: (_, person) => _PersonContent(page: this, person: person),
    );
  }
}

enum _ProfileSection {
  known('Known for'),
  collaborators('Collaborators'),
  biography('Biography'),
  upcoming('Upcoming works'),
  photos('Photos');

  const _ProfileSection(this.label);
  final String label;
}

class _PersonContent extends StatefulWidget {
  const _PersonContent({required this.page, required this.person});
  final PersonPage page;
  final Json person;
  @override
  State<_PersonContent> createState() => _PersonContentState();
}

class _PersonContentState extends State<_PersonContent> {
  _ProfileSection _section = _ProfileSection.known;
  CollaborationScan? _scan;
  late final repository = context.read<CatalogueRepository>();
  EntityRef get ref => widget.page.ref;
  late final _featured = repository.personKnownFor(
    ref,
    text(widget.person['name']) ?? '',
  );
  bool _restored = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_restored) return;
    _restored = true;
    final saved = PageStorage.maybeOf(context)
        ?.readState(context, identifier: 'profile-section');
    if (saved is _ProfileSection) _section = saved;
  }

  @override
  void dispose() {
    _scan?.dispose();
    super.dispose();
  }

  Widget _works(List<FilmCredit>? films) {
    if (films == null || films.isEmpty) {
      return GraphMessage(
        films == null
            ? 'Filmography metadata is unavailable.'
            : 'TMDB lists no known credits.',
      );
    }
    final now = DateTime.now();
    if (_section == _ProfileSection.upcoming) {
      final titles =
          films.map((f) => f.title).where((m) => upcomingWork(m, now)).toList()
            ..sort(
              (a, b) =>
                  (a.releaseDate?.millisecondsSinceEpoch ?? 8640000000000000)
                      .compareTo(
                        b.releaseDate?.millisecondsSinceEpoch ??
                            8640000000000000,
                      ),
            );
      return titles.isEmpty
          ? const GraphMessage('No upcoming releases announced.')
          : PosterShelf(
              title: 'Coming next',
              shelfId: 'person-${ref.id}-upcoming',
              items: titles,
              showDate: true,
            );
    }
    return FutureBuilder<Set<EntityRef>>(
      future: _featured,
      builder: (context, snapshot) {
        final ranked = rankKnownFor(
          films,
          department: text(widget.person['known_for_department']),
          featured: snapshot.data ?? const {},
          today: now,
        );
        if (_section == _ProfileSection.collaborators) {
          final scan = _scan ??= CollaborationScan(ref.id, [
            ...ranked.map((credit) => credit.title),
            ...films
                .where((c) => upcomingWork(c.title, now))
                .map((credit) => credit.title),
          ], repository.productionCredits);
          return Collaborators(scan: scan);
        }
        if (ranked.isEmpty) {
          return const GraphMessage('No released credits yet.');
        }
        return PosterShelf(
          title: 'Career highlights',
          shelfId: 'person-${ref.id}-known',
          items: ranked.take(12).map((credit) => credit.title).toList(),
          trailing: GraphLink('Filmography', FilmographyRoute(ref.id)),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final person = widget.person;
    final portrait = widget.page.portrait;
    final heroTag = widget.page.heroTag;
    final name = text(person['name']) ?? 'Person';
    final image = text(person['profile_path']) ?? portrait;
    return ArtworkTheme(
      primary: image,
      child: CinePage(
        scrollKey: const PageStorageKey('person'),
        slivers: [
          CineSliver(
            top: 23,
            bottom: 17,
            child: GraphHeader(
              title: name,
              category: 'Person',
              image: image,
              artKind: ArtworkKind.profile,
              heroTag: heroTag,
              subtitle: text(person['known_for_department']),
              actions: [
                PersonalActions(
                  compact: CineLayout.widthOf(context) == CineWidth.compact,
                  title: PersonalTitle(
                    TitleRoute(ref),
                    name,
                    image: text(person['profile_path']),
                  ),
                ),
                GraphLink(
                  'Full filmography',
                  FilmographyRoute(ref.id),
                  icon: Icons.movie_filter_outlined,
                ),
                if (CineLayout.widthOf(context) == CineWidth.compact &&
                    !context.select<BrowsingPreferences, bool>(
                      (p) => p.quickLogEnabled,
                    ))
                  const QuickLogButton(compact: true),
              ],
            ),
          ),
          CineSliver(
            bottom: 16,
            child: Builder(
              builder: (context) => Wrap(
                spacing: 7,
                runSpacing: 5,
                children: [
                  for (final option in _ProfileSection.values)
                    ChoiceChip(
                      selected: _section == option,
                      showCheckmark: false,
                      selectedColor: context.cine.accent,
                      backgroundColor: context.cine.surface,
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: _section == option
                            ? context.cine.onAccent
                            : context.cine.ink,
                      ),
                      label: Text(option.label),
                      onSelected: (_) {
                        PageStorage.maybeOf(context)?.writeState(
                          context,
                          option,
                          identifier: 'profile-section',
                        );
                        setState(() => _section = option);
                      },
                    ),
                ],
              ),
            ),
          ),
          if (_section == _ProfileSection.biography)
            CineSliver(
              bottom: 16,
              child: GraphPanel(
                child: LayoutBuilder(
                  builder: (context, box) {
                    final biography = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const GraphHeading('About'),
                        GraphMessage(
                          text(person['biography']) ??
                              'Biography is unavailable on TMDB.',
                        ),
                      ],
                    );
                    final facts = FactList([
                      ('Born', text(person['birthday'])),
                      ('Died', text(person['deathday'])),
                      ('Place of birth', text(person['place_of_birth'])),
                      (
                        'Also known as',
                        joined(strings(person['also_known_as'])),
                      ),
                    ]);
                    if (box.maxWidth < 750) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [biography, facts],
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 3, child: biography),
                        const SizedBox(width: 24),
                        Expanded(child: facts),
                      ],
                    );
                  },
                ),
              ),
            )
          else if (_section == _ProfileSection.photos)
            CineSliver(
              bottom: 10,
              child: GraphLoad<Json>(
                load: ({required refresh}) => repository.section(
                  ref,
                  KnowledgeSection.images,
                  refresh: refresh,
                ),
                builder: (_, data) => Gallery(
                  title: name,
                  data: data,
                  groups: const [
                    ('profiles', 'Photographs', ArtworkKind.profile),
                  ],
                ),
              ),
            )
          else
            CineSliver(
              bottom: 16,
              child: GraphLoad<List<FilmCredit>?>(
                load: ({required refresh}) async => readFilmography(
                  await repository.filmography(ref.id, refresh: refresh),
                ),
                builder: (_, films) => _works(films),
              ),
            ),
          CineSliver(
            child: SourceLinks(
              ref: ref,
              data: person,
              extra: object(person['external_ids']),
            ),
          ),
        ],
      ),
    );
  }
}

class FilmographyPage extends StatelessWidget {
  const FilmographyPage({required this.route, super.key});
  final FilmographyRoute route;

  @override
  Widget build(BuildContext context) {
    final repo = context.read<CatalogueRepository>();
    final ref = (kind: EntityKind.person, id: route.personId);
    return GraphLoad<(Json, Json)>(
      fullPage: true,
      load: ({required refresh}) async {
        final results = await Future.wait([
          repo.entity(ref, refresh: refresh),
          repo.filmography(ref.id, refresh: refresh),
        ]);
        return (results[0], results[1]);
      },
      builder: (context, result) => _FilmographyView(
        route: route,
        person: result.$1,
        credits: readFilmography(result.$2),
      ),
    );
  }
}

class _FilmographyView extends StatefulWidget {
  const _FilmographyView({
    required this.route,
    required this.person,
    required this.credits,
  });
  final FilmographyRoute route;
  final Json person;
  final List<FilmCredit>? credits;

  @override
  State<_FilmographyView> createState() => _FilmographyViewState();
}

class _FilmographyViewState extends State<_FilmographyView> {
  final _scroll = ScrollController();
  late final _genres = _loadGenres();

  Future<List<(GenreRef, String)>> _loadGenres() async {
    final repo = context.read<CatalogueRepository>();
    final dictionaries = await Future.wait([
      repo.genres(MediaKind.movie),
      repo.genres(MediaKind.tv),
    ]);
    return [
      for (final kind in MediaKind.values)
        for (final genre in dictionaries[kind.index])
          (
            (kind: kind, id: genre.id),
            '${genre.name} · ${kind == MediaKind.movie ? 'Movie' : 'TV'}',
          ),
    ];
  }

  void _select(FilmographyFilter filter) {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    CineNavigation.of(
      context,
    ).replace(context, FilmographyRoute(widget.route.personId, filter: filter));
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filter = widget.route.filter;
    final all = widget.credits;
    final department = text(widget.person['known_for_department']);
    final grid = context.select<BrowsingPreferences, bool>(
      (p) => p.filmographyGrid,
    );
    final visible = all == null
        ? const <FilmCredit>[]
        : filter.apply(all, department: department).toList();
    final name = text(widget.person['name']) ?? 'Person';
    final person = (kind: EntityKind.person, id: widget.route.personId);
    final roles = <String>{
      for (final credit in all ?? const <FilmCredit>[])
        for (final role in credit.roles)
          if (!role.cast && role.role != 'crew' && role.role != 'cast')
            role.role,
    }.toList()..sort();
    final years = <int>{
      for (final credit in all ?? const <FilmCredit>[])
        ?credit.title.releaseDate?.year,
    }.toList()..sort((a, b) => b.compareTo(a));
    return CinePage(
      controller: _scroll,
      scrollKey: const PageStorageKey('filmography'),
      slivers: [
        CineSliver(
          top: 23,
          bottom: 16,
          child: GraphHeader(
            title: 'Filmography',
            category: name,
            subtitle:
                '${visible.length} of ${all?.length ?? 0} credited titles',
            image: text(widget.person['profile_path']),
            artKind: ArtworkKind.profile,
            actions: [
              GraphLink(name, TitleRoute(person), icon: Icons.person_outline),
              if (CineLayout.widthOf(context) == CineWidth.compact &&
                  !context.select<BrowsingPreferences, bool>(
                    (p) => p.quickLogEnabled,
                  ))
                const QuickLogButton(),
            ],
          ),
        ),
        CineSliver(
          bottom: 16,
          child: GraphPanel(
            child: FutureBuilder<List<(GenreRef, String)>>(
              future: _genres,
              builder: (context, snapshot) => Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _facet<MediaKind>(
                    'Media',
                    filter.kind,
                    const [
                      (null, 'All media'),
                      (MediaKind.movie, 'Movies'),
                      (MediaKind.tv, 'TV shows'),
                    ],
                    (kind) => _select(
                      FilmographyFilter(
                        kind: kind,
                        role: filter.role,
                        genre: kind != null && filter.genre?.kind != kind
                            ? null
                            : filter.genre,
                        year: filter.year,
                        minimumVotes: filter.minimumVotes,
                        sort: filter.sort,
                      ),
                    ),
                  ),
                  _facet<String>(
                    'Role',
                    filter.role,
                    [
                      (null, 'All roles'),
                      ('cast', 'Acting'),
                      ('crew', 'All crew'),
                      for (final role in roles) (role, role),
                    ],
                    (role) => _select(
                      FilmographyFilter(
                        kind: filter.kind,
                        role: role,
                        genre: filter.genre,
                        year: filter.year,
                        minimumVotes: filter.minimumVotes,
                        sort: filter.sort,
                      ),
                    ),
                  ),
                  _facet<GenreRef>(
                    'Genre',
                    filter.genre,
                    [
                      (null, 'All genres'),
                      for (final (genre, label)
                          in snapshot.data ?? const <(GenreRef, String)>[])
                        if (filter.kind == null || genre.kind == filter.kind)
                          (genre, label),
                    ],
                    (genre) => _select(
                      FilmographyFilter(
                        kind: filter.kind,
                        role: filter.role,
                        genre: genre,
                        year: filter.year,
                        minimumVotes: filter.minimumVotes,
                        sort: filter.sort,
                      ),
                    ),
                  ),
                  _facet<int>(
                    'Year',
                    filter.year,
                    [
                      (null, 'All years'),
                      for (final year in years) (year, '$year'),
                    ],
                    (year) => _select(
                      FilmographyFilter(
                        kind: filter.kind,
                        role: filter.role,
                        genre: filter.genre,
                        year: year,
                        minimumVotes: filter.minimumVotes,
                        sort: filter.sort,
                      ),
                    ),
                  ),
                  _facet<int>(
                    'Minimum votes',
                    filter.minimumVotes,
                    [
                      (0, 'Any vote count'),
                      for (final votes in {
                        10,
                        50,
                        100,
                        500,
                        1000,
                        if (filter.minimumVotes > 0) filter.minimumVotes,
                      })
                        (votes, '$votes+ votes'),
                    ],
                    (votes) => _select(
                      FilmographyFilter(
                        kind: filter.kind,
                        role: filter.role,
                        genre: filter.genre,
                        year: filter.year,
                        minimumVotes: votes ?? 0,
                        sort: filter.sort,
                      ),
                    ),
                  ),
                  _facet<FilmSort>(
                    'Sort by',
                    filter.sort,
                    [for (final sort in FilmSort.values) (sort, sort.label)],
                    (sort) => _select(
                      FilmographyFilter(
                        kind: filter.kind,
                        role: filter.role,
                        genre: filter.genre,
                        year: filter.year,
                        minimumVotes: filter.minimumVotes,
                        sort: sort ?? FilmSort.relevance,
                      ),
                    ),
                  ),
                  if (snapshot.hasError)
                    const GraphMessage('Genre names are unavailable.'),
                  TextButton(
                    onPressed: () => _select(const FilmographyFilter()),
                    child: const Text('Clear filters'),
                  ),
                  SegmentedButton<bool>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: true,
                        label: Text('Grid'),
                        icon: Icon(Icons.grid_view_rounded),
                      ),
                      ButtonSegment(
                        value: false,
                        label: Text('List'),
                        icon: Icon(Icons.view_list_rounded),
                      ),
                    ],
                    selected: {grid},
                    onSelectionChanged: (selection) {
                      context.read<BrowsingPreferences>().setFilmographyGrid(
                        selection.single,
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
        if (visible.isEmpty)
          CineSliver(
            child: MessageState(
              message: all == null
                  ? 'Filmography metadata is unavailable.'
                  : all.isEmpty
                  ? 'TMDB lists no credited titles.'
                  : 'No credits match these filters.',
            ),
          ),
        if (visible.isNotEmpty && grid)
          CatalogueGrid(
            count: visible.length,
            extraHeight: 40,
            itemBuilder: (_, index) {
              final credit = visible[index];
              final role = filter.primaryRole(credit, department: department);
              return PosterCard(
                key: ValueKey(credit.title.key),
                media: credit.title,
                heroTag:
                    'filmography-${widget.route.personId}-${credit.title.key}',
                creditRole: role == null
                    ? 'Role unavailable'
                    : creditLabel(role),
              );
            },
          ),
        if (visible.isNotEmpty && !grid)
          SliverPadding(
            padding: EdgeInsets.symmetric(
              horizontal: CineLayout.gutterOf(context),
            ),
            sliver: SliverList.builder(
              itemCount: visible.length,
              itemBuilder: (context, index) => _FilmRow(credit: visible[index]),
            ),
          ),
      ],
    );
  }

  Widget _facet<T>(
    String label,
    T? value,
    List<(T?, String)> options,
    ValueChanged<T?> update,
  ) {
    final available = <(T?, String)>[
      ...options,
      if (!options.any((entry) => entry.$1 == value) && value != null)
        (value, 'Current selection'),
    ];
    return SizedBox(
      width: 177,
      child: DropdownButtonFormField<T>(
        key: ValueKey((label, value)),
        initialValue: value,
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: [
          for (final (value, name) in available)
            DropdownMenuItem(
              value: value,
              child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: update,
      ),
    );
  }
}

class _FilmRow extends StatelessWidget {
  const _FilmRow({required this.credit});
  final FilmCredit credit;

  @override
  Widget build(BuildContext context) {
    final item = credit.title;
    final quick = canQuickLog(context, item);
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Material(
        color: context.cine.surface,
        borderRadius: BorderRadius.circular(11),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            vertical: 7,
            horizontal: 12,
          ),
          leading: StatusThumbnail(media: item),
          title: Text(
            item.title,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          subtitle: Text(
            '${item.isMovie ? 'Film' : 'TV'} · ${item.year}'
            '${item.voteCount > 0 ? ' · ${item.rating.toStringAsFixed(1)} / 10 (${item.voteCount} votes)' : ''}'
            '\n${credit.roles.map(creditLabel).join(' · ')}',
          ),
          trailing: Icon(
            quick ? Icons.bolt_rounded : Icons.chevron_right_rounded,
            color: context.cine.accent,
          ),
          onTap: quick
              ? () => quickLog(context, item)
              : () => CineNavigation.of(context).openTitle(context, item),
        ),
      ),
    );
  }
}

class CatalogueEntityPage extends StatelessWidget {
  const CatalogueEntityPage({required this.ref, super.key});
  final EntityRef ref;

  @override
  Widget build(BuildContext context) {
    final repo = context.read<CatalogueRepository>();
    return GraphLoad<Json>(
      fullPage: true,
      load: ({required refresh}) => repo.entity(ref, refresh: refresh),
      builder: (context, data) {
        final name = text(data['name']) ?? entityLabel(ref.kind);
        final heading = GraphHeader(
          title: name,
          category: entityLabel(ref.kind),
          image: text(data['poster_path']) ?? text(data['logo_path']),
          artKind: ref.kind == EntityKind.collection
              ? ArtworkKind.poster
              : ArtworkKind.logo,
          subtitle: joined([
            ?text(data['headquarters']),
            ?text(data['origin_country']),
          ], separator: ' · '),
          actions: [
            PersonalActions(
              title: PersonalTitle(
                TitleRoute(ref),
                name,
                image: text(data['poster_path']) ?? text(data['logo_path']),
              ),
            ),
            if (website(data['homepage']) case final url?)
              ExternalLink('Official site', url),
            ExternalLink(
              'View on TMDB',
              Uri.https('www.themoviedb.org', '/${ref.kind.name}/${ref.id}'),
            ),
          ],
        );
        if (ref.kind == EntityKind.collection) {
          final parts =
              [
                for (final item in objects(data['parts']))
                  if (item['adult'] != true && (integer(item['id']) ?? 0) > 0)
                    Media.fromJson(item, forcedType: 'movie'),
              ]..sort((a, b) {
                final aDate = a.releaseDate;
                final bDate = b.releaseDate;
                if (aDate == null) {
                  return bDate == null ? a.id.compareTo(b.id) : 1;
                }
                return bDate == null ? -1 : aDate.compareTo(bDate);
              });
          return CinePage(
            scrollKey: const PageStorageKey('collection'),
            slivers: [
              CineSliver(top: 23, bottom: 16, child: heading),
              if (text(data['overview']) case final overview?)
                CineSliver(
                  bottom: 16,
                  child: GraphPanel(child: Text(overview)),
                ),
              CineSliver(
                bottom: 14,
                child: GraphHeading('Films in this collection'),
              ),
              if (parts.isNotEmpty)
                PosterGrid(heroPrefix: 'collection-${ref.id}', items: parts)
              else
                CineSliver(
                  child: MessageState(
                    message: data['parts'] is List
                        ? 'TMDB lists no titles in this collection.'
                        : 'Collection membership is unavailable.',
                  ),
                ),
            ],
          );
        }
        final parent = EntityLink.read(
          object(data['parent_company']),
          EntityKind.company,
        );
        return _AssociatedTitles(
          header: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              heading,
              if (text(data['description']) case final description?)
                GraphMessage(description),
              if (parent != null)
                GraphLink(
                  'Parent company · ${parent.name}',
                  TitleRoute(parent.ref),
                ),
            ],
          ),
          initialKind: ref.kind == EntityKind.network
              ? MediaKind.tv
              : MediaKind.movie,
          canSwitch: ref.kind != EntityKind.network,
          loader: (kind) => repo.associated(kind, entity: ref),
        );
      },
    );
  }
}

class GenrePage extends StatelessWidget {
  const GenrePage({required this.ref, super.key});
  final GenreRef ref;

  @override
  Widget build(BuildContext context) {
    final repo = context.read<CatalogueRepository>();
    return GraphLoad<List<Genre>>(
      fullPage: true,
      load: ({required refresh}) => repo.genres(ref.kind, refresh: refresh),
      builder: (context, values) {
        final genre = values.where((genre) => genre.id == ref.id).firstOrNull;
        if (genre == null) {
          return CinePage(
            slivers: [
              CineSliver(
                top: 23,
                child: GraphHeader(
                  title: 'Genre unavailable',
                  category: 'Genre',
                  subtitle:
                      'TMDB does not list this genre for ${ref.kind == MediaKind.movie ? 'movies' : 'TV shows'}.',
                ),
              ),
            ],
          );
        }
        return _AssociatedTitles(
          header: GraphHeader(
            title: genre.name,
            category: ref.kind == MediaKind.movie ? 'Movie genre' : 'TV genre',
          ),
          loader: (kind) => repo.associated(kind, genre: ref),
          initialKind: ref.kind,
        );
      },
    );
  }
}

class _AssociatedTitles extends StatefulWidget {
  const _AssociatedTitles({
    required this.header,
    required this.loader,
    required this.initialKind,
    this.canSwitch = false,
  });
  final Widget header;
  final PageLoader Function(MediaKind) loader;
  final MediaKind initialKind;
  final bool canSwitch;

  @override
  State<_AssociatedTitles> createState() => _AssociatedTitlesState();
}

class _AssociatedTitlesState extends State<_AssociatedTitles> {
  final _pages = <MediaKind, PagedController<Media>>{};
  late MediaKind _kind = widget.initialKind;
  bool _restored = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_restored || !widget.canSwitch) return;
    _restored = true;
    final saved = PageStorage.maybeOf(context)
        ?.readState(context, identifier: 'associated media');
    if (saved is MediaKind) _kind = saved;
  }

  PagedController<Media> get _current => _pages.putIfAbsent(
    _kind,
    () => PagedController<Media>()..setQuery(widget.loader(_kind)),
  );

  @override
  void dispose() {
    for (final pages in _pages.values) {
      pages.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PagedBrowseView(
    key: ValueKey(_kind),
    pages: _current,
    scrollKey: PageStorageKey('associated-${_kind.name}'),
    heroPrefix: 'associated-${_kind.name}',
    results: (items) =>
        PosterGrid(heroPrefix: 'associated-${_kind.name}', items: items),
    emptyMessage: 'TMDB lists no associated titles.',
    header: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        widget.header,
        const SizedBox(height: 18),
        const GraphHeading('Associated titles'),
        if (widget.canSwitch)
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              for (final kind in MediaKind.values)
                ChoiceChip(
                  label: Text(kind == MediaKind.movie ? 'Movies' : 'TV shows'),
                  selected: _kind == kind,
                  onSelected: (_) {
                    setState(() => _kind = kind);
                    PageStorage.maybeOf(context)?.writeState(
                      context,
                      kind,
                      identifier: 'associated media',
                    );
                  },
                ),
            ],
          ),
      ],
    ),
  );
}
