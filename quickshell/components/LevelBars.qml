import QtQuick
import Quickshell.Services.Pipewire
import ".."

// The microphone, live: a short scrolling trace of its level, newest on the
// right. Reads PipeWire's peak meter on the default source only while shown.
Row {
    id: bars
    property bool live: true
    property int count: 7
    property color color: Theme.leaf
    property var history: Array(count).fill(0)
    spacing: 2
    height: 14

    PwNodePeakMonitor {
        id: meter
        node: Pipewire.defaultAudioSource
        enabled: bars.live && bars.visible
    }
    PwObjectTracker {
        objects: [Pipewire.defaultAudioSource]
    }
    Timer {
        interval: 55
        repeat: true
        running: meter.enabled
        onTriggered: {
            // perceptual-ish: lift quiet speech, cap shouts
            const v = Math.min(1, Math.pow(Math.max(0, meter.peak), 0.5) * 1.3);
            const h = bars.history.slice(1);
            h.push(v);
            bars.history = h;
        }
    }

    Repeater {
        model: bars.count
        Rectangle {
            required property int index
            width: 2
            radius: 1
            anchors.verticalCenter: parent.verticalCenter
            color: bars.color
            opacity: 0.45 + 0.55 * (index + 1) / bars.count
            height: 3 + 11 * (bars.history[index] ?? 0)
            Behavior on height {
                NumberAnimation {
                    duration: 60
                }
            }
        }
    }
}
