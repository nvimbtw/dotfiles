import QtQuick
import QtQuick.Layouts
import Quickshell
import "../services"
import "../components"
import ".."

// A T3 Code thread: finished (leaf ✓, a few seconds), needs you (sand ?,
// stays until you go to T3 Code), or failed (red !). The thread's name in
// the sans. Click to jump to it.
IslandView {
    id: root
    property var a: Notifs.agent
    property var held: ({ state: "done", title: "" })
    onAChanged: if (a) held = a

    readonly property color tone: held.state === "done" ? Theme.leaf : held.state === "input" ? Theme.sand : Theme.red
    readonly property string glyph: held.state === "done" ? "󰄬" : held.state === "input" ? "󰋗" : "󰀦"

    implicitWidth: Math.min(435, Math.max(170, row.implicitWidth + 24))
    implicitHeight: 22

    RowLayout {
        id: row
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        spacing: 8
        Text {
            Layout.alignment: Qt.AlignVCenter
            text: root.glyph
            color: root.tone
            font.family: Theme.icons
            font.pixelSize: 13
        }
        Text {
            Layout.alignment: Qt.AlignBaseline
            text: "T3"
            color: Theme.muted
            font.family: Theme.mono
            font.pixelSize: Theme.textXs
            font.letterSpacing: 1
        }
        Text {
            Layout.fillWidth: true
            Layout.maximumWidth: 250
            Layout.alignment: Qt.AlignBaseline
            text: root.held.title
            textFormat: Text.PlainText
            color: Theme.ink
            font.family: Theme.sans
            font.pixelSize: 12
            elide: Text.ElideRight
        }
        TextButton {
            id: reviewButton
            Layout.alignment: Qt.AlignBaseline
            text: "Review"
            onClicked: Quickshell.execDetached(["python3", Quickshell.shellDir + "/tools/review.py", "thread", root.held.title])
        }
    }

    TapHandler {
        onTapped: {
            if (point.position.x >= row.x + reviewButton.x - 4) return;
            const n = root.a?.n;
            const def = (n?.actions ?? []).find(x => x.identifier === "default");
            if (def)
                def.invoke();
            else
                Quickshell.execDetached(["hyprctl", "dispatch", "focuswindow", "class:com.t3tools.T3Code"]);
            Notifs.clearAgent();
        }
    }
}
