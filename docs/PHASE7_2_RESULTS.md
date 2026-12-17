# Phase 7.2 · My Library and poster controls

My Library keeps the existing `/library/watchlist` route and Phase 7.1 storage. The two main shelves separate bookmarks and watched titles. The Watched count includes all three watched reactions, while each subfilter matches one reaction. Movie and TV counts describe the selected shelf before search and filtering. A separate Unmarked shelf appears when a cleared title still has saved details.

Tap a badge to change status. Press and hold an unmarked poster, hover and use the menu, right-click, or focus the card and press Shift+F10. The poster’s ordinary tap opens details. Diary entries, episode marks, custom lists and favorites remain independent of title status.

## Verification

Flutter analysis found no issues and all 64 tests passed. Widget tests exercised the following interactions at both 1440 and 390 logical pixels wide.

| Surface | Interaction checked |
| --- | --- |
| Home, Discover and Search | Long-press an unmarked poster, change a bookmark to Loved It, and open the same title from Search. |
| Known For, Filmography and Related | Set Watched, switch Filmography between grid and list, change reactions, and verify the result on a related title and its detail page. |
| My Library | Switch shelves, filter by reaction and media type, sort, search, switch views and move a title to another shelf. Find an unmarked title with saved notes. |
| Personal tools | Open diary, lists, episode progress and statistics. |

The release check used live TMDB data in an isolated Chrome profile. Nine titles were marked through detail controls. Reloads, the Search badge menu, ordinary poster navigation, and the detail selector exercised the same local records. Mobile captures use a phone-sized browser viewport. No physical-device run was performed.

| Release screenshots | Desktop · 1440 × 940 | Mobile · 390 × 844 |
| --- | --- | --- |
| Watched | [Grid](screenshots/phase72/library-desktop.jpg) | [Grid](screenshots/phase72/library-mobile.jpg) · [Want to Watch](screenshots/phase72/bookmarks-mobile.jpg) |
| Library list | [List](screenshots/phase72/list-desktop.jpg) | [List](screenshots/phase72/list-mobile.jpg) |
| Search | [Poster menu](screenshots/phase72/poster-desktop.jpg) | [Poster menu](screenshots/phase72/poster-mobile.jpg) |
| Known For | [Shelf](screenshots/phase72/known-for-desktop.jpg) | [Shelf](screenshots/phase72/known-for-mobile.jpg) |
| Filmography | [Grid](screenshots/phase72/filmography-desktop.jpg) | [Grid](screenshots/phase72/filmography-mobile.jpg) |

## Reproduce

Use the local TMDB configuration described in the README, Python with `websockets`, and Chrome. Live catalogue contents and title order may change.

```powershell
flutter analyze --no-pub
flutter test --no-pub
flutter build web --release --no-pub --no-web-resources-cdn --dart-define-from-file=.env
python scripts/phase72_verification.py --chrome "C:\Program Files\Google\Chrome\Application\chrome.exe" --build build/web --out build/phase72
```
