import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import "../services"
import "../components"
import ".."

// The island: one dark capsule in the middle of the bar that every
// transient thing grows out of. Exactly one view is on it at a time; the
// shape springs between their sizes (mass, not a curve — a retarget mid-
// flight keeps its velocity) and the content cross-fades a beat behind, so
// the container always arrives before what it holds.
//
// Priority, first match wins:
//   launcher · player · timer card · toast · screenshot · timer done ·
//   agent (T3 Code) · osd · privacy · mode · buds-arrived · layout · timer ·
//   media · buds · idle
Item {
    id: island

    property bool launcherOpen: false
    property string finderMode: "apps"   // apps | windows | pick
    property bool playerOpen: false
    property bool timerOpen: false
    property string osdKind: ""          // "volume" | "brightness" | ""
    property bool budsNews: false        // a device just connected
    property bool privacyNews: false     // something just started listening/watching
    property bool privacyPeek: false     // the pointer is on the privacy dots
    readonly property bool expanded: kind === "launcher" || kind === "player" || kind === "toast" || kind === "timerCard" || kind === "timerDone" || kind === "shot"
    readonly property bool wantsKeyboard: kind === "launcher"

    readonly property string kind: {
        if (launcherOpen)
            return "launcher";
        if (playerOpen)
            return "player";
        if (timerOpen && Timers.active)
            return "timerCard";
        if (Notifs.toast)
            return "toast";
        if (Notifs.shot)
            return "shot";
        if (Timers.done)
            return "timerDone";
        if (Notifs.agent)
            return "agent";
        if (osdKind)
            return "osd";
        if (Modes.current?.source === "dictation")
            return "dictation";
        if ((privacyNews || privacyPeek) && Privacy.any)
            return "privacy";
        if (Modes.current)
            return "mode";
        if (budsNews)
            return "budsNews";
        if (!Keyboard.english)
            return "layout";
        if (Timers.active)
            return "timer";
        if (Media.playing)
            return "media";
        if (Buds.connected)
            return "buds";
        return "idle";
    }

    readonly property var views: ({
            idle: idleView,
            media: mediaView,
            mode: modeView,
            layout: layoutView,
            dictation: dictationView,
            shot: shotView,
            agent: agentView,
            privacy: privacyView,
            timer: timerView,
            timerCard: timerCardView,
            timerDone: timerDoneView,
            buds: budsView,
            budsNews: budsNewsView,
            osd: osdView,
            toast: toastView,
            player: playerView,
            launcher: launcherView
        })
    readonly property Item view: views[kind]

    readonly property bool compact: !expanded
    readonly property real lift: compact && hover.hovered ? 6 : 0

    // the shape's target; the shape itself springs toward it
    readonly property real targetW: view.implicitWidth + lift
    readonly property real targetH: view.implicitHeight + (compact && hover.hovered ? 2 : 0)

    width: shape.width
    height: shape.height

    // ── the split ────────────────────────────────────────────────────────
    // Two live things at once (a timer and music; a mode or another
    // keyboard layout over either) and the island splits, the way Apple's
    // does: the main pill keeps the higher one, and the other drops into a
    // round bubble beside it — its minimal form, a ring or the bars.
    readonly property string bubbleKind: {
        if (expanded)
            return "";
        const live = [];
        if (Timers.active)
            live.push("timer");
        if (Media.playing)
            live.push("media");
        const rest = live.filter(k => k !== kind);
        if (["mode", "dictation", "layout", "timer", "budsNews"].indexOf(kind) >= 0 && rest.length)
            return rest[0];
        return "";
    }
    property alias bubble: bubbleItem
    property alias dots: dotsItem

    // ── privacy dots ─────────────────────────────────────────────────────
    // Apple's green / orange dots, on the pill's left (the bubble owns the
    // right): leaf = camera, terracotta = microphone, blue = screen. They
    // stay whatever the island is showing; hover them to see who.
    Row {
        id: dotsItem
        readonly property bool shown: Privacy.any && !island.expanded
        spacing: 4
        height: 22
        x: shape.x - width - (shown ? 9 : 0)
        y: 0
        opacity: shown ? 1 : 0
        visible: opacity > 0.01
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.base
            }
        }
        Repeater {
            model: [
                { on: Privacy.cam, c: Theme.leaf },
                { on: Privacy.mic, c: Theme.terracotta },
                { on: Privacy.screen, c: Theme.primary }
            ].filter(d => d.on)
            Rectangle {
                required property var modelData
                anchors.verticalCenter: parent.verticalCenter
                width: 7
                height: 7
                radius: 4
                color: modelData.c
            }
        }
        HoverHandler {
            onHoveredChanged: island.privacyPeek = hovered
        }
    }

    function closeAll() {
        launcherOpen = false;
        playerOpen = false;
        timerOpen = false;
        Media.pinned = null;
    }
    function toggleLauncher(mode) {
        mode = mode || "apps";
        playerOpen = false;
        if (launcherOpen && finderMode === mode && mode !== "pick") {
            launcherOpen = false;
            return;
        }
        if (launcherOpen && finderMode !== mode) {
            // switching lists: fold and regrow so the field resets
            launcherOpen = false;
        }
        finderMode = mode;
        if (launcherOpen)
            launcherView.reset();   // a new menu replaced the open one
        launcherOpen = true;
    }
    function togglePlayer() {
        launcherOpen = false;
        playerOpen = !playerOpen;
        Media.pinned = playerOpen ? Media.player : null;
    }
    function showOsd(k) {
        osdKind = k;
        osdTimer.restart();
    }

    Timer {
        id: osdTimer
        interval: 1400
        onTriggered: island.osdKind = ""
    }

    // a script asked for a choice (marble-menu)
    Connections {
        target: Picker
        function onOpened() {
            island.toggleLauncher("pick");
        }
    }

    Connections {
        target: Timers
        function onActiveChanged() {
            if (!Timers.active)
                island.timerOpen = false;
        }
    }

    // screenshots tuck away; finished threads too — a thread that needs you
    // stays until you go to T3 Code (or the notification is dismissed)
    Timer {
        interval: 4500
        running: Notifs.shot !== null
        onTriggered: Notifs.clearShot()
    }
    Timer {
        id: agentTimer
        interval: 5500
        running: Notifs.agent !== null && Notifs.agent.state !== "input"
        onTriggered: Notifs.clearAgent()
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "activewindow" && event.data.startsWith("com.t3tools.T3Code") && Notifs.agent)
                Notifs.clearAgent();
        }
    }
    Connections {
        target: Notifs.agent?.n ?? null
        function onClosed() {
            Notifs.clearAgent();
        }
    }

    Timer {
        id: privacyTimer
        interval: 2600
        onTriggered: island.privacyNews = false
    }
    Connections {
        target: Privacy
        function onStarted(what) {
            island.privacyNews = true;
            privacyTimer.restart();
        }
    }

    Timer {
        id: budsTimer
        interval: 3200
        onTriggered: island.budsNews = false
    }
    Connections {
        target: Buds
        function onArrived() {
            island.budsNews = true;
            budsTimer.restart();
        }
    }

    Connections {
        target: Audio
        function onChanged() {
            island.showOsd("volume");
        }
    }
    Connections {
        target: Brightness
        function onChanged() {
            island.showOsd("brightness");
        }
    }

    // ── the shape ────────────────────────────────────────────────────────
    // A soft shadow only once it has left the bar and lies over windows.
    RectangularShadow {
        anchors.fill: shape
        radius: shape.radius
        blur: 28
        spread: 0
        offset: Qt.vector2d(0, 8)
        color: Theme.alpha("#000000", 0.55)
        opacity: island.expanded ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.base
            }
        }
    }

    Rectangle {
        id: bubbleItem
        readonly property bool shown: island.bubbleKind !== ""
        property string showing: "timer"
        Connections {
            target: island
            function onBubbleKindChanged() {
                if (island.bubbleKind)
                    bubbleItem.showing = island.bubbleKind;
            }
        }
        width: 22
        height: 22
        radius: 11
        y: 0
        // Glued to the pill's right edge — the edge itself springs, so the
        // bubble rides it exactly instead of chasing it with a second spring
        // (which is what made it wander after the island expanded). Only the
        // emerge offset animates: out of the pill's end, into its place.
        property real emerge: shown ? 0 : -(width + 6)
        x: shape.x + shape.width + 6 + emerge
        opacity: shown ? 1 : 0
        scale: shown ? 1 : 0.6
        visible: opacity > 0.01
        color: Theme.island
        border.width: 1
        border.color: Theme.alpha(Theme.hairline, 0.35)
        Behavior on emerge {
            SpringAnimation {
                spring: Theme.springK
                damping: Theme.springDamping + 0.08
                epsilon: 0.3
            }
        }
        Behavior on opacity {
            NumberAnimation {
                duration: Theme.base
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: Theme.slow
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.arrive
            }
        }

        Ring {
            visible: bubbleItem.showing === "timer"
            anchors.centerIn: parent
            progress: Timers.progress
            color: Timers.closing ? Theme.terracotta : Timers.paused ? Theme.muted : Theme.sand
        }
        Bars {
            visible: bubbleItem.showing === "media"
            anchors.centerIn: parent
            count: 3
            playing: bubbleItem.shown && Media.playing
        }

        TapHandler {
            onTapped: {
                if (bubbleItem.showing === "timer")
                    island.timerOpen = true;
                else
                    island.togglePlayer();
            }
        }
    }

    Rectangle {
        id: shape
        anchors.horizontalCenter: parent.horizontalCenter
        y: 0
        width: island.targetW
        height: island.targetH
        radius: Math.min(height / 2, 22)
        color: Theme.island
        border.width: 1
        border.color: island.expanded ? Theme.alpha(Theme.hairline, 0.7) : Theme.alpha(Theme.hairline, 0.35)
        clip: true

        Behavior on width {
            SpringAnimation {
                spring: Theme.springK
                damping: Theme.springDamping
                epsilon: 0.3
            }
        }
        Behavior on height {
            SpringAnimation {
                spring: Theme.springK
                damping: Theme.springDamping + 0.06
                epsilon: 0.3
            }
        }

        HoverHandler {
            id: hover
        }

        WheelHandler {
            enabled: island.compact
            onWheel: event => Audio.setVolume(Audio.volume + (event.angleDelta.y > 0 ? 0.03 : -0.03))
        }

        TapHandler {
            enabled: island.compact
            onTapped: {
                if (island.kind === "layout")
                    Keyboard.next();
                else if (island.kind === "timer")
                    island.timerOpen = true;
                else if (Media.active)
                    island.togglePlayer();
                else
                    island.toggleLauncher();
            }
        }

        // Every view is laid out at its own size and centred at the top; the
        // shape crops it while it grows.
        IdleView {
            id: idleView
            active: island.kind === "idle"
        }
        MediaChip {
            id: mediaView
            showMark: island.bubbleKind === ""
            active: island.kind === "media"
        }
        ModeChip {
            id: modeView
            active: island.kind === "mode"
        }
        BudsChip {
            id: budsView
            showMark: island.bubbleKind === ""
            active: island.kind === "buds"
        }
        BudsNews {
            id: budsNewsView
            active: island.kind === "budsNews"
        }
        TimerChip {
            id: timerView
            showMark: false   // a timer is always just ring + time
            active: island.kind === "timer"
        }
        TimerCard {
            id: timerCardView
            active: island.kind === "timerCard"
            onCloseRequested: island.timerOpen = false
        }
        TimerCard {
            id: timerDoneView
            ringing: true
            active: island.kind === "timerDone"
        }
        ShotCard {
            id: shotView
            active: island.kind === "shot"
        }
        AgentChip {
            id: agentView
            active: island.kind === "agent"
        }
        PrivacyChip {
            id: privacyView
            active: island.kind === "privacy"
        }
        DictationChip {
            id: dictationView
            active: island.kind === "dictation"
        }
        LayoutChip {
            id: layoutView
            showMark: island.bubbleKind === ""
            active: island.kind === "layout"
        }
        OsdChip {
            id: osdView
            active: island.kind === "osd"
            kind: island.osdKind
        }
        ToastCard {
            id: toastView
            active: island.kind === "toast"
        }
        PlayerCard {
            id: playerView
            active: island.kind === "player"
            onCloseRequested: island.togglePlayer()
        }
        Finder {
            id: launcherView
            mode: island.finderMode
            active: island.kind === "launcher"
            onCloseRequested: island.launcherOpen = false
        }
    }
}
