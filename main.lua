-- CardAdventures entry point.
--   love .                 play
--   love . --test          run the test suite and exit
--   love . --shot NAME OUT [--size WxH]   save a screenshot of a scene (dev tool)
local screen = require("src.core.screen")
local scenes = require("src.core.scenes")
local mods = require("src.core.mods")
local ui = require("src.ui.draw")
local game = require("src.game.game")
local input = require("src.core.input")

local dev = nil

local function parse_args(args)
  local opts = {}
  local i = 1
  while args[i] do
    local a = args[i]
    if a == "--test" then opts.test = true
    elseif a == "--shot" then opts.shot, opts.out = args[i + 1], args[i + 2]; i = i + 2
    elseif a == "--size" then opts.size = args[i + 1]; i = i + 1
    elseif a == "--seed" then opts.seed = tonumber(args[i + 1]); i = i + 1 end
    i = i + 1
  end
  return opts
end

function love.load(args)
  local opts = parse_args(args or {})
  if opts.test or opts.shot then
    -- Headless tools: print errors and exit instead of showing the error screen.
    function love.errorhandler(msg)
      print(debug.traceback("Error: " .. tostring(msg), 2))
      return nil
    end
  end
  if opts.size then
    local w, h = opts.size:match("(%d+)x(%d+)")
    love.window.setMode(tonumber(w), tonumber(h), { resizable = true })
  end
  screen.load()
  ui.load()
  mods.load_all()
  if opts.test then
    local ok = require("tests.run")()
    love.event.quit(ok and 0 or 1)
    return
  end
  game.new_run(opts.seed)
  if opts.shot then
    dev = require("src.dev.shots")
    dev.start(game, opts.shot, opts.out)
  end
end

function love.update(dt)
  dt = math.min(dt, 1 / 20)
  if dev then dev.update(dt) end
  scenes.update(dt)
end

function love.draw()
  screen.begin()
  scenes.draw()
  screen.finish()
end

function love.resize(w, h) screen.resize(w, h) end

-- Global actions first, everything else goes to the top scene.
local function action(name)
  if name == "debug_menu" and not (scenes.top() and scenes.top().is_debug_menu) then
    local Menu = require("src.scenes.debug_menu")
    local m = Menu.new(game)
    m.is_debug_menu = true
    scenes.push(m)
  elseif name == "deck" and not (scenes.top() and scenes.top().is_deck_view) and game.run then
    local top = scenes.top()
    local View = require("src.scenes.deck_view")
    local v = View.new(game.run, top and top.battle)
    v.is_deck_view = true
    scenes.push(v)
  elseif name == "reload" then
    mods.load_all()
    game.new_run()
  elseif name == "fullscreen" then
    love.window.setFullscreen(not love.window.getFullscreen())
  else
    scenes.dispatch("action", name)
  end
end

function love.keypressed(key)
  for _, a in ipairs(input.actions_for_key(key)) do action(a) end
end

function love.gamepadpressed(_, button)
  for _, a in ipairs(input.actions_for_button(button)) do action(a) end
end

function love.mousepressed(x, y, button) scenes.dispatch("mousepressed", x, y, button) end
function love.wheelmoved(x, y) scenes.dispatch("wheelmoved", x, y) end
