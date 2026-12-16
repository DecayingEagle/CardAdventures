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
  }
  self.deck = cards.standard_deck()
  self.cleared = {} -- room id -> true
  self.benched = {} -- card uid -> true: thrown cards that sit out the next battle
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

-- Picks a random card that isn't benched yet and benches it, or returns
-- nil when too few cards would be left for the next battle.
function Run:bench_random_card()
  local free = {}
  for _, c in ipairs(self.deck) do if not self.benched[c.uid] then table.insert(free, c) end end
  if #free <= (registry.balance.min_cards_for_battle or 0) then return nil end
  local card = self.rng:pick(free)
  self.benched[card.uid] = true
  return card
end

function Run:benched_count()
  local n = 0
  for _ in pairs(self.benched) do n = n + 1 end
  return n
end

function Run:remove_card(uid)
  for i, c in ipairs(self.deck) do
    if c.uid == uid then table.remove(self.deck, i) return true end
  end
  return false
end

return Run
