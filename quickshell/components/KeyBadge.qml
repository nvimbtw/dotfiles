import QtQuick
import ".."

// A shortcut, drawn as a key.
Rectangle {
    property alias text: label.text

    implicitWidth: label.implicitWidth + 14
    implicitHeight: 21
    radius: 6
    color: Theme.alpha(Theme.primary, 0.1)

    Text {
        id: label
        anchors.centerIn: parent
        font.family: Theme.mono
        font.pixelSize: 11
        color: Theme.primary
    }
}
