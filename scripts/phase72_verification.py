"""Exercise viewing controls in a temporary Chrome profile against a local release."""
import argparse
from pathlib import Path
import time

from phase1_web_benchmark import chrome, serve
from phase3_web_verification import control, document, screenshot, tap


def settle(browser, seconds=.4):
    until = time.monotonic() + seconds
    while time.monotonic() < until:
        browser.poll()


def reveal_badge(browser, width, height):
    # Lazy credit shelves only load once the biography scrolls near them.
    for _ in range(36):
        settle(browser, .5)
        badge = control(browser, 'Change status for Interstellar · Loved It', exact=True)
        if badge and 155 < badge['y'] < height * .5:
            settle(browser, .6)
            if control(browser, 'Interstellar', role='button'):
                return
        delta = badge['y'] - 230 if badge else 210
        browser.call('Input.dispatchMouseEvent', type='mouseWheel',
                     x=int(width * .65), y=int(height * .75), deltaX=0, deltaY=delta)
    raise TimeoutError('No marked poster visible')


def verify(browser, out):
    # Use the public detail controls so this also exercises persistence on reload.
    for path, status in [
        ('movie/27205', 'Loved It'), ('tv/1396', 'Liked It'),
        ('movie/155', 'Watched'), ('movie/157336', 'Loved It'),
        ('tv/66732', 'Watched'), ('movie/693134', 'Liked It'),
        ('movie/872585', 'Watched'), ('movie/680', 'Want to Watch'),
        ('tv/95396', 'Want to Watch'),
    ]:
        document(browser, '/' + path, 'Viewing status for')
        tap(browser, 'Viewing status for')
        browser.wait(lambda: control(browser, status, exact=True), status)
        tap(browser, status, exact=True)
        browser.wait(lambda: control(browser, '· ' + status), 'status persisted')
        print(path, status, flush=True)
        settle(browser)
    for width, height, layout in [(1440, 940, 'desktop'), (390, 844, 'mobile')]:
        document(browser, '/library/watchlist', 'Want to Watch', width=width, height=height)
        browser.wait(lambda: control(browser, 'Change status for Pulp Fiction'), 'bookmark')
        if layout == 'mobile':
            settle(browser)
            screenshot(browser, out, 'bookmarks-mobile')
        tap(browser, 'Watched')
        browser.wait(lambda: control(browser, 'Loved It', exact=True), 'watched filters')
        settle(browser, 1.6)
        screenshot(browser, out, 'library-' + layout)
        tap(browser, 'List view')
        settle(browser)
        screenshot(browser, out, 'list-' + layout)
        document(browser, '/search?q=Inception&scope=movie', 'Inception 2010',
                 width=width, height=height)
        settle(browser, 1)
        tap(browser, 'Change status for Inception')
        browser.wait(lambda: control(browser, 'Unmarked', exact=True), 'poster menu')
        screenshot(browser, out, 'poster-' + layout)
        tap(browser, 'Liked It', exact=True)
        browser.wait(lambda: control(browser, 'Change status for Inception · Liked It'), 'badge updated')
        tap(browser, 'Inception 2010')
        browser.wait(lambda: control(browser, 'Viewing status for Inception · Liked It'), 'detail synced')
        tap(browser, 'Viewing status for Inception')
        tap(browser, 'Loved It', exact=True)
        browser.wait(lambda: control(browser, 'Viewing status for Inception · Loved It'), 'detail changed')
        document(browser, '/person/525', 'Biography', width=width, height=height)
        reveal_badge(browser, width, height)
        settle(browser, 1.2)
        screenshot(browser, out, 'known-for-' + layout)
        document(browser, '/person/525/filmography', 'Relevance', width=width, height=height)
        if layout == 'mobile':
            tap(browser, 'Grid', exact=True)
        reveal_badge(browser, width, height)
        settle(browser, 1)
        screenshot(browser, out, 'filmography-' + layout)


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
        except TimeoutError:
            screenshot(browser, args.out, 'timeout')
            raise
