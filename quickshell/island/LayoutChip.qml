import QtQuick
import "../services"
import "../components"
import ".."

// Typing in another language: keyboard · the mark · its short name.
// English is the default and shows nothing. Click to switch back.
Chip {
    id: root

    // the live name while it matters; the last one while it fades out
    property string held: "SL"
    readonly property string shown: Keyboard.english ? held : Keyboard.short
    Connections {
        target: Keyboard
        function onShortChanged() {
            if (!Keyboard.english)
                root.held = Keyboard.short;
        }
    }

    leading: Text {
        text: "󰌌"
        color: Theme.sand
        font.family: Theme.icons
        font.pixelSize: 13
    }
    trailing: Text {
        text: root.shown
        color: Theme.sand
        font.family: Theme.mono
        font.pixelSize: Theme.textSm
        font.weight: Font.Medium
        font.letterSpacing: 1
    }
}
