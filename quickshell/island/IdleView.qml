import QtQuick
import "../components"
import "../services"
import ".."

// At rest: the mark — a paper star that unfolds one point at a time,
// every time the island comes back to rest.
IslandView {
    id: root
    implicitWidth: title.text.length ? title.width + 52 : 46
    implicitHeight: 22

    Celestial {
        id: mark
        x: title.text.length ? 10 : (root.width - width) / 2
        anchors.verticalCenter: parent.verticalCenter
        width: 19
        height: 19
        stepMs: 60
        Component.onCompleted: rest()
    }

    Text {
        id: title
        visible: text.length > 0
        text: Desktops.islandTitle
        textFormat: Text.PlainText
        anchors.left: mark.right
        anchors.leftMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(implicitWidth, 210)
        elide: Text.ElideRight
        maximumLineCount: 1
        font.family: Theme.serif
        font.italic: true
        font.pixelSize: 14
        color: Theme.ink
    }

    onActiveChanged: if (active) mark.play()
}
