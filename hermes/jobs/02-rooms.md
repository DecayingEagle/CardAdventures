Answer in plain text only. Do not run tools, do not read or edit any files.

You are designing room layouts for "CardAdventures", a top-down roguelike like The Binding of Isaac. This floor is "The Graveyard Shift": a haunted card-themed cemetery (headstones, open graves, crypts, lanterns, mausoleums).

Every room is a 15 x 9 grid of characters. Use ONLY these characters:
#  wall (the whole outer border is wall except the four doors)
.  floor
R  rock / headstone (blocks walking and thrown cards)
X  secret rock (breakable, hides gold; use 0-2 per room, never next to a door)
E  enemy spawn (2 to 5 per room)
D  door

Hard rules (a room that breaks one is thrown away):
1. Exactly 9 rows, each exactly 15 characters.
2. Row 1 and row 9 are "#######D#######". Rows 2-8 start and end with "#", except row 5 which starts and ends with "D" (doors centred on all four sides).
3. The tile just inside each door must be "." and every floor tile must be reachable from every door.
4. No E within 2 steps of a door.

Make 30 different normal rooms. Vary them: open arenas, rows of headstones, a crypt in the middle, narrow paths, symmetric and asymmetric, corners blocked. Give each a short spooky name that fits a cemetery run by a card casino ("Mourners' Path", "Bone Orchard").

Write each room exactly like this, with nothing else between rooms:

name: <room name>
type: normal
floor: spades
---
<the 9 rows>

