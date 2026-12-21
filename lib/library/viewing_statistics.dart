import '../catalogue/entity_ref.dart';
import '../models/watchlist_item.dart';
import 'personal_models.dart';

/// One current status per title. Diary events can supply missing metadata,
/// but neither they nor individual episode marks can increase these counts.
class ViewingStatistics {
  ViewingStatistics(
    Iterable<WatchlistItem> items, {
    PersonalState? personal,
    Map<GenreRef, String> genreNames = const {},
  }) {
    final metadata = <String, PersonalTitle>{};
    if (personal != null) {
      for (final title in [
        ...personal.favorites.values,
        for (final list in personal.lists.values) ...list.titles,
        for (final season in personal.seasons.values) season.series,
        for (final entry in personal.diary.values) entry.title,
        for (final visit in personal.history.values) visit.title,
      ]) {
        metadata[title.key] = metadata[title.key]?.enrichedWith(title) ?? title;
      }
    }
    for (final item in {for (final item in items) item.key: item}.values) {
      final kind = MediaKind.parse(item.type);
      if (kind == null) continue;
      if (item.status == WatchStatus.wantToWatch) want++;
      if (!item.status.countsAsWatched) continue;
      if (kind == MediaKind.movie) {
        movies++;
      } else {
        shows++;
      }
      if (item.status == WatchStatus.likedIt) liked++;
      if (item.status == WatchStatus.lovedIt) loved++;

      final extra = metadata['/${item.type}/${item.id}'];
      final year = item.releaseYear ?? extra?.date?.year;
      final language = item.originalLanguage ?? extra?.language;
      if (year != null && year > 0) _add(years, '$year');
      if (language != null && language.trim().isNotEmpty) {
        final code = language.trim().toLowerCase();
        _add(languages, _languages[code] ?? code.toUpperCase());
      }
      final names = item.genres.isNotEmpty
          ? item.genres
          : extra?.genres ?? const <String>[];
      final ids = item.genreIds.isNotEmpty
          ? item.genreIds
          : extra?.genreIds ?? const <int>[];
      final resolved = names
          .map((name) => name.trim())
          .where((name) => name.isNotEmpty)
          .toSet();
      if (resolved.isEmpty) {
        for (final id in ids) {
          final name = genreNames[(kind: kind, id: id)];
          if (name != null) resolved.add(name);
        }
      }
      if (resolved.isNotEmpty) withGenre++;
      for (final name in resolved) {
        _add(genres, name);
      }
    }
  }

  int movies = 0, shows = 0, liked = 0, loved = 0, want = 0, withGenre = 0;
  int get watched => movies + shows;
  final genres = <String, int>{},
      years = <String, int>{},
      languages = <String, int>{};

  static void _add(Map<String, int> counts, String label) =>
      counts.update(label, (count) => count + 1, ifAbsent: () => 1);

  static const _languages = {
    'en': 'English',
    'hi': 'Hindi',
    'ta': 'Tamil',
    'te': 'Telugu',
    'ml': 'Malayalam',
    'bn': 'Bengali',
    'kn': 'Kannada',
    'mr': 'Marathi',
    'ja': 'Japanese',
    'ko': 'Korean',
    'zh': 'Chinese',
    'cn': 'Cantonese',
    'es': 'Spanish',
    'de': 'German',
    'fr': 'French',
    'it': 'Italian',
    'ar': 'Arabic',
    'pt': 'Portuguese',
    'ru': 'Russian',
    'tr': 'Turkish',
    'sv': 'Swedish',
    'da': 'Danish',
    'nl': 'Dutch',
    'th': 'Thai',
  };
}
