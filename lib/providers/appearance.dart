import 'package:hive/hive.dart';

import '../core/material.dart';

/// The stored choice is independent of the current platform brightness.
class AppearanceController extends ChangeNotifier {
  AppearanceController({Future<void> Function()? initializeHive}) {
    ready = initializeHive == null ? Future.value() : _restore(initializeHive);
  }

  static const _key = 'theme-mode';
  late final Future<void> ready;
  Box<String>? _box;
  ThemeMode? _selection;
  bool _disposed = false;

  ThemeMode get mode => _selection ?? ThemeMode.dark;

  Future<void> _restore(Future<void> Function() initialize) async {
    try {
      await initialize();
      final box = await Hive.openBox<String>('appearance_preferences');
      if (_disposed) return;
      _box = box;
      // An explicit choice during startup always wins.
      if (_selection != null) {
        await _save();
        return;
      }
      final saved = box.get(_key);
      _selection = ThemeMode.values.firstWhere(
        (value) => value.name == saved,
        orElse: () => ThemeMode.dark,
      );
      notifyListeners();
    } catch (_) {
      // Storage is optional. Keep the in-memory selection.
    }
  }

  Future<void> select(ThemeMode value) {
    _selection = value;
    notifyListeners();
    return _save();
  }

  Future<void> _save() async {
    try {
      await _box?.put(_key, mode.name);
    } catch (_) {
      // Continue using this choice for the rest of the session.
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
