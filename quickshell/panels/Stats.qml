import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../components"
import "../services"
import ".."

PanelWindow {
    id: drawer

    readonly property var sections: (samples.sections ?? []).concat(
        Activity.dockerRows.length ? [["Docker", Activity.dockerRows]] : [])
    property bool open: false
    function toggle() {
        open = !open;
    }

    visible: open || closing.running
    Timer {
        id: closing
        interval: Theme.base + 60
    }
    // Full screen under the bar, the page on its left edge; while open, the
    // empty part catches the click that closes it.
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "marble-stats"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    mask: Region {
        item: drawer.open ? catcher : page
    }

    MouseArea {
        id: catcher
        anchors.fill: parent
        enabled: drawer.open
        onClicked: drawer.open = false
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Rectangle {
        id: page
        width: Math.min(420, parent.width)
        height: parent.height
        x: drawer.open ? 0 : -width - 2
        color: Theme.page
        focus: drawer.open
        Keys.onEscapePressed: drawer.open = false

        Behavior on x {
            NumberAnimation {
                id: slide
                duration: drawer.open ? Theme.slow : Theme.base
                easing.type: Easing.BezierSpline
                easing.bezierCurve: drawer.open ? Theme.arrive : Theme.leave
            }
        }

        MouseArea { anchors.fill: parent }

        Rectangle {
            anchors.right: parent.right
            width: 1
            height: parent.height
            color: Theme.hairline
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 26
            spacing: 0

            Text {
                text: "System usage"
                color: Theme.ink
                font.family: Theme.serif
                font.pixelSize: 26
            }
            Text {
                Layout.topMargin: 6
                text: Qt.formatDateTime(clock.date, "dddd · d MMMM").toUpperCase()
                color: Theme.muted
                font.family: Theme.mono
                font.pixelSize: Theme.textXs
                font.letterSpacing: 1.2
            }
            Rectangle {
                Layout.fillWidth: true
                Layout.topMargin: 16
                height: 2
                color: Theme.edge
            }
            Flickable {
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentHeight: content.height
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                onVisibleChanged: if (!visible) contentY = 0

                Column {
                    id: content
                    width: page.width - 52
                    Repeater {
                        model: ["CPU", "Memory", "Disk · /"]
                        delegate: Item {
                            id: row
                            required property int index
                            required property string modelData
                            readonly property var sample: drawer.samples.summary?.[index]
                            width: content.width
                            height: 76
        
                            Celestial {
                                id: gauge
                                name: "gauge"
                                width: 48
                                height: 66
                                anchors.verticalCenter: parent.verticalCenter
                                frame: drawer.open && row.sample ? Math.round((frames - 1) * row.sample[0] / 100) : 0
                                Behavior on frame { NumberAnimation { duration: 520 } }
                            }
                            Column {
                                anchors.left: gauge.right
                                anchors.leftMargin: 18
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 5
                                Text {
                                    text: row.modelData
                                    font.family: Theme.serif
                                    font.pixelSize: 20
                                    color: Theme.ink
                                }
                                Text {
                                    text: row.sample ? row.sample[1] : "Sampling…"
                                    font.family: Theme.mono
                                    font.pixelSize: Theme.textSm
                                    color: Theme.muted
                                }
                            }
                            Text {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                text: row.sample ? Math.round(row.sample[0]) + "%" : "—"
                                color: Theme.ink
                                font.family: Theme.mono
                                font.pixelSize: 18
                            }
                            Rectangle {
                                anchors.bottom: parent.bottom
                                width: parent.width
                                height: 1
                                color: Theme.hairline
                            }
                        }
                    }
                    Repeater {
                        model: drawer.sections.length
                        delegate: Column {
                            id: section
                            required property int index
                            readonly property var dataRow: drawer.sections[index] ?? ["", []]
                            width: content.width
                            Item {
                                width: parent.width
                                height: 46
                                Text {
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: 6
                                    text: section.dataRow[0]
                                    color: Theme.leaf
                                    font.family: Theme.serif
                                    font.pixelSize: 19
                                }
                            }
                            Repeater {
                                model: section.dataRow[1].length
                                delegate: RowLayout {
                                    required property int index
                                    readonly property var reading: section.dataRow[1][index] ?? ["", ""]
                                    width: section.width
                                    height: 27
                                    Text {
                                        Layout.fillWidth: true
                                        text: parent.reading[0]
                                        elide: Text.ElideRight
                                        font.family: Theme.sans
                                        color: Theme.inkDim
                                    }
                                    Text {
                                        text: parent.reading[1]
                                        font.family: Theme.mono
                                        font.pixelSize: Theme.textSm
                                        color: Theme.ink
                                    }
                                }
                            }
                        }
                    }
                }
            }

        }
    }

    property var samples: ({})
    Process {
        running: drawer.open
        command: ["python3", Quickshell.shellDir + "/tools/stats.py"]
        stdout: SplitParser {
            onRead: data => drawer.samples = JSON.parse(data)
        }
    }
    onOpenChanged: if (!open) {
        closing.restart();
        samples = {};
    }
}
