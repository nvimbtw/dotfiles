import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import ".."
import "../services"

// Keep the folio on touch screens. On desktop the first five workspaces stay in
// fixed positions, with numbered workspaces appended as they appear.
Item {
    id: root

    property bool touchMode: false
    property bool expanded: false
    signal tapped

    Accessible.role: touchMode ? Accessible.Button : Accessible.StaticText
    Accessible.name: "Workspaces"
    Accessible.onPressAction: if (touchMode) tapped()

    readonly property var spaces: Desktops.spaces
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

    // Lua knows which way the page should slide (hypr/land/motion.lua).
    function visit(id, step) {
        Quickshell.execDetached(["hyprctl", "eval",
            'require("land.motion").go(' + id + (step ? ", " + step : "") + ")"]);
    }

    // The marker under the active workspace travels with the page: its leading
    // edge gets there first and the trailing edge catches up.
    // By number: a new session's workspace is active before its list is here.
    readonly property int activeIndex: {
        const n = activeId > 10 ? activeId % 10 : activeId;
        return spaces.findIndex(w => w.number === n);
    }
    property bool forward: true
    property bool settled: false
    property real markLeft: 0
    property real markRight: 21
    function mark() {
        if (activeIndex < 0) return;
        const left = activeIndex * 24;
        forward = left >= markLeft;
        markLeft = left;
        markRight = left + 21;
    }
    onActiveIndexChanged: mark()
    Component.onCompleted: {
        mark();
        settled = true;
    }
    Behavior on markLeft {
        enabled: root.settled
        NumberAnimation { duration: root.forward ? Theme.slow : Theme.base; easing.type: Easing.OutCubic }
    }
    Behavior on markRight {
        enabled: root.settled
        NumberAnimation { duration: root.forward ? Theme.base : Theme.slow; easing.type: Easing.OutCubic }
    }

    // II, III and IV belong to the session, so another session rolls them the
    // way the page went: up from below, or down from above.
    signal rolled(int way)
    property int floor: Desktops.index
    readonly property int session: Desktops.current
    onSessionChanged: {
        rolled(Desktops.index >= floor ? 1 : -1);
        floor = Desktops.index;
    }

    implicitWidth: touchMode ? Math.max(48, row.implicitWidth + 12) : homes.implicitWidth
    implicitHeight: touchMode ? Theme.barHeight : 22

    Rectangle {
        visible: !root.touchMode
        opacity: root.activeIndex < 0 ? 0 : 1
        x: homes.x + root.markLeft
        y: homes.y
        width: root.markRight - root.markLeft
        // Even around the icon; taller only when there are dots below it.
        height: (root.spaces[root.activeIndex]?.windows.length ?? 0) > 1 ? 22 : 19
        radius: 7
        Behavior on height { NumberAnimation { duration: Theme.base; easing.type: Easing.OutCubic } }
        color: Qt.alpha(Theme.primary, 0.13)
        Behavior on opacity { NumberAnimation { duration: Theme.fast } }
    }

    Row {
        id: homes
        visible: !root.touchMode
        anchors.centerIn: parent
        spacing: 3
        Repeater {
            // By count, so a slot survives a change of its windows and can animate.
            model: root.spaces.length
            Item {
                id: slot
                required property int index
                readonly property var space: root.spaces[index] ?? ({id: 0, number: 0, urgent: false, windows: []})
                readonly property int number: space.number
                readonly property bool current: root.activeIndex === index
                readonly property int count: space.windows.length
                readonly property bool free: number >= 2 && number <= 4
                readonly property string app: free && count
                    ? (space.windows[0]?.lastIpcObject?.class ?? "") : ""
                readonly property string glyph: ({
                    1: "\uf121", 5: "\uf025"
                })[number] ?? Desktops.glyph(app)
                property color ink: space.urgent ? Theme.terracotta : current ? Theme.primary : Theme.inkDim
                Behavior on ink { ColorAnimation { duration: Theme.base } }
                readonly property string appIcon: {
                    if (!app || glyph) return "";
                    const name = DesktopEntries.heuristicLookup(app)?.icon || app;
                    return Quickshell.iconPath(name, true) || Quickshell.iconPath(app.toLowerCase(), true) || "";
                }
                width: 21
                height: 22
                transform: Translate { id: lift }
                Connections {
                    target: root
                    function onRolled(way) {
                        if (!slot.free || root.touchMode) return;
                        rollY.from = 9 * way;
                        roll.restart();
                    }
                }
                ParallelAnimation {
                    id: roll
                    NumberAnimation { id: rollY; target: lift; property: "y"; to: 0; duration: Theme.slow; easing.type: Easing.OutCubic }
                    NumberAnimation { target: slot; property: "opacity"; from: 0; to: 1; duration: Theme.base }
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 1
                    visible: !slot.appIcon
                    text: slot.glyph || (slot.free ? (slot.count ? "\uf2d0" : root.roman(slot.number)) : slot.number)
                    font.family: slot.free && !slot.count ? Theme.serif : slot.number <= 5 ? Theme.icons : Theme.mono
                    font.italic: slot.free && !slot.count
                    font.pixelSize: slot.free && !slot.count ? 12 : 13
                    color: slot.ink
                    opacity: slot.current || slot.count ? 1 : 0.45
                }
                Image {
                    visible: !!slot.appIcon
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 2
                    width: 15
                    height: 15
                    source: slot.appIcon
                    sourceSize: Qt.size(32, 32)
                    fillMode: Image.PreserveAspectFit
                    layer.enabled: visible
                    layer.effect: MultiEffect {
                        saturation: -1
                        colorization: 1
                        colorizationColor: slot.ink
                    }
                }
                Rectangle {
                    visible: !!slot.appIcon && slot.space.urgent
                    width: 5; height: 5; radius: 3
                    anchors.right: parent.right
                    color: Theme.terracotta
                }
                Row {
                    // The wider code glyph and app images sit on the half-pixel.
                    readonly property real center: slot.glyph === "\uf121" || slot.appIcon
                        ? slot.width / 2 : Math.floor(slot.width / 2)
                    x: center - width / 2
                    y: 18
                    spacing: 2
                    Repeater {
                        model: Math.min(4, Math.max(0, slot.count - 1))
                        Rectangle {
                            width: 2; height: 2; radius: 1
                            color: slot.current ? Theme.primary : Theme.muted
                        }
                    }
                }
                TapHandler {
                    enabled: !root.touchMode
                    onTapped: root.visit(slot.space.id)
                }
            }
        }
    }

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
    baselineOffset: row.y + textBaseline

    Row {
        id: row
        visible: root.touchMode
        anchors.centerIn: parent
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

    Rectangle {
        visible: root.expanded
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: row.width
        height: 1
        color: Theme.primary
    }

    TapHandler {
        enabled: root.touchMode
        onTapped: root.tapped()
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        onWheel: wheel => {
            const direction = wheel.angleDelta.y > 0 ? -1 : 1;
            const target = root.spaces[(root.position - 1 + direction + root.total) % root.total];
            if (target) root.visit(target.id, direction);
        }
    }
}
