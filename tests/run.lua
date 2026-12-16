-- Tiny test runner: `love . --test`. Returns a function that runs every
-- test and returns true when all pass.
local registry = require("src.core.registry")
local cards = require("src.game.cards")
local hands = require("src.game.hands")
local rooms = require("src.game.rooms")
local Run = require("src.game.run")
local Battle = require("src.game.battle")

local tests = {}
local function test(name, fn) table.insert(tests, { name = name, fn = fn }) end
local function eq(a, b, msg)
  if a ~= b then error(("%s: expected %s, got %s"):format(msg or "value", tostring(b), tostring(a)), 2) end
end

-- "AS KH 10D" style shorthand.
local SUIT = { S = "spades", H = "hearts", D = "diamonds", C = "clubs" }
local RANK = { J = 11, Q = 12, K = 13, A = 14 }
local function hand(str)
  local out = {}
  for tok in str:gmatch("%S+") do
    local r, s = tok:sub(1, -2), tok:sub(-1)
    table.insert(out, cards.new(RANK[r] or tonumber(r), SUIT[s]))
  end
  return out
end
local function best(str) return (hands.evaluate(hand(str))).id end

test("poker hands are detected", function()
  eq(best("AS"), "high_card")
  eq(best("5S 5H"), "pair")
  eq(best("5S 5H 9C 9D"), "two_pair")
  eq(best("5S 5H 5C"), "three_kind")
  eq(best("2S 3H 4C 5D 6S"), "straight")
  eq(best("AS 2H 3C 4D 5S"), "straight")
  eq(best("2H 7H 9H JH KH"), "flush")
  eq(best("5S 5H 5C 9D 9S"), "full_house")
  eq(best("5S 5H 5C 5D"), "four_kind")
  eq(best("5S 6S 7S 8S 9S"), "straight_flush")
  eq(best("10H JH QH KH AH"), "royal_flush")
  eq(best("7S 7H 7C 7D 7S"), "x_kind")
  eq(best("JS QH KC AD 2S"), "high_card", "no wrap-around straight")
end)

test("only the matching cards score", function()
  local def, scoring = hands.evaluate(hand("9S 9H 2C"))
  eq(def.id, "pair")
  eq(#scoring, 2)
end)

test("damage = base x mult, editions change it", function()
  local run = Run.new(1)
  local b = Battle.new(run, { { id = "loose_card" } })
  local list = hand("10S 10H")
  local ctx = b:score(list)
  eq(ctx.base, 20); eq(ctx.mult, registry.balance.hand_mults.pair); eq(ctx.damage, 30)
  list[1].edition = "holographic"
  eq(b:score(list).mult, registry.balance.hand_mults.pair + 1, "holographic mult")
  list[1].edition = "mirrored"
  eq(b:score(list).base, 30, "mirrored base")
  list[1].edition = "sour"
  eq(b:score(list).poison, 2, "sour poison")
end)

test("playing a hand damages the target and enemies act", function()
  local run = Run.new(7)
  local b = Battle.new(run, { { id = "loose_card" } })
  b:toggle(b.hand[1])
  local before_hp = run.player.hp
  b:play()
  eq(b.enemies[1].hp < b.enemies[1].max_hp, true, "enemy took damage")
  eq(run.player.hp, before_hp - 6, "loose card hits for 6")
  eq(#b.hand, run.player.hand_size, "hand refilled")
end)

test("discards are limited", function()
  local run = Run.new(3)
  local b = Battle.new(run, { { id = "loose_card" } })
  for _ = 1, run.player.discards + 2 do b:toggle(b.hand[1]); b:discard() end
  eq(b.discards_left, 0)
end)

test("one shot cards leave the deck", function()
  local run = Run.new(5)
  local b = Battle.new(run, { { id = "card_shark" } })
  b.hand[1].edition = "one_shot"
  local n = #run.deck
  b:toggle(b.hand[1]); b:play()
  eq(#run.deck, n - 1)
end)

test("room files parse", function()
  local r = rooms.parse("name: T\nnorth: other\nenemies: a, b\n---\n###D###\n#.E.E.#\n#..P..#\n#######\n", "t")
  eq(r.w, 7); eq(r.h, 4)
  eq(#r.doors, 1); eq(r.doors[1].dir, "north"); eq(r.doors[1].target, "other")
  eq(#r.spawns, 2); eq(r.spawns[2].enemy, "b")
  eq(r.player_spawn.x, 4)
  eq(pcall(rooms.parse, "---\n##\n#\n", "bad"), false, "uneven rows rejected")
end)

test("base content and debug rooms are registered", function()
  for _, id in ipairs({ "debug_hub", "debug_single", "debug_group", "debug_secrets", "debug_movement" }) do
    assert(registry.rooms[id], "missing room " .. id)
  end
  for _, room in ipairs(registry.list("rooms")) do
    for _, d in ipairs(room.doors) do
      if d.target then assert(registry.rooms[d.target], room.id .. " links to missing room " .. d.target) end
    end
    for _, s in ipairs(room.spawns) do
      if s.enemy then assert(registry.enemies[s.enemy], room.id .. " spawns unknown enemy " .. s.enemy) end
    end
  end
end)

test("example mod loads", function()
  assert(registry.editions.gilded, "gilded edition")
  assert(registry.enemies.lucky_chip, "lucky chip enemy")
  assert(registry.rooms.example_chips, "example room")
end)

test("smoke: enemy reaches player, battle, win, reward, back in room", function()
  local scenes = require("src.core.scenes")
  local game = require("src.game.game")
  game.new_run(42, "debug_single")
  local function run_frames(n) for _ = 1, n do scenes.update(1 / 60) end end
  run_frames(60 * 8)
  local top = scenes.top()
  assert(top.battle, "battle should start when the enemy touches the player")
  top:action("debug_win")
  run_frames(90)
  top = scenes.top()
  assert(top.choices, "reward screen should open after winning")
  top:action("select_1")
  top = scenes.top()
  assert(top.state and top.state.cleared, "room should be cleared")
  eq(#game.run.deck, 53, "picked card added to deck")
  game.new_run()
end)

test("screen fills odd window sizes and follows resizes", function()
  local screen = require("src.core.screen")
  screen.resize(1280, 720); eq(screen.scale, 2)
  screen.resize(1279, 719); assert(screen.scale > 1.9, "1279x719 should not drop to 1x")
  screen.resize(2560, 1440); eq(screen.scale, 4)
  screen.resize(1920, 1080); eq(screen.scale, 3)
  screen.resize(2556, 1392); assert(screen.scale > 3.8, "tiled 1440p window should fill, got " .. screen.scale)
  eq(screen.ox, math.floor((2556 - 640 * screen.scale) / 2))
  -- A size change without a resize event is picked up on the next frame.
  love.window.setMode(1000, 600, { resizable = true })
  screen.check_size()
  eq(screen.win_w, love.graphics.getWidth())
  love.window.setMode(1280, 720, { resizable = true })
  screen.check_size()
end)

test("battle screen draws right after cards are drawn (no update in between)", function()
  local scenes = require("src.core.scenes")
  local game = require("src.game.game")
  game.new_run(9, "debug_single")
  game.start_battle({ { id = "card_shark" } }, {})
  local top = scenes.top()
  scenes.draw()                                  -- very first frame, before any update
  top:action("select_1"); top:action("confirm") -- play: refills the hand
  scenes.draw()                                  -- draw before any update
  game.new_run()
end)

test("upper hand gives extra cards; ambush lets enemies act first", function()
  local run = Run.new(21)
  local b = Battle.new(run, { { id = "loose_card" } }, { upper_hand = true })
  eq(#b.hand, run.player.hand_size + registry.balance.upper_hand_cards, "upper hand size")
  eq(b.turn, 1)
  local run2 = Run.new(21)
  local hp = run2.player.hp
  local b2 = Battle.new(run2, { { id = "loose_card" } }, { ambush = true })
  eq(run2.player.hp, hp - 6, "ambush: loose card already hit")
  eq(b2.turn, 1); eq(#b2.hand, run2.player.hand_size)
end)

test("a hit with the opening throw starts the battle with the upper hand", function()
  local scenes = require("src.core.scenes")
  local game = require("src.game.game")
  game.new_run(5, "debug_single")
  local room = scenes.top()
  local e = room:living()[1]
  room:throw(e.x, e.y)
  for _ = 1, 60 do scenes.update(1 / 60); if scenes.top() ~= room then break end end
  local top = scenes.top()
  assert(top.battle, "battle should start")
  eq(top.battle.opening, "upper_hand")
  eq(top.battle.enemies[1].hp, e.def.hp - game.run.player.throw_damage, "throw damage carried over")
  game.new_run()
end)

test("draw pile reshuffles used cards when it runs out", function()
  local run = Run.new(31)
  local b = Battle.new(run, { { id = "card_shark" } })
  b.enemies[1].hp = 100000
  for _ = 1, 12 do
    for i = 1, 5 do b:toggle(b.hand[i]) end
    b:play()
    run.player.hp = run.player.max_hp
  end
  assert((b.reshuffles or 0) >= 1, "should have reshuffled")
  eq(#b.hand + #b.draw_pile + #b.discard_pile, #run.deck, "no cards lost")
end)

test("deck viewer opens in and out of battle", function()
  local View = require("src.scenes.deck_view")
  local run = Run.new(2)
  local v = View.new(run)
  eq(#v.slots, 52)
  local b = Battle.new(run, { { id = "loose_card" } })
  b:toggle(b.hand[1]); b:play()
  v = View.new(run, b)
  local n = { hand = 0, draw = 0, used = 0 }
  for _, w in pairs(v.where) do n[w] = n[w] + 1 end
  eq(n.hand, run.player.hand_size); eq(n.used, 1); eq(n.draw, 52 - run.player.hand_size - 1)
  v:draw()
end)

test("hand sorts by rank or by suit", function()
  local run = Run.new(4)
  local b = Battle.new(run, { { id = "loose_card" } })
  b:set_sort("suit")
  for i = 2, #b.hand do
    local a, c = b.hand[i - 1], b.hand[i]
    assert(a.suit < c.suit or (a.suit == c.suit and a.rank >= c.rank), "suit order")
  end
  eq(run.sort_mode, "suit", "choice is remembered for the run")
  b:set_sort("rank")
  for i = 2, #b.hand do assert(b.hand[i - 1].rank >= b.hand[i].rank, "rank order") end
end)

-- ♠ Graveyard Shift enemies ----------------------------------------------------
local function play_cards(b, list, target)
  for _, c in ipairs(list) do table.insert(b.hand, c); b.selected[c.uid] = true end
  b.target = target or 1
  b:play()
end

test("shovelhead buries your best card and gives it back when it dies", function()
  local run = Run.new(31)
  local b = Battle.new(run, { { id = "shovelhead" } })
  local e = b.enemies[1]
  local buried = e.data.buried
  assert(buried, "a card was buried")
  for _, c in ipairs(b.hand) do assert(c ~= buried, "buried card left the hand"); assert(c.rank <= buried.rank) end
  e.hp = 1
  local n = #b.hand
  play_cards(b, hand("2C"))
  eq(b.state, "won")
  local back = false
  for _, c in ipairs(b.hand) do if c == buried then back = true end end
  assert(back, "buried card is back in hand")
end)

test("tombstone effigy echoes part of your last hand", function()
  local run = Run.new(32)
  local b = Battle.new(run, { { id = "tombstone_effigy" } })
  local e = b.enemies[1]
  e.move_i = 2; b:plan_intent(e) -- next move: Echo
  e.hp = 999
  local hp = run.player.hp
  play_cards(b, hand("10S 10H"))     -- pair: 20 x mult
  local dmg = b.last_score.damage
  eq(run.player.hp, hp - math.max(3, math.floor(dmg * 0.4)), "echo = 40% of the last hand")
end)

test("doomsday clock counts down on turns and discards, then strikes", function()
  local run = Run.new(33)
  local b = Battle.new(run, { { id = "doomsday_clock" } })
  local e = b.enemies[1]
  eq(e.data.count, 6, "starts at 6")
  for i = 1, 3 do b.selected[b.hand[i].uid] = true end
  b:discard()
  eq(e.data.count, 3, "three discarded cards")
  for i = 1, 3 do b.selected[b.hand[i].uid] = true end
  b:discard()
  eq(e.data.count, 0); eq(e.intent.name, "Midnight")
  e.hp = 999
  local hp = run.player.hp
  play_cards(b, hand("2C"))
  eq(run.player.hp, hp - 24, "midnight hits for 24")
  eq(e.intent.name, nil, "back to ticking")
end)

test("tomb grub splits after a weak killing blow, not a strong one", function()
  local run = Run.new(34)
  local b = Battle.new(run, { { id = "tomb_grub" } })
  b.enemies[1].hp = 2
  play_cards(b, hand("2C"))
  eq(#b:living(), 2, "split into two grublets")
  eq(b:living()[1].hp, 14); eq(b.state, "player")
  local b2 = Battle.new(Run.new(35), { { id = "tomb_grub" } })
  play_cards(b2, hand("AS AH AD AC"))
  eq(b2.state, "won", "a big hand kills it outright")
end)

test("coffin ace gets block from spades in your hand", function()
  local run = Run.new(36)
  local b = Battle.new(run, { { id = "coffin_ace" } })
  local spades = 0
  for _, c in ipairs(b.hand) do if c.suit == "spades" then spades = spades + 1 end end
  eq(b.enemies[1].block, 4 * spades)
end)

test("lost soul takes half damage while faded", function()
  local run = Run.new(37)
  local b = Battle.new(run, { { id = "lost_soul" } })
  local e = b.enemies[1]
  e.data.faded = true; e.hp = 999
  local ctx = b:score(hand("10S 10H"))
  play_cards(b, hand("10S 10H"))
  eq(999 - e.hp, math.floor(ctx.damage / 2))
end)

-- Floor 1 -------------------------------------------------------------------

local function floor_run(seed)
  local scenes = require("src.core.scenes")
  local game = require("src.game.game")
  game.new_run(seed)
  return game, scenes
end

local function room_of_type(f, t)
  for id, r in pairs(f.rooms) do if r.cell.type == t then return id, r end end
end

test("floor generator: same seed, same floor; boss farthest; doors link both ways", function()
  local floor = require("src.game.floor")
  local RNG = require("src.core.rng")
  for seed = 1, 25 do
    local a = floor.generate(RNG.new(seed), { suit = "spades", size = 10, enemy_pool = { "lost_soul" }, boss = "jack_of_spades" })
    local b = floor.generate(RNG.new(seed), { suit = "spades", size = 10, enemy_pool = { "lost_soul" }, boss = "jack_of_spades" })
    local n, types, boss_dist, max_dist = 0, {}, nil, 0
    for id, r in pairs(a.rooms) do
      n = n + 1
      eq(b.rooms[id] and b.rooms[id].template, r.template, "same template for " .. id)
      types[r.cell.type] = (types[r.cell.type] or 0) + 1
      if r.cell.type == "boss" then boss_dist = r.cell.dist end
      if r.cell.type ~= "secret" then max_dist = math.max(max_dist, r.cell.dist) end
      for _, d in ipairs(r.doors) do
        local other = a.rooms[d.target]
        assert(other, id .. " links to a missing room")
        local back = false
        for _, d2 in ipairs(other.doors) do if d2.target == id then back = true end end
        assert(back, id .. " -> " .. d.target .. " has no door back")
      end
      if r.cell.type == "boss" then eq(r.spawns[1].enemy, "jack_of_spades", "boss spawn") end
    end
    eq(types.start, 1); eq(types.boss, 1); eq(types.treasure, 1); eq(types.shop, 1)
    eq(boss_dist, max_dist, "boss is the farthest room (seed " .. seed .. ")")
  end
end)

test("a new run deals you into floor 1's start room", function()
  local game, scenes = floor_run(77)
  local top = scenes.top()
  eq(top.def.type, "start")
  assert(game.run.floor.visited[top.def.id], "start room visited")
  assert(top.state.cleared, "start room has no enemies")
  for _, e in ipairs(registry.list("enemies")) do
    if e.floor == "spades" and not e.boss then assert(e.speed, e.id) end
  end
  scenes.draw() -- HUD, minimap and item bar draw without errors
end)

test("treasure door needs a key; one key opens it from both sides", function()
  local game, scenes = floor_run(78)
  local f = game.run.floor
  local tid = room_of_type(f, "treasure")
  local outside, door
  for id, r in pairs(f.rooms) do
    for _, d in ipairs(r.doors) do if d.target == tid then outside, door = id, d end end
  end
  assert(door and door.kind == "locked", "door into the treasure room is locked")
  game.enter_room(outside)
  local room = scenes.top()
  room.state.cleared = true
  assert(not room:door_open(door), "closed without a key")
  game.run.player.keys = 0
  room.player.x, room.player.y = (door.x - 0.5) * room.T, (door.y - 0.5) * room.T
  local step = ({ north = { 0, 1 }, south = { 0, -1 }, east = { -1, 0 }, west = { 1, 0 } })[door.dir]
  -- Pressed up against the door, as if walking into it.
  local gap = room.T / 2 + room.player.r + 1
  room.player.x, room.player.y = room.player.x + step[1] * gap, room.player.y + step[2] * gap
  room:try_unlock()
  assert(not room:door_open(door), "still locked with no key")
  game.run.player.keys = 1
  room:try_unlock()
  eq(game.run.player.keys, 0, "key used")
  assert(room:door_open(door), "unlocked")
  game.enter_room(tid, door.dir)
  local inside = scenes.top()
  eq(#inside.state.pickups, 1, "one item on the pedestal")
  game.new_run()
end)

test("secret room: hidden on the map until a throw cracks the wall", function()
  for seed = 80, 120 do
    local game, scenes = floor_run(seed)
    local f = game.run.floor
    local sid = room_of_type(f, "secret")
    if sid then
      local outside, door
      for id, r in pairs(f.rooms) do
        for _, d in ipairs(r.doors) do if d.target == sid then outside, door = id, d end end
      end
      game.enter_room(outside)
      local room = scenes.top()
      eq(room.state.tiles[door.y][door.x], "secret_door")
      room.state.cleared = true
      room:open_secret_door(door.x, door.y)
      eq(room.state.tiles[door.y][door.x], "door")
      assert(f.found[sid], "found")
      assert(room:door_open(door), "walk-through after cracking it")
      scenes.draw()
      game.new_run()
      return
    end
  end
  error("no secret room in 40 seeds")
end)

test("items: shop prices, active swap, omens, charge on room clear", function()
  local items = require("src.game.items")
  local run = Run.new(90)
  local shop = items.stock(run, "shop", { { x = 1, y = 1 }, { x = 2, y = 1 }, { x = 3, y = 1 }, { x = 4, y = 1 }, { x = 5, y = 1 }, { x = 6, y = 1 } }, "spades")
  eq(#shop, 6, "six things for sale")
  run.player.gold = 0
  eq(items.take(run, shop[4]), false, "can't afford a key")
  run.player.gold = 100
  local keys = run.player.keys
  assert(items.take(run, shop[4])); eq(run.player.keys, keys + 1)
  eq(run.player.gold, 100 - registry.balance.shop_prices.key)
  -- Holding one active and picking up another leaves the old one behind.
  items.give(run, "funeral_bell")
  local ok, _, swap = items.take(run, { kind = "item", id = "stopped_watch", x = 3, y = 3 })
  assert(ok); eq(run.active.id, "stopped_watch"); eq(swap.id, "funeral_bell")
  -- Charge: a fresh active is full; using it empties it; rooms refill it.
  local b = Battle.new(run, { { id = "card_shark" } })
  b:use_active()
  eq(run.active.charge, 0); assert(b.enemies[1].skip_turn, "watch stops time")
  for _ = 1, 4 do items.room_cleared(run) end
  eq(run.active.charge, registry.items.stopped_watch.charge)
  -- Omens: two pockets.
  assert(items.give(run, "last_rites")); assert(items.give(run, "seance"))
  eq(items.give(run, "grave_robbery"), false, "pockets full")
  b:use_consumable(1)
  eq(b.next_mult, 2, "last rites doubles the next hand")
  eq(#run.consumables, 1)
  -- Passives hook into scoring.
  items.give(run, "knucklebones")
  local ctx = b:score(hand("9S 9H"))
  eq(ctx.mult, (registry.balance.hand_mults.pair + 2) * 2)
end)

test("jack of spades: buries cards, digs up souls, flares at half health", function()
  local run = Run.new(91)
  local b = Battle.new(run, { { id = "jack_of_spades" } }, { boss = true })
  local jack = b.enemies[1]
  local before = #b.hand
  local bury = jack.def.moves[3]
  bury.run(b, jack)
  eq(#b.hand, before - 2, "two cards buried"); eq(#jack.data.buried, 2)
  local exhume = jack.def.moves[2]
  b.enemies_acting = true
  exhume.run(b, jack); exhume.run(b, jack); exhume.run(b, jack)
  b.enemies_acting = false
  eq(#b.enemies, 3, "at most two Lost Souls"); eq(jack.block, 12, "third exhume blocks instead")
  assert(b.enemies[2].fresh, "a summoned soul waits a turn")
  jack.hp = 70
  b:hook(jack, "on_hand_played", {})
  eq(jack.strength, 3); b:hook(jack, "on_hand_played", {}); eq(jack.strength, 3, "only once")
  jack.hp = 0
  b:resolve_deaths()
  eq(#jack.data.buried, 0, "cards come back")
  eq(#b:living(), 0, "his souls fall with him")
end)

test("beating the boss room shows the reward, then floor cleared", function()
  local game, scenes = floor_run(92)
  local bid = room_of_type(game.run.floor, "boss")
  game.enter_room(bid)
  local room = scenes.top()
  eq(#room:living(), 1)
  room:begin_battle({})
  local top = scenes.top()
  assert(top.battle and top.battle.is_boss, "boss battle")
  top:action("debug_win")
  for _ = 1, 90 do scenes.update(1 / 60) end
  top = scenes.top()
  assert(top.choices, "reward first")
  top:action("select_1")
  top = scenes.top()
  assert(top.rooms, "floor cleared screen")
  scenes.draw()
  game.new_run()
end)

return function()
  local failed = 0
  for _, t in ipairs(tests) do
    local ok, err = pcall(t.fn)
    print((ok and "PASS  " or "FAIL  ") .. t.name .. (ok and "" or ("\n      " .. tostring(err))))
    if not ok then failed = failed + 1 end
  end
  local mods = require("src.core.mods")
  for _, e in ipairs(mods.errors) do print("MOD ERROR  " .. e); failed = failed + 1 end
  print(("%d/%d tests passed"):format(#tests - failed, #tests))
  return failed == 0
end
