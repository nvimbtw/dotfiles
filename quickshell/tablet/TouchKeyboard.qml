import QtQuick
import QtQuick.Layouts
import ".."

ColumnLayout {
    id: keyboard

    property bool privateInput: false
    property bool slovenian: false
    property bool shift: false
    property bool caps: false
    property bool control: false
    property bool alt: false
    signal key(string value, bool named, var modifiers)
    signal hideRequested
    spacing: 5

    function characters(normal, shifted) {
        return Array.from(normal, (value, index) => ({ value: value, shifted: shifted?.[index] ?? value.toUpperCase() }));
    }

    function command(label, value, units = 1) {
        return { label: label, value: value, units: units, named: true };
    }

    function modifier(label, name, units) {
        return { label: label, modifier: name, units: units };
    }

    function press(spec, value) {
        if (spec.modifier) {
            keyboard[spec.modifier] = !keyboard[spec.modifier];
            return;
        }
        if (spec.value === "Hide" || (privateInput && spec.value === "Escape")) {
            hideRequested();
            return;
        }
        if (spec.value === "Language") {
            slovenian = !slovenian;
            return;
        }

        const modifiers = [];
        if (control)
            modifiers.push("ctrl");
        if (alt)
            modifiers.push("alt");
        if (shift && (control || alt || spec.named))
            modifiers.push("shift");
        key(modifiers.length && !spec.named ? spec.value : value, !!spec.named, modifiers);
        shift = false;
        control = false;
        alt = false;
    }

    onVisibleChanged: {
        if (!visible) {
            shift = false;
            caps = false;
            control = false;
            alt = false;
        }
    }

    readonly property var rows: [
        [command("Esc", "Escape"), ...characters("\x601234567890-=", "~!@#$%^&*()_+"), command("Backspace", "BackSpace", 1.65)],
        [command("Tab", "Tab", 1.4), ...characters(slovenian ? "qwertzuiopšđž" : "qwertyuiop[]\\",
            slovenian ? undefined : "QWERTYUIOP{}|")],
        [modifier("Caps", "caps", 1.65), ...characters(slovenian ? "asdfghjklčć" : "asdfghjkl;'",
            slovenian ? undefined : "ASDFGHJKL:\""), command(privateInput ? "Unlock" : "Enter", "Return", 1.8)],
        [modifier("Shift", "shift", 2), ...characters(slovenian ? "yxcvbnm,.-" : "zxcvbnm,./",
            slovenian ? "YXCVBNM;:_" : "ZXCVBNM<>?"), modifier("Shift", "shift", 2)],
        [
            ...(privateInput ? [] : [modifier("Ctrl", "control", 1.2), modifier("Alt", "alt", 1.2)]),
            command(slovenian ? "SL" : "EN", "Language", 1.2), { label: "Space", value: " ", units: privateInput ? 6.4 : 5 },
            command("←", "Left"), command("↑", "Up"), command("↓", "Down"), command("→", "Right"), command("Hide", "Hide", 1.4)
        ]
    ]

    Repeater {
        model: keyboard.rows
        Item {
            id: keyRow
            required property var modelData
            readonly property real units: modelData.reduce((sum, spec) => sum + (spec.units ?? 1), 0)
            readonly property real unit: (width - (modelData.length - 1) * keys.spacing) / units
            Layout.fillWidth: true
            Layout.preferredHeight: 44

            Row {
                id: keys
                spacing: 5

                Repeater {
                    model: keyRow.modelData
                    Rectangle {
                        id: keycap
                        required property var modelData
                        readonly property bool letter: !!modelData.value && /^[a-zščćžđ]$/i.test(modelData.value)
                        readonly property bool useShift: letter && keyboard.caps ? !keyboard.shift : keyboard.shift
                        readonly property string value: useShift ? modelData.shifted ?? modelData.value ?? "" : modelData.value ?? ""
                        readonly property bool selected: !!modelData.modifier && keyboard[modelData.modifier]
                        width: keyRow.unit * (modelData.units ?? 1)
                        height: keyRow.height
                        radius: 5
                        color: keyTap.pressed || selected ? Theme.sunk : modelData.label ? Theme.page : Theme.raised
                        border.width: 1
                        border.color: selected ? Theme.primary : Theme.alpha(Theme.hairline, 0.66)
                        enabled: !keyboard.privateInput || !["Tab", "Up", "Down"].includes(modelData.value)
                        opacity: enabled ? 1 : 0.45

                        Accessible.role: Accessible.Button
                        Accessible.name: modelData.value === "BackSpace" ? "Backspace" : legend.text
                        Accessible.onPressAction: if (enabled) keyboard.press(modelData, value)

                        Text {
                            id: legend
                            anchors.centerIn: parent
                            text: keycap.modelData.label ?? (keycap.letter ? keycap.value.toUpperCase() : keycap.value)
                            color: keycap.selected ? Theme.primary : keycap.modelData.label ? Theme.inkDim : Theme.ink
                            font.family: Theme.mono
                            font.pixelSize: keycap.modelData.label ? Theme.textMd : 17
                        }

                        Text {
                            visible: !!keycap.modelData.shifted && !keycap.letter && keycap.modelData.shifted !== keycap.modelData.value
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.margins: 4
                            text: keycap.useShift ? keycap.modelData.value ?? "" : keycap.modelData.shifted ?? ""
                            color: Theme.muted
                            font.family: Theme.mono
                            font.pixelSize: Theme.textXs
                        }

                        TapHandler {
                            id: keyTap
                            onTapped: keyboard.press(keycap.modelData, keycap.value)
                        }
                    }
                }
            }
        }
    }
}
