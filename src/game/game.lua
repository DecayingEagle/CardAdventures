-- Glue between scenes: holds the current run and starts rooms and battles.
local registry = require("src.core.registry")
local scenes = require("src.core.scenes")
local Run = require("src.game.run")
local floor = require("src.game.floor")

local game = { debug = { hitboxes = false } }

-- Starts a run. With no start_room you're dealt into floor 1 (a generated,
-- seeded floor); with one (e.g. "debug_hub") you start in that room.
function game.new_run(seed, start_room)
  game.run = Run.new(seed)
  game.run.room_states = {}
  if start_room then
    game.enter_room(start_room)
  else
    game.new_floor(1)
  end
end

-- Generates floor `depth` for the current run and enters its start room.
function game.new_floor(depth)
  local run, b = game.run, registry.balance
  local suit = "spades" -- floors 1-2 are the ♠ Graveyard Shift
  local pool, boss = {}, nil
  for _, e in ipairs(registry.list("enemies")) do
    if e.floor == suit then
      if e.boss then boss = boss or e.id else table.insert(pool, e.id) end
    end
  end
  run.floor = floor.generate(run.rng, { suit = suit, depth = depth, size = b.floor_rooms,
    enemy_pool = pool, boss = boss })
  run.floor.unlocked = {}
  run.floor.found = {}
  run.depth = depth
  require("src.ui.draw").set_suit(suit)
  game.enter_room(run.floor.start)
end

-- A room definition: the current floor's rooms first, then the registry.
function game.room_def(id)
  local f = game.run and game.run.floor
  return (f and f.rooms[id]) or registry.rooms[id]
end

function game.enter_room(id, from_dir)
  local Room = require("src.scenes.room")
  assert(game.room_def(id), "unknown room: " .. tostring(id))
  local f = game.run.floor
  if f and f.rooms[id] then f.visited[id] = true end
  scenes.switch(Room.new(game, id, from_dir))
end

-- Starts a battle over the current scene. on_done(result) gets "won"/"lost".
function game.start_battle(foes, opts, on_done)
  local BattleScene = require("src.scenes.battle")
  scenes.push(BattleScene.new(game, foes, opts, on_done))
end

function game.show_reward(gold, on_done, opts)
  local Reward = require("src.scenes.reward")
  scenes.push(Reward.new(game, gold, on_done, opts))
end

function game.floor_cleared()
  local Cleared = require("src.scenes.floor_cleared")
  scenes.switch(Cleared.new(game))
end

function game.game_over()
  local GameOver = require("src.scenes.gameover")
  scenes.switch(GameOver.new(game))
end

return game
