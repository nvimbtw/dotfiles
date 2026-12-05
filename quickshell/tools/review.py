"""Route local T3 reviews through the user's existing tmux and Neovim."""
import fcntl
import json
import os
from pathlib import Path
import re
import sqlite3
import subprocess
import sys
import time

HOME = Path.home()
HERE = Path(__file__).resolve()
RUNTIME = Path(os.environ["XDG_RUNTIME_DIR"])
DB = Path(os.environ.get("T3CODE_HOME", HOME / ".t3")) / "userdata/statev2.sqlite"
MENU = HERE.parents[1] / "bin/marble-menu"
ACTIVE = {"preparing", "queued", "starting", "running", "waiting"}


def call(*args, check=True):
    result = subprocess.run(args, text=True, capture_output=True, timeout=8)
    if check and result.returncode:
        raise RuntimeError(result.stderr.strip() or f"{args[0]} failed")
    return result.stdout.strip()


def tm(*args):
    return call("tmux", *args)


def threads():
    # Project list metadata plus the latest run. Never read conversation text.
    sql = """
        SELECT t.thread_id,t.title,p.workspace_root,json_extract(t.payload_json,'$.worktreePath'),
               (SELECT status FROM orchestration_v2_projection_runs r WHERE r.thread_id=t.thread_id
                 ORDER BY ordinal DESC LIMIT 1)
        FROM orchestration_v2_projection_threads t JOIN projection_projects p USING(project_id)
        WHERE t.archived_at IS NULL AND t.deleted_at IS NULL AND p.deleted_at IS NULL
        ORDER BY t.updated_at DESC"""
    with sqlite3.connect(DB.as_uri() + "?mode=ro", uri=True, timeout=1) as db:
        return db.execute(sql).fetchall()


def common(path):
    if not Path(path).is_dir():
        return None
    return call("git", "-C", path, "rev-parse", "--path-format=absolute", "--git-common-dir", check=False) or None


def sessions():
    return [line.split("\t") for line in call("tmux", "list-sessions", "-F",
            "#{session_id}\t#{session_path}", check=False).splitlines()]


def ensure_session(project, background):
    project = os.path.realpath(project)
    choices = sessions()
    matches = [sid for sid, path in choices if os.path.realpath(path) == project]
    if not matches:
        repo = common(project)
        matches = [sid for sid, path in choices if repo and common(path) == repo]
    if len(matches) > 1:
        if background:
            return None
        options = {tm("display", "-p", "-t", sid, "#{session_name}"): sid for sid in matches}
        return options.get(pick("Project session", options))
    if matches:
        if background and tm("show-options", "-qv", "-t", matches[0], "@marble-prepared"):
            tm("set-option", "-t", matches[0], "@marble-prepared", str(int(time.time())))
        return matches[0]
    name = re.sub(r"[^\w-]", "-", Path(project).name) or "project"
    if any(
            tm("display", "-p", "-t", s, "#{session_name}") == name for s, _ in choices):
        import hashlib
        name += "-" + hashlib.sha256(project.encode()).hexdigest()[:8]
    sid = tm("new-session", "-d", "-P", "-F", "#{session_id}", "-s", name, "-c", project, "nvim")
    if background:
        tm("set-option", "-t", sid, "@marble-prepared", str(int(time.time())))
    return sid


def table(fmt, *args):
    return [line.split("\t") for line in tm(*args, "-F", fmt).splitlines()]


def socket_for(pid):
    # Match the listening Unix socket owned by this exact Neovim process.
    fds = Path(f"/proc/{pid}/fd")
    inodes = set()
    for fd in fds.glob("*"):
        try:
            inodes.add(os.readlink(fd))
        except OSError:
            pass
    for line in Path("/proc/net/unix").read_text().splitlines():
        fields = line.split(maxsplit=7)
        if len(fields) == 8 and fields[3] == "00010000" and f"socket:[{fields[6]}]" in inodes and fields[7].startswith("/"):
            if call("nvim", "--server", fields[7], "--remote-expr", "getpid()", check=False) == str(pid):
                return call("nvim", "--server", fields[7], "--remote-expr", "v:servername") or fields[7]


def editor(pane, launch=True):
    tty, command = tm("display", "-p", "-t", pane, "#{pane_tty}\t#{pane_current_command}").split("\t")
    def locate():
        lines = call("ps", "-t", tty, "-o", "pid=,pgid=,tpgid=,comm=", check=False).splitlines()
        for line in lines:
            pid, pg, fg, comm = line.split(None, 3)
            if pg == fg and comm == "nvim":
                # Recent Neovim runs the RPC server in a child of its TUI.
                children = Path(f"/proc/{pid}/task/{pid}/children").read_text().split()
                for candidate in [pid, *children]:
                    try:
                        name = Path(f"/proc/{candidate}/comm").read_text().strip()
                    except FileNotFoundError:
                        continue
                    if name == "nvim":
                        sock = socket_for(candidate)
                        if sock:
                            return sock
    sock = locate()
    if sock or not launch:
        return sock
    if command not in {"nu", "fish", "bash", "zsh", "sh"}:
        raise RuntimeError("The editor pane is busy: " + command)
    tm("send-keys", "-t", pane, "C-u", "nvim", "Enter")
    for _ in range(60):
        time.sleep(.1)
        sock = locate()
        if sock:
            return sock
    raise RuntimeError("Neovim did not become ready")


def ancestors(pid):
    while pid > 1:
        yield pid
        try:
            pid = int(Path(f"/proc/{pid}/stat").read_text().rsplit(")", 1)[1].split()[1])
        except (OSError, ValueError):
            return


def destination():
    windows = json.loads(call("hyprctl", "clients", "-j"))
    for w in windows:
        if w["workspace"]["id"] != 1 or "ghostty" not in w["class"].lower():
            continue
        clients = table("#{client_pid}\t#{client_name}", "list-clients")
        for pid, client in clients:
            if w["pid"] in ancestors(int(pid)):
                return w["address"], client
    raise RuntimeError("No attached tmux client in workspace 1 Ghostty")


def focus(pane):
    address, client = destination()
    session = tm("display", "-p", "-t", pane, "#{session_id}")
    tm("switch-client", "-c", client, "-t", session)
    tm("select-window", "-t", pane)
    tm("select-pane", "-t", pane)
    call("hyprctl", "dispatch", 'hl.dsp.focus({window="address:' + address + '"})')


def pick(prompt, options):
    r = subprocess.run([MENU, "-p", prompt], text=True, input="\n".join(options), capture_output=True)
    return r.stdout.rstrip("\n") if not r.returncode else None


def review(project, path):
    if not Path(path).is_dir():
        raise RuntimeError("Checkout unavailable: " + path)
    destination()
    with (RUNTIME / "marble-review.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        sid = ensure_session(project, False)
        if not sid:
            return
        panes = table("#{window_index}\t#{pane_index}\t#{pane_id}", "list-panes", "-s", "-t", sid)
        pane = min(panes, key=lambda p: (int(p[0]), int(p[1])))[2]
        sock = editor(pane)
        literal = "'" + path.replace("'", "''") + "'"
        call("nvim", "--server", sock, "--remote-expr", "luaeval(\"require('review').open(_A)\", "+literal+")")
        tm("set-option", "-u", "-t", sid, "@marble-prepared")
        focus(pane)


def finder():
    options = {}
    projects = set()
    ordered = sorted(threads(), key=lambda row: row[4] not in ACTIVE)
    for tid, title, project, checkout, status in ordered:
        projects.add(project)
        path = checkout or project
        if not Path(path).is_dir():
            continue
        state = "Active · " if status in ACTIVE else ""
        key = f"{state}{Path(project).name} · {title} · {Path(path).name} [{tid[:8]}]"
        options[" ".join(key.splitlines())] = project, path
    for project in sorted(projects):
        if not Path(project).is_dir():
            continue
        listing = call("git", "-C", project, "worktree", "list", "--porcelain", "-z", check=False)
        for record in listing.split("\0\0"):
            fields = record.split("\0")
            if fields[0].startswith("worktree "):
                path = fields[0][9:]
                if Path(path).is_dir():
                    options[f"{Path(project).name} · {path}"] = project, path
    chosen = pick("Review checkout", options)
    if chosen in options:
        review(*options[chosen])


def notice(title, action=None):
    cmd = ["notify-send", "-a", "Workspace", "-t", "8000"]
    if action:
        cmd += ["-A", "open=" + action]
    result = subprocess.run(cmd + ["--", title], capture_output=True, text=True)
    return result.stdout.strip() == "open"


def cleanup(active):
    fmt = "#{session_id}\t#{session_path}\t#{@marble-prepared}\t#{session_attached}\t#{session_last_attached}\tend"
    for line in call("tmux", "list-sessions", "-F", fmt, check=False).splitlines():
        sid, path, stamp, attached, last, _ = line.split("\t")
        if not stamp or path in active or attached != "0" or last not in ("", "0"):
            continue
        if time.time() - int(stamp) < 3600:
            continue
        panes = tm("list-panes", "-s", "-t", sid, "-F", "#{pane_id}").splitlines()
        if len(panes) != 1:
            continue
        sock = editor(panes[0], False)
        if sock:
            # Graceful exit only for an untouched editor with its dashboard.
            expr = "empty(filter(getbufinfo(), {_,b -> b.changed || (b.listed && !empty(b.name)) || getbufvar(b.bufnr,'&buftype') == 'terminal'}))"
            if call("nvim", "--server", sock, "--remote-expr", expr) == "1":
                call("nvim", "--server", sock, "--remote-send", "<C-\\><C-N>:qa<CR>")


def watch():
    known = None
    while True:
        try:
            rows = threads()
            active = {p for _, _, p, _, status in rows if status in ACTIVE and Path(p).is_dir()}
            with (RUNTIME / "marble-review.lock").open("a") as lock:
                fcntl.flock(lock, fcntl.LOCK_EX)
                for p in active:
                    ensure_session(p, True)
                cleanup(active)
            available = {tid: (project, path) for tid, _, project, path, _ in rows if path and Path(path).is_dir()}
            if known is not None:
                for tid in available.keys() - known:
                    subprocess.Popen([sys.executable, HERE, "offer", *available[tid]])
            known = set(available)
        except (OSError, sqlite3.Error, RuntimeError, subprocess.SubprocessError) as error:
            print(error, file=sys.stderr, flush=True)
        time.sleep(8)


def build(pane, sock, generation, code, directory, view):
    if view == "output":
        try:
            address, client = destination()
            current = json.loads(call("hyprctl", "activewindow", "-j"))
            if current.get("address") == address and tm("display", "-p", "-c", client, "#{pane_id}") == pane:
                return
        except (RuntimeError, ValueError):
            pass
    title = Path(directory).name + (" · Build finished" if code == "0" else " · Build failed")
    if code == "0":
        notice(title)
    elif notice(title, "Jump to error") and editor(pane, False) == sock:
        result = call("nvim", "--server", sock, "--remote-expr",
                      f"luaeval(\"require('configs.compile').review_failure({int(generation)})\")")
        if result == "1":
            focus(pane)


def main():
    op, *args = sys.argv[1:]
    if op == "watch":
        watch()
    elif op == "finder":
        finder()
    elif op == "offer":
        if notice("New checkout · " + Path(args[1]).name, "Open"):
            review(*args)
    elif op == "open":
        review(*args)
    elif op == "thread":
        matches = [(p, path or p) for _, title, p, path, _ in threads() if title == args[0]]
        if len(matches) == 1:
            review(*matches[0])
        else:
            finder()
    elif op == "build":
        build(*args)


if __name__ == "__main__":
    try:
        main()
    except (OSError, RuntimeError, sqlite3.Error, subprocess.SubprocessError) as error:
        notice(str(error))
        sys.exit(1)
