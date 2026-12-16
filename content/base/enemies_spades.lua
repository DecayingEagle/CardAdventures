-- ♠ Spades floors: "The Graveyard Shift".
-- Everyone here bet their life and lost. Enemies are funeral and graveyard
-- things made out of cards. See docs/Story.md.
return function(api)
  local SPR = "assets/sprites/enemies/spades/"

  local function toward(e, p)
    local dx, dy = p.x - e.x, p.y - e.y
    local len = math.sqrt(dx * dx + dy * dy)
    if len < 1 then return 0, 0, 0 end
    return dx / len, dy / len, len
  end

  -- Room movements --------------------------------------------------------

  -- Digs under the floor towards you (can't be hit or touched), then pops up
  -- and stands still for a moment.
  api.add_movement("burrow", function(e, dt, ctx)
    local cycle = (e.t + (e.offset or 0)) % 3.4
    if cycle < 2 then
      e.hidden, e.look = true, { sprite = SPR .. "shovelhead_burrow.png" }
      local dx, dy = toward(e, ctx.player)
      ctx.move(e, dx * e.speed * 1.3 * dt, dy * e.speed * 1.3 * dt)
    else
      e.hidden, e.look = false, nil
    end
  end)

  -- Only creeps forward while you stand still. Don't stop to look at it.
  api.add_movement("creep", function(e, dt, ctx)
    if ctx.player.moving then e.anim_speed = 0 return end
    e.anim_speed = 1
    local dx, dy = toward(e, ctx.player)
    ctx.move(e, dx * e.speed * dt, dy * e.speed * dt)
  end)

  -- Hops one step towards you every tick of the clock.
  api.add_movement("tick", function(e, dt, ctx)
    e.tick = (e.tick or 0) + dt
    if e.tick >= 0.75 then e.tick = e.tick - 0.75; e.hop = 0.15 end
    if (e.hop or 0) > 0 then
      e.hop = e.hop - dt
      local dx, dy = toward(e, ctx.player)
      ctx.move(e, dx * e.speed * 4 * dt, dy * e.speed * 4 * dt)
    end
  end)

  -- Slow, wavy crawl.
  api.add_movement("wriggle", function(e, dt, ctx)
    local dx, dy = toward(e, ctx.player)
    local side = math.sin(e.t * 3) * 0.6
    local surge = 0.6 + 0.4 * math.abs(math.sin(e.t * 4))
    ctx.move(e, (dx - dy * side) * e.speed * surge * dt, (dy + dx * side) * e.speed * surge * dt)
  end)

  -- Floaty: drifts after you, speeding up and slowing down like it's breathing.
  api.add_movement("drift", function(e, dt, ctx)
    local dx, dy = toward(e, ctx.player)
    local pulse = 0.55 + 0.45 * math.sin(e.t * 2.2)
    e.vx = (e.vx or 0) * 0.94 + dx * e.speed * pulse * 0.06
    e.vy = (e.vy or 0) * 0.94 + dy * e.speed * pulse * 0.06
    ctx.move(e, e.vx * dt, e.vy * dt)
  end)

  -- Enemies --------------------------------------------------------------

  -- Lost Soul: the ghost of a card. Every other turn it fades and only takes
  -- half damage, so time your big hands.
  api.add_enemy{ id = "lost_soul", floor = "spades", name = "Lost Soul", hp = 26, speed = 85,
    movement = "drift", color = { 0.95, 0.92, 0.88 }, glyph = "?",
    sprite = SPR .. "lost_soul.png",
    flavor = "It still remembers which hand it lost on.",
    status = function(b, e) if e.data.faded then return "Faded: half damage" end end,
    modify_damage = function(b, e, amount)
      if e.data.faded then return math.floor(amount / 2) end
    end,
    moves = {
      { type = "attack", amount = 6 },
      { type = "special", name = "Fade", color = "accent2",
        label = function() return "Fade (half dmg)" end,
        run = function(b, e) e.data.faded = true; b:say("Lost Soul fades out") end },
      { type = "special", color = "bad",
        label = function(b, e) return "Attack " .. (7 + e.strength) end,
        run = function(b, e) e.data.faded = false; b:hurt_player(7 + e.strength, e) end },
    } }

  -- Shovelhead: digs your best card out of your hand when the fight starts
  -- and buries it. Kill it to get the card back.
  api.add_enemy{ id = "shovelhead", floor = "spades", name = "Shovelhead", hp = 34, speed = 80,
    movement = "burrow", color = { 0.66, 0.67, 0.77 }, glyph = "S",
    sprite = SPR .. "shovelhead.png",
    flavor = "Buries the best card you hold. Dig it back up.",
    on_battle_start = function(b, e)
      local best
      for _, c in ipairs(b.hand) do
        if not best or c.rank > best.rank then best = c end
      end
      if best then
        for i, c in ipairs(b.hand) do if c == best then table.remove(b.hand, i) break end end
        b.selected[best.uid] = nil
        e.data.buried = best
        b:say(("Shovelhead buries your %s"):format(api.cards.name(best)))
      end
    end,
    status = function(b, e)
      if e.data.buried then return "Buried: " .. api.cards.name(e.data.buried) end
    end,
    on_death = function(b, e)
      local c = e.data.buried
      if c then
        e.data.buried = nil
        table.insert(b.hand, c)
        b:say(("You dig up your %s"):format(api.cards.name(c)))
      end
    end,
    moves = { { type = "attack", amount = 7 }, { type = "block", amount = 5 }, { type = "attack", amount = 7 } } }

  -- Tombstone Effigy: engraves your last hand and throws part of it back.
  api.add_enemy{ id = "tombstone_effigy", floor = "spades", name = "Tombstone Effigy", hp = 40, speed = 55,
    movement = "creep", color = { 0.5, 0.42, 0.63 }, glyph = "T",
    sprite = SPR .. "tombstone_effigy.png",
    flavor = "Your last hand, carved in stone, comes back for you.",
    on_hand_played = function(b, e, ctx) e.data.last = ctx.damage or 0 end,
    moves = {
      { type = "block", amount = 6 },
      { type = "special", name = "Echo", color = "bad",
        label = function(b, e)
          return ("Echo %d"):format(math.max(3, math.floor((e.data.last or 0) * 0.4)) + e.strength)
        end,
        run = function(b, e)
          b:say("Tombstone Effigy echoes your last hand")
          b:hurt_player(math.max(3, math.floor((e.data.last or 0) * 0.4)) + e.strength, e)
        end },
    } }

  -- Doomsday Clock: counts down every turn and every card you discard.
  -- At midnight it strikes hard.
  local CLOCK_START = 6
  local MIDNIGHT = { type = "special", name = "Midnight", color = "bad",
    label = function(b, e) return "MIDNIGHT " .. (24 + e.strength) end,
    run = function(b, e)
      b:say("The Doomsday Clock strikes midnight!")
      b:hurt_player(24 + e.strength, e)
      e.data.count = CLOCK_START
    end }
  local function clock_tick(b, e, n)
    e.data.count = (e.data.count or CLOCK_START) - n
    if e.data.count <= 0 then e.data.count = 0; e.intent = MIDNIGHT end
  end
  api.add_enemy{ id = "doomsday_clock", floor = "spades", name = "Doomsday Clock", hp = 30, speed = 70,
    movement = "tick", color = { 0.93, 0.9, 0.87 }, glyph = "C",
    sprite = SPR .. "doomsday_clock.png",
    flavor = "Every turn, and every card you throw away, brings midnight closer.",
    on_battle_start = function(b, e) e.data.count = CLOCK_START + 1 end,
    on_turn_start = function(b, e) clock_tick(b, e, 1) end,
    on_discard = function(b, e, list) clock_tick(b, e, #list) end,
    status = function(b, e)
      if e.intent ~= MIDNIGHT then return ("Midnight in %d"):format(e.data.count or CLOCK_START) end
    end,
    moves = { { type = "attack", amount = 4 } } }

  -- Tomb Grub: weak hands just cut it in two.
  local function grub_death(b, e, ctx)
    if e.data.small or not ctx or not ctx.damage or ctx.damage >= e.max_hp then return end
    local hp = math.max(1, math.floor(e.max_hp / 2))
    for _ = 1, 2 do
      b:add_enemy("tomb_grub", hp, { max_hp = hp, name = "Grublet", data = { small = true } })
    end
    b:say("The Tomb Grub splits in two! (hit it harder)")
  end
  api.add_enemy{ id = "tomb_grub", floor = "spades", name = "Tomb Grub", hp = 28, speed = 60,
    movement = "wriggle", color = { 0.93, 0.9, 0.87 }, glyph = "G",
    sprite = SPR .. "tomb_grub.png",
    flavor = "Kill it with a hand weaker than its health and it splits in two.",
    status = function(b, e)
      if not e.data.small then return ("Splits unless hit for %d+"):format(e.max_hp) end
    end,
    on_death = grub_death,
    moves = { { type = "attack", amount = 5 }, { type = "attack", amount = 3, times = 2 } } }

  -- Coffin Ace: hides in its coffin. Every spade in your hand gives it block.
  api.add_enemy{ id = "coffin_ace", floor = "spades", name = "Coffin Ace", hp = 45, speed = 75,
    movement = "lurker", color = { 0.38, 0.3, 0.48 }, glyph = "A",
    sprite = SPR .. "coffin_ace.png",
    flavor = "Every spade you hold is another nail in its coffin lid.",
    on_turn_start = function(b, e)
      local n = 0
      for _, c in ipairs(b.hand) do if c.suit == "spades" then n = n + 1 end end
      if n > 0 then
        e.block = e.block + 4 * n
        b:say(("Coffin Ace shuts its lid: +%d block (%d spades)"):format(4 * n, n))
      end
    end,
    moves = { { type = "attack", amount = 8 }, { type = "attack", amount = 5, times = 2 } } }

  -- Boss: the Jack of Spades -------------------------------------------------
  -- The House's night watchman. Swings his lantern, digs up Lost Souls to
  -- fight for him and buries cards from your hand until he falls.
  api.add_movement("stalk", function(e, dt, ctx)
    local cycle = e.t % 1.8
    if cycle < 1.2 then
      local dx, dy = toward(e, ctx.player)
      ctx.move(e, dx * e.speed * dt, dy * e.speed * dt)
      e.anim_speed = 1
    else
      e.anim_speed = 0.4
    end
  end)

  local function bury(b, e, n)
    e.data.buried = e.data.buried or {}
    for _ = 1, n do
      if #b.hand == 0 then break end
      local i = b.run.rng:random(#b.hand)
      local c = table.remove(b.hand, i)
      b.selected[c.uid] = nil
      table.insert(e.data.buried, c)
      b:say(("The Jack buries your %s"):format(api.cards.name(c)))
    end
  end

  local function adds(b)
    local n = 0
    for _, o in ipairs(b:living()) do if o.data.summoned then n = n + 1 end end
    return n
  end

  api.add_enemy{ id = "jack_of_spades", floor = "spades", boss = true, name = "Jack of Spades",
    hp = 150, speed = 48, movement = "stalk", color = { 0.42, 0.34, 0.56 }, glyph = "J",
    sprite = SPR .. "jack_of_spades.png",
    flavor = "The House's gravedigger. What he buries stays buried until he does.",
    status = function(b, e)
      local out = {}
      if e.data.buried and #e.data.buried > 0 then table.insert(out, "Buried " .. #e.data.buried) end
      if e.data.enraged then table.insert(out, "Lantern lit") end
      return #out > 0 and table.concat(out, "  ") or nil
    end,
    -- At half health his lantern flares up: +3 strength, once.
    on_hand_played = function(b, e)
      if not e.data.enraged and e.hp > 0 and e.hp <= e.max_hp / 2 then
        e.data.enraged = true
        e.strength = e.strength + 3
        b:say("The Jack's lantern flares up: +3 strength")
      end
    end,
    on_death = function(b, e)
      for _, c in ipairs(e.data.buried or {}) do table.insert(b.hand, c) end
      if e.data.buried and #e.data.buried > 0 then b:say("Your buried cards claw their way back") end
      e.data.buried = {}
      -- His Lost Souls go back to their graves with him.
      for _, o in ipairs(b.enemies) do if o.data.summoned and o.hp > 0 then o.hp = 0 end end
    end,
    moves = {
      { type = "attack", amount = 9, name = "Lantern Swing" },
      { type = "special", name = "Exhume", color = "accent2",
        label = function(b) return adds(b) < 2 and "Exhume" or "Block 12" end,
        run = function(b, e)
          if adds(b) < 2 then
            b:add_enemy("lost_soul", nil, { data = { summoned = true } })
            b:say("The Jack digs up a Lost Soul")
          else
            e.block = 12
            b:say("The Jack leans on his shovel: block 12")
          end
        end },
      { type = "special", name = "Bury", color = "accent",
        label = function(b, e) return ("Bury 2  +  Attack %d"):format(4 + e.strength) end,
        run = function(b, e) bury(b, e, 2); b:hurt_player(4 + e.strength, e) end },
      { type = "attack", amount = 6, times = 2, name = "Shovel Slam" },
    } }
end
