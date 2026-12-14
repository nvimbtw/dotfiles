import QtQuick
import ".."

Item {
    id: pad

    required property bool menuOpen
    required property int stripWidth
    property bool hasNext: true
    property bool hasPrevious: true
    signal step(int direction)
    signal toggleMenu
    signal move(int delta)
    signal enter
    signal back
    signal choose

    // Use the surface's fixed right edge as the reference. Expanding the
    // menu under a held thumb must never count as a horizontal swipe.
    width: menuOpen ? 124 : stripWidth
    height: 140
    readonly property int threshold: 26
    property string axis: ""
    property real travel: 0
    property real lastStep: 0
    property bool held: false
    readonly property bool canStep: travel < 0 ? hasNext : hasPrevious
    readonly property bool armed: axis === "vertical" && !menuOpen && canStep && Math.abs(travel) >= threshold

    function resetDrag() {
        axis = "";
        travel = 0;
        lastStep = 0;
    }

    function track(dx, dy) {
        if (!axis) {
            if (Math.max(Math.abs(dx), Math.abs(dy)) < 10)
                return;
            axis = Math.abs(dx) > Math.abs(dy) ? "horizontal" : "vertical";
        }
        travel = axis === "vertical" ? dy : dx;
        if (menuOpen && axis === "vertical") {
            // Keep each detent until a full step in either direction.
            const delta = Math.trunc((travel - lastStep) / 28);
            if (delta) {
                lastStep += delta * 28;
                move(delta);
            }
        }
    }

    function releaseDrag() {
        if (menuOpen) {
            if (axis === "horizontal" && Math.abs(travel) >= 20) {
                if (travel > 0)
                    enter();
                else
                    back();
            }
        } else if (armed && !held) {
            step(travel < 0 ? 1 : -1);
        }
    }

    onEnabledChanged: if (!enabled) resetDrag()
    onVisibleChanged: if (!visible) resetDrag()

    Accessible.role: Accessible.Slider
    Accessible.name: menuOpen ? "App actions" : "Switch workspaces"
    Accessible.description: menuOpen ? "Swipe to highlight, tap to choose, swipe left to go back" : "Swipe up or down, or hold for app actions"
    Accessible.onPressAction: if (enabled) menuOpen ? choose() : toggleMenu()
    Accessible.onIncreaseAction: if (enabled) menuOpen ? move(1) : step(1)
    Accessible.onDecreaseAction: if (enabled) menuOpen ? move(-1) : step(-1)

    Rectangle {
        id: thumb
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        width: pad.width - 24
        height: 111
        radius: 5
        color: Theme.raised
        border.color: Theme.hairline
        Behavior on width { NumberAnimation { duration: Theme.base; easing.type: Easing.OutCubic } }

        // Reveal whole columns from the right, with the same inset on both
        // sides at rest. The dot grid stays still as the menu opens.
        Item {
            anchors.fill: parent
            anchors.margins: 5
            clip: true

            Canvas {
                id: dots
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: 90
                height: 93
                property color ink: Theme.inkDim
                property color shade: Theme.edgeStrong
                onInkChanged: requestPaint()
                onShadeChanged: requestPaint()
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    for (let row = 0; row < 24; ++row) {
                        for (let col = 0; col < 30; ++col) {
                            const i = row * 30 + col;
                            ctx.fillStyle = i % 4 === 0 ? ink : shade;
                            ctx.globalAlpha = 0.18 + (i * 7 % 5) * 0.08;
                            ctx.fillRect(col * 3 + row % 2, row * 4, i % 7 === 0 ? 2 : 1, 1);
                        }
                    }
                }
            }

            // Only redraw the lit dots on motion. The underlying ink is static.
            Canvas {
                id: glint
                anchors.fill: dots
                property color light: Theme.primary
                property color accent: Theme.sand
                opacity: drag.active || contact.active ? 1 : hover.hovered ? 0.55 : 0
                property point spot: Qt.point(width / 2, height / 2)

                Behavior on opacity { NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic } }
                Binding {
                    target: glint
                    property: "spot"
                    when: drag.active || contact.active || hover.hovered
                    value: glint.mapFromItem(null, drag.active ? drag.centroid.scenePosition
                        : contact.active ? contact.point.scenePosition : hover.point.scenePosition)
                    restoreMode: Binding.RestoreNone
                }
                onSpotChanged: requestPaint()
                onLightChanged: requestPaint()
                onAccentChanged: requestPaint()
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);
                    const cx = spot.x, cy = spot.y;
                    for (let row = 0; row < 24; ++row) {
                        const dy = row * 4 + 0.5 - cy;
                        if (Math.abs(dy) >= 30)
                            continue;
                        for (let col = 0; col < 30; ++col) {
                            const x = col * 3 + row % 2;
                            const w = (row * 30 + col) % 7 === 0 ? 2 : 1;
                            const falloff = 1 - Math.hypot(x + w / 2 - cx, dy) / 30;
                            if (falloff > 0) {
                                // A few grains catch warm light as the finger passes.
                                const spark = (row * 11 + col * 7) % 17 === 0;
                                ctx.fillStyle = spark ? accent : light;
                                ctx.globalAlpha = spark ? falloff : falloff * falloff;
                                ctx.fillRect(x, row * 4, w, 1);
                            }
                        }
                    }
                }
            }
        }
    }

    PointHandler { id: contact }
    HoverHandler { id: hover; cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor }
    TapHandler {
        id: tap
        longPressThreshold: 0.42
        onPressedChanged: if (pressed) pad.held = false
        onLongPressed: {
            pad.held = true;
            pad.toggleMenu();
        }
        onTapped: if (pad.menuOpen && !pad.held) pad.choose()
    }
    WheelHandler {
        enabled: pad.menuOpen
        orientation: Qt.Vertical
        onWheel: event => pad.move(event.angleDelta.y > 0 ? -1 : 1)
    }
    WheelHandler {
        enabled: pad.menuOpen
        orientation: Qt.Horizontal
        onWheel: event => event.angleDelta.x > 0 ? pad.enter() : pad.back()
    }
    DragHandler {
        id: drag
        target: null
        dragThreshold: 9
        onActiveTranslationChanged: if (active) pad.track(activeTranslation.x, activeTranslation.y)
        onGrabChanged: (transition, point) => {
            if (transition === PointerDevice.UngrabExclusive) {
                // Fast flicks can be coalesced into the grab and release,
                // with no intervening activeTranslationChanged signal.
                pad.track(point.scenePosition.x - point.scenePressPosition.x,
                          point.scenePosition.y - point.scenePressPosition.y);
                pad.releaseDrag();
            }
            if (transition === PointerDevice.UngrabExclusive || transition === PointerDevice.CancelGrabExclusive)
                pad.resetDrag();
        }
    }
}
