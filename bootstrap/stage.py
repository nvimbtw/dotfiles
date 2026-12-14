"""Build the portable home-directory overlay from a clean dotfiles checkout."""
import json
from pathlib import Path
import shutil
import sys


def stage(repo, target, home, user):
    config = target / ".config"
    config.mkdir(parents=True)
    directories = (
        "btop", "environment.d", "fastfetch", "gammastep", "ghostty", "git", "gtk-3.0",
        "hypr", "lazygit", "quickshell", "scripts", "systemd", "television", "theme",
        "uwsm", "zathura", "vesktop", "spicetify",
    )
    for name in directories:
        shutil.copytree(repo / name, config / name, symlinks=True,
                        ignore=shutil.ignore_patterns("*.bak", "bookmarks", "speed-of-sound.service"))

    sources = {
        "herdr/config.toml": ".config/herdr/config.toml",
        "herdr/herdr-fzf.sh": ".config/herdr/herdr-fzf.sh",
        "opencode/themes/rose-pine.json": ".config/opencode/themes/rose-pine.json",
        "opencode/plugins/herdr-agent-state.js": ".config/opencode/plugins/herdr-agent-state.js",
        "chromium-flags.conf": ".config/chromium-flags.conf",
        "mimeapps.list": ".config/mimeapps.list",
        "mpd/mpd.conf": ".config/mpd/mpd.conf",
        "nushell/config.nu": ".config/nushell/config.nu",
        "bootstrap/tmux.conf": ".tmux.conf",
        "bootstrap/roman.sh": ".tmux/roman.sh",
        "bootstrap/voxtype.toml": ".config/voxtype/config.toml",
        "bootstrap/fern-dark-marble-dark.png": "Pictures/wallpapers/marble-dark/fern-dark-marble-dark.png",
        "bootstrap/marble.json": ".t3/userdata/themes/marble.json",
        "bootstrap/marble.png": ".t3/userdata/themes/marble.png",
    }
    if not (home / ".config/nushell/env.nu").exists():
        sources["bootstrap/env.nu"] = ".config/nushell/env.nu"
    for src, dst in sources.items():
        dest = target / dst
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(repo / src, dest)

    # Rebase the original laptop's paths only in the configuration that uses them.
    for pattern in ("spicetify/config-xpui.ini", "herdr/config.toml", "hypr/hyprlock.conf", "hypr/land/binds.lua", "mpd/mpd.conf",
                    "systemd/user/*.service", "systemd/user/thunar.service.d/*.conf"):
        for path in config.glob(pattern):
            if path.is_symlink():
                continue
            text = path.read_text()
            if "/home/x_x" in text:
                path.write_text(text.replace("/home/x_x", str(home)))

    greeter = config / "quickshell/greeter/greeter.json"
    settings = json.loads(greeter.read_text())
    settings["user"] = user
    greeter.write_text(json.dumps(settings, indent=2) + "\n")

    # Preserve an existing T3 profile; only seed a theme preference on first install.
    prefs = Path(".t3/userdata/settings.json")
    if not (home / prefs).exists():
        (target / prefs).write_text(json.dumps({"defaultTheme": "marble"}) + "\n")
    services = target / ".local/share/dbus-1/services"
    services.mkdir(parents=True)
    for name in ("org.freedesktop.Notifications", "fr.emersion.mako", "org.erikreider.swaync"):
        (services / (name + ".service")).write_text(
            "[D-BUS Service]\nName=org.freedesktop.Notifications\nExec=/usr/bin/qs -d --no-duplicate\n")
    bindir = target / ".local/bin"
    bindir.mkdir(parents=True)
    for name, src in {"theme": "theme/theme", "marble-menu": "quickshell/bin/marble-menu"}.items():
        (bindir / name).symlink_to(home / ".config" / src)
    (config / "theme/current").symlink_to(home / ".config/theme/out/dark")
    icons = target / ".local/share/icons/default"
    icons.mkdir(parents=True)
    (icons / "index.theme").write_text("[Icon Theme]\nInherits=Marble\n")


if __name__ == "__main__":
    stage(*(Path(arg) for arg in sys.argv[1:4]), sys.argv[4])
