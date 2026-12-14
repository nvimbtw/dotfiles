pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

Singleton {
    id: tablet

    property string preference: "auto"
    property string switchState: ""
    readonly property bool switchAvailable: switchState === "on" || switchState === "off"
    readonly property bool reportedFold: switchAvailable ? switchState === "on" : posture.text().trim() === "on"
    property bool folded: false
    readonly property bool active: preference === "tablet" || (preference === "auto" && folded)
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
        if (!active) {
            keyboardOpen = false;
            orientation = -1;
        }
        if (ready)
            announce(active ? "Tablet mode" : "Laptop mode");
        applyOrientation();
    }

    // Keep Hyprland's last event as a fallback until the kernel switch
    // exists. Once it does, stale or out-of-order shell commands can't win.
    FileView {
        id: posture
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/marble-tablet-" + Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
    }

    Process {
        id: hinge
        command: ["python3", "-B", Quickshell.shellDir + "/tools/tablet-posture.py"]
        running: true
        stdout: SplitParser {
            onRead: line => {
                tablet.switchState = line;
                if (!tablet.ready)
                    tablet.initialize();
            }
        }
        onExited: {
            tablet.switchState = "fallback";
            restartHinge.restart();
        }
    }
    Timer {
        id: restartHinge
        interval: 3000
        onTriggered: hinge.running = true
    }
    Timer {
        id: startup
        interval: 600
        running: true
        onTriggered: tablet.initialize()
    }
    function initialize() {
        startup.stop();
        folded = reportedFold;
        ready = true;
        // A shell restart can inherit a rotated panel even in laptop mode.
        probe.running = true;
    }
    onReportedFoldChanged: if (ready) settleFold.restart()
    Timer {
        id: settleFold
        interval: 100
        onTriggered: {
            if (tablet.folded === tablet.reportedFold)
                return;
            tablet.folded = tablet.reportedFold;
            // A manual override lasts until the next real hinge change.
            tablet.preference = "auto";
        }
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
    // The panel's current Hyprland transform, as last applied here.
    property int transform: 0
    property bool canRotate: true
    readonly property int wantedTransform: !active ? 0 : rotationLocked ? -1 : orientation
    readonly property string rotationScript: Qt.resolvedUrl("../tools/tablet-rotation.py").toString().replace("file://", "")
    onRotationLockedChanged: if (!rotationLocked) applyOrientation()

    // A turn the shell animates (tablet/Turn.qml): it asks for a frozen copy
    // of the panel first, and the rotation runs once that copy is on screen.
    signal turnRequested(int from, int to)
    signal turned(int from, int to, bool ok)
    property bool turning: false
    property int turnFrom: 0
    property int turnTo: 0

    function applyOrientation() {
        if (!ready || rotate.running || probe.running || turning || Activity.phase)
            return;
        if (!active && !rotated)
            return;
        if (active && orientation < 0 && !rotated)
            return;
        if (wantedTransform < 0 && !rotated)
            return;
        if (wantedTransform < 0 || locked) {
            runRotation(wantedTransform);
            return;
        }
        // Read where the panel really is, then animate only a real change.
        probe.running = true;
    }

    function startTurn(from) {
        const to = wantedTransform;
        if (from === undefined || Activity.phase)
            return;
        if (!active && !rotated && from === 0)
            return;
        if (to < 0 || from === to || locked) {
            runRotation(to);
            return;
        }
        transform = from;
        turning = true;
        turnFrom = from;
        turnTo = to;
        turnGuard.restart();
        turnRequested(from, to);
    }

    Process {
        id: probe
        command: ["hyprctl", "-j", "monitors", "all"]
        stdout: StdioCollector {
            onStreamFinished: {
                let from;
                try {
                    from = JSON.parse(text).find(monitor => monitor.name === "eDP-1" && !monitor.disabled)?.transform;
                } catch (error) {}
                tablet.startTurn(from);
            }
        }
    }

    function proceedTurn() {
        if (!turning || rotate.running)
            return;
        turnGuard.stop();
        if (turnTo !== wantedTransform || Activity.phase) {
            turning = false;
            turned(turnFrom, turnFrom, false);
            Qt.callLater(applyOrientation);
            return;
        }
        runRotation(turnTo);
    }

    function runRotation(value) {
        rotate.command = ["python3", "-B", rotationScript, String(value)];
        rotate.running = true;
    }

    // Never let a missing or slow overlay hold the rotation back.
    Timer {
        id: turnGuard
        interval: 240
        onTriggered: tablet.proceedTurn()
    }

    Process {
        id: sensor
        running: tablet.active && !retrySensor.running
        command: ["python3", "-B", tablet.rotationScript, "watch"]
        onExited: if (tablet.active) retrySensor.restart()
        stdout: SplitParser {
            onRead: line => {
                if (!tablet.active)
                    return;
                tablet.orientation = Number(line);
                tablet.canRotate = tablet.orientation >= 0;
                tablet.applyOrientation();
            }
        }
    }
    Timer {
        id: retrySensor
        interval: 2000
    }

    Process {
        id: rotate
        stdout: StdioCollector {
            onStreamFinished: {
                const state = text.trim();
                const ok = ["mirror", "0", "1", "2", "3"].includes(state);
                if (ok) {
                    tablet.transform = state === "mirror" ? 0 : Number(state);
                    tablet.rotated = tablet.transform !== 0;
                }
                if (tablet.turning) {
                    tablet.turning = false;
                    tablet.turned(tablet.turnFrom, tablet.transform, ok);
                }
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
        // Pretend the accelerometer reported this orientation (0-3); tablet mode only.
        function orient(value: int): void {
            tablet.orientation = value;
            tablet.applyOrientation();
        }
        function status(): string {
            return JSON.stringify({ mode: tablet.preference, active: tablet.active, folded: tablet.folded,
                                    source: tablet.switchAvailable ? "intel-hid" : "hyprland",
                                    orientation: tablet.orientation, transform: tablet.transform, turning: tablet.turning,
                                    keyboard: tablet.keyboardOpen, rotationLocked: tablet.rotationLocked });
        }
    }
}
