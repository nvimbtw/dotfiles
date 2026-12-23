-- Run from ~/.config with lua hypr/tests/test_workspace_homes.lua
package.path = "hypr/?.lua;" .. package.path
local active, focused, launched = 1, nil, {}
local handlers, timers, spaces = {}, {}, {}
for id = 1, 5 do
    spaces[id] = { id=id, clients={}, get_windows=function(self) return self.clients end }
end
local function noop() end
hl = {
    window_rule=function() return { set_enabled=function() end } end, animation=function() end,
    config=noop, get_config=noop, bind=noop,
    on=function(event, fn) handlers[event]=fn end,
    timer=function(fn, opts)
        assert(type(fn) == "function")
        timers[opts.timeout]=fn
    end,
    get_active_workspace=function() return spaces[active] end,
    get_active_special_workspace=noop,
    get_workspace=function(id) return spaces[id] end,
    exec_cmd=function(cmd, rule)
        table.insert(launched, {cmd, rule.workspace})
    end,
    dsp={event=noop, exec_cmd=noop, focus=function(opts) return opts end},
    dispatch=function(opts)
        if not opts then return end
        active=opts.workspace or active
        focused=opts.window
    end,
}
local function open(id, class)
    local ws = spaces[id]
    local w = {class=class, workspace=ws, mapped=true, focus_history_id=#ws.clients}
    table.insert(ws.clients, w)
    handlers["window.open"](w)
    return w
end
local stacks=require("land.stacks")
stacks.setup("ALT")
stacks.startDevelopment()
assert(#launched==1 and launched[1][1]=="ghostty" and launched[1][2]=="1 silent")
open(1, "com.mitchellh.ghostty")
timers[30]()
timers[4000]()
assert(#launched==2 and launched[2][1]=="t3code-nightly" and launched[2][2]=="1 silent")
local editor=open(1, "com.t3tools.T3Code")
stacks.visit(3)
stacks.visit(4)
assert(active==4 and #launched==2)
stacks.visit(1)
assert(active==1 and not focused)
stacks.visit(1)
assert(focused==editor)
stacks.visit(2)
stacks.visit(2)
assert(active==2 and #launched==2)
local browser=open(2, "chromium")
stacks.visit(2)
assert(focused==browser and #launched==2)
-- A private slot remains usable after closing its last browser.
local sessions=require("land.sessions")
local resolve=sessions.resolve
sessions.resolve=function(n) return n==2 and 12 or n end
spaces[12]={id=12,clients={},get_windows=spaces[2].get_windows}
local window=open(12,"chromium")
window.stable_id=123
window.mapped=false
spaces[12].clients={}
handlers["window.close"](window)
stacks.visit(2)
stacks.visit(2)
open(12,"obsidian")
stacks.visit(2)
assert(active==12 and #launched==2)
sessions.resolve=resolve
open(5, "spotify")
stacks.visit(5)
assert(active==5 and #launched==2)
stacks.visit(5)
assert(launched[3][1]=="vesktop" and launched[3][2]=="5")
local discord=open(5, "vesktop")
stacks.visit(5)
assert(focused==discord and #launched==3)
print("Development startup, free workspaces, browser and social homes passed")
