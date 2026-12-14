import QtQuick
import Quickshell.Wayland
import ".."

// One frame per presentation. The overview's loader destroys all captures
// on dismissal, including the ones for hidden members of a stack.
Rectangle {
    id: preview
    required property var client
    color: Theme.frame
    clip: true
    Text {
        anchors.centerIn: parent
        visible: !copy.hasContent
        text: preview.client?.lastIpcObject?.class?.split(".").pop() || "Window"
        font.family: Theme.sans
        font.pixelSize: 14
        color: Theme.inkDim
    }
    ScreencopyView {
        id: copy
        anchors.fill: parent
        captureSource: preview.client?.wayland ?? null
        live: false
        paintCursor: false
    }
}
