import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import "../services"
import "../components"
import ".."

// The running head. Left: the folio (which workspace) and the edition line
// (date · time). Right: the rail — connectivity · device — icons when all is
// well, words when something needs reading or the pointer leans in. The
// centre is left empty for the island, which lives in the same window.
Rectangle {
    id: bar

    signal trayRequested
    signal tabletRequested
    signal workspacesRequested
    signal keyboardRequested
    property bool touchMode: false
    property bool workspacesOpen: false

    color: Theme.frame
    implicitHeight: Theme.barHeight

    // a hairline under the frame, the only rule on the bar
    Rectangle {
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        height: 1
        color: Theme.alpha(Theme.hairline, 0.55)
    }

    // ── left: folio · date · time ────────────────────────────────────────
    RowLayout {
        anchors {
            left: parent.left
            leftMargin: Theme.gutter + 4
            verticalCenter: parent.verticalCenter
        }
        spacing: 18

        Workspaces {
            Layout.alignment: Qt.AlignBaseline
            touchMode: bar.touchMode
            expanded: bar.workspacesOpen
            onTapped: bar.workspacesRequested()
        }

        Rectangle {
            implicitWidth: 1
            implicitHeight: 12
            color: Theme.hairline
        }

        Row {
            Layout.alignment: Qt.AlignBaseline
            baselineOffset: time.y + time.baselineOffset
            spacing: 8
            Text {
                anchors.baseline: time.baseline
                text: Qt.formatDateTime(clock.date, "ddd d MMM")
                color: Theme.inkDim
                font.family: Theme.mono
                font.pixelSize: Theme.textMd
            }
            Text {
                anchors.baseline: time.baseline
                text: "·"
                color: Theme.muted
                font.family: Theme.mono
                font.pixelSize: Theme.textMd
            }
            Text {
                id: time
                text: Qt.formatDateTime(clock.date, "HH:mm")
                color: Theme.ink
                font.family: Theme.mono
                font.pixelSize: Theme.textMd
                font.weight: Font.Medium
            }
        }
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    // ── right: the rail ──────────────────────────────────────────────────
    HoverHandler {
        id: railHover
    }

    RowLayout {
        id: rail
        anchors {
            right: parent.right
            rightMargin: Theme.gutter
            verticalCenter: parent.verticalCenter
        }
        spacing: 14

        RailItem {
            icon: Net.icon
            label: Net.name
            tone: Net.online ? Theme.inkDim : Theme.red
            labelTone: tone
            reveal: railHover.hovered || !Net.online
        }

        Text {
            text: "·"
            color: Theme.muted
            font.family: Theme.mono
            font.pixelSize: Theme.textMd
        }

        RailItem {
            icon: Battery.icon
            label: Battery.capacity + "%"
            detail: railHover.hovered && Battery.timeText ? Battery.timeText : ""
            tone: Battery.critical ? Theme.red : Battery.low ? Theme.terracotta : Battery.charging ? Theme.leaf : Theme.inkDim
            labelTone: tone
            reveal: railHover.hovered || Battery.low || Battery.charging
        }

        RailItem {
            icon: Audio.icon
            label: Audio.muted ? "muted" : Audio.percent + "%"
            tone: Theme.inkDim
            labelTone: tone
            reveal: railHover.hovered
            onClicked: Audio.toggleMute()
        }

        Rectangle {
            implicitWidth: 1
            implicitHeight: 12
            color: Theme.hairline
        }

        RailItem {
            visible: bar.touchMode
            icon: "󰌌"
            tone: Tablet.keyboardOpen ? Theme.primary : Theme.inkDim
            label: ""
            hitWidth: 44
            hitHeight: Theme.barHeight
            Accessible.role: Accessible.Button
            Accessible.name: Tablet.keyboardOpen ? "Hide keyboard" : "Show keyboard"
            Accessible.onPressAction: bar.keyboardRequested()
            onClicked: bar.keyboardRequested()
        }

        RailItem {
            visible: bar.touchMode
            icon: "󰓶"
            label: ""
            tone: Theme.inkDim
            hitWidth: 44
            hitHeight: Theme.barHeight
            Accessible.role: Accessible.Button
            Accessible.name: "Tablet settings"
            Accessible.onPressAction: bar.tabletRequested()
            onClicked: bar.tabletRequested()
        }

        // The tray: a leaf. Muted when there is nothing; green when there is.
        RailItem {
            icon: Notifs.dnd ? "󰂛" : "󰌪"
            label: Notifs.count > 0 ? String(Notifs.count) : ""
            tone: Notifs.dnd ? Theme.muted : Notifs.count > 0 ? Theme.leaf : Theme.muted
            labelTone: tone
            reveal: Notifs.count > 0
            onClicked: bar.trayRequested()
        }
    }
}
