import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Started on the compositor's lock event, for both Quickshell and Hyprlock.
ShellRoot {
    settings.watchFiles: false

    IdleMonitor {
        id: idle
        timeout: 60
        respectInhibitors: false
        onIsIdleChanged: {
            if (isIdle)
                checkLock.running = true
            else
                wake.running = true
        }
    }

    Process {
        id: checkLock
        command: ["hyprctl", "-j", "locked"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (idle.isIdle && text && JSON.parse(text).locked === true)
                    blank.running = true
            }
        }
    }

    Process {
        id: blank
        command: ["hyprctl", "dispatch", 'hl.dsp.dpms({ action = "disable" })']
        // Input can arrive while the compositor is processing the request.
        onExited: if (!idle.isIdle) wake.running = true
    }

    Process {
        id: wake
        command: ["hyprctl", "dispatch", 'hl.dsp.dpms({ action = "enable" })']
    }
}
