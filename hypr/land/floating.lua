-- Named floating sizes and repeatable keyboard resizing. Restore is per-window
-- and lasts until the window closes or the Hyprland configuration is reloaded.
local G = require("land.float_geometry")
local M = {}
local previous, target = {}, nil
local mark = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/eww-mark/size"

local function hint(visible)
    if visible then
        -- The island owns the directory. Missing/stopped Eww never blocks sizing.
        local temporary = mark:gsub("/size$", "/.size.tmp")
        local file = io.open(temporary, "w")
        if file then
            file:write("Size\n")
            file:close()
            os.rename(temporary, mark)
        end
    else
        os.remove(mark)
    end
end

local function eligible(window)
    return window and window.mapped and window.floating and window.fullscreen == 0
end

local function snapshot(window)
    local position, size = window.at, window.size
    return { x = position.x, y = position.y, w = size.x, h = size.y }
end

local function area(window)
    -- Leave enough room for the compositor border as well as the reserved bar.
    return G.area(window.monitor, math.max(2, hl.get_config("general.border_size") or 0))
end

local function same(a, b)
    return a.x == b.x and a.y == b.y and a.w == b.w and a.h == b.h
end

local function apply(window, rect, centered)
    local before, bounds = snapshot(window), area(window)
    rect = G.fit(rect, bounds, centered)
    hl.dispatch(hl.dsp.window.resize({ window = window, x = rect.w, y = rect.h, relative = false }))

    -- Read back the compositor's accepted size: application minimum sizes can
    -- be larger than the requested preset. Position that size, not the request.
    local actual = window.size
    local position = G.fit({ x = rect.x, y = rect.y, w = actual.x, h = actual.y }, bounds, centered)
    hl.dispatch(hl.dsp.window.move({ window = window, x = position.x, y = position.y, relative = false }))
    if not same(before, snapshot(window)) then previous[window.stable_id] = before end
end

function M.finish()
    target = nil
    hint(false)
    hl.dispatch(hl.dsp.submap("reset"))
end

function M.enter()
    local window = hl.get_active_window()
    if not eligible(window) then return end
    target = window.stable_id
    hl.dispatch(hl.dsp.submap("size"))
end

function M.command(key)
    local window = hl.get_active_window()
    local valid = eligible(window) and target == window.stable_id
    -- Leave the submap before applying the command; key repeats cannot issue
    -- another preset, and an error cannot leave the user stuck in size mode.
    M.finish()
    if not valid then return end
    if G.presets[key] then
        apply(window, G.preset(key, area(window)), true)
    elseif key == "c" then
        local before = snapshot(window)
        local position = G.fit(before, area(window), true)
        hl.dispatch(hl.dsp.window.move({ window = window, x = position.x, y = position.y, relative = false }))
        if not same(before, snapshot(window)) then previous[window.stable_id] = before end
    elseif key == "r" and previous[window.stable_id] then
        apply(window, previous[window.stable_id], false)
    end
end

function M.nudge(dx, dy)
    local window = hl.get_active_window()
    if eligible(window) then apply(window, G.nudge(snapshot(window), area(window), dx, dy), false) end
end

function M.setup(mod)
    hl.bind(mod .. " + S", M.enter, { description = "Floating window size: s/m/l, center, restore" })
    for key, direction in pairs({ h = { -1, 0 }, l = { 1, 0 }, k = { 0, -1 }, j = { 0, 1 } }) do
        local dx, dy = direction[1], direction[2]
        hl.bind(mod .. " + CTRL + " .. key, function() M.nudge(dx, dy) end,
            { repeating = true, description = "Resize floating window " .. key })
    end
    hl.define_submap("size", function()
        for _, key in ipairs({ "s", "m", "l", "c", "r" }) do
            hl.bind(key, function() M.command(key) end)
        end
        -- Also accept a chord when Alt is still held after Alt+S.
        for _, key in ipairs({ "s", "m", "l", "c", "r" }) do
            hl.bind(mod .. " + " .. key, function() M.command(key) end)
        end
        hl.bind("escape", M.finish, { ignore_mods = true })
        hl.bind("catchall", M.finish, { ignore_mods = true })
    end)
    hl.on("keybinds.submap", function(name)
        if name == "size" then
            local window = hl.get_active_window()
            if not eligible(window) then M.finish(); return end
            target = target or window.stable_id
            hint(true)
        else
            target = nil
            hint(false)
        end
    end)
    hl.on("window.active", function(window)
        if target and (not window or window.stable_id ~= target) then M.finish() end
    end)
    hl.on("window.close", function(window)
        previous[window.stable_id] = nil
        if target == window.stable_id then M.finish() end
    end)
    hl.on("window.fullscreen", function(window)
        if target == window.stable_id then M.finish() end
    end)
    -- A reload cancels a modal interaction and clears a potentially stale hint.
    M.finish()
end

function M.restoreGeometry(window, rect)
    if eligible(window) then apply(window, rect, false) end
end

function M.medium(window)
    if eligible(window) then apply(window, G.preset("m", area(window)), true) end
end

return M
