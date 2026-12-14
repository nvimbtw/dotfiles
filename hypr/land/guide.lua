-- Passive modifier guide. Never consume a key or send typed text to the shell.
local M = {}
local shown, pending, submap = "off", nil, ""
local function show(page)
    if shown == page then return end
    shown = page
    hl.dispatch(hl.dsp.event("marble-guide " .. page))
end

local function down(key)
    return hl.is_key_down(key .. "_L") or hl.is_key_down(key .. "_R")
end

local function refresh(token)
    if pending ~= token then return end
    if not down("Alt") then
        pending = nil
        show("off")
        return
    end
    show(down("Shift") and "shift" or down("Control") and "ctrl" or "alt")
    -- Check for missed releases when the active keyboard changes.
    hl.timer(function() refresh(token) end, {timeout=45, type="oneshot"})
end

function M.setup()
    hl.dispatch(hl.dsp.event("marble-guide off"))
    hl.on("keybinds.submap", function(name)
        pending = nil
        submap = (name == "finder" or name == "size") and name or ""
        show(submap ~= "" and submap or "off")
    end)
    hl.on("input.keyboard.key", function(code, _, state)
        if submap ~= "" then return end
        -- XKB keycodes for Alt, Shift and Control on the US and SI layouts.
        if code == 64 or code == 108 then
            if state == 1 and not pending then
                local token = {}
                pending = token
                hl.timer(function() refresh(token) end, {timeout=600, type="oneshot"})
            elseif state == 0 then
                pending = nil
                show("off")
            end
        elseif pending and state == 1 and code ~= 50 and code ~= 62 and code ~= 37 and code ~= 105 then
            pending = nil
            show("off")
        end
    end)
end
return M
