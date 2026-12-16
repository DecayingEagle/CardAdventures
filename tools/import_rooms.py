"""Checks room templates Hermes wrote (hermes/out/02-rooms.md) and saves the
valid ones to content/base/rooms/spades/hermes_NN.room.

  python3 tools/import_rooms.py [hermes/out/02-rooms.md]

A room is kept only if it is 15x9, uses known tiles, has the four centred
doors, floor inside each door, 2-5 enemies away from doors, and every floor
tile can be reached.
"""
import os
import re
import sys

ROOT = os.path.join(os.path.dirname(__file__), "..")
SRC = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "hermes", "out", "02-rooms.md")
DST = os.path.join(ROOT, "content", "base", "rooms", "spades")
DOORS = [(7, 0), (7, 8), (0, 4), (14, 4)]
INSIDE = [(7, 1), (7, 7), (1, 4), (13, 4)]


def check(rows):
    if len(rows) != 9 or any(len(r) != 15 for r in rows):
        return "not 15x9"
    if any(set(r) - set("#.RXED") for r in rows):
        return "unknown tile"
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            edge = x in (0, 14) or y in (0, 8)
            if edge != (ch in "#D") and not (edge and ch == "#"):
                return "bad border at %d,%d" % (x, y)
            if ch == "D" and (x, y) not in DOORS:
                return "door off centre"
    if any(rows[y][x] != "D" for x, y in DOORS):
        return "missing door"
    if any(rows[y][x] != "." for x, y in INSIDE):
        return "door blocked"
    enemies = [(x, y) for y, r in enumerate(rows) for x, ch in enumerate(r) if ch == "E"]
    if not 2 <= len(enemies) <= 5:
        return "%d enemies" % len(enemies)
    if any(abs(x - dx) + abs(y - dy) <= 2 for x, y in enemies for dx, dy in DOORS):
        return "enemy next to a door"
    walk = {(x, y) for y, r in enumerate(rows) for x, ch in enumerate(r) if ch in ".E"}
    seen, todo = set(), [INSIDE[0]]
    while todo:
        p = todo.pop()
        if p in seen or p not in walk:
            continue
        seen.add(p)
        todo += [(p[0] + 1, p[1]), (p[0] - 1, p[1]), (p[0], p[1] + 1), (p[0], p[1] - 1)]
    if seen != walk:
        return "unreachable floor"
    return None


def main():
    text = open(SRC, encoding="utf-8").read()
    blocks = re.findall(r"name:\s*(.+?)\s*\n.*?---\s*\n((?:\s*[#.RXED]{10,}\s*\n?){9})", text, re.S)
    kept = 0
    for i, (name, grid) in enumerate(blocks, 1):
        rows = [r.strip() for r in grid.strip().splitlines()]
        err = check(rows)
        if err:
            print("skip %-28s %s" % (name[:28], err))
            continue
        kept += 1
        path = os.path.join(DST, "hermes_%02d.room" % kept)
        with open(path, "w", encoding="utf-8") as f:
            f.write("name: %s\ntype: normal\nfloor: spades\n---\n%s\n" % (name.strip(), "\n".join(rows)))
    print("kept %d of %d rooms" % (kept, len(blocks)))


if __name__ == "__main__":
    main()
