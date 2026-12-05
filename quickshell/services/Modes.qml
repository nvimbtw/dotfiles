pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Named modes the island can wear: tmux prefix, Alt+S size mode, dictation,
// recording… Kept wire-compatible with the eww era: any program writes
// "<label>\t<flags>" to $XDG_RUNTIME_DIR/eww-mark/<source[:instance]> and
// deletes it to clear. (eww/scripts/mark.sh, hypr/land/floating.lua, tmux,
// voxtype and the speed-of-sound bridge all already do.)
Singleton {
    id: root

    readonly property string dir: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/eww-mark"

    // source -> label
    property var entries: ({})

    // First match wins — the old resolver's order.
    readonly property var priority: ["size", "rofi", "launcher", "net", "tmux", "dictation", "mic", "rec", "job", "dnd"]

    readonly property var current: {
        const keys = Object.keys(entries);
        if (!keys.length)
            return null;
        const rank = k => {
            const i = priority.indexOf(k.replace(/^ipc\./, "").split(":")[0]);
            return i < 0 ? priority.length : i;
        };
        keys.sort((a, b) => rank(a) - rank(b));
        const k = keys[0];
        return { source: k.replace(/^ipc\./, "").split(":")[0], key: k, label: entries[k] };
    }

    function set(source, label) {
        const e = Object.assign({}, entries);
        e[source] = label;
        entries = e;
    }
    function clear(source) {
        if (!(source in entries))
            return;
        const e = Object.assign({}, entries);
        delete e[source];
        entries = e;
    }

    // A full rescan on every change: a handful of tiny files, and it can
    // never drift out of step with the directory the way a delta could.
    property bool _again: false
    function rescan() {
        if (scan.running)
            _again = true;
        else
            scan.running = true;
    }

    Process {
        id: scan
        running: true
        command: ["sh", "-c", "mkdir -p \"$1\"; cd \"$1\" && for f in *; do [ -f \"$f\" ] && printf '%s\\t%s\\n' \"$f\" \"$(head -c 200 \"$f\" | cut -f1)\"; done; true", "sh", root.dir]
        stdout: StdioCollector {
            onStreamFinished: {
                const e = {};
                for (const line of text.split("\n")) {
                    const [k, label] = line.split("\t");
                    if (k)
                        e[k] = label ?? "";
                }
                // modes set over IPC have no file; keep them
                for (const k in root.entries)
                    if (k.startsWith("ipc."))
                        e[k] = root.entries[k];
                root.entries = e;
            }
        }
        onExited: {
            if (root._again) {
                root._again = false;
                running = true;
            }
        }
    }

    Process {
        running: true
        command: ["sh", "-c", "mkdir -p \"$1\" && exec inotifywait -mq -e close_write,moved_to,delete,moved_from --format %f \"$1\"", "sh", root.dir]
        stdout: SplitParser {
            onRead: name => {
                if (name && !name.startsWith("."))
                    root.rescan();
            }
        }
    }

    IpcHandler {
        target: "modes"
        function set(source: string, label: string): void {
            root.set("ipc." + source, label);
        }
        function clear(source: string): void {
            root.clear("ipc." + source);
        }
    }
}
