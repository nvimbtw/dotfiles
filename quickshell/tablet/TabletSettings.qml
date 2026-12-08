import QtQuick
import QtQuick.Layouts
import "../services"
import ".."

ColumnLayout {
    id: settings

    signal closeRequested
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
}
