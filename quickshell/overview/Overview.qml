import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../services"
import ".."

PanelWindow {
    id: panel
    property bool opened: false
    signal manageSessions
    anchors { left: true; right: true; top: true; bottom: true }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "marble-overview"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    color: Theme.frame
    visible: opened && !Tablet.locked
    onOpenedChanged: if (opened) Hyprland.refreshToplevels()
    function run(action) {
        opened = false;
        delayed.action = action;
        delayed.restart();
    }
    Timer {
        id: delayed
        property string action
        interval: 55
        onTriggered: {
            if (Tablet.locked) return;
            if (action === "manage") panel.manageSessions();
            else Quickshell.execDetached(["hyprctl","eval",action]);
        }
    }
    Loader {
        anchors.fill: parent
        active: panel.visible
        sourceComponent: OverviewPage {
            onDismiss: panel.opened = false
            onLaunch: action => panel.run(action)
        }
    }
}
