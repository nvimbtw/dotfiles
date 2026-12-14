import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Notifications
import "../services"
import "../components"
import ".."

// The tray: a page, not a card. Square, opaque, one hairline down its left
// edge, a Fraunces masthead, notifications as ruled ledger rows. Slides in
// from the right edge under the bar; empty, a crescent appears in its place.
PanelWindow {
    id: tray

    property bool open: false
    function toggle() {
        open = !open;
    }

    visible: open || closing.running
    Timer {
        id: closing
        interval: Theme.base + 60
    }
    // Full screen under the bar, the page on its right edge; while open, the
    // empty part catches the click that closes it.
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusiveZone: 0
    color: "transparent"
    WlrLayershell.namespace: "marble-tray"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    mask: Region {
        item: tray.open ? catcher : page
    }

    MouseArea {
        id: catcher
        anchors.fill: parent
        enabled: tray.open
        onClicked: tray.open = false
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Rectangle {
        id: page
        width: 420
        height: parent.height
        x: tray.open ? parent.width - width : parent.width + 2
        color: Theme.page
        focus: tray.open
        Keys.onEscapePressed: tray.open = false

        Behavior on x {
            NumberAnimation {
                id: slide
                duration: tray.open ? Theme.slow : Theme.base
                easing.type: Easing.BezierSpline
                easing.bezierCurve: tray.open ? Theme.arrive : Theme.leave
            }
        }

        Rectangle {
            width: 1
            height: parent.height
            color: Theme.hairline
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 26
            anchors.leftMargin: 28
            spacing: 0

            // masthead
            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                Text {
                    text: "Notifications"
                    color: Theme.ink
                    font.family: Theme.serif
                    font.pixelSize: 26
                }
                Text {
                    Layout.alignment: Qt.AlignBaseline
                    visible: Notifs.count > 0
                    text: Notifs.count
                    color: Theme.muted
                    font.family: Theme.mono
                    font.pixelSize: Theme.textMd
                }
                Item {
                    Layout.fillWidth: true
                }
                TextButton {
                    visible: Notifs.count > 0
                    text: "Clear"
                    onClicked: Notifs.clearAll()
                }
            }

            // byline: the date, and the quiet switch
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 6
                Text {
                    text: Qt.formatDateTime(clock.date, "dddd · d MMMM").toUpperCase()
                    color: Theme.muted
                    font.family: Theme.mono
                    font.pixelSize: Theme.textXs
                    font.letterSpacing: 1.2
                    Layout.fillWidth: true
                }
                TextButton {
                    text: Notifs.dnd ? "󰂛  Quiet" : "󰂚  Quiet"
                    tone: Notifs.dnd ? Theme.sand : Theme.muted
                    onClicked: Notifs.dnd = !Notifs.dnd
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.topMargin: 16
                height: 2
                color: Theme.edge
            }

            // the ledger
            ListView {
                id: ledger
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 0
                model: Notifs.list
                boundsBehavior: Flickable.StopAtBounds

                add: Transition {
                    NumberAnimation {
                        property: "opacity"
                        from: 0
                        to: 1
                        duration: Theme.base
                    }
                }
                remove: Transition {
                    NumberAnimation {
                        property: "opacity"
                        to: 0
                        duration: Theme.fast
                    }
                }
                displaced: Transition {
                    NumberAnimation {
                        property: "y"
                        duration: Theme.base
                        easing.type: Easing.OutCubic
                    }
                }

                delegate: LedgerRow {
                    required property var modelData
                    n: modelData
                    width: ledger.width
                }
            }

            // colophon
            Text {
                Layout.topMargin: 10
                text: Notifs.dnd ? "Quiet — only critical notices interrupt." : ""
                visible: text.length > 0
                color: Theme.muted
                font.family: Theme.serif
                font.italic: true
                font.pixelSize: 13
            }
        }

        // empty: a crescent appears where the list would be
        Column {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: 30
            spacing: 14
            visible: Notifs.count === 0
            Celestial {
                id: moon
                name: "moon"
                anchors.horizontalCenter: parent.horizontalCenter
                width: 96
                height: 156
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "All quiet"
                color: Theme.muted
                font.family: Theme.serif
                font.italic: true
                font.pixelSize: 17
            }
        }
    }

    onOpenChanged: {
        if (!open)
            closing.restart();
        if (open && Notifs.count === 0)
            moon.play();
    }
    Connections {
        target: Notifs
        function onCountChanged() {
            if (tray.open && Notifs.count === 0)
                moon.play();
        }
    }
}
