import QtQuick
import Quickshell.Widgets
import QtQuick.Layouts
import "../services"
import ".."

// The player, grown out of the media chip.
IslandView {
    id: root

    signal closeRequested

    implicitWidth: 400
    implicitHeight: col.implicitHeight + 36

    ColumnLayout {
        id: col
        x: 20
        y: 18
        width: root.width - 40
        spacing: 14

        RowLayout {
            Layout.fillWidth: true
            spacing: 16

            ClippingRectangle {
                Layout.preferredWidth: 76
                Layout.preferredHeight: 76
                radius: 12
                color: Theme.raised
                Image {
                    anchors.fill: parent
                    source: Media.art
                    sourceSize: Qt.size(160, 160)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    visible: status === Image.Ready
                }
                Text {
                    anchors.centerIn: parent
                    visible: !Media.art
                    text: "󰎈"
                    color: Theme.muted
                    font.family: Theme.icons
                    font.pixelSize: 26
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4
                Text {
                    text: ((Media.player?.identity ?? "") + (Media.playing ? "  ·  playing" : "  ·  paused")).toUpperCase()
                    color: Theme.muted
                    font.family: Theme.mono
                    font.pixelSize: Theme.textXs
                    font.letterSpacing: 1.2
                }
                Text {
                    Layout.fillWidth: true
                    text: Media.title
                    color: Theme.ink
                    font.family: Theme.serif
                    font.pixelSize: 19
                    elide: Text.ElideRight
                }
                Text {
                    Layout.fillWidth: true
                    text: Media.artist
                    color: Theme.inkDim
                    font.family: Theme.sans
                    font.pixelSize: 13
                    elide: Text.ElideRight
                }
            }
        }

        // progress: a hairline you can grab
        ColumnLayout {
            Layout.fillWidth: true
            visible: Media.length > 0
            spacing: 6

            Item {
                Layout.fillWidth: true
                implicitHeight: 12
                Rectangle {
                    id: track
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: seek.containsMouse || seek.pressed ? 5 : 3
                    radius: 3
                    color: Theme.shade
                    Behavior on height {
                        NumberAnimation {
                            duration: Theme.fast
                        }
                    }
                    Rectangle {
                        height: parent.height
                        radius: 3
                        width: parent.width * Media.progress
                        color: Theme.leaf
                    }
                }
                MouseArea {
                    id: seek
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: Media.player?.canSeek ?? false
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        const t = Media.length * Math.max(0, Math.min(1, mouse.x / width));
                        Media.player.position = t;
                        Media.position = t;
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: Media.fmt(Media.position)
                    color: Theme.muted
                    font.family: Theme.mono
                    font.pixelSize: Theme.textXs
                    Layout.fillWidth: true
                }
                Text {
                    text: "-" + Media.fmt(Media.length - Media.position)
                    color: Theme.muted
                    font.family: Theme.mono
                    font.pixelSize: Theme.textXs
                }
            }
        }

        // transport
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: -2
            spacing: 0

            Item {
                Layout.fillWidth: true
            }
            Repeater {
                model: [
                    { icon: "󰒮", ok: Media.player?.canGoPrevious ?? false, act: () => Media.player.previous(), big: false },
                    { icon: Media.playing ? "󰏤" : "󰐊", ok: Media.player?.canTogglePlaying ?? false, act: () => Media.player.togglePlaying(), big: true },
                    { icon: "󰒭", ok: Media.player?.canGoNext ?? false, act: () => Media.player.next(), big: false }
                ]
                Rectangle {
                    required property var modelData
                    Layout.leftMargin: 10
                    Layout.rightMargin: 10
                    implicitWidth: modelData.big ? 42 : 34
                    implicitHeight: implicitWidth
                    radius: width / 2
                    color: modelData.big ? Theme.ink : (area.containsMouse ? Theme.shade : "transparent")
                    opacity: modelData.ok ? 1 : 0.35
                    Text {
                        anchors.centerIn: parent
                        text: parent.modelData.icon
                        color: parent.modelData.big ? Theme.island : Theme.ink
                        font.family: Theme.icons
                        font.pixelSize: parent.modelData.big ? 18 : 16
                    }
                    MouseArea {
                        id: area
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: parent.modelData.ok
                        cursorShape: Qt.PointingHandCursor
                        onClicked: parent.modelData.act()
                    }
                }
            }
            Item {
                Layout.fillWidth: true
            }
        }

        // where it is playing: the earbuds and their battery
        RowLayout {
            Layout.fillWidth: true
            visible: Buds.connected
            spacing: 10
            Text {
                text: Buds.icon
                color: Theme.inkDim
                font.family: Theme.icons
                font.pixelSize: 13
            }
            Text {
                Layout.fillWidth: true
                text: Buds.name
                color: Theme.inkDim
                font.family: Theme.sans
                font.pixelSize: 12
                elide: Text.ElideRight
            }
            Text {
                text: Buds.batteryText
                color: Buds.low ? Theme.terracotta : Theme.muted
                font.family: Theme.mono
                font.pixelSize: Theme.textXs
            }
        }

        // volume
        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            Text {
                text: Audio.icon
                color: Theme.muted
                font.family: Theme.icons
                font.pixelSize: 13
            }
            Item {
                Layout.fillWidth: true
                implicitHeight: 14
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: 3
                    radius: 2
                    color: Theme.shade
                    Rectangle {
                        height: parent.height
                        radius: 2
                        width: parent.width * Math.min(1, Audio.volume)
                        color: Theme.inkDim
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onPressed: mouse => Audio.setVolume(mouse.x / width)
                    onPositionChanged: mouse => {
                        if (pressed)
                            Audio.setVolume(mouse.x / width);
                    }
                }
            }
            Text {
                text: Audio.percent
                color: Theme.muted
                font.family: Theme.mono
                font.pixelSize: Theme.textXs
                Layout.preferredWidth: 22
                horizontalAlignment: Text.AlignRight
            }
        }
    }
}
