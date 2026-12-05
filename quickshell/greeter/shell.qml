import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Greetd
import "components"

// The Marble greeter — the login screen, cut from the same sheet as the lock
// screen (quickshell/lock/Lock.qml): stems unfurl up both margins as it comes
// up, the blossom opens above a Fraunces clock, one hairline field takes the
// password. Who you are is set small under the date; Escape clears.
//
// Runs under greetd as the `greeter` user, inside a bare Hyprland
// (/etc/greetd/hyprland.lua), from /etc/greetd/marble — deployed there by
// greeter/deploy.sh. On success it starts the same session the console login
// did: `uwsm start hyprland.desktop`.
//
// Without greetd (running it by hand to look at it) it says so and accepts
// nothing — a preview.
ShellRoot {
    id: root
    settings.watchFiles: false

    readonly property var conf: {
        try {
            return JSON.parse(confFile.text());
        } catch (e) {
            return {};
        }
    }
    readonly property string user: conf.user ?? "x_x"
    readonly property var session: conf.session ?? ["uwsm", "start", "hyprland.desktop"]

    property string pending: ""
    property string status: Greetd.available ? "" : "preview"   // "" | checking | wrong | error | preview | launching

    FileView {
        id: confFile
        path: Quickshell.shellDir + "/greeter.json"
        blockLoading: true
        printErrors: false
    }

    function submit(text) {
        if (!Greetd.available || !text || status === "checking" || status === "launching")
            return;
        pending = text;
        status = "checking";
        if (Greetd.state === GreetdState.Inactive)
            Greetd.createSession(user);
    }

    Connections {
        target: Greetd
        function onAuthMessage(message, error, responseRequired, echoResponse) {
            if (responseRequired) {
                Greetd.respond(root.pending);
                root.pending = "";
            } else if (error) {
                root.status = "error";
            }
        }
        function onAuthFailure(message) {
            root.pending = "";
            root.status = "wrong";
            Greetd.cancelSession();
        }
        function onReadyToLaunch() {
            root.status = "launching";
            launchTimer.start();
        }
    }
    // let the page fold away before the session takes the screen
    Timer {
        id: launchTimer
        interval: 420
        onTriggered: Greetd.launch(root.session, [], true)
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData
            readonly property bool primary: modelData === Quickshell.screens[0]

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            color: Theme.page
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "marble-greeter"
            WlrLayershell.keyboardFocus: primary ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            Item {
                id: page
                anchors.fill: parent
                opacity: root.status === "launching" ? 0 : 1
                Behavior on opacity {
                    NumberAnimation {
                        duration: 380
                        easing.type: Easing.InCubic
                    }
                }

                Flora {
                    id: left
                    name: "lock-left"
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    height: parent.height * 0.78
                    width: height * 300 / 640
                    stepMs: 95
                    delay: 150
                    opacity: 0.8
                }
                Flora {
                    id: right
                    name: "lock-right"
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    height: parent.height * 0.62
                    width: height * 300 / 640
                    stepMs: 95
                    delay: 420
                    opacity: 0.8
                }

                ColumnLayout {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -40
                    spacing: 0
                    visible: win.primary

                    Flora {
                        id: mark
                        name: "blossom"
                        Layout.alignment: Qt.AlignHCenter
                        Layout.preferredWidth: 44
                        Layout.preferredHeight: 44
                        stepMs: 70
                        delay: 250
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.topMargin: 6
                        text: Qt.formatDateTime(clock.date, "HH:mm")
                        color: Theme.ink
                        font.family: Theme.serif
                        font.pixelSize: 112
                        font.weight: Font.Light
                    }

                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.topMargin: -4
                        text: Qt.formatDateTime(clock.date, "dddd · d MMMM").toUpperCase()
                        color: Theme.inkDim
                        font.family: Theme.mono
                        font.pixelSize: 12
                        font.letterSpacing: 2.4
                    }

                    // who is signing in — set like a byline
                    Text {
                        Layout.alignment: Qt.AlignHCenter
                        Layout.topMargin: 40
                        text: root.user
                        color: Theme.primary
                        font.family: Theme.serif
                        font.italic: true
                        font.pixelSize: 18
                    }

                    Item {
                        id: field
                        Layout.alignment: Qt.AlignHCenter
                        Layout.topMargin: 10
                        implicitWidth: 260
                        implicitHeight: 40

                        transform: Translate {
                            id: nudge
                        }
                        SequentialAnimation {
                            id: shake
                            NumberAnimation { target: nudge; property: "x"; to: -10; duration: 50 }
                            NumberAnimation { target: nudge; property: "x"; to: 8; duration: 70 }
                            NumberAnimation { target: nudge; property: "x"; to: -5; duration: 70 }
                            NumberAnimation { target: nudge; property: "x"; to: 0; duration: 80 }
                        }
                        Connections {
                            target: root
                            function onStatusChanged() {
                                if (root.status === "wrong")
                                    shake.start();
                            }
                        }

                        TextInput {
                            id: input
                            anchors.fill: parent
                            focus: win.primary
                            echoMode: TextInput.Password
                            passwordCharacter: "•"
                            horizontalAlignment: TextInput.AlignHCenter
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.ink
                            font.family: Theme.mono
                            font.pixelSize: 16
                            font.letterSpacing: 4
                            cursorVisible: false
                            cursorDelegate: Item {}
                            enabled: root.status !== "checking" && root.status !== "launching"
                            onTextChanged: if (text && root.status === "wrong") root.status = ""
                            onAccepted: {
                                root.submit(text);
                                text = "";
                            }
                            Keys.onEscapePressed: text = ""
                            Component.onCompleted: if (win.primary) forceActiveFocus()
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: !input.text
                            text: root.status === "checking" ? "checking…" : root.status === "wrong" ? "not quite" : root.status === "error" ? "something went wrong" : root.status === "preview" ? "preview — greetd is not running" : root.status === "launching" ? "welcome back" : "password"
                            color: root.status === "wrong" || root.status === "error" ? Theme.red : Theme.muted
                            font.family: Theme.serif
                            font.italic: true
                            font.pixelSize: 15
                        }

                        Rectangle {
                            anchors.bottom: parent.bottom
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: input.activeFocus ? parent.width : parent.width * 0.6
                            height: 1
                            color: root.status === "wrong" ? Theme.red : input.text ? Theme.primary : Theme.hairline
                            Behavior on width {
                                NumberAnimation {
                                    duration: 360
                                    easing.type: Easing.OutCubic
                                }
                            }
                            Behavior on color {
                                ColorAnimation {
                                    duration: 220
                                }
                            }
                        }
                    }
                }

                // the machine, low in the page like a colophon
                Text {
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 34
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: win.primary
                    text: "ARCHLINUX  ·  HYPRLAND"
                    color: Theme.muted
                    font.family: Theme.mono
                    font.pixelSize: 10
                    font.letterSpacing: 2.4
                }

                Component.onCompleted: {
                    left.play();
                    right.play();
                    mark.play();
                }
            }
        }
    }
}
