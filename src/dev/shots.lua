-- Dev tool: sets up a named situation, lets it run for a moment and saves a
-- screenshot to an absolute path, then quits. Used to check visuals without
-- playing by hand, e.g.:  love . --shot battle /tmp/battle.png --size 2560x1440
local scenes = require("src.core.scenes")

local shots = {}
local state = {}

local setups
setups = {
  hub = function(game) end,
  room = function(game) game.enter_room("debug_group") end,
  secrets = function(game) game.enter_room("debug_secrets") end,
  battle = function(game)
    game.enter_room("debug_group")
    local run = game.run
    run.deck[1].edition = "holographic"
    run.deck[2].edition = "sour"
    run.deck[3].edition = "mirrored"
    game.start_battle({ { id = "loose_card" }, { id = "paper_cut" }, { id = "card_shark" } }, {})
    local b = scenes.top().battle
    for i = 1, 2 do b:toggle(b.hand[i]) end
  end,
  upper_hand = function(game)
    game.enter_room("debug_group")
    game.start_battle({ { id = "loose_card" }, { id = "paper_cut" } }, { upper_hand = true })
  end,
  deck = function(game)
    setups.battle(game)
    local b = scenes.top().battle
    b:play()
    local View = require("src.scenes.deck_view")
    scenes.push(View.new(game.run, b))
  end,
  spades_room = function(game) game.enter_room("debug_spades") end,
  spades_room2 = function(game) game.enter_room("debug_spades2") end,
  spades = function(game)
    game.enter_room("debug_spades")
    game.start_battle({ { id = "shovelhead" }, { id = "tombstone_effigy" }, { id = "doomsday_clock" } }, {})
  end,
  spades2 = function(game)
    game.enter_room("debug_spades2")
    game.start_battle({ { id = "tomb_grub" }, { id = "coffin_ace" }, { id = "lost_soul" } }, {})
  end,
  -- Floor 1 (a generated floor; pass --seed to pick one).
  floor = function(game)
    local items = require("src.game.items")
    for _, id in ipairs({ "black_lily", "ghost_candle", "night_lantern", "funeral_bell", "last_rites" }) do items.give(game.run, id) end
    game.run.active.charge = 1
  end,
  floor_map = function(game)
    setups.floor(game)
    local f = game.run.floor
    for id, r in pairs(f.rooms) do if r.cell.type ~= "secret" then f.visited[id] = true end end
    for id, r in pairs(f.rooms) do if r.cell.type == "normal" and #r.doors >= 2 then game.enter_room(id) break end end
  end,
  treasure = function(game) setups.floor(game); setups.goto_type(game, "treasure") end,
  shop = function(game)
    setups.floor(game); game.run.player.gold = 25; setups.goto_type(game, "shop")
    local room = scenes.top()
    local q = room.state.pickups[2]
    room.player.x, room.player.y = (q.x - 0.5) * room.T, (q.y + 0.6) * room.T
  end,
  secret = function(game) setups.floor(game); setups.goto_type(game, "secret") end,
  boss_room = function(game) setups.floor(game); setups.goto_type(game, "boss"); scenes.top().wake = 99 end,
  boss = function(game)
    setups.boss_room(game)
    scenes.top():begin_battle({})
    local b = scenes.top().battle
    b.enemies_acting = true
    b.enemies[1].def.moves[2].run(b, b.enemies[1])
    b.enemies_acting = false
    for i = 1, 3 do b:toggle(b.hand[i]) end
  end,
  floor_cleared = function(game) setups.floor(game); game.floor_cleared() end,
  goto_type = function(game, t)
    for id, r in pairs(game.run.floor.rooms) do
      if r.cell.type == t then game.run.floor.visited[id] = true; game.enter_room(id); return end
    end
  end,
  reward = function(game) game.enter_room("debug_single"); game.show_reward(12) end,
  debug = function(game)
    local Menu = require("src.scenes.debug_menu")
    scenes.push(Menu.new(game))
  end,
}

function shots.start(game, name, out)
  state.out, state.t, state.done = out, 0, false
  assert(setups[name], "unknown shot " .. tostring(name))(game)
end

function shots.update(dt)
  state.t = state.t + dt
  if state.t > 0.4 and not state.done then
    state.done = true
    love.graphics.captureScreenshot(function(img)
      local f = assert(io.open(state.out, "wb"))
      f:write(img:encode("png"):getString())
      f:close()
      love.event.quit(0)
    end)
  end
end

return shots
