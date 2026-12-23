-- Which way a workspace change moves.
--
-- Hyprland goes by workspace number, and a session's own workspaces (72–74)
-- all come after the shared 5. So keep a map instead: every session is a
-- floor with its II, III and IV side by side, and the shared I and V are the
-- two ends of every floor.
--
--              ┌ II  III  IV ┐   Main
--          I ──┤ II  III  IV ├── V
--              └ II  III  IV ┘   Slate
--
-- Along a floor pages slide sideways; to another floor, up or down.
local M = {}
local sessions = require("land.sessions")

local function side(from, to)
    local a, b = sessions.owner(from), sessions.owner(to)
    if a and b and a.id ~= b.id then
        return sessions.index(b.id) > sessions.index(a.id) and "bottom" or "top"
    end
    return sessions.logical(to) > sessions.logical(from) and "right" or "left"
end

-- Hyprland reads the style as a change starts, so it only has to be right at
-- that moment. The curve stays the same for all of them.
local function style(where)
    for _, leaf in ipairs({ "workspacesIn", "workspacesOut" }) do
        hl.animation({ leaf = leaf, enabled = true, speed = 6, spring = "page", style = where and "slide " .. where or "slide" })
    end
end

-- Between changes, stand ready for one nobody announced (hyprctl, a window
-- rule): from either end there is only one way to go.
function M.rest()
    local ws = hl.get_active_workspace()
    local at = ws and sessions.logical(ws.id)
    style(at == 1 and "right" or at == 5 and "left" or nil)
end

-- Call right before anything that shows workspace `id`. `step` (1 or -1) is
-- the way you are paging, which wins when it wraps around the end.
function M.aim(id, step)
    local ws = hl.get_workspace(id)
    local from = ws and ws.monitor and ws.monitor.active_workspace or hl.get_active_workspace()
    if not from or from.id == id then return end
    style(step and (step > 0 and "right" or "left") or side(from.id, id))
end

function M.go(id, step)
    M.aim(id, step)
    hl.dispatch(hl.dsp.focus({ workspace = id }))
    M.rest()
end

-- To a window wherever it is, by address (the finder and the overview).
function M.window(address)
    local w = hl.get_window("address:" .. address)
    if not w or not w.workspace then return end
    local ws = hl.get_active_workspace()
    if w.workspace.id > 0 and not (ws and ws.id == w.workspace.id) then M.go(w.workspace.id) end
    hl.dispatch(hl.dsp.focus({ window = w }))
end

-- A window opening in a stack: the one below stays solid until it is covered,
-- or the desk would shine through both. Switching inside a stack is a plain,
-- quick cross-fade.
local covering
local function switch(speed, bezier)
    hl.animation({ leaf = "fadeSwitch", enabled = true, speed = speed, bezier = bezier })
end
function M.cover()
    local token = {}
    covering = token
    switch(2.2, "last")
    hl.timer(function() if covering == token then switch(1.3, "quiet") end end, { timeout = 260, type = "oneshot" })
end

-- Closing in a stack: Hyprland first gives the window a tile of its own, so it
-- would slide off to one half on its way out. Hold it still and only fade.
local holding
local function out(speed, bezier)
    hl.animation({ leaf = "windowsOut", enabled = true, speed = speed, bezier = bezier, style = "popin 94%" })
end
function M.hold()
    local token = {}
    holding = token
    out(40, "last")
    hl.timer(function() if holding == token then out(2.4, "leave") end end, { timeout = 260, type = "oneshot" })
end

function M.setup()
    switch(1.3, "quiet")
    out(2.4, "leave")
    hl.on("workspace.active", M.rest)
    M.rest()
end
M.side = side
return M
