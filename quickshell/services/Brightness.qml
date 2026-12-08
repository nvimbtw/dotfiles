pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Backlight. The keys call `qs ipc call brightness up|down`, so the level is
// read only when it changes (sysfs backlight emits no inotify events).
Singleton {
    id: root

    readonly property string dir: "/sys/class/backlight/intel_backlight/"
    property int level: 0
    property int max: 1
    readonly property real value: max > 0 ? level / max : 0
    readonly property int percent: Math.round(value * 100)

    signal changed

    function refresh(announce) {
        cur.reload();
        mx.reload();
        level = parseInt(cur.text()) || 0;
        max = parseInt(mx.text()) || 1;
        if (announce)
            changed();
    }

    function step(delta) {
        proc.command = ["brightnessctl", "-q", "set", delta];
        proc.running = true;
    }

    function set(percent) {
        step(percent + "%");
    }

    FileView { id: cur; path: root.dir + "brightness"; blockLoading: true }
    FileView { id: mx; path: root.dir + "max_brightness"; blockLoading: true }

    Process {
        id: proc
        onExited: root.refresh(true)
    }

    Component.onCompleted: refresh(false)

    IpcHandler {
        target: "brightness"
        function up(): void {
            root.step("+5%");
        }
        function down(): void {
            root.step("5%-");
        }
        function set(percent: int): void {
            root.set(percent);
        }
    }
}
