"""Project sessions against a fake Hyprland and a real, private tmux.

Nothing here reaches the running desktop: hyprctl, qs, notify-send and every
program that would open a window are stand-ins found first on PATH.
"""
import importlib.machinery
import importlib.util
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import time
import unittest
from unittest import mock

TOOL = Path(__file__).resolve().parents[1] / "bin/marble-project"
HYPRCTL = r'''
import fcntl, json, os, re, sys
from urllib.parse import unquote
root = os.environ["FAKE"]
lock = open(root + "/lock", "a"); fcntl.flock(lock, fcntl.LOCK_EX)
state = json.load(open(root + "/hypr"))
tsv = os.environ["XDG_STATE_HOME"] + "/marble/desktops.tsv"
def write():
    json.dump(state, open(root + "/hypr", "w"))
    with open(tsv, "w") as f:
        f.write(f"{state['current']}\t-1\t{state['next']}\n")
        f.writelines(f"{i}\t2\t{n}\n" for i, n in state["desktops"])
if sys.argv[1] == "clients":
    print(json.dumps(state["clients"])); sys.exit()
if sys.argv[1] == "open":  # a window appears
    app, pid = sys.argv[2], int(sys.argv[3])
    want = state.pop("expect", None)
    ws = want[1] if want and want[0] == app.lower() else state["current"] * 10 + 2
    state["count"] = n = state.get("count", 0) + 1
    state["clients"].append({"address": hex(4096 + n), "mapped": True, "class": app, "title": " ".join(sys.argv[4:]) or app,
        "pid": pid, "workspace": {"id": ws}, "floating": bool(want and want[2]), "at": [1, 2], "size": [300, 200], "focusHistoryID": 100 - n})
    write(); sys.exit()
code = sys.argv[2]
open(root + "/calls", "a").write(code + "\n")
if m := re.search(r'command\("(\w+)",(\d+),"(.*)"\)', code):
    action, number, name = m[1], int(m[2]), unquote(m[3])
    if action == "new":
        state["desktops"].append([state["next"], name]); state["current"] = state["next"]; state["next"] += 1
    elif action == "switch": state["current"] = number
    elif action == "delete" and not any(c["workspace"]["id"] // 10 == number for c in state["clients"]):
        state["desktops"] = [d for d in state["desktops"] if d[0] != number]
        if state["current"] == number: state["current"] = state["desktops"][0][0]
elif m := re.search(r'expect\("(.*?)",(\d+)(,\{.*\})?\)', code): state["expect"] = [unquote(m[1]), int(m[2]), m[3]]
elif m := re.search(r'close\(\{window="address:(\w+)"', code):
    state["clients"] = [c for c in state["clients"] if c["address"] != m[1] or c["title"] == "Unsaved"]
write()
'''
APP = '''
import os, subprocess, sys
name = os.path.basename(sys.argv[0])
open(os.environ["FAKE"] + "/ran", "a").write(" ".join([name, *sys.argv[1:]]) + " in " + os.getcwd() + "\\n")
app = {"ghostty": "com.mitchellh.ghostty", "gtk-launch": "Notes-App"}.get(name, name)
if app != "stuck": subprocess.run(["hyprctl", "open", app, str(os.getpid())])
'''


class Projects(unittest.TestCase):
    def setUp(self):
        self.root = Path(tempfile.mkdtemp(prefix="mp"))
        self.addCleanup(shutil.rmtree, self.root, True)
        home, fakes = self.root / "home", self.root / "bin"
        for d in (home / "Programming/College/RPS", home / "Programming/Personal/LLM/docs", home / "Programming/Personal/LLM-worktrees",
                  home / "Programming/College/ProjectWeek-404", home / ".local/share/applications", fakes, self.root / "run", self.root / "state/marble"):
            d.mkdir(parents=True)
        (home / "Programming/College/ProjectWeek-404/.git").write_text("gitdir: elsewhere")
        (home / ".local/share/applications/notes.desktop").write_text("[Desktop Entry]\nName=Notes\nStartupWMClass=Notes-App\n")
        for name, code in {"hyprctl": HYPRCTL, **{n: APP for n in ("ghostty", "chromium", "thunar", "gtk-launch", "viewer")},
                           "qs": 'import os,sys; open(os.environ["FAKE"]+"/qs","a").write("|".join(sys.argv[1:])+"\\n")'}.items():
            (fakes / name).write_text("#!/usr/bin/python3\n" + code)
            (fakes / name).chmod(0o755)
        self.home = home
        env = {"PATH": f"{fakes}:/usr/bin", "HOME": str(home), "FAKE": str(self.root), "XDG_RUNTIME_DIR": str(self.root / "run"),
               "XDG_STATE_HOME": str(self.root / "state"), "TMUX_TMPDIR": str(self.root / "run"), "SHELL": "/bin/sh",
               "HYPRLAND_INSTANCE_SIGNATURE": "one", "LANG": "C.UTF-8", "TERM": "xterm"}
        patch = mock.patch.dict(os.environ, env, clear=True)
        patch.start()
        self.addCleanup(patch.stop)
        self.addCleanup(subprocess.run, ["tmux", "kill-server"], stderr=subprocess.DEVNULL)
        self.hypr(current=0, next=7, desktops=[[0, "Main"]], clients=[])
        loader = importlib.machinery.SourceFileLoader("marble_project", str(TOOL))
        self.m = importlib.util.module_from_spec(importlib.util.spec_from_loader("marble_project", loader))
        loader.exec_module(self.m)
        self.m.review.destination = mock.Mock(side_effect=RuntimeError("no terminal"))
        self.db = self.m.database()
        self.addCleanup(self.db.close)
        self.said = []
        self.m.say = self.said.append

    def hypr(self, **changes):
        path = self.root / "hypr"
        state = {**(json.loads(path.read_text()) if path.exists() else {}), **changes}
        path.write_text(json.dumps(state))
        subprocess.run(["hyprctl", "eval", ""], check=True)
        return state

    def window(self, app, title="", pid=None):
        subprocess.run(["hyprctl", "open", app, str(pid or os.getpid()), title], check=True)

    def item(self, name):
        return next(i for i in self.m.listing(self.db) if i["name"] == name)

    def ran(self):
        path = self.root / "ran"
        return path.read_text().splitlines() if path.exists() else []

    def tmux(self, *args):
        return subprocess.run(["tmux", *args], check=True, capture_output=True, text=True).stdout.strip()

    def names(self):
        return {s["name"] for s in self.m.sessions()}

    def test_list_hides_worktrees_and_follows_renames(self):
        self.assertEqual({i["name"] for i in self.m.listing(self.db)}, {"Main", "RPS", "LLM"})
        self.hypr(desktops=[[0, "Home base"]])
        self.assertEqual({i["name"] for i in self.m.listing(self.db)}, {"Home base", "RPS", "LLM"})
        self.assertTrue(self.item("Home base")["here"])

    def test_close_and_reopen(self):
        llm = str(self.home / "Programming/Personal/LLM")
        self.m.open_project(self.db, llm)
        self.assertEqual(self.item("LLM")["desktop"], 7)
        self.assertFalse(self.item("LLM")["ask"])
        (self.home / "paper.pdf").touch()
        viewer = subprocess.Popen(["sleep", "60"])
        self.addCleanup(viewer.kill)
        self.window("com.mitchellh.ghostty", "shell")
        self.window("thunar", "docs - Thunar")
        self.window("viewer", "paper", viewer.pid)
        self.window("Notes-App", "one")
        self.window("Notes-App", "two")
        real = self.m.process
        self.m.process = lambda pid, what: (["viewer", "paper.pdf"] if what == "cmdline" else str(self.home)) if pid == viewer.pid else real(pid, what)
        self.m.close(self.db, llm)
        self.assertEqual(self.said[-1], "LLM closed  ·  5 windows remembered")
        item = self.item("LLM")
        self.assertEqual((item["desktop"], item["saved"], item["ask"]), (-1, 4, True))
        with self.assertRaises(self.m.Undecided):
            self.m.open_project(self.db, llm)
        self.m.open_project(self.db, llm, "--restore")
        self.assertEqual(self.ran(), [f"ghostty --working-directory={llm} in {llm}", f"thunar --window {llm}/docs in {llm}",
                                      f"viewer paper.pdf in {self.home}", f"gtk-launch notes in {llm}"])
        self.assertEqual(self.said[-1], "LLM  ·  4 windows reopened")
        self.assertEqual({w["workspace"]["id"] for w in self.m.clients()}, {82})
        # A program that runs only once is not started again; one that fails to show up is named.
        self.db.execute("UPDATE window SET app = 'Ghost' WHERE app = 'thunar'")
        wait = self.m.wait
        with mock.patch.object(self.m, "wait", lambda seconds, test: wait(1, test)):
            self.m.open_project(self.db, llm, "--restore")
        self.assertEqual(self.said[-1], "LLM  ·  2 windows reopened  ·  not Ghost, Notes-App")
        self.assertEqual(len(self.ran()), 7)
        self.assertEqual(self.db.execute("SELECT hold FROM project WHERE name='LLM'").fetchone()[0], None)

    def test_logout_keeps_the_saved_windows(self):
        self.window("thunar", "home - Thunar")
        self.assertTrue(self.m.save(self.db))
        self.hypr(clients=[])
        self.assertFalse(self.m.save(self.db))
        self.assertEqual((self.item("Main")["saved"], self.item("Main")["ask"]), (1, False))
        with mock.patch.dict(os.environ, HYPRLAND_INSTANCE_SIGNATURE="two"):
            self.assertTrue(self.item("Main")["ask"])
            self.m.open_project(self.db, "Main", "--fresh")
            self.assertEqual((self.item("Main")["saved"], self.item("Main")["ask"]), (1, False))
        self.assertEqual(self.ran(), [])

    def test_a_refused_close_changes_nothing(self):
        self.m.open_project(self.db, "Essay")
        self.window("thunar", "home - Thunar")
        self.window("editor", "Unsaved")
        with mock.patch.object(self.m, "wait", lambda seconds, test: test()), self.assertRaisesRegex(self.m.Problem, "1 window still open"):
            self.m.close(self.db, "Essay")
        self.m.save(self.db)
        self.assertEqual((self.item("Essay")["saved"], self.item("Essay")["desktop"]), (2, 7))
        self.window("thunar", "again")
        self.m.reopened(self.db, self.m.clients()[-1]["address"][2:] + ",72,thunar,again")
        self.m.save(self.db)
        self.assertEqual(self.item("Essay")["apps"][0], "Thunar")

    def test_browser_tabs(self):
        listed = [{"tabs": [{"url": "https://a.si/", "title": "A", "active": False}, {"url": "chrome://newtab/", "title": "B", "active": True}]}]
        for title in ("B - Chromium", "Secret - Chromium"):
            self.window("chromium", title)
        with mock.patch.object(self.m, "tabs", lambda pid: json.loads(json.dumps(listed))):
            self.m.save(self.db)
        rows = self.db.execute("SELECT title, launch FROM window").fetchall()
        self.assertEqual([(r["title"], json.loads(r["launch"])["argv"]) for r in rows], [("B - Chromium", ["chromium", "--new-window", "https://a.si/"])])

    def test_tmux_goes_with_the_project(self):
        self.tmux("new-session", "-d", "-s", "main", "-c", str(self.home))
        self.tmux("new-session", "-d", "-s", "LLM", "-c", str(self.home / "Programming/Personal/LLM"))
        self.hypr(desktops=[[0, "Main"], [7, "Slate"]], next=8)
        self.m.link(self.db, "Slate", str(self.home / "Programming/Personal/LLM"))
        self.assertNotIn("LLM", {i["name"] for i in self.m.listing(self.db)})
        row = lambda name: self.db.execute("SELECT * FROM project WHERE name = ?", (name,)).fetchone()  # noqa: E731
        for name in ("Main", "Slate"):
            self.m.ensure_tmux(self.db, row(name))
        self.assertEqual((row("Main")["tmux"], row("Slate")["tmux"]), ("main", "LLM"))
        self.m.open_project(self.db, "Chores")
        self.assertIsNone(self.m.ensure_tmux(self.db, row("Chores")))
        self.m.open_project(self.db, str(self.home / "Programming/College/RPS"))
        self.m.ensure_tmux(self.db, row("RPS"))
        self.m.ensure_tmux(self.db, row("RPS"))
        self.assertEqual(self.names(), {"main", "LLM", "RPS"})

    def test_offer_and_adopt(self):
        self.tmux("new-session", "-d", "-s", "main", "-c", str(self.home))
        folder = self.home / "Programming/College/RPS"
        self.tmux("new-session", "-d", "-s", "-odd it's", "-c", str(folder))
        real = self.m.sessions
        aged = lambda: [{**s, "server": "1:" + str(int(s["server"].split(":")[1]) - 300)} for s in real()]  # noqa: E731
        self.m.hook(self.db, "-odd it's")
        self.assertFalse((self.root / "qs").exists(), "sessions the plugins bring back are not news")
        with mock.patch.object(self.m, "sessions", aged):
            self.m.hook(self.db, "main")
            self.m.hook(self.db, "-odd it's")
        self.assertEqual((self.root / "qs").read_text(), f"ipc|call|projects|offer|-odd it's|RPS\n")
        self.m.adopt(self.db, "-odd it's")
        item = self.item("RPS")
        self.assertEqual((item["desktop"], item["tmux"], item["path"]), (7, "-odd it's", str(folder)))
        with mock.patch.object(self.m, "sessions", aged):
            self.m.hook(self.db, "-odd it's")
        self.assertEqual(len((self.root / "qs").read_text().splitlines()), 1)

    def test_a_week_unused(self):
        day, now = 86400, time.time()
        for name in ("main", "old", "server", "edit"):
            self.tmux("new-session", "-d", "-s", name, "-c", str(self.home))
        self.tmux("new-window", "-d", "-t", "old:", "-c", str(self.home / "Programming/College/RPS"))
        self.tmux("send-keys", "-t", "server", "exec sleep 600", "Enter")
        self.tmux("send-keys", "-t", "edit", "nvim -u NONE -i NONE " + str(self.home / "draft"), "Enter")
        time.sleep(1.2)
        self.tmux("send-keys", "-t", "edit", "ihello", "Escape")
        time.sleep(0.6)
        self.m.ensure(self.db, "Old one")
        self.m.link(self.db, "Old one", "tmux:old")
        for d in range(7):
            self.assertEqual(self.m.sweep(self.db, now + d * 0.99 * day), [])
        # the plugins bring them back in a new server: the clock goes on
        real = self.m.sessions
        later = lambda: [{**s, "server": "9:" + str(int(now + 6.5 * day)), "created": int(now + 6.5 * day) + 5} for s in real()]  # noqa: E731
        with mock.patch.object(self.m, "sessions", later):
            self.assertEqual(self.m.sweep(self.db, now + 6.9 * day), [])
            self.assertEqual(self.m.sweep(self.db, now + 7.1 * day), ["old"])
        self.assertEqual(self.names(), {"main", "server", "edit"})
        row = self.db.execute("SELECT * FROM project WHERE name = 'Old one'").fetchone()
        self.assertEqual(json.loads(row["layout"])[1][1], str(self.home / "Programming/College/RPS"))
        self.m.ensure_tmux(self.db, row)
        self.assertIn(str(self.home / "Programming/College/RPS"), self.tmux("list-windows", "-t", "old", "-F", "#{pane_current_path}"))

    def test_holidays_and_new_sessions_with_old_names(self):
        day, now = 86400, time.time()
        self.tmux("new-session", "-d", "-s", "keep")
        self.tmux("new-session", "-d", "-s", "scratch")
        time.sleep(0.4)  # until the shells have taken over from tmux
        for d in range(6):
            self.m.sweep(self.db, now + d * 0.9 * day)
        self.assertEqual(self.m.sweep(self.db, now + 20 * day), [])
        self.tmux("kill-session", "-t", "scratch")
        self.m.sweep(self.db, now + 20.5 * day)
        self.tmux("new-session", "-d", "-s", "scratch")
        self.assertEqual(self.m.sweep(self.db, now + 21 * day), [])
        self.assertEqual(self.m.sweep(self.db, now + 21.9 * day), [])
        self.assertEqual(self.m.sweep(self.db, now + 22.8 * day), ["keep"])


if __name__ == "__main__":
    unittest.main()
