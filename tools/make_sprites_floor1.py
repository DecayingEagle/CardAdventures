"""Floor 1 sprites: item icons, pickups, door variants and the Jack of Spades.

Run:  python3 tools/make_sprites_floor1.py
Like make_sprites.py, the PNGs are the source of truth once made. Item icons
are 16x16, tiles 32x32, the Jack is 30x30 (drawn 2x in battle).
"""
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from pixel import Canvas, sheet  # noqa: E402
from make_sprites import (  # noqa: E402
    save, wall_tile, door, glow_eyes, SUIT_SMALL, GLYPHS,
    BONE, BONE_D, BONE_L, GRAVE, GRAVE_L, GRAVE_D, MOSS, MOSS_D, GLOW, STEEL, STEEL_L, STEEL_D,
    DIRT, DIRT_D, GOLD, GOLD_L, GOLD_D, CREAM, CREAM_D, BLACK, RED, HAIR, HAIR_L, HAIR_D,
    DRESS, DRESS_L, DRESS_D, WHITE, EYE, ROCK, ROCK_L, ROCK_D, MORTAR,
)

WOOD, WOOD_L, WOOD_D = (150, 98, 92), (182, 128, 114), (110, 68, 72)
FLAME, FLAME_L = (255, 150, 205), (255, 220, 240)
LEAF, LEAF_D = (112, 170, 120), (76, 122, 92)
INK = (40, 28, 56)


def icon():
    return Canvas(16, 16)


def mini_card(c, x, y, face, glyph, color):
    c.round_rect(x, y, 7, 10, 1, face)
    c.stamp_grid(GLYPHS[glyph], x + 1, y + 1, {"X": color}) if glyph in GLYPHS else None


def dead_mans_hand():
    c = icon()
    c.poly([(2, 4), (8, 2), (10, 13), (4, 15)], CREAM)
    c.poly([(7, 3), (13, 2), (14, 13), (8, 14)], CREAM)
    c.outline()
    c.shade(CREAM, None, CREAM_D)
    c.stamp_grid(GLYPHS["A"], 4, 5, {"X": INK})
    c.stamp_grid(GLYPHS["8"], 9, 4, {"X": INK})
    c.stamp_grid(SUIT_SMALL["spades"], 9, 9, {"X": INK})
    return c


def knucklebones():
    c = icon()
    for (x, y) in ((2, 3), (8, 8)):
        c.rect(x + 1, y + 1, 5, 3, BONE)
        c.ellipse(x + 1, y + 1, 1.6, 1.6, BONE); c.ellipse(x + 6, y + 1, 1.6, 1.6, BONE)
        c.ellipse(x + 1, y + 4, 1.6, 1.6, BONE); c.ellipse(x + 6, y + 4, 1.6, 1.6, BONE)
    c.outline()
    c.shade(BONE, BONE_L, BONE_D)
    return c


def black_lily():
    c = icon()
    c.line(8, 9, 8, 15, LEAF_D)
    c.poly([(8, 13), (12, 10), (11, 13)], LEAF)
    for pts in ([(8, 9), (3, 3), (6, 8)], [(8, 9), (13, 3), (10, 8)], [(8, 9), (7, 1), (9, 1)],
                [(8, 10), (4, 9), (6, 6)], [(8, 10), (12, 9), (10, 6)]):
        c.poly(pts, GRAVE)
    c.outline()
    c.px(8, 7, GLOW); c.px(7, 6, GLOW); c.px(9, 6, GLOW)
    c.px(5, 5, GRAVE_L); c.px(11, 5, GRAVE_L); c.px(8, 3, GRAVE_L)
    return c


def grave_dirt():
    c = icon()
    c.ellipse(8, 11, 7, 4.5, DIRT)
    c.ellipse(8, 8, 4, 3, DIRT)
    c.outline()
    c.shade(DIRT, None, DIRT_D)
    for x, y in ((5, 9), (9, 7), (11, 11), (6, 12)):
        c.px(x, y, DIRT_D)
    c.px(10, 10, BONE); c.px(11, 10, BONE)  # a little bone sticking out
    c.px(4, 11, MOSS)
    return c


def undertakers_ledger():
    c = icon()
    c.rect(2, 2, 12, 13, GRAVE_D)
    c.rect(3, 13, 11, 2, CREAM)
    c.outline()
    c.rect(2, 2, 1, 13, BLACK)
    c.stamp_grid(SUIT_SMALL["spades"], 7, 5, {"X": GOLD})
    c.rect(5, 11, 7, 1, GOLD_D)
    return c


def ghost_candle():
    c = icon()
    c.rect(5, 8, 6, 7, BONE)
    c.px(5, 9, BONE_D); c.px(10, 10, BONE_D)
    c.ellipse(8, 5, 2.6, 3.6, FLAME)
    c.outline()
    c.shade(BONE, BONE_L, BONE_D)
    c.ellipse(8, 5.5, 1.2, 2, FLAME_L)
    c.px(7, 4, EYE); c.px(9, 4, EYE)  # the flame has a face
    c.rect(4, 14, 8, 1, BONE_D)
    return c


def coffin_nail():
    c = icon()
    c.rect(3, 2, 10, 3, STEEL)
    c.poly([(6, 5), (10, 5), (9, 13), (8, 15), (7, 13)], STEEL)
    c.outline()
    c.shade(STEEL, STEEL_L, STEEL_D)
    c.px(9, 9, (150, 96, 96)); c.px(7, 11, (150, 96, 96))  # rust
    return c


def night_lantern():
    c = icon()
    c.rect(4, 5, 8, 9, STEEL_D)
    c.rect(6, 2, 4, 3, STEEL_D)
    c.outline()
    c.rect(5, 6, 6, 7, FLAME)
    c.ellipse(8, 10, 1.6, 2.4, FLAME_L)
    c.rect(4, 5, 8, 1, STEEL); c.rect(4, 13, 8, 1, STEEL)
    c.rect(7, 6, 1, 7, STEEL_D)
    return c


def gravediggers_shovel():
    c = icon()
    c.line(3, 2, 9, 8, WOOD)
    c.line(4, 2, 10, 8, WOOD)
    c.rect(2, 1, 3, 2, WOOD_D)
    c.poly([(9, 7), (14, 10), (13, 15), (8, 14), (7, 10)], STEEL)
    c.outline()
    c.shade(STEEL, STEEL_L, STEEL_D)
    c.px(11, 12, DIRT); c.px(12, 13, DIRT)
    return c


def stopped_watch():
    c = icon()
    c.ellipse(8, 9, 6, 6, GOLD)
    c.rect(7, 1, 2, 2, GOLD)
    c.outline()
    c.ellipse(8, 9, 4.6, 4.6, CREAM)
    c.shade(GOLD, GOLD_L, GOLD_D)
    c.line(8, 9, 8, 6, INK); c.line(8, 9, 10, 9, INK)  # stuck at a quarter past
    c.line(5, 12, 7, 10, CREAM_D)  # cracked glass
    c.px(11, 6, CREAM_D)
    return c


def funeral_bell():
    c = icon()
    c.poly([(5, 4), (11, 4), (13, 12), (3, 12)], BONE_D)
    c.ellipse(8, 4, 3, 2.5, BONE_D)
    c.rect(2, 12, 12, 2, BONE_D)
    c.rect(7, 1, 2, 2, BONE_D)
    c.outline()
    c.shade(BONE_D, BONE, GRAVE_L)
    c.rect(7, 14, 2, 2, GRAVE)
    c.stamp_grid(SUIT_SMALL["spades"], 6, 7, {"X": GRAVE_D})
    return c


def omen():
    c = icon()
    c.round_rect(3, 1, 10, 14, 1, DRESS_D)
    c.outline()
    c.round_rect(4, 2, 8, 12, 1, DRESS)
    c.rect(5, 3, 6, 10, GRAVE_D)
    c.ellipse(8, 8, 2.6, 1.6, CREAM)  # an eye
    c.px(8, 8, GLOW); c.px(7, 8, INK)
    c.px(8, 4, GOLD); c.px(8, 12, GOLD); c.px(5, 8, GOLD); c.px(10, 8, GOLD)
    return c


def key():
    c = icon()
    c.ellipse(5, 5, 3.6, 3.6, GOLD)
    c.rect(7, 7, 2, 2, GOLD)
    c.line(8, 8, 13, 13, GOLD)
    c.line(9, 8, 14, 13, GOLD)
    c.rect(11, 12, 2, 3, GOLD); c.rect(13, 10, 2, 2, GOLD)
    c.outline()
    c.shade(GOLD, GOLD_L, GOLD_D)
    c.stamp_grid(SUIT_SMALL["spades"], 3, 3, {"X": INK})
    return c


def wreath():
    c = icon()
    c.ellipse(8, 8, 7, 7, LEAF)
    c.outline()
    c.ellipse(8, 8, 3.5, 3.5, (0, 0, 0, 0))
    c.shade(LEAF, None, LEAF_D)
    for x, y in ((3, 5), (12, 6), (8, 2), (5, 12), (11, 12)):
        c.rect(x, y, 2, 2, HAIR); c.px(x, y, HAIR_L)
    c.ellipse(8, 8, 3.5, 3.5, (0, 0, 0, 0))
    return c


def card_pack():
    c = icon()
    c.round_rect(2, 1, 12, 14, 1, DRESS_D)
    c.outline()
    c.rect(3, 2, 10, 2, DRESS_L)  # crimped top
    for x in range(3, 13, 2):
        c.px(x, 2, DRESS_D)
    c.rect(3, 5, 10, 8, CREAM)
    c.stamp_grid(SUIT_SMALL["spades"], 6, 7, {"X": INK})
    c.rect(3, 13, 10, 1, DRESS_L)
    return c


def grave_goods():
    c = icon()
    for (x, y) in ((4, 11), (10, 11), (7, 8), (7, 12)):
        c.ellipse(x, y, 3.2, 2.2, GOLD)
    c.outline()
    c.shade(GOLD, GOLD_L, GOLD_D)
    c.px(7, 7, GOLD_L)
    return c


def pedestal():
    c = Canvas(32, 32)
    c.rect(9, 16, 14, 12, GRAVE)
    c.rect(7, 13, 18, 4, GRAVE_L)
    c.rect(6, 27, 20, 4, GRAVE_D)
    c.outline()
    c.shade(GRAVE, GRAVE_L, GRAVE_D)
    c.stamp_grid(SUIT_SMALL["spades"], 14, 20, {"X": GRAVE_D})
    c.rect(9, 17, 1, 9, (82, 66, 104))
    c.px(22, 25, MOSS); c.px(21, 26, MOSS_D); c.px(10, 28, MOSS)
    return c


# Doors ------------------------------------------------------------------------
def door_locked(open_):
    c = door(open_)
    if not open_:
        c.rect(6, 12, 20, 3, STEEL_D)  # chained shut
        c.rect(6, 12, 20, 1, STEEL)
        c.rect(12, 14, 8, 8, GOLD)
        c.rect(13, 15, 6, 6, GOLD_D)
        c.rect(15, 16, 2, 3, INK)
        c.round_rect(13, 10, 6, 5, 2, GOLD)
        c.rect(15, 12, 2, 2, (0, 0, 0, 0))
    return c


def door_boss(open_):
    c = door(open_)
    # Bone frame with a skull keystone.
    for y in range(4, 32, 3):
        c.rect(3, y, 2, 2, BONE); c.rect(27, y, 2, 2, BONE)
    c.round_rect(12, 0, 8, 6, 2, BONE)
    c.px(14, 2, INK); c.px(17, 2, INK); c.rect(15, 4, 2, 1, BONE_D)
    if not open_:
        c.round_rect(6, 4, 20, 28, 5, (80, 30, 56))
        c.stamp_grid(SUIT_SMALL["spades"], 14, 14, {"X": GLOW})
        c.px(16, 19, GLOW)
        for x in (9, 14, 19, 23):
            c.rect(x, 6, 1, 26, (60, 22, 44))
    else:
        c.rect(7, 22, 18, 10, (40, 8, 24))
    return c


def cracked_wall():
    c = wall_tile()
    pts = [(16, 8), (15, 12), (17, 15), (14, 19), (16, 23), (15, 27)]
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        c.line(x0, y0, x1, y1, (16, 10, 22))
        c.line(x0 + 1, y0, x1 + 1, y1, MORTAR)
    c.line(17, 15, 22, 17, (16, 10, 22))
    c.line(14, 19, 9, 21, (16, 10, 22))
    c.line(16, 23, 20, 26, (16, 10, 22))
    for x, y in ((17, 12), (15, 18), (12, 20), (20, 16), (16, 25)):
        c.px(x, y, GOLD_D)  # light leaking through
    return c


# The Jack of Spades -------------------------------------------------------------
def jack_frame(f):
    """The House's gravedigger: a tall card-coat, Jack's cap, lantern and shovel."""
    c = Canvas(30, 30)
    bob = (0, 0, 1, 1)[f]
    swing = (-1, 0, 1, 0)[f]
    # Shovel behind him (right hand).
    c.line(24, 6 + bob, 24, 27, WOOD)
    c.poly([(21, 24), (27, 24), (27, 28), (24, 30), (21, 28)], STEEL)
    # Coat: a long card with a cape hem.
    c.poly([(9, 12 + bob), (21, 12 + bob), (23, 29), (7, 29)], GRAVE_D)
    c.rect(11, 13 + bob, 8, 15, CREAM)  # the card face on his chest
    # Head: pale mask face with a cap.
    c.ellipse(15, 8 + bob, 5, 5, BONE)
    c.poly([(8, 5 + bob), (22, 5 + bob), (20, 1 + bob), (12, 0 + bob)], RED)  # Jack's cap
    c.poly([(19, 1 + bob), (25, -1 + bob), (21, 3 + bob)], HAIR)  # feather
    # Arms.
    c.rect(22, 14 + bob, 3, 3, BONE)  # hand on shovel
    c.line(8, 14 + bob, 5 + swing, 18 + bob, GRAVE_D)
    c.line(9, 14 + bob, 6 + swing, 18 + bob, GRAVE_D)
    # Lantern in the left hand, swinging.
    lx = 3 + swing
    c.line(lx + 2, 18 + bob, lx + 2, 19 + bob, STEEL_D)
    c.rect(lx, 20 + bob, 5, 6, STEEL_D)
    c.outline()
    c.shade(GRAVE_D, GRAVE, None)
    c.shade(BONE, BONE_L, BONE_D)
    c.shade(STEEL, STEEL_L, STEEL_D)
    c.shade(RED, None, (170, 50, 84))
    c.rect(lx + 1, 21 + bob, 3, 4, FLAME if f % 2 else FLAME_L)
    # Face: hollow eyes with a pink glow and a stitched smile.
    glow_eyes(c, 12, 16, 7 + bob, 2)
    for x in range(13, 18, 2):
        c.px(x, 11 + bob, INK)
    c.rect(13, 10 + bob, 5, 1, BONE_D)
    # J and spade on the card coat.
    c.stamp_grid(GLYPHS["J"], 12, 15 + bob, {"X": INK})
    c.stamp_grid(SUIT_SMALL["spades"], 13, 21 + bob, {"X": INK})
    for x in range(8, 23, 3):  # dirt on the hem
        c.px(x, 28, DIRT); c.px(x + 1, 28, DIRT_D)
    return c


ITEMS = {
    "dead_mans_hand": dead_mans_hand, "knucklebones": knucklebones, "black_lily": black_lily,
    "grave_dirt": grave_dirt, "undertakers_ledger": undertakers_ledger, "ghost_candle": ghost_candle,
    "coffin_nail": coffin_nail, "night_lantern": night_lantern,
    "gravediggers_shovel": gravediggers_shovel, "stopped_watch": stopped_watch,
    "funeral_bell": funeral_bell, "omen": omen, "key": key, "wreath": wreath,
    "card_pack": card_pack, "grave_goods": grave_goods,
}

if __name__ == "__main__":
    for name, fn in ITEMS.items():
        save(fn().img, "items/%s.png" % name)
    save(pedestal().img, "items/pedestal.png")
    save(sheet([door_locked(False), door_locked(True)]), "tiles/door_locked.png")
    save(sheet([door_boss(False), door_boss(True)]), "tiles/door_boss.png")
    save(cracked_wall().img, "tiles/cracked_wall.png")
    save(sheet([jack_frame(i) for i in range(4)]), "enemies/spades/jack_of_spades.png")
