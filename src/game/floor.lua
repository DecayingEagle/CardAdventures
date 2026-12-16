-- Floor generator: lays out rooms on a grid (like Isaac), then fills each
-- cell with a room template of the right type. Everything comes from the
-- run's seeded RNG, so the same seed gives the same floor.
local registry = require("src.core.registry")
local util = require("src.core.util")

local floor = {}

floor.DIRS = { north = { 0, -1 }, south = { 0, 1 }, east = { 1, 0 }, west = { -1, 0 } }
floor.OPPOSITE = { north = "south", south = "north", east = "west", west = "east" }
local DIR_ORDER = { "north", "east", "south", "west" }

local function key(x, y) return x .. "," .. y end
floor.key = key

-- Lays out cells: { [key] = { x, y, type, dist } } plus an ordered list.
-- opts.size: number of normal rooms; opts.w/h: grid bounds.
function floor.layout(rng, opts)
  opts = opts or {}
  local W, H = opts.w or 4, opts.h or 3 -- cells range -W..W, -H..H
  for _ = 1, 200 do
    local cells, list = {}, {}
    local function add(x, y, t, parent)
      local c = { x = x, y = y, type = t, dist = parent and parent.dist + 1 or 0, key = key(x, y) }
      cells[c.key] = c
      table.insert(list, c)
      return c
    end
    local function neighbours(x, y)
      local n = 0
      for _, d in pairs(floor.DIRS) do if cells[key(x + d[1], y + d[2])] then n = n + 1 end end
      return n
    end
    add(0, 0, "start")
    local target = (opts.size or 10) + 1
    local tries = 0
    while #list < target and tries < 3000 do
      tries = tries + 1
      local from = rng:pick(list)
      local d = floor.DIRS[DIR_ORDER[rng:random(4)]]
      local nx, ny = from.x + d[1], from.y + d[2]
      if not cells[key(nx, ny)] and math.abs(nx) <= W and math.abs(ny) <= H
        and neighbours(nx, ny) == 1 and from.type ~= "boss" then
        add(nx, ny, "normal", from)
      end
    end
    -- Dead ends become the special rooms; the farthest one is the boss.
    local ends = {}
    for _, c in ipairs(list) do
      if c.type == "normal" and neighbours(c.x, c.y) == 1 then table.insert(ends, c) end
    end
    if #list == target and #ends >= 3 then
      table.sort(ends, function(a, b) return a.dist > b.dist or (a.dist == b.dist and a.key < b.key) end)
      ends[1].type = "boss"
      ends[2].type = "treasure"
      ends[3].type = "shop"
      -- Secret room: the empty cell touching the most rooms (not the boss).
      local best, best_n
      for _, c in ipairs(list) do
        for _, d in pairs(floor.DIRS) do
          local nx, ny = c.x + d[1], c.y + d[2]
          if not cells[key(nx, ny)] and math.abs(nx) <= W + 1 and math.abs(ny) <= H + 1 then
            local n, near_boss = 0, false
            for _, d2 in pairs(floor.DIRS) do
              local nb = cells[key(nx + d2[1], ny + d2[2])]
              if nb then n = n + 1; if nb.type == "boss" then near_boss = true end end
            end
            if not near_boss and (not best_n or n > best_n) then best, best_n = { nx, ny }, n end
          end
        end
      end
      if best and best_n >= 2 then add(best[1], best[2], "secret", { dist = 0 }) end
      return { cells = cells, list = list }
    end
  end
  error("could not lay out a floor")
end

-- Picks a template room for a cell: rooms whose `floor:` header matches (or
-- is "any") and whose type matches. Prefers templates not used yet.
local function templates(kind, suit)
  local out = {}
  for _, r in ipairs(registry.list("rooms")) do
    local f = r.meta.floor
    if r.type == kind and f and (f == suit or f == "any") then table.insert(out, r) end
  end
  return out
end
floor.templates = templates

-- Builds the playable floor: room definitions keyed by id, doors linked.
-- opts: suit, depth, size, enemy_pool (list of enemy ids), boss (enemy id).
function floor.generate(rng, opts)
  opts = opts or {}
  local suit = opts.suit or "spades"
  local layout = floor.layout(rng, opts)
  local f = { suit = suit, depth = opts.depth or 1, rooms = {}, cells = layout.cells, visited = {} }
  local used = {}
  local pool = opts.enemy_pool or {}
  local function room_id(c) return ("floor%d:%s"):format(f.depth, c.key) end

  for _, c in ipairs(layout.list) do
    local options = templates(c.type, suit)
    assert(#options > 0, ("no %s room templates for floor '%s'"):format(c.type, suit))
    local fresh = {}
    for _, r in ipairs(options) do if not used[r.id] then table.insert(fresh, r) end end
    local tpl = rng:pick(#fresh > 0 and fresh or options)
    used[tpl.id] = true
    local def = util.deepcopy(tpl)
    def.id, def.template, def.cell = room_id(c), tpl.id, c
    def.name = def.name
    -- Enemies: the template's list, or random picks from the floor's pool.
    if c.type == "boss" then
      for _, s in ipairs(def.spawns) do s.enemy = opts.boss end
    elseif #tpl.enemies == 0 and #pool > 0 then
      for _, s in ipairs(def.spawns) do s.enemy = rng:pick(pool) end
    end
    -- Doors: link to neighbours, wall up the rest.
    local doors = {}
    for _, d in ipairs(def.doors) do
      local v = floor.DIRS[d.dir]
      local nb = layout.cells[key(c.x + v[1], c.y + v[2])]
      if nb then
        d.target = room_id(nb)
        d.kind = (nb.type == "secret" or c.type == "secret") and "secret"
          or (nb.type == "treasure" or c.type == "treasure") and "locked"
          or (nb.type == "boss" or c.type == "boss") and "boss" or nil
        -- From inside the secret room its door is plain; from outside it's a
        -- cracked wall you have to throw a card at.
        if d.kind == "secret" and c.type ~= "secret" then def.tiles[d.y][d.x] = "secret_door" end
        if d.kind == "secret" and c.type == "secret" then d.kind = nil end
        if d.kind == "locked" and c.type == "treasure" then d.kind = nil end
        table.insert(doors, d)
      else
        def.tiles[d.y][d.x] = "wall"
      end
    end
    def.doors = doors
    f.rooms[def.id] = def
    if c.type == "start" then f.start = def.id end
  end
  return f
end

return floor
