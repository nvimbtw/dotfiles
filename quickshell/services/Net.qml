pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Networking

// NetworkManager over D-Bus — replaces a script that ran up to 120 commands
// a minute to learn the same three facts.
Singleton {
    id: root

    readonly property var devices: Networking.devices?.values ?? []
    readonly property var wired: devices.find(d => d.type === DeviceType.Wired && d.connected) ?? null
    readonly property var wifi: devices.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var network: (wifi?.networks?.values ?? []).find(n => n.connected) ?? null

    readonly property bool online: wired !== null || network !== null
    readonly property string name: wired ? "Ethernet" : (network?.name ?? "Offline")
    readonly property real strength: network?.signalStrength ?? 0

    function glyphFor(strength) {
        const s = strength > 1 ? strength / 100 : strength;
        return s > 0.75 ? "󰤨" : s > 0.5 ? "󰤥" : s > 0.25 ? "󰤢" : "󰤟";
    }
    function percent(strength) {
        return Math.round(strength > 1 ? strength : strength * 100);
    }
    function secured(n) {
        return n.security !== undefined && n.security !== WifiSecurityType.Open && n.security !== WifiSecurityType.Owe;
    }

    // ── the switcher's list ─────────────────────────────────────────────
    // one row per SSID (strongest access point wins): connected first, then
    // saved, then by signal
    readonly property var networks: {
        const best = {};
        for (const n of (wifi?.networks?.values ?? [])) {
            if (!n.name)
                continue;
            const cur = best[n.name];
            if (!cur || n.connected || (!cur.connected && n.signalStrength > cur.signalStrength))
                best[n.name] = n;
        }
        return Object.values(best).sort((a, b) => (b.connected - a.connected) || (b.known - a.known) || (b.signalStrength - a.signalStrength));
    }

    // scanning only while the switcher is open
    function scan(on) {
        if (wifi)
            wifi.scannerEnabled = on;
    }

    // ── joining ─────────────────────────────────────────────────────────
    // The island follows a join: "Connecting · name", then "Connected" for a
    // moment, or "Couldn't connect".
    property var pending: null
    property string pendingName: ""
    function join(n, psk) {
        pending = n;
        pendingName = n.name;
        Modes.set("ipc.net", "Connecting · " + n.name);
        if (psk)
            n.connectWithPsk(psk);
        else
            n.connect();
        giveUp.restart();
    }
    function leave(n) {
        n.disconnect();
    }
    function finish(ok) {
        giveUp.stop();
        Modes.set("ipc.net", ok ? "Connected · " + pendingName : "Couldn't connect · " + pendingName);
        settle.restart();
        pending = null;
    }
    Connections {
        target: root.pending
        function onConnectedChanged() {
            if (root.pending?.connected)
                root.finish(true);
        }
        function onStateChanged() {
            if (root.pending && !root.pending.stateChanging && root.pending.state === ConnectionState.Disconnected && !giveUp.fresh)
                root.finish(false);
        }
    }
    Timer {
        id: giveUp
        // NetworkManager can sit in "connecting" a long time on a bad
        // password; call it after 25 s. The first second is ignored — the
        // state passes through Disconnected while the attempt is set up.
        property bool fresh: true
        interval: 25000
        onRunningChanged: if (running) {
            fresh = true;
            freshTimer.restart();
        }
        onTriggered: if (root.pending) root.finish(false)
    }
    Timer {
        id: freshTimer
        interval: 1200
        onTriggered: giveUp.fresh = false
    }
    Timer {
        id: settle
        interval: 2200
        onTriggered: Modes.clear("ipc.net")
    }

    readonly property string icon: {
        if (wired)
            return "󰈀";
        if (!network)
            return Networking.wifiEnabled ? "󰤮" : "󰤭";
        const s = strength > 1 ? strength / 100 : strength;
        if (s > 0.75)
            return "󰤨";
        if (s > 0.5)
            return "󰤥";
        if (s > 0.25)
            return "󰤢";
        return "󰤟";
    }
}
