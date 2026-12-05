import QtQuick
import "../components"
import ".."

// The compact island.
//
// With the mark: leading wing · mark · trailing wing. Both wings always get
// the SAME width — the wider of the two contents, plus air — and each item
// is centred in its wing (or pinned to the left end with `leadToEdge`), so
// the mark sits dead centre between whatever is either side of it.
//
// Without the mark (the island is split and the bubble is out): nothing to
// balance, so the two items simply sit in a row with one gap between them
// and the pill closes up around them.
IslandView {
    id: chip

    property Component leading: null
    property Component trailing: null
    property bool showMark: true
    property bool leadToEdge: false
    property real minWing: 22

    // measured from what the loaders actually hold
    readonly property real leadW: lead.item ? Math.max(lead.item.implicitWidth, lead.item.width) : 0
    readonly property real trailW: trail.item ? Math.max(trail.item.implicitWidth, trail.item.width) : 0
    readonly property real wing: Math.max(minWing, leadW, trailW) + 12
    readonly property real gap: 12
    readonly property real pad: 10

    implicitWidth: showMark ? wing * 2 + 30 + 12 : pad + leadW + gap + trailW + pad + 2
    implicitHeight: 22

    Behavior on implicitWidth {
        NumberAnimation {
            duration: Theme.base
            easing.type: Easing.OutCubic
        }
    }

    onActiveChanged: if (active && showMark) mark.play()
    onShowMarkChanged: if (active && showMark) mark.play()

    // leading: centred in the left wing, pinned to the end, or (split) at
    // the start of the row
    Loader {
        id: lead
        anchors.verticalCenter: parent.verticalCenter
        x: !chip.showMark ? chip.pad : chip.leadToEdge ? 10 : 6 + (chip.wing - chip.leadW) / 2
        sourceComponent: chip.leading
        Behavior on x {
            NumberAnimation {
                duration: Theme.base
                easing.type: Easing.OutCubic
            }
        }
    }

    Flora {
        id: mark
        opacity: chip.showMark ? 1 : 0
        visible: opacity > 0.01
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.fast
            }
        }
        name: "blossom"
        anchors.centerIn: parent
        width: 19
        height: 19
        stepMs: 60
        Component.onCompleted: rest()
    }

    // trailing: centred in the right wing, or (split) right after the gap
    Loader {
        id: trail
        anchors.verticalCenter: parent.verticalCenter
        x: !chip.showMark ? chip.pad + chip.leadW + chip.gap : chip.width - 6 - chip.wing + (chip.wing - chip.trailW) / 2
        sourceComponent: chip.trailing
        Behavior on x {
            NumberAnimation {
                duration: Theme.base
                easing.type: Easing.OutCubic
            }
        }
    }
}
