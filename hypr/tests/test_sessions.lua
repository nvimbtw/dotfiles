-- Run from ~/.config. Use a private file, never the running desktop's state.
package.path = "hypr/?.lua;" .. package.path
local file = os.tmpname()
os.remove(file)
local nativeOpen, nativeRename = io.open, os.rename
local function isolated(path)
    assert(path:match("/marble/desktops%.tsv"))
    return file .. (path:match("%.tmp$") or "")
end
io.open = function(path,mode) return nativeOpen(isolated(path),mode) end
os.rename = function(src,dest) return nativeRename(isolated(src),isolated(dest)) end

local active, focused, notice, reserved = 1, nil, nil, nil
local spaces, events = {}, {}
local function workspace(id)
    spaces[id] = spaces[id] or {id=id, clients={}, get_windows=function(self) return self.clients end}
    return spaces[id]
end
local function navigate(id)
    active=id
    events["workspace.active"]()
end
local function noop() end
hl = {
    animation=noop,
    get_workspace=function(id) return spaces[id] end,
    get_active_workspace=function() return workspace(active) end,
    bind=noop, on=function(name,fn) events[name]=fn end,
    dsp={exec_cmd=noop, event=function(s) return {notice=s} end, focus=function(t) return t end},
    dispatch=function(t)
        if t.workspace then navigate(t.workspace) end
        if t.window then focused=t.window end
        if t.notice then notice=t.notice end
    end
}
package.loaded["land.stacks"]={reserved=function(id) return reserved==id end}
local function reload()
    package.loaded["land.sessions"]=nil
    package.loaded["land.motion"]=nil
    local s=require("land.sessions")
    s.setup("ALT")
    return s
end
local s=reload()
assert(s.owner(2).name=="Personal" and s.resolve(2)==2)
s.command("new",0,"College%20%26%20Lab")
assert(active==1 and s.resolve(3)==13 and s.owner(13).name=="College & Lab")
assert(s.resolve(1)==1 and s.resolve(5)==5 and s.resolve(10)==10)
s.step(1); assert(active==12)
s.step(1); assert(active==13)
local last={mapped=true, workspace=workspace(13)}
workspace(13).last_window=last
s.command("new",0,"Swarm")
assert(active==22)
navigate(24)
s.command("previous")
assert(active==13 and focused==last)
s.command("previous")
assert(active==24)
navigate(5)
s.command("switch",0)
assert(active==5 and s.resolve(4)==4)
s.command("rename",1,"Lectures")
s=reload()
assert(s.owner(13).name=="Lectures" and s.resolve(2)==2)
s.command("previous")
assert(active==5 and s.resolve(2)==22)
s.step(-1); assert(active==24)
s.step(1); assert(active==5)
s.step(1); assert(active==1)
navigate(13) -- global finder or native client activation
assert(s.resolve(2)==12 and s.logical(14)==4)
s.command("new",0,"lectures")
assert(notice=="marble-session duplicate")
s.command("rename",1,"Bad%09Name")
assert(notice=="marble-session invalid")
workspace(13).clients={last}
s.command("delete",1)
assert(s.owner(13) and notice=="marble-session busy")
workspace(13).clients={}
reserved=12
s.command("delete",1)
assert(s.owner(13) and notice=="marble-session busy")
reserved=nil
s.command("delete",1)
assert(not s.owner(13) and active==24)
s.command("delete",2)
assert(active==2 and s.resolve(2)==2)
s.command("delete",0)
assert(s.owner(2) and notice=="marble-session last")
s.command("new",0,"Fresh")
assert(active==32)
os.remove(file)
print("Shared focus, private slots, restoration, navigation, persistence and safe removal passed")
