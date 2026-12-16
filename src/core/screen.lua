-- Resolution handling.
--
-- The game is laid out on a 640x360 grid, which scales by a whole number to
-- every common screen: 720p (2x), 1080p (3x), 1440p (4x), 4K (6x).
-- Pixel-art sprites snap to that grid, so they stay perfectly crisp.
-- Everything else (text, shapes, movement) is drawn at the monitor's real
-- resolution, so the game looks detailed and smooth rather than chunky.
--
-- Layout code works in grid units. screen.px(n) is kept as the single place
-- to convert sizes, in case the grid ever changes.
local screen = { w = 640, h = 360, scale = 1, ox = 0, oy = 0 }

function screen.px(n) return n end

function screen.load()
  love.graphics.setDefaultFilter("nearest", "nearest")
  screen.resize(love.graphics.getDimensions())
end

screen.on_resize = {}

function screen.resize(ww, wh)
  local s = math.min(ww / screen.w, wh / screen.h)
  -- Whole-number scale when the window is big enough; otherwise shrink.
  screen.scale = s >= 1 and math.floor(s) or s
  screen.ox = math.floor((ww - screen.w * screen.scale) / 2)
  screen.oy = math.floor((wh - screen.h * screen.scale) / 2)
  for _, fn in ipairs(screen.on_resize) do fn(screen.scale) end
end

function screen.begin()
  love.graphics.clear(0.06, 0.04, 0.08, 1)
  love.graphics.push()
  love.graphics.translate(screen.ox, screen.oy)
  love.graphics.scale(screen.scale)
  love.graphics.setScissor(screen.ox, screen.oy, screen.w * screen.scale, screen.h * screen.scale)
end

function screen.finish()
  love.graphics.setScissor()
  love.graphics.pop()
end

-- Snap a position to the pixel-art grid (use for sprites).
function screen.snap(x) return math.floor(x + 0.5) end

-- Window coordinates -> grid coordinates.
function screen.to_virtual(x, y)
  return (x - screen.ox) / screen.scale, (y - screen.oy) / screen.scale
end

function screen.mouse()
  return screen.to_virtual(love.mouse.getPosition())
end

return screen
