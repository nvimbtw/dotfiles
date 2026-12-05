import QtQuick
import ".."

// Music keeping time: four short bars that lean up and down while playing.
Row {
    id: bars
    property bool playing: true
    property color color: Theme.leaf
    property int count: 4
    spacing: 2.5
    height: 12

    Repeater {
        model: bars.count
        Rectangle {
            required property int index
            width: 2
            radius: 1
            anchors.verticalCenter: parent.verticalCenter
            color: bars.color
            height: 4
            SequentialAnimation on height {
                running: bars.playing && bars.visible
                loops: Animation.Infinite
                PauseAnimation {
                    duration: 120 * index
                }
                NumberAnimation {
                    to: 10 + 2 * (index % 2)
                    duration: 300 + 70 * index
                    easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    to: 3
                    duration: 340 + 50 * index
                    easing.type: Easing.InOutSine
                }
            }
        }
    }
}
