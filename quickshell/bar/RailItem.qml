import QtQuick
import ".."

// icon, then a value that slides out when it has something to say
Item {
    id: root

    property string icon
    property string label
    property string detail
    property color tone: Theme.primary      // the icon
    property color labelTone: Theme.ink     // the value
    property bool reveal: false
    property int hitWidth: 0
    property int hitHeight: 20

    signal clicked

    implicitHeight: hitHeight
    implicitWidth: Math.max(hitWidth, glyph.implicitWidth + (reveal && label ? 8 + value.implicitWidth : 0))
    clip: true

    Behavior on implicitWidth {
        NumberAnimation {
            duration: Theme.base
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Theme.arrive
        }
    }

    Text {
        id: glyph
        x: root.hitWidth > 0 && !root.reveal ? (parent.width - width) / 2 : 0
        anchors.verticalCenter: parent.verticalCenter
        text: root.icon
        color: root.tone
        font.family: Theme.icons
        font.pixelSize: Theme.textLg
        Behavior on color {
            ColorAnimation {
                duration: Theme.base
            }
        }
    }

    Text {
        id: value
        anchors {
            left: glyph.right
            leftMargin: 8
            verticalCenter: parent.verticalCenter
        }
        text: root.label + (root.detail ? "  " + root.detail : "")
        color: root.labelTone
        opacity: root.reveal ? 1 : 0
        font.family: Theme.mono
        font.pixelSize: Theme.textSm
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.fast
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
