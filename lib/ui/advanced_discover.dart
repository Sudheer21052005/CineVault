import 'package:provider/provider.dart';

import '../app/navigation_scope.dart';
import '../app/route_contract.dart';
import '../catalogue/catalogue_repository.dart';
import '../catalogue/entity_ref.dart';
import '../catalogue/paged_controller.dart';
import '../core/material.dart';
import '../models/media.dart';
import '../providers/browsing_preferences.dart';
import 'catalogue_widgets.dart';
import 'design_system.dart';
import 'discovery_filters.dart';
import 'quick_log.dart';

class AdvancedDiscoverPage extends StatefulWidget {
  const AdvancedDiscoverPage({required this.route, super.key});
  final AdvancedRoute route;

  @override
  State<AdvancedDiscoverPage> createState() => _AdvancedDiscoverPageState();
}

class _AdvancedDiscoverPageState extends State<AdvancedDiscoverPage> {
  final _pages = PagedController<Media>();
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(AdvancedDiscoverPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.route.uri == widget.route.uri) return;
    if (_scroll.hasClients) _scroll.jumpTo(0);
    final previous = oldWidget.route.filters.update({'viewing': null});
    final next = widget.route.filters.update({'viewing': null});
    if (AdvancedRoute(previous).uri != AdvancedRoute(next).uri) _load();
  }

  void _load() {
    final repo = context.read<CatalogueRepository>();
    final filters = widget.route.filters;
    _pages.setQuery(
      (page, {required refresh}) =>
          repo.discover(filters, page: page, refresh: refresh),
    );
  }

  void _apply(DiscoveryQuery value) =>
      CineNavigation.of(context).replace(context, AdvancedRoute(value));

  @override
  void dispose() {
    _pages.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = widget.route.filters;
    final compact = CineLayout.widthOf(context) == CineWidth.compact;
    final quick = context.select<BrowsingPreferences, bool>(
      (p) => p.quickLogEnabled,
    );
    return PagedBrowseView(
      pages: _pages,
      localFilter: LocalTitleFilter.watch(context, query),
      scroll: _scroll,
      scrollKey: const PageStorageKey('advanced-discover'),
      heroPrefix: 'advanced',
      emptyMessage: 'No titles match these filters.',
      results: (items) => PosterGrid(
        items: items,
        heroPrefix: 'advanced',
        showDate:
            query.availability != Availability.all ||
            query.from != null ||
            query.until != null ||
            query.sort == CatalogueSort.release ||
            query.sort == CatalogueSort.oldest,
      ),
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (compact)
            Row(
              children: [
                BackButton(
                  onPressed: () => CineNavigation.of(context).back(context),
                ),
                const Spacer(),
                if (!quick)
                  QuickLogButton(
                    compact: MediaQuery.textScalerOf(context).scale(14) > 20,
                  ),
              ],
            ),
          CineHeading(
            widget.route.title,
            subtitle: widget.route.upcoming
                ? 'Expected dates may change.'
                : null,
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SegmentedButton<MediaKind>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: MediaKind.movie, label: Text('Movies')),
                  ButtonSegment(value: MediaKind.tv, label: Text('TV Shows')),
                ],
                selected: {query.kind},
                onSelectionChanged: (values) =>
                    _apply(query.forKind(values.single)),
              ),
              FilledButton.icon(
                icon: const Icon(Icons.tune_rounded, size: 18),
                label: const Text('Filters'),
                onPressed: () async {
                  final result = await showDiscoveryFilters(context, query);
                  if (mounted && result != null) _apply(result);
                },
              ),
              PopupMenuButton<CatalogueSort>(
                tooltip: 'Sort results',
                initialValue: query.sort,
                onSelected: (value) =>
                    _apply(query.update({'sort': value.name})),
                itemBuilder: (_) => [
                  for (final value in CatalogueSort.values)
                    PopupMenuItem(value: value, child: Text(value.label)),
                ],
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.sort_rounded,
                        color: context.cine.muted,
                        size: 19,
                      ),
                      const SizedBox(width: 7),
                      Flexible(child: Text(query.sort.label)),
                      Icon(Icons.arrow_drop_down, color: context.cine.muted),
                    ],
                  ),
                ),
              ),
            ],
          ),
          DiscoverySummary(filters: query, onChanged: _apply),
        ],
      ),
    );
  }
}
