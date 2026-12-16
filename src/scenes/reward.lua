-- After a battle: gold, then pick one of a few cards to add to your deck.
local registry = require("src.core.registry")
local screen = require("src.core.screen")
local scenes = require("src.core.scenes")
local util = require("src.core.util")
local ui = require("src.ui.draw")
local cards = require("src.game.cards")

local P = screen.px
local lg = love.graphics

local Reward = {}
Reward.__index = Reward

function Reward.new(game, gold, on_done, opts)
  local self = setmetatable({}, Reward)
  self.title = opts and opts.title or "Room cleared!"
  self.game, self.on_done = game, on_done
  self.gold = gold or 0
  game.run.player.gold = game.run.player.gold + self.gold
  self.choices = {}
  for _ = 1, registry.balance.reward_choices do table.insert(self.choices, game.run:random_card()) end
  return self
end

function Reward:card_pos(i)
  local n = #self.choices
  local gap = P(44)
  local total = n * ui.card_w + (n - 1) * gap
  return (screen.w - total) / 2 + (i - 1) * (ui.card_w + gap), P(130)
end

local SKIP = { 280, 240, 80, 24 }

function Reward:pick(card)
  if card then table.insert(self.game.run.deck, card) end
  scenes.pop()
  if self.on_done then self.on_done(card) end
end

function Reward:hovered()
  local mx, my = screen.mouse()
  for i, c in ipairs(self.choices) do
    local x, y = self:card_pos(i)
    if util.point_in_rect(mx, my, x, y, ui.card_w, ui.card_h) then return c end
  end
end

function Reward:mousepressed(x, y, button)
  if button ~= 1 then return end
  local c = self:hovered()
  if c then return self:pick(c) end
  local mx, my = screen.to_virtual(x, y)
  if util.point_in_rect(mx, my, P(SKIP[1]), P(SKIP[2]), P(SKIP[3]), P(SKIP[4])) then self:pick(nil) end
end

function Reward:action(name)
  local n = tonumber(name:match("^select_(%d+)$"))
  if n and self.choices[n] then self:pick(self.choices[n])
  elseif name == "cancel" or name == "skip" then self:pick(nil) end
end

function Reward:draw()
  ui.color("bg", 0.85)
  lg.rectangle("fill", 0, 0, screen.w, screen.h)
  ui.text(self.title, 0, P(44), "huge", "accent", "center", screen.w)
  if self.gold > 0 then ui.text(("+%d gold"):format(self.gold), 0, P(80), "num", "gold", "center", screen.w) end
  ui.text("Choose a card to add to your deck", 0, P(104), "body", "dim", "center", screen.w)
  local hover = self:hovered()
  for i, c in ipairs(self.choices) do
    local x, y = self:card_pos(i)
    ui.card(c, x, y - (hover == c and P(6) or 0), { hover = hover == c })
    local ed = c.edition and registry.editions[c.edition]
    ui.text(ed and ed.description or cards.name(c), x - P(18), y + ui.card_h + P(6), "small", ed and "accent2" or "dim", "center", ui.card_w + P(36))
  end
  ui.button("Skip", P(SKIP[1]), P(SKIP[2]), P(SKIP[3]), P(SKIP[4]))
end

return Reward
