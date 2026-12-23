-- Programs
local mainMod = "ALT"
local terminal = "ghostty"
-- Everything that used to be rofi is the island's finder now (Quickshell).
-- Apps, windows and run are native; the script menus in quickshell/menus
-- ask through `marble-menu`, a dmenu stand-in that opens on the island.
local menus = "~/.config/quickshell/menus/"

-- Screenshots
hl.bind("Print", hl.dsp.exec_cmd("~/.config/hypr/scripts/screenshot.sh"))
hl.bind(mainMod .. " + Print", hl.dsp.exec_cmd("hyprshot -m region -o ~/Pictures/Screenshots"))

-- Finder submap: Alt+Space, then a letter
hl.bind(mainMod .. " + Space", hl.dsp.submap("finder"))
hl.define_submap("finder", function()
    hl.bind("V", function()
        hl.dispatch(hl.dsp.exec_cmd("python3 ~/.config/quickshell/tools/review.py finder"))
        hl.dispatch(hl.dsp.submap("reset"))
    end)
    hl.bind("D", function()
        hl.dispatch(hl.dsp.exec_cmd("qs ipc call launcher toggle"))
        hl.dispatch(hl.dsp.submap("reset"))
    end)
    hl.bind("W", function()
        hl.dispatch(hl.dsp.exec_cmd("qs ipc call launcher windows"))
        hl.dispatch(hl.dsp.submap("reset"))
    end)
    hl.bind("R", function()
        hl.dispatch(hl.dsp.exec_cmd("qs ipc call launcher run"))
        hl.dispatch(hl.dsp.submap("reset"))
    end)
    hl.bind("P", function()
        hl.dispatch(hl.dsp.exec_cmd("qs ipc call launcher passwords"))
        hl.dispatch(hl.dsp.submap("reset"))
    end)
    hl.bind("S", function()
        hl.dispatch(hl.dsp.submap("reset"))
        hl.exec_cmd("qs ipc call launcher summon")
    end)
    hl.bind("SHIFT + S", function()
        hl.dispatch(hl.dsp.exec_cmd(menus .. "systemControl.sh"))
        hl.dispatch(hl.dsp.submap("reset"))
    end)
    hl.bind("G", function()
        hl.dispatch(hl.dsp.exec_cmd(menus .. "web-search.sh"))
        hl.dispatch(hl.dsp.submap("reset"))
    end)
    hl.bind("K", function()
        hl.dispatch(hl.dsp.exec_cmd(menus .. "calc.sh"))
        hl.dispatch(hl.dsp.submap("reset"))
    end)
    hl.bind("T", function()
        hl.dispatch(hl.dsp.exec_cmd(menus .. "tasks.sh"))
        hl.dispatch(hl.dsp.submap("reset"))
    end)
    hl.bind("C", function()
        hl.dispatch(hl.dsp.exec_cmd("cliphist list | marble-menu -p Clipboard -display-columns 2 | cliphist decode | wl-copy"))
        hl.dispatch(hl.dsp.submap("reset"))
    end)
    hl.bind("B", function()
        hl.dispatch(hl.dsp.exec_cmd(menus .. "bluetooth.sh"))
        hl.dispatch(hl.dsp.submap("reset"))
    end)
    hl.bind("N", function()
        hl.dispatch(hl.dsp.exec_cmd("qs ipc call launcher wifi"))
        hl.dispatch(hl.dsp.submap("reset"))
    end)
    hl.bind("M", function()
        hl.dispatch(hl.dsp.exec_cmd(menus .. "pacman.sh"))
        hl.dispatch(hl.dsp.submap("reset"))
    end)
    hl.bind("SHIFT + T", function()
        hl.dispatch(hl.dsp.exec_cmd("qs ipc call launcher timer"))
        hl.dispatch(hl.dsp.submap("reset"))
    end)
    hl.bind("escape", hl.dsp.submap("reset"))
end)

-- One search over all of the above, and more (quickshell/services/Search.qml)
hl.bind("SUPER + K", hl.dsp.exec_cmd("qs ipc call launcher all"), { description = "Find or run anything" })

-- A bare Super tap opens the overview. Cancel as soon as another key
-- joins it, including compositor-independent layout switching via Super+Space.
local superKey
hl.on("input.keyboard.key", function(code, _, state)
    if code == 133 or code == 134 then
        if state == 1 then
            superKey = hl.get_current_submap() == "" and code or nil
        elseif state == 0 and superKey == code then
            superKey = nil
            hl.exec_cmd("qs ipc call launcher overview")
        end
    elseif state == 1 then
        superKey = nil
    end
end)

-- Basic Binds
-- Voxtype: tap once to record, tap again to transcribe and paste.
hl.bind("SUPER + Z", hl.dsp.exec_cmd("~/.config/quickshell/bin/dictate"),
    { description = "Start/stop voice dictation" })
hl.bind(mainMod .. " + W", hl.dsp.exec_cmd("cliphist wipe"))
hl.bind(mainMod .. " + Return", hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + SHIFT + Q", hl.dsp.window.close())
-- Shell (Quickshell). Each falls back to the old tool if the shell is down,
-- so a crashed shell never leaves you without a lock or a launcher.
hl.bind(mainMod .. " + R", hl.dsp.exec_cmd("~/.config/quickshell/bin/restart-shell"))
hl.bind(mainMod .. " + C", hl.dsp.exec_cmd("qs ipc call player toggle"))
hl.bind(mainMod .. " + U", hl.dsp.exec_cmd("qs ipc call stats toggle"))
hl.bind(mainMod .. " + N", hl.dsp.exec_cmd("qs ipc call tray toggle"))
hl.bind(mainMod .. " + SHIFT + N", hl.dsp.exec_cmd("qs ipc call notifs dnd"))
hl.bind(mainMod .. " + Y", hl.dsp.exec_cmd("qs ipc call lockscreen lock || hyprlock"))
hl.bind(mainMod .. " + F", hl.dsp.exec_cmd("/home/x_x/Downloads/organize_downloads.sh"))

-- Focus
hl.bind(mainMod .. " + h", hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + l", hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. " + k", hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + j", hl.dsp.focus({ direction = "down" }))

-- Move window
hl.bind(mainMod .. " + SHIFT + h", hl.dsp.window.move({ direction = "left" }))
hl.bind(mainMod .. " + SHIFT + l", hl.dsp.window.move({ direction = "right" }))
hl.bind(mainMod .. " + SHIFT + k", hl.dsp.window.move({ direction = "up" }))
hl.bind(mainMod .. " + SHIFT + j", hl.dsp.window.move({ direction = "down" }))

-- Alt focuses, Alt+Shift moves, Alt+Ctrl resizes. Alt+S opens named sizes.
require("land.floating").setup(mainMod)

local sessions = require("land.sessions")
sessions.setup(mainMod)
require("land.stacks").setup(mainMod)
require("land.guide").setup()

-- Mouse workspace scroll
hl.bind(mainMod .. " + mouse_down", function() sessions.step(1) end)
hl.bind(mainMod .. " + mouse_up", function() sessions.step(-1) end)

-- Brightness
-- through the shell so the island can show the level (sysfs backlight has no
-- change events to watch)
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("qs ipc call brightness up || brightnessctl set +5%"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("qs ipc call brightness down || brightnessctl set 5%-"), { locked = true, repeating = true })

-- Volume (was bindel — now hl.bind with locked + repeating flags)
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+"),
    { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"),
    { locked = true, repeating = true })

-- Mouse binds (was bindm — now hl.bind with { mouse = true })
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- The Intel HID switch reports the folded posture independently of the lid.
local tablet_switch = (os.getenv("XDG_CONFIG_HOME") or os.getenv("HOME") .. "/.config")
    .. "/quickshell/bin/tablet-switch"
hl.bind("switch:on:Intel HID switches", hl.dsp.exec_cmd(string.format("%q on", tablet_switch)), { locked = true })
hl.bind("switch:off:Intel HID switches", hl.dsp.exec_cmd(string.format("%q off", tablet_switch)), { locked = true })
