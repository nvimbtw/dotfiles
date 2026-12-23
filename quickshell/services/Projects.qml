pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import ".."
import "fuzzy.js" as Fuzzy

// Projects are desktop sessions: a name, usually a folder in ~/Programming,
// its tmux session, and the windows it had. bin/marble-project does the work
// and remembers it; this is its face in the finder and on the island.
Singleton {
    id: root

    readonly property string tool: Quickshell.shellDir + "/bin/marble-project"
    property var items: []

    // Remembers open windows, keeps the terminal on the right tmux session and
    // closes unused ones. Only one runs; after a restart, try again shortly.
    Process {
        id: watcher
        command: [root.tool, "watch"]
        running: true
        onExited: again.restart()
    }
    Timer {
        id: again
        interval: 5000
        onTriggered: watcher.running = true
    }

    function refresh() {
        if (!lister.running)
            lister.running = true;
    }
    Component.onCompleted: refresh()
    Process {
        id: lister
        command: [root.tool, "list"]
        stdout: StdioCollector { id: listText }
        onExited: code => {
            if (code !== 0)
                return;
            try {
                root.items = JSON.parse(listText.text);
                Search.build();
            } catch (e) {}
            const p = root.items.find(p => root.undecided.includes(p.key) || root.undecided.includes(p.tmux));
            root.undecided = [];
            if (p) {
                root.pendingAsk = p;
                root.askRequested();
            }
        }
    }

    // ── doing things ────────────────────────────────────────────────────
    // Off the finder's keyboard grab first, so focus lands where it should.
    function run(...args) {
        queue.push([tool].concat(args));
        start.restart();
    }
    property var queue: []
    Timer {
        id: start
        interval: 60
        onTriggered: {
            for (const command of root.queue)
                worker.createObject(root, { command }).running = true;
            root.queue = [];
        }
    }
    Component {
        id: worker
        Process {
            stdout: SplitParser { onRead: line => Search.say("project", line, line.startsWith("Reopening") ? 12000 : 4000) }
            stderr: StdioCollector { id: trouble }
            onExited: code => {
                if (code === 3)
                    root.undecided = [command[2]];
                else if (code !== 0)
                    Search.say("project", trouble.text.trim().split("\n").pop() || "Something went wrong", 6000);
                root.refresh();
                destroy();
            }
        }
    }
    function open(key, how) {
        const p = items.find(p => p.key === key);
        // Already here with its windows: only a switch, so make it instant.
        if (p && p.desktop >= 0 && !how)
            Desktops.command("switch", p.desktop);
        else
            run(...["open", key, how].filter(Boolean));
    }

    // ── a tmux session that has no desktop session yet ──────────────────
    // tmux announces it (~/.tmux.conf), the island asks, Alt+D says yes.
    property var offered: null
    property var pendingAsk: null   // the finder opens on its question
    property var undecided: []
    signal askRequested
    function offer(name, label) {
        offered = { name, label };
        offerEnds.restart();
    }
    function accept() {
        const name = offered?.name;
        offered = null;
        if (name)
            run("adopt", name);
    }
    Timer {
        id: offerEnds
        interval: 12000
        onTriggered: root.offered = null
    }

    // ── rows, shaped like the ones in Search.qml ────────────────────────
    function count(n) {
        return n + (n === 1 ? " window" : " windows");
    }
    function ago(seconds) {
        const midnight = new Date().setHours(0, 0, 0, 0), days = Math.ceil((midnight - seconds * 1000) / 86400000);
        return days <= 0 ? "today" : days === 1 ? "yesterday" : days + " days ago";
    }
    function windows(p) {
        return p.desktop < 0 ? 0 : [2, 3, 4].reduce((n, slot) => n + Desktops.windows(p.desktop * 10 + slot).length, 0);
    }
    function asks(p) {
        return p.ask && !windows(p);
    }
    function row(p) {
        const live = p.desktop >= 0, open = windows(p);
        const r = {
            id: "project:" + p.key, label: p.name, glyph: p.path ? "󰉋" : "󰍹", tone: live ? Theme.primary : Theme.inkDim,
            sub: live ? (p.here ? "here" : "open") + "  ·  " + (open ? count(open) : p.saved ? count(p.saved) + " saved" : "empty")
                : p.saved ? count(p.saved) + "  ·  " + ago(p.savedAt) : p.group || (p.path ? p.where : "session"),
            project: p, live, verb: live ? "Switch" : "Open", go: () => open_(p), bias: live ? 2 : 0,
            altVerb: live ? "Close" : p.path ? "" : "Forget", altDanger: true, alt: () => run(live ? "close" : "forget", p.key)
        };
        if (asks(p))
            r.mode = "projects";   // asks what to do with the saved windows
        return Search.make(r, p.group, p.path.split("/").pop(), p.tmux, "session project desktop");
    }
    function open_(p) {
        root.open(p.key, "");
    }
    // This session is empty but was not always.
    function reopenRow() {
        const p = items.find(p => p.here);
        if (!p || !p.saved || windows(p))
            return null;
        return Search.make({ id: "", label: "Reopen " + p.name, sub: count(p.saved) + "  ·  " + p.apps.join(", "), glyph: "󰦛", tone: Theme.primary,
            project: p, live: true, quiet: true, verb: "Reopen", go: () => root.open(p.key, "--restore"),
            altVerb: "Close", altDanger: true, alt: () => run("close", p.key) });
    }
    function newRow(name) {
        return { id: "", label: "New session “" + name + "”", sub: "", glyph: "󰐕", tone: Theme.primary, quiet: true, verb: "Create",
            go: () => run("open", name, "--fresh") };
    }
    // "Start new, or reopen the previous state?"
    function askRows(p) {
        return [
            { id: "", label: "Reopen " + count(p.saved), sub: p.apps.join(", ") + "  ·  " + ago(p.savedAt), glyph: "󰦛", tone: Theme.primary,
                quiet: true, verb: "Reopen", go: () => root.open(p.key, "--restore") },
            { id: "", label: "Start new", sub: "", glyph: "󰐕", tone: Theme.primary, quiet: true, verb: "Start",
                go: () => root.open(p.key, "--fresh") }
        ];
    }

    // projects mode, Alt+D
    function find(query) {
        const q = Fuzzy.fold(query).trim();
        const rows = items.map(row);
        if (q) {
            const terms = q.split(/\s+/);
            const found = rows.map(r => ({ r, s: Fuzzy.match(r.fields, terms) + r.bias + (r.project.saved ? 1 : 0) }))
                .filter(x => x.s > x.r.bias + 1).sort((a, b) => b.s - a.s || b.r.project.opened - a.r.project.opened || (a.r.label < b.r.label ? -1 : 1))
                .map(x => x.r);
            if (!rows.some(r => Fuzzy.fold(r.label) === q))
                found.push(newRow(query.trim().slice(0, 40)));
            return found;
        }
        const order = Desktops.items.map(s => s.id);
        const recent = (a, b) => b.project.opened - a.project.opened || (a.label.toLowerCase() < b.label.toLowerCase() ? -1 : 1);
        const open = rows.filter(r => r.live).sort((a, b) => order.indexOf(a.project.desktop) - order.indexOf(b.project.desktop));
        open.forEach((r, i) => i < 9 && (r.keys = String(i + 1)));
        const closed = rows.filter(r => !r.live).sort(recent), known = closed.filter(r => r.project.opened);
        const again = reopenRow();
        const groups = [["Open", (again ? [again] : []).concat(open)], ["Earlier", known]];
        for (const name of ["College", "Personal"])
            groups.push([name, closed.filter(r => !r.project.opened && r.project.group === name)]);
        const out = [];
        for (const [heading, list] of groups)
            list.forEach((r, i) => {
                if (r.sub === heading)
                    r.sub = "";
                out.push(i ? r : Object.assign(r, { heading }));
            });
        return out;
    }
}
