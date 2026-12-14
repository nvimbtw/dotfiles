import QtQuick
import "../services"
import ".."

Rectangle {
    id: card
    required property var overview
    required property var space
    property bool compact: false
    readonly property var clients: space.windows.slice().sort((a,b) =>
        (a.lastIpcObject?.focusHistoryID ?? 999) - (b.lastIpcObject?.focusHistoryID ?? 999))
    readonly property var panes: clients.filter(t => t.lastIpcObject?.visible !== false).reverse()
    readonly property bool empty: !clients.length
    readonly property bool selected: overview.selected === space.number
    readonly property bool targeted: overview.dragging && overview.destination === space.id
    readonly property string numeral: overview.roman(space.number)
    readonly property string label: space.number === 1 ? "Development" : space.number === 5 ? "Social & music"
        : empty ? "Empty" : overview.appName(clients[0])
    radius: Theme.pageRadius
    color: targeted ? Theme.alpha(Theme.primary, 0.18) : hover.hovered ? Theme.raised : Theme.page
    border.width: 1
    border.color: targeted ? Theme.leaf : selected ? Theme.primary : hover.hovered ? Theme.edgeStrong : Theme.hairline
    Behavior on border.color { ColorAnimation { duration: Theme.fast } }
    Behavior on color { ColorAnimation { duration: Theme.fast } }
    HoverHandler { id: hover }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: card.overview.go(card.space.id)
    }
    Item {
        id: heading
        x: card.compact ? preview.x + preview.width + 12 : 13
        y: card.compact ? 11 : 4
        width: parent.width-x-12; height: 38
        Text {
            id: num
            anchors.verticalCenter: parent.verticalCenter
            text: card.numeral
            font.family: Theme.serif; font.italic: true; font.pixelSize: 20
            color: card.selected ? Theme.primary : Theme.ink
        }
        Text {
            anchors.left: num.right; anchors.leftMargin: 12
            anchors.right: expand.left; anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            text: card.label; textFormat: Text.PlainText; elide: Text.ElideRight
            font.family: Theme.sans; font.pixelSize: 14; font.weight: Font.Medium
            color: card.empty ? Theme.muted : Theme.ink
        }
        Rectangle {
            id: expand
            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
            visible: !card.empty
            width: 50; height: 28; radius: 5
            color: over.hovered ? Theme.sunk : "transparent"
            Text {
                anchors.centerIn: parent
                text: card.clients.length + "  \uf065"
                color: over.hovered ? Theme.primary : Theme.inkDim
                font.family: Theme.icons; font.pixelSize: 12
            }
            HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: card.overview.expand(card.space.id) }
        }
    }
    Rectangle {
        id: preview
        x: 11; y: card.compact ? 11 : 46
        width: card.compact ? Math.min(parent.width*0.41,(parent.height-22)*1.66) : parent.width-22
        height: card.compact ? parent.height-22 : parent.height-132
        color: Theme.frame
        clip: true
        // Recreate visible split geometry from Hyprland's logical coordinates.
        readonly property var monitor: card.space.monitor?.lastIpcObject ?? ({})
        readonly property var reserve: monitor.reserved ?? [0,30,0,0]
        readonly property real areaW: (monitor.width || 1280)/(monitor.scale || 1)-reserve[0]-reserve[2]
        readonly property real areaH: (monitor.height || 800)/(monitor.scale || 1)-reserve[1]-reserve[3]
        Repeater {
            model: card.overview.browsing ? [] : card.panes.length ? card.panes : card.clients.slice(0,1)
            WindowPreview {
                required property var modelData
                client: modelData
                readonly property var dataMap: modelData.lastIpcObject ?? ({})
                readonly property bool single: card.panes.length <= 1
                x: single ? 0 : (dataMap.at[0]-(preview.monitor.x || 0)-preview.reserve[0])*preview.width/preview.areaW
                y: single ? 0 : (dataMap.at[1]-(preview.monitor.y || 0)-preview.reserve[1])*preview.height/preview.areaH
                width: single ? preview.width : dataMap.size[0]*preview.width/preview.areaW
                height: single ? preview.height : dataMap.size[1]*preview.height/preview.areaH
                WindowAction {
                    client: parent.client
                    overview: card.overview
                }
            }
        }
        Image {
            visible: card.empty
            anchors.centerIn: parent
            anchors.verticalCenterOffset: card.space.number === 3 ? 115 : card.space.number === 4 ? -60 : 0
            width: parent.width
            height: parent.height + 240
            source: card.empty ? "../assets/celestia/" + (card.space.number === 2 ? "moon/15.svg" :
                card.space.number === 3 ? "left/18.svg" : "right/16.svg") : ""
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(820, Math.round(820*(card.space.number===2 ? 260/160 : 640/300)))
            opacity: 0.72
        }
    }
    ListView {
        id: entries
        x: card.compact ? heading.x-3 : 7
        y: card.compact ? 50 : preview.y+preview.height+7
        width: parent.width-x-7; height: parent.height-y-7
        model: card.clients
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight>height
        delegate: WindowRow {
            required property var modelData
            width: entries.width
            overview: card.overview
            client: modelData
        }
    }
    Text {
        visible: card.empty && !card.compact
        anchors.horizontalCenter: parent.horizontalCenter
        y: preview.y+preview.height+29
        text: card.targeted ? "Release to move here" : "Drop a window here"
        font.family: Theme.sans; font.pixelSize: 13
        color: card.targeted ? Theme.leaf : Theme.muted
    }
}
