import QtQuick
import "../services"
import ".."

// Earbuds just connected: glyph, name and battery, wider, for a few seconds.
IslandView {
    id: root
    implicitWidth: Math.max(180, row.implicitWidth + 32)
    implicitHeight: 22

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 8
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: Buds.icon
            color: Theme.leaf
            font.family: Theme.icons
            font.pixelSize: 13
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: Buds.name
            color: Theme.ink
            font.family: Theme.sans
            font.pixelSize: 12
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            visible: Buds.hasBattery
            text: Buds.batteryText
            color: Buds.low ? Theme.terracotta : Theme.inkDim
            font.family: Theme.mono
            font.pixelSize: Theme.textSm
        }
    }
}
