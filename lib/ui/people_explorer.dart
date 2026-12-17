import 'package:provider/provider.dart';

import '../app/navigation_scope.dart';
import '../app/route_contract.dart';
import '../catalogue/catalogue_repository.dart';
import '../catalogue/knowledge_models.dart';
import '../catalogue/paged_controller.dart';
import '../catalogue/people.dart';
import '../core/material.dart';
import 'catalogue_widgets.dart';
import 'design_system.dart';
import 'graph_widgets.dart';

class PeopleExplorer extends StatefulWidget {
  const PeopleExplorer({required this.route, super.key});
  final PeopleRoute route;

  @override
  State<PeopleExplorer> createState() => _PeopleExplorerState();
}

class _PeopleExplorerState extends State<PeopleExplorer> {
  final _pages = PagedController<SearchHit>();
  final _scroll = ScrollController();
  late final _text = TextEditingController(text: widget.route.query);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(PeopleExplorer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.route.uri == widget.route.uri) return;
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (_text.text.trim() != widget.route.query) {
      _text.text = widget.route.query;
    }
    _load(typing: oldWidget.route.query != widget.route.query);
  }

  void _load({bool typing = false}) {
    final repo = context.read<CatalogueRepository>();
    final route = widget.route;
    _pages.setQuery(
      (page, {required refresh}) => repo.people(
        route.query,
        route.profession,
        page: page,
        refresh: refresh,
      ),
      debounce: typing && route.query.isNotEmpty
          ? const Duration(milliseconds: 340)
          : Duration.zero,
    );
  }

  void _apply(Profession? value) {
    CineNavigation.of(context).replace(
      context,
      PeopleRoute(query: _text.text.trim(), profession: value),
    );
  }

  @override
  void dispose() {
    _text.dispose();
    _pages.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final route = widget.route;
    final profession = route.profession;
    final compact = CineLayout.widthOf(context) == CineWidth.compact;
    final crew = profession != null && profession != Profession.acting;
    return PagedBrowseView<SearchHit>(
      pages: _pages,
      scroll: _scroll,
      scrollKey: const PageStorageKey('people'),
      heroPrefix: 'people',
      scanSparsePages: profession != null,
      emptyMessage: 'No people found. Try another name or profession.',
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (compact)
                BackButton(
                  onPressed: () => CineNavigation.of(context).back(context),
                ),
              Expanded(
                child: Text(
                  'People',
                  style: cineDisplay(context, compact ? 35 : 46),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: TextField(
              controller: _text,
              textInputAction: TextInputAction.search,
              onChanged: (_) => _apply(profession),
              decoration: InputDecoration(
                hintText: 'Search people by name',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: route.query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear name',
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _text.clear();
                          _apply(profession);
                        },
                      ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          ProfessionChips(value: profession, onChanged: _apply),
          const SizedBox(height: 12),
          Text(
            route.query.isNotEmpty
                ? profession == null
                      ? 'Matching names'
                      : 'Matching names by primary department'
                : crew
                ? 'Credited on top-rated movies'
                : 'Popular now',
            style: cineLabel(context, color: context.cine.gold),
          ),
        ],
      ),
      results: (items) => CatalogueGrid(
        count: items.length,
        itemBuilder: (_, index) => EntityResultCard(link: items[index].entity!),
      ),
    );
  }
}

class ProfessionChips extends StatelessWidget {
  const ProfessionChips({
    required this.value,
    required this.onChanged,
    super.key,
  });
  final Profession? value;
  final ValueChanged<Profession?> onChanged;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 7,
    runSpacing: 4,
    children: [
      for (final option in [null, ...Profession.values])
        ChoiceChip(
          label: Text(option?.label ?? 'All'),
          selected: value == option,
          showCheckmark: false,
          onSelected: (_) => onChanged(option),
        ),
    ],
  );
}
