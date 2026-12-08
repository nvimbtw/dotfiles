-- Motion — "paper and springs". One vocabulary for the compositor and the
-- shell (quickshell/Theme.qml):
--
--   ARRIVE  things land with mass: a spring, a breath of overshoot, settled
--           in about a third of a second. Windows bloom out of 90%, like a
--           sheet laid down on the desk and pressed flat.
--   LEAVE   things go faster than they came, on a plain curve, no bounce —
--           nothing should linger on its way out.
--   PAGES   a workspace change slides sideways in the direction you moved,
--           the outgoing page fading as it goes so two pages never fight
--           for the eye. The bar's folio numeral slides the same way.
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
hl.curve("snap", { type = "spring", mass = 1, stiffness = 800, dampening = 54 })

hl.curve("leave", { type = "bezier", points = { { 0.4, 0 }, { 0.9, 0.6 } } })   -- accelerate away
hl.curve("quiet", { type = "bezier", points = { { 0.25, 0.1 }, { 0.25, 1 } } }) -- soft ease for colour
hl.curve("linear", { type = "bezier", points = { { 0, 0 }, { 1, 1 } } })

hl.config({ animations = { enabled = true } })

hl.animation({ leaf = "global", enabled = true, speed = 4, bezier = "quiet" })

-- Windows: bloom in, move on a spring, leave quickly.
hl.animation({ leaf = "windows", enabled = true, speed = 6, spring = "settle" })
hl.animation({ leaf = "windowsIn", enabled = true, speed = 6, spring = "settle", style = "popin 90%" })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 6, spring = "settle" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 2.4, bezier = "leave", style = "popin 94%" })

-- Fades: short and soft. Out is faster than in, always.
hl.animation({ leaf = "fade", enabled = true, speed = 3, bezier = "quiet" })
hl.animation({ leaf = "fadeIn", enabled = true, speed = 3, bezier = "quiet" })
hl.animation({ leaf = "fadeOut", enabled = true, speed = 2.4, bezier = "leave" })
hl.animation({ leaf = "fadeSwitch", enabled = true, speed = 2.6, bezier = "quiet" })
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

-- Workspaces share the same travel distance and easing on either axis.
local function workspace_animation(style)
    for _, leaf in ipairs({ "workspaces", "workspacesIn", "workspacesOut" }) do
        hl.animation({ leaf = leaf, enabled = true, speed = 6, spring = "glide", style = style .. " 18%" })
    end
end

workspace_animation("slidefade")

function marble_tablet_workspace_step(workspace, upward)
    -- Hyprland samples the style when it starts the animation. Restore the
    -- ordinary style in this dispatch so other workspace changes keep it.
    workspace_animation(upward and "slidefadevert bottom" or "slidefadevert top")
    local ok, err = pcall(function()
        hl.dispatch(hl.dsp.focus({ workspace = workspace }))
    end)
    workspace_animation("slidefade")
    if not ok then
        error(err)
    end
end

hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 6, spring = "settle", style = "slidefade 10%" })

hl.animation({ leaf = "zoomFactor", enabled = true, speed = 4, spring = "glide" })
