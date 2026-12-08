"""Resolve app actions for the window that opened the tablet menu."""

import json
import os
from pathlib import Path
import re
import socket
import subprocess
import sys


def command(*args):
    return subprocess.check_output(args, timeout=2, text=True, stderr=subprocess.DEVNULL).rstrip("\n")


def match_client(pid):
    matches = []
    for line in command("tmux", "list-clients", "-F", "#{client_pid}\t#{client_tty}").splitlines():
        client_pid, tty = line.split("\t", 1)
        while client_pid.isdecimal() and int(client_pid) > 1:
            if int(client_pid) == pid:
                matches.append(tty)
                break
            try:
                status = Path(f"/proc/{client_pid}/stat").read_text().rsplit(")", 1)[1]
                client_pid = status.split()[1]
            except (OSError, IndexError):
                break
    return matches[0] if len(matches) == 1 else None


def rows(*args, fields):
    return (line.split("\t", fields - 1) for line in command("tmux", *args).splitlines())


def tmux_menu(pid):
    tty = match_client(pid)
    if not tty:
        return None

    current_session, current_window, current_pane = command(
        "tmux", "display-message", "-c", tty, "-p", "#{session_id} #{window_id} #{pane_id}"
    ).split()
    panes = {}
    seen = set()
    for window, pane, title in rows(
        "list-panes", "-a", "-F", "#{window_id}\t#{pane_id}\t#{pane_title}", fields=3
    ):
        if pane not in seen:
            panes.setdefault(window, []).append((pane, title or pane))
            seen.add(pane)

    windows = {}
    for session, window, index, name in rows(
        "list-windows", "-a", "-F", "#{session_id}\t#{window_id}\t#{window_index}\t#{window_name}", fields=4
    ):
        target = f"{session}:{window}"
        windows.setdefault(session, []).append({
            "label": f"{index}  {name}",
            "action": target,
            "active": session == current_session and window == current_window,
            "children": [
                {"label": title, "action": f"{target}.{pane}",
                 "active": session == current_session and pane == current_pane}
                for pane, title in panes.get(window, [])
            ],
        })

    return {"title": "tmux · Sessions", "items": [
        {"label": name, "action": session, "active": session == current_session,
         "children": windows.get(session, [])}
        for session, name in rows("list-sessions", "-F", "#{session_id}\t#{session_name}", fields=2)
    ]}


def chromium(pid, request):
    with socket.socket(socket.AF_UNIX) as connection:
        connection.settimeout(2)
        connection.connect(str(Path(os.environ["XDG_RUNTIME_DIR"]) / f"marble-chromium-tabs-{pid}.sock"))
        connection.sendall(json.dumps(request).encode() + b"\n")
        with connection.makefile("rb") as stream:
            return json.loads(stream.read(1_000_001))


def browser_menu(pid):
    search = {"label": "Search in a new tab", "action": "search", "search": True}
    try:
        tabs = chromium(pid, {"action": "list"})["tabs"]
        if tabs:
            return {
                "title": "Chromium · Tabs",
                "items": [search, *[
                    {"label": tab.get("title") or "Untitled tab", "action": str(tab["id"]),
                     "active": tab.get("active", False)} for tab in tabs
                ]],
            }
    except (OSError, ValueError, KeyError):
        pass
    return {"title": "Chromium · Tabs", "items": [
        search,
        {"label": "Previous tab", "action": "previous"},
        {"label": "Next tab", "action": "next"},
    ]}


def shortcut(address, key):
    if not re.fullmatch(r"0x[0-9a-fA-F]+", address):
        raise ValueError("Invalid window address")
    expression = f'hl.dsp.send_shortcut({{mods="CTRL", key="{key}", window="address:{address}"}})'
    if command("hyprctl", "dispatch", expression) != "ok":
        raise ValueError("Could not send shortcut")


def dispatch(*arguments):
    if arguments == ("current",):
        window = json.loads(command("hyprctl", "-j", "activewindow"))
        if not window.get("address") or not window.get("pid"):
            return None
        target = {
            "address": window["address"], "pid": window["pid"],
            "app": window.get("class", "").lower(),
        }
        return {"target": target, "page": dispatch(
            "list", str(target["pid"]), target["app"], target["address"]
        )}

    mode, pid, app, address, *rest = arguments
    pid = int(pid)
    if mode == "list":
        if app == "chromium":
            return browser_menu(pid)
        if app == "spotify":
            return {"title": "Spotify", "items": [
                {"label": "Search Spotify", "action": "search", "search": True},
            ]}
        try:
            return tmux_menu(pid)
        except (OSError, subprocess.SubprocessError, ValueError):
            return None

    window = json.loads(command("hyprctl", "-j", "activewindow"))
    if window.get("address") != address or window.get("pid") != pid:
        raise ValueError("The target window changed")

    action = rest[0]
    if app == "chromium":
        keys = {"search": "T", "previous": "Prior", "next": "Next"}
        if action in keys:
            shortcut(address, keys[action])
        elif not chromium(pid, {"action": "select", "id": int(action)}).get("ok"):
            raise ValueError("The Chromium tab changed")
    elif app == "spotify" and action == "search":
        shortcut(address, "K")
    else:
        tty = match_client(pid)
        if not tty or not re.fullmatch(r"\$\d+(?::@\d+(?:\.%\d+)?)?", action):
            raise ValueError("The tmux client changed")
        command("tmux", "switch-client", "-c", tty, "-t", action)
    return True


if __name__ == "__main__":
    try:
        print(json.dumps(dispatch(*sys.argv[1:])))
    except (OSError, subprocess.SubprocessError, ValueError, KeyError):
        sys.exit(1)
