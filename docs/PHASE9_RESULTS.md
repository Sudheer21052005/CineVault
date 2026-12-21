# Phase 9 · Appearance

## Using Appearance

The sun, moon or automatic brightness icon opens **Appearance**. It is beside Quick Log in the desktop and tablet toolbar and at the right of the phone navigation bar. The current choice has a checkmark. **System** follows the device while the app is open. **Dark** is the default. A separate local Hive preference stores this choice independently of library records and backups.

Light uses ivory and warm paper surfaces, dark type, indigo navigation and copper scores. Dark retains midnight surfaces, blue navigation and gold scores. The featured carousel and Discover photography keep bright captions over dark shading in both modes.

## Artwork

Only the detail page’s own images influence its colors. CineVault downsamples the decoded artwork to 40 × 40 pixels, groups similar RGB samples and ranks swatches by area, chroma and separation. The backdrop sets the main field. The poster supplies complementary color where available and can stand alone if the backdrop is missing. Profiles use the portrait. Unavailable artwork keeps the base theme.

A 96-entry in-memory cache stores unthemed swatches by image path. Changing the theme reuses the samples. Opening gallery images or loading related posters leaves the page palette unchanged. The active tab, title panel, profile gradient and controls use the palette with brightness-specific contrast adjustments.

## Comparison captures

The links pair the same routes on desktop Chrome and a Pixel 9 emulator running Android 15. The same page stays open while switching from Dark to Light.

| Screen | Desktop | Android |
| --- | --- | --- |
| Barbie | [Dark](screenshots/phase9/desktop-barbie-dark.jpg) · [Light](screenshots/phase9/desktop-barbie-light.jpg) | [Dark](screenshots/phase9/android-barbie-dark.jpg) · [Light](screenshots/phase9/android-barbie-light.jpg) |
| The Matrix | [Dark](screenshots/phase9/desktop-matrix-dark.jpg) · [Light](screenshots/phase9/desktop-matrix-light.jpg) | [Dark](screenshots/phase9/android-matrix-dark.jpg) · [Light](screenshots/phase9/android-matrix-light.jpg) |
| Dune Part Two | [Dark](screenshots/phase9/desktop-dune-dark.jpg) · [Light](screenshots/phase9/desktop-dune-light.jpg) | [Dark](screenshots/phase9/android-dune-dark.jpg) · [Light](screenshots/phase9/android-dune-light.jpg) |
| Christopher Nolan | [Dark](screenshots/phase9/desktop-nolan-dark.jpg) · [Light](screenshots/phase9/desktop-nolan-light.jpg) | [Dark](screenshots/phase9/android-nolan-dark.jpg) · [Light](screenshots/phase9/android-nolan-light.jpg) |
| Margot Robbie | [Dark](screenshots/phase9/desktop-robbie-dark.jpg) · [Light](screenshots/phase9/desktop-robbie-light.jpg) | [Dark](screenshots/phase9/android-robbie-dark.jpg) · [Light](screenshots/phase9/android-robbie-light.jpg) |
| Breaking Bad | [Dark](screenshots/phase9/desktop-breaking-bad-dark.jpg) · [Light](screenshots/phase9/desktop-breaking-bad-light.jpg) | [Dark](screenshots/phase9/android-breaking-bad-dark.jpg) · [Light](screenshots/phase9/android-breaking-bad-light.jpg) |
| Advanced Discover | [Dark](screenshots/phase9/desktop-discover-dark.jpg) · [Light](screenshots/phase9/desktop-discover-light.jpg) | [Dark](screenshots/phase9/android-discover-dark.jpg) · [Light](screenshots/phase9/android-discover-light.jpg) |

Desktop Chrome also opened and closed the portrait viewer in [Dark](screenshots/phase9/desktop-viewer-dark.jpg) and [Light](screenshots/phase9/desktop-viewer-light.jpg). Light persisted after [a Web reload](screenshots/phase9/desktop-restored-light.jpg) and [an Android cold start](screenshots/phase9/android-restored-light.jpg). With **System** selected, switching Android night mode [on](screenshots/phase9/android-system-dark.jpg) and [off](screenshots/phase9/android-system-light.jpg) updated The Matrix in place.

## Regression checks

Flutter analysis reported no issues and all 87 tests passed. Web, Windows x64 and Android release builds succeeded. Desktop rendering was checked in Chrome. The Android APK used the local debug signing fallback because production signing was unconfigured.

The appearance tests cover all three preferences through Hive reopen, storage failure, a choice during initialization, system brightness changes, transparent pixels, grayscale, cache eviction, late images and contrast on 36 hue combinations in both themes. The desktop and phone navigation tests retain the filtered result position, verify no additional Discover request on switching and check the date filter after returning from details.

The live checks use [the Web verification script](../scripts/phase9_verification.py) and [the Android verification script](../scripts/phase9_android.py). Use an isolated browser profile and a disposable Android instance because these checks change the saved appearance.
