-- Poker hand detection. The hands themselves (names, mults, match rules) are
-- registered as content in content/base/mod.lua; this file holds the shared
-- helpers and picks the best matching hand.
local registry = require("src.core.registry")

local hands = {}

-- Groups cards by rank: returns list of groups sorted by size, then rank.
function hands.groups(list)
  local by_rank = {}
  for _, c in ipairs(list) do
    by_rank[c.rank] = by_rank[c.rank] or {}
    table.insert(by_rank[c.rank], c)
  end
  local groups = {}
  for _, g in pairs(by_rank) do table.insert(groups, g) end
  table.sort(groups, function(a, b)
    if #a ~= #b then return #a > #b end
    return a[1].rank > b[1].rank
  end)
  return groups
end

function hands.is_flush(list)
  if #list < 5 then return false end
  for i = 2, #list do
    if list[i].suit ~= list[1].suit then return false end
  end
  return true
end

-- Five cards with consecutive ranks; A-2-3-4-5 counts as a straight.
function hands.is_straight(list)
  if #list < 5 then return false end
  local ranks = {}
  for _, c in ipairs(list) do table.insert(ranks, c.rank) end
  table.sort(ranks)
  for i = 2, #ranks do
    if ranks[i] == ranks[i - 1] then return false end
  end
  if ranks[#ranks] - ranks[1] == 4 then return true end
  return ranks[1] == 2 and ranks[2] == 3 and ranks[3] == 4 and ranks[4] == 5 and ranks[5] == 14
end

function hands.highest(list)
  local best
  for _, c in ipairs(list) do
    if not best or c.rank > best.rank then best = c end
  end
  return best
end

-- Returns the best hand definition and the cards that score for it.
function hands.evaluate(list)
  if #list == 0 then return nil, {} end
  local defs = registry.list("hands")
  table.sort(defs, function(a, b) return (a.priority or 0) > (b.priority or 0) end)
  for _, def in ipairs(defs) do
    local scoring = def.match(list, hands)
    if scoring then return def, scoring end
  end
  return nil, {}
end

return hands
