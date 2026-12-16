-- Playing cards. A card is a plain table so it is easy to save and to mod:
--   { uid = 12, rank = 14, suit = "spades", edition = "holographic" or nil }
local registry = require("src.core.registry")

local cards = {}

cards.suits = { "spades", "hearts", "clubs", "diamonds" }
cards.rank_names = { [11] = "J", [12] = "Q", [13] = "K", [14] = "A" }
cards.rank_long = { [11] = "Jack", [12] = "Queen", [13] = "King", [14] = "Ace" }

local next_uid = 0
function cards.new(rank, suit, edition)
  next_uid = next_uid + 1
  return { uid = next_uid, rank = rank, suit = suit, edition = edition }
end

function cards.standard_deck()
  local deck = {}
  for _, suit in ipairs(cards.suits) do
    for rank = 2, 14 do table.insert(deck, cards.new(rank, suit)) end
  end
  return deck
end

function cards.rank_label(rank) return cards.rank_names[rank] or tostring(rank) end

function cards.name(card)
  local r = cards.rank_long[card.rank] or tostring(card.rank)
  local s = r .. " of " .. card.suit:sub(1, 1):upper() .. card.suit:sub(2)
  if card.edition then
    local ed = registry.editions[card.edition]
    s = (ed and ed.name or card.edition) .. " " .. s
  end
  return s
end

-- Base damage a card contributes when it scores (set in balance.lua).
function cards.value(card)
  local values = registry.balance.card_values
  return values and values[card.rank] or card.rank
end

function cards.is_red(card) return card.suit == "hearts" or card.suit == "diamonds" end

return cards
