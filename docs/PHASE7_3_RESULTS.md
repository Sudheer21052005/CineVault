# Phase 7.3 · Quick Log and viewing statistics

Quick Log is opt-in for the current session. Use the lightning bolt to switch it on. An unwatched catalogue card or a Want to Watch library card now takes one tap to log. The thumb badge opens the existing reaction selector. Already watched cards still open details. Undo restores the previous entry, including annotations and dates, unless a newer edit has superseded the log. Achievements remain unlocked.

Statistics count each movie or TV show once by media type and TMDB ID. Liked It and Loved It are subsets of the watched total. The 28-day chart uses the recorded watch date for each watched title. Diary repeats and individual episode marks have separate counters. The breakdowns show the five most common genres, release years (first air year for TV), and original languages with coverage counts. A title may have several genres.

The new metadata is optional in Hive and v1 JSON backups. Older titles can use locally available metadata from personal records. Catalogue genre IDs are resolved through the existing cached movie and TV genre dictionaries. Missing metadata never removes a title from the totals. CSV columns remain unchanged.

## Verification

Flutter analysis reported no issues. All 70 regression tests passed. New checks cover concurrent writes, restoring bookmarks, stale Undo, write failures, Hive reopen, JSON restoration, typed title counts and metadata, Search focus, and Filmography layouts at 390, 820 and 1440 logical pixels.

| Check | Desktop Chrome | Pixel 9 emulator · Android 15 |
| --- | --- | --- |
| Reselect Search | [Focused query](screenshots/phase73/desktop-search.jpg) | [Dismissed](screenshots/phase73/android-dismissed.jpg) · [Reopened](screenshots/phase73/android-refocused.jpg) |
| Quick Log and Undo | [Poster feedback](screenshots/phase73/desktop-quick-log.jpg) | [Poster feedback](screenshots/phase73/android-quick-log.jpg) |
| Statistics | [Four movies and two shows](screenshots/phase73/desktop-statistics.jpg) | [One movie and one show](screenshots/phase73/android-statistics.jpg) |
| Filmography | [Default Grid](screenshots/phase73/desktop-filmography.jpg) · [List after reload](screenshots/phase73/desktop-list-restored.jpg) | [Default Grid](screenshots/phase73/android-filmography.jpg) |

The Android check inspected `dumpsys input_method` before and after Back and Search reselection. The keyboard reopened with the Inception query, Movies scope and results preserved. Chrome verified the focused input value, badge updates, Undo, a reaction change and all six title counters. The Windows x64 runner was release-built. Desktop interaction checks used the Web release in Chrome.

## Reproduction

Use the private release build instructions in the [README](../README.md). For local Web testing add `--no-web-resources-cdn --no-wasm-dry-run`. Run the Android check with a fresh release install on a disposable emulator with the on-screen keyboard enabled. Substitute the local serial and Chrome executable as needed.

```powershell
flutter analyze --no-pub
flutter test --no-pub --reporter expanded
python scripts/phase73_verification.py --chrome "C:\Program Files\Google\Chrome\Application\chrome.exe" --build build/web --out build/phase73
python scripts/phase73_android.py --device emulator-5562 --out build/phase73
```

Android used the project's debug signing fallback for local QA. Production signing requires a configured release key. Flutter also warned of upcoming support changes for the installed Gradle, Android Gradle Plugin and Kotlin versions.
