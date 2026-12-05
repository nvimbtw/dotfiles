"""Translate top-level Git Trace2 commands into compact island events."""
import json
import os
import re
import socket
import subprocess
from pathlib import Path

OPERATIONS = {"commit", "checkout", "switch", "merge", "rebase", "cherry-pick",
              "revert", "push", "pull", "clone"}
REF = re.compile(r"[\w./@~^+-]{1,160}")
FLAGS = {"-f", "--force", "--force-with-lease", "-u", "--set-upstream",
         "--ff-only", "--no-ff", "--ff", "--rebase", "--no-rebase", "-b", "-B",
         "-c", "-C", "--detach", "--quiet", "-q", "--no-edit"}


def targets(args):
    # Unknown options can consume the next word. Fall back to repo context.
    refs = []
    for arg in args:
        if arg == "--":
            break
        if arg in FLAGS or arg.startswith("--force-with-lease="):
            continue
        if arg.startswith("-"):
            return []
        refs.append(arg)
    return refs


def git(root, *args):
    if not root:
        return ""
    try:
        result = subprocess.run(["git", "-C", root, *args], env={**os.environ, "GIT_TRACE2_EVENT": "0"},
                                capture_output=True, timeout=1)
        return result.stdout.decode(errors="replace").strip() if result.returncode == 0 else ""
    except (OSError, subprocess.TimeoutExpired):
        return ""


def describe(session, failed):
    op = session["op"]
    args = session.get("args", [])
    root = session.get("root", "")
    repo = Path(root).name
    branch = git(root, "symbolic-ref", "--short", "-q", "HEAD") or git(root, "rev-parse", "--short", "HEAD")
    refs = targets(args)
    source = refs[0] if refs and REF.fullmatch(refs[0]) else ""
    context = branch
    if op in ("push", "pull"):
        remotes = git(root, "remote").splitlines()
        remote = source if source in remotes else ""
        if not refs and not args:
            if op == "push":
                remote = git(root, "config", "--get", f"branch.{branch}.pushRemote") or git(root, "config", "--get", "remote.pushDefault")
            remote = remote or git(root, "config", "--get", f"branch.{branch}.remote") or ("origin" if "origin" in remotes else "")
        if remote not in remotes or not REF.fullmatch(remote):
            remote = ""
        if len(refs) == 2 and REF.fullmatch(refs[1].lstrip("+")):
            target = refs[1].lstrip("+")
        else:
            target = branch if len(refs) < 2 else ""
        if len(refs) == 2 and ":" in refs[1]:
            src, dst = refs[1].lstrip("+").split(":", 1)
            if REF.fullmatch(src) and REF.fullmatch(dst) and remote:
                context = f"{src} → {remote}/{dst}" if op == "push" else f"{remote}/{src} → {dst}"
                remote = ""
        if remote:
            context = (f"{target} → {remote}" if op == "push" else f"{remote}/{target} → {branch}" if len(refs) == 2 and target != branch else f"{remote} → {branch}") if target and branch else remote
        if op == "push" and any(a in ("-f", "--force", "--force-with-lease") or a.startswith(("--force-with-lease=", "+")) for a in args):
            op = "force-push"
    elif op == "merge" and source and branch:
        context = f"{source} → {branch}"
    elif op in ("switch", "checkout") and failed and source:
        context = source
    elif op in ("revert", "cherry-pick") and source:
        context = source[:8] if re.fullmatch(r"[a-fA-F0-9]{12,64}", source) else source
    if op == "clone" and not repo and refs:
        # Keep only the final repository name; remote URLs may contain credentials.
        candidate = refs[-1].split("?", 1)[0].split("#", 1)[0].rstrip("/").rsplit("/", 1)[-1].rsplit(":", 1)[-1].removesuffix(".git")
        repo = candidate if re.fullmatch(r"[\w.-]+", candidate) else ""
    label = " · ".join(filter(None, [repo, context])) or "Git"
    return {"operation": op, "label": ("Failed · " if failed else "") + label, "failed": failed}


def listen():
    path = Path(os.environ["XDG_RUNTIME_DIR"]) / "marble-git.sock"
    path.unlink(missing_ok=True)
    with socket.socket(socket.AF_UNIX, socket.SOCK_DGRAM) as sock:
        sock.bind(str(path))
        os.chmod(path, 0o600)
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
                sessions[sid] = {"argv": event.get("argv", [])}
            session = sessions.get(sid)
            if session is None:
                continue
            if kind == "def_repo":
                session["root"] = event.get("worktree", "")
            elif kind == "cmd_name":
                op = event.get("name")
                argv = session.pop("argv", [])
                if op in OPERATIONS:
                    session["op"] = op
                    session["args"] = argv[argv.index(op)+1:] if op in argv and op != "commit" else []
            elif kind == "exit":
                sessions.pop(sid)
                if "op" in session:
                    print(json.dumps(describe(session, event.get("code") != 0)), flush=True)


if __name__ == "__main__":
    listen()
