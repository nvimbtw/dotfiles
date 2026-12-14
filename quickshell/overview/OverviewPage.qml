import QtQuick
import Quickshell
import Quickshell.Hyprland
import "../components"
import "../services"
import ".."

Item {
    id: root
    signal dismiss
    signal launch(string action)
    readonly property int current: Desktops.logical(Hyprland.focusedWorkspace?.id ?? 1)
    property int selected: current <= 5 ? current : 2
    property int detail: 0
    property string query: search.text.trim().toLowerCase()
    readonly property bool browsing: detail !== 0 || !!query
    property var dragged: null
    property point pointer
    readonly property bool dragging: !!dragged
    property int destination: -1
    readonly property var spaces: Desktops.spaces
    readonly property var results: {
        if (!browsing) return [];
        const terms = query.split(/\s+/);
        return Hyprland.toplevels.values.filter(w => {
            const id = w.workspace?.id ?? 0;
            if (id <= 0 || (detail && id !== detail)) return false;
            const key = [appName(w),w.title,Desktops.owner(id)?.name || "Shared"].join(" ").toLowerCase();
            return terms.every(t => key.includes(t));
        }).sort((a,b) => a.lastIpcObject.focusHistoryID-b.lastIpcObject.focusHistoryID);
    }
    function roman(n) { return ["","I","II","III","IV","V","VI","VII","VIII","IX","X"][n] ?? ""; }
    function appName(w) {
        const app = w?.lastIpcObject?.class || "";
        return ({"com.t3tools.t3code":"T3 Code","com.mitchellh.ghostty":"Ghostty",vesktop:"Discord",chromium:"Chromium",
            thunar:"Files",spotify:"Spotify"})[app.toLowerCase()] || DesktopEntries.heuristicLookup(app)?.name || app.split(".").pop() || "Window";
    }
    function selector(w) {
        const a = w?.address || "";
        return /^[a-f0-9]+$/i.test(a) ? '"address:0x'+a+'"' : "";
    }
    function go(id) {
        root.launch("hl.dispatch(hl.dsp.focus({workspace="+Number(id)+"}))");
    }
    function openWindow(w) {
        const address = selector(w);
        if (!address) return;
        root.launch("local w=hl.get_window("+address+"); if w and w.workspace then " +
            "hl.dispatch(hl.dsp.focus({workspace=w.workspace.id})); hl.dispatch(hl.dsp.focus({window=w})) end");
    }
    function closeWindow(w) {
        const address = selector(w);
        if (!address) return;
        Quickshell.execDetached(["hyprctl","eval","local w=hl.get_window("+address+"); if w then hl.dispatch(hl.dsp.window.close({window=w})) end"]);
    }
    function expand(id) {
        detail=id;
        search.clear();
        grid.currentIndex=0;
        search.forceActiveFocus();
    }
    function cancelDrag() { dragged=null; destination=-1; }
    function drag(client,point) {
        dragged=client;
        pointer=point;
        destination=-1;
        for (const repeater of [privateCards,sharedCards]) {
            for (let i=0;i<repeater.count;++i) {
                const card = repeater.itemAt(i);
                if (card && card.space.id !== client.workspace?.id && card.contains(card.mapFromItem(root,point))) {
                    destination=card.space.id;
                    return;
                }
            }
        }
    }
    function drop() {
        const address=selector(dragged), id=destination;
        cancelDrag();
        if (!address || id<1) return;
        Quickshell.execDetached(["hyprctl","eval","local w=hl.get_window("+address+"); if w then require('land.stacks').move("+id+",w,false) end"]);
        refresh.restart();
    }
    Timer { id: refresh; interval: 150; onTriggered: Hyprland.refreshToplevels() }
    onCurrentChanged: selected=current <= 5 ? current : 2
    onQueryChanged: grid.currentIndex=0
    onResultsChanged: if (browsing && !results.length && detail && !query) detail=0
    Component.onCompleted: {
        search.forceActiveFocus();
        star.play();
        arrive.start();
    }

    MouseArea { anchors.fill: parent; onClicked: root.dismiss() }
    Item {
        id: page
        anchors.centerIn: parent
        width: 1120
        height: 720
        property real progress: 0
        scale: Math.min((root.width-52)/width,(root.height-38)/height,1.42) * (0.984 + progress*.016)
        opacity: progress
        NumberAnimation {
            id: arrive; target: page; property: "progress"
            from: 0; to: 1; duration: Theme.base; easing.type: Easing.OutCubic
        }
        MouseArea { anchors.fill: parent; onClicked: search.forceActiveFocus() }
        Celestial { id: star; width: 40; height: 40; y: 8 }
        Text {
            id: heading
            x: 52; y: 2
            text: root.detail ? "Workspace " + root.roman(Desktops.logical(root.detail)) : "Overview"
            font.family: Theme.serif; font.italic: true; font.pixelSize: 38
            color: Theme.ink
        }
        Rectangle {
            id: searchBox
            anchors.right: parent.right; y: 8
            width: 316; height: 40; radius: Theme.pageRadius
            color: Theme.page
            border.color: search.text ? Theme.primary : Theme.hairline
            Text {
                x: 14; anchors.verticalCenter: parent.verticalCenter
                text: "\uf002"; font.family: Theme.icons; font.pixelSize: 14; color: Theme.muted
            }
            Text {
                visible: !search.text; x: 40; anchors.verticalCenter: parent.verticalCenter
                text: root.detail ? "Filter this workspace" : "Search windows and sessions"
                font.family: Theme.sans; font.pixelSize: 14; color: Theme.muted
            }
            TextInput {
                id: search
                x: 40; width: parent.width-52; anchors.verticalCenter: parent.verticalCenter
                font.family: Theme.sans; font.pixelSize: 14; color: Theme.ink
                clip: true; focus: true; selectByMouse: true
                cursorVisible: activeFocus && !!text
                selectionColor: Theme.sunk
                Keys.onPressed: event => {
                    const k=event.key;
                    const order=[2,3,4,1,5];
                    const i=order.indexOf(root.selected);
                    event.accepted=true;
                    if (k===Qt.Key_Escape) {
                        if (root.dragging) root.cancelDrag();
                        else if (text) clear();
                        else if (root.detail) root.detail=0;
                        else root.dismiss();
                    } else if (k===Qt.Key_Return || k===Qt.Key_Enter) {
                        if (!root.browsing) root.go(Desktops.resolve(root.selected));
                        else if (grid.currentIndex>=0) root.openWindow(root.results[grid.currentIndex]);
                    } else if (!text && k>=Qt.Key_0 && k<=Qt.Key_9) {
                        root.go(Desktops.resolve(k-Qt.Key_0 || 10));
                    } else if ((event.modifiers & Qt.ControlModifier) && (k===Qt.Key_Tab || k===Qt.Key_Backtab)) {
                        const items=Desktops.items;
                        const next=(Desktops.index+(k===Qt.Key_Tab ? 1 : -1)+items.length)%items.length;
                        root.expand(0);
                        Desktops.command("switch",items[next].id);
                    } else if (k===Qt.Key_Tab || k===Qt.Key_Backtab || k===Qt.Key_Down || k===Qt.Key_Up ||
                            (!text && (k===Qt.Key_Left || k===Qt.Key_Right))) {
                        const reverse=k===Qt.Key_Backtab || k===Qt.Key_Left || k===Qt.Key_Up;
                        const step=reverse ? -1 : 1;
                        if (root.browsing && grid.count) {
                            const delta=step*((k===Qt.Key_Down || k===Qt.Key_Up) && grid.count>3 ? 3 : 1);
                            grid.currentIndex=(grid.currentIndex+delta+grid.count*3)%grid.count;
                        } else if (!root.browsing) {
                            if (k===Qt.Key_Down || k===Qt.Key_Up)
                                root.selected=({1:2,2:1,3:1,4:5,5:4})[root.selected] ?? 2;
                            else root.selected=order[(i+step+order.length)%order.length];
                        }
                    } else if (!text && k===Qt.Key_Space && !root.detail) {
                        root.expand(Desktops.resolve(root.selected));
                    } else event.accepted=false;
                }
            }
        }
        Rectangle { y: 74; width: parent.width; height: 1; color: Theme.hairline }
        Item {
            visible: !root.browsing
            anchors.fill: parent
            ListView {
                id: tabs
                y: 88; height: 39; width: parent.width-155
                orientation: ListView.Horizontal
                model: Desktops.items
                currentIndex: Desktops.index
                clip: true; spacing: 26
                boundsBehavior: Flickable.StopAtBounds
                onCurrentIndexChanged: positionViewAtIndex(currentIndex,ListView.Contain)
                delegate: Item {
                    required property var modelData
                    required property int index
                    readonly property bool chosen: modelData.id===Desktops.current
                    width: Math.min(230,tabText.implicitWidth+4); height: 39
                    Text {
                        id: tabText
                        width: parent.width; y: 4
                        text: parent.modelData.name; textFormat: Text.PlainText
                        font.family: Theme.sans; font.pixelSize: 17; font.weight: Font.Medium
                        elide: Text.ElideRight
                        color: parent.chosen ? Theme.primary : tabHover.hovered ? Theme.ink : Theme.muted
                    }
                    Rectangle { visible: parent.chosen; anchors.bottom: parent.bottom; width: parent.width; height: 2; color: Theme.primary }
                    HoverHandler { id: tabHover; cursorShape: Qt.PointingHandCursor }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: if (!parent.chosen) Desktops.command("switch",parent.modelData.id) }
                }
            }
            Text {
                anchors.right: parent.right; y: 96
                text: "Manage sessions   ↗"; font.family: Theme.sans; font.pixelSize: 14
                color: manageHover.hovered ? Theme.primary : Theme.inkDim
                HoverHandler { id: manageHover; cursorShape: Qt.PointingHandCursor }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.launch("manage") }
            }
            Row {
                y: 143; spacing: 17
                Repeater {
                    id: privateCards
                    model: root.spaces.filter(s=>s.number>=2 && s.number<=4)
                    WorkspaceCard { required property var modelData; space: modelData; overview: root; width: 362; height: 336 }
                }
            }
            Text {
                y: 502
                text: "Shared"; font.family: Theme.serif; font.italic: true; font.pixelSize: 23
                color: Theme.inkDim
            }
            Rectangle { x: 92; y: 518; width: parent.width-92; height: 1; color: Theme.hairline }
            Row {
                y: 545; spacing: 18
                Repeater {
                    id: sharedCards
                    model: root.spaces.filter(s=>s.number===1 || s.number===5)
                    WorkspaceCard { required property var modelData; space: modelData; overview: root; width: 551; height: 130; compact: true }
                }
            }
        }
        Item {
            anchors.fill: parent
            visible: root.browsing
            Text {
                y: 92
                text: "‹   All workspaces"; color: Theme.primary; font.family: Theme.sans; font.pixelSize: 15
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.expand(0) }
            }
            Text {
                anchors.centerIn: parent; visible: !grid.count
                text: "No matching windows"; font.family: Theme.serif; font.italic: true; font.pixelSize: 24; color: Theme.muted
            }
            GridView {
                id: grid
                anchors.horizontalCenter: parent.horizontalCenter; y: 129; width: count===1 ? 770 : page.width; height: 542
                model: root.results
                cellWidth: width/Math.min(3,Math.max(1,count)); cellHeight: count===1 ? 530 : count===2 ? 412 : 270
                clip: true
                keyNavigationEnabled: false
                boundsBehavior: Flickable.StopAtBounds
                delegate: Rectangle {
                    id: tile
                    required property var modelData
                    required property int index
                    width: grid.cellWidth-16; height: grid.cellHeight-14
                    color: Theme.page; radius: Theme.pageRadius
                    border.color: grid.currentIndex===index ? Theme.primary : Theme.hairline
                    WindowPreview {
                        x: 9; y: 9; width: parent.width-18; height: parent.height-69
                        client: tile.modelData
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: root.openWindow(tile.modelData) }
                    }
                    WindowRow { x: 6; y: parent.height-59; width: parent.width-12; client: tile.modelData; overview: root; movable: false }
                    Text {
                        x: 16; y: parent.height-27; width: parent.width-32
                        readonly property int ws: tile.modelData.workspace?.id ?? 0
                        text: (Desktops.owner(ws)?.name || "Shared")+"   ·   "+root.roman(Desktops.logical(ws))
                        textFormat: Text.PlainText; elide: Text.ElideRight
                        font.family: Theme.mono; font.pixelSize: 11; color: Theme.primary
                    }
                }
            }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter; y: 696
            text: root.browsing ? "↑ ↓  Select      Enter  Focus      Esc  Back" : "1–5  Jump      Space  Expand      Drag to move      Esc  Close"
            font.family: Theme.sans; font.pixelSize: 13; color: Theme.muted
        }
    }
    Rectangle {
        visible: root.dragging
        x: Math.min(root.width-width-8,root.pointer.x+10); y: root.pointer.y+14
        height: 37; width: 240; color: Theme.raised; radius: 5; border.color: Theme.primary
        Text {
            anchors.centerIn: parent; width: parent.width-24
            text: root.dragged?.title ?? ""; textFormat: Text.PlainText; elide: Text.ElideRight
            font.family: Theme.sans; font.pixelSize: 14; color: Theme.ink
        }
    }
}
