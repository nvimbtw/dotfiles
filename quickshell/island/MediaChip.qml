import QtQuick
import Quickshell.Widgets
import "../services"
import "../components"
import ".."

// Playing: the cover as a disc (or the earbuds' glyph while they are in) ·
// the mark · bars keeping time. Click for the player.
Chip {
    id: root

    leading: Item {
        implicitWidth: 16
        implicitHeight: 16
        Text {
            visible: Buds.connected
            anchors.centerIn: parent
            text: Buds.icon
            color: Buds.low ? Theme.terracotta : Theme.ink
            font.family: Theme.icons
            font.pixelSize: 13
        }
        ClippingRectangle {
            visible: !Buds.connected
            anchors.fill: parent
            radius: 8
            color: Theme.shade
            Image {
                anchors.fill: parent
                source: Media.art
                sourceSize: Qt.size(48, 48)
                fillMode: Image.PreserveAspectCrop
                visible: status === Image.Ready
                asynchronous: true
            }
            Text {
                anchors.centerIn: parent
                visible: !Media.art
                text: "󰎈"
                color: Theme.inkDim
                font.family: Theme.icons
                font.pixelSize: 9
            }
        }
    }
    trailing: Bars {
        playing: root.active && Media.playing
    }
}
