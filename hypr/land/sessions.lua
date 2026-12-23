-- Each desktop owns three native workspaces. Keep IDs stable across renames,
-- deletions and reloads. A switch never migrates windows between workspaces.
local M = {}
local path = (os.getenv("XDG_STATE_HOME") or os.getenv("HOME") .. "/.local/state")
    .. "/marble/desktops.tsv"
local list, byId = {}, {}
local current, previous, nextId = 0, nil, 1
local function add(id, last, name)
    local entry = {id=id, last=last, name=name}
    byId[id] = entry
    list[#list+1] = entry
end

local function load()
    local file = io.open(path)
    if not file then add(0, 2, "Personal"); return end
    local a,b,c = (file:read("*l") or ""):match("^(%d+)\t(%-?%d+)\t(%d+)$")
    current, previous, nextId = tonumber(a), tonumber(b), tonumber(c)
    for line in file:lines() do
        local id,last,name = line:match("^(%d+)\t([234])\t(.+)$")
        assert(id and not byId[tonumber(id)], "Invalid desktop record")
        add(tonumber(id), tonumber(last), name)
    end
    file:close()
    assert(byId[current] and nextId, "Invalid desktop state")
    if not byId[previous] then previous=nil end
end

local function save()
    local tmp = path .. ".tmp"
    local file = assert(io.open(tmp, "w"))
    assert(file:write(current, "\t", previous or -1, "\t", nextId, "\n"))
    for _,s in ipairs(list) do
        assert(file:write(s.id, "\t", s.last, "\t", s.name, "\n"))
    end
    assert(file:close())
    assert(os.rename(tmp,path))
end

local function private(n) return n >= 2 and n <= 4 end
function M.resolve(n)
    return private(n) and current*10+n or n
end
function M.owner(id)
    if id and id > 0 and private(id%10) then return byId[id//10] end
end
function M.index(id)
    for i,s in ipairs(list) do
        if s.id==id then return i end
    end
    return 0
end
function M.logical(id)
    return M.owner(id) and id%10 or id
end

local function notice(kind)
    hl.dispatch(hl.dsp.event("marble-session " .. kind))
end

-- Also handle direct activation by a client, a finder result or hyprctl.
local function sync(ws)
    local s = ws and M.owner(ws.id)
    if not s then return end
    local changed = s.id ~= current
    if changed then previous,current = current,s.id end
    if changed or s.last ~= ws.id%10 then
        s.last=ws.id%10
        save()
        if changed then notice("changed") end
    end
end

local function selectSession(id)
    local target = byId[id]
    if not target then return end
    local ws = hl.get_active_workspace()
    local dynamic = ws and M.owner(ws.id)
    if dynamic then dynamic.last=ws.id%10 end
    if id ~= current then previous,current = current,id end
    save()
    if dynamic then
        local destination = M.resolve(target.last)
        if destination ~= ws.id then
            local dest = hl.get_workspace(destination)
            local last = dest and dest.last_window
            require("land.motion").go(destination)
            if last and last.mapped and last.workspace and last.workspace.id == destination then
                hl.dispatch(hl.dsp.focus({window=last}))
            end
        end
    end
    notice("changed")
end

local function occupied(id)
    local stacks = require("land.stacks")
    for n=2,4 do
        local physical=id*10+n
        local ws=hl.get_workspace(physical)
        if (ws and #ws:get_windows()>0) or stacks.reserved(physical) then return true end
    end
    return false
end

-- The shell sends only numeric IDs and percent-encoded names. The file is
-- data, never evaluated as Lua. Validate again at the compositor boundary.
function M.command(action,id,encoded)
    if action=="switch" then selectSession(id); return end
    if action=="previous" then
        if byId[previous] then selectSession(previous) else notice("none") end
        return
    end
    if action=="delete" then
        if not byId[id] or #list==1 then notice("last"); return end
        if occupied(id) then notice("busy"); return end
        if current==id then
            local fallback=previous or (list[1].id==id and list[2].id or list[1].id)
            selectSession(fallback)
        end
        if previous==id then previous=nil end
        for i,s in ipairs(list) do
            if s.id==id then table.remove(list,i); break end
        end
        byId[id]=nil
        save()
        notice("deleted")
        return
    end
    if action~="new" and action~="rename" then return end
    local name=(encoded or ""):gsub("%%(%x%x)",function(h) return string.char(tonumber(h,16)) end)
    name=name:match("^%s*(.-)%s*$")
    if name=="" or name:find("%c") or not utf8.len(name) or utf8.len(name)>40 then
        notice("invalid"); return
    end
    for _,s in ipairs(list) do
        if s.name:lower()==name:lower() and (action=="new" or s.id~=id) then
            notice("duplicate"); return
        end
    end
    if action=="rename" then
        if not byId[id] then return end
        byId[id].name=name
        save()
        notice("renamed")
    else
        while byId[nextId] or occupied(nextId) do nextId=nextId+1 end
        local fresh=nextId
        nextId=nextId+1
        add(fresh,2,name)
        selectSession(fresh)
    end
end

function M.step(delta)
    local ws=hl.get_active_workspace()
    if not ws then return end
    local order={1,M.resolve(2),M.resolve(3),M.resolve(4),5}
    for i=6,10 do
        if hl.get_workspace(i) then order[#order+1]=i end
    end
    for i,id in ipairs(order) do
        if id==ws.id then
            require("land.motion").go(order[(i-1+delta)%#order+1], delta)
            return
        end
    end
end

function M.setup(mod)
    load()
    sync(hl.get_active_workspace())
    save()
    hl.on("workspace.active",function() sync(hl.get_active_workspace()) end)
    hl.bind(mod .. " + D",hl.dsp.exec_cmd("qs ipc call launcher sessions"))
    hl.bind(mod .. " + SHIFT + D",function() M.command("previous") end)
end
return M
