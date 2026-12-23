#!/usr/bin/env python3
"""Bridge the local Marble menu to the Chromium extension over native messaging."""

import fcntl
import json
import os
from pathlib import Path
import select
import signal
import socket
import struct
import sys


def exchange(request):
    payload = json.dumps(request).encode()
    sys.stdout.buffer.write(struct.pack("=I", len(payload)) + payload)
    sys.stdout.buffer.flush()
    if not select.select([sys.stdin], [], [], 2)[0]:
        raise EOFError
    header = sys.stdin.buffer.read(4)
    if len(header) != 4:
        raise EOFError
    size, = struct.unpack("=I", header)
    if size > 1_000_000:
        raise ValueError("Invalid browser response size")
    return sys.stdin.buffer.read(size)


def main():
    directory = Path(os.environ["XDG_RUNTIME_DIR"])
    browser_pid = os.getppid()
    path = directory / f"marble-chromium-tabs-{browser_pid}.sock"
    with (directory / f"marble-chromium-tabs-{browser_pid}.lock").open("a") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            return

        path.unlink(missing_ok=True)
        try:
            with socket.socket(socket.AF_UNIX) as server:
                server.bind(str(path))
                path.chmod(0o600)
                server.listen(4)
                while True:
                    readable, _, _ = select.select([server, sys.stdin], [], [])
                    if sys.stdin in readable:
                        return
                    client, _ = server.accept()
                    with client:
                        client.settimeout(2)
                        try:
                            with client.makefile("rb") as stream:
                                request = json.loads(stream.readline(4096))
                            if request.get("action") in ("list", "select", "windows"):
                                client.sendall(exchange(request))
                        except (OSError, ValueError):
                            continue
        finally:
            path.unlink(missing_ok=True)


def stop(*_):
    raise SystemExit


if __name__ == "__main__":
    signal.signal(signal.SIGTERM, stop)
    try:
        main()
    except EOFError:
        pass
