-- A room you walk around in: tiles, doors, enemies approaching, and the
-- opening card throw. Touching an enemy starts a battle with every enemy
-- still alive in the room.
local registry = require("src.core.registry")
local screen = require("src.core.screen")
local scenes = require("src.core.scenes")
local util = require("src.core.util")
local ui = require("src.ui.draw")
local input = require("src.core.input")

local P = screen.px
local lg = love.graphics

local Room = {}
Room.__index = Room

local SOLID = { wall = true, rock = true, secret = true, door = true }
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
  run.room_states[def.id] = st
  return st
end

function Room.new(game, id, from_dir)
  local self = setmetatable({}, Room)
  self.game, self.run = game, game.run
  self.def = registry.get("rooms", id)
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
    e.r = self.T * 0.32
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

function Room:blocked(px, py, r)
  for _, c in ipairs({ { -r, -r }, { r, -r }, { -r, r }, { r, r } }) do
    local tile, tx, ty = self:tile_at(px + c[1], py + c[2])
    if SOLID[tile] then
      local d = tile == "door" and self:door_at(tx, ty)
      if not (d and d.target and self.state.cleared) then return true end
    end
  end
  return false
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
  if math.abs(dx) > 0.1 then self.player.face = dx > 0 and 1 or -1 end
  local speed = P(110)
  self:move(self.player, dx * speed * dt, dy * speed * dt)

  -- Holding an arrow key (or the right stick) throws in that direction.
  local tx, ty = input.throw_vector()
  if tx and self.throw_cooldown <= 0 then
    self:throw(self.player.x + tx * 100, self.player.y + ty * 100)
  end

  -- Walking into an open door leaves the room.
  local tile, tx, ty = self:tile_at(self.player.x, self.player.y)
  if tile == "door" then
    local d = self:door_at(tx, ty)
    if d and d.target and self.state.cleared then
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
      if ddx * ddx + ddy * ddy < (e.r + self.player.r) ^ 2 then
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
      if (e.x - p.x) ^ 2 + (e.y - p.y) ^ 2 < e.r ^ 2 then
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

function Room:clear(reward)
  self.state.cleared = true
  registry.emit("room_cleared", self)
  if reward then
    local b = registry.balance
    self.game.show_reward(self.run.rng:random(b.reward_gold[1], b.reward_gold[2]))
  end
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
  if name == "throw" then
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

function Room:draw_tile(tile, x, y, tx, ty)
  local T = self.T
  local c = ui.colors
  if tile == "wall" then
    ui.color({ 0.22, 0.16, 0.29 })
    lg.rectangle("fill", x, y, T, T)
    ui.color({ 0.3, 0.22, 0.38 })
    local h = math.floor(T / 3)
    for r = 0, 2 do
      local off = (r % 2) * math.floor(T / 2)
      lg.rectangle("fill", x + 1, y + r * h + 1, T - 2, h - 2)
      ui.color({ 0.22, 0.16, 0.29 })
      lg.rectangle("fill", x + off, y + r * h, 1, h)
      ui.color({ 0.3, 0.22, 0.38 })
    end
    return
  end
  ui.color((tx + ty) % 2 == 0 and c.floor or c.floor2)
  lg.rectangle("fill", x, y, T, T)
  if tile == "rock" or tile == "secret" then
    ui.color({ 0, 0, 0 }, 0.3)
    lg.ellipse("fill", x + T / 2, y + T * 0.8, T * 0.42, T * 0.15)
    ui.color(tile == "secret" and { 0.55, 0.47, 0.6 } or { 0.5, 0.44, 0.55 })
    lg.rectangle("fill", x + P(3), y + P(5), T - P(6), T - P(9), P(6), P(6))
    ui.color({ 0.66, 0.6, 0.72 })
    lg.rectangle("fill", x + P(7), y + P(8), P(8), P(4), P(2), P(2))
    if tile == "secret" then
      ui.color(c.gold)
      lg.rectangle("fill", x + T / 2, y + P(10), P(2), P(6))
      lg.rectangle("fill", x + T / 2 - P(2), y + P(15), P(2), P(5))
      lg.rectangle("fill", x + T / 2 + P(2), y + P(19), P(2), P(3))
    end
  elseif tile == "door" then
    local d = self:door_at(tx, ty)
    local open = d and d.target and self.state.cleared
    ui.color({ 0.22, 0.16, 0.29 })
    lg.rectangle("fill", x, y, T, T)
    ui.color(open and { 0.08, 0.05, 0.1 } or { 0.45, 0.3, 0.4 })
    lg.rectangle("fill", x + P(4), y + P(4), T - P(8), T - P(8), P(3), P(3))
    if not open then
      ui.color(c.accent)
      for i = 1, 3 do lg.rectangle("fill", x + i * T / 4 - 1, y + P(4), P(2), T - P(8)) end
    end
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

  for _, e in ipairs(self:living()) do
    local bob = math.sin((e.t or 0) * 8) * P(1)
    ui.enemy_token(e.def, e.x, e.y + bob - P(2), e.r, e.flash)
    if e.hp < e.def.hp then
      ui.bar(e.x - e.r, e.y - e.r - P(8), e.r * 2, P(4), e.hp, e.def.hp, "bad")
    end
    if self.game.debug.hitboxes then
      ui.color("good"); lg.circle("line", e.x, e.y, e.r)
    end
  end

  -- Player placeholder: a little figure with pink hair.
  local p = self.player
  local px, py = math.floor(p.x), math.floor(p.y)
  ui.color({ 0, 0, 0 }, 0.3)
  lg.ellipse("fill", px, py + p.r, p.r, p.r * 0.35)
  ui.color("accent2")
  lg.rectangle("fill", px - p.r * 0.7, py - p.r * 0.2, p.r * 1.4, p.r * 1.2, P(2), P(2))
  ui.color({ 1, 0.87, 0.8 })
  lg.rectangle("fill", px - p.r * 0.6, py - p.r * 1.3, p.r * 1.2, p.r * 1.1, P(3), P(3))
  ui.color("accent")
  lg.rectangle("fill", px - p.r * 0.7, py - p.r * 1.45, p.r * 1.4, p.r * 0.5, P(2), P(2))
  lg.rectangle("fill", px - p.r * 0.75 * p.face, py - p.r * 1.3, P(3), p.r * 1.1)
  ui.color("black_suit")
  lg.rectangle("fill", px + p.r * 0.25 * p.face - P(1), py - p.r * 0.85, P(2), P(3))
  if self.game.debug.hitboxes then ui.color("good"); lg.circle("line", p.x, p.y, p.r) end

  for _, q in ipairs(self.projectiles) do
    lg.push()
    lg.translate(q.x, q.y)
    lg.rotate(math.floor(q.spin) * math.pi / 4)
    ui.color("card")
    lg.rectangle("fill", -P(4), -P(6), P(8), P(12), P(1), P(1))
    ui.color("red_suit")
    lg.rectangle("fill", -P(1), -P(2), P(3), P(4))
    lg.pop()
  end
  for _, q in ipairs(self.particles) do
    ui.color(q.color or ui.colors.text, q.life / 0.4)
    lg.rectangle("fill", math.floor(q.x), math.floor(q.y), P(2), P(2))
  end
  lg.pop()
  self:draw_hud()
end

function Room:draw_hud()
  local pl = self.run.player
  local y = self.oy + self.def.h * self.T + P(6)
  local x = self.ox
  ui.bar(x, y, P(110), P(12), pl.hp, pl.max_hp, "bad", ("HP %d/%d"):format(pl.hp, pl.max_hp))
  ui.text(("Gold %d"):format(pl.gold), x + P(118), y + P(1), "med", "gold")
  ui.text(("Deck %d"):format(#self.run.deck), x + P(175), y + P(1), "med", "text")
  local throws = self.state.cleared and "Throws: free" or
    (self.throws > 0 and "Throw ready: hit for the Upper Hand" or "Throw used")
  ui.text(throws, x + P(232), y + P(1), "med", "accent2")
  ui.text(self.def.name, x, y + P(16), "small", "dim", "right", self.def.w * self.T)
  ui.text("WASD move   Arrows throw (Space: at nearest, or click)   I deck   F1 debug menu", x, y + P(16), "small", "dim")
  if self.message and self.message_t > 0 then
    ui.text_mid(self.message, 0, self.oy + P(4), screen.w, P(14), "med", "gold")
  end
  if not self.state.cleared and self.time < self.wake then
    ui.text_mid("!", 0, self.oy + self.def.h * self.T / 2 - P(20), screen.w, P(40), "huge", "accent")
  end
end

return Room
