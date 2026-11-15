"""Makes the mouse cursors of Blizzard/Cursor.lua from the painted 64x64 icons: 32x32 TGA,
like the game's own cursors (Interface/Cursor/*.blp, 32x32, the pointer's tip at the top-left
pixel). Plain Python, no Pillow needed.

    python -I tools/make_cursor_icons.py

writes Media/Cursor/<name>.tga and Media/Cursor/<name>_off.tga (the greyed one the game
shows while the thing is out of reach) for every entry of CURSORS.

As in the game's cursors, the icon sits a little down and right and a small pointer is drawn
over its top-left corner: the click lands on the pointer's tip, not in the icon's middle.
"""

import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))  # (-I leaves this folder out)
from import_icon_sheets import shrink, write_tga  # noqa: E402

SIZE = 32          # the game's cursor size
ICON = 25          # the icon inside it
OFFSET = 7         # the icon's top-left corner
POINTER = 12       # the pointer's sides (a right triangle at the top-left)
SS = 4             # supersampling of the pointer
INK = (0x14, 0x0D, 0x08)
PAPER = (0xF4, 0xE8, 0xC8)
OFF_SHADE, OFF_ALPHA = 0.75, 0.6  # the greyed cursor: grey, darker and fainter

# cursor name -> painted icon (relative to the addon folder)
CURSORS = {
    "buy": "Map/Media/Tracking/auctioneer.tga",
    "repair": "Map/Media/Tracking/repair.tga",
    "mail": "Map/Media/Tracking/mailbox.tga",
    "trainer": "Map/Media/Tracking/classtrainer.tga",
    "innkeeper": "Map/Media/Tracking/innkeeper.tga",
    "stablemaster": "Map/Media/Tracking/stablemaster.tga",
    "taxi": "Map/Media/Tracking/flightmaster.tga",
    "herb": "Map/Media/Markers/herb.tga",
    "ore": "Map/Media/Markers/ore.tga",
    "chest": "Map/Media/Markers/chest.tga",
    "fish": "Map/Media/Markers/fish.tga",
    "attack": "Map/Media/Markers/sword.tga",
}


def read_tga(path):
    """Uncompressed 32-bit TGA -> (side, premultiplied pixels top-left first)."""
    with open(path, "rb") as f:
        data = f.read()
    idlen, _, kind, _, _, _, _, _, width, height, depth, desc = struct.unpack("<BBBHHBHHHHBB", data[:18])
    if kind != 2 or depth != 32 or width != height:
        raise ValueError("%s: not a square 32-bit TGA" % path)
    body = data[18 + idlen:]
    pixels = [None] * (width * height)
    for i in range(width * height):
        b, g, r, a = body[i * 4:i * 4 + 4]
        row, col = divmod(i, width)
        if not desc & 0x20:
            row = height - 1 - row  # bottom-left origin
        f = a / 255.0
        pixels[row * width + col] = [r * f, g * f, b * f, float(a)]
    return width, pixels


def over(dst, src):
    """src over dst, both premultiplied."""
    k = 1 - src[3] / 255.0
    return [src[c] + dst[c] * k for c in range(4)]


def pointer_cover(x, y):
    """(outline, fill) coverage of the pointer in pixel (x, y)."""
    edge, inner = 0, 0
    for sy in range(SS):
        for sx in range(SS):
            px, py = x + (sx + 0.5) / SS, y + (sy + 0.5) / SS
            if px + py <= POINTER:
                edge += 1
                if px >= 1.3 and py >= 1.3 and px + py <= POINTER - 1.9:
                    inner += 1
    return edge / (SS * SS), inner / (SS * SS)


def compose(icon_side, icon):
    small = shrink(icon_side, icon, ICON)
    out = [[0.0, 0.0, 0.0, 0.0] for _ in range(SIZE * SIZE)]
    for y in range(ICON):
        for x in range(ICON):
            i = (y + OFFSET) * SIZE + x + OFFSET
            out[i] = over(out[i], small[y * ICON + x])
    for y in range(POINTER):
        for x in range(POINTER):
            edge, inner = pointer_cover(x, y)
            i = y * SIZE + x
            if edge:
                out[i] = over(out[i], [INK[0] * edge, INK[1] * edge, INK[2] * edge, 255.0 * edge])
            if inner:
                out[i] = over(out[i], [PAPER[0] * inner, PAPER[1] * inner, PAPER[2] * inner, 255.0 * inner])
    return out


def greyed(pixels):
    out = []
    for r, g, b, a in pixels:
        grey = (r * 0.3 + g * 0.59 + b * 0.11) * OFF_SHADE * OFF_ALPHA
        out.append([grey, grey, grey, a * OFF_ALPHA])
    return out


def main():
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
    folder = os.path.join(root, "Media", "Cursor")
    os.makedirs(folder, exist_ok=True)
    for name, source in sorted(CURSORS.items()):
        side, icon = read_tga(os.path.join(root, source))
        pixels = compose(side, icon)
        write_tga(os.path.join(folder, name + ".tga"), SIZE, pixels)
        write_tga(os.path.join(folder, name + "_off.tga"), SIZE, greyed(pixels))
        print("wrote", name)


if __name__ == "__main__":
    main()
