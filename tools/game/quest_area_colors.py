"""Writes Media\\QuestAreas\\<color>_inside.tga and _outside.tga: the game's quest area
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


def write_tga(path, width, height, rgba, color):
    body = bytearray()
    for i in range(width * height):
        alpha = rgba[i * 4 + 3]
        body += bytes((color[2], color[1], color[0], alpha))
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, width, height, 32, 0x28)
    with open(path, "wb") as f:
        f.write(header + bytes(body))


def main():
    casc = Casc(GAME, "wowf")
    os.makedirs(OUT, exist_ok=True)
    art = {part: blp.decode(casc.file_by_id(fid)) for part, fid in (("inside", INSIDE), ("outside", OUTSIDE))}
    for name, color in COLORS.items():
        for part, (width, height, rgba) in art.items():
            write_tga(os.path.join(OUT, "%s_%s.tga" % (name, part)), width, height, rgba, color)
    print("wrote", len(COLORS) * 2, "textures to", os.path.normpath(OUT))


if __name__ == "__main__":
    main()
