# Modding

Everything in the game, including the base content, is added through the
same mod API. A mod is a folder containing `mod.lua`:

```lua
return {
  id = "my_mod",
  name = "My mod",
  version = "1.0",
  init = function(api)
    api.add_edition{ id = "gilded", name = "Gilded", weight = 2,
      color = { 0.95, 0.8, 0.35 }, description = "+2 gold when scored",
      on_score = function(ctx, card) ctx.gold = ctx.gold + 2 end }
  end,
}
```

Put the folder in `mods/` next to the game, or in the `mods` folder inside
LÖVE's save directory (on Linux `~/.local/share/love/cardadventures/mods`,
on Windows `%APPDATA%\LOVE\cardadventures\mods`). Mods load in
alphabetical order after the base game; press F5 to reload them. A mod that
errors is skipped and the error shows in the F1 menu.

See `mods/example/` for a complete example and `content/base/mod.lua` for
how the base game defines everything.

## API

| Function | What it does |
|----------|--------------|
| `api.add_edition{...}` | Card edition. `on_score(ctx, card)` runs for each scoring card. `consumed = true` removes the card after playing (not vs bosses). |
| `api.add_enemy{...}` | Enemy: `hp`, `speed`, `movement`, `sprite` (PNG path, 24x24 frames left to right, animated), `color`, and `moves` (cycled in order: `attack` with `amount`/`times`, `block`, `buff`). |
| `api.add_hand{...}` | Poker hand: `priority` (higher is checked first), `mult`, `match(cards, helpers)` returning the scoring cards or nil. |
| `api.add_movement(id, fn)` | Room movement pattern: `fn(enemy, dt, ctx)`; use `ctx.move(enemy, dx, dy)` and `ctx.player`. |
| `api.add_room{...}` / `api.add_rooms_from("rooms")` | Rooms (see Rooms.md). |
| `api.on(event, fn)` | Events: `mods_loaded`, `battle_start`, `turn_start`, `hand_scored(ctx)`, `battle_won`, `room_cleared`, `secret_found`. |
| `api.balance` | Shared numbers from `content/base/balance.lua`; change them to rebalance. |
| `api.get(kind, id)` | Look up registered content. |
| `api.log(...)` | Print with the mod's name. |

Registering an id that already exists replaces it, so mods can override
base content.

### The scoring context

`ctx` in `on_score` and `hand_scored` has: `hand` (the poker hand),
`cards` (played), `scoring` (cards that count), `base`, `mult`, `heal`,
`poison`, `gold`, and `battle`. Damage is `base x mult`.
