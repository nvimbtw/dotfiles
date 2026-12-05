import QtQuick
import Quickshell
import Quickshell.Hyprland
import ".."

// The folio, as before: "II · V" — which page you are on, of how many —
// in Fraunces italic. The current numeral carries the primary; the count
// recedes. When the page changes the numeral slides sideways with the
// workspace: the old one leaves the way you moved, the new one follows.
Item {
    id: root

    readonly property var spaces: Hyprland.workspaces.values.filter(w => w.id > 0).sort((a, b) => a.id - b.id)
    readonly property int activeId: Hyprland.focusedWorkspace?.id ?? 1
    readonly property int position: Math.max(1, spaces.findIndex(w => w.id === activeId) + 1)
    readonly property int total: Math.max(1, spaces.length)

    function roman(n) {
        const r = [["X", 10], ["IX", 9], ["V", 5], ["IV", 4], ["I", 1]];
        let s = "";
        for (const [k, v] of r) {
            while (n >= v) {
                s += k;
                n -= v;
            }
        }
        return s;
    }

    implicitWidth: row.implicitWidth
    implicitHeight: 22

    // page turn
    property int shown: position
    property int dir: 1
    onPositionChanged: {
        dir = position > shown ? 1 : -1;
        outgoing.text = roman(shown);
        shown = position;
        turn.restart();
    }

    // the numeral's baseline, shared by the dot and the count — and exported,
    // so the bar can set the date on the same line
    readonly property real textBaseline: cell.y + current.baselineOffset
    baselineOffset: textBaseline

    Row {
        id: row
        spacing: 7

        Item {
            id: cell
            width: Math.max(current.implicitWidth, 8)
            height: 22
            clip: true
            Behavior on width {
                NumberAnimation {
                    duration: Theme.base
                    easing.type: Easing.OutCubic
                }
            }

            Text {
                id: outgoing
                anchors.horizontalCenter: parent.horizontalCenter
                y: 0
                opacity: 0
                color: Theme.primary
                font.family: Theme.serif
                font.italic: true
                font.pixelSize: 15
            }
            Text {
                id: current
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.roman(root.shown)
                color: Theme.primary
                font.family: Theme.serif
                font.italic: true
                font.pixelSize: 15
            }

            ParallelAnimation {
                id: turn
                NumberAnimation { target: outgoing; property: "anchors.horizontalCenterOffset"; from: 0; to: -12 * root.dir; duration: Theme.fast; easing.type: Easing.InCubic }
                NumberAnimation { target: outgoing; property: "opacity"; from: 1; to: 0; duration: Theme.fast; easing.type: Easing.InCubic }
                NumberAnimation { target: current; property: "anchors.horizontalCenterOffset"; from: 12 * root.dir; to: 0; duration: Theme.base; easing.type: Easing.OutCubic }
                NumberAnimation { target: current; property: "opacity"; from: 0; to: 1; duration: Theme.fast; easing.type: Easing.OutCubic }
            }
        }

        Text {
            y: root.textBaseline - baselineOffset
            text: "·"
            color: Theme.muted
            font.family: Theme.mono
            font.pixelSize: 13
        }

        Text {
            y: root.textBaseline - baselineOffset
            text: root.roman(root.total)
            color: Theme.muted
            font.family: Theme.serif
            font.italic: true
            font.pixelSize: 13
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        onWheel: wheel => Hyprland.dispatch(wheel.angleDelta.y > 0 ? "workspace e-1" : "workspace e+1")
    }
}
