import QtQuick
import Quickshell
import Quickshell.Io
import "island"
import "services"

FloatingWindow {
    id: win
    implicitWidth: 720
    implicitHeight: 510
    visible: true
    color: "transparent"
    FileView { id: file; path: Quickshell.shellDir + "/shots.json"; blockLoading: true }
    property var shots: JSON.parse(file.text() || "[]")
    property int index: -1
    function next() {
        if (++index >= shots.length) { console.log("gallery complete", shots.length); Qt.quit(); return }
        const scene = shots[index]
        Sample.data = scene.data
        pill.osdKind = scene.data.osd ?? ""
        pill.budsNews = !!scene.data.budsNews
        pill.privacyNews = !!scene.data.privacyNews
        pill.finderMode = scene.data.finderMode ?? "apps"
        pill.launcherOpen = !!scene.data.launcherOpen
        pill.timerOpen = !!scene.data.timerOpen
        pill.playerOpen = !!scene.data.playerOpen
        pill.preferred = scene.main
        settle.restart()
    }
    Timer { interval: 150; running: true; onTriggered: win.next() }
    Timer {
        id: settle
        interval: 50
        onTriggered: {
            const scene = win.shots[win.index]
            if (pill.kind !== scene.main || pill.bubbleKind !== scene.side) {
                console.error("gallery selection", win.index, scene.main, scene.side, pill.kind, pill.bubbleKind)
                Qt.quit()
                return
            }
            canvas.grabToImage(result => {
                if (!result.saveToFile(OUTPUT + "/" + win.index + ".png")) { Qt.quit(); return }
                win.next()
            }, Qt.size(canvas.width * 2, canvas.height * 2))
        }
    }
    Rectangle {
        id: canvas
        color: Theme.frame
        width: Math.ceil(pill.x + pill.width + (pill.bubbleKind ? 28 : 0) + 10)
        height: Math.ceil(pill.height + 16)
        Island {
            id: pill
            x: 10 + (dots.shown ? dots.width + 9 : 0)
            y: 7
        }
    }
}
