# Marble shell (Quickshell)

The bar, the island, notifications, the finder and the lock — one Quickshell
config, replacing eww, swaync, rofi and hyprlock. Dark only, opaque, Marble
colours read live from `~/.config/theme/out/dark/colors.json`.

```
qs -d --no-duplicate          start (Hyprland autostart does this)
bin/restart-shell             restart                       ALT+R
qs log                        the running instance's log
```

Hot reload is off (`settings.watchFiles: false` in shell.qml): a reload can
leave notifications deaf, or hang a restart. After edits, ALT+R.

## The pieces

| | file | |
|---|---|---|
| **bar** | `bar/Bar.qml` | folio (`II · V`, Fraunces italic), date · time, the rail (net · battery · volume, values on hover or when something is wrong), a shooting star with the notification count |
| **island** | `island/Island.qml` | one capsule that springs between views; priority: finder · player · toast · OSD · mode · earbuds just connected · keyboard layout (only when not English — click to switch back) · media (earbuds glyph in place of the cover while connected) · earbuds battery · idle |
| **finder** | `island/Finder.qml` | everything at once (`services/Search.qml`), or just apps, windows, run, logins, and `marble-menu` pickers — all grown out of the island |
| **tray** | `panels/Tray.qml` | notifications as a page; a crescent unfolds when it is empty |
| **lock** | `lock/Lock.qml` | star charts in the margins, a paper star above a Fraunces clock |
| **theme** | `Theme.qml` | every colour, font, size and motion constant |
| **page direction** | `hypr/land/motion.lua` | which way a workspace change slides; send changes through its `go` / `window` |

Services (`services/`) are singletons over sysfs, PipeWire, MPRIS,
NetworkManager, Hyprland and the notification server — no polling scripts.

## Keys

| | |
|---|---|
| `SUPER+K` | find or run anything (laptop mode) |
| `ALT+Space` → `D` / `W` / `R` | apps / windows / run (programs on `$PATH`) |
| `ALT+Space` → `Shift+T` | timer (or just type `25m tea` into the app finder) |
| `ALT+Space` → `P` | Bitwarden logins |
| `ALT+Space` → `S G K T C B N M` | the menus in `menus/` (system, search, calc, tasks, clipboard, bluetooth, network, pacman) |
| `ALT+N` · `ALT+Shift+N` | tray · do not disturb |
| `ALT+C` | player |
| `ALT+Y` | lock (falls back to hyprlock if the shell is down) |
| `ALT+R` | restart the shell |

Finder: type to filter, arrows / Tab / Ctrl+N,P to move, Enter to take,
Shift+Enter to take exactly what you typed, Escape or a click away to close.
In apps, start with `>` to run a shell line.

## Super+K

One fuzzy search over apps, windows, desktop sessions, Wi-Fi, Bluetooth,
logins, programs on `$PATH`, shell actions and the script menus. It also
answers `25m tea`, `256/4`, `15% of 80`, `vol 40`, `brightness 60`,
`github.com` and `> shell command`; a web search is always the last row.

Enter takes the row, Ctrl+Enter its second action (bring a window here, copy
a username). Wi-Fi, Passwords, Timer and Windows open in place; Backspace on
the empty field returns. Shutting down, restarting, turning Wi-Fi off and
clearing the clipboard history ask for a second Enter.

Prefixes (`services/Lookup.qml`):

| | |
|---|---|
| `f thesis` | files and folders in home and `~/.config`. A folder opens in the small floating file manager; Ctrl+Enter opens a terminal there, or shows a file's folder |
| `kill chrom` | programs by memory use (`bin/marble-proc`). Enter twice quits, Ctrl+Enter twice forces. What the session stands on is not listed |
| `clip invoice` | the whole clipboard history. Three matches also show in the main search from three letters on |
| `gh quickshell` | search a site. Edit `sites.conf` to add one; it is read each time the finder opens |

It learns from what you pick: a pick counts half as much every two weeks, and
an exact name still wins. The log is SQLite, three tables: `search` (unique
texts), `ran` (unique things), and `search_ran` (one row per pick, with its
time in ms). Logins, sums, web and site searches, clipboard entries, `>` commands and anything needing a
second Enter are never written to it.

```sh
sqlite3 ~/.local/share/quickshell/QML/OfflineStorage/Databases/$(printf marble-finder | md5sum | cut -c1-32).sqlite \
  "SELECT datetime(at/1000,'unixepoch','localtime'), text, label FROM search_ran
   JOIN search ON search.id=search_id JOIN ran ON ran.id=ran_id ORDER BY at DESC LIMIT 20"
```

**Logins** come from Bitwarden through `bin/marble-pass`. *Sync passwords*
asks for the master password, copies the vault's logins into the login
keyring, and locks Bitwarden again. The shell only ever holds names and
usernames; a secret goes from the keyring to the clipboard when you take its
row, is marked sensitive so cliphist skips it, and is cleared after 45
seconds. Anything running as you can read an unlocked keyring.

Tests: `QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input
tests/tst_fuzzy.qml`, `python3 -B tests/test_pass.py` and `python3 -B
tests/test_project.py`. Never drive the
finder itself against the live session buses: its rows do real things.

## Projects

`ALT+D`. A project is a desktop session: a name, usually a folder in
`~/Programming/College` or `~/Programming/Personal`, a tmux session, and the
windows it had on II–IV. The list has the open ones first (`1`–`9` switch),
then every folder; a name that matches nothing makes a new session. F2
renames, Ctrl+Enter or Delete (twice) saves and closes. Super+K finds the same
rows, and takes `close slate` and `new session taxes`.

`bin/marble-project` does the work. It keeps everything in
`~/.local/state/marble/projects.sqlite`; which sessions are open right now
stays with Hyprland (`hypr/land/sessions.lua`).

- **Reopening.** Open windows are written down as you go. A session that has
  some saved and none open asks: reopen them, or start new. Never by itself.
  Chromium comes back with its tabs (through the `tablet-tabs` extension;
  private windows are never written down), terminals in their folder,
  documents by the command that opened them, other programs by their desktop
  entry, floating windows where they were. Splits come back as stacks. What a
  program had not saved, and what ran inside a terminal, does not come back.
- **tmux.** Changing session moves the terminal on workspace 1 to that
  project's tmux session, and makes it if there is none. Closing a session
  leaves its tmux running. A session you start in tmux yourself is offered on
  the island; `ALT+D` accepts (`session-created` hook in `~/.tmux.conf`).
- **A week unused** closes a tmux session. In use means: attached, belonging
  to an open desktop session, or running anything but a shell, an editor or a
  pager. Unsaved changes in Neovim also keep it. The clock is in the database,
  so tmux-resurrect bringing sessions back does not restart it, and a day or
  more with the computer off does not count. Its windows and folders are
  remembered for the next time the project is opened.
- `marble-project link Slate ~/Programming/Personal/LLM` ties a session to a
  folder whose name differs; `link Main tmux:main` to a tmux session.

## The split

Two live things at once — a timer and music, or a mode / another keyboard
layout over either — and the island splits like Apple's: the main pill keeps
the higher one, the other drops into a round bubble beside it (a ring for the
timer, bars for music). Click the bubble to open that thing's card.

Every compact view is a `Chip` (`island/Chip.qml`): leading wing · mark ·
trailing wing, both wings the same width, each item centred in its wing.

## Privacy, screenshots, agents, dictation

- **Privacy dots** (left of the island): leaf = camera, terracotta = mic,
  blue = screen being shared. They stay whatever the island shows; when one
  starts the island names the app for a moment, and hovering the dots names
  them again. Mic = any PipeWire `Stream/Input/Audio`; camera = PipeWire
  video input or any process holding `/dev/video*` (inotify-triggered scan);
  screen = Hyprland's `screencast` event. (`services/Privacy.qml`)
- **Screenshots**: hyprshot's notification becomes the island opening
  around the picture itself; click to open it. Still kept in the tray.
- **T3 Code**: with *Settings → General → Thread notifications* on, T3's
  notifications become an agent chip — ✓ thread completed (a few seconds),
  ? input / approval needed (stays until you focus T3 Code), ! failed or
  usage limit. Click to jump to the thread. T3 only notifies while its
  window is not focused.
- **Dictation**: while voxtype / speed-of-sound is listening, the mode chip
  shows your voice's live level (PipeWire peak meter on the default source)
  instead of a dot.

## Timer

One countdown, shown on the island like Apple's: a filling ring, the mark,
the time left (terracotta for the last ten seconds). Click it for the card —
pause, +1 min, cancel. When it ends the island grows into "Time." with a
soft chime (`assets/chime.wav`, made by `tools/chime.py`) and stays until you
stop it, add a minute, or run it again.

Durations: `25m`, `1h30`, `1h 30m`, `90s`, `1:30`, `2:00:00`, `5` (minutes),
`1.5h` — anything after the duration is the label. The end time is stored in
`~/.local/state/marble/timer.json`, so a restart or a suspend never loses it.

```
qs ipc call timer start "25m focus"     qs ipc call timer pause
qs ipc call timer add 60                qs ipc call timer cancel
qs ipc call timer status
```

## marble-menu

`bin/marble-menu` (linked into `~/.local/bin`) is a `rofi -dmenu` stand-in:

```sh
printf 'a\nb\n' | marble-menu -p "Pick" [-password] [-display-columns N] \
                              [-theme-str 'entry { placeholder: "…"; }']
```

It prints the choice and exits 0, or exits 1 when dismissed. It hands the
list over with `qs ipc call picker open` and waits on a FIFO; every two
seconds it checks the shell still holds its request, so a restart never
leaves a script hanging. If the shell is not running it falls back to rofi.

## Island modes

Any program can put a word on the island: write `label` to
`$XDG_RUNTIME_DIR/eww-mark/<source>` and delete the file to clear it (the
directory name is kept from the eww era so tmux, voxtype, the dictation
bridge and `hypr/land/floating.lua` did not have to change). Or:
`qs ipc call modes set <source> <label>` / `… clear <source>`.

## Marble · Celestia

The island opens a four-pointed paper star. A meteor marks new notifications.
The lock screen draws Orion and a crescent opposite a ringed planet. In
portrait the charts move to opposite corners. The Stats moons fill with use.

`tools/celestia.py` uses the ink and paper drawing helpers from
`tools/flora.py`. The two collections share the stepped frame player in
`components/Flora.qml`. The separate greetd login still uses the original
flowers. After changing the Marble palette, regenerate the shell art and
restart Quickshell.

```sh
python3 -B ~/.config/quickshell/tools/celestia.py
```

The desktop uses a crop of the Roman Space Telescope's
[Orion Nebula](https://science.nasa.gov/asset/roman/orion-nebula/).
T3 Code uses the quieter protostar detail from the same observation.
Images by NASA, STScI and Caltech/IPAC. Image processing by Joseph DePasquale,
Robert Hurt, Alyssa Pagan, Dario Fadda and Maxime Rizzo. The 2560 × 1600
crops in `~/Pictures/wallpapers/originals/` are the inputs for RMY.

```sh
cd ~/Programming/Personal/reverse_material_you
for name in roman-orion roman-orion-protostar; do
    target/release/reverse_material_you -t marble-dark \
        -i "$HOME/Pictures/wallpapers/originals/$name.png" \
        -o "$HOME/Pictures/wallpapers/marble-dark/$name-marble-dark.png"
done
cp ~/Pictures/wallpapers/marble-dark/roman-orion-protostar-marble-dark.png ~/.t3/userdata/themes/celestia.png
```

The wallpaper path lives in `~/.config/theme/wallpaper.conf`. T3 Code keeps
Celestia and Fern as separate themes.

## Notifications and D-Bus

`~/.local/share/dbus-1/services/` overrides swaync's and mako's activation
files so a notification sent while the shell is down starts Quickshell, not
an old daemon.

## Agent worktrees

Press **Alt+Space, V** to search T3 threads and their projects’ Git worktrees.
**Review** on a T3 chip opens its checkout. Ambiguous notification titles open
the picker. The bridge matches the project to a tmux session by its root,
uses the first pane of the first window, and focuses the Ghostty tmux client
on Hyprland workspace 1. An occupied non-editor pane reports that it is busy.

A checkout gets a tab in that session’s Neovim with a tab-local working
directory. Enter opens a changed file, r refreshes the list, and
**Space, w, p** returns to the previous checkout (with the configured leader).
The list includes branch changes against the merge base with origin’s default
branch, main or master when available, plus local changes and untracked files.

Active local T3 projects without a matching session get a detached editor.
Only untouched sessions created by the watcher are eligible for cleanup
after an hour of inactivity. The watcher reads the installed T3 v2 SQLite
projections in read-only mode. The agent integration does not require MCP.

A failed Neovim build offers **Jump to error** in the island and notification
tray. **Super+Z** captures the originating window for dictation. Switching
windows before transcription finishes offers **Return & paste** or **Copy**.

## Docker

Alt+U shows Docker services and their latest observed development-watcher
state. The watcher follows new container logs and recognizes cargo-watch,
Uvicorn, nodemon and common Vite/Bun messages. Silent in-process reloads
have no Docker event to observe.

The island shows unexpected exits, OOM kills, unhealthy checks, recognized
build failures and repeated starts (three within two minutes). Routine
reloads stay in the drawer. Alerts are limited to one every 30 seconds
across the stack, with a two-minute per-container cooldown. A reported
problem can show one recovery after 30 stable seconds. Click the Docker
chip to open that container’s logs in Ghostty.

## Island gallery

Run `python3 ~/.config/quickshell/tools/gallery/render.py ~/.local/share/marble/island-gallery`
to generate a self-contained `index.html` and individual PNGs. The script runs
a separate offscreen Quickshell instance with sample inputs and captures the
settled production island components. The gallery lets you choose the main
chip and a second activity to see a split or priority override. Combinations
with identical side-badge artwork share an image.

Click **Edit** in the screenshot card to crop, draw, add arrows or text,
or blur a region in Satty. Hovering keeps the card open. Clicking the image
opens the viewer. Save writes a timestamped PNG beside the original, and
Copy puts the edited image on the clipboard. The launcher finds `satty`
on PATH or in `~/.local/bin`.

## Tablet mode

Folding the ExpertBook switches Marble to its tablet controls. The island
briefly shows the mode at its usual height. Tap the island for Apps, the
workspace numeral for Workspaces, or use the right-side bar for the
screenshot button, on-screen keyboard, Voxtype, rotation lock, brightness
and volume, and tablet settings. Tap the lock icon to lock the session.
Swipe the textured pad up for the next workspace or down for the previous one.
In Workspaces, tap a workspace to switch
there, or tap **Move** beside a window and choose an existing workspace or
**New workspace**. **Go there** on the island follows a move.

The on-screen keyboard uses a Wayland virtual keyboard with a standard
US/Slovenian keymap. The first key press builds its helper using a C compiler,
`wayland-scanner`, and the Wayland and libxkbcommon headers. Tap the password
field on the session lock to type there.
Voxtype dictates into Finder when it is open and into the focused app otherwise.
If the rail is missing, touch and hold the shooting star at the top
right for 0.6 seconds. Tablet settings can force either mode until the
next hinge change. From a terminal, `qs ipc call tablet mode tablet` shows
the tablet controls and `qs ipc call tablet mode auto` restores detection.

`qs ipc call tablet status` reports the fold state and its source.
`intel-hid` reads the current switch state on startup, after events and
every five seconds. Before the kernel registers the switch or if access
is unavailable, `hyprland` uses the last event from `bin/tablet-switch`.
The ExpertBook uses `tools/udev/99-marble-tablet.rules` in
`/etc/udev/rules.d/` to give x_x read access to that switch alone.
Run `python3 -B tests/test_tablet.py` and `sh tests/pad-test.sh` from
the Quickshell directory to check the sensors and touch gestures.

Hold the workspace pad to open app actions in the island. The pad widens
inward, and lifting your finger leaves the menu open. Swipe up or down to
highlight an item, right to open its submenu, and left to go back. Tap the
pad to select. A regular vertical swipe still switches workspaces when the
menu is closed.

A terminal with an attached tmux client offers sessions, windows, and panes.
When Neovim is in the foreground of the active pane, its menu comes first.
Use its **tmux** submenu to switch to another session, window, or pane.
Neovim offers file and project searches with the on-screen keyboard, buffers,
Harpoon, diagnostics, compile controls, and Git actions.
Chromium offers tabs in the current window when launched with the Marble
Chromium wrapper. Existing Chromium sessions can use previous and next tab
until the browser is relaunched through the wrapper. The extension sends tab
titles and IDs to Marble over a private Unix socket. If an app has no menu
and a media player is active, the island offers playback controls. Select
**Search in a new tab** in Chromium or **Search Spotify** in the Spotify
desktop app to bring up the keyboard. The pad returns when the keyboard
is dismissed.
