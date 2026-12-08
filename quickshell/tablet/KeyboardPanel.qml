import QtQuick
import Quickshell
import Quickshell.Wayland
import "../services"
import ".."

PanelWindow {
    id: panel

    property bool tabletScreen: false
    anchors.bottom: true
    implicitWidth: Math.min(screen?.width ?? 920, 920)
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
        anchors.fill: parent
        anchors.margins: 10
        onKey: (value, named, modifiers) => Tablet.desktopKey(value, named, modifiers)
        onHideRequested: Tablet.keyboardOpen = false
    }
}
