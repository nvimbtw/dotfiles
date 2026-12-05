import QtQuick
import "../services"
import "../components"
import ".."

// Dictation, stage by stage — the label the bridge publishes, each with its
// own small sign:
//
//   Listening      your voice, live (scrolling level trace, leaf)
//   Transcribing   three dots breathing in sequence (sand)
//   Polishing      ditto
//   Pasting        ditto
//   Pasted         ✓ (leaf), briefly
//   No speech      — (muted), briefly
//   Failed         ! (red), briefly
//
// The capsule springs to each label's width; the words cross-fade.
IslandView {
    id: root

    readonly property string stage: (Modes.current?.source === "dictation" ? Modes.current.label : "") || held
    property string held: "Listening"
    Connections {
        target: Modes
        function onCurrentChanged() {
            if (Modes.current?.source === "dictation" && Modes.current.label)
                root.held = Modes.current.label;
        }
    }

    readonly property string phase: {
        const s = stage.toLowerCase();
        if (s.startsWith("listen"))
            return "listening";
        if (s.startsWith("pasted") || s.startsWith("done"))
            return "done";
        if (s.startsWith("no speech") || s.startsWith("empty"))
            return "empty";
        if (s.startsWith("fail") || s.startsWith("error"))
            return "failed";
        return "working";   // transcribing, polishing, pasting
    }
    readonly property color tone: phase === "listening" || phase === "done" ? Theme.leaf : phase === "working" ? Theme.sand : phase === "failed" ? Theme.red : Theme.muted

    implicitWidth: row.implicitWidth + 30
    implicitHeight: 22

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 9

        Item {
            anchors.verticalCenter: parent.verticalCenter
            width: root.phase === "listening" ? bars.width : 16
            height: 14

            LevelBars {
                id: bars
                anchors.centerIn: parent
                visible: root.phase === "listening"
                live: root.active && root.phase === "listening"
                color: root.tone
            }

            // working: three dots breathing one after another
            Row {
                anchors.centerIn: parent
                visible: root.phase === "working"
                spacing: 3
                Repeater {
                    model: 3
                    Rectangle {
                        required property int index
                        width: 4
                        height: 4
                        radius: 2
                        color: root.tone
                        opacity: 0.3
                        SequentialAnimation on opacity {
                            running: root.active && root.phase === "working"
                            loops: Animation.Infinite
                            PauseAnimation {
                                duration: index * 160
                            }
                            NumberAnimation {
                                to: 1
                                duration: 260
                                easing.type: Easing.OutCubic
                            }
                            NumberAnimation {
                                to: 0.3
                                duration: 380
                                easing.type: Easing.InCubic
                            }
                            PauseAnimation {
                                duration: (2 - index) * 160
                            }
                        }
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                visible: root.phase === "done" || root.phase === "failed" || root.phase === "empty"
                text: root.phase === "done" ? "󰄬" : root.phase === "failed" ? "󰀦" : "—"
                color: root.tone
                font.family: Theme.icons
                font.pixelSize: 13
            }
        }

        Text {
            id: word
            anchors.verticalCenter: parent.verticalCenter
            text: root.stage
            color: root.phase === "listening" ? Theme.ink : Theme.inkDim
            font.family: Theme.sans
            font.pixelSize: 12
            Behavior on text {
                SequentialAnimation {
                    NumberAnimation {
                        target: word
                        property: "opacity"
                        to: 0
                        duration: 70
                    }
                    PropertyAction {}
                    NumberAnimation {
                        target: word
                        property: "opacity"
                        to: 1
                        duration: 140
                    }
                }
            }
        }
    }
}
