import QtQuick
import ".."

// Base for everything the island can hold. Inactive views wait at zero
// opacity, slightly shrunk; an arriving view waits for the shape to get a
// head start, then fades up and settles to full size.
Item {
    id: view

    property bool active: false

    anchors.horizontalCenter: parent.horizontalCenter
    y: 0
    width: implicitWidth
    height: implicitHeight

    opacity: active ? 1 : 0
    scale: active ? 1 : 0.94
    visible: opacity > 0.01
    enabled: active
    transformOrigin: Item.Top

    Behavior on opacity {
        SequentialAnimation {
            PauseAnimation {
                duration: view.active ? 70 : 0
            }
            NumberAnimation {
                duration: view.active ? Theme.base : Theme.fast * 0.7
                easing.type: view.active ? Easing.OutCubic : Easing.InCubic
            }
        }
    }
    Behavior on scale {
        NumberAnimation {
            duration: Theme.slow
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.arrive
        }
    }
}
