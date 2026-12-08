"""Map the ExpertBook's display accelerometer to its panel, touch and pen."""

from importlib import import_module
from pathlib import Path
from subprocess import SubprocessError
import sys
import time

# Display previews and tablet rotation preserve the same output properties.
display = import_module("display-layout")


def read_orientation(sensor):
    x, y, z = [int((sensor / f"in_accel_{axis}_raw").read_text()) for axis in "xyz"]
    # Near-flat devices retain their previous orientation. A clear lead on
    # one axis keeps diagonal holds and brief movements from flipping it.
    if abs(x) > 1.25 * max(abs(y), abs(z)):
        return 1 if x > 0 else 3
    if abs(y) > 1.25 * max(abs(x), abs(z)):
        return 2 if y > 0 else 0
    return None


def watch():
    sensor = next(Path("/sys/bus/iio/devices").glob("*/in_accel_x_raw")).parent
    last = pending = None
    while True:
        orientation = read_orientation(sensor)
        if orientation is not None and orientation == pending and orientation != last:
            print(orientation, flush=True)
            last = orientation
        pending = orientation
        time.sleep(0.35)


def apply_rotation(transform):
    outputs = display.monitors()
    panel = next(m for m in outputs if m["name"] == "eDP-1" and not m["disabled"])
    mirrored = any(not m["disabled"] and m["mirrorOf"] == panel["name"] for m in outputs)
    target = 0 if mirrored else panel["transform"] if transform < 0 else transform
    if panel["transform"] != target:
        rule = display.snapshot(panel)
        rule["transform"] = target
        display.apply(rule)

    # Touch input has its own calibration matrix in Hyprland. The integrated
    # pen uses the same matrix, while external touch and pen devices keep theirs.
    display.eval_lua(
        f'hl.device({{name="elan9008:00-04f3:2de1", output="eDP-1", transform={target}}}); '
        f'hl.device({{name="elan9008:00-04f3:2de1-stylus", output="eDP-1", transform={target}}})'
    )
    print("mirror" if mirrored else target, flush=True)


if __name__ == "__main__":
    try:
        if sys.argv[1] == "watch":
            watch()
        else:
            apply_rotation(int(sys.argv[1]))
    except (OSError, StopIteration, ValueError, RuntimeError, SubprocessError) as error:
        if sys.argv[1] == "watch":
            print(-1, flush=True)
        else:
            sys.exit(str(error))
