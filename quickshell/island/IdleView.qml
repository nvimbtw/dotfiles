import QtQuick
import "../components"
import ".."

// At rest: the mark — a small paper blossom that opens, petal by petal,
// every time the island comes back to rest.
IslandView {
    id: root
    implicitWidth: 46
    implicitHeight: 22

    Flora {
        id: mark
        name: "blossom"
        anchors.centerIn: parent
        width: 19
        height: 19
        stepMs: 60
        Component.onCompleted: rest()
    }

    onActiveChanged: if (active) mark.play()
}
