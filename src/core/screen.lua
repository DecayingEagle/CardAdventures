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

-- Use a whole-number scale when it fills most of the window (pixel-perfect
-- sprites); otherwise fill the window, so odd sizes like a tiled or
-- maximised window with panels (e.g. 2556x1392) don't leave big borders.
screen.integer_threshold = 0.9

function screen.resize(ww, wh)
  screen.win_w, screen.win_h = ww, wh
  local fit = math.min(ww / screen.w, wh / screen.h)
  local whole = math.floor(fit)
  if whole >= 1 and whole / fit >= screen.integer_threshold then
    screen.scale = whole
  else
    screen.scale = fit
  end
  screen.ox = math.floor((ww - screen.w * screen.scale) / 2)
  screen.oy = math.floor((wh - screen.h * screen.scale) / 2)
  for _, fn in ipairs(screen.on_resize) do fn(screen.scale) end
end

-- Some window managers (notably on Wayland) don't always send a resize
-- event when a window is maximised or tiled, so check every frame.
function screen.check_size()
  local ww, wh = love.graphics.getDimensions()
  if ww ~= screen.win_w or wh ~= screen.win_h then screen.resize(ww, wh) end
end

function screen.begin()
  screen.check_size()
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
