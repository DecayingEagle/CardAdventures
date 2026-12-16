-- Central registry of all game content. The base game and mods both add
-- content here through the mod API (see src/core/mods.lua), so nothing in
-- the engine code hard-codes a specific card edition, enemy or room.
local registry = {}

registry.kinds = { "editions", "enemies", "hands", "items", "movements", "rooms" }

function registry.reset()
  for _, kind in ipairs(registry.kinds) do
    registry[kind] = {}            -- id -> definition
    registry[kind .. "_order"] = {} -- ids in registration order
  end
  registry.listeners = {}           -- event name -> list of functions
  registry.balance = {}
end

local function add(kind, def, source)
  assert(type(def) == "table", kind .. ": definition must be a table")
  assert(type(def.id) == "string", kind .. ": definition needs a string id")
  def.source = def.source or source
  if not registry[kind][def.id] then
    table.insert(registry[kind .. "_order"], def.id)
  end
  -- Re-registering an id replaces it, which lets mods override base content.
  registry[kind][def.id] = def
  return def
end
registry.add = add

function registry.list(kind)
  local out = {}
  for _, id in ipairs(registry[kind .. "_order"]) do
    table.insert(out, registry[kind][id])
  end
  return out
end

function registry.get(kind, id)
  local def = registry[kind][id]
  if not def then error(("unknown %s id '%s'"):format(kind, tostring(id)), 2) end
  return def
end

function registry.on(event, fn)
  registry.listeners[event] = registry.listeners[event] or {}
  table.insert(registry.listeners[event], fn)
end

-- Call every listener for an event; errors in mods are logged, not fatal.
function registry.emit(event, ...)
  for _, fn in ipairs(registry.listeners[event] or {}) do
    local ok, err = pcall(fn, ...)
    if not ok then print(("[event %s] %s"):format(event, err)) end
  end
end

registry.reset()
return registry
