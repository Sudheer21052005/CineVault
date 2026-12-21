import 'package:flutter/foundation.dart' show kIsWeb, kReleaseMode;
import 'package:hive_flutter/hive_flutter.dart';

import 'app/application.dart';
import 'ui/device_key.dart';
import 'ui/design_system.dart' show cineTheme;
import 'catalogue/catalogue_repository.dart';
import 'core/material.dart';
import 'core/network/tmdb_transport.dart';
import 'core/network/catalogue_cache.dart';
import 'core/performance.dart';
import 'library/hive_library_store.dart';
import 'library/library_repository.dart';
import 'library/personal_library.dart';
import 'providers/watchlist_provider.dart';

Future<void> main() async {
  final startup = Stopwatch()..start();
  WidgetsFlutterBinding.ensureInitialized();
  PaintingBinding.instance.imageCache
    ..maximumSize = 180
    ..maximumSizeBytes = 64 * 1024 * 1024;
  Future<void>? hiveStart;
  // The optional path isolates native verification from the installed library.
  const storage = String.fromEnvironment('CINEVAULT_QA_STORAGE');
  Future<void> initializeHive() =>
      hiveStart ??= Hive.initFlutter(storage.isEmpty ? null : storage);
  final performance = AppPerformance();
  final catalogue = CatalogueRepository(
    TmdbTransport(
      webEndpoint: kIsWeb && kReleaseMode
          ? TmdbTransport.catalogueFunction
          : null,
      credential: () async => kReleaseMode
          ? DeviceKey.value
          : const String.fromEnvironment('TMDB_API_KEY'),
      performance: performance,
      durableCache: HiveCatalogueCache(
        initialize: initializeHive,
        maxBytes: (kIsWeb ? 15 : 40) * 1024 * 1024,
      ),
    ),
  );
  final watchlist = WatchlistProvider(
    LibraryRepository(HiveLibraryStore(initializeHive: initializeHive)),
    performance,
  );
  final app = CineVaultApp(
    catalogue: catalogue,
    watchlist: watchlist,
    performance: performance,
    startupWatch: startup,
    initializeHive: initializeHive,
    personal: PersonalLibrary(HivePersonalStore(initialize: initializeHive)),
  );
  if (DeviceKey.enabled && !await DeviceKey.load()) {
    runApp(
      MaterialApp(
        theme: cineTheme(),
        home: Scaffold(body: DeviceKey(onDone: () => runApp(app))),
      ),
    );
  } else {
    runApp(app);
  }
}
