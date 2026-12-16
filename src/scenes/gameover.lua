local screen = require("src.core.screen")
local ui = require("src.ui.draw")

local GameOver = {}
GameOver.__index = GameOver

function GameOver.new(game) return setmetatable({ game = game }, GameOver) end

function GameOver:action(name)
  if name == "restart" or name == "confirm" then self.game.new_run() end
end
GameOver.mousepressed = function(self) self.game.new_run() end

function GameOver:draw()
  local P = screen.px
  ui.color("bg")
  love.graphics.rectangle("fill", 0, 0, screen.w, screen.h)
  ui.text("You died", 0, P(130), "huge", "bad", "center", screen.w)
  ui.text(("Seed %s   Deck %d cards   Gold %d"):format(tostring(self.game.run.seed), #self.game.run.deck, self.game.run.player.gold),
    0, P(176), "med", "dim", "center", screen.w)
  ui.text("Press R or click to start again", 0, P(200), "med", "text", "center", screen.w)
end

return GameOver
