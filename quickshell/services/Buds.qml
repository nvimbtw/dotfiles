pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth

// Connected Bluetooth audio (earbuds, headphones) over BlueZ. When more than
// one is connected the first audio device wins; the battery is BlueZ's
// aggregate figure — no invented left/right/case levels.
Singleton {
    id: root

    readonly property var devices: Bluetooth.devices?.values ?? []
    readonly property var device: devices.find(d => d.connected && /^audio-(headset|headphones|card)|^audio/.test(d.icon ?? "")) ?? null

    readonly property bool connected: device !== null
    readonly property string name: device ? (device.name || device.deviceName || "Earbuds") : ""
    readonly property bool hasBattery: device?.batteryAvailable ?? false
    readonly property int battery: hasBattery ? Math.round((device.battery ?? 0) * 100) : -1
    readonly property bool low: hasBattery && battery <= 20
    readonly property string icon: (device?.icon ?? "") === "audio-headphones" ? "󰋋" : "󱡏"
    readonly property string batteryText: hasBattery ? battery + "%" : "—"

    // a brief announcement when a device connects
    // (not for what was already connected when the shell started)
    signal arrived
    property string lastAddress: ""
    property bool settled: false
    Timer {
        interval: 4000
        running: true
        onTriggered: root.settled = true
    }
    onDeviceChanged: {
        const addr = device?.address ?? "";
        if (addr && addr !== lastAddress && settled)
            arrived();
        lastAddress = addr;
    }
}
