import QtQuick
import "../services"
import "../components"
import ".."

// Earbuds in, nothing playing: their glyph · the mark · the battery.
Chip {
    id: root
    leading: Text {
        text: Buds.icon
        color: Theme.ink
        font.family: Theme.icons
        font.pixelSize: 13
    }
    trailing: Text {
        text: Buds.batteryText
        color: Buds.low ? Theme.terracotta : Theme.inkDim
        font.family: Theme.mono
        font.pixelSize: Theme.textSm
    }
}
