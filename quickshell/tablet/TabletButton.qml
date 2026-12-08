import QtQuick
import ".."

Rectangle {
    id: button

    required property string label
    property bool selected: false
    property bool danger: false
    property bool alignLeft: false
    property bool folio: false
    property string detail: ""
    property string accessibleLabel: label
    signal tapped

    implicitHeight: 44
    implicitWidth: Math.max(44, caption.implicitWidth + 26)
    radius: Theme.pageRadius
    color: tap.pressed || hover.hovered ? Theme.raised : "transparent"
    opacity: enabled ? 1 : 0.45

    Accessible.role: Accessible.Button
    Accessible.name: accessibleLabel
    Accessible.onPressAction: if (enabled) tapped()

    Text {
        id: caption
        width: Math.min(implicitWidth, parent.width - 18)
        x: button.alignLeft ? 12 : (parent.width - width) / 2
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: button.detail ? 7 : 0
        text: button.label
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: button.danger ? Theme.red : button.selected ? Theme.primary : button.alignLeft ? Theme.ink : Theme.inkDim
        font.family: button.folio ? Theme.serif : button.alignLeft ? Theme.sans : Theme.mono
        font.pixelSize: button.folio ? Theme.textXl : button.alignLeft ? Theme.textLg : Theme.textMd
    }

    Text {
        visible: !!button.detail
        x: caption.x
        width: parent.width - x - 8
        anchors.bottom: caption.top
        anchors.bottomMargin: 2
        text: button.detail.toUpperCase()
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: Theme.muted
        font.family: Theme.mono
        font.pixelSize: Theme.textXs
        font.letterSpacing: 0.9
    }

    Rectangle {
        visible: button.selected
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(parent.width - 12, caption.width + 8)
        height: 1
        color: Theme.primary
    }

    HoverHandler { id: hover }
    TapHandler {
        id: tap
        onTapped: button.tapped()
    }
}
