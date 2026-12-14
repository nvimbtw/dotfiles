"""Follow the ExpertBook's SW_TABLET_MODE, including its initial state."""

import fcntl
import os
from pathlib import Path
import select
import time

# EVIOCGSW(4) on Linux x86_64. SW_TABLET_MODE is bit 1.
EVIOCGSW = 0x8004451B
SW_TABLET_MODE = 1
INTEL_HID = Path("/sys/devices/platform/INTC1051:00/input")


def switch_device():
    # intel-hid can create the switch only on the first fold after boot.
    for event in INTEL_HID.glob("input*/event*"):
        if (event.parent / "name").read_text().strip() == "Intel HID switches":
            return Path("/dev/input") / event.name
    raise FileNotFoundError("Waiting for Intel HID switches")


def folded(fd):
    bits = fcntl.ioctl(fd, EVIOCGSW, bytes(4))
    return bool(int.from_bytes(bits, "little") & (1 << SW_TABLET_MODE))


def states(fd):
    previous = None
    while True:
        # Read the current state even after a burst, lost events or resume.
        current = folded(fd)
        if current != previous:
            yield "on" if current else "off"
            previous = current
        if select.select([fd], [], [], 5)[0] and not os.read(fd, 4096):
            return


def watch():
    fallback = False
    while True:
        try:
            with switch_device().open("rb", buffering=0) as device:
                for state in states(device.fileno()):
                    print(state, flush=True)
                    fallback = False
        except OSError:
            pass
        if not fallback:
            print("fallback", flush=True)
            fallback = True
        time.sleep(1)


if __name__ == "__main__":
    watch()
