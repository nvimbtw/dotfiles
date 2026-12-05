-- The greeter's compositor: a bare Hyprland that only shows the Marble
-- greeter (Quickshell) and exits when the greeter does — at which point
-- greetd starts your real session. Deployed to /etc/greetd/hyprland.lua.

hl.monitor({ output = "eDP-1", mode = "2560x1600@60", position = "0x0", scale = 2 })
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1 })

hl.env("XCURSOR_THEME", "Marble")
hl.env("HYPRCURSOR_THEME", "Marble")
hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("MARBLE_COLORS", "/etc/greetd/marble/colors.json")
hl.env("QT_QPA_PLATFORM", "wayland")

hl.config({
    input = {
        kb_layout = "us,si",
        kb_options = "caps:swapescape,grp:win_space_toggle",
        touchpad = { natural_scroll = true },
    },
    misc = {
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
        force_default_wallpaper = 0,
        background_color = 0x181616,
    },
    animations = { enabled = false },
    decoration = { blur = { enabled = false }, shadow = { enabled = false } },
})

hl.on("hyprland.start", function()
    -- when the greeter quits (after launching your session), so does this
    hl.exec_cmd("sh -c 'qs -p /etc/greetd/marble; hyprctl dispatch \"hl.dsp.exit()\"'")
end)
