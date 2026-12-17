"""Live People checks on a local release, with timing from the collaborator tap."""
import argparse
import sys
from pathlib import Path
import time

from phase1_web_benchmark import chrome, serve
from phase3_web_verification import control, document, screenshot, tap
from phase72_verification import settle


def ranked(browser):
    return browser.evaluate(r"""(() => {
      const labels = [];
      function scan(root) {
        for (const el of root.querySelectorAll('[role=button]')) {
          const text = el.getAttribute('aria-label') || el.textContent.trim();
          if (/ (?:19|20)\d{2} · /.test(text)) labels.push(text);
        }
        for (const host of root.querySelectorAll('flt-glass-pane, flt-scene-host, flt-semantics-host'))
          if (host.shadowRoot) scan(host.shadowRoot);
      }
      scan(document);
      return [...new Set(labels)].slice(0, 6);
    })()""")


def verify(browser, out):
    def wait(label):
        return browser.wait(lambda: control(browser, label), label, seconds=35)

    def choose(label):
        wait(label)
        tap(browser, label)
        settle(browser, .5)

    document(browser, '/person/525', 'Career highlights', height=1100)
    settle(browser, 1.5)
    print('Nolan', ranked(browser), flush=True)
    screenshot(browser, out, 'desktop-profile')
    network_start = len(browser.network)
    scan_seconds = 0
    for trial in ['first', 'revisit']:
        before = len(browser.network)
        point = wait('Collaborators')
        start = time.monotonic()
        browser.click(point)
        browser.wait(lambda: control(browser, 'shared title', role='button'), 'first shared count')
        first = time.monotonic()
        wait('Check more credits')
        elapsed = time.monotonic() - start
        calls = [path for path, _ in browser.network[before:] if path.endswith('/credits') or path.endswith('/aggregate_credits')]
        print(trial, 'first result ms', round(1000*(first-start)), 'batch ms', round(1000*elapsed),
              'requests', len(calls), 'distinct', len(set(calls)), flush=True)
        if trial == 'first':
            scan_seconds += elapsed
            settle(browser, 1)
            screenshot(browser, out, 'desktop-collaborators')
            choose('Known for')
        else:
            assert not calls
    choose('Actors')
    choose('Movies')
    shared = control(browser, 'shared title', role='button')
    browser.click(shared)
    settle(browser, 1)
    browser.call('Input.dispatchMouseEvent', type='mouseWheel', x=750, y=710, deltaX=0, deltaY=420)
    settle(browser, .8)
    wait('Shared productions')
    screenshot(browser, out, 'desktop-shared')
    choose('Michael Caine')
    browser.wait(lambda: browser.evaluate("location.hash.startsWith('#/person/') && !location.hash.startsWith('#/person/525')"), 'next profile')
    wait('Career highlights')
    browser.evaluate('history.back()')
    wait('Shared productions')
    print('Profile navigation and shared shelf restored', flush=True)
    browser.call('Input.dispatchMouseEvent', type='mouseWheel', x=750, y=300, deltaX=0, deltaY=-1300)
    settle(browser, .8)
    for _ in range(8):
        if control(browser, 'Complete ·'):
            break
        more = control(browser, 'Check more credits') or control(browser, 'Retry ')
        if not more:
            break
        start = time.monotonic()
        browser.click(more)
        settle(browser, .2)
        browser.wait(lambda: control(browser, 'Check more credits') or control(browser, 'Complete ·')
                     or control(browser, 'Retry '), 'batch complete', seconds=45)
        scan_seconds += time.monotonic() - start
    paths = [path for path, _ in browser.network[network_start:] if path.endswith(('/credits', '/aggregate_credits'))]
    print('Full scan', bool(control(browser, 'Complete ·')), 'active ms', round(scan_seconds*1000),
          'requests', len(paths), 'distinct', len(set(paths)), flush=True)
    screenshot(browser, out, 'desktop-scan')
    document(browser, '/discover', 'Advanced Discover', height=1000)
    choose('People')
    wait('Popular now')
    settle(browser, 1.6)
    screenshot(browser, out, 'desktop-people')
    choose('Directors')
    wait('Credited on top-rated movies')
    settle(browser, 2)
    choose('Appearance')
    choose('Light')
    screenshot(browser, out, 'desktop-directors')
    document(browser, '/discover/people?q=Christopher%20Nolan&profession=directing', 'Christopher Nolan', height=1000)
    wait('Christopher Nolan · Person')
    choose('Christopher Nolan · Person')
    wait('Career highlights')
    for pid, name in [(1356210,'brown'), (234352,'robbie'), (31,'hanks'), (7467,'fincher')]:
        document(browser, f'/person/{pid}', 'Career highlights', height=1000)
        settle(browser, 1.8)
        titles = ranked(browser)
        print(name, titles, flush=True)
        assert titles
        screenshot(browser, out, 'desktop-' + name)


if __name__ == '__main__':
    sys.stdout.reconfigure(encoding='utf-8')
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
