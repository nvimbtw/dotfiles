import QtQuick
import ".."

IslandView {
    id: root
    required property real maxWidth
    required property real maxHeight
    property string page: "off"
    readonly property var pages: ({
        alt: ["Alt", "Workspace shortcuts", [
            ["1–0", "Visit workspace"], ["Space", "Finder shortcuts"],
            ["Tab", "Switch windows"], ["Enter", "New terminal"],
            ["G", "Split or stack"], ["B", "New browser window"],
            ["H J K L", "Focus a pane"], ["E", "Quick files"],
            ["T", "Toggle floating"], ["C", "Media player"],
            ["S", "Floating sizes"], ["U", "System stats"],
            ["N", "System tray"], ["Y", "Lock screen"],
            ["F", "Organize downloads"], ["Print", "Select screenshot"],
            ["D", "Projects and sessions"], ["Scroll", "Step through spaces"],
            ["R", "Restart shell"], ["W", "Clear clipboard history"]
        ], "Shift: windows  ·  Ctrl: resize  ·  Tap Super: overview  ·  Super K: find anything"],
        shift: ["Alt + Shift", "Window actions", [
            ["1–0", "Move to workspace"], ["S", "Return summoned window"],
            ["Tab", "Switch backwards"], ["E", "Open regular files"],
            ["H J K L", "Move a pane"], ["N", "Do not disturb"],
            ["Q", "Close window"], ["D", "Previous session"]
        ], "Release Shift for the main shortcuts"],
        ctrl: ["Alt + Ctrl", "Resize floating windows", [
            ["H", "Narrower"], ["L", "Wider"], ["K", "Shorter"], ["J", "Taller"]
        ], "Hold a direction to keep resizing"],
        finder: ["Alt + Space", "Finder", [
            ["D", "Applications"], ["W", "Find a window"],
            ["S", "Summon a window"], ["R", "Run command"],
            ["G", "Web search"], ["C", "Clipboard history"],
            ["K", "Calculator"], ["P", "Passwords"],
            ["T", "Tasks"], ["Shift T", "Timer"],
            ["N", "Wi-Fi"], ["B", "Bluetooth"],
            ["M", "Packages"], ["Shift S", "System controls"],
            ["V", "Voice review"]
        ], "Release Alt, then choose a key  ·  Esc to cancel"],
        size: ["Alt + S", "Floating sizes", [
            ["S", "Small"], ["M", "Medium"], ["L", "Large"],
            ["C", "Center"], ["R", "Restore previous size"]
        ], "Choose a size or press Esc to cancel"]
    })
    readonly property var info: pages[page] ?? pages.alt
    readonly property int rows: Math.ceil(info[2].length / 2)
    readonly property int rowHeight: Math.min(32, Math.floor((maxHeight - 87) / rows))
    implicitWidth: Math.min(maxWidth, 540)
    implicitHeight: 87 + rows * rowHeight

    Text {
        x: 21; y: 13
        text: root.info[1]
        font.family: Theme.serif
        font.italic: true
        font.pixelSize: 19
        color: Theme.ink
    }
    Text {
        anchors.right: parent.right
        anchors.rightMargin: 22
        y: 17
        text: root.info[0]
        font.family: Theme.mono
        font.pixelSize: 12
        color: Theme.primary
    }
    Grid {
        x: 18; y: 48
        columns: 2
        columnSpacing: 12
        Repeater {
            model: root.info[2]
            Item {
                id: entry
                required property var modelData
                width: (root.width - 48) / 2
                height: root.rowHeight
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 62
                    height: Math.min(23, parent.height - 2)
                    radius: 6
                    color: Theme.alpha(Theme.primary, 0.1)
                    Text {
                        anchors.centerIn: parent
                        text: entry.modelData[0]
                        font.family: Theme.mono
                        font.pixelSize: 11
                        color: Theme.primary
                    }
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    x: 72
                    width: parent.width - x
                    text: entry.modelData[1]
                    elide: Text.ElideRight
                    font.family: Theme.sans
                    font.pixelSize: 13
                    color: Theme.ink
                }
            }
        }
    }
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 12
        text: root.info[3]
        font.family: Theme.sans
        font.pixelSize: 12
        color: Theme.inkDim
    }
}
