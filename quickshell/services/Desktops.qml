pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

Singleton {
    id: root
    FileView {
        id: state
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/marble/desktops.tsv"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
    }
    readonly property var snapshot: {
        const lines = state.text().trim().split("\n");
        const header = lines.shift().split("\t");
        const items = lines.filter(Boolean).map(line => {
            const [id, last, name] = line.split("\t");
            return {id: Number(id), last: Number(last), name};
        });
        return { current: Number(header[0]), items: items.length ? items : [{id:0,last:2,name:"Personal"}] };
    }
    readonly property var items: snapshot.items
    readonly property int current: snapshot.current
    readonly property int index: Math.max(0, items.findIndex(s => s.id === current))
    readonly property string name: items[index].name
    readonly property string islandTitle: items.length === 1 && name === "Personal" ? "" : name
    function owner(id) {
        return id > 0 && id % 10 >= 2 && id % 10 <= 4
            ? items.find(s => s.id === Math.floor(id / 10)) : null;
    }
    function logical(id) { return owner(id) ? id % 10 : id; }
    function resolve(n) { return n >= 2 && n <= 4 ? current * 10 + n : n; }
    function windows(id) {
        return Hyprland.toplevels.values.filter(t => t.workspace?.id === id);
    }
    function glyph(app) {
        return ({
            chromium: "\uf268", "google-chrome": "\uf268", firefox: "\uf269",
            "com.t3tools.t3code": "\uf121", "com.mitchellh.ghostty": "\uf120",
            kitty: "\uf120", imv: "\uf03e", thunar: "\uf07c", spotify: "\uf1bc", obsidian: "\uf249",
            vesktop: "\uf1ff", discord: "\uf1ff", "com.obsproject.studio": "\uf03d"
        })[app.toLowerCase()] ?? "";
    }
    // A session can have no mapped windows. Keep its three slots available
    // without asking Hyprland to keep every background workspace alive.
    readonly property var spaces: {
        const real = Hyprland.workspaces.values;
        const order = [1,2,3,4,5];
        for (let n=6; n<=10; ++n) if (real.some(w => w.id === n)) order.push(n);
        const laptop = real.find(w => w.id === 1)?.monitor;
        return order.map(n => {
            const id = resolve(n);
            const ws = real.find(w => w.id === id);
            return {id, number:n, name:String(n), monitor:ws?.monitor ?? laptop,
                urgent:ws?.urgent ?? false, windows:windows(id)};
        });
    }
    property string notice: ""
    // FileView reloads asynchronously. Keep the notice bound to the latest
    // snapshot rather than capturing the old session at event delivery.
    readonly property string message: ({
        changed: islandTitle ? islandTitle + "   " + (index + 1) + "/" + items.length : "",
        renamed: "Session renamed", deleted: "Empty session removed",
        none: "No previous session", busy: "Return borrowed windows and empty this session first",
        last: "Keep at least one session", invalid: "Choose a name up to 40 characters",
        duplicate: "That session name is in use"
    })[notice] ?? ""
    Timer { id: clear; interval: 1350; onTriggered: root.notice = "" }
    // Newly mapped windows can precede their IPC class metadata.
    Timer { id: refreshApps; interval: 80; onTriggered: Hyprland.refreshToplevels() }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "openwindow") refreshApps.restart();
            if (event.name !== "custom" || !event.data.startsWith("marble-session ")) return;
            state.reload();
            root.notice = event.data.split(" ")[1];
            clear.restart();
        }
    }

    // Only the Lua module writes the state. Let the island drop its keyboard
    // grab before the compositor restores a different workspace's focus.
    function command(action, id, name = "") {
        pending.command = ["hyprctl", "eval", 'require("land.sessions").command("' + action
            + '",' + Number(id) + ',"' + encodeURIComponent(name) + '")'];
        pending.restart();
    }
    Timer {
        id: pending
        property var command
        interval: 50
        onTriggered: Quickshell.execDetached(command)
    }
}
