local G = dofile("hypr/land/float_geometry.lua")

local function equal(actual, expected)
    for key, value in pairs(expected) do
        assert(actual[key] == value, string.format("%s: expected %s, got %s", key, value, actual[key]))
    end
end

local laptop = { width = 2560, height = 1600, scale = 2, transform = 0,
    x = 0, y = 0, reserved = { left = 0, top = 30, right = 0, bottom = 0 } }
local area = G.area(laptop, 2)
equal(area, { x = 2, y = 32, w = 1276, h = 766 })
equal(G.preset("s", area), { x = 321, y = 205, w = 638, h = 421 })
equal(G.preset("m", area), { x = 194, y = 128, w = 893, h = 575 })
equal(G.preset("l", area), { x = 66, y = 71, w = 1148, h = 689 })

-- An external portrait monitor can have a negative desktop origin and panels
-- on several edges. Reserved dimensions are already logical pixels.
local portrait = { width = 2560, height = 1440, scale = 1.25, transform = 1,
    x = -1152, y = -200, reserved = { left = 10, top = 20, right = 30, bottom = 40 } }
equal(G.area(portrait, 2), { x = -1140, y = -178, w = 1108, h = 1984 })

local rect = { x = 400, y = 200, w = 500, h = 300 }
equal(G.nudge(rect, area, -1, 0), { x = 400, y = 200, w = 474, h = 300 })
equal(G.nudge(rect, area, 0, 1), { x = 400, y = 200, w = 500, h = 315 })
equal(G.fit({ x = -900, y = -100, w = 3000, h = 2000 }, area), area)

-- Repeated growth/shrink near an edge must always stay inside the work area.
for _, axis in ipairs({ { -1, 0 }, { 1, 0 }, { 0, -1 }, { 0, 1 } }) do
    local current = { x = 1100, y = 700, w = 150, h = 80 }
    for _ = 1, 100 do
        current = G.nudge(current, area, axis[1], axis[2])
        assert(current.x >= area.x and current.y >= area.y)
        assert(current.x + current.w <= area.x + area.w)
        assert(current.y + current.h <= area.y + area.h)
        assert(current.w > 0 and current.h > 0)
    end
end
print("Floating geometry: scale, reservations, rotation, presets and bounds OK")
