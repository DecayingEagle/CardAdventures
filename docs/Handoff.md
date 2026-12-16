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

## Floor 1: playable (built 2026-12-16)

A new run (`love .`) deals you into a seeded ♠ floor: start room, ~10 normal
rooms, a locked treasure room (start with 1 key; rooms drop keys 15%), a
shop, a secret room behind a cracked wall (throw a card at it) and the boss
room. F1 still reaches the debug hub ("Debug hub run") and has Floor cheats
(reveal map, +1 key, go to any room, give any item).

- `game.new_floor(depth)` builds `run.floor`; `game.room_def(id)` checks the floor first.
- Rooms: `content/base/rooms/spades/*.room` (15 templates, `I` = item slot).
  Doors: `kind` locked/boss/secret; unlocks are stored in `run.floor.unlocked`.
- Pickups: `items.stock(run, room_type, slots, suit)` and `items.take(run, p)`.
  Treasure = 1 passive/active; shop = passive, active, omen, key, heal, card
  pack; secret = omen + gold. Picking up an active drops the old one.
- HUD (`src/ui/items_hud.lua`): active + charge pips, 2 omen pockets,
  passives, hover tooltips; in rooms it sits in the left margin, minimap on
  the right (secret room hidden until found).
- Jack of Spades (`jack_of_spades`, 150 HP): Lantern Swing 9, Exhume (Lost
  Soul, max 2, else block 12), Bury 2 cards + 4 damage, Shovel Slam 6x2;
  +3 strength once at half HP. Beating him: boss gold, then the
  "Graveyard Shift" floor cleared screen (`src/scenes/floor_cleared.lua`).
- Sprites: `tools/make_sprites_floor1.py` (item icons, pickups, pedestal,
  locked/boss doors, cracked wall, the Jack).
- 30 tests pass. Shots: `floor`, `floor_map`, `treasure`, `shop`,
  `boss_room`, `boss`, `floor_cleared` (use `--seed N`).

**Hermes rooms:** Lena runs `bash hermes/run.sh 02-rooms` (tmux session
`cardadv-hermes`). Then `python3 tools/import_rooms.py` checks the output
and saves valid rooms as `content/base/rooms/spades/hermes_NN.room`. Review
them (screenshots) before committing.

**Next:** playtest feedback from Lena, then the scope session (full feature
list) before building floor 2.

## Working with Lena

- Token-conscious: no sub-agents for core code, short replies, recommended effort is medium.
- Use her local AI `hermes-local` for bulk content (brainstorms, rooms, flavor text), never for code or sprites. Jobs are prompt files in `hermes/jobs/`, and she watches them in tmux.
- She wants every change live in her checkout with **no manual git steps from her**.

## Syncing to Lena's folder (`/home/lena/CardAdventures` on her desktop "cachyos")

Her machine can't reach GitHub, so after pushing your branch (her checkout
stays on `claude/project-thread-gzdiu9` and fast-forwards to it):

```
git bundle create /mnt/project-files/sync/repo.bundle origin/master <branch>
```
1. `device_commit_files` the bundle to `/home/lena/CardAdventures/claude-sync.bundle` with force (the tool can't write into `.git`).
2. Then in `device_bash`:
```
cd ~/mnt/CardAdventures && git fetch -q claude-sync.bundle "refs/remotes/origin/master:refs/remotes/origin/master" "refs/heads/<branch>:refs/remotes/origin/<branch>" && rm claude-sync.bundle && git merge -q --ff-only origin/<branch>
```

Removing the bundle needs `device_request_delete_permission` once per session. PR #2 (draft) holds the floor 1 groundwork; floor 1 itself is on branch
`claude/project-thread-sjfhgf` (its own draft PR, which includes #2).
