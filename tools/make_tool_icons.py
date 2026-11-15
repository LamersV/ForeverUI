"""Draws the icons the painted sheets do not have, in their style: flat colours, a soft
highlight and a thick dark outline, 64x64 TGA. Plain Python, no Pillow needed.

    python -I tools/make_tool_icons.py

writes Hub/Media/sort.tga (a broom: the bag window's "sort" button).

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


def main():
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
    path = os.path.join(root, "Hub", "Media", "sort.tga")
    write_tga(path, SIZE, render(broom()))
    print("wrote", path)


if __name__ == "__main__":
    main()
