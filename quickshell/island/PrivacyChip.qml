import QtQuick
import "../services"
import ".."

// Who has the mic, the camera, the screen — named. Shown for a moment when
// something starts, and whenever the pointer rests on the privacy dots.
IslandView {
    id: root
    implicitWidth: Math.max(120, row.implicitWidth + 28)
    implicitHeight: 22

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 14
        Repeater {
            model: [
                { on: Privacy.cam, icon: "󰄀", tone: Theme.leaf, apps: Privacy.camApps },
                { on: Privacy.mic, icon: "󰍬", tone: Theme.terracotta, apps: Privacy.micApps },
                { on: Privacy.screen, icon: "󰹑", tone: Theme.primary, apps: ["Screen"] }
            ].filter(e => e.on)
            Row {
                required property var modelData
                spacing: 6
                anchors.verticalCenter: parent.verticalCenter
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: parent.modelData.icon
                    color: parent.modelData.tone
                    font.family: Theme.icons
                    font.pixelSize: 13
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: parent.modelData.apps.join(", ")
                    color: Theme.ink
                    font.family: Theme.sans
                    font.pixelSize: 12
                }
            }
        }
    }
}
