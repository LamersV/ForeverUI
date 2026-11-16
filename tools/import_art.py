"""Turns painted art (PNG: backgrounds, banners) into the addon's TGA files, resized.

The game wants power-of-two textures: each picture is shrunk with area averaging to the
size given in ART (its aspect may change a little: the UI stretches it into its box anyway).
Plain Python, no Pillow needed.

    python tools/import_art.py temp [file ...]

reads temp/<file> for every entry of ART (or only the files named) and writes its TGA
(path relative to ForeverUI).
"""

import os
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from import_icon_sheets import read_png  # noqa: E402

# file, output path (no extension), width, height
ART = [
    # the group finder's category buttons (temp/prompts/art/61-groupfinder-categories.md)
    ("novos/lfg-cat-dungeons.png", "Media/GroupFinder/cat_dungeons", 1024, 128),
    ("novos/lfg-cat-quests.png", "Media/GroupFinder/cat_quests", 1024, 128),
    ("novos/lfg-cat-battlegrounds.png", "Media/GroupFinder/cat_battlegrounds", 1024, 128),
    ("novos/lfg-cat-custom.png", "Media/GroupFinder/cat_custom", 1024, 128),
] + [
    # the talent window, one picture per class (temp/prompts/art/58-talent-backgrounds.md)
    ("novos/talent-bg-%s.png" % c, "Media/Talents/bg_%s" % c, 2048, 1024)
    for c in ("warrior", "paladin", "hunter", "rogue", "priest", "shaman", "mage", "warlock", "druid")
]


def resize(width, height, rgba, out_w, out_h):
    """Area-averaged shrink of an RGBA byte buffer; returns rows of (r, g, b, a) bytes."""
    def spans(n_in, n_out):
        scale = n_in / n_out
        result = []
        for i in range(n_out):
            start, end = i * scale, (i + 1) * scale
            parts, j = [], int(start)
            while j < end and j < n_in:
                w = min(end, j + 1) - max(start, j)
                if w > 0:
                    parts.append((j, w))
                j += 1
            result.append(parts)
        return result

    xs, ys = spans(width, out_w), spans(height, out_h)
    # horizontal pass, premultiplied
    rows = []
    for y in range(height):
        base = y * width * 4
        row = []
        for parts in xs:
            r = g = b = a = t = 0.0
            for x, w in parts:
                p = base + x * 4
                al = rgba[p + 3] * w
                r += rgba[p] * al
                g += rgba[p + 1] * al
                b += rgba[p + 2] * al
                a += al
                t += w
            row.append((r, g, b, a, t))
        rows.append(row)
    out = bytearray()
    for parts in ys:
        for x in range(out_w):
            r = g = b = a = t = 0.0
            for y, w in parts:
                pr, pg, pb, pa, pt = rows[y][x]
                r += pr * w
                g += pg * w
                b += pb * w
                a += pa * w
                t += pt * w
            if a > 0:
                out += bytes((min(255, round(b / a)), min(255, round(g / a)), min(255, round(r / a)),
                              min(255, round(a / t))))
            else:
                out += bytes((0, 0, 0, 0))
    return out


def write_tga(path, w, h, bgra):
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 0x28)  # top-left origin
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(header + bytes(bgra))


def main():
    source = sys.argv[1] if len(sys.argv) > 1 else "temp"
    only = sys.argv[2:]
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    for file, out, w, h in ART:
        if only and file not in only:
            continue
        src = os.path.join(source, file)
        if not os.path.exists(src):
            print("skip (not there yet):", file)
            continue
        width, height, rgba = read_png(src)
        write_tga(os.path.join(root, out + ".tga"), w, h, resize(width, height, rgba, w, h))
        print("  %s.tga  (%dx%d from %dx%d)" % (out, w, h, width, height))


if __name__ == "__main__":
    main()
