pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.Pipewire

// Who is listening, watching, or looking at the screen — the island's
// privacy dots. All three are event-driven:
//
//   mic     PipeWire: any Stream/Input/Audio node is an app recording
//           (Discord, a tab in Chromium, OBS, voxtype…), named by its
//           application.name.
//   camera  PipeWire Stream/Input/Video nodes, plus /dev/video* itself —
//           Chromium and Electron often open the V4L2 device directly, so
//           an inotify watch on open/close triggers a scan of who holds it.
//   screen  Hyprland's `screencast` event (any portal screen capture:
//           Discord go-live, Meet, OBS's screen source).
Singleton {
    id: root

    readonly property var nodes: Pipewire.nodes?.values ?? []

    function appOf(n) {
        const p = n.properties ?? {};
        return p["application.name"] || p["application.process.binary"] || n.description || n.name || "app";
    }
    function pretty(name) {
        const map = { "WEBRTC VoiceEngine": "Browser call", "Chromium input": "Chromium", "chromium": "Chromium", "vesktop": "Discord", "Vesktop": "Discord", "obs": "OBS", "voxtype": "Dictation", "speedofsound": "Dictation", "SpeedOfSound": "Dictation" };
        return map[name] ?? name;
    }

    // apps currently recording audio
    readonly property var micApps: {
        const out = [];
        for (const n of nodes) {
            if (!n.isStream)
                continue;
            const mc = (n.properties ?? {})["media.class"] ?? "";
            if (mc === "Stream/Input/Audio") {
                const a = pretty(appOf(n));
                if (out.indexOf(a) < 0)
                    out.push(a);
            }
        }
        return out;
    }

    // apps using the camera through PipeWire
    readonly property var camStreams: {
        const out = [];
        for (const n of nodes) {
            const mc = (n.properties ?? {})["media.class"] ?? "";
            if (n.isStream && mc === "Stream/Input/Video") {
                const a = pretty(appOf(n));
                // screen capture shows up as a video input too; the
                // screencast event covers that, so skip the portal's streams
                if (!/xdg-desktop-portal|xdph|hyprland/i.test(a) && out.indexOf(a) < 0)
                    out.push(a);
            }
        }
        return out;
    }

    // apps holding a /dev/video* device directly
    property var camHolders: []
    readonly property var camApps: {
        const out = camStreams.slice();
        for (const a of camHolders)
            if (out.indexOf(a) < 0)
                out.push(a);
        return out;
    }

    property bool screenShared: false

    readonly property bool mic: micApps.length > 0
    readonly property bool cam: camApps.length > 0
    readonly property bool screen: screenShared
    readonly property bool any: mic || cam || screen

    // a short announcement whenever something new starts listening/watching
    // — not for what was already on when the shell started, and not for
    // dictation (its own chip already says "Listening")
    signal started(string what)
    property bool _mic: false
    property bool _cam: false
    property bool settled: false
    Timer {
        interval: 4000
        running: true
        onTriggered: root.settled = true
    }
    readonly property bool micOthers: micApps.some(a => !/^(Dictation|voxtype|speed.?of.?sound|SpeedOfSound|pw-cat)$/i.test(a))
    onMicOthersChanged: {
        if (micOthers && !_mic && settled)
            started("mic");
        _mic = micOthers;
    }
    onCamChanged: {
        if (cam && !_cam && settled)
            started("cam");
        _cam = cam;
    }
    onScreenChanged: if (screen && settled) started("screen")

    // properties (media.class, application.name) need the node bound
    PwObjectTracker {
        objects: root.nodes.filter(n => n.isStream)
    }

    // ── camera devices ──────────────────────────────────────────────────
    function scanCam() {
        if (!camScan.running)
            camScan.running = true;
    }
    Process {
        id: camScan
        // every process with a /dev/video* fd open, minus PipeWire itself
        command: ["sh", "-c", "for p in /proc/[0-9]*; do ls -l \"$p/fd\" 2>/dev/null | grep -q ' /dev/video' && cat \"$p/comm\"; done 2>/dev/null | grep -vxE 'pipewire|wireplumber' | sort -u"]
        stdout: StdioCollector {
            onStreamFinished: root.camHolders = text.split("\n").filter(s => s).map(s => root.pretty(s))
        }
    }
    Process {
        running: true
        command: ["sh", "-c", "ls /dev/video* >/dev/null 2>&1 || exit 0; exec inotifywait -mq -e open,close_write,close_nowrite --format x /dev/video*"]
        stdout: SplitParser {
            onRead: debounce.restart()
        }
    }
    Timer {
        id: debounce
        interval: 400
        onTriggered: root.scanCam()
    }
    Component.onCompleted: scanCam()

    // ── screen ──────────────────────────────────────────────────────────
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "screencast")
                root.screenShared = event.data.split(",")[0] === "1";
        }
    }
}
