-- Shown after the floor's Jack falls. Floor 2 isn't built yet, so this is
-- where the run ends for now.
local screen = require("src.core.screen")
local ui = require("src.ui.draw")
local registry = require("src.core.registry")

local P = screen.px
local lg = love.graphics

local Cleared = {}
Cleared.__index = Cleared

function Cleared.new(game)
  local self = setmetatable({ game = game, t = 0 }, Cleared)
  local f, n = game.run.floor, 0
  for _ in pairs(f and f.visited or {}) do n = n + 1 end
  self.rooms = n
  return self
end

function Cleared:update(dt) self.t = self.t + dt end

function Cleared:action(name)
  if self.t > 0.8 and (name == "confirm" or name == "restart") then self.game.new_run() end
end
function Cleared:mousepressed() if self.t > 0.8 then self.game.new_run() end end

function Cleared:draw()
  local run = self.game.run
  ui.felt(screen.w, screen.h, self.t)
  ui.panel(P(140), P(70), P(360), P(220), "panel", P(6))
  ui.text("The Graveyard Shift", 0, P(84), "huge", "accent", "center", screen.w)
  ui.text("The Jack of Spades is buried for good.", 0, P(124), "body", "text", "center", screen.w)
  ui.text(("Rooms explored %d   Deck %d cards   Gold %d   Items %d"):format(self.rooms, #run.deck,
    run.player.gold, #run.items), 0, P(150), "med", "dim", "center", screen.w)
  local names = {}
  for _, id in ipairs(run.items) do table.insert(names, registry.items[id].name) end
  if run.active then table.insert(names, registry.items[run.active.id].name) end
  ui.text(#names > 0 and table.concat(names, ", ") or "No items this time", P(160), P(172), "small", "accent2", "center", P(320))
  ui.text("Floor 2 of the Graveyard Shift is still being dug.", 0, P(222), "body", "dim", "center", screen.w)
  ui.text(("Seed %s"):format(tostring(run.seed)), 0, P(240), "small", "dim", "center", screen.w)
  ui.text("Enter or click: deal a new run", 0, P(262), "med", "text", "center", screen.w)
  lg.setColor(1, 1, 1, 1)
end

return Cleared
