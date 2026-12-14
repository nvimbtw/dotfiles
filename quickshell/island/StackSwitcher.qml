import QtQuick
import Quickshell.Hyprland
import ".."

// The compositor owns selection. Resolve titles locally so arbitrary title
// text never enters the event protocol and the island needs no keyboard grab.
IslandView {
    id: root
    required property real maxHeight
    required property real maxWidth
    property int selected: 0
    property var addresses: []
    readonly property bool showing: addresses.length > 0
    readonly property int count: Math.min(addresses.length, Math.max(1, Math.min(7, Math.floor((maxHeight - 38) / 34))))
    readonly property int first: Math.max(0, Math.min(selected - Math.floor(count / 2), addresses.length - count))
    implicitWidth: Math.min(maxWidth, 410)
    implicitHeight: 38 + count * 34

    function update(data) {
        const parts = data.split(" ");
        if (parts[0] !== "marble-stack") return;
        if (parts[1] === "off") {
            addresses = [];
            return;
        }
        selected = Number(parts[1]) - 1;
        addresses = parts.slice(2).map(a => a.replace(/^0x/, ""));
    }

    Text {
        x: 18; y: 8
        text: "Windows"
        font.family: Theme.sans
        font.pixelSize: Theme.textMd
        color: Theme.inkDim
    }
    Text {
        anchors.right: parent.right
        anchors.rightMargin: 18
        y: 8
        text: (root.selected + 1) + " / " + root.addresses.length
        font.family: Theme.mono
        font.pixelSize: Theme.textMd
        color: Theme.primary
    }
    Column {
        x: 8; y: 30
        Repeater {
            model: root.addresses.slice(root.first, root.first + root.count)
            Rectangle {
                id: entry
                required property string modelData
                required property int index
                readonly property var win: Hyprland.toplevels.values.find(t => t.address === modelData)
                readonly property bool chosen: root.first + index === root.selected
                width: root.width - 16
                height: 34
                radius: 11
                color: chosen ? Theme.alpha(Theme.primary, 0.16) : "transparent"
                Text {
                    id: app
                    x: 10
                    width: Math.min(100, parent.width * 0.3)
                    anchors.verticalCenter: parent.verticalCenter
                    text: (entry.win?.lastIpcObject?.class || "Window").split(".").pop()
                    elide: Text.ElideRight
                    font.family: Theme.sans
                    font.bold: entry.chosen
                    font.pixelSize: Theme.textMd
                    color: entry.chosen ? Theme.primary : Theme.inkDim
                }
                Text {
                    anchors.left: app.right
                    anchors.leftMargin: 8
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: entry.win?.title || "Untitled"
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    font.family: Theme.sans
                    font.pixelSize: Theme.textMd
                    color: Theme.ink
                }
            }
        }
    }
}
