pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Marble, dark only, opaque. Every hex comes from theme/out/dark/colors.json
// (generated from marble.json by `theme build`), so `theme sync` repaints the
// shell on the next reload. Components name roles, never palette keys.
//
// Two shapes, one rule:
//   PAGES are square (radius 2) and sit on the frame: bar, tray, lock.
//   The ISLAND is soft (a capsule) because it is the one thing that moves —
//   and everything it gives birth to (toasts, the player, the launcher, OSD)
//   keeps its softness, because it *is* the island, grown.
Singleton {
    id: root

    FileView {
        id: file
        // MARBLE_COLORS lets the login greeter (which runs as its own user,
        // from /etc/greetd/marble) point at its own copy
        path: Quickshell.env("MARBLE_COLORS") || Quickshell.env("HOME") + "/.config/theme/out/dark/colors.json"
        blockLoading: true
        watchChanges: true
        onFileChanged: reload()
    }

    readonly property var json: {
        try {
            return JSON.parse(file.text());
        } catch (e) {
            return {};
        }
    }
    readonly property var p: json.palette ?? ({})

    function c(key, fallback) {
        return p[key] ?? fallback;
    }

    // ── grounds ── (darkest → lightest)
    readonly property color frame: c("bg_dim", "#12120f")      // the bar: the edge of the page
    readonly property color page: c("bg", "#181616")           // terminal / desktop ground
    readonly property color raised: c("bg_raised", "#232221")  // panels, cards
    readonly property color shade: c("bg_shade", "#2a2827")    // hover, wells
    readonly property color sunk: c("bg_sunk", "#333130")      // selection
    readonly property color float_: c("bg_float", "#383635")   // the highest sheet
    readonly property color island: c("shadow", "#0d0c0c")     // the island is a hole in the page

    // ── rules ──
    readonly property color hairline: c("edge_dim", "#494644")
    readonly property color edge: c("edge", "#514d4c")
    readonly property color edgeStrong: c("edge_strong", "#68625f")

    // ── ink ──
    readonly property color ink: c("fg", "#c5c9c5")
    readonly property color inkDim: c("fg_dim", "#a6a69c")
    readonly property color muted: c("fg_muted", "#8c8480")

    // ── accents ──
    readonly property color primary: c("blue", "#8ea1b5")
    readonly property color leaf: c("green", "#87a987")
    readonly property color teal: c("teal", "#7ab2a4")
    readonly property color sand: c("yellow", "#c4b28a")
    readonly property color clay: c("clay", "#c2a184")
    readonly property color red: c("red", "#c4746e")
    readonly property color terracotta: c("terracotta", "#d97145")
    readonly property color violet: c("violet", "#938ea6")

    function alpha(col, a) {
        return Qt.rgba(col.r, col.g, col.b, a);
    }

    // ── type ──
    // Fraunces: the voice — mastheads, the clock, the mark.
    // Adwaita Sans: prose — titles and bodies people read.
    // Monaspace Neon: figures — times, percentages, anything tabular.
    readonly property string serif: "Fraunces"
    readonly property string sans: "Adwaita Sans"
    readonly property string mono: "MonaspiceNe Nerd Font"
    readonly property string icons: "MonaspiceNe Nerd Font"

    readonly property int textXs: 10
    readonly property int textSm: 11
    readonly property int textMd: 12
    readonly property int textLg: 14
    readonly property int textXl: 18

    // ── measure ──
    readonly property int barHeight: 30
    readonly property int gutter: 14
    readonly property int pageRadius: 2
    readonly property int cardRadius: 18

    // ── motion ──
    // One vocabulary for the shell and Hyprland (hypr/land/animations.lua):
    //   arrive   decelerates into place with the faintest overshoot
    //   leave    accelerates away, shorter than it arrived
    //   spring   the island — mass, not a curve; retargets keep velocity
    //   step     paper: held frames, never tweened
    readonly property int fast: 110
    readonly property int base: 170
    readonly property int slow: 260
    readonly property var arrive: [0.22, 1.12, 0.36, 1, 1, 1]
    readonly property var leave: [0.4, 0, 0.9, 0.6, 1, 1]
    readonly property real springK: 5.5
    readonly property real springDamping: 0.36
    readonly property int stepMs: 70
}
