import QtQuick
import QtQuick.Layouts
import "../services"
import ".."

// Earbuds just connected: glyph, name and battery, wider, for a few seconds.
IslandView {
    id: root
    implicitWidth: Math.max(180, row.implicitWidth + 32)
    implicitHeight: 22

    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 8
        Text {
            Layout.alignment: Qt.AlignVCenter
            text: Buds.icon
            color: Theme.leaf
            font.family: Theme.icons
            font.pixelSize: 13
        }
        Text {
            Layout.alignment: Qt.AlignBaseline
            text: Buds.name
            color: Theme.ink
            font.family: Theme.sans
            font.pixelSize: 12
        }
        Text {
            Layout.alignment: Qt.AlignBaseline
            visible: Buds.hasBattery
            text: Buds.batteryText
            color: Buds.low ? Theme.terracotta : Theme.inkDim
            font.family: Theme.mono
            font.pixelSize: Theme.textSm
        }
    }
}
