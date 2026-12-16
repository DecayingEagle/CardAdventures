"""Generates the starting pixel art in assets/sprites/.

Run:  python3 tools/make_sprites.py
This was used to create the first set of sprites. After that the PNGs are
the source of truth: edit them in Aseprite/LibreSprite and don't re-run
this script unless you want to regenerate everything.

Style: Isaac-like chunky characters with dark outlines, card/casino theme,
pastel pink/purple palette. Characters are 24x24, tiles 32x32 (one tile of
the 640x360 grid), cards 48x66.
"""
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
from pixel import Canvas, OUT, sheet  # noqa: E402

ROOT = os.path.join(os.path.dirname(__file__), "..", "assets", "sprites")

# Palette -------------------------------------------------------------------
SKIN, SKIN_D = (255, 224, 206), (236, 182, 172)
HAIR, HAIR_L, HAIR_D = (232, 110, 170), (250, 160, 200), (184, 74, 138)
DRESS, DRESS_L, DRESS_D = (180, 142, 232), (206, 178, 246), (132, 98, 196)
EYE, WHITE = (40, 28, 60), (255, 255, 255)
BLUSH = (248, 150, 170)
CREAM, CREAM_D = (251, 244, 238), (222, 206, 214)
RED, BLACK = (217, 72, 107), (58, 47, 74)
GOLD, GOLD_L, GOLD_D = (242, 207, 122), (255, 236, 170), (196, 146, 66)
ROCK, ROCK_L, ROCK_D = (128, 112, 140), (166, 150, 182), (90, 76, 106)
SHARK, SHARK_L, SHARK_D = (140, 180, 240), (182, 210, 250), (96, 132, 200)
PAPER, PAPER_L, PAPER_D = (244, 150, 166), (252, 196, 206), (206, 104, 128)
FLOOR, FLOOR_2, FLOOR_P = (42, 33, 51), (49, 38, 60), (58, 45, 70)
WALL, WALL_L, WALL_D, MORTAR = (64, 47, 84), (88, 66, 112), (50, 36, 66), (36, 26, 48)


# Spades floors ("The Graveyard Shift") palette.
BONE, BONE_D, BONE_L = (236, 230, 222), (190, 178, 190), (255, 252, 246)
GRAVE, GRAVE_L, GRAVE_D = (96, 78, 124), (128, 108, 160), (66, 52, 90)
MOSS, MOSS_D = (128, 172, 118), (86, 128, 92)
GLOW = (255, 120, 190)
STEEL, STEEL_L, STEEL_D = (168, 170, 196), (210, 212, 230), (116, 116, 148)
DIRT, DIRT_D = (98, 70, 80), (72, 50, 62)


def save(img, name):
    path = os.path.join(ROOT, name)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path)
    print("wrote", os.path.relpath(path))


# Player ---------------------------------------------------------------------
def player_frame(bob, step, look):
    c = Canvas(24, 24)
    y0 = bob
    # Legs (drawn first so the dress overlaps them).
    left_leg = 1 if step == 1 else 0
    right_leg = 1 if step == 2 else 0
    c.rect(9, 20 + y0 - left_leg, 2, 3, SKIN)
    c.rect(13, 20 + y0 - right_leg, 2, 3, SKIN)
    c.rect(9, 22 + y0 - left_leg, 2, 1, DRESS_D)
    c.rect(13, 22 + y0 - right_leg, 2, 1, DRESS_D)
    # Dress: a little bell shape.
    c.poly([(9, 14 + y0), (15, 14 + y0), (17, 21 + y0), (7, 21 + y0)], DRESS)
    c.rect(6, 16 + y0, 2, 2, SKIN)   # hands
    c.rect(16, 16 + y0, 2, 2, SKIN)
    # Pigtails.
    c.ellipse(3.5, 10 + y0, 2.5, 3.5, HAIR)
    c.ellipse(20.5, 10 + y0, 2.5, 3.5, HAIR)
    # Head.
    c.ellipse(12, 9 + y0, 7.5, 7, SKIN)
    # Hair cap and bangs.
    for x in range(4, 20):
        for y in range(1, 9):
            dx, dy = (x + 0.5 - 12) / 8.2, (y + 0.5 - 8.5 - y0) / 7.6
            if dx * dx + dy * dy <= 1 and y + 0 <= 6 + y0 + (1 if x % 3 == 0 else 0):
                c.px(x, y + y0 - 0, HAIR)
    c.rect(4, 6 + y0, 2, 6, HAIR)
    c.rect(18, 6 + y0, 2, 6, HAIR)
    # Bow on top.
    c.poly([(9, 0 + y0), (12, 2 + y0), (9, 4 + y0)], DRESS_L)
    c.poly([(15, 0 + y0), (12, 2 + y0), (15, 4 + y0)], DRESS_L)
    c.px(12, 2 + y0, DRESS_D)
    c.outline()
    c.shade(HAIR, HAIR_L, HAIR_D)
    c.shade(DRESS, DRESS_L, DRESS_D)
    c.shade(SKIN, None, SKIN_D)
    # Face (after shading so it stays clean).
    ex = 8 + look
    for x in (ex, ex + 6):
        c.rect(x, 9 + y0, 2, 3, EYE)
        c.px(x, 9 + y0, WHITE)
    c.px(ex - 1, 12 + y0, BLUSH); c.px(ex, 12 + y0, BLUSH)
    c.px(ex + 7, 12 + y0, BLUSH); c.px(ex + 8, 12 + y0, BLUSH)
    c.px(ex + 3, 12 + y0, EYE); c.px(ex + 4, 12 + y0, EYE)
    return c


def make_player():
    idle = [player_frame(b, 0, 1) for b in (0, 0, 1, 1)]
    walk = [player_frame(b, s, 1) for b, s in ((0, 1), (1, 0), (0, 2), (1, 0))]
    save(sheet(idle + walk), "player.png")  # frames 1-4 idle, 5-8 walk


# Enemies ----------------------------------------------------------------------
SUIT_SMALL = {
    "hearts":   [".X.X.", "XXXXX", "XXXXX", ".XXX.", "..X.."],
    "diamonds": ["..X..", ".XXX.", "XXXXX", ".XXX.", "..X.."],
    "clubs":    [".XXX.", "XXXXX", "X.X.X", "..X..", ".XXX."],
    "spades":   ["..X..", ".XXX.", "XXXXX", "..X..", ".XXX."],
}


def loose_card_frame(f):
    c = Canvas(24, 24)
    hop = (0, -2, -3, -1)[f]
    tilt = (0, 1, 1, 0)[f]
    # Legs.
    c.rect(8, 20, 2, 3 + min(0, hop + 1), BLACK)
    c.rect(14, 20, 2, 3 + min(0, hop + 1), BLACK)
    c.round_rect(5 + tilt, 2 + hop, 14, 19, 2, CREAM)
    c.outline()
    c.shade(CREAM, None, CREAM_D)
    ox, oy = 5 + tilt, 2 + hop
    # Angry face.
    c.rect(ox + 3, oy + 6, 2, 2, EYE); c.rect(ox + 9, oy + 6, 2, 2, EYE)
    c.line(ox + 2, oy + 4, ox + 5, oy + 5, EYE); c.line(ox + 11, oy + 4, ox + 8, oy + 5, EYE)
    for i in range(5):
        c.px(ox + 4 + i, oy + 10 + (i % 2), EYE)
    c.stamp_grid(SUIT_SMALL["hearts"], ox + 5, oy + 12, {"X": RED})
    c.px(ox + 1, oy + 1, RED); c.px(ox + 12, oy + 16, RED)
    return c


def paper_cut_frame(f):
    c = Canvas(24, 24)
    wing = (-4, -1, 3, -1)[f]
    bob = (0, 1, 1, 0)[f]
    # Folded paper body (origami bird).
    c.poly([(3, 15 + bob), (12, 10 + bob), (21, 15 + bob), (12, 19 + bob)], PAPER)
    c.poly([(12, 14 + bob), (5, 15 + bob), (1, 5 + wing + bob), (9, 9 + wing // 2 + bob)], PAPER_L)
    c.poly([(12, 14 + bob), (19, 15 + bob), (23, 5 + wing + bob), (15, 9 + wing // 2 + bob)], PAPER_L)
    c.outline()
    c.shade(PAPER, None, PAPER_D)
    # Head on a folded neck, in front of the wing, with a sharp beak.
    c.poly([(16, 17 + bob), (19, 9 + bob), (21, 17 + bob)], PAPER)
    c.poly([(18, 9 + bob), (23, 11 + bob), (19, 12 + bob)], PAPER_D)
    c.px(19, 10 + bob, EYE)
    c.line(5, 16 + bob, 19, 16 + bob, PAPER_D)  # crease
    return c


def card_shark_frame(f):
    c = Canvas(24, 24)
    bob = (0, 1, 2, 1)[f]
    sway = (0, 1, 0, -1)[f]
    # Fin.
    c.poly([(9 + sway, 1 + bob), (15 + sway, 9 + bob), (7, 9 + bob)], SHARK)
    # Head.
    c.ellipse(12, 15 + bob, 10, 7, SHARK)
    c.ellipse(12, 18 + bob, 7, 3.5, WHITE)  # belly
    c.outline()
    c.shade(SHARK, SHARK_L, SHARK_D)
    # Eyes and teeth.
    c.rect(6, 12 + bob, 2, 2, EYE); c.rect(16, 12 + bob, 2, 2, EYE)
    c.line(5, 11 + bob, 8, 12 + bob, EYE); c.line(18, 11 + bob, 15, 12 + bob, EYE)
    c.line(6, 17 + bob, 18, 17 + bob, EYE)
    for x in range(7, 18, 2):
        c.px(x, 18 + bob, WHITE)
    # A card held in its mouth.
    c.rect(14, 15 + bob, 5, 7, CREAM)
    c.rect(15, 17 + bob, 3, 3, RED)
    c.line(14, 15 + bob, 18, 15 + bob, CREAM_D)
    return c


def lucky_chip_frame(f):
    c = Canvas(24, 24)
    squash = (0, 1, 0, -1)[f]
    c.ellipse(12, 13, 9 + squash * 0.5, 9 - squash * 0.5, GOLD)
    c.outline()
    c.shade(GOLD, GOLD_L, GOLD_D)
    # Chip notches.
    for (x, y) in ((11, 4), (12, 4), (11, 21), (12, 21), (3, 12), (3, 13), (20, 12), (20, 13)):
        c.px(x, y, WHITE)
    c.ellipse(12, 13, 5, 5, GOLD_D)
    # One big eye that blinks on the last frame.
    if f == 3:
        c.line(9, 13, 14, 13, EYE)
    else:
        c.ellipse(12, 13, 3, 3, WHITE)
        c.rect(12, 12, 2, 2, EYE)
    return c


def glow_eyes(c, x1, x2, y, h=2):
    for x in (x1, x2):
        c.rect(x, y, 2, h, GLOW)
        c.px(x, y, WHITE)


def lost_soul_frame(f):
    """A ghostly card drifting out of its grave."""
    c = Canvas(24, 24)
    bob = (0, -1, -2, -1)[f]
    c.round_rect(5, 2 + bob, 14, 14, 2, BONE)
    # Wavy ghost tail instead of legs.
    for x in range(5, 19):
        wave = 1 if (x + f) % 4 < 2 else 0
        c.rect(x, 16 + bob, 1, 3 + wave + (1 if x in (8, 9, 14, 15) else 0), BONE)
    c.outline()
    c.shade(BONE, BONE_L, BONE_D)
    glow_eyes(c, 8, 14, 7 + bob, 3)
    c.px(11, 13 + bob, EYE); c.px(12, 13 + bob, EYE)  # little "o" mouth
    c.stamp_grid(SUIT_SMALL["spades"], 10, 2 + bob, {"X": GRAVE})
    return c


def shovelhead_frame(f):
    """A gravedigger whose head is a spade-shaped shovel blade."""
    c = Canvas(24, 24)
    bob = (0, 0, 1, 1)[f]
    sway = (0, 1, 0, -1)[f]
    # Cloak.
    c.poly([(7, 11 + bob), (17, 11 + bob), (20 + sway, 23), (4 + sway, 23)], GRAVE)
    # Spade blade head.
    c.poly([(12, 0 + bob), (19, 7 + bob), (16, 11 + bob), (8, 11 + bob), (5, 7 + bob)], STEEL)
    c.rect(11, 11 + bob, 2, 2, DIRT)  # neck = shovel shaft
    c.outline()
    c.shade(STEEL, STEEL_L, STEEL_D)
    c.shade(GRAVE, GRAVE_L, GRAVE_D)
    glow_eyes(c, 9, 13, 6 + bob)
    for x in range(5, 20, 3):  # moss on the hem
        c.px(x + sway, 22, MOSS); c.px(x + 1 + sway, 22, MOSS_D)
    c.rect(4 + sway, 15 + bob, 2, 2, BONE)  # hands
    c.rect(18 + sway, 15 + bob, 2, 2, BONE)
    return c


def shovelhead_burrow_frame(f):
    c = Canvas(24, 24)
    c.ellipse(12, 20, 9, 4, DIRT)
    c.poly([(12, 11 + f), (16, 15 + f), (8, 15 + f)], STEEL)  # blade tip poking out
    c.outline()
    c.shade(DIRT, None, DIRT_D)
    for (x, y) in ((6, 19), (15, 18), (18, 20), (9, 21)):
        c.px(x, y, DIRT_D)
    return c


def tombstone_frame(f):
    """A card-shaped headstone with glowing eyes in the engraving."""
    c = Canvas(24, 24)
    c.round_rect(5, 3, 14, 19, 5, GRAVE_L)
    c.rect(3, 20, 18, 3, GRAVE)
    c.outline()
    c.shade(GRAVE_L, BONE_D, GRAVE)
    c.stamp_grid(SUIT_SMALL["spades"], 10, 6, {"X": GRAVE_D})
    glow = GLOW if f in (1, 2) else (200, 90, 150)
    c.rect(8, 13, 2, 2, glow); c.rect(14, 13, 2, 2, glow)
    c.line(9, 17, 14, 17, GRAVE_D)
    for x in range(3, 21, 2):
        c.px(x, 20, MOSS)
    c.px(4, 19, MOSS); c.px(19, 19, MOSS_D)
    if f in (1, 2):  # a wisp rising
        c.px(18, 4 - f, BONE_L); c.px(19, 3 - f, BONE_D)
    return c


def doomsday_clock_frame(f):
    """A funeral pocket watch; its spade-tipped hand sweeps round."""
    c = Canvas(24, 24)
    c.ellipse(12, 3, 3, 2.5, STEEL)  # winding crown
    c.ellipse(12, 13, 9.5, 9.5, GRAVE)
    c.ellipse(12, 13, 7.5, 7.5, BONE)
    c.rect(8, 22, 2, 2, GRAVE_D); c.rect(14, 22, 2, 2, GRAVE_D)  # feet
    c.outline()
    c.shade(GRAVE, GRAVE_L, GRAVE_D)
    for (x, y) in ((12, 6), (19, 13), (12, 20), (5, 13)):
        c.px(x, y, GRAVE_D)
    # Angry brows and glowing eyes.
    c.line(7, 8, 10, 9, EYE); c.line(17, 8, 14, 9, EYE)
    c.rect(8, 10, 2, 2, GLOW); c.rect(14, 10, 2, 2, GLOW)
    # Sweeping hand.
    end = ((12, 14), (16, 15), (12, 18), (8, 15))[f]
    c.line(12, 14, end[0], end[1], EYE)
    c.px(12, 14, GLOW)
    return c


def tomb_grub_frame(f):
    """A pale grave grub chewing through an old card."""
    c = Canvas(24, 24)
    for i in range(6):
        x = 4 + i * 3
        y = 16 + ((i + f) % 2)
        c.ellipse(x, y, 3, 3.5 - i * 0.2, BONE)
    c.ellipse(20, 14, 3.5, 3.5, BONE)  # head
    c.outline()
    c.shade(BONE, BONE_L, BONE_D)
    for i in range(1, 6):
        c.line(4 + i * 3 - 1, 14 + ((i + f) % 2), 4 + i * 3 - 1, 18 + ((i + f) % 2), GRAVE_L)
    c.px(21, 13, GLOW); c.px(22, 15, EYE)
    # Card scrap on its back.
    c.rect(7, 9 + (f % 2), 6, 5, BONE_L)
    c.px(9, 11 + (f % 2), GRAVE); c.px(10, 11 + (f % 2), GRAVE)
    c.line(7, 9 + (f % 2), 12, 9 + (f % 2), BONE_D)
    return c


def coffin_ace_frame(f):
    """The Ace of Spades in its coffin, peeking out."""
    c = Canvas(24, 24)
    pts = [(8, 1), (16, 1), (19, 7), (16, 23), (8, 23), (5, 7)]
    c.poly(pts, GRAVE_D)
    c.outline()
    c.poly([(9, 3), (15, 3), (17, 7), (15, 21), (9, 21), (7, 7)], GRAVE)
    c.shade(GRAVE, GRAVE_L, GRAVE_D)
    c.stamp_grid(GLYPHS["A"], 9, 5, {"X": BONE})
    c.stamp_grid(SUIT_SMALL["spades"], 11, 12, {"X": BONE})
    if f in (1, 2):  # lid slides open; eyes peek out of the dark
        c.rect(5, 9, 3, 6, (20, 12, 26))
        c.px(6, 11, GLOW); c.px(6, 12, GLOW)
        c.px(7, 10, BONE_D)
    return c


def make_enemies_spades():
    for name, fn in (("lost_soul", lost_soul_frame), ("shovelhead", shovelhead_frame),
                     ("tombstone_effigy", tombstone_frame), ("doomsday_clock", doomsday_clock_frame),
                     ("tomb_grub", tomb_grub_frame), ("coffin_ace", coffin_ace_frame)):
        save(sheet([fn(i) for i in range(4)]), "enemies/spades/%s.png" % name)
    save(sheet([shovelhead_burrow_frame(i) for i in range(2)]), "enemies/spades/shovelhead_burrow.png")


def make_enemies():
    save(sheet([loose_card_frame(i) for i in range(4)]), "enemies/loose_card.png")
    save(sheet([paper_cut_frame(i) for i in range(4)]), "enemies/paper_cut.png")
    save(sheet([card_shark_frame(i) for i in range(4)]), "enemies/card_shark.png")
    chip = sheet([lucky_chip_frame(i) for i in range(4)])
    path = os.path.join(ROOT, "..", "..", "mods", "example", "sprites", "lucky_chip.png")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    chip.save(path)
    print("wrote", os.path.relpath(path))


# Tiles ----------------------------------------------------------------------
def floor_tile(seed):
    rnd = random.Random(seed)
    c = Canvas(32, 32)
    c.rect(0, 0, 32, 32, FLOOR)
    # Casino carpet: a faint diamond lattice.
    for i in range(32):
        for d in (i, 31 - i):
            if (i // 2) % 2 == 0:
                c.px(i, d, FLOOR_2)
    for (x, y) in ((15, 15), (16, 15), (15, 16), (16, 16), (0, 0), (31, 31), (0, 31), (31, 0)):
        c.px(x, y, FLOOR_P)
    for _ in range(10):
        c.px(rnd.randrange(32), rnd.randrange(32), FLOOR_P)
    if seed == 2:  # a spilled-drink stain
        c.ellipse(11, 20, 6, 3.5, (52, 36, 60))
        c.ellipse(9, 19, 2.5, 1.5, (60, 42, 70))
    if seed == 3:  # a lost poker chip
        c.ellipse(22, 9, 2.5, 2.5, (110, 70, 110))
        c.px(22, 7, (150, 110, 150)); c.px(22, 11, (150, 110, 150))
    return c


def wall_tile():
    c = Canvas(32, 32)
    c.rect(0, 0, 32, 32, MORTAR)
    for row in range(4):
        off = 0 if row % 2 == 0 else 8
        for col in range(-1, 3):
            x = col * 16 + off
            c.rect(x + 1, row * 8 + 1, 14, 6, WALL)
            c.rect(x + 1, row * 8 + 1, 14, 1, WALL_L)
            c.rect(x + 1, row * 8 + 6, 14, 1, WALL_D)
    return c


def rock(seed, secret=False):
    rnd = random.Random(seed)
    c = Canvas(32, 32)
    c.ellipse(16, 18, 12.5, 10, ROCK)
    c.ellipse(11 + rnd.randrange(3), 13, 7, 6, ROCK)
    c.ellipse(21 - rnd.randrange(3), 15, 6, 6, ROCK)
    c.outline()
    c.shade(ROCK, ROCK_L, ROCK_D)
    c.ellipse(11, 12, 3, 1.5, ROCK_L)
    # Cracks.
    x, y = 18 + rnd.randrange(3), 11
    for _ in range(5):
        c.px(x, y, ROCK_D)
        x += rnd.choice((-1, 0, 1)); y += 1
    if secret:
        x, y = 13, 14
        for _ in range(9):
            c.px(x, y, GOLD); c.px(x + 1, y, GOLD_D)
            x += rnd.choice((0, 1)); y += 1
        c.px(20, 13, GOLD_L); c.px(19, 13, GOLD); c.px(21, 13, GOLD); c.px(20, 12, GOLD); c.px(20, 14, GOLD)
    return c


def door(open_):
    """Door in a north wall (rotated in-game for the other sides)."""
    c = wall_tile()
    # Stone frame.
    c.round_rect(4, 2, 24, 30, 6, (110, 92, 130))
    c.round_rect(6, 4, 20, 28, 5, (10, 6, 14) if open_ else (96, 58, 88))
    if open_:
        c.rect(7, 24, 18, 8, (24, 16, 30))
    else:
        for x in (9, 14, 19, 23):
            c.rect(x, 6, 2, 26, (60, 36, 58))
        # Pink spade lock.
        c.stamp_grid(SUIT_SMALL["spades"], 14, 14, {"X": HAIR})
        c.px(16, 19, HAIR)
    c.rect(4, 2, 24, 1, (140, 120, 160))
    return c


def make_tiles():
    save(sheet([floor_tile(i) for i in range(4)]), "tiles/floor.png")
    save(wall_tile().img, "tiles/wall.png")
    save(sheet([rock(i) for i in range(3)]), "tiles/rock.png")
    save(sheet([rock(10 + i, secret=True) for i in range(2)]), "tiles/secret.png")
    save(sheet([door(False), door(True)]), "tiles/door.png")  # closed, open


# Cards ----------------------------------------------------------------------
SUIT_BIG = {
    "hearts": [
        "..XXX...XXX..", ".XXXXX.XXXXX.", "XXXXXXXXXXXXX", "XXXXXXXXXXXXX", "XXXXXXXXXXXXX",
        ".XXXXXXXXXXX.", "..XXXXXXXXX..", "...XXXXXXX...", "....XXXXX....", ".....XXX.....", "......X......"],
    "diamonds": [
        "......X......", ".....XXX.....", "....XXXXX....", "...XXXXXXX...", "..XXXXXXXXX..",
        ".XXXXXXXXXXX.", "..XXXXXXXXX..", "...XXXXXXX...", "....XXXXX....", ".....XXX.....", "......X......"],
    "clubs": [
        ".....XXX.....", "....XXXXX....", "....XXXXX....", "..XX.XXX.XX..", ".XXXXXXXXXXX.",
        "XXXXXXXXXXXXX", "XXXXXXXXXXXXX", ".XXX.XXX.XXX.", "......X......", ".....XXX.....", "....XXXXX...."],
    "spades": [
        "......X......", ".....XXX.....", "....XXXXX....", "...XXXXXXX...", "..XXXXXXXXX..",
        ".XXXXXXXXXXX.", "XXXXXXXXXXXXX", "XXXXXXXXXXXXX", ".XXX.XXX.XXX.", ".....XXX.....", "....XXXXX...."],
}

GLYPHS = {
    "0": ["XXX", "X.X", "X.X", "X.X", "XXX"], "1": [".X.", "XX.", ".X.", ".X.", "XXX"],
    "2": ["XXX", "..X", "XXX", "X..", "XXX"], "3": ["XXX", "..X", ".XX", "..X", "XXX"],
    "4": ["X.X", "X.X", "XXX", "..X", "..X"], "5": ["XXX", "X..", "XXX", "..X", "XXX"],
    "6": ["XXX", "X..", "XXX", "X.X", "XXX"], "7": ["XXX", "..X", ".X.", ".X.", ".X."],
    "8": ["XXX", "X.X", "XXX", "X.X", "XXX"], "9": ["XXX", "X.X", "XXX", "..X", "XXX"],
    "J": ["..X", "..X", "..X", "X.X", "XXX"], "Q": ["XXX", "X.X", "X.X", "XX.", ".XX"],
    "K": ["X.X", "XX.", "X..", "XX.", "X.X"], "A": [".X.", "X.X", "XXX", "X.X", "X.X"],
}

CROWN = ["X..X..X", "XX.X.XX", "XXXXXXX", "XXXXXXX"]


def card_face():
    c = Canvas(48, 66)
    c.round_rect(1, 1, 46, 64, 4, CREAM)
    c.outline()
    c.shade(CREAM, WHITE, CREAM_D)
    # Inner border line.
    for x in range(5, 43):
        c.px(x, 4, (236, 222, 230)); c.px(x, 61, (236, 222, 230))
    for y in range(5, 61):
        c.px(4, y, (236, 222, 230)); c.px(43, y, (236, 222, 230))
    return c


def card_back():
    c = Canvas(48, 66)
    c.round_rect(1, 1, 46, 64, 4, HAIR)
    c.outline()
    for y in range(5, 61):
        for x in range(5, 43):
            if ((x + y) // 3) % 2 == 0 and ((x - y) // 3) % 2 == 0:
                c.px(x, y, HAIR_L)
            else:
                c.px(x, y, HAIR_D)
    c.stamp_grid(SUIT_BIG["spades"], 17, 27, {"X": CREAM})
    return c


def glyph_sheet():
    """White glyphs (tinted in-game): ranks, small and big suits, crown."""
    order = ["2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"]
    cells = []
    for r in order:
        c = Canvas(8, 5)
        if r == "10":
            c.stamp_grid(GLYPHS["1"], 0, 0, {"X": WHITE})
            c.stamp_grid(GLYPHS["0"], 4, 0, {"X": WHITE})
        else:
            c.stamp_grid(GLYPHS[r], 0, 0, {"X": WHITE})
        cells.append(c)
    save(sheet(cells), "cards/ranks.png")            # 8x5 cells, ranks 2..A
    small = []
    big = []
    for s in ("spades", "hearts", "clubs", "diamonds"):
        a = Canvas(5, 5); a.stamp_grid(SUIT_SMALL[s], 0, 0, {"X": WHITE}); small.append(a)
        b = Canvas(13, 11); b.stamp_grid(SUIT_BIG[s], 0, 0, {"X": WHITE}); big.append(b)
    save(sheet(small), "cards/suits_small.png")     # 5x5 cells
    save(sheet(big), "cards/suits_big.png")         # 13x11 cells
    crown = Canvas(7, 4); crown.stamp_grid(CROWN, 0, 0, {"X": WHITE})
    save(crown.img, "cards/crown.png")


def thrown_card():
    frames = []
    for w in (10, 6, 2, 6):
        c = Canvas(12, 14)
        x = (12 - w) // 2
        c.rect(x, 1, w, 12, HAIR)
        if w > 2:
            c.rect(x + 1, 2, w - 2, 10, HAIR_L)
        c.outline()
        frames.append(c)
    save(sheet(frames), "cards/thrown.png")


def make_cards():
    save(card_face().img, "cards/face.png")
    save(card_back().img, "cards/back.png")
    glyph_sheet()
    thrown_card()


if __name__ == "__main__":
    make_player()
    make_enemies()
    make_enemies_spades()
    make_tiles()
    make_cards()
