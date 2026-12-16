# Handoff: CardAdventures (for the next thread)

Lena starts a fresh thread per milestone to save tokens. Read this first, then
`docs/Roadmap.md`, `docs/Story.md`, `docs/Modding.md`.

## Decisions (settled)

- **Engine:** LÖVE 11.5, all Lua (LuaJIT, keep Lua 5.1 compatible). Balatro-style moddable: the base game in `content/base` loads like a mod (`mods/<id>/mod.lua`).
- **Desktop only.** The website comes later on its own subdomain of mizuena.moe. Ask Lena before touching DNS or the server.
- **Look:** a 640x360 grid scaled by whole numbers (2x/3x/4x at 720p/1080p/1440p), with detailed pixel art, real sprites and animations (no placeholders), and pastel pink/purple. Isaac-inspired but not a copy.
- **Fonts:** Jersey 10 for text, Jacquard 12 (blackletter) for names and titles. Both OFL, in `assets/fonts`.
- **UI:** card-corner panels and felt backgrounds. `ui.set_suit(suit)` switches the colours per floor.
- **Theme and story** (`docs/Story.md`, a theme guide rather than in-game narrative): you're a gambler dealt into the House's deck. There are four suit districts with two floors each (♠ Graveyard Shift, ♥ Love Letters, ♣ Night Club, ♦ Vault). Each floor's boss is that suit's Jack. The final boss is the Court (Queen of Hearts, King of Clubs, King of Diamonds, with the Dealer as the true final). Every enemy and item belongs to its suit's theme.
- **Controls:** WASD to move, arrow keys to throw. Enter plays a hand, X discards, I opens the deck viewer, Q uses the active item, E uses a consumable, F1 opens the debug menu.
- **Opening throw:** one per room. A hit gives the Upper Hand (+2 cards in the first hand plus the throw damage). If an enemy touches you first, you're Ambushed and the enemies act first.
- **Milestones:** the demo is both ♠ floors "more or less perfect". After floor 1 and its Jack boss work, hold a **scope session** with Lena to write a concrete feature list before any more brainstorming. Don't build ahead of her approval.
- **Lena's ideas parked for scope:** a shield card (my pick is a "Guard" edition that gives block).

## Done

- Prototype: rooms, battles (poker hands × mult, editions, enemy intents, poison), reward, deck viewer (counts per rank and suit, Balatro-style), sort by rank or suit, reshuffle, Upper Hand and Ambush.
- ♠ enemies (`content/base/enemies_spades.lua`): Lost Soul, Shovelhead, Tombstone Effigy, Doomsday Clock, Tomb Grub, Coffin Ace. Each has a battle mechanic and a room movement. Enemy hooks are documented in `docs/Modding.md`. Test rooms are north of the debug hub.
- Themed UI and fonts.
- 23 tests pass: `xvfb-run -a love . --test`. Screenshots: `love . --shot NAME OUT --size WxH` (setups are in `src/dev/shots.lua`).

## Floor 1: in progress (approved by Lena)

Scope: a seeded Isaac-style floor with normal, treasure (locked), shop, secret and boss rooms; keys and locked doors; passive items; active items (recharge by clearing rooms, Q); consumable "Omen" cards (E, 2 slots); a minimap; the Jack of Spades boss; and a Hermes job for bulk room layouts.

**Written but not wired up yet (committed, tests pass):**
- `src/game/floor.lua`: `floor.layout(rng, opts)` makes the grid. Dead ends become boss (farthest), treasure and shop, plus a secret cell touching 2 or more rooms. `floor.generate(rng, {suit, depth, size, enemy_pool, boss})` picks templates (rooms with header `floor: spades` or `any` and a matching `type:`), links the doors, walls up unused doors, and sets door `kind` = `secret` / `locked` / `boss`. Outside a secret room, its door tile is `secret_door`.
- `src/game/items.lua`: `emit`, `give`, `room_cleared` (charges the active item), `use_active`, `use_consumable`, `random(run, pool, kind, suit)`.
- Battle hooks in `src/game/battle.lua`: `items.emit` for `on_battle_start`, `on_score`, `on_enemy_death`, `on_hand_played` and `on_battle_won`. Also `Battle:use_active()`, `Battle:use_consumable(i)`, `Battle:conjure(card)`, `b.next_mult`, and `e.skip_turn`.
- `content/base/items_spades.lua` defines:
  - 8 passives: Dead Man's Hand, Knucklebones, Black Lily, Grave Dirt, Undertaker's Ledger, Ghost Candle, Coffin Nail, Night Lantern
  - 3 actives: Gravedigger's Shovel, Stopped Watch, Funeral Bell
  - 4 consumables: Ace in the Hole, Seance, Last Rites, Grave Robbery
- Run state: `run.items`, `run.active = {id, charge}`, `run.consumables`, `run.player.keys`. Balance values for floors, keys and the shop are in `content/base/balance.lua`.
- Input: `use_active` (Q / LB) and `use_consumable` (E / LT).

**Still to do:**
1. **Room templates:** move or add them under `content/base/rooms/spades/` and call `add_rooms_from` for that folder. Give each template doors centred on all 4 sides, a `floor: spades` header, and a `type:` of normal/start/treasure/shop/secret/boss. Add an `I` tile for item slots (the parser needs it: floor tile plus `room.slots`).
2. **Game flow:** `game.new_run(seed)` with no start room should generate floor 1 (`run.floor`). `game.room_def(id)` should check `run.floor.rooms` first, then the registry. `Room.new` should use it, and the debug hub stays reachable from F1. Add `floor = "spades"` to the ♠ enemies to build `enemy_pool`.
3. **Room scene** (`src/scenes/room.lua`):
   - Secret doors: break `secret_door` with a throw and it becomes `door`.
   - Locked doors: walk in with a key to unlock both sides; store it in `run.floor.unlocked`.
   - Boss door look.
   - Pickups on `I` slots, kept in room state: treasure gives 1 passive; shop has passive/active/consumable/key/heal/card pack with prices from `balance.shop_prices`; secret gives a consumable plus gold. Walk over a pickup to take or buy it.
   - Cleared rooms sometimes drop a key and call `items.room_cleared`.
   - Q/E in rooms for `use_in = "room"/"any"`.
4. **Battle scene:** Q/E actions, plus a HUD row for passive icons, the active item and charge, and the consumables.
5. **Minimap:** top-right margin of the room view. Show visited rooms and their known neighbours; the secret room only once found.
6. **Jack of Spades boss** (planned): HP ~150, sprite ~30x30 drawn at battle scale 2.
   - Moves: Lantern Swing (attack 9), Exhume (summon a Lost Soul, up to 2 adds), Bury (takes 2 random hand cards until he dies), Shovel Slam (6x2).
   - At 50% HP he gains +3 strength once.
   - Winning shows a "floor cleared" screen. Floor 2 isn't built yet.
7. **Sprites** in `tools/make_sprites.py`: 16x16 item icons (`assets/sprites/items/*.png`, plus `omen.png` for consumables), key, pedestal, locked/boss/secret door variants, and the Jack.
8. **Hermes job** `hermes/jobs/02-rooms.md`: ask for ASCII room templates in the `.room` format (`docs/Rooms.md`). Lena runs `bash hermes/run.sh` in tmux (session `cardadv-hermes`); output lands in `hermes/out/` (git-ignored) for review.
9. Tests for the generator (same seed gives the same floor; boss is farthest; all doors link both ways), keys and locks, items and pickups. Then screenshots and sync.

## Working with Lena

- Token-conscious: no sub-agents for core code, short replies, recommended effort is medium.
- Use her local AI `hermes-local` for bulk content (brainstorms, rooms, flavor text), never for code or sprites. Jobs are prompt files in `hermes/jobs/`, and she watches them in tmux.
- She wants every change live in her checkout with **no manual git steps from her**.

## Syncing to Lena's folder (`/home/lena/CardAdventures` on her desktop "cachyos")

Her machine can't reach GitHub, so after pushing branch `claude/project-thread-gzdiu9`:

```
git bundle create /mnt/project-files/sync/repo.bundle origin/master claude/project-thread-gzdiu9
```
1. `device_commit_files` the bundle to `/home/lena/CardAdventures/claude-sync.bundle` with force (the tool can't write into `.git`).
2. Then in `device_bash`:
```
cd ~/mnt/CardAdventures && git fetch -q claude-sync.bundle "refs/remotes/origin/master:refs/remotes/origin/master" "refs/heads/claude/project-thread-gzdiu9:refs/remotes/origin/claude/project-thread-gzdiu9" && rm claude-sync.bundle && git merge -q --ff-only origin/claude/project-thread-gzdiu9
```

Removing the bundle needs `device_request_delete_permission` once per session. PR #2 (draft) holds all work since PR #1.
