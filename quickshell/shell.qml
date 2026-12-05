//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "bar"
import "island"
import "panels"
import "lock"
import "services"

// Marble shell. One layer surface per screen carries the bar and the island
// together, so the island can grow out of the bar without a second window
// to keep in step. The surface is tall and mostly empty; its input mask is
// just the bar and the island's current shape, so the empty part never
// swallows a click. Only the bar's 30px is reserved.
ShellRoot {
    id: shell

    // No hot reload on file changes: a reload can leave the notification
    // server deaf, and a reload racing a restart can hang the new instance.
    // Restart deliberately instead — ALT+R, or `qs kill; qs -d`.
    settings.watchFiles: false

    Variants {
        model: Quickshell.screens

        Scope {
            id: perScreen
            required property var modelData
            readonly property bool primary: modelData === Quickshell.screens[0]

            // The bar: the only thing that reserves space.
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
                WlrLayershell.layer: WlrLayer.Top

                Bar {
                    anchors.fill: parent
                    onTrayRequested: tray.toggle()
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
                WlrLayershell.layer: WlrLayer.Top
                WlrLayershell.keyboardFocus: island.wantsKeyboard ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

                readonly property bool catching: island.launcherOpen || island.playerOpen || island.timerOpen
                mask: catching ? everything : onlyIsland
                Region {
                    id: onlyIsland
                    item: island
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
                }

                MouseArea {
                    id: catcher
                    anchors.fill: parent
                    enabled: islandWin.catching
                    onClicked: island.closeAll()
                }

                Island {
                    id: island
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 4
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
    }

    IpcHandler {
        target: "stats"
        function toggle(): void { stats.toggle(); }
    }

    signal launcherToggled(string mode)
    signal playerToggled

    IpcHandler {
        target: "launcher"
        function toggle(): void {
            shell.launcherToggled("apps");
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
