import QtQuick
import Quickshell
import Quickshell.Wayland
import "../services"
import ".."

PanelWindow {
    id: panel

    property bool tabletScreen: false
    property int railWidth: 0
    anchors {
        left: true
        right: true
        bottom: true
    }
    // Fill the strip below the rail, while keeping the keys aligned with apps.
    margins.right: -railWidth
    implicitHeight: keys.implicitHeight + 20
    exclusiveZone: implicitHeight
    visible: tabletScreen && Tablet.active && Tablet.keyboardOpen && !Tablet.locked
    color: Theme.frame
    WlrLayershell.namespace: "marble-keyboard"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Rectangle {
        anchors.fill: parent
        color: "transparent"
        border.width: 1
        border.color: Theme.hairline
        radius: Theme.pageRadius
    }

    TouchKeyboard {
        id: keys
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.horizontalCenterOffset: -panel.railWidth / 2
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.topMargin: 10
        anchors.bottomMargin: 10
        width: Math.min(parent.width - panel.railWidth, 920) - 20
        onKey: (value, named, modifiers) => Tablet.desktopKey(value, named, modifiers, keys.slovenian)
        onHideRequested: Tablet.keyboardOpen = false
    }
}
