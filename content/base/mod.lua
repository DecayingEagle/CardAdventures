-- The base game is loaded exactly like a mod: everything here goes through
-- the same API that mods in the mods/ folder get.
return {
  id = "base",
  name = "CardAdventures",
  version = "0.1.0",
  init = function(api)
    -- Numbers -----------------------------------------------------------
    local balance = love.filesystem.load(api.mod_dir .. "/balance.lua")()
    for k, v in pairs(balance) do api.balance[k] = v end
    local M = api.balance.hand_mults

    -- Poker hands (higher priority is checked first) --------------------
    local function group_of(n)
      return function(list, h)
        local g = h.groups(list)
        if #g[1] >= n then return g[1] end
      end
    end
    local function straight_flush(list, h)
      if h.is_flush(list) and h.is_straight(list) then return list end
    end
    api.add_hand{ id = "royal_flush", name = "Royal Flush", priority = 110, mult = M.royal_flush,
      match = function(list, h)
        if straight_flush(list, h) then
          for _, c in ipairs(list) do if c.rank == 14 then
            for _, d in ipairs(list) do if d.rank == 10 then return list end end
          end end
        end
      end }
    api.add_hand{ id = "x_kind", name = "Five of a Kind", priority = 105, mult = M.x_kind, match = group_of(5) }
    api.add_hand{ id = "straight_flush", name = "Straight Flush", priority = 100, mult = M.straight_flush, match = straight_flush }
    api.add_hand{ id = "four_kind", name = "Four of a Kind", priority = 90, mult = M.four_kind, match = group_of(4) }
    api.add_hand{ id = "full_house", name = "Full House", priority = 80, mult = M.full_house,
      match = function(list, h)
        local g = h.groups(list)
        if #g >= 2 and #g[1] == 3 and #g[2] >= 2 then return list end
      end }
    api.add_hand{ id = "flush", name = "Flush", priority = 70, mult = M.flush,
      match = function(list, h) if h.is_flush(list) then return list end end }
    api.add_hand{ id = "straight", name = "Straight", priority = 60, mult = M.straight,
      match = function(list, h) if h.is_straight(list) then return list end end }
    api.add_hand{ id = "three_kind", name = "Three of a Kind", priority = 50, mult = M.three_kind, match = group_of(3) }
    api.add_hand{ id = "two_pair", name = "Two Pair", priority = 40, mult = M.two_pair,
      match = function(list, h)
        local g = h.groups(list)
        if #g >= 2 and #g[1] >= 2 and #g[2] >= 2 then
          local out = {}
          for _, c in ipairs(g[1]) do table.insert(out, c) end
          for _, c in ipairs(g[2]) do table.insert(out, c) end
          return out
        end
      end }
    api.add_hand{ id = "pair", name = "Pair", priority = 30, mult = M.pair, match = group_of(2) }
    api.add_hand{ id = "high_card", name = "High Card", priority = 0, mult = M.high_card,
      match = function(list, h) return { h.highest(list) } end }

    -- Card editions --------------------------------------------------------
    -- on_score(ctx, card) runs for each scoring card. ctx has base, mult,
    -- heal, poison, gold and notes fields you can change.
    api.add_edition{ id = "holographic", name = "Holographic", weight = 4,
      color = { 0.75, 0.6, 1.0 }, description = "+1 mult",
      on_score = function(ctx) ctx.mult = ctx.mult + 1 end }
    api.add_edition{ id = "mirrored", name = "Mirrored", weight = 3,
      color = { 0.6, 0.85, 1.0 }, description = "Scores its base damage twice",
      on_score = function(ctx, card)
        local values = api.balance.card_values
        ctx.base = ctx.base + (values[card.rank] or card.rank)
      end }
    api.add_edition{ id = "mending", name = "Mending", weight = 3,
      color = { 1.0, 0.6, 0.75 }, description = "Heal 3 when scored",
      on_score = function(ctx) ctx.heal = ctx.heal + 3 end }
    api.add_edition{ id = "sour", name = "Sour", weight = 3,
      color = { 0.6, 0.95, 0.4 }, description = "Poison the target: 2 damage a turn",
      on_score = function(ctx) ctx.poison = ctx.poison + 2 end }
    api.add_edition{ id = "one_shot", name = "One Shot", weight = 1, consumed = true,
      color = { 1.0, 0.45, 0.35 }, description = "x2 mult, then leaves your deck (not vs bosses)",
      on_score = function(ctx) ctx.mult = ctx.mult * 2 end }

    -- Movement patterns used in rooms ------------------------------------
    -- update(e, dt, ctx): e has x, y, speed, t; ctx.player has x, y;
    -- ctx.move(e, dx, dy) moves with wall collision.
    local function toward(e, p)
      local dx, dy = p.x - e.x, p.y - e.y
      local len = math.sqrt(dx * dx + dy * dy)
      if len < 1 then return 0, 0 end
      return dx / len, dy / len
    end
    api.add_movement("chase", function(e, dt, ctx)
      local dx, dy = toward(e, ctx.player)
      ctx.move(e, dx * e.speed * dt, dy * e.speed * dt)
    end)
    api.add_movement("zigzag", function(e, dt, ctx)
      local dx, dy = toward(e, ctx.player)
      local side = math.sin(e.t * 6) * 0.9
      ctx.move(e, (dx - dy * side) * e.speed * dt, (dy + dx * side) * e.speed * dt)
    end)
    -- Drifts randomly, then charges at double speed every few seconds.
    api.add_movement("lurker", function(e, dt, ctx)
      e.phase = (e.phase or 0) + dt
      if e.phase % 3 < 1 then
        local dx, dy = toward(e, ctx.player)
        ctx.move(e, dx * e.speed * 2.2 * dt, dy * e.speed * 2.2 * dt)
      else
        e.wander = e.wander or math.random() * math.pi * 2
        e.wander = e.wander + (math.random() - 0.5) * 4 * dt
        ctx.move(e, math.cos(e.wander) * e.speed * 0.5 * dt, math.sin(e.wander) * e.speed * 0.5 * dt)
      end
    end)

    -- Enemies ------------------------------------------------------------
    -- moves cycle in order; types: attack (amount, times), block, buff.
    api.add_enemy{ id = "loose_card", name = "Loose Card", hp = 30, speed = 90,
      movement = "chase", color = { 0.95, 0.9, 0.8 }, glyph = "?",
      sprite = "assets/sprites/enemies/loose_card.png",
      moves = { { type = "attack", amount = 6 }, { type = "attack", amount = 6 }, { type = "block", amount = 6 } } }
    api.add_enemy{ id = "paper_cut", name = "Paper Cut", hp = 22, speed = 125,
      movement = "zigzag", color = { 0.95, 0.55, 0.6 }, glyph = "/",
      sprite = "assets/sprites/enemies/paper_cut.png",
      moves = { { type = "attack", amount = 3, times = 2 }, { type = "attack", amount = 5 } } }
    api.add_enemy{ id = "card_shark", name = "Card Shark", hp = 55, speed = 75,
      movement = "lurker", color = { 0.55, 0.7, 0.95 }, glyph = "S",
      sprite = "assets/sprites/enemies/card_shark.png",
      moves = { { type = "block", amount = 8 }, { type = "attack", amount = 9 }, { type = "buff", amount = 2 } } }

    -- ♠ Spades floors: The Graveyard Shift.
    love.filesystem.load(api.mod_dir .. "/enemies_spades.lua")()(api)
    love.filesystem.load(api.mod_dir .. "/items_spades.lua")()(api)

    -- Rooms --------------------------------------------------------------
    api.add_rooms_from("rooms")
    api.add_rooms_from("rooms/spades") -- floor templates (header floor: spades)
  end,
}
