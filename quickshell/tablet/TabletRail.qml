import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../services"
import ".."

PanelWindow {
    id: rail

    property bool tabletScreen: false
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
    implicitWidth: 44
    exclusiveZone: implicitWidth
    visible: tabletScreen && Tablet.active && !Tablet.locked
    color: Theme.frame
    WlrLayershell.namespace: "marble-tablet-rail"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    Rectangle {
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: 1
        color: Theme.alpha(Theme.hairline, 0.55)
    }

    Column {
        id: shortcuts
        anchors.horizontalCenter: parent.horizontalCenter
        // Keep the controls under the same finger when the keyboard opens.
        y: Math.max(0, Math.min(((rail.screen?.height ?? parent.height) - Theme.barHeight) / 2 + 125 - height,
                                parent.height - height))
        width: parent.width
        spacing: 4

        RailButton {
            glyph: "󰄀"
            label: "Take screenshot"
            onTriggered: Quickshell.execDetached(["hyprshot", "-m", "output", "-m", rail.screen.name,
                "-o", Quickshell.env("HOME") + "/Pictures/Screenshots"])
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
            label: "Hold to lock screen"
            holdToTrigger: true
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

        Item {
            id: grip

            readonly property var monitor: rail.screen ? Hyprland.monitorFor(rail.screen) : null
            readonly property int workspaceId: monitor?.activeWorkspace?.id ?? 0
            readonly property var workspaces: Hyprland.workspaces.values
                .filter(workspace => workspace.id > 0 && workspace.monitor?.id === monitor?.id)
                .sort((a, b) => a.id - b.id)
            readonly property int workspaceIndex: workspaces.findIndex(workspace => workspace.id === workspaceId)
            readonly property int threshold: 32
            property real distance: 0
            property point spot: Qt.point(width / 2, height / 2)
            property real illumination: drag.active || contact.active ? 1 : hover.hovered ? 0.55 : 0

            Binding {
                target: grip
                property: "spot"
                when: drag.active || contact.active || hover.hovered
                value: drag.active ? drag.centroid.position : contact.active ? contact.point.position : hover.point.position
                restoreMode: Binding.RestoreNone
            }

            Behavior on illumination {
                NumberAnimation { duration: Theme.base; easing.type: Easing.OutCubic }
            }

            function step(direction) {
                if (workspaceIndex < 0)
                    return;
                const target = workspaces[workspaceIndex + direction];
                if (target)
                    Quickshell.execDetached(["hyprctl", "eval",
                        "marble_tablet_workspace_step(" + target.id + ", " + (direction > 0) + ")"]);
            }

            width: parent.width
            height: 126
            enabled: workspaces.length > 1

            Accessible.role: Accessible.Slider
            Accessible.name: "Switch workspaces"
            Accessible.description: "Drag up for the next workspace or down for the previous workspace"
            Accessible.onIncreaseAction: if (enabled) step(1)
            Accessible.onDecreaseAction: if (enabled) step(-1)

            Rectangle {
                id: thumb
                anchors.centerIn: parent
                width: 23
                height: 104
                radius: 5
                color: Theme.raised
                border.width: 1
                border.color: Theme.hairline
                opacity: grip.enabled ? 1 : 0.45

                // Offset every other row, with small variations in the ink.
                Repeater {
                    model: 110
                    Rectangle {
                        required property int index
                        readonly property int row: Math.floor(index / 5)
                        x: 4 + (index % 5) * 3 + (row % 2)
                        y: 9 + row * 4
                        width: index % 7 === 0 ? 2 : 1
                        height: 1
                        readonly property real ink: 0.18 + ((index * 7) % 5) * 0.08
                        readonly property real glint: {
                            if (grip.illumination <= 0)
                                return 0;
                            const dx = thumb.x + x + width / 2 - grip.spot.x;
                            const dy = thumb.y + y + height / 2 - grip.spot.y;
                            const falloff = Math.max(0, 1 - Math.hypot(dx, dy) / 30);
                            return grip.illumination * falloff * falloff;
                        }
                        color: Qt.tint(index % 4 === 0 ? Theme.inkDim : Theme.edgeStrong,
                            Theme.alpha(Theme.primary, glint))
                        opacity: ink + (1 - ink) * glint
                    }
                }
            }

            HoverHandler {
                id: hover
                cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            }
            PointHandler { id: contact }
            DragHandler {
                id: drag
                target: null
                xAxis.enabled: false
                dragThreshold: 7

                onActiveTranslationChanged: if (active) grip.distance = activeTranslation.y
                onGrabChanged: (transition, point) => {
                    if (transition === PointerDevice.UngrabExclusive) {
                        const distance = grip.distance;
                        grip.distance = 0;
                        if (Math.abs(distance) >= grip.threshold)
                            grip.step(distance < 0 ? 1 : -1);
                    } else if (transition === PointerDevice.CancelGrabExclusive) {
                        grip.distance = 0;
                    }
                }
            }
        }
    }

    component RailButton: Item {
        id: button

        required property string glyph
        required property string label
        property bool selected: false
        property bool holdToTrigger: false
        property color accent: Theme.primary
        signal triggered

        width: parent.width
        height: 44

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
            font.pixelSize: 17
            color: button.selected ? button.accent : Theme.inkDim
            opacity: button.enabled ? 1 : 0.4
        }

        HoverHandler { id: hover }
        TapHandler {
            id: tap
            longPressThreshold: 0.7
            onTapped: if (!button.holdToTrigger) button.triggered()
            onLongPressed: if (button.holdToTrigger) button.triggered()
        }
    }
}
