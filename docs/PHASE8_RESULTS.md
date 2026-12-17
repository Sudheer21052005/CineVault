# Phase 8 · Advanced Discover

## How it works

Open Advanced Discover from Discover, Movies or TV Shows. Search uses the same filter panel. On mobile it opens as a sheet, and on larger screens it opens in a dialog. Changes take effect on Apply. Removing a chip updates results immediately.

- Combine multiple genres with Match Any or Match All. Switching between movies and TV clears the media-specific genre selection.
- Date inputs accept a four-digit year or an exact date. A year covers January 1 through December 31. Movies use primary release dates and TV shows use first air dates. Released includes today. Upcoming starts tomorrow in the device’s calendar.
- Filter by rating, original language, country of origin, runtime and viewing status. All watched includes Watched, Liked It and Loved It. Watched only excludes reactions.
- Sort by popularity, rating, newest, oldest or upcoming release date. Upcoming first selects future releases and orders them by nearest date.
- Upcoming Movies and Upcoming TV Shows start in popularity order. The app no longer imposes a minimum vote count. Now Playing uses the theatrical feed. Recently Released shows popular movies from the last 90 days. Both support local viewing status filters.

## Data and navigation

The [TMDB movie](https://developer.themoviedb.org/reference/discover-movie) and [TV](https://developer.themoviedb.org/reference/discover-tv) Discover requests carry catalogue filters and sorting. Genre IDs use pipes for Match Any and commas for Match All. The app caches the language and country dictionaries separately. It does not send library IDs, reactions or viewing status to TMDB.

Local filtering preserves the order and cursor of the raw pages. It deduplicates typed title IDs and updates the visible subset when Quick Log, Undo or a badge changes the library. A sparse search scans up to five pages at a time before offering Load more. It stops once all possible local matches have been found, the feed ends or the existing 500-page catalogue limit is reached. This can require several batches for a rare match.

Advanced Discover keeps filter choices in the route. The page retains loaded results and scroll position beneath detail routes. Legacy single-genre and exact-year Search links remain supported. No library migration is required.

## Verification

Flutter analysis reported no issues and all 78 tests passed. Coverage includes inclusive historical and future dates, movie and TV query mapping, empty pages, retries, duplicate results, status changes, individual chip removal, date validation, tablet layout and 200% text at 320 logical pixels.

Live checks used desktop Chrome with an isolated profile and the release APK on a disposable Pixel 9 emulator running Android 15. Both exercised multi-genre selection, upcoming dates, Quick Log, Undo and returning from details. Chrome checked a scrolled poster’s vertical position before and after browser Back within two pixels. The Windows x64 release was built separately.

| Surface | Desktop Chrome | Android |
| --- | --- | --- |
| Discover | [Hub](screenshots/phase8/desktop-discover.jpg) | [Hub](screenshots/phase8/android-discover.jpg) |
| Genre matching | [Filter dialog](screenshots/phase8/desktop-filters.jpg) | [Filter sheet](screenshots/phase8/android-filters.jpg) |
| Results | [Match All](screenshots/phase8/desktop-results.jpg) | [Match All](screenshots/phase8/android-results.jpg) |
| Combined filters | [Historical releases](screenshots/phase8/desktop-history.jpg) | [After Back](screenshots/phase8/android-restored.jpg) |
| Upcoming Movies | [Movies](screenshots/phase8/desktop-upcoming-movies.jpg) | [Movies](screenshots/phase8/android-upcoming-movies.jpg) |
| Upcoming TV Shows | [TV](screenshots/phase8/desktop-upcoming-tv.jpg) | [TV](screenshots/phase8/android-upcoming-tv.jpg) |
| Current releases | | [Now Playing](screenshots/phase8/android-now-playing.jpg) · [Recently Released](screenshots/phase8/android-recent.jpg) |

## Reproduction

Use the private release build instructions in the [README](../README.md). Add `--no-web-resources-cdn --no-wasm-dry-run` to the Web build for local testing. Run the checks against a fresh test library and substitute your emulator serial. Live catalogue ordering and artwork availability can change.

```powershell
flutter analyze --no-pub
flutter test --no-pub --reporter expanded
python scripts/phase8_verification.py --chrome "C:\Program Files\Google\Chrome\Application\chrome.exe" --build build/web --out build/phase8
python scripts/phase8_android.py --device emulator-5562 --out build/phase8
```

The Android release uses the project’s debug signing fallback for local QA. Production signing requires a configured release key. Flutter flagged upcoming support changes for the installed Gradle, Android Gradle Plugin and Kotlin versions.
