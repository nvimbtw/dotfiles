import QtQuick
import Quickshell
import Quickshell.Widgets
import "../services"
import ".."

// A screenshot, just taken: the island opens around the picture itself.
// Click to open it; it tucks itself away after a few seconds.
IslandView {
    id: root
    property var shot: Notifs.shot
    property string path: ""
    onShotChanged: if (shot) path = shot.path

    implicitWidth: 300
    implicitHeight: 214

    ClippingRectangle {
        id: pic
        x: 10
        y: 10
        width: parent.width - 20
        height: Math.round(width * 10 / 16)
        radius: 12
        color: Theme.raised
        Image {
            anchors.fill: parent
            source: root.path ? "file://" + root.path : ""
            sourceSize: Qt.size(560, 350)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: false
        }
    }
    Row {
        anchors {
            left: pic.left
            leftMargin: 4
            top: pic.bottom
            topMargin: 9
        }
        spacing: 8
        Text {
            text: "󰄀"
            color: Theme.leaf
            font.family: Theme.icons
            font.pixelSize: 12
        }
        Text {
            text: "Saved · copied"
            color: Theme.inkDim
            font.family: Theme.sans
            font.pixelSize: 12
        }
    }
    Text {
        anchors {
            right: pic.right
            rightMargin: 4
            top: pic.bottom
            topMargin: 9
        }
        text: root.path.split("/").pop()
        color: Theme.muted
        font.family: Theme.mono
        font.pixelSize: Theme.textXs
        elide: Text.ElideLeft
        width: 140
        horizontalAlignment: Text.AlignRight
    }

    TapHandler {
        onTapped: {
            Quickshell.execDetached(["xdg-open", root.path]);
            Notifs.clearShot();
        }
    }
}
