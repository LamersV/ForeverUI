"""Draws the icons the painted sheets do not have, in their style: flat colours, a soft
highlight and a thick dark outline, 64x64 TGA. Plain Python, no Pillow needed.

    python -I tools/make_tool_icons.py [name ...]

writes Hub/Media/<name>.tga for the names given; with none, only the icons not there yet (a
painted icon imported over a drawn one is never replaced by accident). The icons:
  sort  a broom: the bag window's "sort" button (now replaced by the painted one)
  lock  a padlock: a locked item in the bags (now replaced by the painted one, temp/prompts/icons/71-lock.md)
  bytype  three rows, each a coloured tag and a gold bar: the bag window's "view by type" button
          (interim; the painted one: temp/prompts/icons/82-bags-bytype.md)
  copy  two sheets of parchment, the front one written: the chat sidebar's "copy" button
        (interim; the painted one: temp/prompts/icons/83-chat-copy.md)

Each shape is drawn in order, its outline first, then its fill, so a later shape's outline
crosses the earlier ones like the painted icons do. Coordinates are in final pixels.
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))  # (-I leaves this folder out)
from import_icon_sheets import write_tga  # noqa: E402

SIZE = 64
SS = 4            # supersampling per axis
OUTLINE_W = 2.6   # outline width in pixels, as the painted icons at 64
INK = (0x14, 0x0D, 0x08)


def sd_polygon(x, y, pts):
    """Signed distance to a polygon (negative inside)."""
    d = float("inf")
    sign = 1.0
    n = len(pts)
    j = n - 1
    for i in range(n):
        xi, yi = pts[i]
        xj, yj = pts[j]
        ex, ey = xj - xi, yj - yi
        wx, wy = x - xi, y - yi
        h = max(0.0, min(1.0, (wx * ex + wy * ey) / (ex * ex + ey * ey)))
        d = min(d, math.hypot(wx - ex * h, wy - ey * h))
        if (yi <= y < yj) or (yj <= y < yi):
            if x < xi + (y - yi) * (xj - xi) / (yj - yi):
                sign = -sign
        j = i
    return sign * d


def sd_segment(x, y, ax, ay, bx, by):
    pax, pay, bax, bay = x - ax, y - ay, bx - ax, by - ay
    h = max(0.0, min(1.0, (pax * bax + pay * bay) / (bax * bax + bay * bay)))
    return math.hypot(pax - bax * h, pay - bay * h)


def capsule(ax, ay, bx, by, radius):
    return lambda x, y: sd_segment(x, y, ax, ay, bx, by) - radius


def polygon(pts):
    return lambda x, y: sd_polygon(x, y, pts)


def mix(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def render(layers):
    """layers: [(sd(x, y), colour(x, y), outlined)] bottom to top -> premultiplied pixels."""
    pixels = []
    for py in range(SIZE):
        for px in range(SIZE):
            r = g = b = a = 0.0
            for sy in range(SS):
                for sx in range(SS):
                    x, y = px + (sx + 0.5) / SS, py + (sy + 0.5) / SS
                    colour, alpha = None, 0.0
                    for sd, paint, outlined in layers:
                        d = sd(x, y)
                        if d <= 0:
                            colour, alpha = paint(x, y), 1.0
                        elif outlined and d <= OUTLINE_W:
                            colour, alpha = INK, 1.0
                    if colour:
                        r += colour[0] * alpha
                        g += colour[1] * alpha
                        b += colour[2] * alpha
                        a += alpha
            n = SS * SS
            pixels.append((r / n, g / n, b / n, a / n * 255.0))
    return pixels


def broom():
    # the handle runs from the top right to the band; the bristles fan out down to the left
    hx0, hy0, hx1, hy1 = 54.0, 7.0, 33.0, 31.0
    dx, dy = hx1 - hx0, hy1 - hy0
    length = math.hypot(dx, dy)
    ux, uy = dx / length, dy / length      # along the handle, towards the bristles
    px, py = -uy, ux                       # across it

    def at(t, s):
        """t along the handle's line from the band, s across it."""
        return (hx1 + ux * t + px * s, hy1 + uy * t + py * s)

    WOOD, WOOD_LIGHT = (0x8E, 0x55, 0x2C), (0xC9, 0x88, 0x4E)
    STRAW, STRAW_LIGHT, STRAW_DARK = (0xE3, 0xA9, 0x3C), (0xF7, 0xD9, 0x7A), (0xA8, 0x6E, 0x1E)
    BAND, BAND_LIGHT = (0xB8, 0x2E, 0x26), (0xE8, 0x5C, 0x46)

    def across(x, y):
        """-1..1 across the broom (sign: which side)."""
        return ((x - hx1) * px + (y - hy1) * py)

    def wood(x, y):
        s = across(x, y)
        return mix(WOOD, WOOD_LIGHT, max(0.0, min(1.0, 1.0 - abs(s + 1.0) / 2.2)))

    bristles = [at(1.5, -7.0), at(1.5, 7.0), at(22.0, 15.5), at(25.5, 6.0), at(24.0, -4.0), at(20.5, -14.5)]

    def straw(x, y):
        s = across(x, y)
        t = (x - hx1) * ux + (y - hy1) * uy
        base = mix(STRAW, STRAW_LIGHT, max(0.0, min(1.0, (-s - 1.0) / 9.0)))
        # the strands: thin darker lines fanning out from the band
        spread = s / max(1.0, 7.0 + t * 0.38)
        for k in (-0.62, -0.2, 0.22, 0.62):
            if abs(spread - k) * (7.0 + t * 0.38) < 0.75 and t > 4.0:
                return STRAW_DARK
        return base

    band = [at(-3.5, -8.0), at(-3.5, 8.0), at(3.5, 8.6), at(3.5, -8.6)]

    def band_paint(x, y):
        t = (x - hx1) * ux + (y - hy1) * uy
        return mix(BAND, BAND_LIGHT, max(0.0, min(1.0, (-t - 0.5) / 2.5)))

    return [
        (capsule(hx0, hy0, hx1, hy1, 3.2), wood, True),
        (polygon(bristles), straw, True),
        (polygon(band), band_paint, True),
    ]


def rounded_rect(cx, cy, hx, hy, r):
    def sd(x, y):
        qx, qy = abs(x - cx) - hx + r, abs(y - cy) - hy + r
        return math.hypot(max(qx, 0.0), max(qy, 0.0)) + min(max(qx, qy), 0.0) - r
    return sd


def padlock():
    # the shackle: an arch over the body, its two legs going into it
    cx, cy, radius, half = 32.0, 27.0, 12.0, 3.4

    def shackle(x, y):
        if y <= cy:
            return abs(math.hypot(x - cx, y - cy) - radius) - half
        if y <= cy + 8.0:
            return min(abs(x - (cx - radius)), abs(x - (cx + radius))) - half
        return 99.0

    STEEL, STEEL_LIGHT = (0x8C, 0x93, 0x9E), (0xD5, 0xDA, 0xE2)
    GOLD, GOLD_LIGHT, GOLD_DARK = (0xD9, 0x9A, 0x2E), (0xF7, 0xD9, 0x7A), (0xA8, 0x6E, 0x1E)

    def steel(x, y):
        return mix(STEEL, STEEL_LIGHT, max(0.0, min(1.0, (cx - x) / 14.0 + 0.4)))

    def gold(x, y):
        t = max(0.0, min(1.0, (60.0 - y) / 26.0))
        base = mix(GOLD_DARK, GOLD, t)
        return mix(base, GOLD_LIGHT, max(0.0, min(1.0, (28.0 - x) / 14.0)) * 0.6)

    def keyhole(x, y):
        return min(math.hypot(x - 32.0, y - 41.0) - 3.6, sd_polygon(x, y, [(29.6, 42.0), (34.4, 42.0), (35.4, 51.0), (28.6, 51.0)]))

    return [
        (shackle, steel, True),
        (rounded_rect(32.0, 44.0, 19.0, 14.0, 4.5), gold, True),
        (keyhole, lambda x, y: INK, False),
    ]


def sections():
    # three rows, as the view by type's sections: a coloured tag (red, green, blue) and a gold bar
    TAGS = [((0xC8, 0x3A, 0x2C), (0xF2, 0x7A, 0x5E)),
            ((0x3F, 0x9A, 0x34), (0x8F, 0xD6, 0x6E)),
            ((0x2F, 0x6F, 0xC8), (0x79, 0xB4, 0xF2))]
    GOLD, GOLD_LIGHT = (0xC8, 0x8A, 0x26), (0xF7, 0xD9, 0x7A)

    def shaded(dark, light, top):
        # lighter towards the top of each shape (light from the top-left)
        return lambda x, y: mix(light, dark, max(0.0, min(1.0, (y - top) / 12.0)))

    layers = []
    for row, (dark, light) in enumerate(TAGS):
        cy = 14.0 + row * 18.0
        layers.append((rounded_rect(15.0, cy, 7.0, 7.0, 2.5), shaded(dark, light, cy - 7.0), True))
        layers.append((rounded_rect(41.0, cy, 15.0, 4.5, 2.0), shaded(GOLD, GOLD_LIGHT, cy - 4.5), True))
    return layers


def sheets():
    # two sheets of parchment: the back one up to the left, the front one down to the right with
    # three lines of writing (the last one short)
    BACK, BACK_LIGHT = (0xA8, 0x8A, 0x55), (0xD9, 0xC2, 0x8F)
    PAPER, PAPER_LIGHT, WRITING = (0xD9, 0xC2, 0x8F), (0xF7, 0xEC, 0xCC), (0x8A, 0x63, 0x33)

    def back(x, y):
        return mix(BACK_LIGHT, BACK, max(0.0, min(1.0, (x + y - 20.0) / 50.0)))

    def front(x, y):
        for line_y, end_x in ((31.0, 46.0), (38.5, 46.0), (46.0, 39.0)):
            if abs(y - line_y) < 1.4 and 27.0 <= x <= end_x:
                return WRITING
        return mix(PAPER_LIGHT, PAPER, max(0.0, min(1.0, (x + y - 44.0) / 50.0)))

    return [
        (rounded_rect(25.0, 25.0, 15.0, 18.0, 3.0), back, True),
        (rounded_rect(37.0, 39.0, 15.0, 18.0, 3.0), front, True),
    ]


def main():
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
    icons = {"sort": broom, "lock": padlock, "bytype": sections, "copy": sheets}
    names = sys.argv[1:]
    for name in names or icons:
        path = os.path.join(root, "Hub", "Media", name + ".tga")
        if not names and os.path.exists(path):
            continue
        write_tga(path, SIZE, render(icons[name]()))
        print("wrote", path)


if __name__ == "__main__":
    main()
