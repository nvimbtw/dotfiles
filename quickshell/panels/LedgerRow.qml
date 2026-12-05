import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Notifications
import "../services"
import "../components"
import ".."

// One notification in the tray: eyebrow, summary, body, a rule beneath.
Item {
    id: row

    property var n
    readonly property bool critical: n?.urgency === NotificationUrgency.Critical
    readonly property var defaultAction: (n?.actions ?? []).find(a => a.identifier === "default") ?? null
    readonly property var actions: (n?.actions ?? []).filter(a => a.identifier !== "default")

    implicitHeight: col.implicitHeight + 28

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Rectangle {
        anchors.fill: parent
        anchors.leftMargin: -10
        anchors.rightMargin: -10
        color: hover.hovered ? Theme.raised : "transparent"
        Behavior on color {
            ColorAnimation {
                duration: Theme.fast
            }
        }
    }

    // a critical notice gets one warm rule at its edge, nothing more
    Rectangle {
        visible: row.critical
        x: -10
        y: 12
        width: 2
        height: parent.height - 24
        color: Theme.red
    }

    HoverHandler {
        id: hover
    }
    TapHandler {
        onTapped: {
            if (row.defaultAction)
                row.defaultAction.invoke();
        }
    }

    ColumnLayout {
        id: col
        y: 14
        width: parent.width
        spacing: 4

        RowLayout {
            Layout.fillWidth: true
            Text {
                text: (row.n?.appName || "Notification").toUpperCase()
                color: row.critical ? Theme.red : Theme.muted
                font.family: Theme.mono
                font.pixelSize: Theme.textXs
                font.letterSpacing: 1.2
                Layout.fillWidth: true
                elide: Text.ElideRight
            }
            Text {
                text: hover.hovered ? "󰅖" : Notifs.ago(row.n, clock.date.getTime())
                color: Theme.muted
                font.family: hover.hovered ? Theme.icons : Theme.mono
                font.pixelSize: Theme.textXs
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -6
                    cursorShape: Qt.PointingHandCursor
                    onClicked: row.n.dismiss()
                }
            }
        }
        Text {
            Layout.fillWidth: true
            text: row.n?.summary ?? ""
            color: Theme.ink
            font.family: Theme.sans
            font.pixelSize: 14
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        Text {
            Layout.fillWidth: true
            visible: text.length > 0
            text: row.n?.body ?? ""
            textFormat: Text.StyledText
            color: Theme.inkDim
            font.family: Theme.sans
            font.pixelSize: 13
            wrapMode: Text.Wrap
            maximumLineCount: 4
            elide: Text.ElideRight
        }
        Row {
            visible: row.actions.length > 0
            Layout.topMargin: 6
            spacing: 14
            Repeater {
                model: row.actions
                TextButton {
                    required property var modelData
                    text: modelData.text
                    tone: Theme.primary
                    onClicked: modelData.invoke()
                }
            }
        }
    }

    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: 1
        color: Theme.alpha(Theme.hairline, 0.6)
    }
}
