-- Dwindle provides the panes. A native group is one pane's window stack.
local M = {}
local sessions = require("land.sessions")
local motion = require("land.motion")
local browser = "~/.config/theme/chromium/chromium --new-window"
local files = "~/.config/theme/thunar/thunar --window"
local homes = {
    [1] = { "com.t3tools.t3code", "t3code-nightly" },
    [2] = { "chromium" }, -- Focus only. Alt+B explicitly opens a browser.
    [5] = { "vesktop", "vesktop" },
}
local launching, explorer, waitingForTerminal = {}, nil, false
local expected -- the window marble-project is reopening, one at a time
-- Store stable IDs only. Window handles become invalid after a close.
local borrowed, transferring = {}, {}
local function later(ms, fn)
    return hl.timer(fn, { timeout = ms, type = "oneshot" })
end

local function windows(ws)
    local list = {}
    if ws then
        for _, w in ipairs(ws:get_windows()) do
            if w.mapped and not w.pinned then
                list[#list+1] = w
            end
        end
    end
    table.sort(list, function(a,b) return a.focus_history_id < b.focus_history_id end)
    return list
end

local function focus(w)
    hl.dispatch(hl.dsp.focus({ window = w }))
end

function M.visit(number, startup)
    local id = sessions.resolve(number)
    local ws = hl.get_active_workspace()
    local here = ws and ws.id == id
    if not startup and hl.get_active_special_workspace() then
        local name = hl.get_active_special_workspace().name
        if name == "special:files" then hl.dispatch(hl.dsp.workspace.toggle_special("files")) end
    end
    if not startup and not here then
        motion.go(id)
    end
    local home = homes[sessions.logical(id)]
    if not home then return end
    local occupied = false
    for _, w in ipairs(windows(hl.get_workspace(id))) do
        occupied = true
        if w.class:lower() == home[1] then
            if here and not startup then focus(w) end
            return
        end
    end
    if not home[2] then return end
    for _, origin in pairs(borrowed) do
        if origin.id == id and origin.class == home[1] then return end
    end
    -- First visit restores guests. A second press asks specifically for home.
    if (occupied and not here and not startup) or launching[id] then return end
    local token = {}
    launching[id] = token
    later(8000, function() if launching[id] == token then launching[id] = nil end end)
    hl.exec_cmd(home[2], { workspace = tostring(id) .. (startup and " silent" or "") })
end

-- Start the terminal first so the editor becomes the visible group member.
-- Stop waiting if Ghostty fails to open.
local function startEditor()
    if not waitingForTerminal then return end
    waitingForTerminal = false
    M.visit(1, true)
end

function M.startDevelopment()
    for _, w in ipairs(windows(hl.get_workspace(1))) do
        if w.class == "com.mitchellh.ghostty" then
            M.visit(1, true)
            return
        end
    end
    waitingForTerminal = true
    hl.exec_cmd("ghostty", { workspace = "1 silent" })
    later(4000, startEditor)
end

local function detach(w)
    if w.group and w.group.size > 1 then w.group:remove(w) end
    if w.group then hl.dispatch(hl.dsp.group.toggle({window=w})) end
end

local function clearSingletons()
    for _, w in ipairs(hl.get_windows()) do
        if w.mapped and w.group and w.group.size == 1 then detach(w) end
    end
end

local function join(w, anchor)
    if not anchor.group then hl.dispatch(hl.dsp.group.toggle({window=anchor})) end
    if anchor.group and not anchor.group.denied then anchor.group:add(w) end
end

local function unmaximize(w)
    if w.fullscreen == 1 then
        hl.dispatch(hl.dsp.window.fullscreen({window=w, mode="maximized", action="unset"}))
    end
end

local function stack(w)
    if not w or not w.mapped or w.floating or w.pinned or w.group
        or not w.workspace or w.workspace.id < 1 then return end
    for _, other in ipairs(windows(w.workspace)) do
        if other.address ~= w.address and not other.floating then
            local active = w.active
            unmaximize(w)
            unmaximize(other)
            join(w, other)
            if active then focus(w) end
            return
        end
    end
end

local function schedule(w)
    if transferring[w.stable_id] then return end
    local address = w.address
    later(15, function() stack(hl.get_window("address:" .. address)) end)
end

function M.split()
    local w = hl.get_active_window()
    if not w or w.floating or w.workspace.special then return end
    unmaximize(w)
    if w.fullscreen ~= 0 then return end
    local others = {}
    for _, other in ipairs(windows(w.workspace)) do
        if not other.floating and other.address ~= w.address then
            if not w.group or w.group.current.address ~= (other.group and other.group.current.address) then
                others[#others+1] = other
            end
        end
    end
    if #others == 0 then
        if not w.group or w.group.size < 2 then return end
        detach(w)
        later(25, clearSingletons)
    else
        for i = #others, 1, -1 do
            detach(others[i])
            join(others[i], w)
        end
    end
    focus(w)
end

function M.float()
    local w = hl.get_active_window()
    if not w then return end
    detach(w)
    later(25, clearSingletons)
    hl.dispatch(hl.dsp.window.float({action="toggle", window=w}))
    schedule(w)
end

function M.reserved(id)
    if launching[id] then return true end
    for _, origin in pairs(borrowed) do
        if origin.id == id then return true end
    end
    return false
end

function M.move(id, window, follow)
    local w = window or hl.get_active_window()
    if not w or w.workspace.id == id then return end
    borrowed[w.stable_id] = nil
    detach(w)
    later(25, clearSingletons)
    -- Following a window is a change of page like any other.
    if follow ~= false then motion.aim(id) end
    hl.dispatch(hl.dsp.window.move({workspace=id, window=w, follow=follow}))
    motion.rest()
end

local function remember(w)
    local origin = { id=w.workspace.id, class=w.class:lower(), peers={}, floating=w.floating }
    if w.floating then
        origin.rect = { x=w.at.x, y=w.at.y, w=w.size.x, h=w.size.y }
    elseif w.group then
        for i, member in ipairs(w.group.members) do
            if member.stable_id == w.stable_id then origin.index = i
            else origin.peers[member.stable_id] = true end
        end
    end
    for _, other in ipairs(windows(w.workspace)) do
        if other.stable_id ~= w.stable_id and not other.floating and not origin.peers[other.stable_id] then
            origin.split = true
            break
        end
    end
    return origin
end

local function transfer(w, id)
    local key = w.stable_id
    transferring[key] = true
    unmaximize(w)
    detach(w)
    hl.dispatch(hl.dsp.window.move({window=w, workspace=id, follow=false}))
    transferring[key] = nil
    later(25, clearSingletons)
    return w.workspace and w.workspace.id == id
end

local function restore(w, origin)
    if not transfer(w, origin.id) then return end
    borrowed[w.stable_id] = nil
    if w.floating ~= origin.floating then
        hl.dispatch(hl.dsp.window.float({window=w, action="toggle"}))
    end
    if origin.rect then
        require("land.floating").restoreGeometry(w, origin.rect)
        return
    end
    for _, peer in ipairs(windows(w.workspace)) do
        if origin.peers[peer.stable_id] and not peer.floating then
            if not peer.group then hl.dispatch(hl.dsp.group.toggle({window=peer})) end
            if peer.group then
                peer.group:add(w, math.min(origin.index, peer.group.size + 1))
                return
            end
        end
    end
    -- A standalone pane should tile again when returned to a split.
    if not origin.split then stack(w) end
end

function M.summon(address, destination)
    local w = hl.get_window("address:" .. address)
    local ws = hl.get_active_workspace()
    if not w or not w.mapped or w.pinned or not w.workspace or w.workspace.id < 1
        or not ws or ws.id ~= destination or destination < 1 then return end
    if w.workspace.id == destination then focus(w); return end
    local origin = borrowed[w.stable_id] or remember(w)
    if origin.id == destination then
        restore(w, origin)
    else
        if not transfer(w, destination) then return end
        borrowed[w.stable_id] = origin
        stack(w)
    end
    focus(w)
end

function M.sendBack()
    local w = hl.get_active_window()
    local origin = w and borrowed[w.stable_id]
    if origin then restore(w, origin) end
end

local function toggleFiles()
    hl.dispatch(hl.dsp.workspace.toggle_special("files"))
end

-- Thunar can reuse its D-Bus process, so PID-based exec rules are insufficient.
-- This rule is on only while its window is awaited: it then opens floating in
-- place instead of tiling for a moment first.
local filesRule
local function await(token)
    explorer = token
    if filesRule then filesRule:set_enabled(token ~= nil) end
end

local function openFiles(command)
    local token = {}
    await(token)
    later(5000, function() if explorer == token then await(nil) end end)
    hl.exec_cmd(command)
end

-- A chosen folder in the same small floating window. The finder sends the
-- path percent-encoded; it reaches the shell as one quoted word.
function M.browse(encoded)
    local path = encoded:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end)
    if path:sub(1, 1) ~= "/" or path:find("%c") then return end
    openFiles(files .. " '" .. path:gsub("'", "'\\''") .. "'")
end

function M.explorer()
    local ws = hl.get_workspace("special:files")
    if ws and ws.windows > 0 then toggleFiles(); return end
    if explorer then return end
    openFiles(files)
end

-- marble-project starts a program and names the class and workspace of the
-- window it wants back. The program may already run, so go by class, not PID.
function M.expect(class, id, rect)
    if not class then expected = nil; return end
    local token = {
        class = class:gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end):lower(),
        id = id, rect = rect
    }
    expected = token
    later(12000, function() if expected == token then expected = nil end end)
end

local function place(address, want)
    local w = hl.get_window("address:" .. address)
    if not w then return end
    if (want.rect ~= nil) ~= w.floating then
        hl.dispatch(hl.dsp.window.float({window=w, action="toggle"}))
    end
    if w.workspace.id ~= want.id then M.move(want.id, w, false) end
    if want.rect then
        local r = want.rect
        require("land.floating").restoreGeometry(w, {x=r[1], y=r[2], w=r[3], h=r[4]})
    else
        schedule(w)
    end
end

-- Before the window is laid out. Hyprland adds it to the focused window's
-- group by itself (auto_group), so make sure there is one. Joining later, in
-- `opened`, would split the screen first and make a terminal reflow twice;
-- that is only for windows on another workspace, where nobody is looking.
local grouping = true
local function autogroup(on)
    if grouping == on then return end
    grouping = on
    hl.config({ group = { auto_group = on } })
end
local function opening(w)
    local class = w.class:lower()
    autogroup(not (explorer and class == "thunar") and not (expected and class == expected.class))
    local front = hl.get_active_window()
    if not grouping or w.floating or not front or front.floating or front.pinned
        or not w.workspace or w.workspace.id < 1 or front.workspace.id ~= w.workspace.id then return end
    unmaximize(front)
    if not front.group then hl.dispatch(hl.dsp.group.toggle({window=front})) end
    motion.cover()
    later(25, clearSingletons)
end

local function opened(w)
    autogroup(true)
    if expected and w.class:lower() == expected.class and sessions.owner(expected.id) then
        local want, address = expected, w.address
        expected = nil
        later(10, function() place(address, want) end)
        return
    end
    local id = w.workspace.id
    local home = homes[sessions.logical(id)]
    if home and w.class:lower() == home[1] then launching[id] = nil end
    if waitingForTerminal and id == 1 and w.class == "com.mitchellh.ghostty" then
        later(30, startEditor)
    end
    if explorer and w.class:lower() == "thunar" then
        await(nil)
        local address = w.address
        later(10, function()
            local win = hl.get_window("address:" .. address)
            if not win then return end
            if not win.floating then hl.dispatch(hl.dsp.window.float({window=win,action="set"})) end
            if win.workspace.name ~= "special:files" then
                hl.dispatch(hl.dsp.window.move({window=win,workspace="special:files"}))
            end
            local ws = hl.get_active_special_workspace()
            if not ws or ws.name ~= "special:files" then toggleFiles() end
            require("land.floating").medium(win)
        end)
    else
        schedule(w)
    end
end

-- Freeze MRU order until Alt is released. Only send addresses over socket2.
local cycle
local function publish()
    hl.dispatch(hl.dsp.event("marble-stack " .. (cycle and
        (cycle.index .. " " .. table.concat(cycle.order, " ")) or "off")))
end

function M.finish(cancel)
    if not cycle then return end
    local c = cycle
    cycle = nil
    if c.shown then publish() end
    if cancel then return end
    local w = hl.get_window("address:" .. c.order[c.index])
    if w and w.workspace.id == c.ws and w.mapped then focus(w) end
end

-- A modifier-only release bind can be shadowed once Tab is pressed.
-- Check only while switching, including when Shift is still held.
local function watchAlt(c)
    if c ~= cycle then return end
    if not hl.is_key_down("Alt_L") and not hl.is_key_down("Alt_R") then
        M.finish(false)
    else
        later(12, function() watchAlt(c) end)
    end
end

function M.step(delta)
    local ws = hl.get_active_special_workspace() or hl.get_active_workspace()
    if not ws then return end
    if not cycle then
        local order = {}
        for _, w in ipairs(windows(ws)) do order[#order+1] = w.address end
        if #order < 2 then return end
        local c = { order=order, ws=ws.id, index=1 }
        cycle = c
        later(12, function() watchAlt(c) end)
        later(160, function()
            if cycle == c then c.shown = true; publish() end
        end)
    end
    cycle.index = (cycle.index - 1 + delta) % #cycle.order + 1
    if cycle.shown then publish() end
end

function M.setup(mod)
    -- Read the generated palette on reload too, between theme apply runs.
    local path = (os.getenv("XDG_CONFIG_HOME") or os.getenv("HOME") .. "/.config")
    local palette = io.open(path .. "/theme/current/hyprland-borders")
    if palette then
        local colors = {}
        for line in palette:lines() do
            local key, value = line:match("^general:(col%.[a-z_]+)=(.+)$")
            if key then colors[key] = value end
        end
        palette:close()
        hl.config({ general = colors })
    end
    hl.config({ group = { auto_group=true, groupbar={enabled=false},
        ["col.border_active"]=hl.get_config("general.col.active_border"),
        ["col.border_inactive"]=hl.get_config("general.col.inactive_border") },
        binds = { hide_special_on_workspace_change=true } })
    local medium = require("land.float_geometry").presets.m
    filesRule = hl.window_rule({
        name = "marble-files", enabled = false,
        match = { class = "^[Tt]hunar$" },
        float = true, center = true, workspace = "special:files",
        size = "(monitor_w*" .. medium[1] .. ") (monitor_h*" .. medium[2] .. ")",
    })
    hl.on("window.open_early", opening)
    hl.on("window.open", opened)
    hl.on("window.move_to_workspace", schedule)
    hl.on("workspace.active", function() M.finish(true) end)
    hl.on("window.close", function(w)
        borrowed[w.stable_id] = nil
        if w.group and w.group.size > 1 then motion.hold() end
        later(25, clearSingletons)
        if cycle and w.workspace and cycle.ws == w.workspace.id then M.finish(true) end
    end)
    later(25, clearSingletons)
    hl.dispatch(hl.dsp.event("marble-stack off"))
    hl.bind(mod .. " + B", hl.dsp.exec_cmd(browser))
    hl.bind(mod .. " + E", M.explorer)
    hl.bind(mod .. " + SHIFT + E", hl.dsp.exec_cmd(files))
    hl.bind(mod .. " + T", M.float)
    hl.bind(mod .. " + G", M.split)
    hl.bind(mod .. " + SHIFT + S", M.sendBack)
    hl.bind(mod .. " + Tab", function() M.step(1) end)
    hl.bind(mod .. " + SHIFT + Tab", function() M.step(-1) end)
    for id = 1, 10 do
        hl.bind(mod .. " + " .. (id % 10), function() M.visit(id) end)
        hl.bind(mod .. " + SHIFT + " .. (id % 10), function() M.move(sessions.resolve(id)) end)
    end
end
return M
