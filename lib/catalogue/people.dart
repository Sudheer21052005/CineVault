import 'package:flutter/foundation.dart';

import '../models/media.dart';
import 'entity_ref.dart';
import 'knowledge_models.dart';

enum Profession {
  acting('Actors'),
  directing('Directors'),
  writing('Writers'),
  production('Producers'),
  other('Other crew');

  const Profession(this.label);
  final String label;

  static Profession fromDepartment(String? value) =>
      switch (value?.toLowerCase()) {
        'acting' => acting,
        'directing' => directing,
        'writing' => writing,
        'production' => production,
        _ => other,
      };

  static Profession fromRole(CreditRole role) {
    if (role.cast) return acting;
    final job = role.role.toLowerCase();
    if (job == 'director' || job == 'co-director') return directing;
    if (job.endsWith('producer')) return production;
    if (role.department == 'Writing' ||
        const {
          'screenplay',
          'writer',
          'teleplay',
          'story',
          'creator',
          'author',
        }.contains(job)) {
      return writing;
    }
    return other;
  }
}

typedef CreditLoader = Future<List<PersonCredit>> Function(
  EntityRef ref, {
  required bool refresh,
});
typedef Collaborator = ({
  EntityLink person,
  List<Media> shared,
  Set<String> jobs,
});

/// One scan belongs to a profile. The repository transport shares cached
/// responses and in-flight requests across profiles and title detail pages.
class CollaborationScan extends ChangeNotifier {
  CollaborationScan(this.personId, Iterable<Media> titles, this._load)
    : _titles = {for (final title in titles) title.ref: title};

  static const batchSize = 12;
  static const concurrent = 3;
  final int personId;
  final CreditLoader _load;
  final Map<EntityRef, Media> _titles;
  final _loaded = <EntityRef, List<PersonCredit>>{};
  final _failed = <EntityRef>{};
  (Profession?, MediaKind?, int)? _lastFilter;
  List<Collaborator> _lastRanking = const [];
  bool _disposed = false;
  bool _busy = false;
  bool get busy => _busy;
  int get total => _titles.length;
  int get checked => _loaded.length;
  int get failed => _failed.length;
  int get remaining => total - checked - failed;
  bool get complete => checked == total;

  Future<void> loadMore({bool retry = false}) async {
    if (_busy || _disposed) return;
    final pending = _titles.keys
        .where(
          (key) => !_loaded.containsKey(key) && _failed.contains(key) == retry,
        )
        .take(batchSize)
        .toList();
    if (pending.isEmpty) return;
    _busy = true;
    notifyListeners();
    for (var start = 0; start < pending.length; start += concurrent) {
      if (_disposed) return;
      await Future.wait(
        pending.skip(start).take(concurrent).map((ref) async {
          try {
            final people = await _load(ref, refresh: retry);
            if (_disposed) return;
            _loaded[ref] = people;
            _failed.remove(ref);
          } catch (_) {
            if (!_disposed) _failed.add(ref);
          }
        }),
      );
      if (_disposed) return;
      _busy = start + concurrent < pending.length;
      notifyListeners();
    }
  }

  List<Collaborator> ranked({Profession? profession, MediaKind? kind}) {
    // Opening a shelf or changing appearance does not change the ranking.
    final filter = (profession, kind, checked);
    if (_lastFilter == filter) return _lastRanking;
    final rows = <int, Collaborator>{};
    // Iterate in the original production order, independent of network timing.
    for (final title in _titles.values) {
      if (kind != null && title.type != kind.name) continue;
      final people = _loaded[title.ref];
      if (people == null) continue;
      for (final entry in people) {
        final id = entry.person.ref.id;
        if (id == personId) continue;
        for (final role in entry.roles) {
          if (profession != null && Profession.fromRole(role) != profession) {
            continue;
          }
          final row = rows.putIfAbsent(
            id,
            () => (person: entry.person, shared: [], jobs: <String>{}),
          );
          if (row.shared.lastOrNull?.ref != title.ref) row.shared.add(title);
          row.jobs.add(role.cast ? 'Actor' : role.role);
        }
      }
    }
    final sorted = rows.values.toList()
      ..sort((a, b) {
        final count = b.shared.length.compareTo(a.shared.length);
        if (count != 0) return count;
        if ((a.person.image == null) != (b.person.image == null)) {
          return a.person.image == null ? 1 : -1;
        }
        final name = a.person.name.compareTo(b.person.name);
        return name != 0 ? name : a.person.ref.id.compareTo(b.person.ref.id);
      });
    _lastFilter = filter;
    return _lastRanking = List.unmodifiable(sorted);
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
