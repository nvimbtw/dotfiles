import QtQuick
import ".."

// A word you can press: no box, the ink brightens and a hairline appears.
Item {
    id: root
    property string text
    property color tone: Theme.inkDim
    signal clicked

    baselineOffset: label.y + label.baselineOffset
    implicitWidth: label.implicitWidth
    implicitHeight: label.implicitHeight + 4

    Text {
        id: label
        anchors.centerIn: parent
        text: root.text
        color: area.containsMouse ? Theme.ink : root.tone
        font.family: Theme.mono
        font.pixelSize: Theme.textSm
        Behavior on color {
            ColorAnimation {
                duration: Theme.fast
            }
        }
    }
    Rectangle {
        anchors.top: label.bottom
        anchors.topMargin: 1
        width: area.containsMouse ? label.width : 0
        height: 1
        color: Theme.ink
        Behavior on width {
            NumberAnimation {
                duration: Theme.base
                easing.type: Easing.OutCubic
            }
        }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        anchors.margins: -4
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
