-- Sprite sheets: one PNG per sprite, frames laid out left to right.
-- Frames are square (height x height) unless a frame size is given.
-- Positions are snapped to the 640x360 grid so pixels stay crisp.
local sprites = { cache = {} }
local lg = love.graphics

-- Frame sizes for sheets whose frames aren't square.
sprites.frame_size = {
  ["assets/sprites/cards/ranks.png"] = { 8, 5 },
  ["assets/sprites/cards/suits_small.png"] = { 5, 5 },
  ["assets/sprites/cards/suits_big.png"] = { 13, 11 },
  ["assets/sprites/cards/thrown.png"] = { 12, 14 },
}

function sprites.get(path)
  local s = sprites.cache[path]
  if s ~= nil then return s or nil end
  if not love.filesystem.getInfo(path) then
    sprites.cache[path] = false
    return nil
  end
  local img = lg.newImage(path)
  img:setFilter("nearest", "nearest")
  local iw, ih = img:getDimensions()
  local size = sprites.frame_size[path]
  -- Default: square frames; an image narrower than it is tall is one frame.
  local fw, fh = size and size[1] or math.min(ih, iw), size and size[2] or ih
  s = { img = img, fw = fw, fh = fh, quads = {} }
  for i = 0, math.floor(iw / fw) - 1 do
    table.insert(s.quads, lg.newQuad(i * fw, 0, fw, fh, iw, ih))
  end
  s.n = #s.quads
  sprites.cache[path] = s
  return s
end

-- Draw frame (1-based, wraps around) with its top-left at x, y.
-- opts: flip (mirror horizontally), scale, r (rotation around the centre).
function sprites.draw(path, frame, x, y, opts)
  local s = sprites.get(path)
  if not s then return false end
  opts = opts or {}
  local sc = opts.scale or 1
  local q = s.quads[((frame or 1) - 1) % s.n + 1]
  local sx = opts.flip and -sc or sc
  local ox, oy = s.fw / 2, s.fh / 2
  lg.draw(s.img, q, math.floor(x + 0.5) + s.fw * sc / 2, math.floor(y + 0.5) + s.fh * sc / 2, opts.r or 0, sx, sc, ox, oy)
  return true
end

-- Draws a sprite with a white hit flash on top (additive).
function sprites.draw_flash(path, frame, x, y, opts, amount)
  lg.setColor(1, 1, 1, 1)
  sprites.draw(path, frame, x, y, opts)
  if amount and amount > 0 then
    lg.setBlendMode("add")
    lg.setColor(1, 1, 1, math.min(1, amount * 3))
    sprites.draw(path, frame, x, y, opts)
    lg.setBlendMode("alpha")
  end
end

function sprites.size(path)
  local s = sprites.get(path)
  if s then return s.fw, s.fh end
end

return sprites
