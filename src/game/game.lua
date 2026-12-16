-- Glue between scenes: holds the current run and starts rooms and battles.
local registry = require("src.core.registry")
local scenes = require("src.core.scenes")
local Run = require("src.game.run")

local game = { debug = { hitboxes = false } }

function game.new_run(seed, start_room)
  game.run = Run.new(seed)
  game.run.room_states = {}
  game.enter_room(start_room or "debug_hub")
end

function game.enter_room(id, from_dir)
  local Room = require("src.scenes.room")
  assert(registry.rooms[id], "unknown room: " .. tostring(id))
  scenes.switch(Room.new(game, id, from_dir))
end

-- Starts a battle over the current scene. on_done(result) gets "won"/"lost".
function game.start_battle(foes, opts, on_done)
  local BattleScene = require("src.scenes.battle")
  scenes.push(BattleScene.new(game, foes, opts, on_done))
end

function game.show_reward(gold, on_done)
  local Reward = require("src.scenes.reward")
  scenes.push(Reward.new(game, gold, on_done))
end

function game.game_over()
  local GameOver = require("src.scenes.gameover")
  scenes.switch(GameOver.new(game))
end

return game
