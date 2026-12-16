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
  top:action("select_1"); top:action("confirm") -- play: refills the hand
  scenes.draw()                                  -- draw before any update
  game.new_run()
end)

test("thrown cards sit out the next battle, then come back", function()
  local run = Run.new(11)
  local thrown = run:bench_random_card()
  assert(thrown, "should be able to throw")
  local b = Battle.new(run, { { id = "loose_card" } })
  for _, c in ipairs(b.hand) do assert(c ~= thrown, "benched card was drawn") end
  for _, c in ipairs(b.draw_pile) do assert(c ~= thrown, "benched card in draw pile") end
  eq(run:benched_count(), 0, "bench clears once the fight starts")
  -- Can't throw below the minimum deck size.
  local n = 0
  while run:bench_random_card() do n = n + 1 end
  eq(#run.deck - n, registry.balance.min_cards_for_battle)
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
