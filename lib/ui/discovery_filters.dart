import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../catalogue/catalogue_repository.dart';
import '../catalogue/entity_ref.dart';
import '../core/material.dart';
import 'design_system.dart';

Future<DiscoveryQuery?> showDiscoveryFilters(
  BuildContext context,
  DiscoveryQuery initial,
) {
  final compact = CineLayout.widthOf(context) == CineWidth.compact;
  final form = _DiscoveryForm(initial: initial);
  if (compact) {
    return showModalBottomSheet<DiscoveryQuery>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: context.cine.surface,
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: FractionallySizedBox(heightFactor: .96, child: form),
      ),
    );
  }
  return showDialog<DiscoveryQuery>(
    context: context,
    builder: (_) => Dialog(
      backgroundColor: context.cine.surface,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760, maxHeight: 840),
        child: form,
      ),
    ),
  );
}

String _availability(Availability value) => switch (value) {
  Availability.all => 'All',
  Availability.released => 'Released',
  Availability.upcoming => 'Upcoming',
};

/// Resolve names separately from the URL so a shared link needs only stable IDs.
class DiscoverySummary extends StatefulWidget {
  const DiscoverySummary({
    required this.filters,
    required this.onChanged,
    this.showKind = false,
    super.key,
  });
  final DiscoveryQuery filters;
  final ValueChanged<DiscoveryQuery> onChanged;
  final bool showKind;

  @override
  State<DiscoverySummary> createState() => _DiscoverySummaryState();
}

class _DiscoverySummaryState extends State<DiscoverySummary> {
  late final repo = context.read<CatalogueRepository>();
  final _names = <String, String>{};

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(DiscoverySummary oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.filters != widget.filters) _resolve();
  }

  Future<void> _resolve() async {
    final q = widget.filters;
    final kind = q.kind;
    Future<void> fetch(bool countries) async {
      try {
        _names.addAll(await repo.origins(countries: countries));
      } catch (_) {
        // ISO codes remain usable without the dictionary.
      }
    }

    if (q.language != null && !_names.containsKey(q.language)) {
      fetch(false).then((_) => _refresh());
    }
    if (q.country != null && !_names.containsKey(q.country)) {
      fetch(true).then((_) => _refresh());
    }
    if (q.genres.any((id) => !_names.containsKey('$kind-$id'))) {
      try {
        for (final genre in await repo.genres(kind)) {
          _names['$kind-${genre.id}'] = genre.name;
        }
        _refresh();
      } catch (_) {
        // Keep selected genre IDs removable when offline.
      }
    }
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.filters;
    Widget chip(String label, Map<String, String?> remove) => InputChip(
      label: Text(label),
      deleteButtonTooltipMessage: 'Remove $label',
      onDeleted: () => widget.onChanged(q.update(remove)),
    );
    final chips = [
      if (widget.showKind)
        Chip(label: Text(q.kind == MediaKind.movie ? 'Movies' : 'TV Shows')),
      if (q.availability != Availability.all)
        chip(_availability(q.availability), {
          'availability': null,
          if (q.sort == CatalogueSort.upcoming) 'sort': null,
        }),
      if (q.genres.length > 1)
        Text(
          q.matchAll ? 'Match All' : 'Match Any',
          style: TextStyle(color: context.cine.muted),
        ),
      for (final id in q.genres)
        chip(_names['${q.kind}-$id'] ?? 'Genre $id', {
          'genre': (q.genres.toSet()..remove(id)).join(','),
        }),
      if (q.year != null) chip('${q.year}', {'year': null}),
      if (q.from != null) chip('From ${isoDay(q.from!)}', {'from': null}),
      if (q.until != null) chip('Through ${isoDay(q.until!)}', {'until': null}),
      if (q.minimumRating != null || q.maximumRating != null)
        chip('Rating ${q.minimumRating ?? 0}–${q.maximumRating ?? 10}', {
          'rating': null,
          'maxRating': null,
        }),
      if (q.language != null)
        chip(_names[q.language] ?? q.language!, {'language': null}),
      if (q.country != null)
        chip(_names[q.country] ?? q.country!, {'country': null}),
      if (q.minimumRuntime != null || q.maximumRuntime != null)
        chip('${q.minimumRuntime ?? 0}–${q.maximumRuntime ?? "∞"} min', {
          'minRuntime': null,
          'maxRuntime': null,
        }),
      if (q.viewing != null) chip(q.viewing!.label, {'viewing': null}),
      if (widget.showKind && q.sort != CatalogueSort.popularity)
        chip(q.sort.label, {'sort': null}),
    ];
    if (chips.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ...chips,
          if (chips.length > 1)
            TextButton(
              onPressed: () => widget.onChanged(DiscoveryQuery(kind: q.kind)),
              child: const Text('Clear all'),
            ),
        ],
      ),
    );
  }
}

class _DiscoveryForm extends StatefulWidget {
  const _DiscoveryForm({required this.initial});
  final DiscoveryQuery initial;

  @override
  State<_DiscoveryForm> createState() => _DiscoveryFormState();
}

class _DiscoveryFormState extends State<_DiscoveryForm> {
  late final _repo = context.read<CatalogueRepository>();
  late DiscoveryQuery _draft = widget.initial;
  late Future<List<Genre>> _genres = _repo.genres(_draft.kind);
  final _form = GlobalKey<FormState>();
  final _from = TextEditingController();
  final _until = TextEditingController();
  final _min = TextEditingController();
  final _max = TextEditingController();
  late RangeValues _rating;
  bool _expanded = false;

  @override
  void initState() {
    super.initState();
    _populate();
  }

  void _populate() {
    final q = _draft;
    _from.text = q.year?.toString() ?? q.params['from'] ?? '';
    _until.text = q.year?.toString() ?? q.params['until'] ?? '';
    _min.text = q.params['minRuntime'] ?? '';
    _max.text = q.params['maxRuntime'] ?? '';
    final min = q.minimumRating ?? 0;
    final max = q.maximumRating ?? 10;
    _rating = min <= max ? RangeValues(min, max) : const RangeValues(0, 10);
  }

  @override
  void dispose() {
    for (final input in [_from, _until, _min, _max]) {
      input.dispose();
    }
    super.dispose();
  }

  void _change(Map<String, String?> changes) =>
      setState(() => _draft = _draft.update(changes));

  void _reset() {
    _form.currentState?.reset();
    setState(() {
      _draft = DiscoveryQuery(kind: _draft.kind);
      _populate();
    });
  }

  void _apply() {
    final errors = _form.currentState!.validateGranularly();
    if (errors.isNotEmpty) {
      FocusScope.of(context).unfocus();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final field = errors.first;
        if (field.mounted) {
          Scrollable.ensureVisible(field.context, alignment: .35);
        }
      });
      return;
    }
    final query = _draft.update({
      'year': null,
      'from': _from.text.trim(),
      'until': _until.text.trim(),
      'rating': _rating.start == 0 ? null : '${_rating.start}',
      'maxRating': _rating.end == 10 ? null : '${_rating.end}',
      'minRuntime': _min.text,
      'maxRuntime': _max.text,
    });
    Navigator.pop(context, query);
  }

  Widget _heading(String label) => Padding(
    padding: const EdgeInsets.only(top: 18, bottom: 8),
    child: Text(label, style: Theme.of(context).textTheme.titleMedium),
  );

  Widget _pair(Widget a, Widget b) => LayoutBuilder(
    builder: (_, box) =>
        box.maxWidth < 320 || MediaQuery.textScalerOf(context).scale(14) > 20
        ? Column(children: [a, const SizedBox(height: 14), b])
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: a),
              const SizedBox(width: 12),
              Expanded(child: b),
            ],
          ),
  );

  Widget _dateField(bool end) {
    final controller = end ? _until : _from;
    final label = end ? 'Through' : 'From';
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.datetime,
      decoration: InputDecoration(
        labelText: label,
        hintText: 'YYYY or YYYY-MM-DD',
        errorMaxLines: 3,
        suffixIcon: IconButton(
          tooltip: 'Pick ${end ? 'end' : 'start'} date',
          icon: const Icon(Icons.calendar_today_outlined, size: 18),
          onPressed: () async {
            final date = await showDatePicker(
              context: context,
              initialDate:
                  discoveryDate(controller.text, end: end) ?? DateTime.now(),
              firstDate: DateTime(1000),
              lastDate: DateTime(9999, 12, 31),
            );
            if (mounted && date != null) controller.text = isoDay(date);
          },
        ),
      ),
      validator: (value) {
        if (value!.trim().isNotEmpty &&
            discoveryDate(value.trim(), end: end) == null) {
          return 'Use YYYY or YYYY-MM-DD';
        }
        final start = discoveryDate(_from.text.trim());
        final last = discoveryDate(_until.text.trim(), end: true);
        if (end && start != null && last != null && last.isBefore(start)) {
          return 'End precedes start';
        }
        final now = DateUtils.dateOnly(DateTime.now());
        if (end &&
            _draft.availability == Availability.upcoming &&
            last != null &&
            !last.isAfter(now)) {
          return 'Choose a future end';
        }
        if (!end &&
            _draft.availability == Availability.released &&
            start != null &&
            start.isAfter(now)) {
          return 'Choose today or earlier';
        }
        return null;
      },
    );
  }

  Widget _runtimeField(bool end) => TextFormField(
    controller: end ? _max : _min,
    keyboardType: TextInputType.number,
    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
    decoration: InputDecoration(
      labelText: end ? 'Maximum minutes' : 'Minimum minutes',
    ),
    validator: (value) {
      if (value!.isEmpty) return null;
      final n = int.tryParse(value);
      if (n == null || n <= 0) return 'Enter minutes';
      if (end && n < (int.tryParse(_min.text) ?? 0)) return 'Below minimum';
      return null;
    },
  );

  Widget _genreChips() => FutureBuilder(
    future: _genres,
    builder: (_, snapshot) {
      if (snapshot.hasError) {
        return TextButton(
          onPressed: () => setState(
            () => _genres = _repo.genres(_draft.kind, refresh: true),
          ),
          child: const Text('Retry loading genres'),
        );
      }
      if (snapshot.connectionState != ConnectionState.done) {
        return const LinearProgressIndicator();
      }
      final options = snapshot.data!;
      final selected = _draft.genres;
      final limit = CineLayout.widthOf(context) == CineWidth.compact ? 6 : 12;
      return Wrap(
        spacing: 8,
        runSpacing: 3,
        children: [
          for (final (index, genre) in options.indexed)
            if (_expanded || index < limit || selected.contains(genre.id))
              FilterChip(
                label: Text(genre.name),
                selected: selected.contains(genre.id),
                onSelected: (on) {
                  final ids = selected.toSet();
                  if (on) {
                    ids.add(genre.id);
                  } else {
                    ids.remove(genre.id);
                  }
                  _change({'genre': ids.join(',')});
                },
              ),
          if (options.length > limit)
            TextButton(
              onPressed: () => setState(() => _expanded = !_expanded),
              child: Text(_expanded ? 'Show fewer' : 'All genres'),
            ),
        ],
      );
    },
  );

  Widget _origin(bool countries) {
    final key = countries ? 'country' : 'language';
    final value = _draft.params[key];
    final title = countries ? 'Country of origin' : 'Original language';
    return _OriginButton(
      key: ValueKey(key),
      countries: countries,
      title: title,
      value: value,
      onChanged: (code) => _change({key: code}),
    );
  }

  @override
  Widget build(BuildContext context) {
    final q = _draft;
    return SafeArea(
      top: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Discovery filters',
                    style: cineDisplay(context, 25),
                  ),
                ),
                IconButton(
                  tooltip: 'Close filters',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: context.cine.outline),
          Expanded(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        for (final kind in MediaKind.values)
                          ChoiceChip(
                            label: Text(
                              kind == MediaKind.movie ? 'Movies' : 'TV Shows',
                            ),
                            selected: q.kind == kind,
                            onSelected: (_) => setState(() {
                              if (q.kind == kind) return;
                              _draft = q.forKind(kind);
                              _genres = _repo.genres(kind);
                            }),
                          ),
                        SizedBox(
                          width: 202,
                          child: DropdownButtonFormField<CatalogueSort>(
                            key: ValueKey(q.sort),
                            initialValue: q.sort,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Sort by',
                            ),
                            items: [
                              for (final sort in CatalogueSort.values)
                                DropdownMenuItem(
                                  value: sort,
                                  child: Text(
                                    sort.label,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                            ],
                            onChanged: (value) =>
                                _change({'sort': value?.name}),
                          ),
                        ),
                      ],
                    ),
                    _heading('Availability'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final choice in Availability.values)
                          ChoiceChip(
                            label: Text(_availability(choice)),
                            selected: choice == q.availability,
                            onSelected: (_) => _change({
                              'availability': choice.name,
                              if (q.sort == CatalogueSort.upcoming &&
                                  choice != Availability.upcoming)
                                'sort': null,
                            }),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      q.kind == MediaKind.movie
                          ? 'Release date · year or YYYY-MM-DD'
                          : 'First air date · year or YYYY-MM-DD',
                      style: TextStyle(color: context.cine.muted, fontSize: 13),
                    ),
                    const SizedBox(height: 10),
                    _pair(_dateField(false), _dateField(true)),
                    _heading('Genres'),
                    if (q.genres.length >= 2)
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final all in [false, true])
                            ChoiceChip(
                              label: Text(all ? 'Match All' : 'Match Any'),
                              selected: q.matchAll == all,
                              onSelected: (_) =>
                                  _change({'match': all ? 'all' : null}),
                            ),
                        ],
                      ),
                    _genreChips(),
                    _heading('Viewing status'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 3,
                      children: [
                        for (final status in <ViewingFilter?>[
                          null,
                          ...ViewingFilter.values,
                        ])
                          ChoiceChip(
                            label: Text(status?.label ?? 'Any status'),
                            selected: q.viewing == status,
                            onSelected: (on) =>
                                _change({'viewing': on ? status?.name : null}),
                          ),
                      ],
                    ),
                    _heading(
                      'TMDB rating · ${_rating.start.toStringAsFixed(1)} – ${_rating.end.toStringAsFixed(1)}',
                    ),
                    RangeSlider(
                      min: 0,
                      max: 10,
                      divisions: 20,
                      values: _rating,
                      labels: RangeLabels('${_rating.start}', '${_rating.end}'),
                      onChanged: (values) => setState(() => _rating = values),
                    ),
                    _heading('Origin'),
                    _pair(_origin(false), _origin(true)),
                    _heading('Runtime'),
                    _pair(_runtimeField(false), _runtimeField(true)),
                  ],
                ),
              ),
            ),
          ),
          Divider(height: 1, color: context.cine.outline),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextButton(onPressed: _reset, child: const Text('Reset')),
                FilledButton.icon(
                  onPressed: _apply,
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: const Text('Apply filters'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OriginButton extends StatefulWidget {
  const _OriginButton({
    required this.countries,
    required this.title,
    required this.value,
    required this.onChanged,
    super.key,
  });
  final bool countries;
  final String title;
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  State<_OriginButton> createState() => _OriginButtonState();
}

class _OriginButtonState extends State<_OriginButton> {
  late final _options = context.read<CatalogueRepository>().origins(
    countries: widget.countries,
  );

  Future<void> _select(Map<String, String> options) async {
    var search = '';
    final entries = options.entries.toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    final code = await showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) {
          final results = entries
              .where(
                (e) =>
                    e.value.toLowerCase().contains(search) ||
                    e.key.toLowerCase() == search,
              )
              .toList();
          return Dialog(
            child: SizedBox(
              width: 420,
              height: 520,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: TextField(
                      decoration: InputDecoration(
                        labelText: widget.title,
                        prefixIcon: const Icon(Icons.search_rounded),
                      ),
                      onChanged: (text) =>
                          update(() => search = text.toLowerCase().trim()),
                    ),
                  ),
                  ListTile(
                    title: const Text('Any'),
                    onTap: () => Navigator.pop(context, ''),
                  ),
                  Expanded(
                    child: ListView.builder(
                      itemCount: results.length,
                      itemBuilder: (_, index) {
                        final option = results[index];
                        return ListTile(
                          title: Text(option.value),
                          trailing: Text(option.key.toUpperCase()),
                          selected: widget.value == option.key,
                          onTap: () => Navigator.pop(context, option.key),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
    if (mounted && code != null) widget.onChanged(code.isEmpty ? null : code);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _options,
    builder: (_, snapshot) {
      final options =
          snapshot.data ??
          (widget.countries
              ? const {
                  'IN': 'India',
                  'US': 'United States',
                  'GB': 'United Kingdom',
                  'FR': 'France',
                  'JP': 'Japan',
                  'KR': 'South Korea',
                }
              : const {
                  'en': 'English',
                  'hi': 'Hindi',
                  'ta': 'Tamil',
                  'te': 'Telugu',
                  'fr': 'French',
                  'ja': 'Japanese',
                  'ko': 'Korean',
                });
      return OutlinedButton(
        onPressed: () => _select(options),
        child: Row(
          children: [
            Expanded(
              child: Text(
                options[widget.value] ?? widget.value ?? widget.title,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const Icon(Icons.expand_more_rounded, size: 18),
          ],
        ),
      );
    },
  );
}
