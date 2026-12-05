import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import "../services"
import "../components"
import ".."

// A screenshot, just taken: the island opens around the picture itself.
// Click to open it; it tucks itself away after a few seconds.
IslandView {
    id: root
    property var shot: Notifs.shot
    property string path: ""
    onShotChanged: if (shot) path = shot.path

    readonly property bool hovered: hover.hovered
    HoverHandler { id: hover }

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
        TapHandler {
            onTapped: {
                Quickshell.execDetached(["xdg-open", root.path]);
                Notifs.clearShot();
            }
        }
        Image {
            anchors.fill: parent
            source: root.path ? "file://" + root.path.split("/").map(encodeURIComponent).join("/") : ""
            sourceSize: Qt.size(560, 350)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: false
        }
    }
    RowLayout {
        anchors.left: pic.left
        anchors.right: pic.right
        anchors.top: pic.bottom
        anchors.bottom: parent.bottom
        anchors.leftMargin: 4
        anchors.rightMargin: 4
        spacing: 7

        Text {
            Layout.alignment: Qt.AlignVCenter
            text: "󰄀"
            color: Theme.leaf
            font.family: Theme.icons
            font.pixelSize: 12
        }
        Text {
            Layout.alignment: Qt.AlignBaseline
            text: "Saved · copied"
            color: Theme.inkDim
            font.family: Theme.sans
            font.pixelSize: 12
        }
        Text {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignBaseline
            text: root.path.split("/").pop()
            textFormat: Text.PlainText
            color: Theme.muted
            font.family: Theme.mono
            font.pixelSize: Theme.textXs
            elide: Text.ElideLeft
            horizontalAlignment: Text.AlignRight
        }
        TextButton {
            Layout.alignment: Qt.AlignBaseline
            text: "Edit"
            tone: Theme.leaf
            onClicked: {
                Quickshell.execDetached([Quickshell.shellDir + "/bin/edit-screenshot", root.path]);
                Notifs.clearShot();
            }
        }
    }
}
