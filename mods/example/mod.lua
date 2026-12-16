-- Example mod: shows how to add content without touching the game files.
-- Copy this folder, rename it, and change what you like. Mods can also go
-- in the save folder's "mods" directory (see docs/Modding.md).
return {
  id = "example",
  name = "Example mod",
  version = "1.0",
  init = function(api)
    -- A new card edition: scoring cards with it also give gold.
    api.add_edition{
      id = "gilded", name = "Gilded", weight = 2,
      color = { 0.95, 0.8, 0.35 },
      description = "+2 gold when scored",
      on_score = function(ctx, card) ctx.gold = ctx.gold + 2 end,
    }

    -- A new enemy that uses a custom movement pattern.
    api.add_movement("orbit", function(e, dt, ctx)
      local dx, dy = ctx.player.x - e.x, ctx.player.y - e.y
      local len = math.sqrt(dx * dx + dy * dy)
      if len < 1 then return end
      -- Circle the player while slowly closing in.
      local tx, ty = -dy / len, dx / len
      ctx.move(e, (tx * 0.8 + dx / len * 0.45) * e.speed * dt, (ty * 0.8 + dy / len * 0.45) * e.speed * dt)
    end)
    api.add_enemy{
      id = "lucky_chip", name = "Lucky Chip", hp = 26, speed = 110,
      movement = "orbit", color = { 0.95, 0.8, 0.35 }, glyph = "$",
      sprite = api.mod_dir .. "/sprites/lucky_chip.png", -- 24x24 frames, left to right
      moves = {
        { type = "buff", amount = 1 },
        { type = "attack", amount = 4, times = 2 },
      },
    }

    -- Events let mods react to what happens in the game.
    api.on("battle_won", function(battle)
      api.log("won a battle on turn " .. battle.turn)
    end)

    -- Rooms from this mod's rooms/ folder are added to the game.
    api.add_rooms_from("rooms")
  end,
}
