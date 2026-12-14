import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../services"
import ".."

PanelWindow {
    id: rail

    property bool tabletScreen: false
    property bool contextOpen: false
    readonly property int stripWidth: 52
    signal contextRequested
    signal contextMoved(int delta)
    signal contextEntered
    signal contextBack
    signal contextSelected
    property bool settingsOpen: false
    property bool levelsOpen: false
    readonly property string voiceStage: Modes.entries["dictation:voxtype"] ?? ""
    readonly property bool listening: voiceStage === "Listening"
    readonly property bool transcribing: ["Transcribing", "Pasting"].includes(voiceStage)
    signal voiceRequested
    signal settingsRequested
    signal levelsRequested
    signal lockRequested

    anchors {
        top: true
        bottom: true
        right: true
    }
    implicitWidth: 124
    exclusiveZone: stripWidth
    visible: tabletScreen && Tablet.active && !Tablet.locked
    color: "transparent"
    WlrLayershell.namespace: "marble-tablet-rail"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    mask: Region {
        item: strip
        Region { item: rail.contextOpen ? grip : null }
    }

    Rectangle {
        id: strip
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        width: rail.stripWidth
        color: Theme.frame

        Rectangle {
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: 1
            color: Theme.alpha(Theme.hairline, 0.55)
        }
    }

    Column {
        id: shortcuts
        anchors.right: parent.right
        // Keep the controls under the same finger when the keyboard opens.
        y: Math.max(0, Math.min(((rail.screen?.height ?? parent.height) - Theme.barHeight) / 2 + 125 - height,
                                parent.height - height))
        width: rail.stripWidth
        spacing: 2

        RailButton {
            glyph: "󰄀"
            label: "Take screenshot"
            onTriggered: Quickshell.execDetached([Quickshell.shellDir + "/../hypr/scripts/screenshot.sh", rail.screen.name])
        }
        RailButton {
            glyph: "󰌌"
            label: Tablet.keyboardOpen ? "Hide keyboard" : "Show keyboard"
            selected: Tablet.keyboardOpen
            onTriggered: Tablet.keyboardOpen = !Tablet.keyboardOpen
        }
        RailButton {
            glyph: "󰍬"
            label: rail.listening ? "Stop Voxtype" : rail.transcribing ? "Voxtype is transcribing" : "Start Voxtype"
            selected: rail.listening || rail.transcribing
            accent: rail.listening ? Theme.leaf : Theme.sand
            enabled: !rail.transcribing
            onTriggered: rail.voiceRequested()
        }
        RailButton {
            glyph: "⟳"
            label: Tablet.rotationLocked ? "Unlock rotation" : "Lock rotation"
            selected: Tablet.rotationLocked
            enabled: Tablet.canRotate
            onTriggered: Tablet.rotationLocked = !Tablet.rotationLocked
        }
        RailButton {
            glyph: "󰒓"
            label: "Brightness and volume"
            selected: rail.levelsOpen
            onTriggered: rail.levelsRequested()
        }
        RailButton {
            glyph: "󰌾"
            label: "Lock screen"
            onTriggered: rail.lockRequested()
        }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 14
            height: 1
            color: Theme.hairline
        }
        RailButton {
            glyph: "󰓶"
            label: "Tablet settings"
            selected: rail.settingsOpen
            onTriggered: rail.settingsRequested()
        }
        Item { width: 1; height: 6 }

        WorkspacePad {
            id: grip

            readonly property var monitor: rail.screen ? Hyprland.monitorFor(rail.screen) : null
            readonly property int workspaceId: monitor?.activeWorkspace?.id ?? 0
            readonly property var workspaces: Desktops.spaces.filter(workspace => workspace.monitor?.id === monitor?.id)
            readonly property int workspaceIndex: workspaces.findIndex(workspace => workspace.id === workspaceId)
            x: parent.width - width
            stripWidth: rail.stripWidth
            menuOpen: rail.contextOpen
            hasNext: workspaceIndex >= 0 && workspaceIndex + 1 < workspaces.length
            hasPrevious: workspaceIndex > 0
            opacity: Tablet.searchKeyboard ? 0 : 1
            enabled: !Tablet.searchKeyboard
            Behavior on opacity { NumberAnimation { duration: Theme.fast } }

            onToggleMenu: rail.contextRequested()
            onMove: delta => rail.contextMoved(delta)
            onEnter: rail.contextEntered()
            onBack: rail.contextBack()
            onChoose: rail.contextSelected()
            onStep: direction => {
                if (workspaceIndex < 0)
                    return;
                const target = workspaces[workspaceIndex + direction];
                if (target)
                    Quickshell.execDetached(["hyprctl", "eval",
                        "marble_tablet_workspace_step(" + target.id + ", " + (direction > 0) + ")"]);
            }
        }
    }

    component RailButton: Item {
        id: button

        required property string glyph
        required property string label
        property bool selected: false
        property color accent: Theme.primary
        signal triggered

        width: parent.width
        height: 48

        Accessible.role: Accessible.Button
        Accessible.name: label
        Accessible.onPressAction: if (enabled) triggered()

        Rectangle {
            anchors.fill: parent
            anchors.margins: 4
            radius: Theme.pageRadius
            color: tap.pressed || hover.hovered || button.selected ? Theme.raised : "transparent"
        }
        Text {
            anchors.centerIn: parent
            text: button.glyph
            font.family: Theme.icons
            font.pixelSize: 19
            color: button.selected ? button.accent : Theme.inkDim
            opacity: button.enabled ? 1 : 0.4
        }

        HoverHandler { id: hover }
        TapHandler {
            id: tap
            gesturePolicy: TapHandler.WithinBounds
            onTapped: button.triggered()
        }
    }
}
