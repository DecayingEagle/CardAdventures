"""Tiny pixel-art toolkit used by make_sprites.py.

Shapes are drawn pixel by pixel onto RGBA images; outline() adds the thick
dark outline that gives the Isaac-like look, and shade() adds a light
top-left edge and a dark bottom-right edge to one colour region.
"""
from PIL import Image

OUT = (30, 20, 40, 255)


def rgba(c, a=255):
    return (c[0], c[1], c[2], a) if len(c) == 3 else c


class Canvas:
    def __init__(self, w, h):
        self.w, self.h = w, h
        self.img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        self.p = self.img.load()

    def get(self, x, y):
        if 0 <= x < self.w and 0 <= y < self.h:
            return self.p[x, y]
        return (0, 0, 0, 0)

    def px(self, x, y, c):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.p[x, y] = rgba(c)

    def rect(self, x, y, w, h, c):
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                self.px(xx, yy, c)

    def ellipse(self, cx, cy, rx, ry, c):
        """Filled ellipse centred on (cx, cy) in pixel-centre coordinates."""
        for yy in range(int(cy - ry) - 1, int(cy + ry) + 2):
            for xx in range(int(cx - rx) - 1, int(cx + rx) + 2):
                dx, dy = (xx + 0.5 - cx) / rx, (yy + 0.5 - cy) / ry
                if dx * dx + dy * dy <= 1.0:
                    self.px(xx, yy, c)

    def round_rect(self, x, y, w, h, r, c):
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                cx = min(max(xx, x + r), x + w - 1 - r)
                cy = min(max(yy, y + r), y + h - 1 - r)
                if (xx - cx) ** 2 + (yy - cy) ** 2 <= r * r + 0.5:
                    self.px(xx, yy, c)

    def poly(self, pts, c):
        """Filled polygon (even-odd rule, pixel centres)."""
        ys = [p[1] for p in pts]
        for yy in range(int(min(ys)), int(max(ys)) + 1):
            for xx in range(self.w):
                if self._inside(xx + 0.5, yy + 0.5, pts):
                    self.px(xx, yy, c)

    @staticmethod
    def _inside(x, y, pts):
        inside = False
        j = len(pts) - 1
        for i in range(len(pts)):
            xi, yi = pts[i]
            xj, yj = pts[j]
            if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi:
                inside = not inside
            j = i
        return inside

    def line(self, x0, y0, x1, y1, c):
        dx, dy = abs(x1 - x0), -abs(y1 - y0)
        sx, sy = (1 if x0 < x1 else -1), (1 if y0 < y1 else -1)
        err = dx + dy
        while True:
            self.px(x0, y0, c)
            if x0 == x1 and y0 == y1:
                break
            e2 = 2 * err
            if e2 >= dy:
                err += dy
                x0 += sx
            if e2 <= dx:
                err += dx
                y0 += sy

    def outline(self, c=OUT, diagonal=False):
        """Dark outline around every opaque pixel."""
        opaque = {(x, y) for y in range(self.h) for x in range(self.w) if self.p[x, y][3] > 0}
        nb = [(1, 0), (-1, 0), (0, 1), (0, -1)]
        if diagonal:
            nb += [(1, 1), (-1, -1), (1, -1), (-1, 1)]
        for (x, y) in list(opaque):
            for dx, dy in nb:
                q = (x + dx, y + dy)
                if q not in opaque and 0 <= q[0] < self.w and 0 <= q[1] < self.h:
                    self.p[q] = rgba(c)

    def shade(self, base, light=None, dark=None):
        """Light edge on the top-left, dark edge on the bottom-right of a colour region."""
        base = rgba(base)
        changes = []
        for y in range(self.h):
            for x in range(self.w):
                if self.p[x, y] != base:
                    continue
                if dark and (self.get(x + 1, y) != base or self.get(x, y + 1) != base):
                    changes.append((x, y, dark))
                elif light and (self.get(x - 1, y) != base or self.get(x, y - 1) != base):
                    changes.append((x, y, light))
        for x, y, c in changes:
            self.px(x, y, c)

    def replace(self, a, b):
        a = rgba(a)
        for y in range(self.h):
            for x in range(self.w):
                if self.p[x, y] == a:
                    self.p[x, y] = rgba(b)

    def flip(self):
        out = Canvas(self.w, self.h)
        out.img = self.img.transpose(Image.FLIP_LEFT_RIGHT)
        out.p = out.img.load()
        return out

    def stamp(self, other, ox, oy):
        for y in range(other.h):
            for x in range(other.w):
                c = other.p[x, y]
                if c[3] > 0:
                    self.px(x + ox, y + oy, c)

    def stamp_grid(self, rows, ox, oy, palette):
        """Stamp an ASCII grid; '.' or ' ' is transparent."""
        for y, row in enumerate(rows):
            for x, ch in enumerate(row):
                if ch not in ". ":
                    self.px(ox + x, oy + y, palette[ch])


def sheet(frames):
    w = sum(f.w for f in frames)
    h = max(f.h for f in frames)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    x = 0
    for f in frames:
        img.paste(f.img, (x, 0))
        x += f.w
    return img
