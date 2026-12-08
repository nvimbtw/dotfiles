"""Resolve app actions for the window that opened the tablet menu."""

import json
import os
from pathlib import Path
import re
import socket
import subprocess
import sys

from review import ancestors, editor_on_tty


def command(*args):
    return subprocess.check_output(args, timeout=2, text=True, stderr=subprocess.DEVNULL).rstrip("\n")


def match_client(pid):
    matches = []
    for line in command("tmux", "list-clients", "-F", "#{client_pid}\t#{client_tty}").splitlines():
        client_pid, tty = line.split("\t", 1)
        if client_pid.isdecimal() and pid in ancestors(int(client_pid)):
            matches.append(tty)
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


def editor_socket(pid, client):
    if client:
        tty = command("tmux", "display-message", "-p", "-c", client, "#{pane_tty}")
        return editor_on_tty(tty) if tty else None

    # For an editor launched directly in a terminal, require a foreground
    # TUI descended from the terminal and a single unambiguous tty.
    terminals = set()
    try:
        lines = command("ps", "-C", "nvim", "-o", "pid=,tty=,pgid=,tpgid=")
    except subprocess.CalledProcessError:
        return None
    for line in lines.splitlines():
        task, tty, group, foreground = line.split()
        if tty != "?" and group == foreground and pid in ancestors(int(task)):
            terminals.add(tty)
    return editor_on_tty(terminals.pop()) if len(terminals) == 1 else None


def nvim_request(socket_path, action):
    literal = "'" + action.replace("'", "''") + "'"
    expression = f"""luaeval("assert(loadfile(vim.fn.stdpath('config') .. '/lua/tablet_actions.lua'))().request(_A)", {literal})"""
    return command("nvim", "--server", socket_path, "--remote-expr", expression)


def terminal_menu(pid):
    client = match_client(pid)
    tmux = tmux_menu(pid) if client else None
    try:
        socket_path = editor_socket(pid, client)
        if not socket_path:
            return tmux
        page = json.loads(nvim_request(socket_path, "list"))
    except (OSError, RuntimeError, subprocess.SubprocessError, ValueError):
        return tmux

    def bind(items):
        for item in items:
            if "action" in item:
                item["action"] = "nvim:" + json.dumps([socket_path, item["action"]])
            bind(item.get("children", []))

    bind(page["items"])
    if tmux:
        page["items"].append({"label": "tmux", "children": tmux["items"]})
    return page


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
        if not re.search(r"ghostty|kitty|foot|wezterm|alacritty|terminal|konsole|xterm|urxvt|tilix|contour", app) and app != "st":
            return None
        try:
            return terminal_menu(pid)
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
    elif action.startswith("nvim:"):
        socket_path, name = json.loads(action.removeprefix("nvim:"))
        if editor_socket(pid, match_client(pid)) != socket_path or nvim_request(socket_path, name) != "1":
            raise ValueError("The editor or item is no longer available")
    else:
        tty = match_client(pid)
        if not tty or not re.fullmatch(r"\$\d+(?::@\d+(?:\.%\d+)?)?", action):
            raise ValueError("The tmux client changed")
        command("tmux", "switch-client", "-c", tty, "-t", action)
    return True


if __name__ == "__main__":
    try:
        print(json.dumps(dispatch(*sys.argv[1:])))
    except (OSError, RuntimeError, subprocess.SubprocessError, ValueError, KeyError):
        sys.exit(1)
