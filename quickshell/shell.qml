//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "bar"
import "island"
import "panels"
import "overview"
import "lock"
import "services"
import "tablet"

// The bar and island use separate surfaces so the capsule can expand
// without reserving more space. The island's input mask follows its content.
ShellRoot {
    id: shell

    // No hot reload on file changes: a reload can leave the notification
    // server deaf, and a reload racing a restart can hang the new instance.
    // Restart deliberately instead — ALT+R, or `qs kill; qs -d`.
    settings.watchFiles: false

    Variants {
        id: displays
        model: Quickshell.screens

        Scope {
            id: perScreen
            required property var modelData
            readonly property var finder: island.finder
            readonly property bool primary: modelData === Quickshell.screens[0]
            readonly property bool tabletScreen: modelData === (Quickshell.screens.find(s => s.name === "eDP-1") ?? Quickshell.screens[0])

            readonly property bool touchMode: tabletScreen && Tablet.active

            PanelWindow {
                screen: perScreen.modelData
                anchors {
                    top: true
                    left: true
                    right: true
                }
                implicitHeight: Theme.barHeight
                exclusiveZone: Theme.barHeight
                color: "transparent"
                WlrLayershell.namespace: "marble-bar"
                WlrLayershell.layer: perScreen.touchMode ? WlrLayer.Overlay : WlrLayer.Top

                Bar {
                    anchors.fill: parent
                    onTrayRequested: tray.toggle()
                    touchMode: perScreen.touchMode
                    workspacesOpen: workspaceMenu.visible
                    onWorkspacesRequested: {
                        const open = !workspaceMenu.visible;
                        settingsMenu.visible = false;
                        levelsMenu.visible = false;
                        island.closeAll();
                        workspaceMenu.visible = open;
                    }
                }
            }

            // The island: a full-screen transparent layer above the bar. Its
            // input mask is the island's own shape, so the rest of the screen
            // never notices it — until something is open, when the mask
            // widens to everything and a click anywhere else folds it away.
            PanelWindow {
                id: islandWin
                screen: perScreen.modelData
                anchors {
                    top: true
                    bottom: true
                    left: true
                    right: true
                }
                exclusionMode: ExclusionMode.Ignore
                color: "transparent"
                WlrLayershell.namespace: "marble-island"
                WlrLayershell.layer: perScreen.touchMode ? WlrLayer.Overlay : WlrLayer.Top
                WlrLayershell.keyboardFocus: island.wantsKeyboard ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

                readonly property bool catching: island.contextOpen || island.launcherOpen || island.playerOpen || island.timerOpen
                mask: catching ? everything : onlyIsland
                Region {
                    id: onlyIsland
                    item: island
                    Region {
                        item: appHitTarget.visible ? appHitTarget : null
                    }
                    Region {
                        item: island.bubble
                    }
                    Region {
                        item: island.dots
                    }
                }
                Region {
                    id: everything
                    item: catcher
                    Region { item: island }
                }

                MouseArea {
                    id: catcher
                    anchors.fill: parent
                    anchors.topMargin: perScreen.touchMode ? Theme.barHeight : 0
                    enabled: islandWin.catching
                    onClicked: island.closeAll()
                }

                Island {
                    id: island
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 4
                    showTabletStatus: perScreen.tabletScreen
                    tabletLayout: perScreen.touchMode
                    availableHeight: islandWin.height - (keyboardPanel.visible ? keyboardPanel.implicitHeight : Theme.barHeight + 10)
                    onLauncherOpenChanged: if (launcherOpen) {
                        workspaceMenu.visible = false;
                        settingsMenu.visible = false;
                        levelsMenu.visible = false;
                    }
                    availableWidth: islandWin.width - 24
                }

                Item {
                    id: appHitTarget
                    anchors.horizontalCenter: island.horizontalCenter
                    width: Math.max(100, island.width + 12)
                    height: Theme.barHeight
                    visible: perScreen.touchMode && island.compact && !island.control
                    Accessible.role: Accessible.Button
                    Accessible.name: "Open apps"
                    Accessible.onPressAction: island.toggleLauncher("apps")
                    TapHandler { onTapped: island.toggleLauncher("apps") }
                }

                Binding {
                    target: Activity
                    property: "gitVisible"
                    when: perScreen.primary
                    value: island.kind === "git" || island.bubbleKind === "git"
                }
                Binding {
                    target: Activity
                    property: "hdmiVisible"
                    when: perScreen.primary
                    value: island.kind === "hdmi" || island.bubbleKind === "hdmi"
                }
                Connections {
                    target: shell
                    function onLauncherToggled(mode) {
                        if (perScreen.primary)
                            island.toggleLauncher(mode);
                    }
                    function onPlayerToggled() {
                        if (perScreen.primary)
                            island.togglePlayer();
                    }
                }
            }

            Overview {
                id: overview
                screen: perScreen.modelData
                onManageSessions: shell.launcherToggled("projects")
                Connections {
                    target: shell
                    function onOverviewToggled() {
                        if (!perScreen.primary || Tablet.locked) return;
                        island.closeAll();
                        workspaceMenu.visible = false;
                        settingsMenu.visible = false;
                        levelsMenu.visible = false;
                        tray.open = false;
                        stats.open = false;
                        overview.opened = !overview.opened;
                    }
                    function onLauncherToggled(mode) { overview.opened = false; }
                    function onPlayerToggled() { overview.opened = false; }
                }
                Connections {
                    target: Tablet
                    function onLockedChanged() { if (Tablet.locked) overview.opened = false; }
                }
            }

            TabletRail {
                id: tabletRail
                screen: perScreen.modelData
                tabletScreen: perScreen.tabletScreen
                settingsOpen: settingsMenu.visible
                levelsOpen: levelsMenu.visible
                contextOpen: island.contextOpen
                onContextRequested: {
                    if (island.contextOpen) {
                        island.contextOpen = false;
                        return;
                    }
                    workspaceMenu.visible = false;
                    settingsMenu.visible = false;
                    levelsMenu.visible = false;
                    island.closeAll();
                    island.contextOpen = true;
                    island.contextMenu.open();
                }
                onContextMoved: delta => island.contextMenu.move(delta)
                onContextEntered: island.contextMenu.enter()
                onContextBack: island.contextMenu.back()
                onContextSelected: island.contextMenu.choose()
                onLockRequested: lock.lock()
                onLevelsRequested: {
                    const open = !levelsMenu.visible;
                    workspaceMenu.visible = false;
                    settingsMenu.visible = false;
                    island.closeAll();
                    levelsMenu.visible = open;
                }
                onVoiceRequested: {
                    if (perScreen.finder.active && perScreen.finder.voiceAvailable)
                        perScreen.finder.toggleVoice();
                    else
                        Quickshell.execDetached([Quickshell.shellDir + "/bin/dictate"]);
                }
                onSettingsRequested: {
                    const open = !settingsMenu.visible;
                    workspaceMenu.visible = false;
                    levelsMenu.visible = false;
                    island.closeAll();
                    settingsMenu.visible = open;
                }
            }

            KeyboardPanel {
                id: keyboardPanel
                screen: perScreen.modelData
                tabletScreen: perScreen.tabletScreen
                railWidth: tabletRail.visible ? tabletRail.stripWidth : 0
            }

            TabletMenu {
                id: workspaceMenu
                visible: false
                screen: perScreen.modelData
                implicitWidth: Math.min(540, islandWin.width - Theme.gutter * 2)
                implicitHeight: workspaceSheet.implicitHeight + Theme.gutter * 2

                WorkspaceSheet {
                    id: workspaceSheet
                    anchors.fill: parent
                    onCloseRequested: workspaceMenu.visible = false
                }
            }

            TabletMenu {
                id: settingsMenu
                visible: false
                right: true
                screen: perScreen.modelData
                implicitWidth: 290
                implicitHeight: tabletSettings.implicitHeight + Theme.gutter * 2

                TabletSettings {
                    id: tabletSettings
                    anchors.fill: parent
                    onCloseRequested: settingsMenu.visible = false
                }
            }

            TabletMenu {
                id: levelsMenu
                visible: false
                right: true
                screen: perScreen.modelData
                implicitWidth: 290
                implicitHeight: tabletLevels.implicitHeight + Theme.gutter * 2

                TabletLevels {
                    id: tabletLevels
                    anchors.fill: parent
                }
            }

            Connections {
                target: Tablet
                function onActiveChanged() {
                    if (!Tablet.active) {
                        island.contextOpen = false;
                        workspaceMenu.visible = false;
                        settingsMenu.visible = false;
                        levelsMenu.visible = false;
                    }
                }
                function onLockedChanged() {
                    if (Tablet.locked) {
                        island.contextOpen = false;
                        workspaceMenu.visible = false;
                        settingsMenu.visible = false;
                        levelsMenu.visible = false;
                    }
                }
            }
        }
    }

    Tray {
        id: tray
        onOpenChanged: if (open) stats.open = false
    }

    Stats {
        id: stats
        onOpenChanged: if (open) tray.open = false
    }

    Lock {
        id: lock
        onLockedChanged: Tablet.locked = locked
    }

    // The panel turning: a frozen page swings upright into the new layout.
    Turn {
        panel: Quickshell.screens.find(screen => screen.name === "eDP-1") ?? Quickshell.screens[0]
    }

    IpcHandler {
        target: "stats"
        function toggle(): void { stats.toggle(); }
    }

    signal overviewToggled
    signal launcherToggled(string mode)
    signal playerToggled

    IpcHandler {
        target: "launcher"
        function transcript(token: string, path: string): bool {
            return !lock.locked && displays.instances.some(display => display.finder.acceptTranscript(token, path));
        }
        function toggle(): void {
            shell.launcherToggled("apps");
        }
        // Keyboard only: tablet mode keeps its own app finder.
        function all(): void {
            if (!lock.locked && !Tablet.active) shell.launcherToggled("all");
        }
        function passwords(): void {
            if (!lock.locked) shell.launcherToggled("passwords");
        }
        function overview(): void {
            if (!lock.locked) shell.overviewToggled();
        }
        function sessions(): void {
            if (lock.locked) return;
            if (Projects.offered) Projects.accept();
            else shell.launcherToggled("projects");
        }
        function summon(): void {
            shell.launcherToggled("summon");
        }
        function windows(): void {
            shell.launcherToggled("windows");
        }
        function run(): void {
            shell.launcherToggled("run");
        }
        function timer(): void {
            shell.launcherToggled("timer");
        }
        function wifi(): void {
            shell.launcherToggled("wifi");
        }
    }
    IpcHandler {
        target: "projects"
        // from ~/.tmux.conf through bin/marble-project: a new tmux session
        function offer(name: string, label: string): void {
            if (!lock.locked) Projects.offer(name, label);
        }
    }
    Connections {
        target: Projects
        function onAskRequested() { shell.launcherToggled("projects"); }
    }
    IpcHandler {
        target: "player"
        function toggle(): void {
            shell.playerToggled();
        }
    }
    IpcHandler {
        target: "tray"
        function toggle(): void {
            tray.toggle();
        }
    }
}
