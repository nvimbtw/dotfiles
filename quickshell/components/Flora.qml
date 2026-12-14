import QtQuick
import Quickshell
import Quickshell.Io
import ".."

// Stop-motion playback of a sprig drawn by tools/flora.py. Every frame is
// loaded up front and only its visibility flips, so a step is a hard cut —
// paper laid down, never a crossfade. `play()` unfurls from bare stem;
// `fold()` runs it backwards (quicker) and `rest()` jumps to the open frame.
Item {
    id: root

    property string collection: "flora"
    property string name: "sprig"
    property int stepMs: Theme.stepMs
    property int frame: 0
    property int direction: 1
    property real delay: 0

    readonly property string directory: Quickshell.shellDir + "/assets/" + collection + "/"
    readonly property string base: directory + name + "/"
    readonly property var manifest: {
        try {
            return JSON.parse(manifestFile.text())[name] ?? ({ frames: 1, width: 160, height: 260 });
        } catch (e) {
            return { frames: 1, width: 160, height: 260 };
        }
    }
    readonly property int frames: manifest.frames
    readonly property bool open: frame === frames - 1

    implicitWidth: manifest.width
    implicitHeight: manifest.height

    function play() {
        ticker.stop();
        direction = 1;
        frame = 0;
        delayTimer.restart();
    }
    function fold() {
        direction = -1;
        delayTimer.stop();
        ticker.restart();
    }
    function rest() {
        delayTimer.stop();
        ticker.stop();
        frame = frames - 1;
    }

    FileView {
        id: manifestFile
        path: root.directory + "manifest.json"
        blockLoading: true
    }

    Timer {
        id: delayTimer
        interval: Math.max(1, root.delay)
        onTriggered: ticker.restart()
    }

    Timer {
        id: ticker
        interval: root.direction > 0 ? root.stepMs : Math.round(root.stepMs * 0.6)
        repeat: true
        onTriggered: {
            const next = root.frame + root.direction;
            if (next < 0 || next >= root.frames) {
                stop();
                return;
            }
            root.frame = next;
        }
    }

    Repeater {
        model: root.frames
        Image {
            required property int index
            anchors.fill: parent
            source: root.base + String(index).padStart(2, "0") + ".svg"
            sourceSize: Qt.size(root.width * 2, root.height * 2)
            fillMode: Image.PreserveAspectFit
            visible: index === root.frame
            smooth: true
            asynchronous: false
        }
    }
}
