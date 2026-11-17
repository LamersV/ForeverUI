"""Writes the windows' medallion art in Media/Window (Blizzard/Window.lua, Kit.Medallion):

    medal_rim, medal_fill   the windows' own sliced rim and fill (Theme/Media/rim.tga, fill.tga,
                            32 x 32, sliced 8 px) with the top right and bottom left corners made
                            square: the medallion sits in the window's corner and those two
                            corners lie on the window's border, so its rim runs on into the
                            window's (same width: built from the texture's own edges)
    medal_mask              the mask of the game's portrait: a white rounded square on alpha of
                            128 x 128, its edge 2 px in at Kit.MEDALLION px, under the rim

rim_color / plate_color are kept for a baked medallion, not written any more.

Shapes are drawn from signed distances with 4 x 4 supersampling; the colour of a see-through
pixel is its shape's (no dark fringe when the game filters). Plain Python, no Pillow needed.
Run from the addon folder:

    python tools/make_medallion.py
"""

import math
import os
import struct

SIZE = 128           # power of two for the game
SS = 4               # supersampling per axis
RADIUS = 24.0        # outer corner radius (about 8 px at 44 px)
RIM = 9.0            # rim width (about 3 px)
INNER_EDGE = 2.4     # the rim's darker inner edge (about 0.8 px)
PLATE_INSET = 1.5    # the plate stays inside the rim's outer edge
MASK_INSET = 6.0     # the picture's mask: 2 px in, its edge under the rim

GOLD = (199, 161, 87)       # rim token, #C7A157
LIGHT = (255, 232, 168)     # the highlight's gold
DARK = (66, 48, 20)         # the inner edge
EDGE = (120, 94, 48)        # the outer edge, a little darker than the gold
PLATE_TOP = (26, 26, 29)    # windowTop, #1A1A1D
PLATE_BOTTOM = (14, 15, 17)  # window, #0E0F11


def sd_round_rect(x, y, inset, radius):
    """Signed distance (negative inside) to the rounded square inset from the texture's edges."""
    c = SIZE / 2
    h = SIZE / 2 - inset - radius
    dx, dy = abs(x - c) - h, abs(y - c) - h
    return math.hypot(max(dx, 0), max(dy, 0)) + min(max(dx, dy), 0) - radius


def outward(x, y):
    """Unit normal of the outer rounded square at a point (pointing out)."""
    e = 0.25
    gx = sd_round_rect(x + e, y, 0, RADIUS) - sd_round_rect(x - e, y, 0, RADIUS)
    gy = sd_round_rect(x, y + e, 0, RADIUS) - sd_round_rect(x, y - e, 0, RADIUS)
    n = math.hypot(gx, gy) or 1
    return gx / n, gy / n


def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def smooth(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


def rim_color(x, y):
    """The rim's colour at a point (defined everywhere: depth clamped into the rim)."""
    depth = max(0.0, min(RIM, -sd_round_rect(x, y, 0, RADIUS)))  # 0 outer edge .. RIM inner edge
    t = depth / RIM
    # a rounded bevel: the outer edge darker, the middle full gold
    color = mix(EDGE, GOLD, smooth(t / 0.4))
    # the light from the top left (y down): strongest on the outer half of the rim
    nx, ny = outward(x, y)
    lit = (-nx - ny) / math.sqrt(2)  # 1 at the top left, -1 at the bottom right
    if lit > 0:
        color = mix(color, LIGHT, 0.55 * lit * lit * (1 - smooth((t - 0.3) / 0.5)))
    else:
        color = mix(color, (0, 0, 0), 0.18 * -lit)
    # the darker inner edge
    color = mix(color, DARK, smooth((depth - (RIM - INNER_EDGE - 1.0)) / 1.6))
    return color


def plate_color(x, y):
    color = mix(PLATE_TOP, PLATE_BOTTOM, y / SIZE)
    # a little shade under the rim's inner edge (the plate sits lower), most at the top left
    depth = -sd_round_rect(x, y, 0, RADIUS) - RIM
    nx, ny = outward(x, y)
    lit = (-nx - ny) / math.sqrt(2)
    shade = (1 - smooth(depth / 7.0)) * (0.35 + 0.25 * max(0.0, lit))
    return mix(color, (0, 0, 0), shade)


def render(inside, color):
    """BGRA bytes, top-left origin: alpha = coverage of inside(x, y), colour averaged over it."""
    out = bytearray()
    n = SS * SS
    for py in range(SIZE):
        for px in range(SIZE):
            r = g = b = 0.0
            hits = 0
            for sy in range(SS):
                for sx in range(SS):
                    x, y = px + (sx + 0.5) / SS, py + (sy + 0.5) / SS
                    if inside(x, y):
                        c = color(x, y)
                        r, g, b, hits = r + c[0], g + c[1], b + c[2], hits + 1
            if hits:
                r, g, b = r / hits, g / hits, b / hits
            else:
                r, g, b = color(px + 0.5, py + 0.5)
            a = hits / n
            out += bytes((round(b), round(g), round(r), round(a * 255)))
    return out


def write_tga(path, bgra):
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, SIZE, SIZE, 32, 0x28)  # top-left origin
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(header + bytes(bgra))
    print("wrote", path)


def read_tga32(path):
    data = open(path, "rb").read()
    w, h = struct.unpack("<HH", data[12:16])
    body = data[18 + data[0]:18 + data[0] + w * h * 4]
    if not data[17] & 0x20:  # bottom-left origin: flip to top-left
        body = b"".join(body[(h - 1 - y) * w * 4:(h - y) * w * 4] for y in range(h))
    return w, h, bytearray(body)


def square_corners(src, dst, combine):
    """src's sliced texture with its top right and bottom left corners square: in those corner
    quadrants each pixel takes the straight edges' profiles (the row's from the middle column,
    the column's from the middle row), joined by combine (max: a rim's line; min: a fill)."""
    w, h, px = read_tga32(src)
    mx, my = w // 2, h // 2
    out = bytearray(px)
    for y in range(h):
        for x in range(w):
            top_right = x >= mx and y < my
            bottom_left = x < mx and y >= my
            if not (top_right or bottom_left):
                continue
            row = px[(y * w + mx) * 4:(y * w + mx) * 4 + 4]    # the top / bottom edge at this row
            col = px[(my * w + x) * 4:(my * w + x) * 4 + 4]    # the left / right edge at this column
            pick = row if combine(row[3], col[3]) == row[3] else col
            p = (y * w + x) * 4
            out[p:p + 3] = pick[0:3]
            out[p + 3] = combine(row[3], col[3])
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 0x28)
    with open(dst, "wb") as f:
        f.write(header + bytes(out))


def main():
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    out = os.path.join(root, "Media", "Window")
    theme = os.path.join(root, "Theme", "Media")
    square_corners(os.path.join(theme, "rim.tga"), os.path.join(out, "medal_rim.tga"), max)
    square_corners(os.path.join(theme, "fill.tga"), os.path.join(out, "medal_fill.tga"), min)

    def mask(x, y):
        return sd_round_rect(x, y, MASK_INSET, RADIUS - MASK_INSET) <= 0

    write_tga(os.path.join(out, "medal_mask.tga"), render(mask, lambda x, y: (255, 255, 255)))


if __name__ == "__main__":
    main()
