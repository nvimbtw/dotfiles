import QtQuick
import "../services"
import ".."

Rectangle {
    id: row
    required property var client
    required property var overview
    property bool movable: true
    property bool selected: false
    readonly property string app: client?.lastIpcObject?.class ?? ""
    height: 32
    radius: Theme.pageRadius
    color: area.containsMouse || closeArea.containsMouse || selected ? Theme.shade : "transparent"
    Text {
        x: 8; anchors.verticalCenter: parent.verticalCenter
        width: 18; horizontalAlignment: Text.AlignHCenter
        text: Desktops.glyph(row.app) || "\uf2d0"
        color: row.selected ? Theme.primary : Theme.inkDim
        font.family: Theme.icons; font.pixelSize: 13
    }
    Text {
        x: 35; anchors.verticalCenter: parent.verticalCenter
        width: parent.width - 68
        text: row.client?.title || row.app
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: row.selected || area.containsMouse ? Theme.ink : Theme.inkDim
        font.family: Theme.sans; font.pixelSize: 13
    }
    WindowAction {
        id: area
        client: row.client
        overview: row.overview
        movable: row.movable
    }
    MouseArea {
        id: closeArea
        anchors.right: parent.right
        width: 30; height: parent.height
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        Text {
            anchors.centerIn: parent
            visible: (area.containsMouse || closeArea.containsMouse) && !row.overview.dragging
            text: "×"; color: closeArea.containsMouse ? Theme.terracotta : Theme.muted
            font.pixelSize: 18
        }
        onClicked: row.overview.closeWindow(row.client)
    }
}
