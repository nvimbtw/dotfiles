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
    readonly property string voiceStage: Modes.entries["dictation:voxtype"] ?? ""
    readonly property bool listening: voiceStage === "Listening"
    readonly property bool transcribing: ["Transcribing", "Pasting"].includes(voiceStage)
    signal voiceRequested
    signal settingsRequested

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
        y: Math.max(0, Math.min(((rail.screen?.height ?? parent.height) - Theme.barHeight - height) / 2 - 40,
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
            readonly property bool held: hold.pressed || drag.active
            readonly property real pull: Math.min(1, Math.abs(distance) / (threshold * 2))
            property real twinklePhase: 0
            property real shimmer: held ? 0.18 + 0.77 * pull : 0

            Behavior on shimmer {
                NumberAnimation { duration: Theme.base; easing.type: Easing.OutCubic }
            }

            // Integrate the speed so changing direction or easing back to
            // center never restarts the highlights.
            FrameAnimation {
                running: rail.visible && grip.held
                onTriggered: grip.twinklePhase = (grip.twinklePhase
                    + Math.min(frameTime, 0.05) * (0.13 + 2.67 * grip.pull)) % 1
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
            height: 110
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
                height: 88
                radius: 5
                color: drag.active ? Theme.sunk : Theme.raised
                border.width: 1
                border.color: Math.abs(grip.distance) >= grip.threshold ? Theme.primary : Theme.hairline
                opacity: grip.enabled ? 1 : 0.45

                transform: Translate {
                    y: Math.max(-13, Math.min(13, grip.distance * 0.32))
                    Behavior on y {
                        enabled: !drag.active
                        SpringAnimation { spring: Theme.springK; damping: Theme.springDamping }
                    }
                }

                // Offset every other row, with small variations in the ink.
                Repeater {
                    model: 90
                    Rectangle {
                        required property int index
                        readonly property int row: Math.floor(index / 5)
                        x: 4 + (index % 5) * 3 + (row % 2)
                        y: 9 + row * 4
                        width: index % 7 === 0 ? 2 : 1
                        height: 1
                        readonly property real ink: 0.18 + ((index * 7) % 5) * 0.08
                        readonly property real glint: {
                            if (grip.shimmer <= 0)
                                return 0;
                            const phase = grip.twinklePhase + (index * 37 % 89) / 89;
                            return grip.shimmer * Math.pow((1 + Math.cos(phase * 2 * Math.PI)) / 2, 8);
                        }
                        color: Qt.tint(index % 4 === 0 ? Theme.inkDim : Theme.edgeStrong,
                            Theme.alpha(Theme.primary, glint))
                        opacity: ink + (1 - ink) * glint
                    }
                }

                Column {
                    anchors.centerIn: parent
                    spacing: 3
                    Repeater {
                        model: 3
                        Rectangle {
                            width: 9
                            height: 1
                            color: drag.active ? Theme.primary : Theme.muted
                        }
                    }
                }
            }

            HoverHandler { cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor }
            TapHandler {
                id: hold
                gesturePolicy: TapHandler.DragThreshold
            }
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
        }

        HoverHandler { id: hover }
        TapHandler {
            id: tap
            onTapped: button.triggered()
        }
    }
}
