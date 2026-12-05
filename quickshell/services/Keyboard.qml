pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// The main keyboard's active layout, from Hyprland's `activelayout` events
// (plus one `hyprctl devices` read at start). English is the quiet default;
// anything else is worth a word on the island.
Singleton {
    id: root

    property string layout: "English (US)"
    readonly property bool english: layout.startsWith("English")
    readonly property string short: {
        if (layout.startsWith("Sloven"))
            return "SL";
        return layout.slice(0, 2).toUpperCase();
    }

    function next() {
        Hyprland.dispatch("switchxkblayout main next");
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name !== "activelayout")
                return;
            // "keyboard-name,Layout Name" — the name itself may contain commas
            const i = event.data.indexOf(",");
            if (i >= 0)
                root.layout = event.data.slice(i + 1);
        }
    }

    Process {
        running: true
        command: ["hyprctl", "devices", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const kb = JSON.parse(text).keyboards.find(k => k.main);
                    if (kb)
                        root.layout = kb.active_keymap;
                } catch (e) {}
            }
        }
    }
}
