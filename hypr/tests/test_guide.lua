package.path = "hypr/?.lua;" .. package.path
local handlers, timers, down = {}, {}, {}
local page
hl = {
    dsp = {event=function(s) return s end},
    dispatch=function(s) page=assert(s:match("^marble%-guide (%w+)$")) end,
    on=function(event,fn) handlers[event]=fn end,
    is_key_down=function(key) return down[key] end,
    timer=function(fn,opts) timers[opts.timeout]=fn end
}
require("land.guide").setup()
local key, mode = handlers["input.keyboard.key"], handlers["keybinds.submap"]
down.Alt_L=true
key(64,0,1)
assert(page=="off")
key(23,0,1) -- Tab cancels the pending hint
timers[600]()
assert(page=="off")
key(64,0,0)
key(64,0,1)
timers[600]()
assert(page=="alt")
down.Shift_L=true
timers[45]()
assert(page=="shift")
down.Shift_L,down.Control_L=false,true
timers[45]()
assert(page=="ctrl")
key(64,0,0)
assert(page=="off")
key(64,0,1)
mode("finder")
key(64,0,0)
timers[600]()
assert(page=="finder")
mode("reset")
assert(page=="off")
mode("size")
assert(page=="size")
mode("")
assert(page=="off")
print("Hold, cancellation, modifiers and prefix guides passed")
