import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import "../services"
import "../components"
import "../tablet"
import ".."

// The lock: the page itself, opaque, nothing showing through. Two stems
// climb the side margins and unfurl as it comes up; the blossom opens above
// a Fraunces clock; one hairline field takes the password.
//
// Safety: `qs ipc call lock test` locks with a 20-second dead-man timer that
// unlocks on its own — for trying changes without risking a locked session.
Scope {
    id: root

    // WlSessionLock does not emit lockedChanged when it unlocks: the property
    // reads false, but a binding to it stays true. Everything gated on the
    // lock (Alt+D, the overview, the Alt guide, the tablet rail) then stayed
    // off until the shell restarted. Re-read it on every transition instead.
    readonly property bool locked: lockState.locked
    QtObject {
        id: lockState
        property bool locked: false
    }
    function sync() {
        lockState.locked = session.locked;
    }

    property bool testing: false
    property string pending: ""
    property string status: ""      // "" | "checking" | "wrong" | "error"

    function lock() {
        testing = false;
        session.locked = true;
        sync();
    }
    function test() {
        testing = true;
        session.locked = true;
        sync();
        deadman.restart();
    }
    function unlock() {
        session.locked = false;
        sync();
        pending = "";
        status = "";
    }

    Timer {
        id: deadman
        interval: 20000
        onTriggered: if (root.testing) root.unlock()
    }

    PamContext {
        id: pam
        config: "login"
        onPamMessage: {
            if (responseRequired)
                respond(root.pending);
        }
        onCompleted: result => {
            if (result === PamResult.Success) {
                root.unlock();
            } else {
                root.status = "wrong";
                root.pending = "";
            }
        }
        onError: root.status = "error"
    }

    function submit(text) {
        if (!text || pam.active)
            return;
        pending = text;
        status = "checking";
        if (!pam.start())
            status = "error";
    }

    WlSessionLock {
        id: session
        onLockedChanged: root.sync()
        // A compositor-ended lock tears down mid-signal; read after it settles.
        onSecureChanged: Qt.callLater(root.sync)

        WlSessionLockSurface {
            id: surface
            color: Theme.page
            property bool keyboardOpen: false

            // margins of flora: rooted in the bottom corners
            Flora {
                id: left
                name: "lock-left"
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                height: parent.height * 0.78
                width: height * 300 / 640
                stepMs: 95
                delay: 120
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
                delay: 380
                opacity: 0.8
            }

            ColumnLayout {
                id: stack
                anchors.centerIn: parent
                anchors.verticalCenterOffset: surface.keyboardOpen ? -keyboardPanel.height / 2 : -40
                spacing: 0
                opacity: 0
                Component.onCompleted: fadeIn.start()
                NumberAnimation on opacity {
                    id: fadeIn
                    running: false
                    from: 0
                    to: 1
                    duration: 600
                    easing.type: Easing.OutCubic
                }

                Flora {
                    id: mark
                    name: "blossom"
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: 44
                    Layout.preferredHeight: 44
                    stepMs: 70
                    delay: 200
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

                // the field: a hairline under dots
                Item {
                    id: field
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 56
                    implicitWidth: 260
                    implicitHeight: 40

                    TapHandler {
                        onTapped: {
                            input.forceActiveFocus();
                            surface.keyboardOpen = true;
                        }
                    }

                    TextInput {
                        id: input
                        anchors.fill: parent
                        focus: true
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
                        enabled: root.status !== "checking"
                        onTextChanged: if (text) root.status = ""
                        function confirm() {
                            root.submit(text);
                            text = "";
                        }
                        onAccepted: confirm()
                        Keys.onEscapePressed: text = ""
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: !input.text
                        text: root.status === "checking" ? "checking…" : root.status === "wrong" ? "not quite" : root.status === "error" ? "pam error" : root.testing ? "test lock — unlocks itself" : "password"
                        color: root.status === "wrong" || root.status === "error" ? Theme.red : Theme.muted
                        font.family: Theme.serif
                        font.italic: true
                        font.pixelSize: 15
                    }

                    Rectangle {
                        id: rule
                        anchors.bottom: parent.bottom
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: input.activeFocus ? parent.width : parent.width * 0.6
                        height: 1
                        color: root.status === "wrong" ? Theme.red : input.text ? Theme.primary : Theme.hairline
                        Behavior on width {
                            NumberAnimation {
                                duration: Theme.slow
                                easing.type: Easing.OutCubic
                            }
                        }
                        Behavior on color {
                            ColorAnimation {
                                duration: Theme.base
                            }
                        }
                    }

                    // a wrong password: the field shakes its head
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
                }
            }

            Rectangle {
                id: keyboardPanel
                visible: surface.keyboardOpen
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 12
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(parent.width - 24, 820)
                height: lockKeys.implicitHeight + 20
                color: Theme.frame
                border.width: 1
                border.color: Theme.hairline
                radius: Theme.pageRadius

                TouchKeyboard {
                    id: lockKeys
                    anchors.fill: parent
                    anchors.margins: 10
                    privateInput: true
                    enabled: input.enabled
                    onHideRequested: surface.keyboardOpen = false
                    onKey: (value, named, ctrl) => {
                        if (value === "Return" && named) {
                            input.confirm();
                        } else if (named && value === "Left") {
                            input.cursorPosition = Math.max(0, input.cursorPosition - 1);
                        } else if (named && value === "Right") {
                            input.cursorPosition = Math.min(input.length, input.cursorPosition + 1);
                        } else if (input.selectionStart !== input.selectionEnd) {
                            const position = input.selectionStart;
                            input.remove(position, input.selectionEnd);
                            if (!named)
                                input.insert(position, value);
                        } else if (named && value === "BackSpace" && input.cursorPosition > 0) {
                            input.remove(input.cursorPosition - 1, input.cursorPosition);
                        } else if (!named) {
                            input.insert(input.cursorPosition, value);
                        }
                    }
                }
            }

            // battery, low in the page like a folio
            Text {
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 34
                visible: !surface.keyboardOpen
                anchors.horizontalCenter: parent.horizontalCenter
                text: Battery.icon + "  " + Battery.capacity + "%"
                color: Battery.low ? Theme.terracotta : Theme.muted
                font.family: Theme.mono
                font.pixelSize: Theme.textSm
            }

            Component.onCompleted: {
                left.play();
                right.play();
                mark.play();
            }
        }
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    IpcHandler {
        target: "lockscreen"
        function lock(): void {
            root.lock();
        }
        function test(): void {
            root.test();
        }
    }
}
