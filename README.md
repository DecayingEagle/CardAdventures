# CardAdventures

A roguelike dungeon crawler where you fight with poker hands. Isaac-style
rooms, Slay the Spire-style turn battles, Balatro-style hands and mults.
See [docs/DesignDoc.md](docs/DesignDoc.md) for the full design.

Built with [LÖVE 11.5](https://love2d.org) in plain Lua, so the whole game
is moddable (see [docs/Modding.md](docs/Modding.md)).

## Running

```bash
love .            # play (install LÖVE 11.5 from your package manager or love2d.org)
love . --test     # run the tests
```

## Controls

| Where  | Keyboard / mouse                         | Controller          |
|--------|------------------------------------------|---------------------|
| Rooms  | WASD move, arrow keys throw (Space throws at the nearest enemy, or click to aim) | Left stick move, right stick throw |
| Battle | Click or 1-0 select cards, Enter play, X discard, Tab / click target, Rank / Suit buttons sort | A play, Y discard, RB target |
| Anywhere | I opens your deck (in battle: what's in hand, still to draw, used) | Start |
| Menus  | Click, or arrows / W S + Enter, Esc back | D-pad, A, B         |
| Debug  | F1 menu, F3 win battle, F4 leave battle, F5 reload mods | Back = menu |
|        | F11 fullscreen                           |                     |

All bindings live in `src/core/input.lua`. Full controller play (picking
cards with the d-pad) comes after the first floor.

## Layout

```
main.lua, conf.lua     entry point and window settings
src/core/              registry, mod loader, scenes, input, screen scaling
src/game/              rules: cards, poker hands, battle, run, room parser
src/scenes/            room, battle, reward, game over, debug menu
src/ui/                drawing helpers and the colour palette
content/base/          the base game, loaded exactly like a mod
  balance.lua          every tunable number in one file
  rooms/*.room         rooms (see docs/Rooms.md)
mods/                  extra mods (an example is included)
tests/run.lua          tests
```

## Resolution

The game is laid out on a 640x360 grid that scales by whole numbers:
2x at 720p, 3x at 1080p, 4x at 1440p and 6x at 4K. Sprites snap to that
grid, while text and shapes draw at full resolution.

## Dev screenshots

`love . --shot battle /tmp/battle.png --size 2560x1440` sets up a scene
(`hub`, `room`, `secrets`, `battle`, `reward`, `debug`), saves a
screenshot and quits. See `src/dev/shots.lua`.
