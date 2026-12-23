import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Networking
import "../services"
import "../components"
import ".."

// The finder, grown out of the island. One surface, several kinds of list:
//
//   all      Super+K: everything at once (services/Search.qml finds and
//            ranks it). Ctrl+Enter takes a row's second action; the modes
//            below open in place, and Backspace on an empty field returns
//   passwords  Bitwarden logins from the keyring, and syncing them
//   projects  Alt+D: desktop sessions and project folders. 1–9 switch, F2
//            renames, Ctrl+Enter or Delete closes; one with saved windows
//            asks whether to reopen them
//   apps     desktop entries, ranked by what you actually open;
//            start with ">" to run a shell command instead
//   windows  every open window, by title and class
//   run      programs on $PATH (rofi's `run`); typed arguments run as-is
//   wifi     networks (connected, saved, then by signal): Enter joins, or
//            leaves the one you are on; a new secured network turns the
//            field into a password prompt in place (Escape goes back)
//   timer    "25m focus", "1h30", "90s", "1:30" — or a preset; apps mode
//            offers the same row whenever the query reads as a duration
//   pick     whatever a script handed `marble-menu` (dmenu / rofi -dmenu)
//
// Type to filter; arrows / Tab / Ctrl+N,P move; Enter takes the highlighted
// row (or, in a picker, what you typed if nothing matches); Shift+Enter
// takes the typed text as-is. Escape or a click outside folds it away.
IslandView {
    id: root

    property string mode: "apps"
    signal closeRequested
    signal modeRequested(string mode)

    readonly property bool all: mode === "all"
    property bool nested: false      // opened from "all"; Backspace goes back
    property var armed: null         // a dangerous row, waiting for its second Enter
    property bool armedAlternate: false
    property bool vaultAsk: false    // passwords mode wants the master password
    property var projectAsk: null    // projects mode: reopen this one's windows, or start new?
    property var projectName: null   // projects mode: the one being renamed

    property string query: ""
    property int selected: 0
    property var pointer: null       // where the mouse was last seen
    // The island growing under a resting mouse looks like movement.
    Timer { id: settling; interval: 450 }
    property bool touchLayout: false
    property real availableHeight: 520
    property real availableWidth: 580
    readonly property int rowH: touchLayout ? 52 : 42
    readonly property int visibleRows: touchLayout ? Math.max(1, Math.min(8, Math.floor((availableHeight - 76) / rowH))) : 8

    readonly property bool voiceAvailable: mode === "apps" || mode === "run"
    readonly property string voiceStage: Modes.entries["dictation:voxtype"] ?? ""
    readonly property bool listening: voiceStage === "Listening"
    readonly property bool voiceBusy: ["Transcribing", "Pasting"].includes(voiceStage)
    property string voiceToken: ""

    function toggleVoice() {
        if (!active || !voiceAvailable || voiceBusy || dictate.running)
            return;
        if (!listening)
            voiceToken = Date.now() + "-" + Math.floor(Math.random() * 1000000000);
        input.forceActiveFocus();
        dictate.exec([Quickshell.shellDir + "/bin/dictate", "finder", voiceToken]);
    }

    function acceptTranscript(token, path) {
        const prefix = Quickshell.env("XDG_RUNTIME_DIR") + "/voxtype/finder-";
        if (!active || !voiceAvailable || !voiceToken || token !== voiceToken
                || !path.startsWith(prefix) || !/^[a-z0-9_]+$/.test(path.slice(prefix.length)))
            return false;
        transcriptFile.path = path;
        const transcript = transcriptFile.text().trim().replace(/[\r\n]+/g, " ");
        transcriptFile.path = "";
        voiceToken = "";
        if (!transcript)
            return false;
        const position = input.selectionStart;
        input.remove(position, input.selectionEnd);
        input.insert(position, transcript);
        input.forceActiveFocus();
        return true;
    }

    FileView {
        id: transcriptFile
        blockLoading: true
        blockAllReads: true
        printErrors: false
    }

    Process {
        id: dictate
        onExited: code => {
            if (code !== 0)
                root.voiceToken = "";
        }
    }

    readonly property var req: Picker.request
    // the network waiting for its password (wifi mode)
    property var wifiAsk: null
    readonly property bool password: (mode === "pick" && (req?.password ?? false)) || (mode === "wifi" && wifiAsk !== null) || (mode === "passwords" && vaultAsk)
    readonly property string prompt: mode === "pick" ? (req?.prompt ?? "") : mode === "summon" ? "Summon" : mode === "windows" ? "Windows" : mode === "run" ? "Run" : mode === "timer" ? "Timer" : mode === "wifi" ? (wifiAsk ? "Password" : "Wi-Fi") : mode === "passwords" ? (vaultAsk ? "Bitwarden" : "Passwords") : mode === "projects" ? (projectName ? "Rename" : projectAsk ? projectAsk.name : "Projects") : ""
    readonly property string placeholder: {
        if (mode === "pick")
            return req?.placeholder || (password ? "Password" : (req?.items?.length ? "Filter…" : "Type…"));
        if (mode === "summon")
            return "Bring a window here…";
        if (mode === "windows")
            return "Go to…";
        if (mode === "run")
            return "Command…";
        if (mode === "timer")
            return "25m focus, 1h30, 90s…";
        if (mode === "wifi")
            return wifiAsk ? "for " + wifiAsk.name : (Networking.wifiEnabled ? "Filter networks…" : "Wi-Fi is off");
        if (mode === "passwords")
            return vaultAsk ? "Master password" : "Filter logins…";
        if (mode === "projects")
            return projectName ? "New name" : projectAsk ? "Reopen where you left off?" : "Open, or name a new session…";
        if (all)
            return "Search or run anything…";
        return "Open…";
    }

    // ── sources ─────────────────────────────────────────────────────────
    readonly property var apps: DesktopEntries.applications.values.filter(a => !a.noDisplay)

    readonly property var usage: {
        try {
            return JSON.parse(usageFile.text() || "{}");
        } catch (e) {
            return {};
        }
    }
    FileView {
        id: usageFile
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/marble/launcher.json"
        blockLoading: true
        printErrors: false
    }

    // every executable on $PATH, for run mode
    property var bins: []
    Process {
        id: binScan
        command: ["sh", "-c", "IFS=:; for d in $PATH; do [ -d \"$d\" ] && find \"$d\" -maxdepth 1 \\( -type f -o -type l \\) -perm -u+x -printf '%f\\n' 2>/dev/null; done | sort -u"]
        stdout: StdioCollector {
            onStreamFinished: root.bins = text.split("\n").filter(b => b)
        }
    }
    onModeChanged: {
        if (mode === "run" && !binScan.running)
            binScan.running = true;
        if (active) {
            // moved between "all" and one of its modes without folding
            Net.scan(mode === "wifi");
            reset();
            // `results` may still be the old list at this point
            Qt.callLater(() => {
                if (!query)
                    selected = firstChoice();
            });
        }
    }

    // Open one of the other lists in place of "all".
    function enter(row) {
        const net = row.ask ? Net.networks.find(n => n.name === row.network) ?? null : null;
        nested = nested || all;
        input.text = "";
        modeRequested(row.mode === "sync" ? "passwords" : row.mode || "wifi");
        projectAsk = row.project ?? null;
        selected = firstChoice();
        vaultAsk = row.mode === "sync";
        wifiAsk = net;
    }

    function score(text, q) {
        const t = text.toLowerCase();
        if (t === q)
            return 100;
        if (t.startsWith(q))
            return 80;
        if (t.split(/[\s\-_./]/).some(w => w.startsWith(q)))
            return 60;
        if (t.includes(q))
            return 40;
        return 0;
    }

    function timerRow(p) {
        return { label: "Timer  " + Timers.fmt(p.ms) + (p.label ? "  ·  " + p.label : ""), sub: Timers.active ? "replaces the running one" : "start", icon: "", timer: p };
    }

    function iconFor(name) {
        return Search.iconFor(name);
    }

    readonly property var results: {
        const q = query.trim().toLowerCase();
        if (mode === "all")
            return Search.find(query);
        if (mode === "passwords")
            return vaultAsk ? [] : Search.findLogins(query);
        if (mode === "projects")
            return projectName ? [] : projectAsk ? Projects.askRows(projectAsk) : Projects.find(query);
        if (mode === "pick") {
            if (password)
                return [];
            const items = req?.items ?? [];
            if (!q)
                return items;
            const out = [];
            for (const it of items) {
                const s = score(it.label, q);
                if (s > 0)
                    out.push({ it, s });
            }
            out.sort((a, b) => b.s - a.s);
            return out.map(x => x.it);
        }
        if (mode === "windows" || mode === "summon") {
            const wins = Search.windows().filter(w => mode !== "summon" || w.elsewhere);
            return !q ? wins : wins.filter(w => score(w.label, q) > 0 || score(w.app, q) > 0 || score(w.session?.name ?? "", q) > 0);
        }
        if (mode === "wifi") {
            if (wifiAsk)
                return [];
            const rows = [];
            for (const n of Net.networks) {
                if (q && score(n.name, q) <= 0)
                    continue;
                const bits = [];
                if (n.connected)
                    bits.push("connected");
                else if (n.state === ConnectionState.Connecting)
                    bits.push("connecting…");
                else if (n.known)
                    bits.push("saved");
                if (Net.secured(n))
                    bits.push("󰌾");
                bits.push(Net.percent(n.signalStrength) + "%");
                rows.push({ label: n.name, sub: bits.join("  "), glyph: Net.glyphFor(n.signalStrength), tone: n.connected ? Theme.leaf : n.known ? Theme.ink : Theme.inkDim, net: n });
            }
            rows.push({ label: Networking.wifiEnabled ? "Turn Wi-Fi off" : "Turn Wi-Fi on", sub: "", glyph: Networking.wifiEnabled ? "󰖪" : "󰖩", tone: Theme.muted, toggle: true });
            return rows;
        }
        if (mode === "timer") {
            const p = Timers.parse(query);
            if (p)
                return [timerRow(p)];
            if (query.trim())
                return [];
            return [["1m", ""], ["5m", ""], ["10m", ""], ["25m", "focus"], ["50m", "deep work"], ["1h", ""]].map(([d, l]) => timerRow({ ms: Timers.parse(d).ms, label: l }));
        }
        if (mode === "run") {
            const typed = query.trim();
            if (!typed)
                return [];
            const word = typed.split(/\s+/)[0].toLowerCase();
            const hasArgs = /\s/.test(typed);
            const hits = [];
            if (!hasArgs) {
                for (const b of bins) {
                    const sc = score(b, word);
                    if (sc > 0)
                        hits.push({ b, sc: sc - b.length * 0.01 });
                }
                hits.sort((x, y) => y.sc - x.sc);
            }
            const rows = hits.slice(0, 30).map(h => ({ label: h.b, sub: "", icon: iconFor(h.b), run: h.b }));
            if (hasArgs || !rows.some(r => r.label === typed))
                rows.push({ label: typed, sub: "run as typed", icon: "", run: typed });
            return rows;
        }
        // apps — a query that reads as a duration ("25m tea") offers a timer first
        const asTimer = /^\d+(?:\.\d+)?\s*(h|m|s|min|sec|hr)|^\d+:\d{2}/i.test(q) ? Timers.parse(query) : null;
        if (q.startsWith(">")) {
            const cmd = query.trim().slice(1).trim();
            return cmd ? [{ label: cmd, sub: "run in shell", icon: "", run: cmd }] : [];
        }
        if (!q) {
            const listed = touchLayout ? apps.slice() : apps.filter(a => (usage[a.id] ?? 0) > 0);
            listed.sort((a, b) => (usage[b.id] ?? 0) - (usage[a.id] ?? 0) || a.name.localeCompare(b.name));
            return (touchLayout ? listed : listed.slice(0, 6)).map(a => ({
                label: a.name, sub: a.genericName || "", icon: iconFor(a.icon), app: a
            }));
        }
        const scored = [];
        for (const a of apps) {
            let s = score(a.name, q);
            if (!s && ((a.genericName ?? "").toLowerCase().includes(q) || (a.keywords ?? []).some(k => k.toLowerCase().startsWith(q))))
                s = 20;
            if (s > 0)
                scored.push({ a, s: s + Math.min(10, usage[a.id] ?? 0) });
        }
        scored.sort((x, y) => y.s - x.s || x.a.name.localeCompare(y.a.name));
        const appRows = scored.slice(0, 30).map(x => ({ label: x.a.name, sub: x.a.genericName || x.a.comment || "", icon: iconFor(x.a.icon), app: x.a }));
        return asTimer ? [timerRow(asTimer)].concat(appRows) : appRows;
    }

    // ── taking a choice ─────────────────────────────────────────────────
    property bool answered: false

    function takeAny(row, alternate) {
        if (!row || (alternate && !row.altVerb))
            return;
        if (row.fill) {
            // a prefix: "f ", "kill "
            Search.learn(query, row);
            input.text = row.fill;
            return;
        }
        if ((row.danger || (alternate && row.altDanger)) && (armed !== row || armedAlternate !== !!alternate)) {
            armed = row;
            armedAlternate = !!alternate;
            return;
        }
        if (all && !(alternate && row.altDanger))
            Search.learn(query, row);
        if ((row.mode || row.ask) && !alternate) {
            enter(row);
            return;
        }
        if (row.address) {
            focusWindow(row.address, alternate);
            return;
        }
        closeRequested();
        if (alternate)
            row.alt();
        else if (row.network) {
            const net = Net.networks.find(n => n.name === row.network);
            if (net)
                Net.join(net, "");
        } else if (row.run)
            Quickshell.execDetached(["sh", "-c", row.run]);
        else
            row.go();
    }

    function focusWindow(address, summon) {
        // Keep the address even if closing the finder rebuilds the results.
        windowFocus.destination = summon ? (Hyprland.focusedWorkspace?.id ?? 0) : 0;
        windowFocus.address = address;
        closeRequested();
        windowFocus.restart();
    }

    function take(row, typedOnly, alternate) {
        if (vaultAsk) {
            const master = input.text;
            if (master) {
                input.text = "";
                Search.sync(master);
                closeRequested();
            }
            return;
        }
        if (projectName) {
            const name = input.text.trim(), id = projectName.desktop;
            if (name) {
                closeRequested();
                Desktops.command("rename", id, name);
            }
            return;
        }
        if (all || mode === "passwords" || mode === "projects") {
            takeAny(row, alternate);
            return;
        }
        if (mode === "pick") {
            answered = true;
            if (typedOnly || !row)
                Picker.finish(true, input.text);
            else
                Picker.finish(true, row.value);
            closeRequested();
            return;
        }
        if (mode === "wifi") {
            if (wifiAsk) {
                if (input.text) {
                    Net.join(wifiAsk, input.text);
                    wifiAsk = null;
                    closeRequested();
                }
                return;
            }
            if (!row)
                return;
            if (row.toggle) {
                Networking.wifiEnabled = !Networking.wifiEnabled;
                return;
            }
            if (row.net.connected) {
                Net.leave(row.net);
            } else if (row.net.known || !Net.secured(row.net)) {
                Net.join(row.net, "");
            } else {
                // a new secured network: ask for its password right here
                wifiAsk = row.net;
                input.text = "";
                return;
            }
            closeRequested();
            return;
        }
        if (!row)
            return;
        if (row.timer) {
            Timers.start(row.timer.ms, row.timer.label);
        } else if (mode === "windows" || mode === "summon") {
            focusWindow(row.address, mode === "summon");
            return;
        } else if (row.run) {
            Quickshell.execDetached(["sh", "-c", row.run]);
        } else if (row.app) {
            const u = Object.assign({}, usage);
            u[row.app.id] = (u[row.app.id] ?? 0) + 1;
            usageFile.setText(JSON.stringify(u));
            row.app.execute();
        }
        closeRequested();
    }

    // Let the island release its exclusive keyboard grab before focusing a
    // stack member. Enter the workspace first so its saved focus cannot win.
    Timer {
        id: windowFocus
        property string address
        property int destination
        interval: 50
        onTriggered: {
            const target = Hyprland.toplevels.values.find(t => t.address === address);
            if (!target || root.active || !/^[0-9a-f]+$/i.test(address)) return;
            if (destination > 0) {
                Quickshell.execDetached(["hyprctl", "eval",
                    'require("land.stacks").summon("0x' + address + '", ' + destination + ')']);
                return;
            }
            const selector = "address:0x" + address;
            if (target.workspace?.id > 0 && target.workspace.id !== Hyprland.focusedWorkspace?.id) {
                const ws = target.workspace.id;
                Hyprland.dispatch(Hyprland.usingLua ? "hl.dsp.focus({ workspace = " + ws + " })"
                    : "workspace " + ws);
            }
            Hyprland.dispatch(Hyprland.usingLua ? 'hl.dsp.focus({ window = "' + selector + '" })'
                : "focuswindow " + selector);
        }
    }

    function reset() {
        pointer = null;
        settling.restart();
        answered = false;
        voiceToken = "";
        wifiAsk = null;
        vaultAsk = false;
        armed = null;
        projectName = null;
        projectAsk = mode === "projects" ? Projects.pendingAsk : null;
        Projects.pendingAsk = null;
        if (mode === "projects")
            Projects.refresh();
        if (mode === "all") {
            nested = false;
            Search.refresh();
        } else if (mode === "passwords") {
            Search.readLogins(false);
        }
        query = "";
        input.text = "";
        selected = firstChoice();
        input.forceActiveFocus();
    }
    // in wifi, start on the first network you are NOT on, so a stray Enter
    // switches rather than disconnects
    function firstChoice() {
        if (mode === "wifi" && results.length > 1 && results[0].net?.connected)
            return 1;
        // in projects, on the next open session; Alt+D, Enter goes there
        if (mode === "projects" && !projectAsk && results[0]?.project)
            return Math.max(0, results.findIndex(r => r.live && !r.project.here));
        return 0;
    }
    // keys that only mean something in the plain projects list
    function projectsKey(key) {
        if (mode !== "projects" || projectAsk || projectName)
            return false;
        const row = results[selected];
        if (key === Qt.Key_F2)
            rename(row);
        else if (key === Qt.Key_Delete && !input.text)
            takeAny(row, true);
        else if (key >= Qt.Key_1 && key <= Qt.Key_9 && !input.text && results.some(r => r.keys === String(key - Qt.Key_0)))
            takeAny(results.find(r => r.keys === String(key - Qt.Key_0)), false);
        else
            return false;
        return true;
    }
    function rename(row) {
        if (!row?.live)
            return;
        projectName = row.project;
        input.text = row.project.name;
        input.selectAll();
    }

    onActiveChanged: {
        if (mode === "wifi")
            Net.scan(active);
        if (active) {
            reset();
            mark.play();
        } else {
            nested = false;
            vaultAsk = false;
            input.text = "";
            if (mode === "pick" && !answered)
                // folded away without an answer: tell the script
                Picker.finish(false, "");
        }
    }
    onQueryChanged: {
        armed = null;
        if (all)
            Lookup.prepare(query);
        selected = query ? 0 : firstChoice();
    }
    onSelectedChanged: armed = null

    readonly property int shownRows: Math.min(results.length, visibleRows)
    implicitWidth: Math.min(580, availableWidth)
    readonly property int headingH: 24
    readonly property int listHeight: shownRows * rowH + results.slice(0, shownRows).filter(r => r.heading).length * headingH
    readonly property bool hints: (all || nested || mode === "passwords" || mode === "projects") && shownRows > 0
    implicitHeight: 60 + (shownRows ? listHeight + 16 : 0) + (hints ? 36 : 0)

    // ── the search line ─────────────────────────────────────────────────
    Item {
        id: head
        width: parent.width
        height: 58

        Celestial {
            id: mark
            x: 20
            anchors.verticalCenter: parent.verticalCenter
            width: 24
            height: 24
            stepMs: 55
            Component.onCompleted: rest()
        }

        Text {
            id: promptLabel
            anchors {
                left: mark.right
                leftMargin: 14
                baseline: input.baseline
            }
            visible: root.prompt.length > 0
            text: root.prompt.replace(/[:›>]\s*$/, "").toUpperCase()
            color: Theme.primary
            font.family: Theme.mono
            font.pixelSize: Theme.textXs
            font.letterSpacing: 1.4
        }

        TextInput {
            id: input
            anchors {
                left: promptLabel.visible ? promptLabel.right : mark.right
                leftMargin: 14
                right: talk.visible ? talk.left : parent.right
                rightMargin: talk.visible ? 10 : 22
                verticalCenter: parent.verticalCenter
            }
            color: Theme.ink
            font.family: Theme.sans
            font.pixelSize: 17
            echoMode: root.password ? TextInput.Password : TextInput.Normal
            passwordCharacter: "•"
            selectionColor: Theme.sunk
            selectedTextColor: Theme.ink
            clip: true
            cursorDelegate: Rectangle {
                width: 1.5
                color: Theme.primary
            }
            onTextChanged: root.query = text

            Text {
                anchors.verticalCenter: parent.verticalCenter
                visible: !input.text
                text: root.placeholder
                color: Theme.muted
                font.family: Theme.sans
                font.pixelSize: 17
            }

            Keys.onPressed: event => {
                const ctrl = event.modifiers & Qt.ControlModifier;
                if (event.key === Qt.Key_Escape) {
                    if (root.wifiAsk || root.projectAsk || root.projectName) {
                        root.wifiAsk = root.projectAsk = root.projectName = null;
                        input.text = "";
                        root.selected = root.firstChoice();
                    } else {
                        root.closeRequested();
                    }
                } else if (root.projectsKey(event.key)) {
                    // taken
                } else if (event.key === Qt.Key_Backspace && !input.text && root.projectAsk && !root.nested) {
                    root.projectAsk = null;
                    root.selected = root.firstChoice();
                } else if (event.key === Qt.Key_Backspace && !input.text && root.nested && !root.projectName) {
                    if (root.wifiAsk)
                        root.wifiAsk = null;
                    else
                        root.modeRequested("all");
                } else if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab || (ctrl && (event.key === Qt.Key_N || event.key === Qt.Key_J))) {
                    root.selected = Math.min(root.results.length - 1, root.selected + 1);
                } else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab || (ctrl && (event.key === Qt.Key_P || event.key === Qt.Key_K))) {
                    root.selected = Math.max(0, root.selected - 1);
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    // a held Enter must not confirm what it just asked about
                    if (!event.isAutoRepeat)
                        root.take(root.results[root.selected], event.modifiers & Qt.ShiftModifier, !!ctrl);
                } else {
                    return;
                }
                event.accepted = true;
            }
        }

        Item {
            id: talk
            visible: root.voiceAvailable
            enabled: !root.voiceBusy && !dictate.running
            anchors.right: parent.right
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            width: talkLabel.implicitWidth + 18
            height: 44

            Accessible.role: Accessible.Button
            Accessible.name: talkLabel.text
            Accessible.onPressAction: if (enabled) root.toggleVoice()

            Rectangle {
                anchors.fill: parent
                anchors.topMargin: 7
                anchors.bottomMargin: 7
                radius: 15
                color: gesture.pressed || hover.hovered ? Theme.shade : "transparent"
                border.width: 1
                border.color: Theme.hairline
            }
            Text {
                id: talkLabel
                anchors.centerIn: parent
                text: root.listening ? "Stop listening" : root.voiceBusy ? "Transcribing…" : "Tap to talk"
                color: root.listening ? Theme.leaf : root.voiceBusy ? Theme.sand : Theme.inkDim
                font.family: Theme.mono
                font.pixelSize: Theme.textSm
            }
            HoverHandler { id: hover }
            TapHandler {
                id: gesture
                onTapped: root.toggleVoice()
            }
        }
    }

    Rectangle {
        visible: root.shownRows > 0
        anchors.top: head.bottom
        x: 18
        width: parent.width - 36
        height: 1
        color: Theme.alpha(Theme.hairline, 0.6)
    }

    // ── the list ────────────────────────────────────────────────────────
    ListView {
        id: list
        anchors.top: head.bottom
        anchors.topMargin: 8
        x: 8
        width: parent.width - 16
        height: root.listHeight
        clip: true
        model: root.results
        currentIndex: root.selected
        boundsBehavior: Flickable.StopAtBounds
        highlightFollowsCurrentItem: true
        highlightMoveDuration: Theme.fast
        highlightMoveVelocity: -1
        highlightResizeDuration: 0
        highlight: Item {
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: root.rowH
                radius: 12
                color: Theme.shade
            }
        }

        delegate: Item {
            id: rowItem
            required property var modelData
            required property int index
            width: list.width
            height: root.rowH + heading.height
            readonly property bool current: index === root.selected
            readonly property bool confirming: root.armed !== null && root.armed === root.results[index]

            Text {
                id: heading
                x: 14
                height: text ? root.headingH : 0
                verticalAlignment: Text.AlignVCenter
                text: rowItem.modelData.heading ?? ""
                color: Theme.muted
                font.family: Theme.sans
                font.pixelSize: 12
            }
            Item {
                id: line
                anchors.bottom: parent.bottom
                width: parent.width
                height: root.rowH

                Image {
                    id: icon
                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    width: visible ? 20 : 0
                    height: 20
                    visible: !!rowItem.modelData.icon
                    source: rowItem.modelData.icon ?? ""
                    sourceSize: Qt.size(40, 40)
                    smooth: true
                }
                Text {
                    id: glyphText
                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    width: visible ? 20 : 0
                    visible: !rowItem.modelData.icon && !!rowItem.modelData.glyph
                    text: rowItem.modelData.glyph ?? ""
                    color: rowItem.modelData.tone ?? Theme.inkDim
                    font.family: Theme.icons
                    font.pixelSize: 15
                    horizontalAlignment: Text.AlignHCenter
                }
                Text {
                    id: name
                    anchors {
                        left: icon.visible ? icon.right : glyphText.visible ? glyphText.right : parent.left
                        leftMargin: 14
                        right: sub.left
                        rightMargin: 12
                        verticalCenter: parent.verticalCenter
                    }
                    text: rowItem.confirming ? (root.armedAlternate ? rowItem.modelData.altVerb + " " + rowItem.modelData.label : rowItem.modelData.confirm ?? rowItem.modelData.label) + "?  Press " + (root.armedAlternate ? "Ctrl Enter" : "Enter") + " again" : rowItem.modelData.label
                    color: rowItem.confirming ? Theme.terracotta : rowItem.current ? Theme.ink : Theme.inkDim
                    font.family: root.mode === "pick" ? Theme.mono : Theme.sans
                    font.pixelSize: root.mode === "pick" ? 13 : 14
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    textFormat: Text.PlainText
                }
                Text {
                    id: sub
                    anchors {
                        right: badge.visible ? badge.left : parent.right
                        rightMargin: badge.visible ? 10 : 16
                        verticalCenter: parent.verticalCenter
                    }
                    width: Math.min(implicitWidth, parent.width * 0.42)
                    textFormat: Text.PlainText
                    text: rowItem.modelData.sub ?? ""
                    color: Theme.muted
                    font.family: Theme.sans
                    font.pixelSize: 12
                    elide: Text.ElideRight
                    horizontalAlignment: Text.AlignRight
                }
                KeyBadge {
                    id: badge
                    visible: !!rowItem.modelData.keys
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    text: rowItem.modelData.keys ?? ""
                }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    // on movement, not on entering: rows sliding under a
                    // resting pointer must not take the selection
                    onPositionChanged: mouse => {
                        const at = mapToItem(null, mouse.x, mouse.y), was = root.pointer;
                        root.pointer = at;
                        if (!settling.running && was && (was.x !== at.x || was.y !== at.y))
                            root.selected = rowItem.index;
                    }
                    onClicked: root.take(root.results[rowItem.index], false, false)
                }
            }
        }
    }

    // ── what the keys do to the highlighted row ─────────────────────────
    Item {
        id: foot
        readonly property var row: root.results[root.selected] ?? null
        visible: root.hints
        anchors.top: list.bottom
        anchors.topMargin: 8
        x: 18
        width: parent.width - 36
        height: 36

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.alpha(Theme.hairline, 0.6)
        }
        Row {
            anchors.left: parent.left
            anchors.leftMargin: 4
            anchors.verticalCenter: parent.verticalCenter
            spacing: 18
            Repeater {
                model: [["Enter", foot.row?.verb ?? ""], ["Ctrl Enter", foot.row?.altVerb ?? ""], ["F2", root.mode === "projects" && foot.row?.live ? "Rename" : ""]].filter(h => h[1])
                Row {
                    id: hint
                    required property var modelData
                    spacing: 8
                    KeyBadge {
                        text: hint.modelData[0]
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: hint.modelData[1]
                        color: Theme.inkDim
                        font.family: Theme.sans
                        font.pixelSize: 12
                    }
                }
            }
        }
        Row {
            visible: root.nested
            anchors.right: parent.right
            anchors.rightMargin: 4
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            KeyBadge {
                text: "Backspace"
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "Everything"
                color: Theme.inkDim
                font.family: Theme.sans
                font.pixelSize: 12
            }
        }
    }
}
