-- Run from ~/.config. A window marble-project reopens goes to its old place.
package.path = "hypr/?.lua;" .. package.path
local handlers, windows, moved, placed = {}, {}, {}, nil
local spaces = {}
local function space(id)
    spaces[id] = spaces[id] or { id=id, get_windows=function() return {} end }
    return spaces[id]
end
hl = {
    window_rule=function() return { set_enabled=function() end } end, animation=function() end,
    config=function() end, get_config=function() end, bind=function() end, exec_cmd=function() end,
    on=function(event, fn) handlers[event]=fn end,
    timer=function(fn, opts) if opts.timeout < 1000 then fn() end end,
    get_windows=function() return windows end,
    get_window=function(s) for _,w in ipairs(windows) do if "address:"..w.address==s then return w end end end,
    get_workspace=space, get_active_workspace=function() return space(1) end, get_active_special_workspace=function() end,
    dsp={ event=function() end, exec_cmd=function() end, focus=function() end,
        window={ move=function(o) return {move=o} end, float=function(o) return {float=o} end } },
    dispatch=function(o)
        if o and o.move then o.move.window.workspace=space(o.move.workspace); moved[#moved+1]=o.move end
        if o and o.float then o.float.window.floating=not o.float.window.floating end
    end,
}
package.loaded["land.sessions"] = { resolve=function(n) return n end, logical=function(n) return n end,
    owner=function(id) if id%10>=2 and id%10<=4 then return {} end end }
package.loaded["land.floating"] = { restoreGeometry=function(_, r) placed=r end }
local stacks = require("land.stacks")
stacks.setup("ALT")
local count = 0
local function open(class, floating)
    count = count + 1
    local w = { address="0x"..count, stable_id=count, class=class, workspace=space(1), mapped=true, floating=floating or false }
    windows[count] = w
    handlers["window.open"](w)
    return w
end
stacks.expect("Some%20App", 73)
assert(open("other").workspace.id == 1, "only the expected class moves")
assert(open("some app").workspace.id == 73 and moved[1].follow == false)
assert(open("some app").workspace.id == 1, "and only once")
stacks.expect("thunar", 72, {5,6,300,200})
local w = open("Thunar")
assert(w.floating and w.workspace.id == 72 and placed.x == 5 and placed.h == 200)
stacks.expect("thunar", 72); stacks.expect()
assert(open("thunar").workspace.id == 1, "nothing expected any more")
stacks.expect("thunar", 5)
assert(open("thunar").workspace.id == 1, "never into a shared workspace")
print("Reopened windows passed")
