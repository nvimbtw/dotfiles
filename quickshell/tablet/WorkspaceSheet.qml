import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import "../services"
import ".."

ColumnLayout {
    id: sheet

    signal closeRequested
    property string movingAddress: ""
    property string movingLabel: ""
    property int sourceWorkspace: 0
    property int pendingWorkspace: 0
    property bool completedMove: false
    readonly property bool choosing: movingAddress !== ""
    readonly property int currentWorkspace: Hyprland.focusedWorkspace?.id ?? 0
    readonly property var spaces: Hyprland.workspaces.values.filter(w => w.id > 0).sort((a, b) => a.id - b.id)
    readonly property var windows: Hyprland.toplevels.values.filter(w => w.workspace?.id === currentWorkspace && !w.lastIpcObject?.hidden)
    readonly property int newWorkspace: Math.max(0, ...spaces.map(w => w.id)) + 1
    spacing: 10

    function addressOf(window) {
        const address = String(window.address).replace(/^0x/, "");
        return /^[0-9a-f]+$/i.test(address) ? '"address:0x' + address + '"' : "";
    }

    function chooseWorkspace(id) {
        if (move.running)
            return;
        if (!choosing) {
            Hyprland.dispatch("hl.dsp.focus({ workspace = " + id + " })");
            return;
        }

        pendingWorkspace = id;
        completedMove = false;
        const expression = "local window = assert(hl.get_window(" + movingAddress + "), 'Window closed'); "
            + "hl.dispatch(hl.dsp.window.move({ window = window, workspace = " + id + ", follow = false })); "
            + "assert(window.workspace and window.workspace.id == " + id + ", 'Window did not move')";
        move.exec(["hyprctl", "eval", expression]);
    }

    onVisibleChanged: if (!visible && !move.running) movingAddress = ""

    Process {
        id: move
        stdout: StdioCollector {
            onStreamFinished: sheet.completedMove = text.trim() === "ok"
        }
        onExited: (code, status) => {
            if (code === 0 && status === 0 && sheet.completedMove) {
                Hyprland.refreshToplevels();
                Hyprland.refreshWorkspaces();
                Tablet.announce("Moved " + sheet.movingLabel + " to workspace " + sheet.pendingWorkspace, sheet.pendingWorkspace);
            } else {
                Tablet.announce("Couldn’t move " + sheet.movingLabel);
            }
            sheet.movingAddress = "";
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Text {
            Layout.fillWidth: true
            text: sheet.choosing ? "Move " + sheet.movingLabel + " to…" : "Workspaces"
            textFormat: Text.PlainText
            elide: Text.ElideRight
            color: Theme.ink
            font.family: Theme.serif
            font.pixelSize: 26
        }
        TabletButton {
            label: sheet.choosing ? "Cancel" : "Done"
            enabled: !move.running
            onTapped: {
                if (sheet.choosing)
                    sheet.movingAddress = "";
                else
                    sheet.closeRequested();
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Flickable {
            Layout.fillWidth: true
            Layout.preferredHeight: 44
            contentWidth: tabs.width
            contentHeight: height
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            Row {
                id: tabs
                spacing: 3
                Repeater {
                    model: sheet.spaces
                    TabletButton {
                        required property var modelData
                        label: modelData.name
                        folio: true
                        accessibleLabel: "Workspace " + label
                        selected: modelData.id === sheet.currentWorkspace
                        enabled: !move.running && (!sheet.choosing || modelData.id !== sheet.sourceWorkspace)
                        onTapped: sheet.chooseWorkspace(modelData.id)
                    }
                }
            }
        }
        TabletButton {
            label: "+ New workspace"
            enabled: !move.running
            onTapped: sheet.chooseWorkspace(sheet.newWorkspace)
        }
    }

    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: 1
        color: Theme.hairline
    }

    Text {
        visible: sheet.choosing || !sheet.windows.length
        text: sheet.choosing ? "Choose a destination above" : "No apps on this workspace"
        color: Theme.muted
        font.family: Theme.sans
        font.pixelSize: Theme.textLg
        Layout.topMargin: 8
        Layout.bottomMargin: 8
    }

    ListView {
        id: windowList
        visible: !sheet.choosing && count > 0
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(count, 5) * 52
        clip: true
        spacing: 4
        boundsBehavior: Flickable.StopAtBounds
        model: sheet.windows

        delegate: RowLayout {
            id: row
            required property var modelData
            readonly property string selector: sheet.addressOf(modelData)
            readonly property string appName: {
                const appClass = modelData.lastIpcObject?.class || "";
                return DesktopEntries.heuristicLookup(appClass)?.name || appClass || "App";
            }
            width: windowList.width
            height: 48
            spacing: 6
            TabletButton {
                Layout.fillWidth: true
                alignLeft: true
                label: row.modelData.title || row.appName
                detail: row.modelData.title === row.appName ? "" : row.appName
                enabled: !!row.selector
                onTapped: {
                    Hyprland.dispatch("hl.dsp.focus({ window = " + row.selector + " })");
                    sheet.closeRequested();
                }
            }
            TabletButton {
                label: "Move"
                accessibleLabel: "Move " + row.appName
                enabled: !!row.selector
                onTapped: {
                    sheet.movingLabel = row.appName;
                    sheet.sourceWorkspace = row.modelData.workspace.id;
                    sheet.movingAddress = row.selector;
                }
            }
            TabletButton {
                label: "⛶"
                accessibleLabel: "Toggle fullscreen for " + row.appName
                enabled: !!row.selector
                onTapped: {
                    Hyprland.dispatch("hl.dsp.window.fullscreen({ window = " + row.selector + ", action = 'toggle', mode = 'fullscreen' })");
                    sheet.closeRequested();
                }
            }
            Rectangle {
                height: 12
                width: 1
                color: Theme.hairline
            }
            TabletButton {
                label: "×"
                accessibleLabel: "Close " + row.appName
                danger: true
                enabled: !!row.selector
                onTapped: Hyprland.dispatch("hl.dsp.window.close({ window = " + row.selector + " })")
            }
        }
    }
}
