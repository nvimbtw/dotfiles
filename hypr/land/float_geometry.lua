-- Geometry is in logical pixels. No compositor state is changed here.
local G = {}

G.presets = { s = { 0.50, 0.55 }, m = { 0.70, 0.75 }, l = { 0.90, 0.90 } }
G.step = 0.02 -- each repeated keypress changes one axis by 2% of the work area

local function round(n) return math.floor(n + 0.5) end
local function clamp(n, low, high) return math.max(low, math.min(n, math.max(low, high))) end

function G.area(monitor, inset)
    local width, height = monitor.width, monitor.height
    -- The API exposes untransformed physical dimensions; quarter turns swap axes.
    if monitor.transform % 2 == 1 then width, height = height, width end
    local r, scale = monitor.reserved, monitor.scale
    return {
        x = monitor.x + r.left + inset,
        y = monitor.y + r.top + inset,
        w = math.max(1, math.floor(width / scale - r.left - r.right - 2 * inset)),
        h = math.max(1, math.floor(height / scale - r.top - r.bottom - 2 * inset)),
    }
end

function G.fit(rect, area, center)
    local w = clamp(round(rect.w), 1, area.w)
    local h = clamp(round(rect.h), 1, area.h)
    return {
        x = round(center and area.x + (area.w - w) / 2 or clamp(rect.x, area.x, area.x + area.w - w)),
        y = round(center and area.y + (area.h - h) / 2 or clamp(rect.y, area.y, area.y + area.h - h)),
        w = w, h = h,
    }
end

function G.preset(key, area)
    local ratio = assert(G.presets[key], "unknown floating size")
    return G.fit({ w = area.w * ratio[1], h = area.h * ratio[2] }, area, true)
end

function G.nudge(rect, area, dx, dy)
    return G.fit({ x = rect.x, y = rect.y,
        w = rect.w + dx * math.max(1, round(area.w * G.step)),
        h = rect.h + dy * math.max(1, round(area.h * G.step)),
    }, area, false)
end

return G
