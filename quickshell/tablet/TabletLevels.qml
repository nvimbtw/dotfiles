import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic as Controls
import "../services"
import ".."

ColumnLayout {
    spacing: 8

    LevelControl {
        label: "Brightness"
        level: Brightness.percent
        from: 5
        applyOnRelease: true
        onAdjusted: amount => Brightness.set(amount)
    }
    LevelControl {
        label: "Volume"
        level: Audio.muted ? 0 : Audio.percent
        enabled: Audio.ready
        onAdjusted: amount => Audio.setVolume(amount / 100)
    }

    component LevelControl: ColumnLayout {
        id: control

        required property string label
        required property int level
        property int from: 0
        property bool applyOnRelease: false
        signal adjusted(int amount)

        Layout.fillWidth: true
        spacing: 0

        RowLayout {
            Layout.fillWidth: true
            Text {
                Layout.fillWidth: true
                text: control.label
                font.family: Theme.sans
                font.pixelSize: Theme.textLg
                color: Theme.ink
            }
            Text {
                text: Math.round(slider.value) + "%"
                font.family: Theme.mono
                font.pixelSize: Theme.textMd
                color: Theme.inkDim
            }
        }

        Controls.Slider {
            id: slider
            Layout.fillWidth: true
            Layout.preferredHeight: 44
            from: control.from
            to: 100
            stepSize: 1
            value: control.level
            Accessible.name: control.label
            onMoved: if (!control.applyOnRelease || !pressed) control.adjusted(Math.round(value))
            onPressedChanged: if (!pressed && control.applyOnRelease) control.adjusted(Math.round(value))

            background: Rectangle {
                x: slider.leftPadding
                y: (slider.height - height) / 2
                width: slider.availableWidth
                height: 4
                radius: 2
                color: Theme.sunk
                Rectangle {
                    width: slider.visualPosition * parent.width
                    height: parent.height
                    radius: parent.radius
                    color: Theme.primary
                }
            }

            handle: Rectangle {
                x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
                y: (slider.height - height) / 2
                width: 22
                height: 22
                radius: 11
                color: slider.pressed ? Theme.primary : Theme.raised
                border.width: 1
                border.color: Theme.primary
            }
        }
    }
}
