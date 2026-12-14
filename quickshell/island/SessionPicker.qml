import QtQuick
import Quickshell
import "../services"
import ".."

IslandView {
    id: root
    required property real maxWidth
    required property real maxHeight
    signal closeRequested
    property string editing: ""
    property string error: ""
    property int target: -1
    readonly property var rows: Desktops.items.concat([{id:-1, name:"New session"}])
    implicitWidth: Math.min(maxWidth, 514)
    implicitHeight: 88 + (editing ? 48 : list.height)

    function finish(action, id, name = "") {
        closeRequested();
        Desktops.command(action, id, name);
    }
    function edit(action, item) {
        error = "";
        target = item?.id ?? -1;
        editing = action;
        field.text = action === "rename" ? item.name : "";
        field.forceActiveFocus();
        field.selectAll();
    }
    function submit() {
        const name = field.text.trim();
        if (!name) { error = "Enter a session name"; return; }
        if (Desktops.items.some(s => s.id !== target && s.name.toLowerCase() === name.toLowerCase())) {
            error = "That name is already in use"; return;
        }
        finish(editing, target, name);
    }
    function choose(i) {
        const s = rows[i];
        if (!s) return;
        if (s.id < 0) edit("new");
        else finish("switch", s.id);
    }
    function cancelEdit() {
        editing = "";
        error = "";
        list.forceActiveFocus();
    }
    onActiveChanged: if (active) {
        cancelEdit();
        list.currentIndex = Desktops.index;
        list.positionViewAtIndex(list.currentIndex, ListView.Contain);
    }

    Text {
        x: 21; y: 12
        text: root.editing === "new" ? "New session" : root.editing ? "Rename session" : "Desktop sessions"
        color: Theme.ink
        font.family: Theme.serif
        font.italic: true
        font.pixelSize: 21
    }
    Row {
        visible: !root.editing
        anchors.right: parent.right
        anchors.rightMargin: 10
        y: 19
        Repeater {
            model: ["II", "III", "IV", "Windows"]
            Text {
                required property string modelData
                required property int index
                width: index === 3 ? 67 : 43
                horizontalAlignment: Text.AlignHCenter
                text: modelData
                font.family: Theme.mono
                font.pixelSize: 11
                color: Theme.muted
            }
        }
    }
    ListView {
        id: list
        visible: !root.editing
        x: 10; y: 46
        width: parent.width - 20
        height: Math.min(root.rows.length, Math.max(1, Math.floor((root.maxHeight-88)/43)), 9) * 43
        clip: true
        model: root.rows
        keyNavigationEnabled: false
        highlightMoveDuration: 100
        highlightMoveVelocity: -1
        highlight: Rectangle { width: list.width; radius: 12; color: Theme.shade }
        Keys.onPressed: event => {
            const k = event.key, item = root.rows[currentIndex];
            event.accepted = true;
            if (k === Qt.Key_Escape) root.closeRequested();
            else if (k === Qt.Key_Down || k === Qt.Key_Tab) currentIndex = (currentIndex+1)%count;
            else if (k === Qt.Key_Up || k === Qt.Key_Backtab) currentIndex = (currentIndex+count-1)%count;
            else if (k === Qt.Key_Enter || k === Qt.Key_Return) root.choose(currentIndex);
            else if (k >= Qt.Key_1 && k <= Qt.Key_9 && k - Qt.Key_1 < Desktops.items.length) root.choose(k - Qt.Key_1);
            else if (k === Qt.Key_N && (event.modifiers & Qt.ControlModifier)) root.edit("new");
            else if (k === Qt.Key_F2 && item?.id >= 0) root.edit("rename",item);
            else if (k === Qt.Key_Delete && item?.id >= 0) root.finish("delete",item.id);
            else event.accepted = false;
        }
        delegate: Item {
            id: row
            required property int index
            required property var modelData
            readonly property bool add: modelData.id < 0
            readonly property bool selectedSession: modelData.id === Desktops.current
            readonly property var groups: add ? [] : [2,3,4].map(n => Desktops.windows(modelData.id*10+n))
            width: list.width
            height: 43
            Text {
                x: 14; anchors.verticalCenter: parent.verticalCenter
                text: row.add ? "+" : String(row.index+1)
                font.family: Theme.mono
                font.pixelSize: 13
                color: row.selectedSession || row.add ? Theme.primary : Theme.muted
            }
            Text {
                x: 46; width: parent.width - 238
                anchors.verticalCenter: parent.verticalCenter
                text: row.modelData.name
                textFormat: Text.PlainText
                elide: Text.ElideRight
                font.family: Theme.sans
                font.pixelSize: 15
                font.bold: row.selectedSession
                color: row.selectedSession ? Theme.primary : Theme.ink
            }
            Rectangle {
                visible: row.selectedSession
                x: 33; anchors.verticalCenter: parent.verticalCenter
                height: 5; width: 5; radius: 3; color: Theme.primary
            }
            Row {
                anchors.right: parent.right
                anchors.rightMargin: 67
                anchors.verticalCenter: parent.verticalCenter
                Repeater {
                    model: row.groups
                    Text {
                        required property var modelData
                        width: 43
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData.length ? (Desktops.glyph(modelData[0].lastIpcObject?.class ?? "") || "\uf2d0") : "·"
                        font.family: Theme.icons
                        font.pixelSize: 15
                        color: modelData.length ? Theme.inkDim : Theme.muted
                    }
                }
            }
            Text {
                visible: !row.add
                anchors.right: parent.right; anchors.rightMargin: 30
                anchors.verticalCenter: parent.verticalCenter
                text: row.groups.reduce((n, group) => n + group.length, 0)
                color: Theme.inkDim
                font.family: Theme.mono
                font.pixelSize: 13
            }
            TapHandler { onTapped: root.choose(row.index) }
        }
    }
    Rectangle {
        visible: !!root.editing
        x: 14; y: 46; width: parent.width-28; height: 46
        radius: 12; color: Theme.shade
        TextInput {
            id: field
            anchors.centerIn: parent
            width: parent.width - 28
            clip: true
            color: Theme.ink
            selectionColor: Theme.sunk
            selectedTextColor: Theme.ink
            font.family: Theme.sans
            font.pixelSize: 16
            maximumLength: 40
            onTextChanged: root.error = ""
            onAccepted: root.submit()
            Keys.onEscapePressed: root.cancelEdit()
        }
    }
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom; anchors.bottomMargin: 13
        color: root.error ? Theme.terracotta : Theme.inkDim
        font.family: Theme.sans
        font.pixelSize: 12
        text: root.error || (root.editing ? "Enter to save    ·    Esc to cancel"
            : "1–9  Switch     ·     Ctrl N  New     ·     F2  Rename     ·     Del  Remove empty")
    }
}
