-- Parser for the plain-text .room format (see docs/Rooms.md).
--
--   name: Rock garden
--   type: normal
--   enemies: loose_card, paper_cut
--   north: other_room_id
--   ---
--   #######D#######
--   #.....E.......#
--   ...
local rooms = {}

rooms.legend = {
  ["#"] = "wall",
  ["."] = "floor",
  ["R"] = "rock",    -- solid rock, blocks movement
  ["X"] = "secret",  -- breakable rock: throw a card at it for a reward
  ["D"] = "door",
  ["E"] = "floor",   -- enemy spawn (on floor)
  ["P"] = "floor",   -- player spawn (on floor)
  ["I"] = "floor",   -- item slot: pedestal in treasure/shop/secret rooms
}

local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

function rooms.parse(text, id)
  assert(type(text) == "string", "room file is empty or unreadable")
  local room = {
    id = id, name = id, type = "normal", meta = {},
    tiles = {}, doors = {}, spawns = {}, enemies = {}, links = {}, slots = {},
  }
  local in_grid = false
  local rows = {}
  for line in (text .. "\n"):gmatch("([^\n]*)\n") do
    line = line:gsub("\r$", "")
    if in_grid then
      if trim(line) ~= "" then table.insert(rows, trim(line)) end
    elseif trim(line) == "---" then
      in_grid = true
    elseif trim(line) ~= "" and not line:match("^%s*%-%-") then
      local key, value = line:match("^%s*([%w_]+)%s*:%s*(.-)%s*$")
      assert(key, "bad header line: " .. line)
      if key == "enemies" then
        for e in value:gmatch("[^,%s]+") do table.insert(room.enemies, e) end
      elseif key == "north" or key == "south" or key == "east" or key == "west" then
        room.links[key] = value
      elseif key == "name" or key == "type" then
        room[key] = value
      else
        room.meta[key] = value
      end
    end
  end
  assert(#rows > 0, "room has no grid (put the map after a '---' line)")

  room.h, room.w = #rows, #rows[1]
  local enemy_i = 0
  for y, row in ipairs(rows) do
    assert(#row == room.w, ("row %d is %d wide, expected %d"):format(y, #row, room.w))
    room.tiles[y] = {}
    for x = 1, room.w do
      local c = row:sub(x, x)
      local tile = rooms.legend[c]
      assert(tile, ("unknown tile '%s' at %d,%d"):format(c, x, y))
      room.tiles[y][x] = tile
      if c == "E" then
        enemy_i = enemy_i + 1
        local list = room.enemies
        table.insert(room.spawns, { x = x, y = y, enemy = #list > 0 and list[(enemy_i - 1) % #list + 1] or nil })
      elseif c == "I" then
        table.insert(room.slots, { x = x, y = y })
      elseif c == "P" then
        room.player_spawn = { x = x, y = y }
      elseif c == "D" then
        local dir = (y == 1 and "north") or (y == room.h and "south")
          or (x == 1 and "west") or (x == room.w and "east")
        assert(dir, ("door at %d,%d is not on the room edge"):format(x, y))
        table.insert(room.doors, { x = x, y = y, dir = dir })
      end
    end
  end
  for _, door in ipairs(room.doors) do door.target = room.links[door.dir] end
  room.player_spawn = room.player_spawn or { x = math.ceil(room.w / 2), y = math.ceil(room.h / 2) }
  return room
end

return rooms
