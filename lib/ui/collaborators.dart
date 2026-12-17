import '../app/navigation_scope.dart';
import '../app/route_contract.dart';
import '../catalogue/artwork_policy.dart';
import '../catalogue/entity_ref.dart';
import '../catalogue/people.dart';
import '../core/material.dart';
import 'artwork.dart';
import 'catalogue_widgets.dart';
import 'design_system.dart';
import 'graph_widgets.dart';
import 'people_explorer.dart';

class Collaborators extends StatefulWidget {
  const Collaborators({required this.scan, super.key});
  final CollaborationScan scan;

  @override
  State<Collaborators> createState() => _CollaboratorsState();
}

typedef _Selection = ({
  Profession? profession,
  MediaKind? kind,
  int? expanded,
  int limit,
});

class _CollaboratorsState extends State<Collaborators> {
  _Selection _view = (profession: null, kind: null, expanded: null, limit: 12);
  bool _restored = false;

  @override
  void initState() {
    super.initState();
    if (widget.scan.checked + widget.scan.failed == 0) widget.scan.loadMore();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_restored) return;
    _restored = true;
    final stored = PageStorage.maybeOf(context)
        ?.readState(context, identifier: 'collaborators');
    if (stored is _Selection) _view = stored;
  }

  void _update(
    Profession? profession,
    MediaKind? kind, {
    int? expanded,
    int limit = 12,
  }) {
    setState(
      () => _view = (
        profession: profession,
        kind: kind,
        expanded: expanded,
        limit: limit,
      ),
    );
    PageStorage.maybeOf(context)
        ?.writeState(context, _view, identifier: 'collaborators');
  }

  @override
  Widget build(BuildContext context) {
    final scan = widget.scan;
    return ListenableBuilder(
      listenable: scan,
      builder: (context, _) {
        final rows = scan.ranked(
          profession: _view.profession,
          kind: _view.kind,
        );
        final status = scan.complete ? 'Complete' : 'Partial results';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GraphPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 12,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        '$status · ${scan.checked} of ${scan.total} productions',
                        style: TextStyle(
                          color: context.cine.accent,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (!scan.busy && scan.remaining > 0)
                        OutlinedButton.icon(
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('Check more credits'),
                          onPressed: scan.loadMore,
                        ),
                      if (scan.failed > 0)
                        TextButton(
                          onPressed: scan.busy
                              ? null
                              : () => scan.loadMore(retry: true),
                          child: Text('Retry ${scan.failed} unavailable'),
                        ),
                    ],
                  ),
                  if (!scan.complete)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: LinearProgressIndicator(
                        value: scan.checked / scan.total,
                        semanticsLabel: 'Production credits checked',
                      ),
                    ),
                  Text(
                    'Ranked by shared titles. A series counts once, even across different episodes.',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final (kind, label) in const [
                        (null, 'All media'),
                        (MediaKind.movie, 'Movies'),
                        (MediaKind.tv, 'TV shows'),
                      ])
                        ChoiceChip(
                          label: Text(label),
                          selected: kind == _view.kind,
                          onSelected: (_) => _update(_view.profession, kind),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ProfessionChips(
                    value: _view.profession,
                    onChanged: (value) => _update(value, _view.kind),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (rows.isEmpty)
              GraphMessage(
                scan.busy
                    ? 'Checking cast and crew…'
                    : scan.complete
                    ? 'No matching collaborators.'
                    : 'No matches in the credits checked so far.',
              ),
            for (final row in rows.take(_view.limit))
              Padding(
                key: ValueKey(row.person.ref),
                padding: const EdgeInsets.only(bottom: 9),
                child: _CollaboratorRow(
                  row: row,
                  expanded: _view.expanded == row.person.ref.id,
                  onExpand: () => _update(
                    _view.profession,
                    _view.kind,
                    expanded: _view.expanded == row.person.ref.id
                        ? null
                        : row.person.ref.id,
                    limit: _view.limit,
                  ),
                ),
              ),
            if (rows.length > _view.limit)
              Center(
                child: OutlinedButton(
                  onPressed: () => _update(
                    _view.profession,
                    _view.kind,
                    limit: _view.limit + 12,
                    expanded: _view.expanded,
                  ),
                  child: Text(
                    'Show more people · ${rows.length - _view.limit} remaining',
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _CollaboratorRow extends StatelessWidget {
  const _CollaboratorRow({
    required this.row,
    required this.expanded,
    required this.onExpand,
  });
  final Collaborator row;
  final bool expanded;
  final VoidCallback onExpand;

  @override
  Widget build(BuildContext context) {
    final person = row.person;
    final id = person.ref.id;
    final tag = 'collaborator-$id';
    final count = row.shared.length;
    final label = '$count shared ${count == 1 ? 'title' : 'titles'}';
    void open() => CineNavigation.of(context).open(
      context,
      TitleRoute(person.ref),
      label: person.name,
      heroTag: person.image == null ? null : tag,
      artwork: person.image,
    );
    final titles = TextButton.icon(
      icon: Icon(expanded ? Icons.expand_less : Icons.expand_more),
      label: Text(label),
      onPressed: onExpand,
    );
    return Material(
      color: context.cine.surface,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          InkWell(
            onTap: open,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: LayoutBuilder(
                builder: (context, box) {
                  final narrow =
                      box.maxWidth < 510 ||
                      MediaQuery.textScalerOf(context).scale(14) > 20;
                  return Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: SizedBox(
                          width: narrow ? 62 : 72,
                          height: narrow ? 90 : 102,
                          child: person.image == null
                              ? ColoredBox(
                                  color: context.cine.elevated,
                                  child: Icon(
                                    Icons.person_outline,
                                    size: 32,
                                    color: context.cine.muted,
                                  ),
                                )
                              : sharedArt(
                                  context,
                                  tag,
                                  CineArt(
                                    path: person.image,
                                    kind: ArtworkKind.profile,
                                  ),
                                ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              person.name,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text(
                              row.jobs.take(3).join(' · '),
                              style: Theme.of(context).textTheme.bodyMedium,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (narrow) titles,
                          ],
                        ),
                      ),
                      if (!narrow) titles,
                      Icon(Icons.chevron_right, color: context.cine.muted),
                    ],
                  );
                },
              ),
            ),
          ),
          if (expanded)
            Padding(
              padding: const EdgeInsets.all(14),
              child: PosterShelf(
                title: 'Shared productions',
                shelfId: 'shared-$id',
                items: row.shared,
              ),
            ),
        ],
      ),
    );
  }
}
