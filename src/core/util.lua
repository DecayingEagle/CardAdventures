-- Small helpers shared by the whole game.
local util = {}

function util.copy(t)
  local out = {}
  for k, v in pairs(t) do out[k] = v end
  return out
end

function util.deepcopy(t)
  if type(t) ~= "table" then return t end
  local out = {}
  for k, v in pairs(t) do out[k] = util.deepcopy(v) end
  return out
end

function util.clamp(x, lo, hi)
  if x < lo then return lo elseif x > hi then return hi end
  return x
end

function util.lerp(a, b, t) return a + (b - a) * t end

-- Fisher-Yates shuffle; `rng` is a function(n) returning 1..n.
function util.shuffle(list, rng)
  for i = #list, 2, -1 do
    local j = rng(i)
    list[i], list[j] = list[j], list[i]
  end
  return list
end

function util.index_of(list, value)
  for i, v in ipairs(list) do if v == value then return i end end
end

function util.remove_value(list, value)
  local i = util.index_of(list, value)
  if i then table.remove(list, i) end
  return i ~= nil
end

function util.point_in_rect(px, py, x, y, w, h)
  return px >= x and px <= x + w and py >= y and py <= y + h
end

-- Format a number without a trailing ".0".
function util.num(x)
  if x == math.floor(x) then return tostring(math.floor(x)) end
  return string.format("%.1f", x)
end

return util
