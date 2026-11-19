"""Writes Theme/Media/corner_*.tga and notch_*.tga: the rounded corners of the bars' fill.

The bars' fill (Theme/Media/fill.tga, a nine-slice of SLICE px margins) has rounded corners.
UnitFrames/Layout.lua rounds the incoming-heal stretch with them:

  corner_tl/tr/bl/br  white, the alpha of fill.tga's corner: masks that round the heal's end
                      at the bar's end (CLAMPTOWHITE: the rest of the stretch untouched)
  notch_tr/br         white, the opposite alpha (1 - corner): the bit of track the health's
                      rounded end leaves bare at its two right corners, filled in the heal's
                      colour where the heal goes on past it

Plain Python, no Pillow needed.

    python tools/make_bar_corners.py
"""

import os
import struct

HERE = os.path.dirname(os.path.abspath(__file__))
MEDIA = os.path.join(HERE, "..", "Theme", "Media")
SLICE = 8  # T.slice.box (Theme/Tokens.lua)


def read_tga(path):
    """(width, height, rows of alpha, top row first) of a 32-bit TGA, plain or RLE."""
    data = open(path, "rb").read()
    id_len, kind = data[0], data[2]
    width, height = struct.unpack("<HH", data[12:16])
    bpp, desc = data[16] // 8, data[17]
    assert bpp == 4, "fill.tga must be 32-bit"
    pos, pixels = 18 + id_len, []
    if kind == 2:
        for _ in range(width * height):
            pixels.append(data[pos:pos + 4])
            pos += 4
    elif kind == 10:
        while len(pixels) < width * height:
            head = data[pos]
            pos += 1
            count = (head & 127) + 1
            if head & 128:
                pixels += [data[pos:pos + 4]] * count
                pos += 4
            else:
                for _ in range(count):
                    pixels.append(data[pos:pos + 4])
                    pos += 4
    else:
        raise ValueError("unsupported TGA kind %d" % kind)
    rows = [[p[3] for p in pixels[y * width:(y + 1) * width]] for y in range(height)]
    if not desc & 32:  # bottom row first in the file
        rows.reverse()
    return width, height, rows


def write_tga(path, rows):
    """A white 32-bit TGA with these alphas (top row first)."""
    height, width = len(rows), len(rows[0])
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, width, height, 32, 8 | 32)
    body = bytearray()
    for row in rows:
        for alpha in row:
            body += bytes((255, 255, 255, alpha))
    with open(path, "wb") as out:
        out.write(header + bytes(body))


def main():
    width, height, rows = read_tga(os.path.join(MEDIA, "fill.tga"))
    corners = {
        "tl": [row[:SLICE] for row in rows[:SLICE]],
        "tr": [row[width - SLICE:] for row in rows[:SLICE]],
        "bl": [row[:SLICE] for row in rows[height - SLICE:]],
        "br": [row[width - SLICE:] for row in rows[height - SLICE:]],
    }
    for name, alpha in corners.items():
        write_tga(os.path.join(MEDIA, "corner_%s.tga" % name), alpha)
    for name in ("tr", "br"):
        notch = [[255 - a for a in row] for row in corners[name]]
        write_tga(os.path.join(MEDIA, "notch_%s.tga" % name), notch)
    print("corner_tl/tr/bl/br, notch_tr/br written to", os.path.normpath(MEDIA))


if __name__ == "__main__":
    main()
