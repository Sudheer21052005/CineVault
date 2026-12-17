"""Exercise a fresh release install on a disposable Pixel emulator."""
import argparse
from pathlib import Path
import time

from phase3_android_verification import GraphEmulator


def verify(device, out):
    def ime(shown):
        end = time.monotonic() + 8
        while time.monotonic() < end:
            dump = device.command('shell', 'dumpsys', 'input_method')
            if b'mInputShown=' + str(shown).lower().encode() in dump:
                print('Android keyboard visible', shown, flush=True)
                time.sleep(.65)
                return
            time.sleep(.2)
        raise AssertionError('Android keyboard state did not match')

    def bottom_search():
        return device.find('Search', exact=True, widget_class='android.widget.Button')

    device.open_route('/search?q=Inception&scope=movie')
    poster = device.find('Inception 2010')
    search = bottom_search()
    device.tap(search)
    ime(True)
    device.back()
    ime(False)
    device.find('Inception 2010')
    device.capture(out, 'android-dismissed')
    device.tap(search)
    ime(True)
    device.capture(out, 'android-refocused')
    assert device.find('Inception', widget_class='android.widget.EditText')['focused'] == 'true'
    device.back()
    ime(False)
    device.find('Inception 2010')
    device.choose('Quick Log')
    time.sleep(.7)
    device.tap(poster)
    time.sleep(.6)
    device.capture(out, 'android-quick-log')
    device.choose('Undo')
    time.sleep(.5)
    assert not any('Change status for Inception' in node['content-desc'] for node in device.nodes())
    device.tap(poster)
    device.tap(device.find('Change status for Inception · Watched'))
    device.choose('Loved It')
    device.find('Change status for Inception · Loved It')
    device.choose('Exit Quick Log')
    device.open_route('/search?q=Breaking%20Bad&scope=tv')
    series = device.find('Breaking Bad 2008')
    device.choose('Quick Log')
    time.sleep(.5)
    device.tap(series)
    device.find('Change status for Breaking Bad · Watched')
    device.choose('Exit Quick Log')
    device.open_route('/library/stats')
    device.find('Unique watched · 2')
    device.find('TV shows · 1')
    device.capture(out, 'android-statistics')
    device.open_route('/person/525/filmography')
    device.seek('Relevance')
    device.seek('Grid', exact=True)
    device.command('shell', 'input', 'swipe', str(device.width // 2), str(int(device.height * .8)),
                   str(device.width // 2), str(int(device.height * .19)), '650')
    device.find('Interstellar')
    time.sleep(1)
    device.capture(out, 'android-filmography')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--device', required=True)
    parser.add_argument('--out', required=True, type=Path)
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    phone = GraphEmulator(args.device)
    try:
        verify(phone, args.out)
    except (TimeoutError, AssertionError):
        phone.capture(args.out, 'android-timeout')
        raise
