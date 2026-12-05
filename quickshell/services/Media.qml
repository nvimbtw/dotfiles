pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Mpris

// The player the island talks about: the most recently started playing one,
// else the most recently seen. Pinned while the player card is open, so the
// controls never change targets under the pointer.
Singleton {
    id: root

    readonly property var players: Mpris.players.values
    property MprisPlayer pinned: null
    property MprisPlayer recent: null

    readonly property MprisPlayer player: {
        if (pinned && players.indexOf(pinned) >= 0)
            return pinned;
        const playing = players.filter(p => p.isPlaying);
        if (recent && playing.indexOf(recent) >= 0)
            return recent;
        if (playing.length)
            return playing[0];
        if (recent && players.indexOf(recent) >= 0)
            return recent;
        return players.length ? players[0] : null;
    }

    readonly property bool active: player !== null
    readonly property bool playing: player?.isPlaying ?? false
    readonly property string title: player?.trackTitle || "Nothing playing"
    readonly property string artist: player?.trackArtist || player?.identity || ""
    readonly property string art: player?.trackArtUrl ?? ""
    readonly property real length: player?.lengthSupported ? player.length : 0
    property real position: 0
    readonly property real progress: length > 0 ? Math.min(1, position / length) : 0

    function fmt(s) {
        if (!isFinite(s) || s < 0)
            return "0:00";
        s = Math.floor(s);
        const m = Math.floor(s / 60);
        return m + ":" + String(s % 60).padStart(2, "0");
    }

    Instantiator {
        model: Mpris.players
        delegate: Connections {
            required property MprisPlayer modelData
            target: modelData
            function onIsPlayingChanged() {
                if (modelData.isPlaying)
                    root.recent = modelData;
            }
        }
    }

    // MPRIS does not push position; sample it while something is playing.
    Timer {
        interval: 1000
        repeat: true
        running: root.playing
        triggeredOnStart: true
        onTriggered: {
            if (root.player?.positionSupported)
                root.position = root.player.position;
        }
    }
    onPlayerChanged: position = player?.position ?? 0
}
