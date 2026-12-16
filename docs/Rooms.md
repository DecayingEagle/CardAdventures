# Making rooms

For now rooms are plain text files with the `.room` extension. They live in
`content/base/rooms/` (or `rooms/` inside a mod) and are picked up
automatically. A proper LDtk-based editor comes with the real dungeon
generator; this format stays for quick debug rooms.

```
name: Rock garden          shown in the HUD and debug menu
type: normal               start, normal, shop, treasure, secret, boss
enemies: loose_card, paper_cut
north: other_room_id       where the door on each side leads
---
#######D#######
#.....E.......#
#..R.......X..#
D......P......#
#.............#
#..R.....E....#
#.............#
#.............#
###############
```

Standard rooms are 15 x 9 tiles, like Isaac. The file name (without
`.room`) is the room id.

| Char | Tile |
|------|------|
| `#`  | wall |
| `.`  | floor |
| `R`  | rock (blocks movement and throws) |
| `X`  | secret rock: throw a card at it for gold or health |
| `D`  | door, must be on the edge; leads to the room named for that side |
| `E`  | enemy spawn; enemies from the `enemies:` list are assigned in order |
| `P`  | player start (used when you don't enter through a door) |
| `I`  | item slot: a pedestal in treasure, shop and secret rooms |

Doors open once every enemy in the room is beaten. Lines starting with
`--` above the `---` are comments. Other `key: value` lines are kept in
`room.meta` for mods to use.

Floor templates live in `content/base/rooms/<suit>/` with a `floor: <suit>`
(or `any`) header and a `type:`. They need a door centred on every side
(`D` at column 8 of rows 1 and 9, and at row 5 of columns 1 and 15); the
generator links the doors it needs and walls up the rest. Leave `enemies:`
out to get random picks from the floor's enemy pool.

Press F1 in game to jump to any room.
