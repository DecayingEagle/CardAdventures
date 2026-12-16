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

return items
