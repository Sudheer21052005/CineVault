"""Check the local Web release in an isolated desktop Chrome profile."""
import argparse
from pathlib import Path

from phase1_web_benchmark import chrome, serve
from phase3_web_verification import control, document, screenshot, tap
from phase72_verification import settle


def verify(browser, out):
    def wait(label):
        browser.wait(lambda: control(browser, label), label)

    document(browser, '/search?q=Inception&scope=movie', 'Inception 2010', height=940)
    settle(browser, 1)
    tap(browser, 'Search', exact=True, role='button')
    browser.wait(lambda: browser.evaluate("""(() => {
        let node = document.activeElement;
        while (node?.shadowRoot?.activeElement) node = node.shadowRoot.activeElement;
        return ['INPUT', 'TEXTAREA'].includes(node?.tagName) && node.value === 'Inception';
    })()"""), 'focused search input')
    wait('Inception 2010')
    screenshot(browser, out, 'desktop-search')
    tap(browser, 'Quick Log')
    wait('Exit Quick Log')
    settle(browser)
    tap(browser, 'Inception 2010')
    wait('Change status for Inception · Watched')
    screenshot(browser, out, 'desktop-quick-log')
    tap(browser, 'Undo')
    settle(browser, .6)
    assert not control(browser, 'Change status for Inception · Watched')
    tap(browser, 'Inception 2010')
    wait('Change status for Inception · Watched')
    tap(browser, 'Change status for Inception · Watched')
    tap(browser, 'Loved It', exact=True)
    wait('Change status for Inception · Loved It')
    tap(browser, 'Exit Quick Log')
    tap(browser, 'Inception 2010')
    wait('Viewing status for Inception · Loved It')
    for path, status in [('tv/1396', 'Liked It'), ('movie/155', 'Watched'),
                         ('movie/157336', 'Loved It'), ('tv/66732', 'Watched'),
                         ('movie/496243', 'Liked It'), ('movie/680', 'Want to Watch')]:
        document(browser, '/' + path, 'Viewing status for')
        settle(browser, .7)
        tap(browser, 'Viewing status for')
        browser.wait(lambda: control(browser, status, exact=True), status)
        tap(browser, status, exact=True)
        wait('· ' + status)
        settle(browser)
    document(browser, '/library/stats', 'Viewing activity', height=1000)
    for metric in ['Unique watched · 6', 'Movies · 4', 'TV shows · 2',
                   'Liked It · 2', 'Loved It · 2', 'Want to Watch · 1', 'Korean']:
        wait(metric)
    settle(browser)
    screenshot(browser, out, 'desktop-statistics')
    document(browser, '/person/525/filmography', 'Relevance', height=1050)
    settle(browser, 1.5)
    screenshot(browser, out, 'desktop-filmography')
    tap(browser, 'List', exact=True)
    settle(browser)
    document(browser, '/person/525/filmography', 'Relevance', height=1050)
    settle(browser, 1.5)
    screenshot(browser, out, 'desktop-list-restored')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--chrome', required=True)
    parser.add_argument('--build', required=True, type=Path)
    parser.add_argument('--out', required=True, type=Path)
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    with serve(args.build, False) as origin, chrome(args.chrome, origin, False) as browser:
        try:
            verify(browser, args.out)
        except (TimeoutError, AssertionError):
            screenshot(browser, args.out, 'desktop-timeout')
            raise
