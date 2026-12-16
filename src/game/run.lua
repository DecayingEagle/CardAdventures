-- State of one playthrough: the player, their deck and the seeded RNG.
local RNG = require("src.core.rng")
local cards = require("src.game.cards")
local registry = require("src.core.registry")
local util = require("src.core.util")

local Run = {}
Run.__index = Run

function Run.new(seed)
  local b = registry.balance
  local self = setmetatable({}, Run)
  self.seed = seed or os.time()
  self.rng = RNG.new(self.seed)
  self.player = {
    hp = b.player_hp, max_hp = b.player_hp, gold = b.start_gold,
    hand_size = b.hand_size, max_play = b.max_cards_per_play,
    discards = b.discards_per_battle, throw_damage = b.throw_damage,
    keys = b.start_keys or 0,
  }
  self.items, self.consumables, self.active = {}, {}, nil
  self.deck = cards.standard_deck()
  self.cleared = {} -- room id -> true
  return self
end

function Run:heal(amount)
  self.player.hp = util.clamp(self.player.hp + amount, 0, self.player.max_hp)
end

-- Picks a random edition id weighted by each edition's `weight`.
function Run:random_edition()
  local total = 0
  local eds = registry.list("editions")
  for _, e in ipairs(eds) do total = total + (e.weight or 1) end
  local roll = self.rng:random() * total
  for _, e in ipairs(eds) do
    roll = roll - (e.weight or 1)
    if roll <= 0 then return e.id end
  end
  return eds[#eds] and eds[#eds].id
end

-- A random card for rewards; may roll an edition.
function Run:random_card()
  local card = cards.new(self.rng:random(2, 14), self.rng:pick(cards.suits))
  if self.rng:random() < (registry.balance.reward_edition_chance or 0) then
    card.edition = self:random_edition()
  end
  return card
end

function Run:remove_card(uid)
  for i, c in ipairs(self.deck) do
    if c.uid == uid then table.remove(self.deck, i) return true end
  end
  return false
end

return Run
