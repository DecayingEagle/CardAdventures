-- Mod loading. Every mod (including the base game in content/base) is a
-- folder with a mod.lua that returns:
--   { id = "my_mod", name = "My Mod", version = "1.0", init = function(api) ... end }
-- Mods are looked up in "mods/" both next to the game and in LÖVE's save
-- directory, so players can drop mods in without touching the game files.
local registry = require("src.core.registry")
local rooms = require("src.game.rooms")

local mods = { loaded = {}, errors = {} }

local function make_api(mod_dir, mod_id)
  local api = {}
  api.mod_dir = mod_dir
  api.balance = registry.balance
  api.cards = require("src.game.cards") -- card helpers (name, value, is_red)

  function api.add_edition(def) return registry.add("editions", def, mod_id) end
  function api.add_enemy(def) return registry.add("enemies", def, mod_id) end
  function api.add_hand(def) return registry.add("hands", def, mod_id) end
  function api.add_item(def) return registry.add("items", def, mod_id) end
  function api.add_room(def) return registry.add("rooms", def, mod_id) end
  function api.add_movement(id, fn)
    return registry.add("movements", { id = id, update = fn }, mod_id)
  end
  -- Load every *.room file in a folder of this mod (default "rooms").
  function api.add_rooms_from(subdir)
    local dir = mod_dir .. "/" .. (subdir or "rooms")
    for _, name in ipairs(love.filesystem.getDirectoryItems(dir)) do
      if name:match("%.room$") then
        local path = dir .. "/" .. name
        local ok, room = pcall(rooms.parse, love.filesystem.read(path), name:gsub("%.room$", ""))
        if ok then
          registry.add("rooms", room, mod_id)
        else
          table.insert(mods.errors, path .. ": " .. tostring(room))
        end
      end
    end
  end
  function api.on(event, fn) registry.on(event, fn) end
  function api.get(kind, id) return registry[kind][id] end
  function api.log(...) print("[" .. mod_id .. "]", ...) end
  return api
end

local function load_mod(dir)
  local path = dir .. "/mod.lua"
  if not love.filesystem.getInfo(path) then return end
  local ok, result = pcall(function()
    local chunk = assert(love.filesystem.load(path))
    local mod = chunk()
    assert(type(mod) == "table" and type(mod.init) == "function",
      "mod.lua must return a table with an init(api) function")
    mod.id = mod.id or dir:match("([^/]+)$")
    mod.init(make_api(dir, mod.id))
    return mod
  end)
  if ok then
    table.insert(mods.loaded, result)
  else
    table.insert(mods.errors, path .. ": " .. tostring(result))
    print("[mods] failed to load " .. path .. ": " .. tostring(result))
  end
end

function mods.load_all()
  registry.reset()
  mods.loaded, mods.errors = {}, {}
  load_mod("content/base")
  local names = love.filesystem.getDirectoryItems("mods")
  table.sort(names)
  for _, name in ipairs(names) do
    if love.filesystem.getInfo("mods/" .. name, "directory") then
      load_mod("mods/" .. name)
    end
  end
  registry.emit("mods_loaded", registry)
end

return mods
