"""Writes Media\\QuestAreas\\<color>_inside.blp and _outside.blp: the game's quest area
textures (interface/worldmap/ui-questblob-inside and -outside) in other colors.

The frame that draws quest areas takes textures but no color, so each color is a copy of
the game's art with its transparency kept and its blue replaced. Run from this folder:

    python -I quest_area_colors.py
"""
import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from casc import Casc  # noqa: E402
import blp  # noqa: E402

GAME = r"D:\Programs\World of Warcraft"
INSIDE, OUTSIDE = 334387, 334388  # file IDs of ui-questblob-inside / -outside
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "Media", "QuestAreas")
# the same names and colors as COLORS in QuestAreas.lua (and gray, for trivial quests)
COLORS = {
    "red": (235, 45, 35),
    "orange": (255, 135, 20),
    "yellow": (255, 215, 35),
    "green": (55, 205, 55),
    "purple": (175, 70, 235),
    "white": (245, 245, 245),
    "gray": (150, 150, 150),  # trivial quests, when colored by difficulty
}


def mips(width, height, rgba):
    """The image and its halvings down to 1 x 1 (box filter), as the game's textures have."""
    levels = [(width, height, bytes(rgba))]
    while width > 1 or height > 1:
        w, h = max(1, width // 2), max(1, height // 2)
        out = bytearray(w * h * 4)
        for y in range(h):
            for x in range(w):
                for c in range(4):
                    total, n = 0, 0
                    for dy in (0, 1):
                        for dx in (0, 1):
                            sx, sy = min(width - 1, x * 2 + dx), min(height - 1, y * 2 + dy)
                            total += rgba[(sy * width + sx) * 4 + c]
                            n += 1
                    out[(y * w + x) * 4 + c] = total // n
        width, height, rgba = w, h, out
        levels.append((w, h, bytes(out)))
    return levels


def write_blp(path, width, height, rgba, color):
    """BLP2, uncompressed BGRA with 8-bit alpha and mipmaps: the game's own texture format
    (the quest area frame did not load TGA files)."""
    colored = bytearray(rgba)
    for i in range(width * height):
        colored[i * 4:i * 4 + 3] = bytes(color)
    levels = mips(width, height, colored)[:16]
    header_size = 148 + 1024
    offsets, sizes, body = [], [], bytearray()
    for w, h, px in levels:
        offsets.append(header_size + len(body))
        sizes.append(len(px))
        for i in range(w * h):
            r, g, b, a = px[i * 4:i * 4 + 4]
            body += bytes((b, g, r, a))
    offsets += [0] * (16 - len(offsets))
    sizes += [0] * (16 - len(sizes))
    header = b"BLP2" + struct.pack("<I", 1) + bytes((3, 8, 8, 1)) + struct.pack("<II", width, height)
    header += struct.pack("<16I", *offsets) + struct.pack("<16I", *sizes) + bytes(1024)
    with open(path, "wb") as f:
        f.write(header + bytes(body))


def main():
    casc = Casc(GAME, "wowf")
    os.makedirs(OUT, exist_ok=True)
    art = {part: blp.decode(casc.file_by_id(fid)) for part, fid in (("inside", INSIDE), ("outside", OUTSIDE))}
    for name, color in COLORS.items():
        for part, (width, height, rgba) in art.items():
            write_blp(os.path.join(OUT, "%s_%s.blp" % (name, part)), width, height, rgba, color)
    print("wrote", len(COLORS) * 2, "textures to", os.path.normpath(OUT))


if __name__ == "__main__":
    main()
