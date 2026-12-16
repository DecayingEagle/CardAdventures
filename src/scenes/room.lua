-- A room you walk around in: tiles, doors, enemies approaching, and the
-- opening card throw. Touching an enemy starts a battle with every enemy
-- still alive in the room.
local registry = require("src.core.registry")
local screen = require("src.core.screen")
local scenes = require("src.core.scenes")
local util = require("src.core.util")
local ui = require("src.ui.draw")
local sprites = require("src.ui.sprites")
local input = require("src.core.input")
local items = require("src.game.items")
local hud = require("src.ui.items_hud")

local P = screen.px
local lg = love.graphics

local Room = {}
Room.__index = Room

local SOLID = { wall = true, rock = true, secret = true, door = true, secret_door = true }
local OPPOSITE = { north = "south", south = "north", east = "west", west = "east" }
local DIR_STEP = { north = { 0, 1 }, south = { 0, -1 }, east = { -1, 0 }, west = { 1, 0 } }

-- Room state survives leaving and coming back (cleared, broken secrets).
local function room_state(run, def)
  local st = run.room_states[def.id]
  if st then return st end
  st = { tiles = util.deepcopy(def.tiles), enemies = {}, cleared = false }
  for _, s in ipairs(def.spawns) do
    if s.enemy and registry.enemies[s.enemy] then
      local e = registry.enemies[s.enemy]
      table.insert(st.enemies, { id = e.id, def = e, sx = s.x, sy = s.y, hp = e.hp })
    end
  end
  st.cleared = #st.enemies == 0
  st.pickups = items.stock(run, def.type, def.slots or {}, run.floor and run.floor.suit)
  run.room_states[def.id] = st
  return st
end

function Room.new(game, id, from_dir)
  local self = setmetatable({}, Room)
  self.game, self.run = game, game.run
  self.def = game.room_def(id)
  self.state = room_state(self.run, self.def)
  self.T = P(32)
  self.ox = math.floor((screen.w - self.def.w * self.T) / 2)
  self.oy = P(8)
  self.time, self.wake = 0, 0.8
  self.throws = registry.balance.throws_per_room
  self.projectiles, self.particles = {}, {}
  self.throw_cooldown = 0
  self.message, self.message_t = nil, 0

  -- Spawn the player next to the door they came through.
  local sx, sy = self.def.player_spawn.x, self.def.player_spawn.y
  if from_dir then
    for _, d in ipairs(self.def.doors) do
      if d.dir == OPPOSITE[from_dir] then
        local step = DIR_STEP[d.dir]
        sx, sy = d.x + step[1], d.y + step[2]
      end
    end
  end
  self.player = { x = (sx - 0.5) * self.T, y = (sy - 0.5) * self.T, r = self.T * 0.3, face = 1 }
  for _, e in ipairs(self.state.enemies) do
    e.x, e.y, e.t, e.speed, e.flash = (e.sx - 0.5) * self.T, (e.sy - 0.5) * self.T, 0, e.def.speed, 0
    e.r = self.T * (e.def.boss and 0.45 or 0.32)
  end
  return self
end

function Room:say(msg) self.message, self.message_t = msg, 2.5 end

function Room:tile_at(px, py)
  local tx, ty = math.floor(px / self.T) + 1, math.floor(py / self.T) + 1
  local row = self.state.tiles[ty]
  return row and row[tx] or "wall", tx, ty
end

function Room:door_at(tx, ty)
  for _, d in ipairs(self.def.doors) do
    if d.x == tx and d.y == ty then return d end
  end
end

-- Locked doors are unlocked for both rooms at once, so key them by the pair.
function Room:lock_key(d)
  local a, b = self.def.id, d.target
  if a > b then a, b = b, a end
  return a .. "|" .. b
end

function Room:door_open(d)
  if not (d and d.target and self.state.cleared) then return false end
  if d.kind == "locked" then
    local f = self.run.floor
    return f and f.unlocked[self:lock_key(d)] or false
  end
  return true
end

function Room:blocked(px, py, r)
  for _, c in ipairs({ { -r, -r }, { r, -r }, { -r, r }, { r, r } }) do
    local tile, tx, ty = self:tile_at(px + c[1], py + c[2])
    if SOLID[tile] then
      local d = tile == "door" and self:door_at(tx, ty)
      if not self:door_open(d) then return true end
    end
  end
  return false
end

-- Walking into a locked door with a key opens it.
function Room:try_unlock()
  if not self.state.cleared then return end
  local p, r = self.player, self.player.r + 3
  for _, c in ipairs({ { -r, 0 }, { r, 0 }, { 0, -r }, { 0, r } }) do
    local tile, tx, ty = self:tile_at(p.x + c[1], p.y + c[2])
    local d = tile == "door" and self:door_at(tx, ty)
    if d and d.kind == "locked" and not self:door_open(d) then
      local pl = self.run.player
      if pl.keys > 0 then
        pl.keys = pl.keys - 1
        self.run.floor.unlocked[self:lock_key(d)] = true
        self:burst((tx - 0.5) * self.T, (ty - 0.5) * self.T, ui.colors.gold)
        self:say("Unlocked with a Grave Key")
      elseif (self.message_t or 0) <= 0 then
        self:say("Locked. You need a Grave Key")
      end
      return
    end
  end
end

-- Walking onto a pickup takes it (or buys it, in the shop).
function Room:touch_pickups()
  local p = self.player
  for i = #self.state.pickups, 1, -1 do
    local q = self.state.pickups[i]
    local qx, qy = (q.x - 0.5) * self.T, (q.y - 0.5) * self.T
    local near = (qx - p.x) ^ 2 + (qy - p.y) ^ 2 < (self.T * 0.55) ^ 2
    if near and not q.touching then
      q.touching = true
      local ok, msg, swap, extra = items.take(self.run, q)
      self:say(msg)
      if ok then
        table.remove(self.state.pickups, i)
        self:burst(qx, qy, ui.colors.accent)
        if swap then swap.touching = true; table.insert(self.state.pickups, swap) end
        if extra == "card_pack" then self.game.show_reward(0, nil, { title = "Card pack" }) end
        registry.emit("pickup", self, q)
      end
    elseif not near then
      q.touching = false
    end
  end
end

-- Moves a body with wall collision, one axis at a time.
function Room:move(body, dx, dy)
  if not self:blocked(body.x + dx, body.y, body.r) then body.x = body.x + dx end
  if not self:blocked(body.x, body.y + dy, body.r) then body.y = body.y + dy end
end

function Room:living()
  local out = {}
  for _, e in ipairs(self.state.enemies) do if e.hp > 0 then table.insert(out, e) end end
  return out
end

function Room:update(dt)
  self.time = self.time + dt
  self.throw_cooldown = math.max(0, self.throw_cooldown - dt)
  if self.message_t > 0 then self.message_t = self.message_t - dt end

  -- Player movement.
  local dx, dy = input.move_vector()
  self.player.moving = dx * dx + dy * dy > 0.01
  if math.abs(dx) > 0.1 then self.player.face = dx > 0 and 1 or -1 end
  local speed = P(110)
  self:move(self.player, dx * speed * dt, dy * speed * dt)

  -- Holding an arrow key (or the right stick) throws in that direction.
  local tx, ty = input.throw_vector()
  if tx and self.throw_cooldown <= 0 then
    self:throw(self.player.x + tx * 100, self.player.y + ty * 100)
  end

  self:try_unlock()
  self:touch_pickups()

  -- Walking into an open door leaves the room.
  local tile, tx, ty = self:tile_at(self.player.x, self.player.y)
  if tile == "door" then
    local d = self:door_at(tx, ty)
    if self:door_open(d) then
      self.game.enter_room(d.target, d.dir)
      return
    end
  end

  -- Enemies wake up after a short delay, then move by their pattern.
  local ctx = { player = self.player, move = function(e, mx, my) self:move(e, mx, my) end, room = self }
  for _, e in ipairs(self:living()) do
    e.flash = math.max(0, e.flash - dt)
    if self.time > self.wake then
      e.t = e.t + dt
      local mv = registry.movements[e.def.movement or "chase"] or registry.movements.chase
      mv.update(e, dt, ctx)
      local ddx, ddy = e.x - self.player.x, e.y - self.player.y
      if not e.hidden and ddx * ddx + ddy * ddy < (e.r + self.player.r) ^ 2 then
        self:begin_battle({ ambush = true })
        return
      end
    end
  end

  -- Thrown cards.
  for i = #self.projectiles, 1, -1 do
    local p = self.projectiles[i]
    p.x, p.y, p.spin = p.x + p.vx * dt, p.y + p.vy * dt, p.spin + dt * 20
    local hit = false
    for _, e in ipairs(self:living()) do
      if not e.hidden and (e.x - p.x) ^ 2 + (e.y - p.y) ^ 2 < e.r ^ 2 then
        e.hp = math.max(0, e.hp - self.run.player.throw_damage)
        e.flash = 0.25
        self:burst(e.x, e.y, e.def.color)
        self:say(("Card hits %s for %d"):format(e.def.name, self.run.player.throw_damage))
        if not self.state.cleared then self.upper_hand = true end
        hit = true
        break
      end
    end
    if not hit then
      local t, tx2, ty2 = self:tile_at(p.x, p.y)
      if SOLID[t] then
        if t == "secret" then self:break_secret(tx2, ty2) end
        if t == "secret_door" then self:open_secret_door(tx2, ty2) end
        self:burst(p.x, p.y, ui.colors.card)
        hit = true
      end
    end
    if hit then table.remove(self.projectiles, i) end
  end
  if not self.state.cleared and #self:living() == 0 then
    self:clear(true)
  elseif self.upper_hand then
    -- A hit with the opening throw starts the fight on your terms.
    self.upper_hand = false
    self:begin_battle({ upper_hand = true })
    return
  end

  for i = #self.particles, 1, -1 do
    local q = self.particles[i]
    q.life = q.life - dt
    q.x, q.y = q.x + q.vx * dt, q.y + q.vy * dt
    if q.life <= 0 then table.remove(self.particles, i) end
  end
end

function Room:burst(x, y, color)
  for _ = 1, 10 do
    local a, s = math.random() * math.pi * 2, P(30) + math.random() * P(60)
    table.insert(self.particles, { x = x, y = y, vx = math.cos(a) * s, vy = math.sin(a) * s, life = 0.4, color = color })
  end
end

function Room:break_secret(tx, ty)
  self.state.tiles[ty][tx] = "floor"
  local b = registry.balance
  if math.random() < 0.5 then
    local g = math.random(b.secret_gold[1], b.secret_gold[2])
    self.run.player.gold = self.run.player.gold + g
    self:say("Secret! +" .. g .. " gold")
  else
    self.run:heal(b.secret_heal)
    self:say("Secret! Healed " .. b.secret_heal)
  end
  registry.emit("secret_found", self, tx, ty)
end

-- A cracked wall hides the secret room: a thrown card knocks it open.
function Room:open_secret_door(tx, ty)
  self.state.tiles[ty][tx] = "door"
  local d = self:door_at(tx, ty)
  if d and self.run.floor then self.run.floor.found[d.target] = true end
  self:burst((tx - 0.5) * self.T, (ty - 0.5) * self.T, ui.colors.gold)
  self:say("The wall crumbles: a secret room!")
  registry.emit("secret_room_found", self, d)
end

-- Before a room is cleared you get one opening throw: a hit starts the
-- fight with the Upper Hand. After clearing, throws are free (for secrets).
function Room:throw(tx, ty)
  if self.throw_cooldown > 0 then return end
  if not self.state.cleared then
    if self.throws <= 0 then
      self.throw_cooldown = 0.5
      self:say("Throw used - walk into an enemy to fight")
      return
    end
    self.throws = self.throws - 1
  elseif self.throw_cooldown > 0 then
    return
  end
  self.throw_cooldown = 0.35
  local dx, dy = tx - self.player.x, ty - self.player.y
  local len = math.sqrt(dx * dx + dy * dy)
  if len < 1 then return end
  local s = P(320)
  table.insert(self.projectiles, { x = self.player.x, y = self.player.y, vx = dx / len * s, vy = dy / len * s, spin = 0 })
end

-- The floor tile closest to tx, ty (for dropping things).
function Room:free_tile_near(tx, ty)
  for r = 0, 6 do
    for dy = -r, r do
      for dx = -r, r do
        local row = self.state.tiles[ty + dy]
        if row and row[tx + dx] == "floor" then return tx + dx, ty + dy end
      end
    end
  end
  return tx, ty
end

function Room:clear(reward)
  self.state.cleared = true
  registry.emit("room_cleared", self)
  if not reward then return end
  local b = registry.balance
  items.room_cleared(self.run)
  if self.def.type == "boss" then
    self.game.show_reward(b.boss_gold or 30, function() self.game.floor_cleared() end)
    return
  end
  -- Sometimes a Grave Key falls out of the last enemy.
  if self.run.floor and self.run.rng:random() < (b.room_key_chance or 0) then
    local cx, cy = self:free_tile_near(math.ceil(self.def.w / 2), math.ceil(self.def.h / 2))
    table.insert(self.state.pickups, { kind = "key", x = cx, y = cy, touching = true })
  end
  self.game.show_reward(self.run.rng:random(b.reward_gold[1], b.reward_gold[2]))
end

function Room:begin_battle(opts)
  self.projectiles = {}
  local foes = {}
  for _, e in ipairs(self:living()) do table.insert(foes, { id = e.id, hp = e.hp, room_enemy = e }) end
  opts = opts or {}
  opts.boss = self.def.type == "boss"
  self.game.start_battle(foes, opts, function(result, battle)
    if result == "won" then
      for _, e in ipairs(self.state.enemies) do e.hp = 0 end
      self:clear(true)
    elseif result == "lost" then
      self.game.game_over()
    else
      -- Fled via debug: copy hp back and push the player away.
      for i, f in ipairs(foes) do f.room_enemy.hp = battle.enemies[i].hp end
      self.time = 0
    end
  end)
end

function Room:mousepressed(x, y, button)
  if button == 1 then
    local mx, my = screen.to_virtual(x, y)
    self:throw(mx - self.ox, my - self.oy)
  end
end

function Room:action(name)
  if name == "use_active" or name == "use_consumable" then
    local ok, msg
    if name == "use_active" then ok, msg = items.use_active(self.run, "room", self)
    else ok, msg = items.use_consumable(self.run, 1, "room", self) end
    self:say(ok and ("Used " .. msg) or msg)
  elseif name == "throw" then
    -- Throw at the nearest enemy, or straight ahead.
    local best, bd
    for _, e in ipairs(self:living()) do
      local d = (e.x - self.player.x) ^ 2 + (e.y - self.player.y) ^ 2
      if not bd or d < bd then best, bd = e, d end
    end
    if best then self:throw(best.x, best.y)
    else self:throw(self.player.x + self.player.face * 100, self.player.y) end
  end
end

-- Drawing ------------------------------------------------------------------

local TILES = "assets/sprites/tiles/"
local DOOR_ROT = { north = 0, east = math.pi / 2, south = math.pi, west = -math.pi / 2 }
local DOOR_SHEET = { locked = "door_locked.png", boss = "door_boss.png" }

-- Stable per-tile pseudo-random number, so variants don't flicker.
local function tile_hash(tx, ty)
  return (tx * 73856093 + ty * 19349663) % 1000
end

function Room:draw_tile(tile, x, y, tx, ty)
  local T = self.T
  lg.setColor(1, 1, 1, 1)
  if tile == "wall" or tile == "secret_door" and not self:door_at(tx, ty) then
    sprites.draw(TILES .. "wall.png", 1, x, y)
    return
  end
  local h = tile_hash(tx, ty)
  local variant = h < 60 and 3 or h < 120 and 4 or (h % 2) + 1
  sprites.draw(TILES .. "floor.png", variant, x, y)
  -- Soft shadow under walls gives the room some depth.
  local up = self.state.tiles[ty - 1] and self.state.tiles[ty - 1][tx]
  local left = self.state.tiles[ty][tx - 1]
  ui.color({ 0, 0, 0 }, 0.28)
  local WALLISH = { wall = true, door = true, secret_door = true }
  if WALLISH[up] then lg.rectangle("fill", x, y, T, 5) end
  if WALLISH[left] then lg.rectangle("fill", x, y, 3, T) end
  lg.setColor(1, 1, 1, 1)
  if tile == "rock" then
    sprites.draw(TILES .. "rock.png", h % 3 + 1, x, y)
  elseif tile == "secret" then
    sprites.draw(TILES .. "secret.png", h % 2 + 1, x, y)
  elseif tile == "door" then
    local d = self:door_at(tx, ty)
    local open = self:door_open(d)
    local sheet = d and DOOR_SHEET[d.kind] or "door.png"
    sprites.draw(TILES .. sheet, open and 2 or 1, x, y, { r = d and DOOR_ROT[d.dir] or 0 })
  elseif tile == "secret_door" then
    local d = self:door_at(tx, ty)
    sprites.draw(TILES .. "cracked_wall.png", 1, x, y, { r = d and DOOR_ROT[d.dir] or 0 })
  end
end

function Room:draw()
  local T = self.T
  ui.color("bg")
  lg.rectangle("fill", 0, 0, screen.w, screen.h)
  lg.push()
  lg.translate(self.ox, self.oy)
  for ty, row in ipairs(self.state.tiles) do
    for tx, tile in ipairs(row) do
      self:draw_tile(tile, (tx - 1) * T, (ty - 1) * T, tx, ty)
    end
  end

  self:draw_pickups()
  for _, e in ipairs(self:living()) do
    ui.color({ 0, 0, 0 }, 0.3)
    lg.ellipse("fill", math.floor(e.x), math.floor(e.y + e.r - 1), e.r * 0.9, 3)
    -- Movements can swap the look (e.look = { sprite = ... }), e.g. while burrowed.
    ui.enemy(e.look or e.def, e.x, e.y + e.r + 1, 1, e.t * (e.anim_speed or 1), e.flash)
    if e.hp < e.def.hp then
      ui.bar(e.x - e.r, e.y - e.r - 18, e.r * 2, 3, e.hp, e.def.hp, "bad")
    end
    if self.game.debug.hitboxes then
      ui.color("good"); lg.circle("line", e.x, e.y, e.r)
    end
  end

  -- Player: idle and walk animations, mirrored when facing left.
  local p = self.player
  ui.color({ 0, 0, 0 }, 0.3)
  lg.ellipse("fill", math.floor(p.x), math.floor(p.y + p.r - 1), p.r * 0.9, 3)
  lg.setColor(1, 1, 1, 1)
  local frame = p.moving and (math.floor(self.time * 8) % 4 + 5) or (math.floor(self.time * 3) % 4 + 1)
  sprites.draw("assets/sprites/player.png", frame, p.x - 12, p.y + p.r - 22, { flip = p.face < 0 })
  if self.game.debug.hitboxes then ui.color("good"); lg.circle("line", p.x, p.y, p.r) end

  lg.setColor(1, 1, 1, 1)
  for _, q in ipairs(self.projectiles) do
    sprites.draw("assets/sprites/cards/thrown.png", math.floor(q.spin) % 4 + 1, q.x - 6, q.y - 7)
  end
  for _, q in ipairs(self.particles) do
    ui.color(q.color or ui.colors.text, q.life / 0.4)
    lg.rectangle("fill", math.floor(q.x), math.floor(q.y), P(2), P(2))
  end
  lg.pop()
  self:draw_hud()
end

function Room:draw_pickups()
  local T, p = self.T, self.player
  for _, q in ipairs(self.state.pickups) do
    local x, y = (q.x - 1) * T, (q.y - 1) * T
    lg.setColor(1, 1, 1, 1)
    if q.kind == "item" then sprites.draw("assets/sprites/items/pedestal.png", 1, x, y) end
    local bob = math.floor(math.sin(self.time * 3 + q.x) * 2 + 0.5)
    local iy = q.kind == "item" and y - 2 + bob or y + 8 + bob
    ui.color({ 0, 0, 0 }, 0.3)
    if q.kind ~= "item" then lg.ellipse("fill", x + 16, y + 26, 7, 2) end
    hud.icon(hud.icon_path(q), x + 8, iy, 1)
    if q.price then
      ui.text(q.price .. "g", x, y + T - 2, "small", self.run.player.gold >= q.price and "gold" or "bad", "center", T)
    end
  end
end

-- Name, description and price of the pickup you're standing near.
function Room:draw_pickup_info()
  local T, p = self.T, self.player
  for _, q in ipairs(self.state.pickups) do
    local qx, qy = (q.x - 0.5) * T, (q.y - 0.5) * T
    if (qx - p.x) ^ 2 + (qy - p.y) ^ 2 < (T * 1.6) ^ 2 then
      local lines = items.describe(q)
      if q.price then table.insert(lines, ("%d gold, walk over it to buy"):format(q.price)) end
      ui.tooltip(lines, self.ox + qx - P(60), self.oy + qy - T * 0.6)
      return
    end
  end
end

-- Minimap: visited rooms, the doors you've seen from them, and the secret
-- room only once you've found it.
local MAP_COLORS = { boss = "bad", treasure = "gold", shop = "good", secret = "accent2" }
function Room:draw_minimap()
  local f = self.run.floor
  if not (f and f.rooms[self.def.id]) then return end
  local known = {}
  for id in pairs(f.visited) do
    local c = f.rooms[id].cell
    known[c.key] = "visited"
    for _, d in ipairs(f.rooms[id].doors) do
      local nb = f.rooms[d.target]
      local hidden = nb.cell.type == "secret" and not f.found[d.target] and not f.visited[d.target]
      if not hidden and not known[nb.cell.key] then known[nb.cell.key] = "seen" end
    end
  end
  local minx, maxx, miny, maxy
  for k in pairs(known) do
    local c = f.cells[k]
    minx, maxx = math.min(minx or c.x, c.x), math.max(maxx or c.x, c.x)
    miny, maxy = math.min(miny or c.y, c.y), math.max(maxy or c.y, c.y)
  end
  local CW, CH, GAP = 8, 6, 2
  local area_x, area_w = self.ox + self.def.w * self.T + 4, screen.w - (self.ox + self.def.w * self.T) - 8
  local w = (maxx - minx + 1) * (CW + GAP) - GAP
  local x0 = math.floor(area_x + (area_w - w) / 2)
  local y0 = self.oy + 14
  ui.text("Map", area_x, self.oy, "small", "dim", "center", area_w)
  local here = self.def.cell.key
  for k, state in pairs(known) do
    local c = f.cells[k]
    local x, y = x0 + (c.x - minx) * (CW + GAP), y0 + (c.y - miny) * (CH + GAP)
    local col = MAP_COLORS[c.type]
    if state == "visited" then
      ui.color(k == here and "accent" or "panel_hi")
      lg.rectangle("fill", x, y, CW, CH)
    end
    ui.color(col or "trim_dim", state == "visited" and 1 or 0.7)
    lg.rectangle("line", x + 0.5, y + 0.5, CW - 1, CH - 1)
    if col then ui.color(col); lg.rectangle("fill", x + 3, y + 2, 2, 2) end
  end
  ui.text(("Floor %d"):format(self.run.depth or 1), area_x, y0 + (maxy - miny + 1) * (CH + GAP) + 2, "small", "dim", "center", area_w)
end

function Room:draw_hud()
  self.item_areas = hud.bar(self.run, 8, self.oy + 2, 3)
  self:draw_minimap()
  local pl = self.run.player
  local y = self.oy + self.def.h * self.T + P(6)
  local x = self.ox
  ui.bar(x, y, P(110), P(12), pl.hp, pl.max_hp, "bad", ("HP %d/%d"):format(pl.hp, pl.max_hp))
  ui.text(("Gold %d"):format(pl.gold), x + P(118), y + P(1), "med", "gold")
  ui.text(("Deck %d"):format(#self.run.deck), x + P(160), y + P(1), "med", "text")
  ui.text(("Keys %d"):format(pl.keys), x + P(205), y + P(1), "med", pl.keys > 0 and "gold" or "dim")
  local throws = self.state.cleared and "Throws: free" or
    (self.throws > 0 and "Throw ready: hit for the Upper Hand" or "Throw used")
  ui.text(throws, x + P(250), y + P(1), "med", "accent2")
  ui.text(self.def.name, x, y + P(14), "name", "trim", "right", self.def.w * self.T)
  ui.text("WASD move   Arrows throw   Q active   E omen   I deck   F1 debug", x, y + P(16), "small", "dim")
  if self.message and self.message_t > 0 then
    ui.text_mid(self.message, 0, self.oy + P(4), screen.w, P(14), "med", "gold")
  end
  self:draw_pickup_info()
  hud.tooltip(self.item_areas)
  if not self.state.cleared and self.time < self.wake then
    ui.text_mid("!", 0, self.oy + self.def.h * self.T / 2 - P(20), screen.w, P(40), "huge", "accent")
  end
end

return Room
