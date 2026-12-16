-- Battle screen: enemies at the top, your hand at the bottom.
-- Mouse: click cards to select, click an enemy to target, buttons to act.
-- Keys: 1-8 select, Enter/Space play, X discard, Tab next target.
local registry = require("src.core.registry")
local screen = require("src.core.screen")
local scenes = require("src.core.scenes")
local util = require("src.core.util")
local ui = require("src.ui.draw")
local cards = require("src.game.cards")
local Battle = require("src.game.battle")
local hud = require("src.ui.items_hud")

local P = screen.px
local lg = love.graphics

local Scene = {}
Scene.__index = Scene

function Scene.new(game, foes, opts, on_done)
  local self = setmetatable({}, Scene)
  self.game, self.on_done = game, on_done
  self.battle = Battle.new(game.run, foes, opts)
  self.hand_pos = {} -- uid -> animated {x, y}
  self.end_timer = nil
  self.banner_t = self.battle.opening and 1.6 or 0
  self.t = 0
  self.popups = {}   -- floating damage / heal numbers
  self.fliers = {}   -- played cards flying at the enemy
  self.shake = 0
  self.seen_hp = { player = self.battle.player.hp }
  for i, e in ipairs(self.battle.enemies) do self.seen_hp[i] = e.hp end
  return self
end

-- Layout ------------------------------------------------------------------

function Scene:enemy_rect(i)
  local n = #self.battle.enemies
  local gap = P(n > 4 and 8 or 20)
  local w = math.min(P(110), math.floor((screen.w - P(16) - (n - 1) * gap) / n))
  local total = n * w + (n - 1) * gap
  local x = (screen.w - total) / 2 + (i - 1) * (w + gap)
  return x, P(40), w, P(120)
end

-- Where the draw pile sits (new cards slide in from here).
local PILE_X, PILE_Y = 8, 262

function Scene:card_target(i)
  -- The hand sits right of the draw pile and overlaps when it gets wide
  -- (e.g. the extra cards from the Upper Hand).
  local n = #self.battle.hand
  local left, right = P(PILE_X) + ui.card_w + P(10), screen.w - P(8)
  local w = ui.card_w + P(6)
  if n > 1 and n * w - P(6) > right - left then w = (right - left - ui.card_w) / (n - 1) end
  local total = (n - 1) * w + ui.card_w
  local x = math.max(left, (screen.w - total) / 2) + (i - 1) * w
  local card = self.battle.hand[i]
  local y = P(262) - (self.battle.selected[card.uid] and P(14) or 0)
  return x, y
end

local BTN = { play = { 470, 196, 76, 24 }, discard = { 552, 196, 76, 24 }, deck = { 552, 224, 76, 16 },
  sort_rank = { 470, 224, 37, 16 }, sort_suit = { 509, 224, 37, 16 } }
local function btn(name)
  local b = BTN[name]
  return P(b[1]), P(b[2]), P(b[3]), P(b[4])
end

-- Update / input -----------------------------------------------------------

function Scene:update(dt)
  for i, c in ipairs(self.battle.hand) do
    local tx, ty = self:card_target(i)
    local p = self.hand_pos[c.uid]
    if not p then p = { x = P(PILE_X), y = P(PILE_Y) }; self.hand_pos[c.uid] = p end
    local k = math.min(1, dt * 14)
    p.x, p.y = util.lerp(p.x, tx, k), util.lerp(p.y, ty, k)
  end
  self.t = self.t + dt
  for _, e in ipairs(self.battle.enemies) do
    e.flash = math.max(0, e.flash - dt)
    e.acting = math.max(0, (e.acting or 0) - dt)
  end
  self:watch_hp()
  for i = #self.popups, 1, -1 do
    local q = self.popups[i]
    q.t = q.t + dt
    if q.t > 0.9 then table.remove(self.popups, i) end
  end
  for i = #self.fliers, 1, -1 do
    local f = self.fliers[i]
    f.t = f.t + dt * 4
    if f.t >= 1 then table.remove(self.fliers, i) end
  end
  self.shake = math.max(0, self.shake - dt)
  self.banner_t = math.max(0, self.banner_t - dt)
  if self.battle.state ~= "player" then
    self.end_timer = (self.end_timer or 1.0) - dt
    if self.end_timer <= 0 then self:finish(self.battle.state) end
  end
end

-- Spawns floating numbers whenever someone's HP changes.
function Scene:watch_hp()
  local b = self.battle
  local function pop(old, new, x, y)
    if new ~= old then
      table.insert(self.popups, { x = x, y = y, t = 0, text = (new > old and "+" or "") .. (new - old),
        color = new > old and "good" or "bad" })
    end
  end
  for i, e in ipairs(b.enemies) do
    local x, y, w = self:enemy_rect(i)
    pop(self.seen_hp[i] or e.hp, e.hp, x + w / 2, y + P(30))
    self.seen_hp[i] = e.hp
  end
  if b.player.hp < self.seen_hp.player then self.shake = 0.25 end
  pop(self.seen_hp.player, b.player.hp, P(78), P(26))
  self.seen_hp.player = b.player.hp
end

-- Plays the selected cards, sending them flying at the target first.
function Scene:play()
  local b = self.battle
  local sel = b:selected_cards()
  if #sel == 0 or b.state ~= "player" then return end
  b:fix_target()
  local tx, ty, tw = self:enemy_rect(b.target)
  for _, c in ipairs(sel) do
    local p = self.hand_pos[c.uid]
    if p then
      table.insert(self.fliers, { card = c, x0 = p.x, y0 = p.y, x1 = tx + tw / 2 - ui.card_w / 2, y1 = ty + P(20), t = 0 })
    end
  end
  b:play()
end

function Scene:finish(result)
  scenes.pop()
  if self.on_done then self.on_done(result, self.battle) end
end

function Scene:hovered_card()
  local mx, my = screen.mouse()
  for i = #self.battle.hand, 1, -1 do
    local c = self.battle.hand[i]
    local p = self.hand_pos[c.uid]
    if p and util.point_in_rect(mx, my, p.x, p.y, ui.card_w, ui.card_h) then return c end
  end
end

function Scene:mousepressed(x, y, button)
  if button ~= 1 or self.battle.state ~= "player" then return end
  local mx, my = screen.to_virtual(x, y)
  local c = self:hovered_card()
  if c then self.battle:toggle(c) return end
  for i, e in ipairs(self.battle.enemies) do
    if e.hp > 0 and util.point_in_rect(mx, my, self:enemy_rect(i)) then self.battle.target = i return end
  end
  if util.point_in_rect(mx, my, btn("sort_rank")) then self.battle:set_sort("rank")
  elseif util.point_in_rect(mx, my, btn("sort_suit")) then self.battle:set_sort("suit")
  elseif util.point_in_rect(mx, my, btn("deck")) then
    local View = require("src.scenes.deck_view")
    local v = View.new(self.game.run, self.battle)
    v.is_deck_view = true
    scenes.push(v)
  elseif util.point_in_rect(mx, my, btn("play")) then self:play()
  elseif util.point_in_rect(mx, my, btn("discard")) then self.battle:discard() end
end

function Scene:action(name)
  local b = self.battle
  if b.state ~= "player" then return end
  local n = tonumber(name:match("^select_(%d+)$"))
  if n then
    if b.hand[n] then b:toggle(b.hand[n]) end
  elseif name == "confirm" or name == "throw" then self:play()
  elseif name == "discard" then b:discard()
  elseif name == "use_active" then b:use_active()
  elseif name == "use_consumable" then b:use_consumable(1)
  elseif name == "next_target" then
    for step = 1, #b.enemies do
      local i = (b.target + step - 1) % #b.enemies + 1
      if b.enemies[i].hp > 0 then b.target = i break end
    end
  elseif name == "debug_win" then -- debug: win instantly
    for _, e in ipairs(b.enemies) do e.hp = 0 end
    b:check_end()
  elseif name == "debug_leave" then -- debug: leave the battle
    self:finish("fled")
  end
end

-- Drawing ------------------------------------------------------------------

function Scene:draw()
  local b = self.battle
  ui.felt(screen.w, screen.h, self.t)
  -- The table rail your hand rests on.
  ui.color("outline", 0.5)
  lg.rectangle("fill", 0, P(252), screen.w, P(86))
  ui.color("trim_dim", 0.35)
  lg.rectangle("fill", 0, P(252), screen.w, 1)
  lg.push()
  if self.shake > 0 then
    lg.translate(math.floor(math.sin(self.t * 70) * P(3) + 0.5), math.floor(math.cos(self.t * 55) * P(2) + 0.5))
  end

  -- Top bar.
  local pl = b.player
  ui.bar(P(8), P(8), P(140), P(14), pl.hp, pl.max_hp, "bad", ("HP %d/%d"):format(pl.hp, pl.max_hp))
  ui.text(("Gold %d"):format(pl.gold), P(156), P(9), "med", "gold")
  self.item_areas = hud.bar(self.game.run, P(214), P(7), 16)
  ui.text(("Turn %d"):format(b.turn), 0, P(9), "med", "dim", "right", screen.w - P(8))

  -- Enemies.
  for i, e in ipairs(b.enemies) do
    local x, y, w, h = self:enemy_rect(i)
    local alive = e.hp > 0
    if i == b.target and alive and b.state == "player" then
      ui.panel(x, y, w, h, "panel_hi", P(4))
      ui.color("accent")
      lg.polygon("fill", x + w / 2 - P(5), y - P(8), x + w / 2 + P(5), y - P(8), x + w / 2, y - P(2))
    end
    if alive then
      local it, col = b:intent_text(e)
      ui.text(it, x, y + P(4), "med", col, "center", w)
      local shake = e.flash > 0 and math.sin(self.t * 80) * P(2) or 0
      local lunge = e.acting > 0 and math.sin(e.acting / 0.4 * math.pi) * P(10) or 0
      -- Big sprites (bosses) sit a little lower so the intent stays readable.
      local _, fh = require("src.ui.sprites").size(e.def.sprite or "")
      local low = fh and fh > 24 and P(6) or 0
      ui.color({ 0, 0, 0 }, 0.3)
      lg.ellipse("fill", math.floor(x + w / 2), y + P(70) + low, P(18), P(4))
      ui.enemy(e.def, x + w / 2 + shake, y + P(72) + low + lunge, 2, self.t + i * 0.37, e.flash)
      ui.text(e.name, x, y + P(74) + low, "name", "text", "center", w)
      ui.bar(x + P(8), y + P(92) + low / 2, w - P(16), P(10), e.hp, e.max_hp, "bad", ("%d/%d"):format(e.hp, e.max_hp))
      local status = {}
      if e.block > 0 then table.insert(status, "Block " .. e.block) end
      if e.poison_turns > 0 then table.insert(status, ("Poison %d (%d)"):format(e.poison, e.poison_turns)) end
      if e.strength > 0 then table.insert(status, "Str " .. e.strength) end
      local extra = e.def.status and e.def.status(b, e)
      if extra then table.insert(status, extra) end
      ui.text(table.concat(status, "  "), x, y + P(105), "small", "accent2", "center", w)
    else
      ui.text("defeated", x, y + P(48), "med", "dim", "center", w)
    end
  end

  -- Score preview for the selected cards.
  local sel = b:selected_cards()
  ui.panel(P(170), P(172), P(290), P(52), "panel", P(4))
  if #sel > 0 then
    local ctx = b:score(sel)
    ui.text(ctx.hand.name, P(178), P(176), "big", "accent")
    ui.text(("%s  x  %s  =  %d damage"):format(util.num(ctx.base), util.num(ctx.mult), ctx.damage), P(178), P(200), "med", "text")
    local extra = {}
    if ctx.heal > 0 then table.insert(extra, "heal " .. ctx.heal) end
    if ctx.poison > 0 then table.insert(extra, "poison " .. ctx.poison) end
    if #extra > 0 then ui.text(table.concat(extra, ", "), P(178), P(212), "small", "good") end
  else
    ui.text_mid(("Select up to %d cards"):format(pl.max_play), P(170), P(172), P(290), P(52), "med", "dim")
  end

  -- Log.
  for i, line in ipairs(b.log) do
    ui.text(line, P(8), P(172) + (i - 1) * P(11), "small", i == 1 and "text" or "dim")
  end

  -- Buttons.
  local can = b.state == "player"
  local px, py, pw, ph = btn("play")
  ui.button("Play", px, py, pw, ph, can and #sel > 0)
  local bx, by, bw, bh = btn("discard")
  ui.button(("Discard %d"):format(b.discards_left), bx, by, bw, bh, can and #sel > 0 and b.discards_left > 0)
  ui.text(("Draw pile %d   Used %d"):format(#b.draw_pile, #b.discard_pile), P(470), P(184), "small", "dim")
  local suit_mode = self.game.run.sort_mode == "suit"
  ui.text("Sort", P(436), P(227), "small", "dim")
  for _, opt in ipairs({ { "sort_rank", "Rank", not suit_mode }, { "sort_suit", "Suit", suit_mode } }) do
    local x, y, w, h = btn(opt[1])
    if opt[3] then
      ui.panel(x, y, w, h, { fill = "accent2", trim = "text", trim_alpha = 0.6, pips = false })
      ui.text_mid(opt[2], x, y - 1, w, h, "med", "text")
    else
      ui.button(opt[2], x, y, w, h, true)
    end
  end
  local dx, dy, dw, dh = btn("deck")
  ui.button("Deck (I)", dx, dy, dw, dh, true)

  -- Hand.
  local hover = self:hovered_card()
  for i, c in ipairs(b.hand) do
    -- Cards drawn since the last update have no animated position yet.
    local p = self.hand_pos[c.uid]
    if not p then
      local tx, ty = self:card_target(i)
      p = { x = tx, y = ty }
    end
    ui.card(c, p.x, p.y, { selected = b.selected[c.uid], hover = hover == c })
    ui.text(tostring(i), p.x, p.y + ui.card_h + P(2), "small", "dim", "center", ui.card_w)
  end
  if hover then
    local lines = { cards.name(hover), ("Base damage %d"):format(cards.value(hover)) }
    local ed = hover.edition and registry.editions[hover.edition]
    if ed then table.insert(lines, ed.description) end
    local p = self.hand_pos[hover.uid]
    ui.tooltip(lines, p.x, p.y - P(4))
  end

  -- Draw pile (new cards slide in from here).
  if #b.draw_pile > 0 then
    for k = math.min(3, #b.draw_pile), 1, -1 do ui.card_back(P(PILE_X) - k + 1, P(PILE_Y) - k + 1) end
  end
  for _, f in ipairs(self.fliers) do
    local t = f.t * f.t
    ui.card(f.card, util.lerp(f.x0, f.x1, t), util.lerp(f.y0, f.y1, t) - math.sin(f.t * math.pi) * P(30))
  end
  for _, q in ipairs(self.popups) do
    local a = 1 - math.max(0, q.t - 0.5) / 0.4
    ui.text(q.text, q.x - P(40), q.y - q.t * P(26), "num", q.color, "center", P(80))
    lg.setColor(1, 1, 1, a)
  end
  lg.pop()

  hud.tooltip(self.item_areas)
  ui.text("1-0 select   Enter play   X discard   Tab target   Q active   E omen   I deck   F3 win   F4 leave", P(8), screen.h - P(12), "small", "dim")

  if self.banner_t > 0 and b.state == "player" then
    local a = math.min(1, self.banner_t / 0.4)
    local up = b.opening == "upper_hand"
    ui.color("bg", 0.75 * a)
    lg.rectangle("fill", 0, P(150), screen.w, P(50))
    ui.color(up and "accent" or "bad", a)
    ui.text_mid(up and "Upper Hand!" or "Ambushed!", 0, P(150), screen.w, P(34), "huge", up and "accent" or "bad")
    ui.text_mid(up and ("You struck first: +%d cards this turn"):format(registry.balance.upper_hand_cards)
      or "The enemies act first", 0, P(180), screen.w, P(18), "body", "text")
  end

  if b.state ~= "player" then
    ui.color("bg", 0.7)
    lg.rectangle("fill", 0, 0, screen.w, screen.h)
    ui.text_mid(b.state == "won" and "Victory!" or "Defeated...", 0, 0, screen.w, screen.h, "huge",
      b.state == "won" and "accent" or "bad")
  end
end

return Scene
