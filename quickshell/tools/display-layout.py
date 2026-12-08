"""Preview a Hyprland layout. EOF, timeout or failed apply restores outputs."""
import json
import select
import subprocess
import sys


def monitors():
    return json.loads(subprocess.check_output(["hyprctl", "monitors", "all", "-j"], timeout=3))


def eval_lua(expression):
    result = subprocess.check_output(["hyprctl", "eval", expression], text=True, timeout=3)
    if result.strip() not in ("", "ok"):
        raise RuntimeError(result.strip())


def apply(rule):
    fields = ", ".join(key + "=" + json.dumps(value) for key, value in rule.items())
    eval_lua("hl.monitor({" + fields + "})")


def snapshot(m):
    if m["disabled"]:
        return dict(output=m["name"], disabled=True)
    rule = dict(output=m["name"], mode=f'{m["width"]}x{m["height"]}@{m["refreshRate"]}',
                position=f'{m["x"]}x{m["y"]}', scale=m["scale"], transform=m["transform"])
    if m["mirrorOf"] != "none":
        rule["mirror"] = m["mirrorOf"]
    return rule


def preview(output, layout):
    devices = monitors()
    panel = next(m for m in devices if m["name"].startswith("eDP-"))
    external = next(m for m in devices if m["name"] == output and output.startswith("HDMI-"))
    saved = [snapshot(m) for m in (panel, external)]
    kept = False
    try:
        if panel["disabled"]:
            apply(dict(output=panel["name"], mode="preferred", position="0x0", scale=2))
            panel = next(m for m in monitors() if m["name"] == panel["name"])
        right = panel["x"] + round(panel["width"] / panel["scale"])
        rule = dict(output=output, mode="preferred", position=f'{right}x{panel["y"]}', scale=1)
        if layout == "Mirror":
            rule["mirror"] = panel["name"]
        apply(rule)
        if layout == "External only":
            if not any(m["name"] == output and not m["disabled"] for m in monitors()):
                raise RuntimeError("External output unavailable")
            apply(dict(output=panel["name"], disabled=True))
        print("confirm", flush=True)
        kept = bool(select.select([sys.stdin], [], [], 12)[0] and sys.stdin.readline().strip() == "keep")
    finally:
        if not kept:
            for rule in sorted(saved, key=lambda rule: bool(rule.get("disabled"))):
                apply(rule)
    print("kept" if kept else "restored", flush=True)


if __name__ == "__main__":
    try:
        preview(*sys.argv[1:])
    except (OSError, StopIteration, RuntimeError, subprocess.SubprocessError, KeyError):
        print("error", flush=True)
