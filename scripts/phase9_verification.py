"""Compare the same artwork in both appearances on a live Web release."""
import argparse
from pathlib import Path

from phase1_web_benchmark import chrome, serve
from phase3_web_verification import control, document, screenshot, tap
from phase72_verification import settle


CASES = [
    ('/movie/346698', 'Viewing status for Barbie', 'barbie'),
    ('/movie/603', 'Viewing status for The Matrix', 'matrix'),
    ('/movie/693134', 'Viewing status for Dune', 'dune'),
    ('/person/525', 'Biography', 'nolan'),
    ('/person/234352', 'Biography', 'robbie'),
    ('/tv/1396', 'Viewing status for Breaking Bad', 'breaking-bad'),
    ('/discover/advanced?kind=movie&genre=28,878&match=all&from=1980&until=2020&rating=7.5',
     'From 1980-01-01', 'discover'),
]


def verify(browser, out):
    def choose(label):
        browser.wait(lambda: control(browser, label, exact=True), label)
        tap(browser, label, exact=True)
        settle(browser)

    for path, marker, name in CASES:
        document(browser, path, marker, height=1000)
        settle(browser, 2)
        for mode in ['Dark', 'Light']:
            choose('Appearance')
            choose(mode)
            settle(browser, .8)
            assert control(browser, marker), marker
            screenshot(browser, out, 'desktop-' + name + '-' + mode.lower())
            if name == 'robbie':
                tap(browser, 'View Margot Robbie artwork')
                browser.wait(lambda: control(browser, 'Zoom in'), 'portrait viewer')
                settle(browser, 1)
                screenshot(browser, out, 'desktop-viewer-' + mode.lower())
                choose('Close')
                browser.wait(lambda: control(browser, marker), marker)

    document(browser, '/discover', 'Advanced Discover', height=1000)
    settle(browser, 1.5)
    screenshot(browser, out, 'desktop-restored-light')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--chrome', required=True)
    parser.add_argument('--build', type=Path, required=True)
    parser.add_argument('--out', type=Path, required=True)
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    with serve(args.build, False) as origin, chrome(args.chrome, origin, False) as browser:
        try:
            verify(browser, args.out)
        except (TimeoutError, AssertionError):
            screenshot(browser, args.out, 'desktop-timeout')
            raise
