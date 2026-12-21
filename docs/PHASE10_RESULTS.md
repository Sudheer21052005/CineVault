# Phase 10 · People Explorer

## Discovery and profiles

**Discover → People** opens `/discover/people`. The search term and profession are part of the URL. For example, `/discover/people?q=Christopher%20Nolan&profession=directing` opens a filtered name search. The screen keeps its results and scroll position under a person route.

The unfiltered and Actors grids use [TMDB popular people](https://developer.themoviedb.org/reference/person-popular-list). Crew browsing collects the actual jobs on four top-rated films per page. Name search uses [person search](https://developer.themoviedb.org/reference/search-person) with primary department filtering. A person with several professions can therefore be found under a different discipline on the credits of a specific title. Sparse searches advance up to five pages before offering manual continuation.

Profiles open on Known for. Full filmography retains the existing sorting, filters and Grid/List preference. Biography and photos have their own sections. Future-dated works appear in release order under Upcoming works. Undated titles with an explicit planned or production status are also treated as upcoming. TMDB sometimes omits both release date and status, so a premiere cannot always be inferred.

## Collaborators

Opening Collaborators starts a batch of up to 12 productions from the combined filmography, prioritizing established work. Three requests can run at a time. Further batches are explicit. Movie credits and [aggregate TV credits](https://developer.themoviedb.org/reference/tv-series-aggregate-credits) share the catalogue transport's 24-hour response cache and in-flight requests. The profile retains the scan while switching sections. A cached ranking avoids sorting again when expanding a row.

The list counts unique movie or series IDs for each person, with movie and TV IDs kept separate. Multiple jobs or characters count once. Filters count only qualifying titles. A shared series does not establish that two people were on the same episode. The ranking includes documentaries and other shared credits, even where Known for downweights the appearance. Completeness refers to the productions returned by TMDB. Unavailable credits keep the scan partial and can be retried separately.

## Known for audit

The former score capped audience vote volume at 10 points while recent popularity could add 12. It allowed repeated incidental TV appearances to earn up to 31 points. The new score uses the strongest individual job or character, department alignment, billing, recurring roles, vote-weighted ratings, logarithmic vote volume and TMDB's own featured titles. Popularity contributes at most two points. Self, archive and cameo appearances lose the recurring and featured bonuses. A minor role gets less credit for a production's overall reach. The shelf has its own scorer and does not change full filmography ordering.

The following are live observations from the Web release. There are no person IDs or title overrides in the scoring code.

| Profile | First three highlights |
| --- | --- |
| [Christopher Nolan](screenshots/phase10/desktop-profile.jpg) | The Dark Knight, Interstellar, Inception |
| [David Fincher](screenshots/phase10/desktop-fincher.jpg) | Fight Club, Se7en, Gone Girl |
| [Millie Bobby Brown](screenshots/phase10/desktop-brown.jpg) | Stranger Things, Enola Holmes, Enola Holmes 2 |
| [Margot Robbie](screenshots/phase10/desktop-robbie.jpg) | The Suicide Squad, Barbie, Birds of Prey |
| [Tom Hanks](screenshots/phase10/desktop-hanks.jpg) | Forrest Gump, The Green Mile, Toy Story |

## Live collaborator performance

The [desktop check](../scripts/phase10_verification.py) used an isolated Chrome profile and the release Web build with live TMDB data. Timings start at the Collaborators click on an already loaded Christopher Nolan profile. They measure the appearance of actionable controls, excluding portrait downloads and pauses between manual batches. This is one run, not a latency guarantee.

| Check | Elapsed | Credit requests |
| --- | ---: | ---: |
| First clickable shared count | 485 ms | Included in first batch |
| [First 12 productions](screenshots/phase10/desktop-collaborators.jpg) | 922 ms | 12 |
| Return from Known for | 156 ms | 0 |
| [All 80 productions](screenshots/phase10/desktop-scan.jpg) | 7.391 s of active loading | 80 distinct |

[Michael Caine's shared films](screenshots/phase10/desktop-shared.jpg) expanded from eight in the first batch to 16 at completion. Following the actor and navigating back retained the open shelf and movie and actor filters.

## Verification

Flutter analysis found no issues and all 96 tests passed. Tests exercise routing, search, mobile and desktop filters, duplicate jobs, overlapping movie and TV IDs, bounded concurrency, retries, disposal, cache reuse, profile navigation and ranking independently of filmography sorting.

[Popular people](screenshots/phase10/desktop-people.jpg) · [Directors in Light mode](screenshots/phase10/desktop-directors.jpg)

The [Android check](../scripts/phase10_android.py) ran the release APK on an isolated Pixel 9 emulator with Android 15. The first 12-title batch was observable at 4.328 seconds, including input dispatch and Android accessibility polling. That timing has a coarser resolution than the browser measurement.

| Android interaction | Captures |
| --- | --- |
| Explore and search | [People](screenshots/phase10/android-people.jpg) · [Writers](screenshots/phase10/android-writers.jpg) · [Restored name and profession](screenshots/phase10/android-restored.jpg) |
| Follow a collaborator | [Nolan](screenshots/phase10/android-profile.jpg) · [Partial results](screenshots/phase10/android-collaborators.jpg) · [Shared titles](screenshots/phase10/android-shared.jpg) · [Caine](screenshots/phase10/android-next-profile.jpg) |
| Light appearance | [Known for](screenshots/phase10/android-brown.jpg) · [Photos](screenshots/phase10/android-photos.jpg) · [Upcoming works](screenshots/phase10/android-upcoming.jpg) |

Quick Log and Undo worked on Stranger Things from the Known for shelf.

The Web, Windows x64 and Android release builds succeeded. Windows was built separately from the desktop Chrome rendering checks. Android used the existing debug signing fallback because production signing was unconfigured.
