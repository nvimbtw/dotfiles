pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// dmenu, on the island. `bin/marble-menu` (rofi -dmenu compatible) writes a
// spec and an items file, makes a FIFO, calls `qs ipc call picker open`, and
// blocks reading the FIFO. Whatever happens — a choice, Escape, a click
// away, another menu replacing this one — exactly one answer is written
// back, so a script can never be left hanging.
Singleton {
    id: root

    // { prompt, placeholder, password, items: [{label, value}], fifo }
    property var request: null
    signal opened

    function open(specPath) {
        spec.path = specPath;
        spec.reload();
        let s;
        try {
            s = JSON.parse(spec.text());
        } catch (e) {
            return;
        }
        items.path = s.items;
        items.reload();
        const cols = (s.columns || "").split(",").map(c => parseInt(c) - 1).filter(c => c >= 0);
        const lines = items.text().split("\n");
        if (lines.length && lines[lines.length - 1] === "")
            lines.pop();
        const list = lines.map(l => {
            if (!cols.length)
                return { label: l, value: l };
            const parts = l.split("\t");
            return { label: cols.map(c => parts[c] ?? "").join("  "), value: l };
        });
        if (request)
            finish(false, "");
        request = {
            prompt: s.prompt || "",
            placeholder: s.placeholder || "",
            password: !!s.password,
            items: list,
            fifo: s.fifo
        };
        opened();
    }

    function finish(ok, text) {
        if (!request)
            return;
        const fifo = request.fifo;
        request = null;
        const p = writer.createObject(root, {
            command: ["timeout", "3", "sh", "-c", "printf '%s\\n%s\\n' \"$1\" \"$2\" > \"$3\"", "sh", ok ? "0" : "1", String(text ?? "").replace(/\n/g, " "), fifo]
        });
        p.running = true;
    }

    FileView {
        id: spec
        blockLoading: true
        printErrors: false
    }
    FileView {
        id: items
        blockLoading: true
        printErrors: false
    }

    Component {
        id: writer
        Process {
            onExited: destroy()
        }
    }

    IpcHandler {
        target: "picker"
        function open(specPath: string): void {
            root.open(specPath);
        }
        function state(): string {
            return root.request ? JSON.stringify({ prompt: root.request.prompt, items: root.request.items.length, fifo: root.request.fifo }) : "idle";
        }
        function cancel(): void {
            root.finish(false, "");
        }
    }
}
