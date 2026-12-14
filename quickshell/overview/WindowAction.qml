import QtQuick

// Use the original client handle from the start of the drag. Cross-card
// coordinates are mapped through the page's animated scale.
MouseArea {
    id: action
    required property var client
    required property var overview
    property bool movable: true
    property point start
    property var pressedClient
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: pressed && movable ? Qt.ClosedHandCursor : Qt.PointingHandCursor
    onPressed: mouse => {
        start = Qt.point(mouse.x, mouse.y);
        pressedClient = client;
    }
    onPositionChanged: mouse => {
        if (!pressed || !movable || !pressedClient) return;
        if (overview.dragging || Math.hypot(mouse.x-start.x,mouse.y-start.y)>7)
            overview.drag(pressedClient, mapToItem(overview,mouse.x,mouse.y));
    }
    onReleased: {
        if (overview.dragging) overview.drop();
        else if (containsMouse && pressedClient) overview.openWindow(pressedClient);
        pressedClient = null;
    }
    onCanceled: {
        pressedClient = null;
        overview.cancelDrag();
    }
}
