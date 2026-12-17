"""Generates ForeverUI's interface textures (original art) as 32-bit TGA files.

White shapes on alpha: the addon tints them with SetVertexColor, so one file serves every
colour of the theme. Shapes are drawn from signed distances with 4x4 supersampling (smooth
edges at any UI scale). Run from the addon folder:

    python tools/make_ui_media.py Theme/Media            every file
    python tools/make_ui_media.py Theme/Media grip cog   only those (the others left as they are)

fill / rim      rounded rectangle and its 1.5 px outline (nine-slice, 8 px margins)
shadow          soft shadow around a rounded rectangle (nine-slice, 24 px margins)
check, close, chevron, search, plus, minus     line icons (2-3 px strokes, round ends)
grip            a resize grip: three diagonal strokes in the bottom right corner (UI.Window)
cog             a cog: the toothed outline and its hole (settings buttons)
dot, ring       filled circle and circle outline (radio buttons, slider thumb)
star            filled five-pointed star (favourites: Map/FlightList.lua)
glow            round soft light (focus and hover halos)
"""
import math
import os
import struct
import sys

SS = 4  # supersampling per axis


def write_tga(path, size, alpha):
    """alpha: list of rows of 0..1 coverage; white pixels, top-left origin, 8 alpha bits."""
    body = bytearray()
    for row in alpha:
        for a in row:
            v = max(0, min(255, round(a * 255)))
            body += bytes((255, 255, 255, v)) if v else bytes((0, 0, 0, 0))
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, size, size, 32, 0x28)
    with open(path, "wb") as f:
        f.write(header + bytes(body))
    print("wrote", path)


def render(size, coverage):
    """coverage(x, y) -> 0..1 at a point; averaged over SS x SS samples per pixel."""
    rows = []
    for py in range(size):
        row = []
        for px in range(size):
            total = 0.0
            for sy in range(SS):
                for sx in range(SS):
                    total += coverage(px + (sx + 0.5) / SS, py + (sy + 0.5) / SS)
            row.append(total / (SS * SS))
        rows.append(row)
    return rows


# signed distances (negative inside)

def sd_round_rect(x, y, x0, y0, x1, y1, r):
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    hx, hy = (x1 - x0) / 2 - r, (y1 - y0) / 2 - r
    dx, dy = abs(x - cx) - hx, abs(y - cy) - hy
    outside = math.hypot(max(dx, 0), max(dy, 0))
    inside = min(max(dx, dy), 0)
    return outside + inside - r


def sd_segment(x, y, ax, ay, bx, by):
    pax, pay, bax, bay = x - ax, y - ay, bx - ax, by - ay
    h = max(0, min(1, (pax * bax + pay * bay) / (bax * bax + bay * bay)))
    return math.hypot(pax - bax * h, pay - bay * h)


def sd_polyline(x, y, points):
    return min(sd_segment(x, y, *points[i], *points[i + 1]) for i in range(len(points) - 1))


def inside(d):
    return 1.0 if d <= 0 else 0.0


def stroke(points, width):
    return lambda x, y: inside(sd_polyline(x, y, points) - width / 2)


def lines(segments, width):
    return lambda x, y: inside(min(sd_polyline(x, y, s) for s in segments) - width / 2)


def sd_box(x, y, hx, hy, r):
    """A rounded box of half sizes hx, hy and corner radius r, centred on the origin."""
    dx, dy = abs(x) - (hx - r), abs(y) - (hy - r)
    return math.hypot(max(dx, 0), max(dy, 0)) + min(max(dx, dy), 0) - r


def cog(teeth=6, body=9, tip=14, half=2.6, hole=4, width=2.6):
    """A cog's outline (a disc with teeth) and the outline of its hole, as strokes."""
    def coverage(x, y):
        px, py = x - 16, y - 16
        d = math.hypot(px, py) - body
        for k in range(teeth):
            a = -math.pi / 2 + k * 2 * math.pi / teeth  # a tooth straight up
            u = px * math.cos(a) + py * math.sin(a)  # along the tooth
            v = -px * math.sin(a) + py * math.cos(a)  # across it
            # (from inside the disc to the tip: only its outer part shows, no line at its root)
            d = min(d, sd_box(u - (tip + 5) / 2, v, (tip - 5) / 2, half, 0.8))
        ring = abs(math.hypot(px, py) - hole)
        return inside(min(abs(d), ring) - width / 2)
    return coverage


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else os.path.join("Theme", "Media")
    only = set(sys.argv[2:])  # names given: only those files are written
    os.makedirs(out, exist_ok=True)

    def save(name, size, coverage=None, rows=None):
        if only and name not in only:
            return
        write_tga(os.path.join(out, name + ".tga"), size, rows or render(size, coverage))

    # nine-slice boxes: 32 px, corner radius 6, slice margins 8
    save("fill", 32, lambda x, y: inside(sd_round_rect(x, y, 0, 0, 32, 32, 6)))
    save("rim", 32, lambda x, y: 1.0 if -1.5 <= sd_round_rect(x, y, 0, 0, 32, 32, 6) <= 0 else 0.0)

    # shadow: alpha falls off over 20 px around a rounded rectangle inset 20 px
    def shadow(x, y):
        d = sd_round_rect(x, y, 20, 20, 44, 44, 6)
        if d <= 0:
            return 0.55
        t = min(d / 20, 1)
        return 0.55 * (1 - t) ** 2.2
    save("shadow", 64, rows=[[shadow(px + 0.5, py + 0.5) for px in range(64)] for py in range(64)])

    # icons on a 32 px grid
    save("check", 32, stroke([(8, 16.5), (13.5, 22), (24, 10.5)], 3.2))
    save("close", 32, lines([[(10, 10), (22, 22)], [(22, 10), (10, 22)]], 2.4))
    save("chevron", 32, stroke([(9.5, 12.5), (16, 19), (22.5, 12.5)], 2.6))  # pointing down
    save("plus", 32, lines([[(16, 8), (16, 24)], [(8, 16), (24, 16)]], 2.4))
    save("minus", 32, lines([[(8, 16), (24, 16)]], 2.4))
    # three diagonals in the bottom right corner, shorter toward it (the game's size grabber); on
    # x + y = 34, 42, 50: through the pixel centres at half size (shown at 16 px)
    save("grip", 32, lines([[(6, 28), (28, 6)], [(14, 28), (28, 14)], [(22, 28), (28, 22)]], 2.6))
    save("cog", 32, cog())

    def search(x, y):
        ring = abs(math.hypot(x - 14, y - 14) - 7) - 1.2
        handle = sd_segment(x, y, 19.5, 19.5, 25, 25) - 1.4
        return inside(min(ring, handle))
    save("search", 32, search)

    save("dot", 32, lambda x, y: inside(math.hypot(x - 16, y - 16) - 13))
    save("ring", 32, lambda x, y: inside(abs(math.hypot(x - 16, y - 16) - 12.5) - 1.25))

    # five points, outer radius 14, inner 6, the top point up
    star = []
    for i in range(10):
        a = -math.pi / 2 + i * math.pi / 5
        r = 14 if i % 2 == 0 else 6
        star.append((16 + r * math.cos(a), 16.5 + r * math.sin(a)))

    def in_star(x, y):
        inside_poly = False
        j = len(star) - 1
        for i in range(len(star)):
            xi, yi = star[i]
            xj, yj = star[j]
            if (yi > y) != (yj > y) and x < (xj - xi) * (y - yi) / (yj - yi) + xi:
                inside_poly = not inside_poly
            j = i
        return 1.0 if inside_poly else 0.0
    save("star", 32, in_star)

    def glow(px, py):
        d = math.hypot(px + 0.5 - 32, py + 0.5 - 32) / 32
        return max(0.0, 1 - d) ** 2
    save("glow", 64, rows=[[glow(px, py) for px in range(64)] for py in range(64)])


if __name__ == "__main__":
    main()
