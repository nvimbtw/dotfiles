import QtQuick
import "../services"
import "../components"
import ".."

// A timer running: a ring that fills, then the time left — no mark, with or
// without the bubble beside it. The last ten seconds go terracotta; paused
// goes grey. Click to open the card.
Chip {
    id: root
    leadToEdge: true
    readonly property color tone: Timers.closing ? Theme.terracotta : Timers.paused ? Theme.muted : Theme.sand

    leading: Ring {
        progress: Timers.progress
        color: root.tone
    }
    trailing: Text {
        text: Timers.fmt(Timers.remaining)
        color: root.tone
        font.family: Theme.mono
        font.pixelSize: Theme.textSm
        font.weight: Font.Medium
        font.features: { "tnum": 1 }
    }
}
