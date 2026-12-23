import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import "../services"
import "../components"
import "../tablet"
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

    property bool showTabletStatus: false
    property bool tabletLayout: false
    property real availableHeight: 520
    property real availableWidth: 580
    property alias finder: launcherView
    property bool contextOpen: false
    property alias contextMenu: contextView
    property bool launcherOpen: false
    property string finderMode: "apps"   // Finder.qml lists them
    property bool playerOpen: false
    property bool timerOpen: false
    property string osdKind: ""          // "volume" | "brightness" | ""
    property bool budsNews: false        // a device just connected
    property bool privacyNews: false     // something just started listening/watching
    property bool privacyPeek: false     // the pointer is on the privacy dots
    readonly property bool expanded: kind === "guide" || kind === "switcher" || kind === "context" || kind === "launcher" || kind === "player" || kind === "toast" || kind === "timerCard" || kind === "timerDone" || kind === "shot" || (kind === "tablet" && Tablet.destination > 0)
    readonly property bool wantsKeyboard: kind === "launcher"

    readonly property var candidates: [
        [Timers.done, "timerDone", 3],
        [Notifs.agent, "agent", Notifs.agent?.state === "input" || Notifs.agent?.state === "failed" ? 3 : 2],
        [Activity.phase, "hdmi", Activity.phase === "confirm" ? 3 : 2],
        [Activity.dockerAlert, "docker", Activity.dockerAlert?.failed ? 3 : 2],
        [Activity.git, "git", Activity.git?.failed ? 3 : 2],
        [Notifs.toast, "toast", 2], [Notifs.shot, "shot", 2], [osdKind, "osd", 2],
        [(privacyNews || privacyPeek) && Privacy.any, "privacy", 2],
        [Modes.current, Modes.current?.source === "dictation" ? "dictation" : "mode", 2],
        [budsNews, "budsNews", 2], [!Tablet.active && !Keyboard.english, "layout", 1],
        [Timers.active, "timer", 1], [Media.playing, "media", 1], [Buds.connected, "buds", 1]
    ].filter(entry => !!entry[0])
    readonly property var peers: {
        const highest = Math.max(0, ...candidates.map(entry => entry[2]));
        return candidates.filter(entry => entry[2] === highest).map(entry => entry[1]);
    }
    property string preferred: ""
    onPeersChanged: {
        if (!peers.includes(preferred)) preferred = peers[0] ?? "";
    }
    readonly property string control: guideView.page !== "off" && !Tablet.locked && !launcherOpen && !contextOpen ? "guide" : stackView.showing ? "switcher" : contextOpen ? "context" : launcherOpen ? "launcher" : playerOpen ? "player"
        : timerOpen && Timers.active ? "timerCard"
        : ["choice", "applying", "confirm"].includes(Activity.phase) ? "hdmi" : ""
    readonly property string kind: control || (Desktops.message && !Tablet.locked ? "sessionNotice" : "") || (Projects.offered && !Tablet.locked ? "offer" : "") || (showTabletStatus && !Tablet.locked && Tablet.message ? "tablet" : "")
        || (peers.includes(preferred) ? preferred : peers[0]) || "idle"
    Binding {
        target: Tablet
        property: "presented"
        when: island.showTabletStatus
        value: island.kind === "tablet"
    }
    Connections {
        target: Tablet
        enabled: island.showTabletStatus
        function onMessageChanged() {
            if (island.kind === "tablet")
                Tablet.displayed();
        }
    }

    readonly property string gitGlyph: ({
        commit: "\ueafc", push: "\ueb41", "force-push": "\ueb3f", pull: "\ueb40",
        merge: "\ueafe", switch: "\uf418", checkout: "\uf418", clone: "\ueb3e",
        "pr-open": "\uea64", "pr-draft": "\uebdb", "pr-merged": "\uf419", "pr-closed": "\uebda",
        rebase: "\ueafd", "cherry-pick": "\ue29b", revert: "\ueae2"
    })[Activity.git?.operation] ?? "\uf418"

    readonly property var views: ({
            sessionNotice: sessionNoticeView,
            offer: offerView,
            guide: guideView,
            switcher: stackView,
            tablet: tabletView,
            context: contextView,
            hdmi: hdmiView, docker: dockerView, git: gitView,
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
    readonly property real lift: compact && kind !== "tablet" && hover.hovered ? 6 : 0

    // the shape's target; the shape itself springs toward it
    readonly property real targetW: view.implicitWidth + lift
    readonly property real targetH: view.implicitHeight + (compact && kind !== "tablet" && hover.hovered ? 2 : 0)

    width: shape.width
    height: shape.height

    // ── the split ────────────────────────────────────────────────────────
    // Two live things at once (a timer and music; a mode or another
    // keyboard layout over either) and the island splits, the way Apple's
    // does: the main pill keeps the higher one, and the other drops into a
    // round bubble beside it — its minimal form, a ring or the bars.
    readonly property string bubbleKind: control ? "" : peers.find(peer => peer !== kind) ?? ""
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
        y: (shape.height - height) / 2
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
        contextOpen = false;
        launcherOpen = false;
        playerOpen = false;
        timerOpen = false;
        Media.pinned = null;
    }
    function toggleLauncher(mode) {
        contextOpen = false;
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
        contextOpen = false;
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
            else
                island.preferred = "timer";
        }
    }

    // screenshots tuck away; finished threads too — a thread that needs you
    // stays until you go to T3 Code (or the notification is dismissed)
    Timer {
        interval: 4500
        running: Notifs.shot !== null && !shotView.hovered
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
            if (event.name === "custom" && event.data.startsWith("marble-guide "))
                guideView.page = event.data.split(" ")[1];
            if (event.name === "custom") stackView.update(event.data);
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
        y: island.expanded ? 0 : (shape.height - height) / 2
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

        Text {
            anchors.centerIn: parent
            visible: !["timer", "media"].includes(bubbleItem.showing)
            color: Theme.leaf
            font.family: ["git", "docker"].includes(bubbleItem.showing) ? Theme.icons : Theme.sans
            text: ({docker:Activity.dockerGlyph, git:island.gitGlyph, hdmi:"▣", mode:"⌘", dictation:"●", osd:"◐", toast:"✉",
                    shot:"▧", agent:"✦", privacy:"●", layout:"⌨", buds:"♫", budsNews:"♫",
                    timerDone:"◷"})[bubbleItem.showing] ?? ""
        }
        TapHandler { onTapped: island.preferred = island.bubbleKind }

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
            enabled: !island.tabletLayout && island.compact && !["git", "hdmi", "agent", "docker", "tablet", "offer"].includes(island.kind)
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

        IslandView {
            id: tabletView
            active: island.kind === "tablet"
            property string lastMessage: ""
            property int lastDestination: 0

            function remember() {
                if (active && Tablet.message) {
                    lastMessage = Tablet.message;
                    lastDestination = Tablet.destination;
                }
            }

            onActiveChanged: remember()
            Connections {
                target: Tablet
                function onMessageChanged() { tabletView.remember(); }
            }

            implicitWidth: Math.min(island.availableWidth, tabletRow.implicitWidth + 26)
            implicitHeight: lastDestination > 0 ? 56 : 22

            RowLayout {
                id: tabletRow
                anchors.fill: parent
                anchors.leftMargin: 13
                anchors.rightMargin: 13
                spacing: 9

                Text {
                    text: "󰓶"
                    color: Theme.primary
                    font.family: Theme.icons
                    font.pixelSize: 15
                }
                Text {
                    text: tabletView.lastMessage
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                    color: Theme.ink
                    font.family: Theme.mono
                    font.pixelSize: Theme.textMd
                }
                TabletButton {
                    visible: tabletView.lastDestination > 0
                    label: "Go there"
                    onTapped: {
                        Hyprland.dispatch("hl.dsp.focus({ workspace = " + tabletView.lastDestination + " })");
                        Tablet.message = "";
                    }
                }
            }
        }

        // Every view is laid out at its own size and centred at the top; the
        // shape crops it while it grows.
        IslandView {
            id: dockerView
            active: island.kind === "docker"
            implicitWidth: dockerRow.implicitWidth + 26
            implicitHeight: 22
            Row {
                id: dockerRow
                anchors.centerIn: parent
                spacing: 8
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Activity.dockerGlyph
                    font.family: Theme.icons
                    font.pixelSize: 15
                    color: Activity.dockerAlert?.failed ? Theme.terracotta : Theme.leaf
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(350, implicitWidth)
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    text: Activity.dockerAlert?.label ?? ""
                    font.family: Theme.sans
                    font.pixelSize: 13
                    color: Theme.ink
                }
            }
            TapHandler {
                onTapped: {
                    const id = Activity.dockerAlert?.id ?? "";
                    if (/^[a-f0-9]{64}$/.test(id))
                        Quickshell.execDetached(["ghostty", "--wait-after-command=true", "-e", "docker", "logs", "--tail", "80", "--follow", id]);
                }
            }
        }
        IslandView {
            id: gitView
            TapHandler {
                enabled: !!Activity.git?.url
                onTapped: Qt.openUrlExternally(Activity.git.url)
            }
            active: island.kind === "git"
            implicitWidth: gitRow.implicitWidth + 26
            implicitHeight: 22
            Row {
                id: gitRow
                anchors.centerIn: parent
                spacing: 8
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: island.gitGlyph
                    font.family: Theme.icons
                    font.pixelSize: 15
                    color: gitLabel.color
                }
                Text {
                    id: gitLabel
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(360, implicitWidth)
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    text: Activity.git?.label ?? "Git"
                    color: Activity.git?.failed ? Theme.terracotta : Theme.leaf
                    font.family: Theme.sans
                    font.pixelSize: 13
                }
            }
        }
        IslandView {
            id: hdmiView
            active: island.kind === "hdmi"
            implicitWidth: controls.width + 28
            implicitHeight: 26
            RowLayout {
                id: controls
                anchors.centerIn: parent
                spacing: 14
                Text {
                    Layout.alignment: Qt.AlignBaseline
                    text: Activity.phase === "confirm" ? "Keep layout? · " + Activity.secondsLeft + "s" : Activity.phase === "choice" ? "Display"
                        : Activity.phase === "applying" ? "Applying layout…" : Activity.label
                    color: Theme.ink
                    font.family: Theme.sans
                    font.pixelSize: 13
                }
                Repeater {
                    model: Activity.phase === "arrived" ? ["Choose layout"] : Activity.phase === "choice"
                        ? ["Extend", "Mirror", "External only", "Close"] : Activity.phase === "confirm" ? ["Keep", "Undo"] : []
                    TextButton {
                        Layout.alignment: Qt.AlignBaseline
                        required property string modelData
                        text: modelData
                        onClicked: {
                            if (modelData === "Choose layout") Activity.phase = "choice";
                            else if (modelData === "Close") Activity.phase = "";
                            else if (Activity.phase === "confirm") Activity.answer(modelData === "Keep");
                            else Activity.choose(modelData);
                        }
                    }
                }
            }
        }
        IslandView {
            id: sessionNoticeView
            active: island.kind === "sessionNotice"
            implicitWidth: Math.min(island.availableWidth, sessionLabel.implicitWidth + 32)
            implicitHeight: 24
            Text {
                id: sessionLabel
                anchors.centerIn: parent
                text: Desktops.message
                textFormat: Text.PlainText
                color: Theme.primary
                font.family: Theme.sans
                font.pixelSize: 13
            }
        }
        // A new tmux session: make it a desktop session too?
        IslandView {
            id: offerView
            active: island.kind === "offer"
            property string name: ""
            readonly property var offered: Projects.offered
            onOfferedChanged: if (offered) name = offered.label   // keep it while fading out
            implicitWidth: Math.min(island.availableWidth, offerRow.implicitWidth + 28)
            implicitHeight: 26
            Row {
                id: offerRow
                anchors.centerIn: parent
                spacing: 10
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, 260)
                    elide: Text.ElideRight
                    text: "Start session “" + offerView.name + "”?"
                    textFormat: Text.PlainText
                    color: Theme.ink
                    font.family: Theme.sans
                    font.pixelSize: 13
                }
                KeyBadge {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Alt D"
                }
            }
            TapHandler { onTapped: Projects.accept() }
        }
        ShortcutGuide {
            id: guideView
            active: island.kind === "guide"
            maxHeight: island.availableHeight
            maxWidth: island.availableWidth
        }
        StackSwitcher {
            id: stackView
            active: island.kind === "switcher"
            maxHeight: island.availableHeight
            maxWidth: island.availableWidth
        }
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
        ContextMenu {
            id: contextView
            active: island.kind === "context"
            availableWidth: island.availableWidth
            availableHeight: island.availableHeight - 4
            onCloseRequested: island.contextOpen = false
        }
        Finder {
            id: launcherView
            mode: island.finderMode
            touchLayout: island.tabletLayout
            availableHeight: island.availableHeight - 4
            availableWidth: island.availableWidth
            active: island.kind === "launcher"
            onCloseRequested: island.launcherOpen = false
            onModeRequested: mode => island.finderMode = mode
        }
    }
}
