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
  local left, width = P(112), P(474)
  for r, row in ipairs(rows) do
    table.sort(row, function(a, b) return a.rank < b.rank end)
    local step = math.floor(math.min(cw + P(4), (width - cw) / math.max(1, #row - 1)))
    for i, c in ipairs(row) do
      table.insert(self.slots, { card = c, x = left + (i - 1) * step, y = P(52) + (r - 1) * (ch + P(1)) })
    end
  end
  self.cw, self.ch = cw, ch
  self.rows_y = function(r) return P(52) + (r - 1) * (ch + P(1)) end
  -- Counts per rank and per suit: total in the deck, and (in battle) how
  -- many are still in the draw pile.
  self.rank_count, self.suit_count = {}, {}
  for _, c in ipairs(self.run.deck) do
    local left = (not self.battle or self.where[c.uid] == "draw") and 1 or 0
    for key, tbl in pairs({ [c.rank] = self.rank_count, [c.suit] = self.suit_count }) do
      tbl[key] = tbl[key] or { total = 0, left = 0 }
      tbl[key].total = tbl[key].total + 1
      tbl[key].left = tbl[key].left + left
    end
  end
end

local SUIT_INDEX = { spades = 1, hearts = 2, clubs = 3, diamonds = 4 }

-- "3/4" in battle (left to draw / in deck), just "4" outside battle.
function View:count_text(n)
  if not n then return "0", "dim" end
  if self.battle then return ("%d/%d"):format(n.left, n.total), n.left == 0 and "dim" or "text" end
  return tostring(n.total), "text"
end

function View:draw_counts()
  -- Ranks, Balatro style: one line per rank, aces at the top.
  local x, y, w = P(6), P(52), P(96)
  local h = 4 * (self.ch + P(1)) - P(1)
  ui.panel(x, y, w, h, { fill = "panel", pips = false })
  ui.text(self.battle and "Left to draw" or "In deck", x, y + P(4), "small", "dim", "center", w)
  local lh = (h - P(20)) / 13
  for i = 0, 12 do
    local rank = 14 - i
    local ly = y + P(17) + i * lh
    local txt, col = self:count_text(self.rank_count[rank])
    ui.text(cards.rank_label(rank) == "10" and "10" or cards.rank_label(rank), x + P(10), ly, "body", "trim")
    ui.text(txt, x, ly, "body", col, "right", w - P(10))
  end
  -- Suits: a count at the end of each row.
  for r, suit in ipairs(cards.suits) do
    local ry = self.rows_y(r) + self.ch / 2 - P(8)
    local txt, col = self:count_text(self.suit_count[suit])
    ui.color(cards.is_red({ suit = suit }) and "red_suit" or "trim")
    require("src.ui.sprites").draw("assets/sprites/cards/suits_big.png", SUIT_INDEX[suit], P(598), ry - P(4))
    ui.text(txt, P(588), ry + P(10), "body", col, "center", P(34))
  end
  lg.setColor(1, 1, 1, 1)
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
  ui.felt(screen.w, screen.h)
  local counts = { hand = 0, draw = 0, used = 0 }
  for _, w in pairs(self.where) do counts[w] = counts[w] + 1 end
  ui.text(("Your deck  (%d cards)"):format(#self.run.deck), P(40), P(8), "big", "accent")
  self:draw_counts()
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
