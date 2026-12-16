-- Seeded random number generator wrapper, so runs can be replayed from a seed.
local RNG = {}
RNG.__index = RNG

function RNG.new(seed)
  local self = setmetatable({}, RNG)
  self.seed = seed or os.time()
  if love and love.math then
    self.gen = love.math.newRandomGenerator(self.seed)
  else
    -- Plain Lua fallback (used by the test runner outside LÖVE).
    local state = self.seed
    self.gen = {
      random = function(_, a, b)
        state = (state * 1103515245 + 12345) % 2147483648
        local f = state / 2147483648
        if not a then return f end
        if not b then a, b = 1, a end
        return a + math.floor(f * (b - a + 1))
      end,
    }
  end
  return self
end

-- random() -> float, random(n) -> 1..n, random(a, b) -> a..b
function RNG:random(a, b)
  if a == nil then return self.gen:random() end
  if b == nil then return self.gen:random(1, a) end
  return self.gen:random(a, b)
end

function RNG:pick(list)
  return list[self:random(#list)]
end

-- Returns a function(n) usable by util.shuffle.
function RNG:int_fn()
  return function(n) return self:random(n) end
end

return RNG
