package.path = "hypr/?.lua;" .. package.path
local spaces, current, focused, moves = {}, 1, nil, 0
for id=1,4 do
    spaces[id]={id=id,clients={},get_windows=function(self) return self.clients end}
end
local browser={class="chromium",stable_id=8,address="0x8",mapped=true,workspace=spaces[2],floating=false}
spaces[2].clients={browser}
hl={
    animation=function() end, get_workspace=function(id) return spaces[id] end,
    get_active_workspace=function() return spaces[current] end,
    get_active_window=function() return focused end,
    get_window=function(selector) if selector=="address:0x8" then return browser end end,
    timer=function(fn) assert(type(fn)=="function") end,
    dsp={
        focus=function(opts) return function() focused=opts.window end end,
        window={move=function(opts)
            return function()
                local w=opts.window
                moves=moves+1
                w.workspace.clients={}
                w.workspace=spaces[opts.workspace]
                w.workspace.clients={w}
            end
        end}
    },
    dispatch=function(fn) fn() end
}
local stacks=require("land.stacks")
stacks.summon("0x8",3) -- stale destination
stacks.summon("0x9",1) -- closed
browser.pinned=true
stacks.summon("0x8",1)
browser.pinned=false
assert(moves==0)
stacks.summon("0x8",1)
assert(browser.workspace.id==1 and focused==browser)
current=3
stacks.summon("0x8",3)
assert(browser.workspace.id==3)
stacks.sendBack()
assert(browser.workspace.id==2 and current==3)
stacks.sendBack()
assert(moves==3)
stacks.summon("0x8",3)
stacks.move(4)
stacks.sendBack()
assert(browser.workspace.id==4 and moves==5)
print("Summon, repeated summon, return and permanent move passed")
