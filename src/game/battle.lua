-- Turn-based battle logic, kept free of drawing code so it can be tested.
-- Flow: the player selects up to `max_play` cards and plays them as a poker
-- hand at one enemy (or discards them), then every enemy acts.
local registry = require("src.core.registry")
local cards = require("src.game.cards")
local hands = require("src.game.hands")
local util = require("src.core.util")

local Battle = {}
Battle.__index = Battle

-- `foes` is a list of { id = enemy_id, hp = optional current hp }.
function Battle.new(run, foes, opts)
  opts = opts or {}
  local self = setmetatable({}, Battle)
  self.run, self.player = run, run.player
  self.is_boss = opts.boss or false
  self.enemies = {}
  for _, f in ipairs(foes) do
    local def = registry.get("enemies", f.id)
    table.insert(self.enemies, {
      def = def, name = def.name, hp = f.hp or def.hp, max_hp = def.hp,
      block = 0, poison = 0, poison_turns = 0, strength = 0,
      move_i = 1, flash = 0, acting = 0,
    })
  end
  self.draw_pile = util.shuffle(util.copy(run.deck), run.rng:int_fn())
  self.discard_pile, self.hand, self.selected = {}, {}, {}
  self.discards_left = self.player.discards
  self.target = 1
  self.turn = 1
  self.state = "player" -- "player" | "won" | "lost"
  self.log = {}
  self.last_score = nil
  for _, e in ipairs(self.enemies) do self:plan_intent(e) end
  self.opening = opts.upper_hand and "upper_hand" or opts.ambush and "ambush" or nil
  if self.opening == "upper_hand" then
    -- Upper Hand: extra cards in the first hand only.
    local base = self.player.hand_size
    self.player.hand_size = base + (registry.balance.upper_hand_cards or 0)
    self:draw_to_full()
    self.player.hand_size = base
    self:say("Upper Hand! You struck first")
  else
    self:draw_to_full()
  end
  if self.opening == "ambush" then
    -- Ambushed: the enemies get a free turn before yours.
    self:say("Ambushed!")
    self:enemy_turn()
    self.turn = 1
  end
  registry.emit("battle_start", self)
  return self
end

function Battle:say(msg)
  table.insert(self.log, 1, msg)
  if #self.log > 6 then table.remove(self.log) end
end

function Battle:draw_to_full()
  while #self.hand < self.player.hand_size do
    if #self.draw_pile == 0 then
      if #self.discard_pile == 0 then break end
      self.draw_pile = util.shuffle(self.discard_pile, self.run.rng:int_fn())
      self.discard_pile = {}
      self.reshuffles = (self.reshuffles or 0) + 1
      self:say(("Reshuffled %d used cards into the draw pile"):format(#self.draw_pile))
      registry.emit("reshuffle", self)
    end
    table.insert(self.hand, table.remove(self.draw_pile))
  end
  self:sort_hand()
end

-- Sorts the hand by rank (high first) or by suit, like Balatro. The
-- choice is kept for the rest of the run.
function Battle:sort_hand()
  local by_suit = self.run.sort_mode == "suit"
  table.sort(self.hand, function(a, b)
    if by_suit and a.suit ~= b.suit then return a.suit < b.suit end
    if a.rank ~= b.rank then return a.rank > b.rank end
    return a.suit < b.suit
  end)
end

function Battle:set_sort(mode)
  self.run.sort_mode = mode
  self:sort_hand()
end

function Battle:toggle(card)
  if self.selected[card.uid] then
    self.selected[card.uid] = nil
  elseif self:selected_count() < self.player.max_play then
    self.selected[card.uid] = true
  end
end

function Battle:selected_count()
  local n = 0
  for _ in pairs(self.selected) do n = n + 1 end
  return n
end

function Battle:selected_cards()
  local out = {}
  for _, c in ipairs(self.hand) do
    if self.selected[c.uid] then table.insert(out, c) end
  end
  return out
end

function Battle:living()
  local out = {}
  for _, e in ipairs(self.enemies) do if e.hp > 0 then table.insert(out, e) end end
  return out
end

function Battle:fix_target()
  local e = self.enemies[self.target]
  if e and e.hp > 0 then return end
  for i, en in ipairs(self.enemies) do
    if en.hp > 0 then self.target = i return end
  end
end

-- Works out damage for a set of cards without changing anything, so the UI
-- can show a preview. Editions add mult and effects through on_score hooks.
function Battle:score(list)
  local hand, scoring = hands.evaluate(list)
  local ctx = {
    battle = self, cards = list, scoring = scoring, hand = hand,
    base = 0, mult = hand and hand.mult or 0,
    heal = 0, poison = 0, gold = 0, notes = {},
  }
  if not hand then return ctx end
  for _, card in ipairs(scoring) do
    ctx.base = ctx.base + cards.value(card)
    local ed = card.edition and registry.editions[card.edition]
    if ed and ed.on_score then ed.on_score(ctx, card) end
  end
  registry.emit("hand_scored", ctx)
  ctx.damage = math.floor(ctx.base * ctx.mult + 0.5)
  return ctx
end

function Battle:damage_enemy(e, amount)
  local blocked = math.min(e.block, amount)
  e.block = e.block - blocked
  e.hp = math.max(0, e.hp - (amount - blocked))
  e.flash = 0.3
  return amount - blocked
end

function Battle:play()
  if self.state ~= "player" then return end
  local list = self:selected_cards()
  if #list == 0 then return end
  self:fix_target()
  local target = self.enemies[self.target]
  local ctx = self:score(list)
  local dealt = self:damage_enemy(target, ctx.damage)
  self:say(("%s: %s x %s = %d damage to %s"):format(
    ctx.hand.name, util.num(ctx.base), util.num(ctx.mult), dealt, target.name))
  if ctx.poison > 0 then
    target.poison = target.poison + ctx.poison
    target.poison_turns = math.max(target.poison_turns, registry.balance.poison_turns)
    self:say(("%s is poisoned (%d per turn)"):format(target.name, target.poison))
  end
  if ctx.heal > 0 then
    self.run:heal(ctx.heal)
    self:say(("Healed %d"):format(ctx.heal))
  end
  if ctx.gold > 0 then self.player.gold = self.player.gold + ctx.gold end
  -- Played cards go to the discard pile; "consumed" ones leave the deck.
  for _, c in ipairs(list) do
    util.remove_value(self.hand, c)
    local ed = c.edition and registry.editions[c.edition]
    if ed and ed.consumed and not self.is_boss then
      self.run:remove_card(c.uid)
      self:say(cards.name(c) .. " was used up")
    else
      table.insert(self.discard_pile, c)
    end
  end
  self.selected = {}
  self.last_score = ctx
  if self:check_end() then return end
  self:enemy_turn()
end

function Battle:discard()
  if self.state ~= "player" or self.discards_left <= 0 then return end
  local list = self:selected_cards()
  if #list == 0 then return end
  for _, c in ipairs(list) do
    util.remove_value(self.hand, c)
    table.insert(self.discard_pile, c)
  end
  self.selected = {}
  self.discards_left = self.discards_left - 1
  self:draw_to_full()
end

-- Chooses what an enemy will do next turn (shown to the player as intent).
function Battle:plan_intent(e)
  local moves = e.def.moves
  e.intent = moves[(e.move_i - 1) % #moves + 1]
  e.move_i = e.move_i + 1
end

function Battle:enemy_turn()
  for _, e in ipairs(self.enemies) do
    if e.hp > 0 and e.poison_turns > 0 then
      e.hp = math.max(0, e.hp - e.poison)
      e.poison_turns = e.poison_turns - 1
      e.flash = 0.3
      self:say(("%s takes %d poison"):format(e.name, e.poison))
      if e.poison_turns == 0 then e.poison = 0 end
    end
  end
  if self:check_end() then return end
  for _, e in ipairs(self.enemies) do
    if e.hp > 0 then
      e.block = 0
      local m = e.intent
      e.acting = 0.4 -- for the scene's attack animation
      if m.type == "attack" then
        local times = m.times or 1
        local dmg = m.amount + e.strength
        for _ = 1, times do self.player.hp = math.max(0, self.player.hp - dmg) end
        self:say(("%s hits you for %d%s"):format(e.name, dmg, times > 1 and (" x" .. times) or ""))
      elseif m.type == "block" then
        e.block = m.amount
        self:say(("%s blocks %d"):format(e.name, m.amount))
      elseif m.type == "buff" then
        e.strength = e.strength + m.amount
        self:say(("%s gains %d strength"):format(e.name, m.amount))
      end
      self:plan_intent(e)
    end
  end
  if self:check_end() then return end
  self.turn = self.turn + 1
  self:draw_to_full()
  registry.emit("turn_start", self)
end

function Battle:check_end()
  if self.player.hp <= 0 then
    self.state = "lost"
    return true
  end
  if #self:living() == 0 then
    self.state = "won"
    registry.emit("battle_won", self)
    return true
  end
  self:fix_target()
  return false
end

return Battle
