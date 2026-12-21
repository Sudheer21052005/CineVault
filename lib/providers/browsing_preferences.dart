import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';

/// Only the layout survives a restart. A fresh session always opens details.
class BrowsingPreferences extends ChangeNotifier {
  BrowsingPreferences({Future<void> Function()? initializeHive}) {
    ready = initializeHive == null ? Future.value() : _restore(initializeHive);
  }

  static const _gridKey = 'filmography-grid';
  late final Future<void> ready;
  Box<bool>? _box;
  bool? _grid;
  bool _quickLog = false;
  bool _disposed = false;

  bool get filmographyGrid => _grid ?? true;
  bool get quickLogEnabled => _quickLog;

  void toggleQuickLog() {
    _quickLog = !_quickLog;
    notifyListeners();
  }

  Future<void> _restore(Future<void> Function() initialize) async {
    try {
      await initialize();
      final box = await Hive.openBox<bool>('browsing_preferences');
      if (_disposed) return;
      _box = box;
      // A choice made during startup takes precedence over the stored value.
      if (_grid != null) {
        await _save();
      } else {
        _grid = box.get(_gridKey);
        notifyListeners();
      }
    } catch (_) {
      // Preferences remain available in memory if storage is unavailable.
    }
  }

  Future<void> setFilmographyGrid(bool grid) {
    _grid = grid;
    notifyListeners();
    return _save();
  }

  Future<void> _save() async {
    try {
      await _box?.put(_gridKey, filmographyGrid);
    } catch (_) {
      // Keep the current session's selection even on a failed write.
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
