pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

Singleton {
    id: tablet

    property string preference: "auto"
    readonly property bool active: preference === "tablet" || (preference === "auto" && posture.text().trim() === "on")
    property bool keyboardOpen: false
    property bool searchKeyboard: false

    function openSearchKeyboard() {
        searchKeyboard = true;
        keyboardOpen = true;
    }
    property bool rotationLocked: false
    property bool locked: false
    property bool ready: false
    property bool presented: false
    onPresentedChanged: {
        if (presented)
            displayed();
        else
            clearMessage.stop();
    }
    property string message: ""
    property int destination: 0

    function announce(label, workspace = 0) {
        clearMessage.stop();
        destination = workspace;
        if (message === label && presented)
            displayed();
        message = label;
    }

    function displayed() {
        clearMessage.restart();
    }

    function changeMode(mode) {
        if (["auto", "tablet", "laptop"].includes(mode))
            preference = mode;
    }

    function desktopKey(value, named, modifiers, slovenian) {
        const flags = modifiers.map(modifier => modifier[0]).join("");
        keyQueue = [...keyQueue, [slovenian ? "si" : "us", named ? "name" : "char",
            named ? value : String(value.codePointAt(0)), flags]];
        nextKey();
    }

    property var keyQueue: []
    function nextKey() {
        if (typing.running || !keyQueue.length || !keyboardOpen || locked)
            return;
        const args = keyQueue[0];
        keyQueue = keyQueue.slice(1);
        typing.command = [Quickshell.shellDir + "/bin/tablet-key", ...args];
        typing.running = true;
    }

    onKeyboardOpenChanged: {
        if (!keyboardOpen) {
            keyQueue = [];
            searchKeyboard = false;
        }
    }
    onLockedChanged: if (locked) keyboardOpen = false
    onActiveChanged: {
        if (!active)
            keyboardOpen = false;
        if (ready)
            announce(active ? "Tablet mode" : "Laptop mode");
        applyOrientation();
    }

    FileView {
        id: posture
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/marble-tablet-" + Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
    }

    Component.onCompleted: {
        // Load the fold state before announcing any changes.
        void posture.text();
        ready = true;
    }

    Timer {
        id: clearMessage
        interval: tablet.destination > 0 ? 4200 : 2100
        onTriggered: tablet.message = ""
    }

    Process {
        id: typing
        onExited: (code, status) => {
            if (code !== 0 || status !== 0) {
                tablet.keyboardOpen = false;
                tablet.announce("On-screen keyboard unavailable");
            } else {
                Qt.callLater(tablet.nextKey);
            }
        }
    }

    property int orientation: -1
    property bool rotated: false
    property bool canRotate: true
    readonly property int wantedTransform: !active ? 0 : rotationLocked ? -1 : orientation
    readonly property string rotationScript: Qt.resolvedUrl("../tools/tablet-rotation.py").toString().replace("file://", "")
    onRotationLockedChanged: applyOrientation()

    function applyOrientation() {
        if (!ready || rotate.running || Activity.phase)
            return;
        if (!active && !rotated)
            return;
        if (active && orientation < 0 && !rotated)
            return;
        if (wantedTransform < 0 && !rotated)
            return;
        rotate.command = ["python3", "-B", rotationScript, String(wantedTransform)];
        rotate.running = true;
    }

    Process {
        running: tablet.active
        command: ["python3", "-B", tablet.rotationScript, "watch"]
        stdout: SplitParser {
            onRead: line => {
                tablet.orientation = Number(line);
                tablet.canRotate = tablet.orientation >= 0;
                tablet.applyOrientation();
            }
        }
    }

    Process {
        id: rotate
        stdout: StdioCollector {
            onStreamFinished: {
                const state = text.trim();
                if (state === "mirror" || state === "0")
                    tablet.rotated = false;
                else if (["1", "2", "3"].includes(state))
                    tablet.rotated = true;
            }
        }
        onExited: if (Number(command[3]) !== tablet.wantedTransform)
            Qt.callLater(tablet.applyOrientation)

    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (["monitoradded", "monitorremoved", "configreloaded"].includes(event.name))
                Qt.callLater(tablet.applyOrientation);
        }
    }
    Connections {
        target: Activity
        function onPhaseChanged() {
            if (!Activity.phase)
                tablet.applyOrientation();
        }
    }

    IpcHandler {
        target: "tablet"
        function sync(): void { posture.reload(); }
        function mode(value: string): void { tablet.changeMode(value); }
        function status(): string {
            return JSON.stringify({ mode: tablet.preference, active: tablet.active, folded: posture.text().trim() === "on",
                                    keyboard: tablet.keyboardOpen, rotationLocked: tablet.rotationLocked });
        }
    }
}
