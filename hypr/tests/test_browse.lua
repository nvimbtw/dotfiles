-- A folder from the finder reaches the shell as one quoted word, or not at all.
package.path = "hypr/?.lua;" .. package.path
local ran
hl = { timer=function() end, exec_cmd=function(command) ran=command end, dsp={}, on=function() end }
package.loaded["land.sessions"] = {}
local stacks = require("land.stacks")
local function browse(path) ran=nil; stacks.browse(path); return ran end
assert(browse("%2Fhome%2Fme%2FMy%20docs"):match(" '/home/me/My docs'$"))
local out = browse("%2Ftmp%2Fit's%20%24(touch%20x)%3B%25d")
assert(out:sub(-#[['/tmp/it'\''s $(touch x);%d']]) == [['/tmp/it'\''s $(touch x);%d']], out)
assert(browse("relative") == nil)
assert(browse("%2Fa%0Ab") == nil)
print("Folder quoting passed")
