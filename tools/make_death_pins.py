"""Writes Media/Pins/graveyard.tga and Media/Pins/corpse.tga: the spirit healers' graveyards
and the character's corpse on our maps.

Drawn in the look of the painted pins (thick dark outline, light from the top left):
  * graveyard: a pale blue stone cross in a soft spirit glow
  * corpse: a gray tombstone with a carved cross, on a mound of earth
Plain Python, no Pillow needed.

    python tools/make_death_pins.py
"""

import math
import os
import struct

SIZE = 64          # power of two for the game
SAMPLES = 4        # supersampling per axis, for smooth edges
OUTLINE = 3.6      # width of the dark outline, in pixels of SIZE
INK = (26, 18, 14)  # the outline's color (as the painted pins')


# --- distance functions (negative inside) ---------------------------------------

def box(px, py, cx, cy, hw, hh, r=0.0):
    """Rounded box centered at cx, cy with half sizes hw, hh and corner radius r."""
    qx = abs(px - cx) - hw + r
    qy = abs(py - cy) - hh + r
    out = math.hypot(max(qx, 0.0), max(qy, 0.0))
    return out + min(max(qx, qy), 0.0) - r


def circle(px, py, cx, cy, r):
    return math.hypot(px - cx, py - cy) - r


def ellipse(px, py, cx, cy, rx, ry):
    """Approximate distance to an ellipse (good enough near its edge)."""
    k = math.hypot((px - cx) / rx, (py - cy) / ry)
    return (k - 1.0) * min(rx, ry)


# --- shading ----------------------------------------------------------------------

def lit(color, px, py, top, bottom, left, right, strength=0.38):
    """The color lighter toward the top left of its shape, darker toward the bottom right."""
    u = (px - left) / max(1.0, right - left)
    v = (py - top) / max(1.0, bottom - top)
    f = 1.0 + strength * (0.5 - (u * 0.35 + v * 0.65))
    return tuple(max(0, min(255, c * f)) for c in color)


def rim(color, d, amount=0.22):
    """A light rim just inside the outline, as on the painted pins."""
    if -3.5 < d < -0.5:
        t = 1.0 - abs(d + 2.0) / 1.5
        return tuple(min(255, c + (255 - c) * amount * max(0.0, t)) for c in color)
    return color


# --- layers -------------------------------------------------------------------------
# A layer: (distance function, fill function(px, py, d) -> rgb, outlined).
# Each is laid over the ones before it: first its outline, then its fill.

def graveyard_layers():
    stone = (176, 208, 240)

    def cross(px, py):
        upright = box(px, py, 32, 33, 6.5, 24, 2.5)
        arm = box(px, py, 32, 22, 19, 6.0, 2.5)
        return min(upright, arm)

    def cross_fill(px, py, d):
        color = lit(stone, px, py, 9, 57, 13, 51)
        # a carved ring where the arms meet (a Celtic cross, as the game's graveyards)
        ring = abs(circle(px, py, 32, 22, 14.5)) - 1.4
        if ring < 0 and d < -1.5:
            color = tuple(c * 0.72 for c in color)
        return rim(color, d)

    def ring(px, py):
        return abs(circle(px, py, 32, 22, 14.5)) - 3.0

    def ring_fill(px, py, d):
        return rim(lit(stone, px, py, 5, 39, 15, 49), d)

    return [(ring, ring_fill, True), (cross, cross_fill, True)]


def graveyard_glow(px, py):
    """Soft blue glow behind the cross: (rgb, alpha)."""
    d = math.hypot(px - 32, (py - 30) * 0.9)
    a = max(0.0, 1.0 - d / 31.0) ** 1.6 * 0.55
    return (110, 175, 255), a


def corpse_layers():
    stone = (168, 166, 160)
    earth = (122, 84, 50)

    def mound(px, py):
        return max(ellipse(px, py, 32, 60, 25, 13), py - 59.5)

    def mound_fill(px, py, d):
        color = lit(earth, px, py, 47, 60, 7, 57)
        # a few pebbles
        for cx, cy, r in ((17, 55, 1.6), (45, 54, 1.4), (26, 57, 1.2)):
            if circle(px, py, cx, cy, r) < 0:
                color = tuple(min(255, c * 1.35) for c in color)
        return rim(color, d, 0.15)

    def stone_shape(px, py):
        body = box(px, py, 32, 37, 15, 15, 1.5)
        arch = circle(px, py, 32, 22, 15)
        return max(min(body, arch), py - 52)

    def stone_fill(px, py, d):
        color = lit(stone, px, py, 7, 52, 17, 47)
        # carved cross
        carve = min(box(px, py, 32, 29, 2.0, 11, 0.8), box(px, py, 32, 24, 7.5, 2.0, 0.8))
        if carve < 0:
            color = tuple(c * 0.55 for c in color)
        elif carve < 1.2 and px > 31 and py > 23:
            color = tuple(min(255, c * 1.15) for c in color)  # the carving's lit lower edge
        # a crack
        if abs((px - 40) - (py - 36) * 0.45) < 0.7 and 36 < py < 44:
            color = tuple(c * 0.7 for c in color)
        return rim(color, d)

    return [(stone_shape, stone_fill, True), (mound, mound_fill, True)]


# --- drawing ------------------------------------------------------------------------

def over(dst, rgb, a):
    """dst (r, g, b, a) premultiplied-free 'over' compositing."""
    r, g, b, da = dst
    out_a = a + da * (1 - a)
    if out_a <= 0:
        return (0.0, 0.0, 0.0, 0.0)
    return (
        (rgb[0] * a + r * da * (1 - a)) / out_a,
        (rgb[1] * a + g * da * (1 - a)) / out_a,
        (rgb[2] * a + b * da * (1 - a)) / out_a,
        out_a,
    )


def sample(px, py, layers, glow):
    color = (0.0, 0.0, 0.0, 0.0)
    if glow:
        rgb, a = glow(px, py)
        if a > 0:
            color = over(color, rgb, a)
    for shape, fill, outlined in layers:
        d = shape(px, py)
        if outlined and d < OUTLINE:
            color = over(color, INK, 1.0)
        if d < 0:
            color = over(color, fill(px, py, d), 1.0)
    return color


def render(layers, glow=None):
    body = bytearray()
    n = SAMPLES * SAMPLES
    for y in range(SIZE):
        for x in range(SIZE):
            r = g = b = a = 0.0
            for sy in range(SAMPLES):
                for sx in range(SAMPLES):
                    cr, cg, cb, ca = sample(x + (sx + 0.5) / SAMPLES, y + (sy + 0.5) / SAMPLES, layers, glow)
                    r += cr * ca
                    g += cg * ca
                    b += cb * ca
                    a += ca
            if a > 0:
                r, g, b = r / a, g / a, b / a
            body += bytes((round(b), round(g), round(r), round(a / n * 255)))  # BGRA
    # 32-bit uncompressed, top-left origin, 8 alpha bits
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, SIZE, SIZE, 32, 0x28)
    return header + bytes(body)


def main():
    root = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "Map")  # the Map part of ForeverUI
    for name, layers, glow in (("graveyard", graveyard_layers(), graveyard_glow), ("corpse", corpse_layers(), None)):
        path = os.path.join(root, "Media", "Pins", name + ".tga")
        with open(path, "wb") as f:
            f.write(render(layers, glow))
        print("wrote", path)


if __name__ == "__main__":
    main()
