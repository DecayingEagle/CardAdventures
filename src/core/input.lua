-- Input layer: scenes react to named actions ("confirm", "throw", ...)
-- instead of raw keys, so keyboard, controller and rebinding all go
-- through this one file. Mouse clicks are still passed to scenes directly.
local input = {}

-- Keyboard bindings: action -> keys. Mods may change these.
input.keys = {
  -- Isaac-style: WASD moves, arrow keys throw in that direction.
  left = { "a" }, right = { "d" }, up = { "w" }, down = { "s" },
  throw_left = { "left" }, throw_right = { "right" }, throw_up = { "up" }, throw_down = { "down" },
  confirm = { "return", "kpenter" }, throw = { "space" }, cancel = { "escape" },
  discard = { "x" }, next_target = { "tab" }, deck = { "i" },
  use_active = { "q" }, use_consumable = { "e" },
  debug_menu = { "f1" }, debug_win = { "f3" }, debug_leave = { "f4" }, reload = { "f5" },
  fullscreen = { "f11" }, restart = { "r" }, skip = { "s" },
  select_1 = { "1" }, select_2 = { "2" }, select_3 = { "3" }, select_4 = { "4" },
  select_5 = { "5" }, select_6 = { "6" }, select_7 = { "7" }, select_8 = { "8" },
  select_9 = { "9" }, select_10 = { "0" },
}

-- Controller bindings (LÖVE gamepad button names). Full controller play
-- (cursor for cards and menus) is planned after the first floor.
input.buttons = {
  confirm = { "a" }, cancel = { "b" }, throw = { "x" }, discard = { "y" },
  next_target = { "rightshoulder" }, left = { "dpleft" }, right = { "dpright" },
  up = { "dpup" }, down = { "dpdown" }, debug_menu = { "back" }, deck = { "start" },
  use_active = { "leftshoulder" }, use_consumable = { "lefttrigger" },
}

local function build_lookup(map)
  local out = {}
  for action, list in pairs(map) do
    for _, k in ipairs(list) do
      out[k] = out[k] or {}
      table.insert(out[k], action)
    end
  end
  return out
end

function input.actions_for_key(key)
  input._keys = input._keys or build_lookup(input.keys)
  return input._keys[key] or {}
end

function input.actions_for_button(button)
  input._buttons = input._buttons or build_lookup(input.buttons)
  return input._buttons[button] or {}
end

-- Call after changing bindings at runtime.
function input.rebuild() input._keys, input._buttons = nil, nil end

function input.down(action)
  for _, k in ipairs(input.keys[action] or {}) do
    if love.keyboard.isDown(k) then return true end
  end
  for _, js in ipairs(love.joystick.getJoysticks()) do
    if js:isGamepad() then
      for _, b in ipairs(input.buttons[action] or {}) do
        if js:isGamepadDown(b) then return true end
      end
    end
  end
  return false
end

-- Throw direction from the arrow keys or the right stick, or nil.
function input.throw_vector()
  local x, y = 0, 0
  if input.down("throw_left") then x = x - 1 end
  if input.down("throw_right") then x = x + 1 end
  if input.down("throw_up") then y = y - 1 end
  if input.down("throw_down") then y = y + 1 end
  for _, js in ipairs(love.joystick.getJoysticks()) do
    if js:isGamepad() then
      local sx, sy = js:getGamepadAxis("rightx"), js:getGamepadAxis("righty")
      if sx * sx + sy * sy > 0.5 * 0.5 then x, y = sx, sy end
    end
  end
  if x == 0 and y == 0 then return nil end
  local len = math.sqrt(x * x + y * y)
  return x / len, y / len
end

-- Movement direction from keys or the left stick, length <= 1.
function input.move_vector()
  local x, y = 0, 0
  if input.down("left") then x = x - 1 end
  if input.down("right") then x = x + 1 end
  if input.down("up") then y = y - 1 end
  if input.down("down") then y = y + 1 end
  for _, js in ipairs(love.joystick.getJoysticks()) do
    if js:isGamepad() then
      local sx, sy = js:getGamepadAxis("leftx"), js:getGamepadAxis("lefty")
      if sx * sx + sy * sy > 0.2 * 0.2 then x, y = sx, sy end
    end
  end
  local len = math.sqrt(x * x + y * y)
  if len > 1 then x, y = x / len, y / len end
  return x, y
end

return input
