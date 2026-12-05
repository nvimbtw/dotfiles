pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// One countdown timer, the island's to show. State is an end time on the
// wall clock (not a tick count), saved to ~/.local/state/marble/timer.json,
// so a shell restart — or a suspend — never loses or drifts it: on wake the
// remaining time is simply recomputed.
//
//   qs ipc call timer start "25m focus"     qs ipc call timer pause
//   qs ipc call timer cancel                qs ipc call timer add 60
Singleton {
    id: root

    property string label: ""
    property real duration: 0        // ms, the whole timer (grows with +1 min)
    property real endAt: 0           // epoch ms; 0 when idle
    property real pausedLeft: 0      // ms left when paused
    property bool paused: false
    property bool done: false        // rang, and not yet dismissed

    property real now: Date.now()
    readonly property bool active: endAt > 0 || paused
    readonly property real remaining: paused ? pausedLeft : Math.max(0, endAt - now)
    readonly property real progress: duration > 0 ? 1 - remaining / duration : 0
    readonly property bool closing: active && !paused && remaining < 10000

    signal rang

    function fmt(ms) {
        const s = Math.ceil(ms / 1000);
        const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60), sec = s % 60;
        const pad = n => String(n).padStart(2, "0");
        return h > 0 ? h + ":" + pad(m) + ":" + pad(sec) : m + ":" + pad(sec);
    }

    // "25m", "1h30", "1h 30m", "90s", "1:30", "2:00:00", "5" (minutes), "1.5h"
    // — followed by an optional label. Returns { ms, label } or null.
    function parse(text) {
        const t = (text || "").trim();
        let m = t.match(/^(\d+):(\d{1,2})(?::(\d{1,2}))?(?:\s+(.*))?$/);
        if (m) {
            const ms = m[3] !== undefined ? ((+m[1] * 60 + +m[2]) * 60 + +m[3]) * 1000 : (+m[1] * 60 + +m[2]) * 1000;
            return ms > 0 ? { ms, label: (m[4] || "").trim() } : null;
        }
        const re = /^(\d+(?:\.\d+)?)\s*(h|hr|hrs|hours?|m|min|mins|minutes?|s|sec|secs|seconds?)?\s*/i;
        let rest = t, ms = 0, matched = false;
        while (true) {
            m = rest.match(re);
            if (!m || !m[0].trim())
                break;
            const unit = (m[2] || (matched ? "" : "m")).toLowerCase();
            if (!unit)
                break;
            const n = parseFloat(m[1]);
            ms += unit.startsWith("h") ? n * 3600000 : unit.startsWith("s") ? n * 1000 : n * 60000;
            matched = true;
            rest = rest.slice(m[0].length);
            // a bare number after a unit ("1h30") means the next unit down
            const bare = rest.match(/^(\d+)(?=\s|$)/);
            if (bare && unit.startsWith("h")) {
                ms += +bare[1] * 60000;
                rest = rest.slice(bare[0].length).trim();
            }
        }
        if (!matched || ms <= 0 || ms > 24 * 3600000)
            return null;
        return { ms: Math.round(ms), label: rest.trim() };
    }

    function start(ms, text) {
        done = false;
        paused = false;
        label = text || "";
        duration = ms;
        endAt = Date.now() + ms;
        now = Date.now();
        save();
    }
    function startText(text) {
        const p = parse(text);
        if (p)
            start(p.ms, p.label);
        return !!p;
    }
    function pause() {
        if (!active || done)
            return;
        if (paused) {
            endAt = Date.now() + pausedLeft;
            paused = false;
        } else {
            pausedLeft = Math.max(0, endAt - Date.now());
            paused = true;
            endAt = 0;
        }
        now = Date.now();
        save();
    }
    function add(ms) {
        if (done) {
            start(ms, label);
            return;
        }
        if (!active)
            return;
        duration += ms;
        if (paused)
            pausedLeft += ms;
        else
            endAt += ms;
        save();
    }
    function cancel() {
        endAt = 0;
        paused = false;
        pausedLeft = 0;
        duration = 0;
        done = false;
        label = "";
        save();
    }
    function dismiss() {
        done = false;
        chime.running = false;
        cancel();
    }

    function ring() {
        endAt = 0;
        done = true;
        save();
        chime.running = true;
        rang();
    }

    Timer {
        interval: root.closing ? 100 : 250
        repeat: true
        running: root.active && !root.paused
        onTriggered: {
            root.now = Date.now();
            if (root.endAt > 0 && root.now >= root.endAt)
                root.ring();
        }
    }

    // the chime: twice, a breath apart
    Process {
        id: chime
        command: ["sh", "-c", "pw-play \"$1\"; sleep 0.6; pw-play \"$1\"", "sh", Quickshell.env("HOME") + "/.config/quickshell/assets/chime.wav"]
    }

    // ── persistence ─────────────────────────────────────────────────────
    FileView {
        id: store
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/marble/timer.json"
        blockLoading: true
        printErrors: false
    }
    function save() {
        store.setText(JSON.stringify({ label, duration, endAt, pausedLeft, paused }));
    }
    Component.onCompleted: {
        try {
            const s = JSON.parse(store.text() || "{}");
            label = s.label ?? "";
            duration = s.duration ?? 0;
            pausedLeft = s.pausedLeft ?? 0;
            paused = !!s.paused;
            endAt = s.endAt ?? 0;
            now = Date.now();
            // it ran out while the shell was down: ring now
            if (endAt > 0 && now >= endAt)
                ring();
        } catch (e) {}
    }

    IpcHandler {
        target: "timer"
        function start(text: string): bool {
            return root.startText(text);
        }
        function pause(): void {
            root.pause();
        }
        function cancel(): void {
            root.cancel();
        }
        function add(seconds: int): void {
            root.add(seconds * 1000);
        }
        function dismiss(): void {
            root.dismiss();
        }
        function status(): string {
            return root.active ? root.fmt(root.remaining) + (root.paused ? " paused" : "") + (root.label ? " " + root.label : "") : root.done ? "done" : "idle";
        }
    }
}
