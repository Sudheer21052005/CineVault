"""Verify Advanced Discover on a live local Web release."""
import argparse
from pathlib import Path

from phase1_web_benchmark import chrome, serve
from phase3_web_verification import control, document, screenshot, tap
from phase72_verification import settle


def verify(browser, out):
    def wait(label):
        browser.wait(lambda: control(browser, label), label)

    def choose(label):
        browser.wait(lambda: control(browser, label, exact=True), label)
        tap(browser, label, exact=True)
        settle(browser)

    document(browser, '/discover', 'Advanced Discover', height=1000)
    settle(browser, 1.5)
    screenshot(browser, out, 'desktop-discover')
    choose('Advanced Discover')
    wait('Popularity')
    choose('Filters')
    choose('Action')
    choose('Adventure')
    choose('Match All')
    screenshot(browser, out, 'desktop-filters')
    choose('Apply filters')
    wait('Match All')
    settle(browser, 1.6)
    screenshot(browser, out, 'desktop-results')
    for path, name in [('upcoming-movies', 'movies'), ('upcoming-tv', 'tv')]:
        document(browser, '/discover/' + path, 'Expected dates may change.', height=1000)
        wait(' · Expected ')
        settle(browser, 1.7)
        screenshot(browser, out, 'desktop-upcoming-' + name)
    document(browser, '/discover/advanced?kind=movie&genre=28,878&match=all&from=1980&until=2020&rating=7.5&language=en&country=US&viewing=unmarked',
             'Inception 2010', height=1000)
    settle(browser, 1.5)
    screenshot(browser, out, 'desktop-history')
    choose('Quick Log')
    tap(browser, 'Inception 2010')
    wait('Undo')
    assert not control(browser, 'Inception 2010')
    choose('Undo')
    wait('Inception 2010')
    choose('Exit Quick Log')
    tap(browser, 'Inception 2010')
    wait('Viewing status for Inception')
    settle(browser)
    browser.evaluate('history.back()')
    wait('Inception 2010')
    wait('From 1980-01-01')
    wait('Unmarked')
    settle(browser, .7)
    target = 'Avatar 2009'
    original = control(browser, target)
    browser.call('Input.dispatchMouseEvent', type='mouseWheel', x=869, y=694, deltaX=0, deltaY=390)
    settle(browser, 1)
    before = control(browser, target)
    assert before and original and original['y'] - before['y'] > 150, (original, before)
    tap(browser, target)
    wait('Viewing status for Avatar')
    settle(browser, .8)
    browser.evaluate('history.back()')
    wait(target)
    settle(browser, .8)
    after = control(browser, target)
    assert abs(after['y'] - before['y']) < 2, (before, after)
    print('Scrolled result position preserved', flush=True)
    print('Quick Log, Undo and back navigation passed', flush=True)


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
