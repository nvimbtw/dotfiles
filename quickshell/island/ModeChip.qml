import QtQuick
import "../services"
import "../components"
import ".."

// A named mode — tmux prefix, Alt+S size, dictation, recording. Icon and a
// word; live modes (listening, recording) breathe a dot.
IslandView {
    id: root

    readonly property var mode: Modes.current
    property var last: ({ source: "", label: "" })
    onModeChanged: if (mode) last = mode   // keep the words while fading out

    readonly property var icons: ({
            size: "󰩨",
            rofi: "󰍉",
            launcher: "󰍉",
            tmux: "",
            dictation: "󰍬",
            mic: "󰍬",
            rec: "󰑊",
            job: "󰔟",
            dnd: "󰂛",
            net: "󰤨",
            pass: "󰌾",
            bluetooth: "󰂯",
            copied: "󰆏",
            quit: "󰅙",
            project: "󰍹"
        })
    readonly property bool live: ["dictation", "mic", "rec"].indexOf(last.source) >= 0
    readonly property color tone: last.source === "rec" ? Theme.red : last.source === "dictation" || last.source === "mic" ? Theme.leaf : Theme.primary

    implicitWidth: row.implicitWidth + 28
    implicitHeight: 22

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 8

        // dictation / mic: the live level of your voice instead of an icon
        LevelBars {
            visible: root.live
            anchors.verticalCenter: parent.verticalCenter
            live: root.active && root.live
            color: root.tone
        }
        Item {
            visible: !root.live
            width: 14
            height: 14
            anchors.verticalCenter: parent.verticalCenter
            Text {
                anchors.centerIn: parent
                visible: !root.live
                text: root.icons[root.last.source] ?? "󰀨"
                color: root.tone
                font.family: Theme.icons
                font.pixelSize: 12
            }
            Rectangle {
                anchors.centerIn: parent
                visible: root.live
                width: 7
                height: 7
                radius: 4
                color: root.tone
                SequentialAnimation on opacity {
                    running: root.live && root.active
                    loops: Animation.Infinite
                    NumberAnimation {
                        to: 0.35
                        duration: 700
                        easing.type: Easing.InOutSine
                    }
                    NumberAnimation {
                        to: 1
                        duration: 700
                        easing.type: Easing.InOutSine
                    }
                }
            }
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.last.label || root.last.source
            color: Theme.ink
            font.family: Theme.mono
            font.pixelSize: Theme.textSm
        }
    }
}
