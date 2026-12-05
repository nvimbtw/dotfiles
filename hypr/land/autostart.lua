hl.on("hyprland.start", function()
    hl.exec_cmd("sleep 1 && systemctl --user start xdg-desktop-portal-hyprland xdg-desktop-portal")
    hl.exec_cmd("systemctl --user import-environment WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE DISPLAY && systemctl --user start voxtype.service")

    -- Refresh the compositor connection before starting the supervised idle
    -- daemon, including on sessions started without a systemd session wrapper.
    hl.exec_cmd("systemctl --user import-environment WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE && systemctl --user start hypridle.service")

    -- Marble. Border colours are pushed in with `hyprctl keyword`, which a
    -- Hyprland restart drops, so the switch is re-applied here. It also
    -- re-resolves `auto` against the clock, so a login after 20:00 comes up
    -- dark. Waits for the portal, since the GTK/Ghostty half of the switch
    -- goes through it.
    hl.timer(function()
        hl.exec_cmd("~/.config/theme/theme apply")
    end, { timeout = 2500, type = "oneshot" })
    hl.exec_cmd("vesktop")
    hl.exec_cmd("gammastep")
    hl.exec_cmd("mpd")
    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")
    hl.exec_cmd("rfkill block bluetooth")

    -- The wallpaper itself comes from `theme apply` above, which picks the
    -- render matching the mode (theme/wallpaper.conf). Only the daemon is
    -- started here, and it is started before that timer fires.
    hl.exec_cmd("awww-daemon")

    -- The shell: bar, island, notifications, launcher, lock (~/.config/quickshell).
    hl.exec_cmd("qs -d --no-duplicate")

    hl.timer(function()
        hl.exec_cmd("ghostty")
    end, { timeout = 2000, type = "oneshot" })

    hl.exec_cmd("nu ~/.config/scripts/sort_downloads.nu >> ~/.local/share/sort-downloads.log 2>&1")
end)
