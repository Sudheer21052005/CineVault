"""Live People checks for an isolated Android device running the release APK."""
import argparse
from pathlib import Path
import time

from phase3_android_verification import GraphEmulator


def verify(device, out):
    def capture(name):
        time.sleep(1.5)
        device.capture(out, 'android-' + name)

    device.open_route('/discover')
    device.choose('People')
    device.find('Popular now')
    capture('people')
    device.choose('Writers')
    device.find('Credited on top-rated movies')
    capture('writers')
    device.open_route('/discover/people?q=Christopher%20Nolan&profession=directing')
    device.tap(device.find('Christopher Nolan · Person'))
    device.find('Career highlights')
    capture('profile')
    tab = device.find('Collaborators')
    start = time.monotonic()
    device.tap(tab)
    device.find('Check more credits')
    print('Android first batch observed after', round((time.monotonic()-start)*1000), 'ms', flush=True)
    device.find('Partial results')
    capture('collaborators')
    device.open_label('Actors', exact=True)
    device.open_label('Movies', exact=True)
    device.seek('Michael Caine')
    device.command('shell', 'input', 'swipe', '775', '1830', '775', '685', '520')
    time.sleep(.8)
    device.tap(device.seek('shared title'))
    time.sleep(.6)
    device.seek('Shared productions')
    capture('shared')
    device.tap(device.find('Michael Caine'))
    device.find('Career highlights')
    capture('next-profile')
    device.back()
    device.find('Shared productions')
    device.back()
    device.find('Christopher Nolan')
    device.choose('Appearance')
    device.choose('Light')
    capture('restored')
    device.open_route('/person/1356210')
    device.find('Stranger Things')
    capture('brown')
    device.choose('Photos')
    device.find('Photographs')
    capture('photos')
    device.choose('Upcoming works')
    capture('upcoming')
    device.choose('Known for')
    device.choose('Quick Log')
    device.tap(device.find('Stranger Things 2016'))
    device.choose('Undo')
    device.choose('Exit Quick Log')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--device', required=True)
    parser.add_argument('--out', type=Path, required=True)
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    phone = GraphEmulator(args.device)
    try:
        verify(phone, args.out)
    except (TimeoutError, AssertionError):
        phone.capture(args.out, 'android-timeout')
        raise
