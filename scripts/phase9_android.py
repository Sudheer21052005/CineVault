"""Compare live artwork on a disposable Android emulator."""
import argparse
from pathlib import Path
import time

from phase3_android_verification import GraphEmulator
from phase9_verification import CASES


def verify(device, out):
    for path, marker, name in CASES:
        device.open_route(path)
        device.find(marker)
        time.sleep(2)
        for mode in ['Dark', 'Light']:
            device.choose('Appearance')
            device.choose(mode)
            time.sleep(.9)
            device.find(marker)
            device.capture(out, 'android-' + name + '-' + mode.lower())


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
