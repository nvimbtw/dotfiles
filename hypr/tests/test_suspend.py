"""Run with python3 -B hypr/tests/test_suspend.py. No real power commands."""
import importlib.machinery
import importlib.util
import json
import os
from pathlib import Path
import sqlite3
import tempfile
import unittest
from unittest.mock import patch

script = Path(__file__).resolve().parents[1] / "scripts/suspend-if-locked"
loader = importlib.machinery.SourceFileLoader("guard", str(script))
guard = importlib.util.module_from_spec(importlib.util.spec_from_loader("guard", loader))
loader.exec_module(guard)


class ActivityTest(unittest.TestCase):
    def test_independent_work(self):
        with tempfile.TemporaryDirectory() as tmp:
            data = Path(tmp)
            runtime = data / "server-runtime.json"
            runtime.write_text(json.dumps({"pid": os.getpid()}))
            db = sqlite3.connect(data / "statev2.sqlite")
            for name in ("runs", "subagents", "provider_turns"):
                db.execute(f"CREATE TABLE orchestration_v2_projection_{name} "
                           "(origin TEXT, status TEXT, completed_at TEXT)")
            db.execute("INSERT INTO orchestration_v2_projection_runs "
                       "VALUES ('parent', 'completed', 'yesterday')")
            for name, origin in [("runs", "main"), ("subagents", "app_owned"),
                                 ("subagents", "provider_native"), ("provider_turns", "provider")]:
                table = "orchestration_v2_projection_" + name
                db.execute(f"INSERT INTO {table} VALUES (?, 'running', NULL)", (origin,))
                db.commit()
                self.assertEqual(guard.t3_work(data), [name])
                db.execute(f"UPDATE {table} SET status='completed', completed_at='now'")
                db.commit()
                self.assertEqual(guard.t3_work(data), [])
            db.close()
            runtime.unlink()
            self.assertEqual(guard.t3_work(data), [])

    def test_inhibitor_types(self):
        rows = [["sleep", "hypridle", "", "delay", 1, 2],
                ["idle", "video", "", "block", 1, 2],
                ["sleep", "T3 Code", "", "block", 1, 2],
                ["shutdown:sleep", "backup", "", "block-weak", 1, 2]]
        with patch.object(guard, "query", return_value={"data": [rows]}):
            self.assertEqual(guard.sleep_blockers(), ["T3 Code", "backup"])


class SuspendTest(unittest.TestCase):
    def setUp(self):
        self.run = self.enterContext(patch.object(guard.subprocess, "run"))
        self.run.return_value.returncode = 0
        self.sleep = self.enterContext(patch.object(guard.time, "sleep"))
        self.lock = self.enterContext(patch.object(guard, "locked", return_value=True))
        self.work = self.enterContext(patch.object(guard, "t3_work", return_value=[]))
        self.inhibitors = self.enterContext(patch.object(guard, "sleep_blockers", return_value=[]))
        self.monitors = self.enterContext(patch.object(guard, "query", return_value=[{"dpmsStatus": False}]))

    def test_sleep_after_all_clear(self):
        self.monitors.side_effect = [[{"dpmsStatus": v}] for v in (True, False, False, False)]
        self.inhibitors.side_effect = [[], ["T3 Code"], [], []]
        self.work.side_effect = [["subagents"], []]
        guard.wait_for_sleep()
        self.assertEqual(self.sleep.call_count, 3)
        self.run.assert_called_once_with(["systemctl", "--check-inhibitors=yes", "suspend"])

    def test_unlock_while_checking(self):
        self.lock.side_effect = [True, False]
        guard.wait_for_sleep()
        self.run.assert_not_called()

    def test_unlock_while_waiting(self):
        self.lock.side_effect = [True, False]
        self.work.return_value = ["subagents"]
        guard.wait_for_sleep()
        self.sleep.assert_called_once()
        self.run.assert_not_called()

    def test_transient_database_error_then_late_inhibitor(self):
        self.work.side_effect = [sqlite3.OperationalError("busy"), [], []]
        self.run.side_effect = [guard.subprocess.CompletedProcess([], code) for code in (1, 0)]
        guard.wait_for_sleep()
        self.assertEqual(self.sleep.call_count, 2)
        self.assertEqual(self.run.call_count, 2)


if __name__ == "__main__":
    unittest.main()
