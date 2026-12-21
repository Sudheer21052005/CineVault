# CineVault

Browse movies, TV shows and the people behind them. Track what you watch, explore shared credits and keep your library on your own device.

**[Open CineVault](https://cinevault-explore.netlify.app)** · [Download v1.0.0](https://github.com/nascent-sky/CineVault/releases/tag/v1.0.0) · [Release checksums](https://github.com/nascent-sky/CineVault/releases/download/v1.0.0/SHA256SUMS.txt)

![Christopher Nolan’s career highlights](docs/screenshots/phase10/desktop-profile.jpg)

## Install CineVault

- **Web** — Open [CineVault](https://cinevault-explore.netlify.app) in a modern browser. Use the same browser profile to return to your library.
- **Android** — Download [CineVault-Android.apk](https://github.com/nascent-sky/CineVault/releases/download/v1.0.0/CineVault-Android.apk), open it and follow the installation prompts. If replacing a debug-signed build, export a JSON backup first. Android may require uninstalling that older build, which removes local data. Import the backup after installation.
- **Windows x64** — Download [CineVault-Windows-x64.zip](https://github.com/nascent-sky/CineVault/releases/download/v1.0.0/CineVault-Windows-x64.zip), extract the entire archive and launch `cinevault.exe`. Keep the DLLs and data folder alongside it.

**Android and Windows setup** — On first launch, enter your personal [TMDB v3 API key](https://www.themoviedb.org/settings/api) and select **Connect**. Use the API key, not the longer read access token. CineVault stores the key in secure device storage and contacts TMDB directly. Choose **Use offline** to access your library without a key. To change or remove it, open **My Library → More library options → TMDB API key**. Retry or reopen the catalogue after changing the key. The web app needs no personal API key.

The catalogue needs an internet connection. Each installation has its own local library. Transfer it between devices using JSON export and import.

| People Explorer | Shared productions | Light appearance |
| --- | --- | --- |
| ![Browse people](docs/screenshots/phase10/android-people.jpg) | ![Explore collaborations](docs/screenshots/phase10/android-shared.jpg) | ![Profile and Known for](docs/screenshots/phase10/android-brown.jpg) |

## What you can do

- Explore curated movie and TV shelves, theatrical releases, and filtered catalogue results. Search for titles, people, collections, companies, and keywords, or look up a supported external ID.
- Follow links among titles, full credits, person profiles, sortable filmographies, collections, studios, networks, genres, and keywords. Explore TV seasons, specials, episodes, stills, and guest stars.
- Read storyline, director, cast, recommendations, and regional availability in a cinematic Overview. Sticky tabs keep the full credits, seasons, artwork, release information, and reviews within reach.
- Browse backdrops, posters, portraits, and stills in a fullscreen viewer with swipe, keyboard controls, zoom, and original-image downloads.
- Save movies and shows, keep custom lists, favorite titles and people, and revisit recent discoveries. Log repeat viewings with a rating, review, notes, and a date. Track watched episodes and see the next known unwatched episode.
- Get explainable recommendations and upcoming picks from your library and TMDB relationships. Review viewing time, activity, genres, languages, countries, favorite people, and milestones.
- Keep the personal library locally in Hive. Export a JSON backup or a CSV, or merge a backup into an existing library. On Web, a previously loaded app shell is needed for offline access when the site itself is unavailable.

## Appearance

Open **Appearance** in the top bar or beside the phone navigation tabs. Choose **Light** for warm ivory surfaces, **Dark** for CineVault's original midnight colors, or **System** to follow your device. The choice is saved on this device. Dark is the initial setting.

Detail pages draw colors from their artwork. The backdrop sets the main tone, the poster contributes accents, and a person's portrait colors their profile. Opening another image in the gallery keeps the page palette intact.

[Compare desktop and Android appearances](docs/PHASE9_RESULTS.md)

## People Explorer

Open **Discover → People** to browse portraits or search by name. Filter by Actors, Directors, Writers, Producers or Other crew. Name searches use the person's primary TMDB department. Crew browsing uses actual jobs on top-rated movies.

Open a profile for **Known for**, **Biography**, **Upcoming works**, **Photos**, **Full filmography** and **Collaborators**. The collaborator ranking grows as you choose **Check more credits**. Tap a shared-title count to reveal the posters, or a person's name or portrait to continue exploring. Each TV series counts once, including when the two people worked on different episodes.

[Phase 10 screenshots, ranking examples and performance measurements](docs/PHASE10_RESULTS.md)

## Advanced Discover

Open **Discover → Advanced Discover** to combine movie or TV genres, release dates, viewing status, TMDB ratings, original language, country of origin and runtime. Select two or more genres to choose **Match Any** or **Match All**. Enter years or full dates such as `1950-06-01`. Remove individual filters using the × on each chip.

**Upcoming Movies** and **Upcoming TV Shows** show expected dates when available. Choose **Upcoming first** to see the nearest premieres. **Now Playing** covers theatrical releases and **Recently Released** shows popular films from the last 90 days.

Viewing status filters run on this device. When few titles match, select **Load more** to check the next group of catalogue pages. Quick Log, Undo and badge edits update the results immediately.

[Phase 8 verification and screenshots](docs/PHASE8_RESULTS.md)

## My Library and viewing status

Tap a movie or TV poster to open details. To change its viewing status, tap its badge or press and hold the poster. On desktop, hover to reveal the menu, right-click, or focus the card and press Shift+F10. Unmarked posters have no permanent badge.

For a faster pass through the catalogue, turn on **Quick Log** with the lightning bolt. Tap an unwatched poster to mark it watched, use **Undo** to restore its previous status, or tap the badge to add a reaction. Watched posters still open details. Quick Log starts off each session. Filmography starts in Grid and remembers your last layout on this device.

Select **Search** again to focus the existing query and reopen the mobile keyboard. Your results and selected scope stay in place.

**Want to Watch** (bookmark) and **Watched** are separate shelves. The Watched shelf includes **Watched** (thumbs up), **Liked It** (heart), and **Loved It** (double heart). Choose **All** for the combined total or filter to one reaction. A movie and a TV show with the same TMDB ID count separately. Repeat diary entries and episode marks have their own statistics.

Search, filter by media type, sort, or switch between grid and list on either shelf. Open a title’s options menu to edit its rating, notes, review and date. **Unmarked** clears the status and removes a plain bookmark. Titles with saved details remain accessible on an Unmarked shelf. Favorites and custom lists are independent.

Older Watching and Plan to Watch entries open as Want to Watch. Continue watching uses saved TV episode progress. CineVault reads existing Hive records and JSON backups in place, keeps the original CSV export columns, and uses JSON for full restores.

[Phase 7.3 verification and screenshots](docs/PHASE7_3_RESULTS.md) cover Quick Log, viewing statistics, Filmography and Search.

## Run locally

Use Flutter 3.50.1 with Dart 3.14.0 to reproduce the verified builds. Install the platform toolchain listed by `flutter doctor -v`.

```sh
git clone https://github.com/nascent-sky/CineVault.git
cd CineVault
```

Run `flutter pub get` from the repository root. Copy [.env.example](.env.example) to `.env` and set `TMDB_API_KEY` to your own TMDB v3 API key. [TMDB registration and authentication](https://developer.themoviedb.org/docs/authentication-application)

Plain `flutter run` does not load `.env`, so live TMDB catalogue access is unavailable even if the file exists. Use this command for normal development with live access.

```sh
flutter run --dart-define-from-file=.env
```

Use `flutter devices` to find a target and add `-d` to select it explicitly.

```sh
flutter run -d chrome --dart-define-from-file=.env
flutter run -d windows --dart-define-from-file=.env
flutter run -d <android-device-id> --dart-define-from-file=.env
```

`.env` is ignored by Git and excluded from Flutter assets. Passing `--dart-define-from-file=.env` makes the supplied key extractable from that local build. Only the Web release uses the public CineVault catalogue function. Never include signing credentials in Dart defines.

## Build and verify

```sh
flutter analyze
flutter test
```

### Release builds with live TMDB access

Web release builds use `https://cinevault-explore.netlify.app/.netlify/functions/tmdb`. Set `TMDB_API_KEY` in the Netlify production environment for the function. For Windows, install the Visual Studio C++ ATL component for x64 alongside the desktop C++ workload. Build without local credentials and deploy the web directory and function together.

```sh
flutter build apk --release
flutter build windows --release
flutter build web --release --no-web-resources-cdn
netlify deploy --prod --no-build --dir build/web --functions netlify/functions
```

| Platform | Release output |
| --- | --- |
| Android | `build/app/outputs/flutter-apk/app-release.apk` |
| Windows x64 | `build/windows/x64/runner/Release/cinevault.exe` and its companion files in the same directory |
| Web | `build/web/` served over HTTP |

The default Android APK uses debug signing for local QA. Supply an ignored `android/key.properties` with `storeFile`, `storePassword`, `keyAlias`, and `keyPassword` for production signing. Resolve a relative `storeFile` from `android/`. Set `CINEVAULT_REQUIRE_RELEASE_SIGNING=true` in the build environment to fail if production signing credentials are missing. Keep signing files outside version control.

| Platform | Verification |
| --- | --- |
| Web | Chrome release builds, responsive layouts, typed links and browser history, Hive persistence, and backup round-trips. Hardware performance measured on Intel UHD. |
| Android | Release APK, host-accelerated Pixel 9 emulator, live catalogue and personal library checks. |
| Windows | x64 release build and native runtime with live catalogue, accessibility inspection, and native JSON picker round-trip. |
| iOS, macOS, Linux | Flutter targets are maintained in the project. See the release matrix for outstanding build and runtime checks. |

## Architecture

| Area | Responsibility |
| --- | --- |
| [`lib/app`](lib/app) | Responsive shell integration, typed routes, browser history, and bounded mounted exploration state. |
| [`lib/catalogue`](lib/catalogue) and [`lib/core/network`](lib/core/network) | TMDB repositories, deduplicated requests, bounded JSON caches, paginated feeds, and CDN artwork selection. |
| [`lib/library`](lib/library) | Backward-compatible Hive storage, diary and tracking records, JSON and CSV serialization, and personal discovery and statistics. |
| [`lib/ui`](lib/ui) | Shared artwork, poster grids, design tokens, entity views, and offline personal library screens. |
| [`test`](test) and [`scripts`](scripts) | Deterministic fixtures, Flutter regression tests, hardware Chrome and native checks, and credential-redacted measurements. |

On hardware-accelerated Chrome, fresh title metadata improved from 169.3 to 133.1 ms at p95. The median share of animation callbacks over 16.7 ms during sustained scrolling fell from 3.36% to 2.72%. Cold Home p95 increased from 621.9 to 712.3 ms on the same test host. [Phase 5 results and reproduction](docs/PHASE5_RESULTS.md)

[Upgrade roadmap](docs/UPGRADE_PLAN.md) · [Phase 6 visual verification](docs/PHASE6_RESULTS.md)

## Credits

**Original Developer** — [Sudheer Prajapati](https://github.com/Sudheer21052005)

**Development, Redesign & Maintenance** — [Navneet (nascent-sky)](https://github.com/nascent-sky)

This product uses the TMDB API but is not endorsed or certified by TMDB. Catalogue data and imagery come from [The Movie Database](https://www.themoviedb.org/). Regional viewing availability is supplied by JustWatch via TMDB.

[Manrope font license](assets/fonts/Manrope-OFL.txt) · [Space Grotesk font license](assets/fonts/SpaceGrotesk-OFL.txt) · [TMDB logo and attribution guidelines](https://www.themoviedb.org/about/logos-attribution)
