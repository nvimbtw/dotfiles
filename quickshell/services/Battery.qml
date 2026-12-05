pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Read straight from sysfs: no process per tick, nothing to crash, nothing
// logged. The old eww listener died on a corrupt CSV and froze the bar on
// whatever it read first; this has no state to corrupt.
Singleton {
    id: root

    readonly property string dir: "/sys/class/power_supply/BAT0/"

    property int capacity: 0
    property string status: "Unknown"
    property real watts: 0
    property real hoursLeft: -1

    readonly property bool charging: status === "Charging"
    readonly property bool full: status === "Full" || status === "Not charging"
    readonly property bool low: !charging && capacity <= 20
    readonly property bool critical: !charging && capacity <= 8

    readonly property string icon: {
        if (charging)
            return "󰂄";
        const set = ["󰂎", "󰁺", "󰁻", "󰁼", "󰁽", "󰁾", "󰁿", "󰂀", "󰂁", "󰂂", "󰁹"];
        return set[Math.min(10, Math.floor(capacity / 10))];
    }
    readonly property string timeText: {
        if (hoursLeft < 0 || !isFinite(hoursLeft))
            return "";
        const m = Math.round(hoursLeft * 60);
        return Math.floor(m / 60) + "h " + String(m % 60).padStart(2, "0") + "m";
    }

    function read(view) {
        view.reload();
        return view.text().trim();
    }

    function refresh() {
        capacity = parseInt(read(cap)) || 0;
        status = read(stat) || "Unknown";
        const p = parseInt(read(pow)) || 0;
        const e = parseInt(read(energy)) || 0;
        const ef = parseInt(read(energyFull)) || 0;
        watts = p / 1e6;
        if (p > 0)
            hoursLeft = charging ? (ef - e) / p : e / p;
        else
            hoursLeft = -1;
    }

    FileView { id: cap; path: root.dir + "capacity"; blockLoading: true }
    FileView { id: stat; path: root.dir + "status"; blockLoading: true }
    FileView { id: pow; path: root.dir + "power_now"; blockLoading: true }
    FileView { id: energy; path: root.dir + "energy_now"; blockLoading: true }
    FileView { id: energyFull; path: root.dir + "energy_full"; blockLoading: true }

    // AC plug/unplug shows up within a few seconds; the percentage only
    // moves every few minutes, so a slow tick is plenty.
    Timer {
        interval: 5000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
}
