"""Receive local Git Trace2 datagrams. Emit only completed top-level operations."""
import json
import os
import socket
from pathlib import Path

path = Path(os.environ["XDG_RUNTIME_DIR"]) / "marble-git.sock"
path.unlink(missing_ok=True)
sock = socket.socket(socket.AF_UNIX, socket.SOCK_DGRAM)
sock.bind(str(path))
os.chmod(path, 0o600)
verbs = {"commit": "Commit", "checkout": "Checkout", "switch": "Branch switch",
         "merge": "Merge", "rebase": "Rebase", "cherry-pick": "Cherry-pick",
         "revert": "Revert", "push": "Push", "pull": "Pull", "clone": "Clone"}
sessions = {}
while True:
    try:
        event = json.loads(sock.recv(262144))
    except (ValueError, UnicodeError):
        continue
    sid = event.get("sid", "")
    if "/" in sid:
        continue
    kind = event.get("event")
    if kind == "start":
        if len(sessions) >= 1024:
            sessions.pop(next(iter(sessions)))
        sessions[sid] = {}
    session = sessions.get(sid)
    if session is None:
        continue
    if kind == "def_repo":
        session["repo"] = Path(event.get("worktree", "")).name
    elif kind == "cmd_name":
        session["verb"] = verbs.get(event.get("name"))
    elif kind == "exit":
        sessions.pop(sid)
        if session.get("verb"):
            failed = event.get("code") != 0
            label = session["verb"] + (" failed" if failed else " finished")
            if session.get("repo"):
                label += " · " + session["repo"]
            print(json.dumps({"label": label, "failed": failed}), flush=True)
