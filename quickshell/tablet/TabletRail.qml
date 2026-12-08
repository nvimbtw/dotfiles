import QtQuick
import Quickshell
import Quickshell.Wayland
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
        anchors.horizontalCenter: parent.horizontalCenter
        // Keep the controls under the same finger when the keyboard opens.
        y: Math.max(0, Math.min(((rail.screen?.height ?? parent.height) - Theme.barHeight - height) / 2,
                                parent.height - height))
        width: parent.width
        spacing: 4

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
