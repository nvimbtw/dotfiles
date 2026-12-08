import QtQuick
import Quickshell
import Quickshell.Wayland
import ".."

PanelWindow {
    id: menu

    property bool right: false
    default property alias content: frame.data

    anchors {
        top: !menu.right
        left: !menu.right
        right: menu.right
    }
    margins {
        top: menu.right ? 0 : 4
        left: menu.right ? 0 : Theme.gutter
        right: menu.right ? Theme.gutter : 0
    }

    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "marble-tablet-menu"
    color: "transparent"

    Rectangle {
        anchors.fill: parent
        color: Theme.page
        border.width: 1
        border.color: Theme.hairline
        radius: Theme.pageRadius

        Item {
            id: frame
            anchors.fill: parent
            anchors.margins: Theme.gutter
        }
    }
}
