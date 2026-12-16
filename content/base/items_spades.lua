-- ♠ Graveyard Shift items: things you'd find on a night shift at a cemetery.
-- kind = "passive" | "active" | "consumable". Passive hooks:
--   on_pickup(run), on_battle_start(battle), on_score(ctx), on_hand_played(battle, ctx),
--   on_enemy_death(battle, e), on_battle_won(battle), on_room_cleared(run)
-- Active: charge (rooms to recharge), use(battle_or_room, run), use_in = "battle" | "room" | "any".
-- Consumable: use(battle_or_room, run), use_in.
return function(api)
  local ICON = "assets/sprites/items/"
  local cards = api.cards

  local function has_rank(list, r)
    for _, c in ipairs(list) do if c.rank == r then return true end end
  end

  -- Passive ---------------------------------------------------------------
  api.add_item{ id = "dead_mans_hand", name = "Dead Man's Hand", kind = "passive", floor = "spades",
    sprite = ICON .. "dead_mans_hand.png", pools = { "treasure" },
    description = "Hands with an Ace and an 8 get x2 mult",
    on_score = function(ctx)
      if has_rank(ctx.cards, 14) and has_rank(ctx.cards, 8) then
        ctx.mult = ctx.mult * 2
        table.insert(ctx.notes, "Dead Man's Hand x2")
      end
    end }
  api.add_item{ id = "knucklebones", name = "Knucklebones", kind = "passive", floor = "spades",
    sprite = ICON .. "knucklebones.png",
    description = "Pairs and Two Pairs get +2 mult",
    on_score = function(ctx)
      if ctx.hand and (ctx.hand.id == "pair" or ctx.hand.id == "two_pair") then
        ctx.mult = ctx.mult + 2
        table.insert(ctx.notes, "Knucklebones +2")
      end
    end }
  api.add_item{ id = "black_lily", name = "Black Lily", kind = "passive", floor = "spades",
    sprite = ICON .. "black_lily.png",
    description = "Scoring spades add +3 base damage each",
    on_score = function(ctx)
      for _, c in ipairs(ctx.scoring) do if c.suit == "spades" then ctx.base = ctx.base + 3 end end
    end }
  api.add_item{ id = "grave_dirt", name = "Grave Dirt", kind = "passive", floor = "spades",
    sprite = ICON .. "grave_dirt.png",
    description = "+1 discard every battle",
    on_pickup = function(run) run.player.discards = run.player.discards + 1 end }
  api.add_item{ id = "undertakers_ledger", name = "Undertaker's Ledger", kind = "passive", floor = "spades",
    sprite = ICON .. "undertakers_ledger.png",
    description = "+3 gold whenever an enemy dies",
    on_enemy_death = function(battle) battle.player.gold = battle.player.gold + 3 end }
  api.add_item{ id = "ghost_candle", name = "Ghost Candle", kind = "passive", floor = "spades",
    sprite = ICON .. "ghost_candle.png",
    description = "Heal 4 after every battle you win",
    on_battle_won = function(battle) battle.run:heal(4) end }
  api.add_item{ id = "coffin_nail", name = "Coffin Nail", kind = "passive", floor = "spades",
    sprite = ICON .. "coffin_nail.png", pools = { "treasure" },
    description = "+1 hand size",
    on_pickup = function(run) run.player.hand_size = run.player.hand_size + 1 end }
  api.add_item{ id = "night_lantern", name = "Night Lantern", kind = "passive", floor = "spades",
    sprite = ICON .. "night_lantern.png",
    description = "Your thrown card deals +5 damage",
    on_pickup = function(run) run.player.throw_damage = run.player.throw_damage + 5 end }

  -- Active ----------------------------------------------------------------
  api.add_item{ id = "gravediggers_shovel", name = "Gravedigger's Shovel", kind = "active", floor = "spades",
    sprite = ICON .. "gravediggers_shovel.png", charge = 2,
    description = "Bury your whole hand and dig up a new one (2 rooms)",
    use = function(b)
      for i = #b.hand, 1, -1 do table.insert(b.discard_pile, table.remove(b.hand, i)) end
      b.selected = {}
      b:draw_to_full()
    end }
  api.add_item{ id = "stopped_watch", name = "Stopped Watch", kind = "active", floor = "spades",
    sprite = ICON .. "stopped_watch.png", charge = 4,
    description = "Enemies skip their next turn (4 rooms)",
    use = function(b) for _, e in ipairs(b:living()) do e.skip_turn = true end end }
  api.add_item{ id = "funeral_bell", name = "Funeral Bell", kind = "active", floor = "spades",
    sprite = ICON .. "funeral_bell.png", charge = 3,
    description = "Deal 12 damage to every enemy (3 rooms)",
    use = function(b) for _, e in ipairs(b:living()) do b:damage_enemy(e, 12) end end }

  -- Consumable cards ("Omens") ------------------------------------------------
  api.add_item{ id = "ace_in_the_hole", name = "Ace in the Hole", kind = "consumable", floor = "any",
    sprite = ICON .. "omen.png", pools = { "shop", "secret" },
    description = "Add an Ace of Spades to your hand (this battle)",
    use = function(b) b:conjure(cards.new(14, "spades")) end }
  api.add_item{ id = "seance", name = "Seance", kind = "consumable", floor = "any",
    sprite = ICON .. "omen.png", pools = { "shop", "secret" },
    description = "Draw 3 extra cards",
    use = function(b)
      local size = b.player.hand_size
      b.player.hand_size = #b.hand + 3
      b:draw_to_full()
      b.player.hand_size = size
    end }
  api.add_item{ id = "last_rites", name = "Last Rites", kind = "consumable", floor = "any",
    sprite = ICON .. "omen.png", pools = { "shop", "secret" },
    description = "Your next hand gets x2 mult",
    use = function(b) b.next_mult = (b.next_mult or 1) * 2 end }
  api.add_item{ id = "grave_robbery", name = "Grave Robbery", kind = "consumable", floor = "any",
    sprite = ICON .. "omen.png", pools = { "shop", "secret" }, use_in = "any",
    description = "Gain 15 gold",
    use = function(_, run) run.player.gold = run.player.gold + 15 end }
end
