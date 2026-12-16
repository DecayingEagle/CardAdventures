-- Deck viewer: every card in your deck, one row per suit. During a battle
-- it also shows where each card is: in your hand, still in the draw pile,
-- or already used (in the discard pile).
local registry = require("src.core.registry")
local screen = require("src.core.screen")
local scenes = require("src.core.scenes")
local util = require("src.core.util")
local ui = require("src.ui.draw")
local cards = require("src.game.cards")

local P = screen.px
local lg = love.graphics

local View = {}
View.__index = View

local CARD_SCALE = 1 -- pixel art: whole-number scale only

function View.new(run, battle)
  local self = setmetatable({ run = run, battle = battle }, View)
  self.where = {} -- uid -> "hand" | "draw" | "used"
  if battle then
    for _, c in ipairs(battle.hand) do self.where[c.uid] = "hand" end
    for _, c in ipairs(battle.draw_pile) do self.where[c.uid] = "draw" end
    for _, c in ipairs(battle.discard_pile) do self.where[c.uid] = "used" end
  end
  self:layout()
  return self
end

function View:layout()
  local rows = {}
  for i, suit in ipairs(cards.suits) do rows[i] = {} end
  local suit_row = {}
  for i, s in ipairs(cards.suits) do suit_row[s] = i end
  for _, c in ipairs(self.run.deck) do table.insert(rows[suit_row[c.suit]], c) end
  self.slots = {}
  local cw, ch = ui.card_w * CARD_SCALE, ui.card_h * CARD_SCALE
  local left, width = P(40), P(560)
  for r, row in ipairs(rows) do
    table.sort(row, function(a, b) return a.rank < b.rank end)
    local step = math.floor(math.min(cw + P(4), (width - cw) / math.max(1, #row - 1)))
    for i, c in ipairs(row) do
      table.insert(self.slots, { card = c, x = left + (i - 1) * step, y = P(52) + (r - 1) * (ch + P(1)) })
    end
  end
  self.cw, self.ch = cw, ch
end

function View:hovered()
  local mx, my = screen.mouse()
  for i = #self.slots, 1, -1 do
    local s = self.slots[i]
    if util.point_in_rect(mx, my, s.x, s.y, self.cw, self.ch) then return s end
  end
end

function View:action(name)
  if name == "cancel" or name == "deck" or name == "confirm" then scenes.pop() end
end

function View:mousepressed(_, _, button)
  if button == 2 then scenes.pop() end
  if button == 1 and not self:hovered() then scenes.pop() end
end

function View:draw()
  ui.color("bg", 0.92)
  lg.rectangle("fill", 0, 0, screen.w, screen.h)
  local counts = { hand = 0, draw = 0, used = 0 }
  for _, w in pairs(self.where) do counts[w] = counts[w] + 1 end
  ui.text(("Your deck  (%d cards)"):format(#self.run.deck), P(40), P(8), "big", "accent")
  if self.battle then
    ui.text(("In hand %d     Draw pile %d     Used %d"):format(counts.hand, counts.draw, counts.used),
      P(40), P(30), "med", "text")
    ui.text("Used cards are shuffled back into the draw pile when it runs out.", 0, P(32), "small", "dim", "right", P(600))
  else
    ui.text("Your whole deck is shuffled at the start of every battle.", P(40), P(30), "med", "dim")
  end
  local hover = self:hovered()
  for _, s in ipairs(self.slots) do
    local w = self.where[s.card.uid]
    lg.push()
    lg.translate(s.x, s.y - (hover == s and P(4) or 0))
    lg.scale(CARD_SCALE)
    ui.card(s.card, 0, 0, { dim = w == "used", hover = hover == s })
    if w == "hand" then
      -- Marker on the card's visible left edge (cards overlap to the right).
      ui.color("accent")
      lg.rectangle("fill", 0, P(-3), P(30), P(3))
      lg.rectangle("fill", P(-3), P(-3), P(3), ui.card_h + P(3))
    end
    lg.pop()
  end
  -- Legend.
  if self.battle then
    local y = P(336)
    ui.panel(P(40), y + P(2), P(10), P(8), "accent", 1)
    ui.text("in hand", P(54), y, "body", "text")
    ui.panel(P(110), y + P(2), P(10), P(8), "card", 1)
    ui.text("still to draw", P(124), y, "body", "text")
    ui.color("card", 0.5)
    lg.rectangle("fill", P(200), y + P(2), P(10), P(8))
    ui.text("used", P(214), y, "body", "text")
  end
  ui.text("I / Esc / click to close", 0, P(336), "body", "dim", "right", P(600))
  if hover then
    local c = hover.card
    local lines = { cards.name(c), ("Base damage %d"):format(cards.value(c)) }
    local ed = c.edition and registry.editions[c.edition]
    if ed then table.insert(lines, ed.description) end
    ui.tooltip(lines, hover.x, hover.y - P(6))
  end
end

return View
