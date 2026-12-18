import 'dart:math' as math;

import 'package:provider/provider.dart';

import '../app/navigation_scope.dart';
import '../app/route_contract.dart';
import '../catalogue/catalogue_repository.dart';
import '../catalogue/entity_ref.dart';
import '../library/viewing_statistics.dart';
import '../library/personal_insights.dart';
import '../library/personal_library.dart';
import '../core/material.dart';
import '../models/media.dart';
import '../models/watchlist_item.dart';
import '../providers/watchlist_provider.dart';
import 'about.dart';
import 'device_key.dart';
import 'artwork.dart';
import 'catalogue_widgets.dart';
import 'personal_page.dart' show personalViews;
import 'personal_stats.dart';
import 'design_system.dart';
import 'viewing_status.dart';
import 'quick_log.dart';

Future<void> _remove(BuildContext context, WatchlistItem item) async {
  final library = context.read<WatchlistProvider>();
  final confirm = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Remove title?'),
      content: Text('Remove ${item.title} from your library?'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Remove'),
        ),
      ],
    ),
  );
  if (confirm != true || !context.mounted) return;
  try {
    await library.remove(item);
    if (context.mounted) _message(context, 'Removed from your library');
  } catch (_) {
    if (context.mounted) {
      _message(context, 'Unable to remove this title. Please retry.');
    }
  }
}

void _message(BuildContext context, String message) =>
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));

Future<void> _edit(BuildContext context, WatchlistItem item) async {
  if (CineLayout.widthOf(context) == CineWidth.compact) {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _EditTitle(item: item),
    );
  } else {
    await showDialog<void>(
      context: context,
      builder: (_) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 570),
          child: _EditTitle(item: item),
        ),
      ),
    );
  }
}

class _EditTitle extends StatefulWidget {
  const _EditTitle({required this.item});
  final WatchlistItem item;
  @override
  State<_EditTitle> createState() => _EditTitleState();
}

class _EditTitleState extends State<_EditTitle> {
  late final _notes = TextEditingController(text: widget.item.notes);
  late final _review = TextEditingController(text: widget.item.review);
  late WatchStatus _status = widget.item.status;
  late double? _rating = widget.item.userRating;
  late DateTime? _date = widget.item.dateWatched;
  bool _saving = false;
  bool _failed = false;

  Future<void> _chooseDate() async {
    final now = DateTime.now();
    final earliest = DateTime(1900);
    final initial = _date;
    final date = await showDatePicker(
      context: context,
      firstDate: earliest,
      lastDate: now,
      initialDate:
          initial == null || initial.isBefore(earliest) || initial.isAfter(now)
          ? now
          : initial,
    );
    if (mounted && date != null) setState(() => _date = date);
  }

  Future<void> _saveChanges() async {
    final library = context.read<WatchlistProvider>();
    final edit = (
      status: _status,
      rating: _rating,
      notes: _notes.text.trim(),
      review: _review.text.trim(),
      watchedDate: _date,
    );
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      await library.update(widget.item, edit);
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _failed = true;
        });
      }
    }
  }

  @override
  void dispose() {
    _notes.dispose();
    _review.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(
      24,
      18,
      24,
      24 + MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Edit ${widget.item.title}', style: cineDisplay(context, 29)),
        const SizedBox(height: 18),
        ViewingStatusSelector(
          title: widget.item.title,
          value: _status,
          onChanged: _saving
              ? null
              : (status) => setState(() {
                  _date = status.watchedDateFrom(_status, _date);
                  _status = status;
                }),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<double?>(
          initialValue: _rating,
          decoration: const InputDecoration(labelText: 'Personal rating'),
          isExpanded: true,
          items: [
            const DropdownMenuItem<double?>(
              value: null,
              child: Text('Not rated'),
            ),
            for (final value in {
              ...List.generate(10, (index) => (index + 1) / 2),
              ?_rating,
            })
              DropdownMenuItem<double?>(
                value: value,
                child: Text('$value / 5'),
              ),
          ],
          onChanged: _saving
              ? null
              : (rating) => setState(() => _rating = rating),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _notes,
          maxLines: 2,
          decoration: const InputDecoration(labelText: 'Notes'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _review,
          maxLines: 3,
          decoration: const InputDecoration(labelText: 'Personal review'),
        ),
        const SizedBox(height: 13),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton.icon(
              onPressed: _saving ? null : _chooseDate,
              icon: const Icon(Icons.event_outlined),
              label: Text(
                _date == null
                    ? 'Set date watched'
                    : MaterialLocalizations.of(context)
                          .formatMediumDate(_date!),
              ),
            ),
            if (_date != null)
              CineIconButton(
                label: 'Clear watched date',
                icon: Icons.close_rounded,
                onPressed: _saving ? null : () => setState(() => _date = null),
              ),
          ],
        ),
        if (_failed)
          Padding(
            padding: EdgeInsets.only(top: 14),
            child: Text(
              'Unable to save changes. Please retry.',
              style: TextStyle(color: context.cine.danger),
            ),
          ),
        const SizedBox(height: 19),
        FilledButton(
          onPressed: _saving ? null : _saveChanges,
          child: Text(_saving ? 'Saving…' : 'Save changes'),
        ),
      ],
    ),
  );
}

class MyLibraryPage extends StatefulWidget {
  const MyLibraryPage({super.key});
  @override
  State<MyLibraryPage> createState() => _MyLibraryPageState();
}

enum _LibrarySort {
  recent('Recently added'),
  title('Title A–Z'),
  rating('Personal rating'),
  date('Date watched');

  const _LibrarySort(this.label);
  final String label;

  int compare(WatchlistItem a, WatchlistItem b) {
    final result = switch (this) {
      recent => b.addedAt.compareTo(a.addedAt),
      title => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
      rating => (b.userRating ?? -1).compareTo(a.userRating ?? -1),
      date => switch ((a.dateWatched, b.dateWatched)) {
        (final left?, final right?) => right.compareTo(left),
        (null, null) => 0,
        (null, _) => 1,
        (_, null) => -1,
      },
    };
    return result == 0 ? a.key.compareTo(b.key) : result;
  }
}

enum _Shelf {
  want('Want to Watch'),
  watched('Watched'),
  unmarked('Unmarked');

  const _Shelf(this.label);
  final String label;

  bool includes(WatchStatus status) => switch (this) {
    want => status == WatchStatus.wantToWatch,
    watched => status.countsAsWatched,
    unmarked => status == WatchStatus.unmarked,
  };
}

class _MyLibraryPageState extends State<MyLibraryPage> {
  final _text = TextEditingController();
  _Shelf? _selected;
  WatchStatus? _reaction;
  String? _type;
  _LibrarySort _sort = _LibrarySort.recent;
  bool _grid = true;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final library = context.watch<WatchlistProvider>();
    final counts = library.statusCounts;
    final totals = {
      _Shelf.want: counts[WatchStatus.wantToWatch]!,
      _Shelf.watched: library.watchedCount,
      if (counts[WatchStatus.unmarked]! > 0)
        _Shelf.unmarked: counts[WatchStatus.unmarked]!,
    };
    final shelf = totals.containsKey(_selected)
        ? _selected!
        : totals.keys.firstWhere(
            (s) => totals[s]! > 0,
            orElse: () => _Shelf.want,
          );
    if (library.initialized) _selected = shelf;
    final query = _text.text.trim().toLowerCase();
    final selected = library.items
        .where((item) => shelf.includes(item.status))
        .toList();
    final movies = selected.where((item) => item.type == 'movie').length;
    final items =
        selected
            .where(
              (item) =>
                  (_type == null || item.type == _type) &&
                  (shelf != _Shelf.watched ||
                      _reaction == null ||
                      _reaction == item.status) &&
                  item.title.toLowerCase().contains(query),
            )
            .toList()
          ..sort(_sort.compare);
    return CinePage(
      scrollKey: const PageStorageKey('watchlist'),
      slivers: [
        CineSliver(
          top: 22,
          bottom: 18,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 16,
            runSpacing: 10,
            children: [
              Semantics(
                header: true,
                child: Text(
                  'My Library',
                  style: cineDisplay(
                    context,
                    CineLayout.widthOf(context) == CineWidth.compact ? 36 : 46,
                  ),
                ),
              ),
              const _LibraryLinks(),
            ],
          ),
        ),
        if (!library.initialized)
          CineSliver(child: _libraryState(library))
        else ...[
          CineSliver(
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: context.cine.outline)),
              ),
              child: Wrap(
                spacing: 18,
                children: [
                  for (final entry in totals.entries)
                    _ShelfTab(
                      shelf: entry.key,
                      count: entry.value,
                      active: entry.key == shelf,
                      onTap: () => setState(() {
                        _selected = entry.key;
                        _reaction = null;
                      }),
                    ),
                ],
              ),
            ),
          ),
          if (shelf == _Shelf.watched)
            CineSliver(
              top: 14,
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final status in [
                    null,
                    ...WatchStatus.values.where((s) => s.countsAsWatched),
                  ])
                    ChoiceChip(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 6,
                      ),
                      labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                      showCheckmark: false,
                      avatar: status == null
                          ? null
                          : ExcludeSemantics(
                              child: ViewingStatusIcon(status, size: 17),
                            ),
                      label: Text(status?.label ?? 'All'),
                      selected: _reaction == status,
                      onSelected: (_) => setState(() => _reaction = status),
                    ),
                ],
              ),
            ),
          CineSliver(
            top: 14,
            bottom: 18,
            child: _toolbar(movies, selected.length - movies),
          ),
          if (items.isEmpty)
            CineSliver(
              child: MessageState(
                icon: Icons.bookmarks_outlined,
                message: selected.isNotEmpty
                    ? 'No saved titles match these filters.'
                    : shelf == _Shelf.want
                    ? 'Long press a poster or use its menu to add a title to Want to Watch.'
                    : 'Mark a title Watched, Liked It or Loved It to see it here.',
              ),
            )
          else if (_grid)
            CatalogueGrid(
              count: items.length,
              extraHeight: 8,
              itemBuilder: (_, index) => _LibraryCard(
                key: ValueKey(items[index].key),
                item: items[index],
                grid: true,
              ),
            )
          else
            SliverPadding(
              padding: EdgeInsets.symmetric(
                horizontal: CineLayout.gutterOf(context),
              ),
              sliver: SliverList.builder(
                itemCount: items.length,
                itemBuilder: (_, index) => _LibraryCard(
                  key: ValueKey(items[index].key),
                  item: items[index],
                  grid: false,
                ),
              ),
            ),
        ],
      ],
    );
  }

  Widget _toolbar(int movies, int shows) => LayoutBuilder(
    builder: (context, box) {
      final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
      final wide = box.maxWidth > 825 * math.max(1, scale);
      final search = TextField(
        controller: _text,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          hintText: 'Search this shelf',
          prefixIcon: Icon(Icons.search_rounded, color: context.cine.muted),
          suffixIcon: _text.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Clear library search',
                  onPressed: () => setState(_text.clear),
                  icon: const Icon(Icons.close_rounded),
                ),
        ),
      );

      final controls = _mediaFilters(movies, shows);
      final actions = _viewActions();
      if (wide) {
        return Row(
          children: [
            Expanded(child: controls),
            const SizedBox(width: 12),
            SizedBox(width: 280, child: search),
            const SizedBox(width: 10),
            actions,
          ],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (box.maxWidth < 310 * scale) ...[
            search,
            actions,
          ] else
            Row(
              children: [
                Expanded(child: search),
                actions,
              ],
            ),
          const SizedBox(height: 8),
          controls,
        ],
      );
    },
  );

  Widget _mediaFilters(int movies, int shows) => Wrap(
    spacing: 6,
    runSpacing: 6,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      for (final (type, label) in [
        (null, 'All media'),
        ('movie', 'Movies · $movies'),
        ('tv', 'TV shows · $shows'),
      ])
        ChoiceChip(
          label: Text(label),
          selected: _type == type,
          showCheckmark: false,
          onSelected: (_) => setState(() => _type = type),
        ),
    ],
  );

  Widget _viewActions() => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      PopupMenuButton<_LibrarySort>(
        tooltip: 'Sort by ${_sort.label}',
        icon: const Icon(Icons.sort_rounded),
        onSelected: (value) => setState(() => _sort = value),
        itemBuilder: (_) => [
          for (final sort in _LibrarySort.values)
            CheckedPopupMenuItem(
              value: sort,
              checked: sort == _sort,
              child: Text(sort.label),
            ),
        ],
      ),
      for (final grid in [true, false])
        IconButton(
          tooltip: grid ? 'Grid view' : 'List view',
          isSelected: _grid == grid,
          icon: Icon(grid ? Icons.grid_view_rounded : Icons.view_list_rounded),
          style: IconButton.styleFrom(
            backgroundColor: _grid == grid
                ? context.cine.elevated
                : Colors.transparent,
            foregroundColor: _grid == grid
                ? context.cine.accent
                : context.cine.muted,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          onPressed: () => setState(() => _grid = grid),
        ),
    ],
  );
}

class _ShelfTab extends StatelessWidget {
  const _ShelfTab({
    required this.shelf,
    required this.count,
    required this.active,
    required this.onTap,
  });
  final _Shelf shelf;
  final int count;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: active,
    child: DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: active ? context.cine.accent : Colors.transparent,
            width: 3,
          ),
        ),
      ),
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 2),
          minimumSize: const Size(0, 48),
          foregroundColor: active ? context.cine.ink : context.cine.muted,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                shelf.label,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                ),
              ),
            ),
            const SizedBox(width: 7),
            DecoratedBox(
              decoration: BoxDecoration(
                color: active ? context.cine.accent : context.cine.elevated,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                child: Text(
                  '$count',
                  style: TextStyle(
                    color: active ? context.cine.onAccent : context.cine.muted,
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _LibraryLinks extends StatelessWidget {
  const _LibraryLinks();

  @override
  Widget build(BuildContext context) {
    final personal = context.watch<PersonalLibrary?>() != null;
    final compact = CineLayout.widthOf(context) == CineWidth.compact;
    void open(PersonalView view) =>
        CineNavigation.of(context)
            .open(context, PersonalRoute(view), label: personalViews[view]);
    return SizedBox(
      width: compact ? double.infinity : null,
      child: Wrap(
        alignment: compact ? WrapAlignment.spaceBetween : WrapAlignment.start,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: compact ? 1 : 6,
        children: [
          for (final (view, label, icon) in [
            if (personal) ...[
              (PersonalView.diary, 'Diary', Icons.auto_stories_outlined),
              (PersonalView.lists, 'Lists', Icons.playlist_play_rounded),
              (PersonalView.progress, 'TV progress', Icons.live_tv_rounded),
            ],
            (null, 'Statistics', Icons.bar_chart_rounded),
          ])
            TextButton(
              style: TextButton.styleFrom(
                foregroundColor: context.cine.ink,
                padding: EdgeInsets.all(compact ? 6 : 10),
              ),
              onPressed: () => view == null
                  ? CineNavigation.of(context).select(context, AppTab.stats)
                  : open(view),
              child: Flex(
                direction: compact ? Axis.vertical : Axis.horizontal,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 20, color: context.cine.accent),
                  SizedBox(width: 7, height: compact ? 4 : 0),
                  Text(label, style: TextStyle(fontSize: compact ? 12 : 14)),
                ],
              ),
            ),
          if (personal || compact)
            PopupMenuButton<PersonalView?>(
              tooltip: 'More library options',
              icon: const Icon(Icons.more_horiz_rounded),
              onSelected: (view) {
                if (view != null) open(view);
              },
              itemBuilder: (_) => [
                if (personal)
                  for (final view in [
                    PersonalView.favorites,
                    PersonalView.recent,
                    PersonalView.data,
                  ])
                    PopupMenuItem(
                      value: view,
                      child: Text(personalViews[view]!),
                    ),
                if (DeviceKey.enabled)
                  PopupMenuItem(
                    onTap: () => showDialog<void>(
                      context: context,
                      builder: (dialog) => DeviceKey(
                        onDone: () => Navigator.pop(dialog),
                      ),
                    ),
                    child: const Text('TMDB API key'),
                  ),
                if (compact)
                  PopupMenuItem(
                    onTap: () => showCineAbout(context),
                    child: const Text('About CineVault'),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _LibraryCard extends StatelessWidget {
  const _LibraryCard({required this.item, required this.grid, super.key});
  final WatchlistItem item;
  final bool grid;

  @override
  Widget build(BuildContext context) {
    final media = Media(
      id: item.id,
      type: item.type,
      title: item.title,
      posterPath: item.posterPath,
      genres: item.genres,
      genreIds: item.genreIds,
      originalLanguage: item.originalLanguage,
      rating: item.rating,
    );
    final options = PopupMenuButton<bool>(
      tooltip: 'Options for ${item.title}',
      icon: Icon(Icons.more_horiz_rounded, color: context.cine.muted),
      onSelected: (edit) =>
          edit ? _edit(context, item) : _remove(context, item),
      itemBuilder: (_) => const [
        PopupMenuItem(value: true, child: Text('Edit')),
        PopupMenuItem(value: false, child: Text('Remove')),
      ],
    );
    final info = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          item.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 3),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(text: media.isMovie ? 'Movie' : 'TV show'),
              if (!grid)
                TextSpan(
                  text: '  ·  ${item.status.label}',
                  style: TextStyle(color: item.status.color(context)),
                ),
              if (item.userRating != null)
                TextSpan(
                  text: '  ·  ${item.userRating}/5',
                  style: TextStyle(color: context.cine.gold),
                ),
            ],
          ),
          maxLines: grid ? 1 : 3,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: context.cine.muted, fontSize: 12),
        ),
      ],
    );
    final tag = 'library-${media.key}';
    final quick = canQuickLog(context, media);
    void open() {
      if (quick) {
        quickLog(context, media);
      } else {
        CineNavigation.of(context)
            .openTitle(context, media, heroTag: grid ? tag : null);
      }
    }

    if (grid) {
      return Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(13),
          onTap: open,
          child: Column(
            children: [
              AspectRatio(
                aspectRatio: 2 / 3,
                child: StatusPoster(
                  media: media,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(13),
                    child: sharedArt(
                      context,
                      tag,
                      CineArt(path: media.posterPath),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 7),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: info),
                  options,
                ],
              ),
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Material(
        color: context.cine.surface,
        borderRadius: BorderRadius.circular(13),
        child: InkWell(
          onTap: open,
          borderRadius: BorderRadius.circular(13),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                SizedBox(
                  width: 64,
                  height: 96,
                  child: StatusPoster(
                    media: media,
                    small: true,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: CineArt(path: media.posterPath),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(child: info),
                if (CineLayout.widthOf(context) != CineWidth.compact)
                  TextButton.icon(
                    onPressed: () => _edit(context, item),
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('Edit'),
                  ),
                options,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Widget _libraryState(WatchlistProvider library) => library.openFailed
    ? MessageState(
        message: 'Unable to open your local watchlist.',
        onRetry: library.initialize,
      )
    : const CineSkeleton(height: 110);

class StatisticsPage extends StatelessWidget {
  const StatisticsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final library = context.watch<WatchlistProvider>();
    return CinePage(
      scrollKey: const PageStorageKey('statistics'),
      slivers: [
        const CineSliver(
          top: 24,
          bottom: 23,
          child: CineHeading(
            'Statistics',
            subtitle: 'Your library and viewing activity.',
          ),
        ),
        if (!library.initialized)
          CineSliver(child: _libraryState(library))
        else ...[
          CineSliver(bottom: 18, child: _TitleStatistics(library: library)),
          CineSliver(child: _AchievementPanel(library: library)),
          const CineSliver(top: 20, child: PersonalStatsPanels()),
        ],
      ],
    );
  }
}

class _TitleStatistics extends StatefulWidget {
  const _TitleStatistics({required this.library});
  final WatchlistProvider library;

  @override
  State<_TitleStatistics> createState() => _TitleStatisticsState();
}

class _TitleStatisticsState extends State<_TitleStatistics> {
  late final _genres = _loadGenres();

  Future<Map<GenreRef, String>> _loadGenres() async {
    final repo = context.read<CatalogueRepository>();
    final result = <GenreRef, String>{};
    await Future.wait(
      MediaKind.values.map((kind) async {
        try {
          for (final genre in await repo.genres(kind)) {
            result[(kind: kind, id: genre.id)] = genre.name;
          }
        } catch (_) {
          // Names already in local snapshots still work offline.
        }
      }),
    );
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final personal = context.watch<PersonalLibrary?>()?.state;
    final items = widget.library.items;
    final needsGenres = items.any(
      (e) =>
          e.status.countsAsWatched &&
          e.genres.isEmpty &&
          (e.genreIds.isNotEmpty || personal != null),
    );
    return FutureBuilder(
      future: needsGenres ? _genres : null,
      builder: (context, snapshot) {
        final stats = ViewingStatistics(
          items,
          personal: personal,
          genreNames: snapshot.data ?? const {},
        );
        return LayoutBuilder(
          builder: (_, box) {
            final wide = box.maxWidth >= 700;
            final width = wide ? (box.maxWidth - 16) / 2 : box.maxWidth;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Totals(stats),
                const SizedBox(height: 18),
                Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  children: [
                    for (final panel in [
                      _Activity(library: widget.library),
                      _Breakdown(
                        'Genres',
                        stats.genres,
                        context.cine.liked,
                        stats.withGenre,
                        stats.watched,
                      ),
                      _Breakdown(
                        'Release years',
                        stats.years,
                        context.cine.accent,
                        stats.years.values.fold(0, (a, b) => a + b),
                        stats.watched,
                      ),
                      _Breakdown(
                        'Original languages',
                        stats.languages,
                        context.cine.loved,
                        stats.languages.values.fold(0, (a, b) => a + b),
                        stats.watched,
                      ),
                    ])
                      SizedBox(width: width, child: panel),
                  ],
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _Totals extends StatelessWidget {
  const _Totals(this.stats);
  final ViewingStatistics stats;

  @override
  Widget build(BuildContext context) => CinePanel(
    child: LayoutBuilder(
      builder: (_, box) {
        final columns = box.maxWidth >= 815
            ? 6
            : box.maxWidth >= 445
            ? 3
            : 2;
        return Wrap(
          runSpacing: 18,
          spacing: 10,
          children: [
            for (final (label, count, icon) in [
              (
                'Unique watched',
                stats.watched,
                const ViewingStatusIcon(WatchStatus.watched),
              ),
              (
                'Movies',
                stats.movies,
                Icon(
                  Icons.movie_creation_outlined,
                  color: context.cine.watched,
                  size: 20,
                ),
              ),
              (
                'TV shows',
                stats.shows,
                Icon(Icons.tv_rounded, color: context.cine.watched, size: 20),
              ),
              (
                'Liked It',
                stats.liked,
                const ViewingStatusIcon(WatchStatus.likedIt),
              ),
              (
                'Loved It',
                stats.loved,
                const ViewingStatusIcon(WatchStatus.lovedIt),
              ),
              (
                'Want to Watch',
                stats.want,
                const ViewingStatusIcon(WatchStatus.wantToWatch),
              ),
            ])
              SizedBox(
                width: (box.maxWidth - 10 * (columns - 1)) / columns,
                child: Semantics(
                  label: '$label · $count',
                  excludeSemantics: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          icon,
                          const SizedBox(width: 9),
                          Flexible(
                            child: Text(
                              '$count',
                              style: cineDisplay(context, 33),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        label,
                        style: TextStyle(
                          color: context.cine.muted,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}

class _Breakdown extends StatelessWidget {
  const _Breakdown(
    this.heading,
    this.counts,
    this.color,
    this.known,
    this.total,
  );
  final String heading;
  final Map<String, int> counts;
  final Color color;
  final int known;
  final int total;

  @override
  Widget build(BuildContext context) {
    final ranked = counts.entries.toList()
      ..sort((a, b) {
        final order = b.value.compareTo(a.value);
        return order == 0 ? a.key.compareTo(b.key) : order;
      });
    return CinePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(heading, style: cineDisplay(context, 25)),
          const SizedBox(height: 8),
          Text(
            total == 0
                ? 'Mark titles watched to see trends.'
                : '${ranked.length > 5 ? "Top 5 · " : ""}$known of $total watched titles with data',
            style: TextStyle(color: context.cine.muted),
          ),
          for (final entry in ranked.take(5)) ...[
            const SizedBox(height: 13),
            Row(
              children: [
                Expanded(child: Text(entry.key)),
                Text(
                  '${entry.value}',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 5),
            ExcludeSemantics(
              child: LinearProgressIndicator(
                value: entry.value / total,
                color: color,
                backgroundColor: context.cine.elevated,
                minHeight: 5,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Activity extends StatelessWidget {
  const _Activity({required this.library});
  final WatchlistProvider library;

  @override
  Widget build(BuildContext context) {
    final events = library.activityByDay;
    final personal = context.watch<PersonalLibrary?>();
    final records = personal != null && personal.ready
        ? context.read<PersonalInsights>().statistics(
            personal.state,
            library.items,
          )
        : null;
    final count = events.values.fold(0, (sum, item) => sum + item);
    final now = DateTime.now();
    final dates = List.generate(
      28,
      (index) => DateTime(now.year, now.month, now.day - 27 + index),
    );
    final locale = MaterialLocalizations.of(context);
    final monthCounts = <DateTime, int>{};
    for (final entry in events.entries) {
      final month = DateTime(entry.key.year, entry.key.month);
      monthCounts[month] = (monthCounts[month] ?? 0) + entry.value;
    }
    final peak = monthCounts.entries.fold<MapEntry<DateTime, int>?>(
      null,
      (best, current) =>
          best == null || current.value > best.value ? current : best,
    );
    return CinePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Viewing activity', style: cineDisplay(context, 25)),
          const SizedBox(height: 8),
          Text(
            '$count ${count == 1 ? 'title' : 'titles'} with a recorded watch date',
            style: TextStyle(color: context.cine.muted),
          ),
          if (peak != null)
            Padding(
              padding: const EdgeInsets.only(top: 7),
              child: Text(
                'Most active month · ${locale.formatMonthYear(peak.key)} (${peak.value})',
              ),
            ),
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (_, box) {
              final columns = box.maxWidth >= 370 ? 14 : 7;
              final size = (box.maxWidth - (columns - 1) * 4) / columns;
              return Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  for (final date in dates)
                    Tooltip(
                      message:
                          '${locale.formatMediumDate(date)} · ${events[date] ?? 0} watched',
                      child: Container(
                        width: size,
                        height: math.min(size, 32),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(5),
                          color: events[date] == null
                              ? context.cine.elevated
                              : Color.lerp(
                                  context.cine.accent,
                                  context.cine.watched,
                                  ((events[date] ?? 0) / 3).clamp(0, 1),
                                ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 10),
          Text(
            'Last 28 days · ${dates.fold<int>(0, (total, day) => total + (events[day] ?? 0))} watched',
            style: TextStyle(color: context.cine.muted, fontSize: 12),
          ),
          if (records != null) ...[
            Divider(height: 30, color: context.cine.outline),
            Wrap(
              spacing: 24,
              runSpacing: 8,
              children: [
                for (final (label, count) in [
                  ('Repeat viewings', records.repeats),
                  ('Episodes watched', records.episodes),
                ])
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('$count', style: cineDisplay(context, 22)),
                      Text(
                        label,
                        style: TextStyle(
                          color: context.cine.muted,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _AchievementPanel extends StatelessWidget {
  const _AchievementPanel({required this.library});
  final WatchlistProvider library;

  @override
  Widget build(BuildContext context) {
    final unlocked = library.unlockedAchievements;
    return CinePanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Achievements', style: cineDisplay(context, 25)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (id, label) in const [
                ('first-watch', 'First Watch'),
                ('ten-watched', '10 Titles Watched'),
                ('genre-explorer', 'Genre Explorer'),
                ('movie-marathon', 'Movie Marathon'),
                ('tv-completion', 'TV Explorer'),
              ])
                Chip(
                  avatar: Icon(
                    unlocked.contains(id)
                        ? Icons.emoji_events_outlined
                        : Icons.lock_outline,
                    color: unlocked.contains(id)
                        ? context.cine.gold
                        : context.cine.muted,
                    size: 16,
                  ),
                  label: Text(label),
                ),
            ],
          ),
          if (library.achievementsNeedRetry)
            MessageState(
              message: 'Some achievements could not be updated.',
              onRetry: library.initialize,
            ),
        ],
      ),
    );
  }
}
