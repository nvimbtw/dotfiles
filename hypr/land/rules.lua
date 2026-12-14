hl.workspace_rule({ workspace = 1, monitor = "eDP-1", persistent = true })
hl.workspace_rule({ workspace = 2, monitor = "eDP-1", persistent = true })
hl.workspace_rule({ workspace = 3, monitor = "eDP-1", persistent = true })
hl.workspace_rule({ workspace = 4, monitor = "eDP-1", persistent = true })
hl.workspace_rule({ workspace = 5, monitor = "eDP-1", persistent = true })
hl.workspace_rule({ workspace = 6, monitor = "HDMI-A-1", persistent = false })
hl.workspace_rule({ workspace = 7, monitor = "HDMI-A-1", persistent = false })
hl.workspace_rule({ workspace = 8, monitor = "HDMI-A-1", persistent = false })
hl.workspace_rule({ workspace = 9, monitor = "HDMI-A-1", persistent = false })
hl.workspace_rule({ workspace = 10, monitor = "HDMI-A-1", persistent = false })

-- Terminal and browser shortcuts stay local. These apps have fixed homes.
hl.window_rule({
    match = { class = "^com[.]t3tools[.]T3Code$" },
    workspace = "1 silent",
})
hl.window_rule({
    match = { class = "^(vesktop|spotify|Spotify)$" },
    workspace = "5 silent",
})

hl.window_rule({
    match = { class = "^com[.]gabm[.]satty$" },
    float = true,
    size = "(monitor_w*0.75) (monitor_h*0.75)",
    center = true,
})

-- ── The shell's surfaces ─────────────────────────────────────────────────
-- Quickshell (bar, island, tray) animates itself — springs, page slides,
-- stepped flora — so the compositor keeps its hands off: no fade or popin
-- on top, which would blur every one of those into mush. The rice is
-- opaque now, so nothing is blurred either.
-- Lower order values are drawn last. Keep the island over the bar when
-- both surfaces move to the overlay layer, and new menus over the island.
local layer_order = {
    ["marble-island"] = -1,
    ["marble-tablet-rail"] = -2,
    ["marble-keyboard"] = -3,
    ["marble-tablet-menu"] = -3,
    ["marble-overview"] = -5,
    ["marble-turn"] = -10, -- the turning page covers everything
}
for _, ns in ipairs({ "marble-bar", "marble-island", "marble-tray", "marble-stats", "marble-keyboard", "marble-tablet-menu", "marble-tablet-rail", "marble-overview", "marble-turn" }) do
    hl.layer_rule({
        name    = ns .. "-still",
        match   = { namespace = "^" .. ns .. "$" },
        no_anim = true,
        order   = layer_order[ns],
    })
end
