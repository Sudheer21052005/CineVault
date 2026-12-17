"""Run the Advanced Discover release checks on a disposable Android emulator."""
import argparse
from pathlib import Path
import time

from phase3_android_verification import GraphEmulator


def verify(device, out):
    device.open_route('/discover')
    device.find('Advanced Discover')
    time.sleep(2)
    device.capture(out, 'android-discover')
    device.choose('Advanced Discover')
    device.choose('Filters')
    device.find('Discovery filters')
    device.open_label('Action', exact=True)
    device.open_label('Adventure', exact=True)
    device.choose('Match All')
    device.capture(out, 'android-filters')
    device.choose('Apply filters')
    device.find('Match All')
    device.find('Action')
    time.sleep(2)
    device.capture(out, 'android-results')
    for path, marker, name in [
        ('upcoming-movies', ' · Expected ', 'upcoming-movies'),
        ('upcoming-tv', ' · Expected ', 'upcoming-tv'),
        ('now-playing', 'Films in theatrical release.', 'now-playing'),
        ('feed/recent', '90 days', 'recent'),
    ]:
        device.open_route('/discover/' + path)
        device.find(marker)
        time.sleep(2)
        device.capture(out, 'android-' + name)
    device.open_route('/discover/advanced?kind=movie&genre=28,878&match=all&from=1980&until=2020&rating=7.5&viewing=unmarked')
    device.find('From 1980-01-01')
    device.choose('Quick Log')
    device.tap(device.find('Inception 2010'))
    device.choose('Undo')
    device.find('Inception 2010')
    device.choose('Exit Quick Log')
    device.tap(device.find('Inception 2010'))
    device.find('Viewing status for Inception')
    device.back()
    device.find('Through 2020-12-31')
    device.find('Inception 2010')
    device.capture(out, 'android-restored')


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
