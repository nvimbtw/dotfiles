pragma Singleton

import QtQuick
import QtQuick.LocalStorage
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Hyprland
import Quickshell.Networking
import ".."
import "fuzzy.js" as Fuzzy

// Everything Super+K can find, and the order it comes in.
//
// Opening the finder takes one snapshot of what exists (apps, windows,
// networks, logins…), so rows never move under the cursor while you type.
// Rows keep ids, never the live objects: Quickshell replaces those at will,
// and a stale one reads as undefined. Look them up again when a row is taken.
// A row is
//
//   { id, label, sub, icon | glyph + tone, keys, fields, bias,
//     verb, go | fill | mode | run | address,         Enter
//     altVerb, alt,                            Ctrl+Enter
//     danger,   needs a second Enter, and is never learned
//     altDanger,  the same for Ctrl+Enter
//     only,     shows up only when this word is typed
//     quiet }   never learned (logins, sums, web searches)
Singleton {
    id: root

    property var items: []

    function say(source, label, ms) {
        Modes.set("ipc." + source, label);
        said.source = "ipc." + source;
        said.interval = ms || 2400;
        said.restart();
    }
    Timer {
        id: said
        property string source
        onTriggered: Modes.clear(source)
    }

    function sh(command) {
        Quickshell.execDetached(["sh", "-c", command]);
    }
    function ipc(...args) {
        Quickshell.execDetached(["qs", "ipc", "call", ...args]);
    }
    function iconFor(name) {
        return name ? (Quickshell.iconPath(name, true) || Quickshell.iconPath(name.toLowerCase(), true) || "") : "";
    }

    // ── what you picked before ──────────────────────────────────────────
    // Every unique search, every unique thing it ran, and one row per time a
    // search ran something. Weights are worked out from that log on opening:
    // a pick counts half as much every two weeks.
    property var typed: ({})   // search -> { item: weight }
    property var used: ({})    // item -> weight

    function database(work) {
        try {
            const db = LocalStorage.openDatabaseSync("marble-finder", "", "Marble finder history", 1000000);
            db.transaction(tx => {
                tx.executeSql("CREATE TABLE IF NOT EXISTS search (id INTEGER PRIMARY KEY, text TEXT NOT NULL UNIQUE)");
                tx.executeSql("CREATE TABLE IF NOT EXISTS ran (id INTEGER PRIMARY KEY, item TEXT NOT NULL UNIQUE, label TEXT NOT NULL)");
                tx.executeSql("CREATE TABLE IF NOT EXISTS search_ran (search_id INTEGER NOT NULL REFERENCES search(id), "
                    + "ran_id INTEGER NOT NULL REFERENCES ran(id), at INTEGER NOT NULL)");
                tx.executeSql("CREATE INDEX IF NOT EXISTS search_ran_at ON search_ran (at)");
                work(tx);
            });
        } catch (e) {
            console.warn("finder history:", e);
        }
    }
    function recall() {
        const now = Date.now(), t = {}, u = {};
        database(tx => {
            const rows = tx.executeSql("SELECT s.text AS text, r.item AS item, SUM(pow(0.5, (? - sr.at) / 1209600000.0)) AS weight "
                + "FROM search_ran sr JOIN search s ON s.id = sr.search_id JOIN ran r ON r.id = sr.ran_id "
                + "WHERE sr.at > ? GROUP BY s.id, r.id", [now, now - 180 * 86400000]).rows;
            for (let i = 0; i < rows.length; ++i) {
                const { text, item, weight } = rows.item(i);
                u[item] = (u[item] ?? 0) + weight;
                if (text)
                    (t[text] ?? (t[text] = {}))[item] = weight;
            }
        });
        typed = t;
        used = u;
    }
    function learn(query, row) {
        if (row.danger || row.quiet || !row.id)
            return;
        const text = Fuzzy.fold(query).trim().slice(0, 60);
        database(tx => {
            tx.executeSql("INSERT OR IGNORE INTO search (text) VALUES (?)", [text]);
            tx.executeSql("INSERT INTO ran (item, label) VALUES (?, ?) ON CONFLICT (item) DO UPDATE SET label = excluded.label", [row.id, row.label]);
            tx.executeSql("INSERT INTO search_ran SELECT s.id, r.id, ? FROM search s, ran r WHERE s.text = ? AND r.item = ?", [Date.now(), text, row.id]);
        });
    }

    // ── logins ──────────────────────────────────────────────────────────
    // Names only; bin/marble-pass keeps the secrets in the login keyring.
    property var logins: ({ locked: false, synced: 0, items: [] })
    property bool loginsRead: false
    property bool syncing: false

    readonly property string syncedText: {
        if (syncing)
            return "syncing…";
        if (!logins.synced)
            return "from Bitwarden";
        const days = Math.floor((Date.now() / 1000 - logins.synced) / 86400);
        return logins.items.length + " logins  ·  synced " + (days < 1 ? "today" : days === 1 ? "yesterday" : days + " days ago");
    }
    function readLogins(unlock) {
        if (reader.running)
            return;
        reader.command = [Quickshell.shellDir + "/bin/marble-pass", "index"].concat(unlock ? ["--unlock"] : []);
        reader.running = true;
    }
    function copyLogin(login, field, what) {
        const p = copier.createObject(root, {
            what: what,
            command: [Quickshell.shellDir + "/bin/marble-pass", "copy", login.id, field]
        });
        p.running = true;
    }
    function sync(master) {
        if (syncing)
            return;
        syncing = true;
        Modes.set("ipc.pass", "Syncing passwords");
        syncer.master = master;
        syncer.running = true;
    }
    Process {
        id: reader
        stdout: StdioCollector { id: indexText }
        stderr: StdioCollector { id: indexError }
        onExited: code => {
            if (code !== 0) {
                root.say("pass", indexError.text.trim() || "Passwords unavailable");
                return;
            }
            try {
                root.logins = JSON.parse(indexText.text);
                root.loginsRead = !root.logins.locked;
                root.build();
            } catch (e) {}
        }
    }
    Component {
        id: copier
        Process {
            property string what
            stderr: StdioCollector { id: copyError }
            onExited: code => {
                root.say("pass", code === 0 ? what : copyError.text.trim() || "Couldn't copy");
                destroy();
            }
        }
    }
    Process {
        id: syncer
        property string master
        command: [Quickshell.shellDir + "/bin/marble-pass", "sync"]
        stdinEnabled: true
        stdout: StdioCollector { id: syncText }
        stderr: StdioCollector { id: syncError }
        onStarted: {
            write(master + "\n");
            master = "";
            stdinEnabled = false;
        }
        onExited: code => {
            stdinEnabled = true;
            root.syncing = false;
            root.say("pass", code === 0 ? "Synced " + syncText.text.trim() + " logins" : syncError.text.trim() || "Sync failed", 4000);
            if (code === 0)
                root.readLogins(false);
        }
    }

    // ── programs on $PATH ───────────────────────────────────────────────
    property var programs: []
    Process {
        id: programScan
        command: ["sh", "-c", "IFS=:; for d in $PATH; do [ -d \"$d\" ] && find \"$d\" -maxdepth 1 \\( -type f -o -type l \\) -perm -u+x -printf '%f\\n' 2>/dev/null; done | sort -u"]
        stdout: StdioCollector {
            onStreamFinished: root.programs = text.split("\n").filter(Boolean).map(name => ({
                id: "run:" + name, label: name, sub: "command", glyph: "\uf120", run: name, verb: "Run",
                fields: [[Fuzzy.fold(name), 0.6]], bias: 0, command: true,
                danger: /^(shutdown|reboot|poweroff|halt)$/.test(name)
            }))
        }
    }

    // ── the snapshot ────────────────────────────────────────────────────
    function refresh() {
        recall();
        Lookup.refresh();
        Projects.refresh();
        build();
        if (!loginsRead)
            readLogins(false);
        if (!programScan.running)
            programScan.running = true;
    }

    function make(row, ...aliases) {
        const name = Fuzzy.fold(row.label), plain = Fuzzy.squash(name);
        row.fields = [[name, 1]].concat(plain && plain !== name && !row.window ? [[plain, 1]] : [], row.key ? [[row.key, 1]] : [], aliases.filter(Boolean).map(a => [Fuzzy.fold(a), 0.6]));
        row.bias = row.bias ?? 0;
        return row;
    }

    function roman(n) {
        return ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"][n] ?? String(n);
    }
    // this session first, then workspace order
    function windows() {
        const rank = w => !w.session || w.session.id === Desktops.current ? -1 : w.session.id;
        return Hyprland.toplevels.values.map(t => {
            const app = t.lastIpcObject?.class ?? "";
            return {
                label: t.title || "(untitled)",
                app,
                icon: iconFor(app),
                ws: Desktops.logical(t.workspace?.id ?? 0),
                session: Desktops.owner(t.workspace?.id ?? 0),
                address: t.address,
                elsewhere: t.workspace?.id > 0 && t.workspace.id !== Hyprland.focusedWorkspace?.id && !t.lastIpcObject?.pinned
            };
        }).sort((a, b) => rank(a) - rank(b) || a.ws - b.ws).map(w => Object.assign(w, {
            sub: (Desktops.items.length > 1 ? (w.session?.name ?? "Shared") + "  ·  " : "")
                + w.app.split(".").pop().toLowerCase() + (w.ws > 0 ? "  ·  " + roman(w.ws) : "")
        }));
    }

    function loginRows() {
        const rows = [];
        for (const login of logins.items) {
            const about = [login.user, login.hosts.join(" "), "login"];
            if (login.password)
                rows.push(make({
                    id: "pass:" + login.id, label: login.name + " password", sub: login.user, glyph: "󰌾", tone: Theme.sand,
                    verb: "Copy password", go: () => copyLogin(login, "password", "Password copied · clears in 45 s"),
                    altVerb: login.user ? "Copy username" : "", alt: () => copyLogin(login, "user", "Username copied"),
                    quiet: true, login: true, bias: -4
                }, ...about));
            if (login.totp)
                rows.push(make({
                    id: "code:" + login.id, label: login.name + " code", sub: "two-factor", glyph: "󰦝", tone: Theme.sand,
                    verb: "Copy code", go: () => copyLogin(login, "totp", "Code copied"),
                    quiet: true, login: true, bias: -5
                }, ...about, "2fa otp totp"));
        }
        return rows;
    }
    function loginActions() {
        if (logins.locked)
            return [make({ id: "act:unlock", label: "Unlock passwords", sub: "keyring is locked", glyph: "󰌾", tone: Theme.muted,
                verb: "Unlock", go: () => readLogins(true), quiet: true })];
        return [make({ id: "act:sync", label: "Sync passwords", sub: syncedText, glyph: "󰓦", tone: Theme.muted,
            verb: "Sync", mode: "sync", quiet: true, bias: -12 }, "bitwarden vault")];
    }

    function build() {
        const out = [];
        const add = (row, ...aliases) => out.push(make(row, ...aliases));

        for (const a of DesktopEntries.applications.values) {
            const appId = a.id;
            if (!a.noDisplay)
                add({ id: "app:" + a.id, label: a.name, sub: a.genericName || "app", icon: iconFor(a.icon), appId, verb: "Open", bias: 3,
                    go: () => DesktopEntries.applications.values.find(x => x.id === appId)?.execute() },
                    a.genericName, (a.keywords ?? []).join(" "), a.id.split(".").pop());
        }

        const front = Hyprland.activeToplevel?.address;
        for (const w of windows())
            add({ id: "win:" + w.app.toLowerCase(), label: w.label, sub: w.sub, icon: w.icon, glyph: "󰖯", address: w.address,
                window: true, front: w.address === front, verb: "Go to window",
                altVerb: w.elsewhere ? "Bring here" : "", bias: 2 }, w.app, w.session?.name, "window");

        for (const p of Projects.items) {
            out.push(Projects.row(p));
            if (p.desktop >= 0)
                add({ id: "", label: "Close " + p.name, sub: "session", glyph: "󰅖", tone: Theme.terracotta, danger: true, only: "close", bias: 2,
                    verb: "Save and close", go: () => Projects.run("close", p.key) });
        }

        for (const n of Net.networks) {
            const about = "Wi-Fi  ·  " + (n.connected ? "connected" : n.known ? "saved" : Net.percent(n.signalStrength) + "%");
            add({ id: "wifi:" + n.name, label: n.name, sub: about, glyph: Net.glyphFor(n.signalStrength),
                tone: n.connected ? Theme.leaf : Theme.inkDim, bias: n.known ? 0 : -6,
                // Leaving the network you are on is one step further away.
                verb: n.connected ? "Show networks" : "Join", quiet: n.connected,
                mode: n.connected ? "wifi" : "", network: n.connected ? "" : n.name,
                ask: !n.connected && !n.known && Net.secured(n) }, "wifi wi-fi network");
        }

        const adapter = Bluetooth.defaultAdapter;
        for (const d of Bluetooth.devices?.values ?? []) {
            if (!d.paired)
                continue;
            const name = d.name || d.deviceName || d.address, address = d.address, linked = d.connected;
            add({ id: "bt:" + d.address, label: name, sub: "Bluetooth  ·  " + (d.connected ? "connected" : "paired"), glyph: "󰂯",
                tone: d.connected ? Theme.leaf : Theme.inkDim, verb: d.connected ? "Disconnect" : "Connect", quiet: d.connected,
                go: () => {
                    const live = Bluetooth.devices.values.find(x => x.address === address);
                    if (linked)
                        return live?.disconnect();
                    say("bluetooth", "Connecting · " + name, 5000);
                    if (live && Bluetooth.defaultAdapter?.enabled)
                        live.connect();
                    else
                        Quickshell.execDetached(["sh", "-c", "rfkill unblock bluetooth; bluetoothctl power on; sleep 1; bluetoothctl connect \"$1\"", "sh", address]);
                } }, "bluetooth");
        }

        // modes that open in place, and the script menus
        const menus = Quickshell.shellDir + "/menus/";
        const mode = (name, label, glyph, keys, ...aliases) => add({ id: "mode:" + name, label, sub: "", glyph, tone: Theme.primary,
            keys, mode: name, verb: "Show", home: true, bias: 4 }, ...aliases);
        const menu = (name, label, glyph, keys, command, ...aliases) => add({ id: "menu:" + name, label, sub: "", glyph, tone: Theme.primary,
            keys, verb: "Show", home: true, bias: 4, go: () => sh(command) }, ...aliases);
        mode("projects", "Projects", "󰍹", "Alt D", "desktop sessions manage new rename close");
        mode("wifi", "Wi-Fi", "󰤨", "Alt Space N", "wifi network internet");
        menu("bluetooth", "Bluetooth", "󰂯", "Alt Space B", menus + "bluetooth.sh");
        mode("passwords", "Passwords", "󰌾", "Alt Space P", "bitwarden logins vault");
        menu("clipboard", "Clipboard history", "󰅍", "Alt Space C", "cliphist list | marble-menu -p Clipboard -display-columns 2 | cliphist decode | wl-copy", "copy paste");
        menu("tasks", "Tasks", "󰄬", "Alt Space T", menus + "tasks.sh", "todo");
        menu("packages", "Packages", "󰏖", "Alt Space M", menus + "pacman.sh", "pacman install update remove");
        mode("timer", "Timer", "󰔛", "Alt Space Shift T", "countdown alarm");
        mode("windows", "Windows", "󰖯", "Alt Space W", "switch");

        Lookup.rows().forEach(([row, aliases]) => add(row, aliases));

        const act = (id, label, glyph, keys, go, ...aliases) => add({ id: "act:" + id, label, sub: "", glyph, tone: Theme.inkDim,
            keys, go, verb: "Run", bias: 3 }, ...aliases);
        const risky = (id, label, glyph, go, ...aliases) => add({ id: "act:" + id, label, sub: "", glyph, tone: Theme.terracotta,
            go, verb: label, danger: true, bias: -2 }, ...aliases);
        act("lock", "Lock screen", "󰌾", "Alt Y", () => sh("qs ipc call lockscreen lock || hyprlock"));
        // These would be a nasty surprise as a suggestion under a quick Enter.
        const sharp = (row, ...aliases) => add(Object.assign({ sub: "", keys: "", tone: Theme.inkDim, quiet: true, bias: 1 }, row), ...aliases);
        sharp({ id: "act:suspend", label: "Suspend", glyph: "󰤄", verb: "Suspend", go: () => sh("systemctl suspend") }, "sleep system");
        risky("reboot", "Restart computer", "󰜉", () => sh("systemctl reboot"), "reboot system");
        risky("poweroff", "Shut down", "󰐥", () => sh("systemctl poweroff"), "shutdown power off system");
        act("dnd", Notifs.dnd ? "Turn off do not disturb" : "Do not disturb", "󰂛", "Alt Shift N", () => ipc("notifs", "dnd"), "dnd quiet silence notifications");
        act("tray", "Notifications", "󰂚", "Alt N", () => ipc("tray", "toggle"), "tray");
        act("stats", "System stats", "󰍛", "Alt U", () => ipc("stats", "toggle"), "cpu memory ram docker");
        act("player", "Media player", "󰝚", "Alt C", () => ipc("player", "toggle"), "music");
        act("overview", "Overview", "󰕮", "Super", () => ipc("launcher", "overview"), "workspaces");
        act("shot", "Screenshot", "󰹑", "Print", () => sh("sleep 0.4; ~/.config/hypr/scripts/screenshot.sh"), "capture screen");
        act("region", "Screenshot a region", "󰩭", "Alt Print", () => sh("sleep 0.4; hyprshot -m region -o ~/Pictures/Screenshots"), "capture area selection");
        act("mute", Audio.muted ? "Unmute" : "Mute", "󰝟", "", () => Audio.toggleMute(), "sound volume audio");
        act("layout", "Switch keyboard layout", "󰌌", "Super Space", () => Keyboard.next(), "language slovenian english");
        act("downloads", "Organize downloads", "󰉍", "Alt F", () => sh("/home/x_x/Downloads/organize_downloads.sh"), "files");
        act("shell", "Restart shell", "󰑓", "Alt R", () => Quickshell.execDetached(["hyprctl", "eval",
            'hl.exec_cmd("~/.config/quickshell/bin/restart-shell")']), "quickshell marble reload");
        const wifiOn = Networking.wifiEnabled, btOn = adapter?.enabled ?? false;
        sharp({ id: "act:wifitoggle", label: wifiOn ? "Turn Wi-Fi off" : "Turn Wi-Fi on", glyph: "󰖩", danger: wifiOn,
            verb: wifiOn ? "Turn off" : "Turn on", go: () => {
                Networking.wifiEnabled = !wifiOn;
            } }, "wifi network");
        sharp({ id: "act:bttoggle", label: btOn ? "Turn Bluetooth off" : "Turn Bluetooth on", glyph: "󰂯",
            verb: btOn ? "Turn off" : "Turn on", go: () => sh(btOn
                ? "bluetoothctl power off; rfkill block bluetooth" : "rfkill unblock bluetooth; bluetoothctl power on") }, "bluetooth");
        risky("wipe", "Clear clipboard history", "󰅍", () => sh("cliphist wipe"), "wipe");
        if (Media.player) {
            act("play", Media.playing ? "Pause music" : "Play music", Media.playing ? "󰏤" : "󰐊", "", () => Media.player?.togglePlaying(), "resume media song");
            act("next", "Next song", "󰒭", "", () => Media.player?.next(), "skip track music");
            act("previous", "Previous song", "󰒮", "", () => Media.player?.previous(), "back track music");
        }
        if (Timers.active) {
            act("timerpause", Timers.paused ? "Resume timer" : "Pause timer", "󰔛", "", () => Timers.pause());
            act("timercancel", "Cancel timer", "󰔛", "", () => Timers.cancel(), "stop");
        }

        items = out.concat(loginRows(), loginActions());
    }

    // ── the empty finder ────────────────────────────────────────────────
    function home() {
        const groups = [], again = Projects.reopenRow();
        if (again)
            groups.push(["This session", [again]]);
        const usual = items.filter(r => used[r.id] > 0 && !r.window && !r.quiet && !r.danger && !r.project?.here)
            .sort((a, b) => used[b.id] - used[a.id]).slice(0, 4);
        groups.push(["Suggested", usual]);
        groups.push(["Windows", items.filter(r => r.window && !r.front).slice(0, 5)]);
        groups.push(["More", items.filter(r => r.home && !usual.includes(r))]);
        const out = [];
        for (const [heading, rows] of groups)
            rows.forEach((r, i) => out.push(i ? r : Object.assign({}, r, { heading })));
        return out;
    }

    // ── typed ───────────────────────────────────────────────────────────
    // Rows that exist only because of what was typed.
    function direct(text) {
        const out = [];
        const timer = /^\d+(?:\.\d+)?\s*(h|m|s|min|sec|hr)|^\d+:\d{2}/i.test(text) ? Timers.parse(text) : null;
        if (timer)
            out.push({ id: "", label: "Timer  " + Timers.fmt(timer.ms) + (timer.label ? "  ·  " + timer.label : ""),
                sub: Timers.active ? "replaces the running one" : "", glyph: "󰔛", tone: Theme.primary, quiet: true,
                verb: "Start", go: () => Timers.start(timer.ms, timer.label) });
        const sum = Fuzzy.calc(text);
        if (sum !== null)
            out.push({ id: "", label: "= " + sum, sub: text, glyph: "󰃬", tone: Theme.primary, quiet: true, verb: "Copy result",
                go: () => {
                    Quickshell.execDetached(["wl-copy", "--", sum]);
                    say("copied", "Copied " + sum);
                } });
        const level = text.match(/^(vol|volume|bright|brightness)\s+(\d{1,3})\s*%?$/i);
        if (level && +level[2] <= 100) {
            const sound = level[1][0].toLowerCase() === "v", n = +level[2];
            out.push({ id: "", label: (sound ? "Volume " : "Brightness ") + n + "%", sub: "now " + (sound ? Audio.percent : Brightness.percent) + "%",
                glyph: sound ? "󰕾" : "󰃠", tone: Theme.primary, quiet: true, verb: "Set",
                // a black panel is hard to find your way back from
                go: () => sound ? Audio.setVolume(n / 100) : Brightness.set(Math.max(1, n)) });
        }
        const session = text.match(/^(?:new )?(?:session|project) (.{1,40})$/i);
        if (session)
            out.push(Projects.newRow(session[1].trim()));
        const url = Fuzzy.url(text);
        if (url)
            out.push({ id: "", label: url, sub: "", glyph: "󰖟", tone: Theme.primary, quiet: true, verb: "Open address",
                go: () => Quickshell.execDetached(["chromium", url]) });
        return out;
    }

    function find(query) {
        const text = query.trim();
        if (!text)
            return home();
        if (text.startsWith(">")) {
            const command = text.slice(1).trim();
            return command ? [{ id: "", label: command, sub: "run in shell", glyph: "\uf120", run: command, quiet: true, verb: "Run" }] : [];
        }

        const q = Fuzzy.fold(text), terms = q.split(/\s+/);
        const learned = Fuzzy.boosts(typed, q);
        const prefixed = Lookup.route(query, learned);
        if (prefixed)
            return prefixed;

        // "spotify pass" is asking for the login; "spotify" is not
        const asked = terms.some(t => t.length > 2 && ("password".startsWith(t) || ["login", "code", "2fa", "otp"].includes(t)));
        const scored = [];
        const consider = r => {
            if (r.login && q.length < 3 || r.only && !terms.some(t => t.length > 2 && r.only.startsWith(t)))
                return;
            let s = Fuzzy.match(r.fields, terms);
            if (s <= 0)
                return;
            s += r.bias;
            if (!r.danger && !r.quiet)
                s += (learned[r.id] ?? 0) + Math.min(8, 3 * Math.log2(1 + (used[r.id] ?? 0)));
            if (r.login && asked && terms.length > 1)
                s += 100;
            else if (!r.command && !r.login && r.fields.some(f => f[1] === 1 && f[0] === q))
                s += 1000;   // its exact name always wins
            scored.push({ r, s });
        };
        items.forEach(consider);
        programs.forEach(consider);
        scored.sort((a, b) => b.s - a.s || a.r.label.length - b.r.label.length || (a.r.label < b.r.label ? -1 : 1));

        // a command that is already here under its proper name
        const names = {};
        for (const { r } of scored)
            if (!r.command) {
                r.fields.forEach(f => f[1] === 1 && (names[f[0]] = true));
                if (r.appId)
                    names[Fuzzy.fold(r.appId.split(".").pop())] = true;
            }
        let commands = 0;
        const found = scored.map(x => x.r).filter(r => !r.command || (!names[r.fields[0][0]] && ++commands <= 6)).slice(0, 40);

        const rows = direct(text).concat(found);
        if (q.length >= 3)
            rows.push(...Lookup.clipRows(text, 3));
        rows.push({ id: "", label: "Search the web for “" + text + "”", sub: "", glyph: "󰍉", tone: Theme.muted, quiet: true, verb: "Search",
            go: () => Quickshell.execDetached(["chromium", "https://www.google.com/search?q=" + encodeURIComponent(text)]) });
        // A login is never first unless you asked for one, so a quick Enter
        // can't put a password on the clipboard.
        if (rows[0].login && !asked)
            rows.unshift(rows.splice(rows.findIndex(r => !r.login), 1)[0]);
        return rows;
    }

    // passwords mode: logins only, then the sync row
    function findLogins(query) {
        const q = Fuzzy.fold(query).trim(), rows = loginRows();
        const terms = q.split(/\s+/);
        const found = !q ? rows : rows.map(r => ({ r, s: Fuzzy.match(r.fields, terms) + r.bias })).filter(x => x.s > 0)
            .sort((a, b) => b.s - a.s).map(x => x.r);
        return found.concat(loginActions());
    }
}
