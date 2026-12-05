pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

// The notification daemon (replaces swaync). Every notification is kept in
// the tray until dismissed; the newest unseen one is handed to the island as
// a toast. Toasts queue — one at a time, the island never stacks cards.
Singleton {
    id: root

    property bool dnd: false
    readonly property var list: server.trackedNotifications.values.slice().reverse()
    readonly property int count: list.length

    // the toast currently on the island (null when none)
    property var toast: null
    property var queue: []

    // Two senders get their own island views instead of a toast (both still
    // land in the tray):
    //   hyprshot  → `shot`: the screenshot itself, as a thumbnail
    //   T3 Code   → `agent`: a thread finished / needs you / failed
    property var shot: null      // { path, n }
    property var agent: null     // { state: done|input|failed, title, n }
    readonly property var t3Titles: ({
            "Thread completed": "done",
            "Input needed": "input",
            "Approval needed": "input",
            "Guest request": "input",
            "Thread failed": "failed",
            "Usage limit reached": "failed"
        })
    function isT3(n) {
        return (n.summary in t3Titles) && /t3/i.test((n.appName || "") + " " + (n.desktopEntry || ""));
    }
    function clearAgent() {
        agent = null;
    }
    function clearShot() {
        shot = null;
    }

    // per-notification arrival time; Notification has none of its own
    property var stamps: ({})

    signal arrived(var n)

    function stamp(n) {
        return stamps[n.id] ?? Date.now();
    }

    function ago(n, now) {
        const s = Math.max(0, Math.floor((now - stamp(n)) / 1000));
        if (s < 60)
            return "now";
        if (s < 3600)
            return Math.floor(s / 60) + "m";
        if (s < 86400)
            return Math.floor(s / 3600) + "h";
        return Math.floor(s / 86400) + "d";
    }

    function next() {
        if (!queue.length) {
            toast = null;
            return;
        }
        // skip anything closed while it waited its turn (the tracked model
        // updates a tick late, so ask each notification itself)
        const q = queue.filter(n => n && n.tracked);
        toast = q.length ? q.shift() : null;
        queue = q;
    }

    function dismissToast() {
        toastTimer.stop();
        next();
    }

    function clearAll() {
        for (const n of server.trackedNotifications.values.slice())
            n.dismiss();
        toast = null;
        queue = [];
    }

    NotificationServer {
        id: server
        keepOnReload: true
        bodySupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: false
        actionsSupported: true
        imageSupported: true
        persistenceSupported: true

        onNotification: n => {
            n.tracked = true;
            const s = Object.assign({}, root.stamps);
            s[n.id] = Date.now();
            root.stamps = s;
            root.arrived(n);
            if (root.dnd && n.urgency !== NotificationUrgency.Critical)
                return;
            if (n.appName === "Hyprshot") {
                // the path arrives as the icon, the image hint, or in the body
                const fromBody = ((n.body || "").match(/<i>(.+?)<\/i>/) || [])[1] || "";
                const cand = [n.appIcon, n.image, fromBody].map(x => String(x || "").replace(/^file:\/\//, "")).find(x => x.startsWith("/"));
                if (cand) {
                    root.shot = { path: cand, n };
                    return;
                }
            }
            if (root.isT3(n)) {
                root.agent = { state: root.t3Titles[n.summary], title: n.body || n.summary, n };
                return;
            }
            // a replacement for the toast on screen updates it in place
            if (root.toast && root.toast.id === n.id) {
                toastTimer.restart();
                return;
            }
            root.queue = root.queue.concat([n]);
            if (!root.toast)
                root.next();
        }
    }

    // How long a toast stays: the sender's wish within sane bounds, longer
    // for long bodies, forever for critical.
    readonly property int toastMs: {
        if (!toast)
            return 0;
        if (toast.urgency === NotificationUrgency.Critical)
            return 0;
        const wish = toast.expireTimeout > 0 ? toast.expireTimeout : 0;
        const reading = 3500 + Math.min(4000, (toast.body?.length ?? 0) * 35);
        return wish > 0 ? Math.max(2500, Math.min(wish, 12000)) : reading;
    }

    property bool hold: false   // the pointer is on the toast
    Timer {
        id: toastTimer
        interval: root.toastMs
        running: root.toast !== null && root.toastMs > 0 && !root.hold
        onTriggered: root.next()
    }
    onToastChanged: if (toast) toastTimer.restart()

    Connections {
        target: root.toast
        function onClosed() {
            root.next();
        }
    }

    IpcHandler {
        target: "notifs"
        function dnd(): void {
            root.dnd = !root.dnd;
        }
        function clear(): void {
            root.clearAll();
        }
    }
}
