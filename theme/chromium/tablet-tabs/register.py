#!/usr/bin/env python3
"""Register the Marble native host in the current user's Chromium config."""

import base64
import hashlib
import json
import os
from pathlib import Path
import tempfile


directory = Path(__file__).resolve().parent
key = json.loads((directory / "manifest.json").read_text())["key"]
extension = hashlib.sha256(base64.b64decode(key)).hexdigest()[:32]
extension = extension.translate(str.maketrans("0123456789abcdef", "abcdefghijklmnop"))
config = Path(os.environ.get("CHROME_CONFIG_HOME") or os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")
hosts = config / "chromium" / "NativeMessagingHosts"
hosts.mkdir(parents=True, exist_ok=True)
manifest = {
    "name": "local.marble.tablet_tabs",
    "description": "Marble's local tablet tab menu",
    "path": str(directory / "host.py"),
    "type": "stdio",
    "allowed_origins": [f"chrome-extension://{extension}/"],
}
with tempfile.NamedTemporaryFile(mode="w", dir=hosts, delete=False) as file:
    json.dump(manifest, file)
os.replace(file.name, hosts / "local.marble.tablet_tabs.json")
