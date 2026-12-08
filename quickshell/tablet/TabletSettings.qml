import QtQuick
import QtQuick.Layouts
import "../services"
import ".."

ColumnLayout {
    id: settings

    signal closeRequested
    signal lockRequested
    spacing: 8

    Text {
        text: "Tablet mode"
        color: Theme.ink
        font.family: Theme.serif
        font.pixelSize: 24
    }
    RowLayout {
        Layout.fillWidth: true
        Repeater {
            model: [["Auto", "auto"], ["Tablet", "tablet"], ["Laptop", "laptop"]]
            TabletButton {
                required property var modelData
                label: modelData[0]
                Layout.fillWidth: true
                selected: Tablet.preference === modelData[1]
                onTapped: {
                    Tablet.changeMode(modelData[1]);
                    settings.closeRequested();
                }
            }
        }
    }
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        color: Theme.hairline
    }
    RowLayout {
        Layout.fillWidth: true
        TabletButton {
            label: Tablet.rotationLocked ? "Rotation locked" : "Auto-rotate"
            selected: Tablet.rotationLocked
            Layout.fillWidth: true
            enabled: Tablet.active && Tablet.canRotate
            onTapped: Tablet.rotationLocked = !Tablet.rotationLocked
        }
        TabletButton {
            label: "Lock screen"
            Layout.fillWidth: true
            onTapped: {
                settings.closeRequested();
                settings.lockRequested();
            }
        }
    }
}
