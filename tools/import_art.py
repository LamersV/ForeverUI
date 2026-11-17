"""Turns painted art (PNG: backgrounds, banners) into the addon's TGA files, resized.

The game wants power-of-two textures: each picture is shrunk with area averaging to the
size given in ART. Black bars a generator left above and below the scene are trimmed; a picture
made at another aspect than ART's `aspect` (what the UI shows) is then cropped to that aspect
around `focus` (0 top .. 1 bottom), never squeezed; `dim` darkens it.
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

# file, output path (no extension), width, height[, options: aspect, focus, dim]
LFG = {"aspect": 7.4}
# the talent art was made bright; the window wants it low-key behind the talent icons
TALENTS = {"dim": 0.7}
ART = [
    # the group finder's category buttons (temp/prompts/art/61-groupfinder-categories.md)
    ("arte/fundos/61-lfg-dungeons.png", "Media/GroupFinder/cat_dungeons", 1024, 128, dict(LFG, focus=0.55)),
    ("arte/fundos/61-lfg-quests.png", "Media/GroupFinder/cat_quests", 1024, 128, LFG),
    ("arte/fundos/61-lfg-battlegrounds.png", "Media/GroupFinder/cat_battlegrounds", 1024, 128, dict(LFG, focus=0.42)),
    ("arte/fundos/61-lfg-custom.png", "Media/GroupFinder/cat_custom", 1024, 128, LFG),
] + [
    # the talent window, one picture per class (temp/prompts/art/58-talent-backgrounds.md)
    ("arte/fundos/58-talent-%s.png" % c, "Media/Talents/bg_%s" % c, 2048, 1024, TALENTS)
    for c in ("warrior", "paladin", "hunter", "rogue", "priest", "shaman", "mage", "warlock", "druid")
]


def trim_bars(width, height, rgba):
    """Without the near-black rows above and below the scene (a letterboxed picture)."""
    def dark(y):
        row = rgba[y * width * 4:(y + 1) * width * 4]
        return max(row[0::4]) < 24 and max(row[1::4]) < 24 and max(row[2::4]) < 24
    top, bottom = 0, height
    while top < bottom - 1 and dark(top):
        top += 1
    while bottom > top + 1 and dark(bottom - 1):
        bottom -= 1
    if bottom - top > height * 0.95:
        return width, height, rgba
    return width, bottom - top, rgba[top * width * 4:bottom * width * 4]


def crop(width, height, rgba, aspect, focus=0.5):
    """The part of an RGBA buffer at width / height == aspect (as is when close): centered across,
    around `focus` (0 top .. 1 bottom) down."""
    if abs(width / height - aspect) / aspect < 0.02:
        return width, height, rgba
    if width / height > aspect:
        w, h = round(height * aspect), height
    else:
        w, h = width, round(width / aspect)
    x0 = (width - w) // 2
    y0 = min(height - h, max(0, round(height * focus - h / 2)))
    out = bytearray()
    for y in range(y0, y0 + h):
        start = (y * width + x0) * 4
        out += rgba[start:start + w * 4]
    return w, h, out


def dim(rgba, factor):
    out = bytearray(rgba)
    for i in range(len(out)):
        if i % 4 != 3:
            out[i] = round(out[i] * factor)
    return out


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
    for file, out, w, h, *options in ART:
        options = options[0] if options else {}
        if only and file not in only:
            continue
        src = os.path.join(source, file)
        if not os.path.exists(src):
            print("skip (not there yet):", file)
            continue
        width, height, rgba = read_png(src)
        painted = (width, height)
        if "aspect" in options:
            width, height, rgba = trim_bars(width, height, rgba)
            width, height, rgba = crop(width, height, rgba, options["aspect"], options.get("focus", 0.5))
        if "dim" in options:
            rgba = dim(rgba, options["dim"])
        write_tga(os.path.join(root, out + ".tga"), w, h, resize(width, height, rgba, w, h))
        print("  %s.tga  (%dx%d from %dx%d%s)" % (out, w, h, painted[0], painted[1],
              ", cropped to %dx%d" % (width, height) if (width, height) != painted else ""))


if __name__ == "__main__":
    main()
