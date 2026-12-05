import QtQuick
import "../services"
import ".."

// Volume / brightness: icon, a hairline gauge, the figure.
IslandView {
    id: root

    property string kind: ""
    property string shown: "volume"
    onKindChanged: if (kind) shown = kind

    readonly property real value: shown === "brightness" ? Brightness.value : (Audio.muted ? 0 : Audio.volume)
    readonly property string icon: shown === "brightness" ? "󰃠" : Audio.icon
    readonly property string figure: shown === "brightness" ? Brightness.percent + "" : (Audio.muted ? "—" : Audio.percent + "")

    implicitWidth: 236
    implicitHeight: 22

    Text {
        id: glyph
        x: 12
        anchors.verticalCenter: parent.verticalCenter
        text: root.icon
        color: Theme.ink
        font.family: Theme.icons
        font.pixelSize: 13
    }

    Rectangle {
        id: track
        anchors {
            left: glyph.right
            leftMargin: 10
            right: fig.left
            rightMargin: 10
            verticalCenter: parent.verticalCenter
        }
        height: 3
        radius: 2
        color: Theme.shade

        Rectangle {
            height: parent.height
            radius: 2
            width: parent.width * Math.min(1, root.value)
            color: root.shown === "brightness" ? Theme.sand : Theme.ink
            Behavior on width {
                SpringAnimation {
                    spring: 5
                    damping: 0.4
                }
            }
        }
    }

    Text {
        id: fig
        anchors {
            right: parent.right
            rightMargin: 12
            verticalCenter: parent.verticalCenter
        }
        width: 22
        horizontalAlignment: Text.AlignRight
        text: root.figure
        color: Theme.inkDim
        font.family: Theme.mono
        font.pixelSize: Theme.textSm
    }
}
