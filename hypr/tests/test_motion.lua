-- Run from ~/.config. Which way a page slides, for every kind of change.
package.path = "hypr/?.lua;" .. package.path
local active, style, seen, on = 2, {}, nil, {}
local list = { [0]=1, [7]=2, [3]=3 } -- session id -> place in the list; not in ID order
hl = {
    animation=function(o) style[o.leaf]=o.style end,
    on=function(event, fn) on[event]=fn end,
    get_workspace=function() end, -- a workspace that does not exist yet
    get_active_workspace=function() return { id=active } end,
    get_window=function(s)
        if s=="address:0x5" then return { workspace={id=5} } end
        if s=="address:0x9" then return { workspace={id=-98} } end
    end,
    dsp={ focus=function(o) return o end },
    dispatch=function(o)
        if not o.workspace then return end
        seen = style.workspacesIn
        assert(style.workspacesOut == seen, "both pages move the same way")
        active = o.workspace
        on["workspace.active"]()
    end,
}
package.loaded["land.sessions"] = {
    owner=function(id) local n=id%10; if n>=2 and n<=4 and list[id//10] then return {id=id//10} end end,
    logical=function(id) return id>10 and id%10 or id end,
    index=function(id) return list[id] end,
}
local motion = require("land.motion")
motion.setup()
local function go(from, to, want, step)
    active, seen = from, nil
    motion.go(to, step)
    assert(active == to and seen == "slide " .. want, from .. " to " .. to .. ": " .. tostring(seen))
end
-- The shared ends, from a session whose numbers are higher than theirs.
go(72, 5, "right"); go(5, 72, "left"); go(72, 1, "left"); go(1, 74, "right")
go(2, 5, "right"); go(1, 5, "right"); go(5, 1, "left")
-- Along a floor, and between floors by place in the list rather than by ID.
go(72, 74, "right"); go(74, 73, "left")
go(3, 72, "bottom"); go(72, 4, "top"); go(74, 32, "bottom"); go(33, 73, "top")
go(74, 6, "right"); go(6, 5, "left")
-- Paging wraps around without turning back.
go(5, 1, "right", 1); go(1, 5, "left", -1)
-- A change nobody announced still leaves either end the right way.
active = 5; motion.rest(); assert(style.workspacesIn == "slide left")
active = 1; motion.rest(); assert(style.workspacesIn == "slide right")
active = 73; motion.rest(); assert(style.workspacesIn == "slide")
-- Windows: a special workspace is not a page.
motion.window("0x5"); assert(active == 5 and seen == "slide right")
seen = nil; motion.window("0x9"); motion.window("0xdead"); assert(active == 5 and not seen)
print("Page directions passed")
