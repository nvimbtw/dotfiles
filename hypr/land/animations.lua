-- Motion — "paper and springs". One vocabulary for the compositor and the
-- shell (quickshell/Theme.qml):
--
--   ARRIVE  things land with mass: a spring, a breath of overshoot, settled
--           in about a third of a second. Windows bloom out of 94%, like a
--           sheet laid down on the desk and pressed flat.
--   LEAVE   things go faster than they came, on a plain curve, no bounce —
--           nothing should linger on its way out.
--   PAGES   workspaces are sheets lying side by side, with a strip of desk
--           between them, and a session is a floor of its own. Going there
--           slides the desk that way (motion.lua): whole sheets, never
--           faded, so there is no murky moment with two pages at once.
--   QUIET   colour (borders, dim, fades) moves on short curves; it should be
--           felt, not watched.
--
-- Springs here are the same physics as the island: retargeting mid-flight
-- keeps the velocity, so a window moved twice in a row arcs instead of
-- snapping. Critical damping is 2·√(k·m); "settle" sits at ~0.8 of it
-- (a hair of overshoot), "glide" at ~0.98 (none). Stiff on purpose: fast
-- to arrive, no long tail creeping into place.

hl.curve("settle", { type = "spring", mass = 1, stiffness = 560, dampening = 38 })
hl.curve("glide", { type = "spring", mass = 1, stiffness = 680, dampening = 51 })
hl.curve("page", { type = "spring", mass = 1, stiffness = 900, dampening = 60 })
hl.curve("snap", { type = "spring", mass = 1, stiffness = 800, dampening = 54 })

hl.curve("leave", { type = "bezier", points = { { 0.4, 0 }, { 0.9, 0.6 } } })   -- accelerate away
hl.curve("quiet", { type = "bezier", points = { { 0.25, 0.1 }, { 0.25, 1 } } }) -- soft ease for colour
hl.curve("last", { type = "bezier", points = { { 0.9, 0 }, { 1, 0.3 } } })       -- hold, then go
hl.curve("linear", { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })

hl.config({ animations = { enabled = true } })

hl.animation({ leaf = "global", enabled = true, speed = 4, bezier = "quiet" })

-- Windows: bloom in, move on a spring, leave quickly.
hl.animation({ leaf = "windows", enabled = true, speed = 6, spring = "settle" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 6, spring = "settle", style = "popin 94%" })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 6, spring = "settle" })
-- windowsOut is in motion.lua: windows shrink back to 94%, faster than they came.

-- Fades: short and soft. Out is faster than in, always.
hl.animation({ leaf = "fade", enabled = true, speed = 3, bezier = "quiet" })
hl.animation({ leaf = "fadeIn", enabled = true, speed = 1.8, bezier = "quiet" })
hl.animation({ leaf = "fadeOut", enabled = true, speed = 2.4, bezier = "leave" })
hl.animation({ leaf = "fadeShadow", enabled = true, speed = 2.6, bezier = "quiet" })
hl.animation({ leaf = "fadeDim", enabled = true, speed = 2.6, bezier = "quiet" })

-- Layers (rofi and anything else that is not the shell). The shell's own
-- surfaces opt out in rules.lua — they animate themselves, and a compositor
-- fade on top of a QML spring reads as mud.
hl.animation({ leaf = "layers", enabled = true, speed = 4, spring = "snap" })
hl.animation({ leaf = "layersIn", enabled = true, speed = 4, spring = "settle", style = "popin 94%" })
hl.animation({ leaf = "layersOut", enabled = true, speed = 2.4, bezier = "leave", style = "fade" })
hl.animation({ leaf = "fadeLayersIn", enabled = true, speed = 3, bezier = "quiet" })
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 2.4, bezier = "leave" })

-- Border colour: a quiet cross-fade as focus moves.
hl.animation({ leaf = "border", enabled = true, speed = 3, bezier = "quiet" })

-- Tablet mode pages up and down with the rail; motion.lua has the rest.
local function workspace_animation(style)
    for _, leaf in ipairs({ "workspaces", "workspacesIn", "workspacesOut" }) do
        hl.animation({ leaf = leaf, enabled = true, speed = 6, spring = "glide", style = style .. " 18%" })
    end
end

hl.config({ general = { gaps_workspaces = 32 } })
hl.animation({ leaf = "workspaces", enabled = true, speed = 6, spring = "page", style = "slide" })
require("land.motion").setup()

function marble_tablet_workspace_step(workspace, upward)
    -- Hyprland samples the style when it starts the animation. Restore the
    -- ordinary style in this dispatch so other workspace changes keep it.
    workspace_animation(upward and "slidefadevert bottom" or "slidefadevert top")
    local ok, err = pcall(function()
        hl.dispatch(hl.dsp.focus({ workspace = workspace }))
    end)
    require("land.motion").rest()
    if not ok then
        error(err)
    end
end

-- Alt+E's files rise a little from below and go back the same way.
hl.animation({ leaf = "specialWorkspaceIn", enabled = true, speed = 6, spring = "page", style = "slidefadevert bottom 8%" })
hl.animation({ leaf = "specialWorkspaceOut", enabled = true, speed = 6, spring = "page", style = "slidefadevert top 8%" })

hl.animation({ leaf = "zoomFactor", enabled = true, speed = 4, spring = "glide" })
