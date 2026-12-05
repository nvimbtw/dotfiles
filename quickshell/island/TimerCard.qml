import QtQuick
import QtQuick.Layouts
import "../services"
import "../components"
import ".."

// The timer, grown — and the same card when it rings. Running: the label,
// the time left set large in Fraunces, a hairline of progress, and three
// quiet controls. Rung: the blossom opens, "Time" in the serif, and the
// choice of stopping or another minute.
IslandView {
    id: root

    property bool ringing: false
    signal closeRequested

    implicitWidth: 380
    implicitHeight: col.implicitHeight + 36

    onActiveChanged: if (active && ringing) bloom.play()
    onRingingChanged: if (active && ringing) bloom.play()

    ColumnLayout {
        id: col
        x: 22
        y: 18
        width: root.width - 44
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            Text {
                Layout.fillWidth: true
                text: (root.ringing ? "TIMER  ·  DONE" : Timers.paused ? "TIMER  ·  PAUSED" : "TIMER") + (Timers.label ? "  ·  " + Timers.label.toUpperCase() : "")
                color: root.ringing ? Theme.terracotta : Theme.muted
                font.family: Theme.mono
                font.pixelSize: Theme.textXs
                font.letterSpacing: 1.2
                elide: Text.ElideRight
            }
            Text {
                text: "󰅖"
                color: Theme.muted
                font.family: Theme.icons
                font.pixelSize: 12
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -6
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.ringing ? Timers.dismiss() : root.closeRequested()
                }
            }
        }

        // the figure
        RowLayout {
            Layout.fillWidth: true
            spacing: 14
            Flora {
                id: bloom
                visible: root.ringing
                name: "blossom"
                Layout.preferredWidth: 40
                Layout.preferredHeight: 40
                stepMs: 70
                Component.onCompleted: rest()
            }
            Text {
                text: root.ringing ? "Time." : Timers.fmt(Timers.remaining)
                color: root.ringing ? Theme.ink : Timers.closing ? Theme.terracotta : Theme.ink
                font.family: Theme.serif
                font.pixelSize: 46
                font.weight: Font.Light
                font.features: { "tnum": 1, "lnum": 1 }
            }
            Item {
                Layout.fillWidth: true
            }
        }

        // progress — a hairline that fills
        Rectangle {
            Layout.fillWidth: true
            visible: !root.ringing
            implicitHeight: 3
            radius: 2
            color: Theme.shade
            Rectangle {
                height: parent.height
                radius: 2
                width: parent.width * Math.min(1, Timers.progress)
                color: Timers.closing ? Theme.terracotta : Theme.sand
            }
        }

        // controls
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 6
            spacing: 8

            Repeater {
                model: root.ringing ? [
                    { text: "Stop", primary: true, act: () => Timers.dismiss() },
                    { text: "+1 min", primary: false, act: () => Timers.add(60000) },
                    { text: "Again", primary: false, act: () => Timers.start(Timers.duration, Timers.label) }
                ] : [
                    { text: Timers.paused ? "Resume" : "Pause", primary: true, act: () => Timers.pause() },
                    { text: "+1 min", primary: false, act: () => Timers.add(60000) },
                    { text: "Cancel", primary: false, act: () => { Timers.cancel(); root.closeRequested(); } }
                ]
                Rectangle {
                    required property var modelData
                    implicitWidth: label.implicitWidth + 28
                    implicitHeight: 30
                    radius: 15
                    color: modelData.primary ? (area.containsMouse ? Theme.ink : Theme.inkDim) : (area.containsMouse ? Theme.sunk : Theme.shade)
                    Text {
                        id: label
                        anchors.centerIn: parent
                        text: parent.modelData.text
                        color: parent.modelData.primary ? Theme.island : Theme.ink
                        font.family: Theme.sans
                        font.pixelSize: 13
                        font.weight: parent.modelData.primary ? Font.DemiBold : Font.Normal
                    }
                    MouseArea {
                        id: area
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: parent.modelData.act()
                    }
                }
            }
            Item {
                Layout.fillWidth: true
            }
        }
    }
}
