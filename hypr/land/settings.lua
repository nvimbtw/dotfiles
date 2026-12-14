hl.config({
    general = {
        gaps_in = 1,
        gaps_out = 1,
        border_size = 1,
        ["col.active_border"] = "0xFF525252",
        ["col.inactive_border"] = "0x33262626",
        resize_on_border = false,
        allow_tearing = false,
        layout = "dwindle",
    },
    decoration = {
        rounding = 1,
        rounding_power = 1,
        active_opacity = 1.0,
        inactive_opacity = 1.0,
        shadow = {
            enabled = false
        },
        -- Opaque rice: nothing is translucent, so nothing is blurred. The
        -- blur passes were also a steady cost on every redraw.
        blur = {
            enabled = false,
            size = 8,
            passes = 3,
            noise = 0.008,
            contrast = 0.95,
            vibrancy = 0.1,
            vibrancy_darkness = 0.0,
            new_optimizations = true,
            xray = false,
            popups = true,
            popups_ignorealpha = 0.4,
            special = true,
        }
    },
    master = {
        new_status = "master"
    },
    misc = {
        force_default_wallpaper = 1,
        disable_hyprland_logo = true,
        key_press_enables_dpms = true,
        mouse_move_enables_dpms = true,
        -- vfr = true,
        disable_autoreload = true
    },
    debug = {
        vfr = true,
        -- Repaint the whole output on updates to avoid stale regions in mirrors.
        damage_tracking = 1,
    },
    input = {
        kb_layout = "us,si",
        kb_options = "caps:swapescape,grp:win_space_toggle",
        follow_mouse = 1,
        -- Allow drops from Alt+E onto exposed windows underneath Thunar.
        special_fallthrough = true,
        sensitivity = 0,
        touchpad = {
            natural_scroll = true,
            scroll_factor = 0.25
        },
        repeat_rate = 50,
        repeat_delay = 200
    }
})

hl.device({
    name = "epic-mouse-v1",
    sensitivity = -0.5
})
