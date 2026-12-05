pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

Singleton {
    id: root
    Process {
        running: true
        command: ["python3", Quickshell.shellDir + "/tools/review.py", "watch"]
    }
    readonly property string dockerGlyph: "\ue7b0"  // nf-dev-docker
    property var dockerRows: []
    property var dockerAlert: null
    Process {
        running: true
        command: ["python3", Quickshell.shellDir + "/tools/docker-events.py"]
        stdout: SplitParser {
            onRead: line => {
                const event = JSON.parse(line);
                if (event.rows !== undefined) root.dockerRows = event.rows;
                else {
                    root.dockerAlert = event;
                    dockerExpiry.restart();
                }
            }
        }
    }
    Timer {
        id: dockerExpiry
        interval: 8000
        onTriggered: root.dockerAlert = null
    }
    property var gitQueue: []
    readonly property var git: gitQueue[0] ?? null
    property bool gitVisible: false
    property string output: ""
    property string phase: ""
    property string label: ""
    property bool hdmiVisible: false

    function enqueueGit(line) {
        const event = JSON.parse(line);
        event.time = Date.now();
        const pending = gitQueue.filter(e => event.time - e.time < 30000);
        pending.push(event);
        gitQueue = pending.sort((a, b) => Number(b.failed) - Number(a.failed)).slice(0, 8);
    }
    Process {
        running: true
        command: ["python3", Quickshell.shellDir + "/tools/git-events.py"]
        stdout: SplitParser { onRead: line => root.enqueueGit(line) }
    }
    Process {
        running: true
        command: ["python3", Quickshell.shellDir + "/tools/pr-events.py"]
        stdout: SplitParser { onRead: line => root.enqueueGit(line) }
    }
    Timer {
        interval: 4500
        running: root.gitVisible && !!root.git
        repeat: true
        onTriggered: root.gitQueue = root.gitQueue.slice(1).filter(e => Date.now() - e.time < 30000)
    }
    Timer {
        interval: 1000
        running: !!root.git && !root.gitVisible
        repeat: true
        onTriggered: root.gitQueue = root.gitQueue.filter(e => Date.now() - e.time < 30000)
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "monitoradded" && event.data.startsWith("HDMI-") && !preview.running) {
                root.output = event.data;
                root.label = event.data + " connected";
                root.phase = "arrived";
                if (root.hdmiVisible) expiry.restart();
            } else if (event.name === "monitorremoved" && event.data === root.output) {
                if (preview.running) preview.write("undo\n");
                root.phase = "";
                // Restore the laptop's configured output after external-only use.
                if (root.externalOnly) Quickshell.execDetached(["hyprctl", "reload"]);
                root.externalOnly = false;
            }
        }
    }
    property int secondsLeft: 12
    Timer {
        interval: 1000
        repeat: true
        running: root.phase === "confirm"
        onTriggered: root.secondsLeft = Math.max(0, root.secondsLeft - 1)
    }
    property bool externalOnly: false
    property string selection: ""
    function choose(layout) {
        selection = layout;
        phase = "applying";
        preview.command = ["python3", Quickshell.shellDir + "/tools/display-layout.py", output, layout];
        preview.running = true;
    }
    Timer {
        id: expiry
        interval: 6500
        running: root.hdmiVisible && ["arrived", "result"].includes(root.phase)
        onTriggered: root.phase = ""
    }
    function answer(keep) { preview.write(keep ? "keep\n" : "undo\n"); }
    Process {
        id: preview
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                if (line === "confirm") { root.secondsLeft = 12; root.phase = "confirm"; }
                else {
                    if (line === "kept") root.externalOnly = root.selection === "External only";
                    root.label = line === "kept" ? "Display layout kept" : line === "restored" ? "Display layout restored" : "Display layout unavailable";
                    root.phase = "result";
                }
            }
        }
    }
}
