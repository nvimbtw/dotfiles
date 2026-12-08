import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import "../services"
import "../tablet"
import ".."

IslandView {
    id: menu

    signal closeRequested
    property real availableWidth: 480
    property real availableHeight: 450
    property var target: null
    property var pages: []
    property string status: ""
    readonly property var page: pages[pages.length - 1]
    readonly property var rows: page?.items ?? []
    readonly property int index: page?.index ?? 0
    readonly property var selected: rows[index]

    implicitWidth: Math.min(440, availableWidth)
    implicitHeight: 72 + Math.min(rows.length, Math.max(1, Math.floor((availableHeight - 80) / 46)), 7) * 46

    function push(title, items) {
        pages = [...pages, {title, items, index: Math.max(0, items.findIndex(item => item.search || item.active))}];
    }

    function open() {
        target = null;
        pages = [];
        status = "Loading…";
        query.exec(["python3", "-B", Quickshell.shellDir + "/tools/tablet-context.py", "current"]);
    }

    function command(operation, action) {
        return ["python3", "-B", Quickshell.shellDir + "/tools/tablet-context.py", operation,
            String(target.pid), target.app, target.address, action];
    }

    function fallback() {
        const player = Media.player;
        const actions = [
            player?.canTogglePlaying ? {label: Media.playing ? "Pause" : "Play", media: "play"} : null,
            player?.canGoPrevious ? {label: "Previous track", media: "previous"} : null,
            player?.canGoNext ? {label: "Next track", media: "next"} : null,
        ].filter(item => item);
        if (actions.length)
            push("Media", actions);
        else
            status = "No actions for this app";
    }

    function move(delta) {
        if (!page || !rows.length)
            return;
        const next = Math.max(0, Math.min(rows.length - 1, index + delta));
        pages = [...pages.slice(0, -1), Object.assign({}, page, {index: next})];
    }

    function enter(item = selected) {
        if (item?.children?.length)
            push(item.label, item.children);
    }

    function back() {
        if (pages.length > 1)
            pages = pages.slice(0, -1);
        else
            closeRequested();
    }

    function choose(item = selected) {
        if (!item || actionProcess.running)
            return;
        if (item.media) {
            const player = Media.player;
            if (item.media === "play")
                player?.togglePlaying();
            else if (item.media === "next")
                player?.next();
            else
                player?.previous();
            closeRequested();
        } else if (target && item.action) {
            actionProcess.opensKeyboard = !!item.search;
            actionProcess.exec(command("select", item.action));
        } else {
            enter(item);
        }
    }

    onActiveChanged: if (!active && query.running) query.running = false

    Connections {
        target: Hyprland
        function onActiveToplevelChanged() {
            const address = Hyprland.activeToplevel?.address;
            if (menu.active && menu.target && (!address || String(address).replace(/^0x/, "") !== menu.target.address.slice(2)))
                menu.closeRequested();
        }
    }

    Process {
        id: query
        stdout: StdioCollector {
            onStreamFinished: {
                if (!menu.active)
                    return;
                try {
                    const data = JSON.parse(text);
                    menu.target = data?.target ?? null;
                    if (data?.page)
                        menu.push(data.page.title, data.page.items);
                    else
                        menu.fallback();
                } catch (e) {
                    menu.fallback();
                }
            }
        }
        onExited: (code, state) => {
            if (menu.active && code !== 0 && !menu.page)
                menu.fallback();
        }
    }

    Process {
        id: actionProcess
        property bool opensKeyboard: false
        onExited: (code, state) => {
            if (!menu.active)
                return;
            if (code === 0 && state === 0) {
                menu.closeRequested();
                if (opensKeyboard && Tablet.active && !Tablet.locked)
                    Tablet.openSearchKeyboard();
            } else {
                menu.pages = [];
                menu.status = "This item is no longer available";
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 17
        anchors.rightMargin: 17
        anchors.topMargin: 8
        anchors.bottomMargin: 12
        spacing: 5

        RowLayout {
            Layout.fillWidth: true
            Layout.preferredHeight: 44
            Text {
                Layout.fillWidth: true
                text: menu.page?.title ?? menu.status
                color: Theme.ink
                font.family: Theme.serif
                font.pixelSize: 22
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }
            TabletButton {
                label: menu.pages.length > 1 ? "Back" : "Done"
                onTapped: menu.back()
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: Theme.hairline
        }

        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            model: menu.rows
            currentIndex: menu.index
            boundsBehavior: Flickable.StopAtBounds
            highlightMoveDuration: Theme.fast
            highlight: Rectangle {
                radius: 5
                color: Theme.raised
            }

            delegate: RowLayout {
                id: row
                required property var modelData
                width: list.width
                height: 46
                spacing: 4

                TabletButton {
                    Layout.fillWidth: true
                    alignLeft: true
                    label: row.modelData.label
                    selected: !!row.modelData.active
                    onTapped: menu.choose(row.modelData)
                }
                TabletButton {
                    visible: !!row.modelData.children?.length
                    label: "›"
                    accessibleLabel: "Open " + row.modelData.label
                    onTapped: menu.enter(row.modelData)
                }
            }
        }
    }
}
