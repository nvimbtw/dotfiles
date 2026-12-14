import QtQuick
import Quickshell.Widgets
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.Notifications
import "../services"
import "../components"
import ".."

// A notification, as the island grown into a card. The eyebrow says who;
// the summary is set in the sans at reading weight; the body steps back.
// Click the card for the default action; the toast leaves, the tray keeps it.
IslandView {
    id: root

    property var n: Notifs.toast
    property var shown: null
    onNChanged: if (n) {
        shown = n;
        if (active)
            meteor.play();
    }
    onActiveChanged: if (active) meteor.play()

    readonly property bool critical: shown?.urgency === NotificationUrgency.Critical
    readonly property var actions: (shown?.actions ?? []).filter(a => a.identifier !== "default")
    readonly property var defaultAction: (shown?.actions ?? []).find(a => a.identifier === "default") ?? null
    readonly property string iconSource: {
        if (!shown)
            return "";
        if (shown.appIcon)
            return shown.appIcon.startsWith("/") || shown.appIcon.includes("://") ? shown.appIcon : Quickshell.iconPath(shown.appIcon, true);
        return Quickshell.iconPath(shown.desktopEntry || shown.appName.toLowerCase(), true);
    }

    implicitWidth: 400
    implicitHeight: col.implicitHeight + 30

    HoverHandler {
        id: hover
        onHoveredChanged: Notifs.hold = hovered && root.active
    }

    TapHandler {
        onTapped: {
            if (root.defaultAction)
                root.defaultAction.invoke();
            Notifs.dismissToast();
        }
    }

    ColumnLayout {
        id: col
        x: 18
        y: 15
        width: root.width - 36
        spacing: 6

        // eyebrow: icon · APP · when
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Image {
                Layout.preferredWidth: 14
                Layout.preferredHeight: 14
                source: root.iconSource
                sourceSize: Qt.size(28, 28)
                visible: status === Image.Ready
                smooth: true
            }
            Text {
                text: (root.shown?.appName || "Notification").toUpperCase()
                color: root.critical ? Theme.red : Theme.muted
                font.family: Theme.mono
                font.pixelSize: Theme.textXs
                font.letterSpacing: 1.2
                elide: Text.ElideRight
                Layout.fillWidth: true
            }
            Celestial {
                id: meteor
                name: "meteor"
                Layout.preferredWidth: 40
                Layout.preferredHeight: 16
                stepMs: 55
            }
            Text {
                text: hover.hovered ? "󰅖" : "now"
                color: Theme.muted
                font.family: hover.hovered ? Theme.icons : Theme.mono
                font.pixelSize: Theme.textXs
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -6
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.shown?.dismiss();
                        Notifs.dismissToast();
                    }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 12

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3
                Text {
                    Layout.fillWidth: true
                    text: root.shown?.summary ?? ""
                    color: Theme.ink
                    font.family: Theme.sans
                    font.pixelSize: 14
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }
                Text {
                    Layout.fillWidth: true
                    visible: text.length > 0
                    text: root.shown?.body ?? ""
                    textFormat: Text.StyledText
                    color: Theme.inkDim
                    font.family: Theme.sans
                    font.pixelSize: 13
                    lineHeight: 1.15
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                }
            }

            ClippingRectangle {
                visible: !!root.shown?.image
                Layout.preferredWidth: 44
                Layout.preferredHeight: 44
                Layout.alignment: Qt.AlignTop
                radius: 10
                color: Theme.shade
                Image {
                    anchors.fill: parent
                    source: root.shown?.image ?? ""
                    sourceSize: Qt.size(88, 88)
                    fillMode: Image.PreserveAspectCrop
                }
            }
        }

        // actions: quiet text buttons on a well
        Row {
            visible: root.actions.length > 0
            Layout.topMargin: 6
            spacing: 6
            Repeater {
                model: root.actions
                Rectangle {
                    required property var modelData
                    width: label.implicitWidth + 24
                    height: 26
                    radius: 13
                    color: area.containsMouse ? Theme.sunk : Theme.shade
                    Text {
                        id: label
                        anchors.centerIn: parent
                        text: parent.modelData.text
                        color: Theme.ink
                        font.family: Theme.sans
                        font.pixelSize: 12
                    }
                    MouseArea {
                        id: area
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            parent.modelData.invoke();
                            Notifs.dismissToast();
                        }
                    }
                }
            }
        }
    }
}
