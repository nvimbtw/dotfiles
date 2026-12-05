import QtQuick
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

    implicitWidth: Math.min(360, Math.max(170, row.implicitWidth + 30))
    implicitHeight: 22

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        x: 12
        width: parent.width - 24
        spacing: 8
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: root.glyph
            color: root.tone
            font.family: Theme.icons
            font.pixelSize: 13
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            text: "T3"
            color: Theme.muted
            font.family: Theme.mono
            font.pixelSize: Theme.textXs
            font.letterSpacing: 1
        }
        Text {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, 260)
            text: root.held.title
            color: Theme.ink
            font.family: Theme.sans
            font.pixelSize: 12
            elide: Text.ElideRight
        }
    }

    TapHandler {
        onTapped: {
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
