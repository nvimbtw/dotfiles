"""Password helper checks against fake bw, secret-tool and wl-copy programs."""
import importlib.machinery
import importlib.util
import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest

TOOL = Path(__file__).resolve().parents[1] / "bin/marble-pass"
loader = importlib.machinery.SourceFileLoader("marble_pass", str(TOOL))
marble = importlib.util.module_from_spec(importlib.util.spec_from_loader("marble_pass", loader))
loader.exec_module(marble)

VAULT = [
    {"id": "b", "type": 1, "name": "Spotify", "login": {"username": "me", "password": "p\"w'$(x) č",
        "totp": None, "uris": [{"uri": "https://accounts.spotify.com/x"}, {"uri": "spotify.com"}]}},
    {"id": "a", "type": 1, "name": "GitHub", "login": {"username": None, "password": "gh", "uris": None,
        "totp": "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ"}},
    {"id": "c", "type": 2, "name": "A note", "login": None},
]
FAKES = {
    "bw": """import json, os, sys
root = os.environ["FAKE"]
open(root + "/calls", "a").write(" ".join(sys.argv[1:]) + "\\n")
if sys.argv[1] == "unlock":
    if open(sys.argv[4]).readline().strip() != "right": sys.exit("Invalid master password.")
    print("SESSION")
elif sys.argv[1] == "status":
    print('{"status":"unauthenticated"}')
elif sys.argv[1] == "sync" and os.path.exists(root + "/expired"): sys.exit(1)
elif sys.argv[1] in ("sync", "list"):
    if os.environ.get("BW_SESSION") != "SESSION": sys.exit("locked")
    if sys.argv[1] == "list": print(open(root + "/items").read())
""",
    "secret-tool": """import os, sys
path = os.environ["FAKE"] + "/secret-" + sys.argv[-1]
if sys.argv[1] == "store": open(path, "w").write(sys.stdin.read())
elif os.path.exists(path): sys.stdout.write(open(path).read())
else: sys.exit(1)
""",
    "busctl": "print('b false')",
    "wl-copy": """import os, sys, time
open(os.environ["FAKE"] + "/clip", "w").write(" ".join(sys.argv[1:]) + "|" + sys.stdin.read())
if "--foreground" in sys.argv: time.sleep(1)
""",
}


class PassTest(unittest.TestCase):
    def setUp(self):
        self.root = Path(self.enterContext(tempfile.TemporaryDirectory()))
        for name, body in FAKES.items():
            path = self.root / "bin" / name
            path.parent.mkdir(exist_ok=True)
            path.write_text("#!/usr/bin/python3\n" + body)
            path.chmod(0o755)
        (self.root / "items").write_text(json.dumps(VAULT))
        self.legacy = self.root / ".cache/bw_vault.json"
        self.legacy.parent.mkdir()
        self.legacy.write_text("[]")

    def run_tool(self, *args, text=""):
        env = dict(os.environ, HOME=str(self.root), FAKE=str(self.root), PATH=f"{self.root}/bin:/usr/bin")
        return subprocess.run([str(TOOL), *args], env=env, input=text, text=True, capture_output=True)

    def test_sync_index_copy(self):
        done = self.run_tool("sync", text="right\n")
        self.assertEqual((done.returncode, done.stdout.strip()), (0, "2"), done.stderr)
        self.assertFalse(self.legacy.exists())
        self.assertIn("lock", (self.root / "calls").read_text().splitlines())
        self.assertNotIn("right", (self.root / "calls").read_text())

        shown = self.run_tool("index").stdout
        self.assertEqual([entry["name"] for entry in json.loads(shown)["items"]], ["GitHub", "Spotify"])
        self.assertEqual(json.loads(shown)["items"][1]["hosts"], ["accounts.spotify.com", "spotify.com"])
        for secret in ("p\\\"w", "gh\"", "GEZDG"):
            self.assertNotIn(secret, shown)

        self.assertEqual(self.run_tool("copy", "b", "password").returncode, 0)
        flags, value = (self.root / "clip").read_text().split("|", 1)
        self.assertEqual(value, "p\"w'$(x) č")
        self.assertIn("--sensitive", flags)
        self.assertEqual(self.run_tool("copy", "b", "user").returncode, 0)
        self.assertEqual((self.root / "clip").read_text(), "--type text/plain|me")
        self.assertEqual(self.run_tool("copy", "a", "user").returncode, 1)

    def test_failures_keep_everything(self):
        done = self.run_tool("sync", text="wrong\n")
        self.assertEqual((done.returncode, done.stderr.strip()), (1, "Wrong master password"))
        (self.root / "items").write_text("[]")
        done = self.run_tool("sync", text="right\n")
        self.assertEqual((done.returncode, done.stderr.strip()), (1, "The vault has no logins"))
        self.assertTrue(self.legacy.exists())
        self.assertFalse((self.root / "secret-vault").exists())

    def test_expired_login(self):
        (self.root / "expired").touch()
        done = self.run_tool("sync", text="right\n")
        self.assertEqual((done.returncode, done.stderr.strip()), (1, "Bitwarden login expired · run bw login"))
        self.assertTrue(self.legacy.exists())

    def test_totp(self):
        key = "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ"  # RFC 6238, appendix B
        self.assertEqual(marble.totp(f"otpauth://totp/x?secret={key}&digits=8", 59), "94287082")
        self.assertEqual(marble.totp(f"otpauth://totp/x?secret={key}&digits=8", 1111111109), "07081804")
        self.assertEqual(marble.totp("gezd gnbv gy3t qojq gezd gnbv gy3t qojq", 59), "287082")
        with self.assertRaises(marble.Problem):
            marble.totp("steam://abc", 59)


if __name__ == "__main__":
    unittest.main()
