"""Read Docker lifecycle events and recognized development-watcher output."""
import asyncio
from collections import deque
from dataclasses import dataclass, field
import json
import re
import signal
import time

ANSI = re.compile(r"\x1b\[[0-?]*[ -/]*[@-~]")
BUILD_FAILED = re.compile(r"^(?:error: could not compile\b|\[Finished running\. Exit status: (?!0\b)\d+|\[nodemon\] app crashed\b|(?:✘\s*)?\[ERROR\]\s+Build failed\b|Failed to compile\b)", re.I)
BUILD_READY = re.compile(r"^(?:Finished .{0,40} profile\b|\[Finished running\. Exit status: 0\b|(?:✓\s*)?Compiled successfully\b|(?:INFO:\s*)?Application startup complete\b|\[nodemon\] clean exit\b)", re.I)
RELOAD = re.compile(r"(?:^(?:\[Running |\[nodemon\] (?:restarting|starting)|\[watch\] build started)|\b(?:WatchFiles|StatReload) detected changes\b|\[vite\].*\b(?:hmr update|page reload)\b|^\[?bun\]?[: ].*\b(?:restarting|reloading|hot reloaded)\b)", re.I)


def watcher_state(line):
    line = ANSI.sub("", line).strip()
    if BUILD_FAILED.search(line):
        return "Build failed"
    if BUILD_READY.search(line):
        return "Build ready"
    if RELOAD.search(line):
        return "App reloading"


def emit(**event):
    print(json.dumps(event), flush=True)


@dataclass
class Container:
    name: str
    status: str = "Running"
    issues: set = field(default_factory=set)
    starts: deque = field(default_factory=lambda: deque(maxlen=3))
    recovery_at: float = 0
    announced: bool = False
    last_alert: float = float("-inf")
    stopped_at: float = 0
    running: bool = True

    def update(self, label, now, problem=None, clears=()):
        self.status = label
        if problem:
            self.issues.add(problem)
            self.recovery_at = 0
            if not self.announced and now - self.last_alert >= 120:
                self.announced = True
                self.last_alert = now
                return label
        else:
            before = len(self.issues)
            self.issues.difference_update(clears)
            if before and not self.issues and self.announced:
                self.recovery_at = now + 30

    def tick(self, now):
        if self.running and "Restart loop" in self.issues and self.starts and now - self.starts[-1] >= 120:
            self.update("Running", now, clears=["Restart loop"])
        if self.running and self.recovery_at and now >= self.recovery_at and not self.issues:
            self.announced = False
            self.recovery_at = 0
            return "Recovered"


async def stream(args, callback):
    process = await asyncio.create_subprocess_exec("docker", *args, stdout=asyncio.subprocess.PIPE,
                                                   stderr=asyncio.subprocess.STDOUT)
    try:
        # Keep a bounded prefix even for apps that print enormous JSON lines.
        partial = b""
        while data := await process.stdout.read(16384):
            lines = data.split(b"\n")
            for line in lines[:-1]:
                callback((partial + line)[:2048].decode(errors="replace"))
                partial = b""
            partial = (partial + lines[-1])[:2048]
        if partial:
            callback(partial.decode(errors="replace"))
    finally:
        if process.returncode is None:
            try:
                process.terminate()
            except ProcessLookupError:
                pass
        await process.wait()


class Monitor:
    def __init__(self):
        self.items = {}
        self.logs = {}
        self.last_chip = float("-inf")

    def record(self, cid, alert):
        if alert:
            # One stack outage can take many services down together.
            now = time.monotonic()
            if now - self.last_chip < 30:
                if alert != "Recovered":
                    self.items[cid].announced = False
                return
            self.last_chip = now
            emit(id=cid, label=self.items[cid].name + " · " + alert, failed=alert != "Recovered")

    def log(self, cid, line):
        state = watcher_state(line)
        if state and cid in self.items and self.items[cid].running:
            c = self.items[cid]
            self.record(cid, c.update(state, time.monotonic(),
                                      problem=state if state == "Build failed" else None,
                                      clears=["Build failed"] if state == "Build ready" else []))

    def follow(self, cid):
        if cid not in self.logs or self.logs[cid].done():
            self.logs[cid] = asyncio.create_task(stream(["logs", "--tail", "0", "--follow", cid],
                                                        lambda line: self.log(cid, line)))

    def stop_logs(self, cid):
        task = self.logs.pop(cid, None)
        if task:
            task.cancel()

    def event(self, line):
        try:
            event = json.loads(line)
        except ValueError:
            return
        actor = event.get("Actor", {})
        cid = actor.get("ID", "")
        if not re.fullmatch(r"[a-f0-9]{64}", cid):
            return
        a = actor.get("Attributes", {})
        if a.get("com.docker.compose.oneoff", "").lower() == "true":
            return
        action = event.get("Action", "")
        if action not in ("start", "die", "oom", "destroy", "stop", "restart") and not action.startswith("health_status:"):
            return
        if action == "destroy":
            self.items.pop(cid, None)
            self.stop_logs(cid)
            return
        project, service = (a.get("com.docker.compose." + k) for k in ("project", "service"))
        name = f"{project}/{service}" if project and service else a.get("name", cid[:12])
        c = self.items.setdefault(cid, Container(name))
        now = time.monotonic()
        if action == "start":
            c.running = True
            c.stopped_at = 0
            c.starts.append(now)
            loop = len(c.starts) == 3 and now - c.starts[0] < 120
            self.record(cid, c.update("Restart loop" if loop else "Started", now,
                        problem="Restart loop" if loop else None, clears=["Exited", "OOM killed"]))
            self.follow(cid)
        elif action in ("die", "stop"):
            c.running = False
            c.stopped_at = now
            self.stop_logs(cid)
            code = a.get("exitCode", "0")
            if action == "die" and code not in ("0", "137", "143", "130"):
                self.record(cid, c.update("Exited · " + code, now, problem="Exited"))
            else:
                c.status = "Stopped"
        elif action == "oom":
            self.record(cid, c.update("OOM killed", now, problem="OOM killed"))
        elif action == "health_status: unhealthy":
            self.record(cid, c.update("Unhealthy", now, problem="Unhealthy"))
        elif action == "health_status: healthy":
            c.update("Healthy", now, clears=["Unhealthy"])
        elif action == "restart":
            c.status = "Restarted"

    async def connected(self):
        def seed(line):
            fields = line.split("\t")
            if len(fields) != 5 or not re.fullmatch(r"[a-f0-9]{64}", fields[0]):
                return
            cid, name, project, service, status = fields
            self.items[cid] = Container(f"{project}/{service}" if project and service else name,
                                        "Unhealthy" if "(unhealthy)" in status else
                                        "Healthy" if "(healthy)" in status else "Running")
            self.follow(cid)

        since = str(int(time.time()))
        fmt = '{{.ID}}\t{{.Names}}\t{{.Label "com.docker.compose.project"}}\t{{.Label "com.docker.compose.service"}}\t{{.Status}}'
        await stream(["ps", "--no-trunc", "--format", fmt], seed)
        events = asyncio.create_task(stream(["events", "--since", since, "--filter", "type=container",
                                              "--format", "{{json .}}"], self.event))
        previous = None
        try:
            while not events.done():
                now = time.monotonic()
                for cid, c in list(self.items.items()):
                    if c.stopped_at and now - c.stopped_at > 600:
                        self.items.pop(cid)
                        continue
                    self.record(cid, c.tick(now))
                rows = sorted([c.name, " · ".join(sorted(c.issues)) or c.status] for c in self.items.values())
                if rows != previous:
                    emit(rows=rows)
                    previous = rows
                await asyncio.sleep(1)
            await events
        finally:
            events.cancel()
            tasks = [events, *self.logs.values()]
            for task in tasks:
                task.cancel()
            await asyncio.gather(*tasks, return_exceptions=True)


async def main():
    owner = asyncio.current_task()
    asyncio.get_running_loop().add_signal_handler(signal.SIGTERM, owner.cancel)
    while True:
        try:
            await Monitor().connected()
        except OSError:
            pass
        emit(rows=[])
        await asyncio.sleep(10)


if __name__ == "__main__":
    try:
        asyncio.run(main())
    except asyncio.CancelledError:
        pass
