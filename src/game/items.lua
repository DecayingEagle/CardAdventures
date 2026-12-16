-- Items: passive (always on, like Isaac items or Balatro jokers), active
-- (recharge by clearing rooms, use with Q) and consumable cards (one use,
-- use with E). Definitions live in the registry ("items"); see docs/Modding.md.
local registry = require("src.core.registry")

local items = {}

items.MAX_CONSUMABLES = 2

-- Calls hook `name` on every passive item the run holds.
function items.emit(run, name, ...)
  for _, id in ipairs(run.items or {}) do
    local def = registry.items[id]
    if def and def[name] then def[name](...) end
  end
end

function items.has(run, id)
  for _, i in ipairs(run.items or {}) do if i == id then return true end end
  return false
end

-- Gives an item to the run. Returns ok, message, and the item that was
-- swapped out (active items only: you can hold one at a time).
function items.give(run, id)
  local def = registry.get("items", id)
  if def.kind == "active" then
    local old = run.active and run.active.id
    run.active = { id = id, charge = def.charge or 1 }
    return true, def.name, old
  elseif def.kind == "consumable" then
    if #run.consumables >= items.MAX_CONSUMABLES then return false, "Your pockets are full" end
    table.insert(run.consumables, id)
    return true, def.name
  end
  table.insert(run.items, id)
  if def.on_pickup then def.on_pickup(run) end
  return true, def.name
end

-- Clearing a room charges the active item by one.
function items.room_cleared(run)
  if run.active then
    local def = registry.items[run.active.id]
    run.active.charge = math.min(def.charge or 1, run.active.charge + 1)
  end
  items.emit(run, "on_room_cleared", run)
end

local function usable(def, where)
  local u = def.use_in or "battle"
  return u == "any" or u == where
end

-- where = "battle" | "room"; ctx = the battle, or the room scene.
function items.use_active(run, where, ctx)
  local a = run.active
  if not a then return false, "No active item" end
  local def = registry.items[a.id]
  if a.charge < (def.charge or 1) then return false, def.name .. " is not charged" end
  if not usable(def, where) then return false, def.name .. " only works in " .. (def.use_in or "battle") end
  a.charge = 0
  def.use(ctx, run)
  return true, def.name
end

function items.use_consumable(run, i, where, ctx)
  local id = run.consumables[i or 1]
  if not id then return false, "No cards in your pocket" end
  local def = registry.items[id]
  if not usable(def, where) then return false, def.name .. " only works in " .. (def.use_in or "battle") end
  table.remove(run.consumables, i or 1)
  def.use(ctx, run)
  return true, def.name
end

-- Random item id from a pool ("treasure", "shop", "secret"), skipping ones
-- the run already has. kind filters by item kind (optional).
function items.random(run, pool, kind, suit)
  local options = {}
  for _, def in ipairs(registry.list("items")) do
    local in_pool = false
    for _, p in ipairs(def.pools or { "treasure", "shop" }) do if p == pool then in_pool = true end end
    local f = def.floor or "any"
    if in_pool and (not kind or def.kind == kind) and (f == "any" or f == suit)
      and not items.has(run, def.id) and not (run.active and run.active.id == def.id)
      and not (run.seen_items or {})[def.id] then
      table.insert(options, def.id)
    end
  end
  if #options == 0 then return nil end
  local id = run.rng:pick(options)
  run.seen_items = run.seen_items or {}
  if registry.items[id].kind ~= "consumable" then run.seen_items[id] = true end
  return id
end

-- Picks an item for a pedestal: passives mostly, sometimes an active.
local function pedestal_item(run, pool, suit)
  local kind = run.rng:random() < 0.7 and "passive" or "active"
  return items.random(run, pool, kind, suit) or items.random(run, pool, kind == "passive" and "active" or "passive", suit)
end

-- Fills a room's item slots ({x, y} tiles) with pickups for its type.
-- A pickup is { x, y, kind = "item"|"key"|"heal"|"card_pack"|"gold", id, price, amount }.
function items.stock(run, room_type, slots, suit)
  local b = registry.balance
  local prices = b.shop_prices or {}
  local out = {}
  local function put(i, p)
    if not slots[i] or not p then return end
    p.x, p.y = slots[i].x, slots[i].y
    table.insert(out, p)
  end
  local function item(id, price) return id and { kind = "item", id = id, price = price } end
  if room_type == "treasure" then
    put(1, item(pedestal_item(run, "treasure", suit)))
  elseif room_type == "shop" then
    put(1, item(items.random(run, "shop", "passive", suit), prices.passive))
    put(2, item(items.random(run, "shop", "active", suit), prices.active))
    put(3, item(items.random(run, "shop", "consumable", suit), prices.consumable))
    put(4, { kind = "key", price = prices.key })
    put(5, { kind = "heal", amount = b.shop_heal or 15, price = prices.heal })
    put(6, { kind = "card_pack", price = prices.card_pack })
  elseif room_type == "secret" then
    put(1, item(items.random(run, "secret", "consumable", suit)))
    local g = b.secret_gold or { 10, 25 }
    put(2, { kind = "gold", amount = run.rng:random(g[1], g[2]) })
  end
  return out
end

-- Tries to take a pickup. Returns ok, message, and a pickup to leave in its
-- place (the active item you swapped out), if any. Card packs return
-- ok, msg, nil, "card_pack" so the room can open the card choice.
function items.take(run, p)
  local pl = run.player
  if p.price and pl.gold < p.price then return false, ("Costs %d gold"):format(p.price) end
  local msg, swap, extra
  if p.kind == "item" then
    local ok, m, old = items.give(run, p.id)
    if not ok then return false, m end
    msg = m
    if old then swap = { kind = "item", id = old, x = p.x, y = p.y } end
  elseif p.kind == "key" then
    pl.keys = pl.keys + 1; msg = "Key"
  elseif p.kind == "heal" then
    if pl.hp >= pl.max_hp then return false, "You're already at full health" end
    run:heal(p.amount); msg = ("Healed %d"):format(p.amount)
  elseif p.kind == "gold" then
    pl.gold = pl.gold + p.amount; msg = ("+%d gold"):format(p.amount)
  elseif p.kind == "card_pack" then
    msg, extra = "Card pack", "card_pack"
  end
  if p.price then pl.gold = pl.gold - p.price; msg = msg .. (" (-%d gold)"):format(p.price) end
  return true, msg, swap, extra
end

-- Name and description lines for a pickup (tooltips).
function items.describe(p)
  if p.kind == "item" then
    local def = registry.items[p.id]
    local kind = def.kind == "active" and ("Active, Q, recharges in %d rooms"):format(def.charge or 1)
      or def.kind == "consumable" and "Omen card, E, one use" or "Passive"
    return { def.name, def.description or "", kind }
  elseif p.kind == "key" then return { "Grave Key", "Opens a locked door" }
  elseif p.kind == "heal" then return { "Funeral Wreath", ("Heal %d"):format(p.amount) }
  elseif p.kind == "card_pack" then return { "Card Pack", "Choose 1 of 3 cards for your deck" }
  elseif p.kind == "gold" then return { "Grave Goods", ("%d gold"):format(p.amount) } end
  return { "?" }
end

return items
