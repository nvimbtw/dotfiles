import QtQuick
import Quickshell
import Quickshell.Wayland
import "../services"
import ".."

// The turn: when the panel rotates, the page you were looking at is held
// still on the glass, then lifted, swung upright and laid down into the new
// layout — a sheet of paper turned on the desk, not a cut.
//
//   capture  a frozen copy of the panel, taken before Hyprland rotates it
//   hold     the copy covers the panel while the transform changes
//   swing    the copy turns from where it physically sat to upright,
//            dipping slightly as it lifts, and fades into the live layout
PanelWindow {
    id: turn

    required property var panel
    screen: panel

    // Hyprland transforms are counter-clockwise (wl_output); QML rotation is
    // clockwise. Flip this if the sheet ever swings against the hand.
    readonly property int spin: 1

    property string phase: ""
    property real fromWidth: width
    property real fromHeight: height
    property real startAngle: 0
    property real progress: 0
    property real lift: 0.08

    visible: phase !== ""
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "marble-turn"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    color: "transparent"

    function angleFor(from, to) {
        const quarter = ((to - from) % 4 + 4) % 4;
        return quarter === 1 ? 90 * spin : quarter === 3 ? -90 * spin : 180;
    }

    function begin(from, to) {
        reset();
        progress = 0;
        backdrop.opacity = 0;
        sheet.opacity = 0;
        startAngle = angleFor(from, to);
        lift = Math.abs(startAngle) === 180 ? 0.12 : 0.08;
        phase = "capture";
        shot.active = true;
        giveUp.restart();
    }

    function captured() {
        if (phase !== "capture")
            return;
        giveUp.stop();
        fromWidth = width;
        fromHeight = height;
        backdrop.opacity = 1;
        sheet.opacity = 1;
        phase = "hold";
        // Let the frozen copy reach the glass before the panel turns.
        settle.restart();
    }

    function finish(from, to, ok) {
        if (phase === "capture") {
            giveUp.stop();
            reset();
            return;
        }
        if (phase !== "hold")
            return;
        if (!ok || from === to) {
            fadeAway.start();
            return;
        }
        startAngle = angleFor(from, to);
        lift = Math.abs(startAngle) === 180 ? 0.12 : 0.08;
        phase = "swing";
        swing.start();
    }

    function reset() {
        swing.stop();
        fadeAway.stop();
        giveUp.stop();
        settle.stop();
        phase = "";
        progress = 0;
        shot.active = false;
    }

    // A capture that never arrives must not hold the rotation back.
    Timer {
        id: giveUp
        interval: 180
        onTriggered: {
            turn.reset();
            Tablet.proceedTurn();
        }
    }

    Timer {
        id: settle
        interval: 20
        onTriggered: Tablet.proceedTurn()
    }

    Connections {
        target: Tablet
        function onLockedChanged() {
            if (Tablet.locked && turn.phase) {
                turn.reset();
                Tablet.proceedTurn();
            }
        }
        function onTurnRequested(from, to) {
            turn.begin(from, to);
        }
        function onTurned(from, to, ok) {
            turn.finish(from, to, ok);
        }
    }

    // The ground under the sheet: hides windows re-tiling in the first
    // frames, then clears to show the new layout before the sheet lands.
    Rectangle {
        id: backdrop
        anchors.fill: parent
        color: Theme.frame
        opacity: 0
    }

    Item {
        id: sheet
        width: turn.fromWidth
        height: turn.fromHeight
        x: (turn.width - width) / 2
        y: (turn.height - height) / 2
        opacity: 0

        // While holding, the panel may already have turned under the copy:
        // keep it where it physically sat until the swing takes over.
        readonly property bool turnedUnder: Math.round(turn.width) !== Math.round(turn.fromWidth)
        readonly property real fit: Math.min(turn.width / turn.fromWidth, turn.height / turn.fromHeight)

        rotation: turn.phase === "swing" ? turn.startAngle * (1 - turn.progress)
                : turn.phase === "hold" && turnedUnder ? turn.startAngle : 0
        scale: turn.phase === "swing"
            ? (1 + (fit - 1) * Math.min(1, turn.progress)) * (1 - turn.lift * Math.sin(Math.PI * Math.min(1, turn.progress)))
            : 1

        Loader {
            id: shot
            anchors.fill: parent
            active: false
            sourceComponent: ScreencopyView {
                captureSource: turn.panel
                live: false
                paintCursor: false
                onHasContentChanged: if (hasContent) turn.captured()
            }
        }

        // the sheet's edge, once it is lifted off the glass
        Rectangle {
            anchors.fill: parent
            color: "transparent"
            border.width: Math.max(1, 1 / Math.max(0.1, sheet.scale))
            border.color: Theme.hairline
            radius: Theme.pageRadius
            opacity: turn.phase === "swing" ? Math.sin(Math.PI * Math.min(1, turn.progress)) : 0
        }
    }

    ParallelAnimation {
        id: swing
        NumberAnimation {
            target: turn
            property: "progress"
            from: 0
            to: 1
            duration: 300
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.3, 1.06, 0.4, 1, 1, 1]
        }
        SequentialAnimation {
            PauseAnimation { duration: 70 }
            NumberAnimation {
                target: backdrop
                property: "opacity"
                to: 0
                duration: 170
                easing.type: Easing.OutCubic
            }
        }
        SequentialAnimation {
            PauseAnimation { duration: 140 }
            NumberAnimation {
                target: sheet
                property: "opacity"
                to: 0
                duration: 160
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.leave
            }
        }
        onFinished: turn.reset()
    }

    ParallelAnimation {
        id: fadeAway
        NumberAnimation { target: sheet; property: "opacity"; to: 0; duration: Theme.slow; easing.type: Easing.OutCubic }
        NumberAnimation { target: backdrop; property: "opacity"; to: 0; duration: Theme.slow; easing.type: Easing.OutCubic }
        onFinished: turn.reset()
    }
}
