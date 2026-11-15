"""Writes Media/Pins/party_dot.tga: the mark of a group member on our maps.

A smooth white disc with a dark ring, as on retail. The game tints it with the
member's class color (vertex color): the white turns into the class color, the
ring stays dark. Plain Python, no Pillow needed.

    python tools/make_party_dot.py
"""

import os
import struct

SIZE = 64        # power of two for the game
OUTER = 30.0     # radius of the whole mark, in pixels of SIZE
RING = 5.0       # width of the dark ring (about 1.2 px at the minimap's 14 px)
RING_SHADE = 0.08  # the ring's gray (0 black, 1 white)
SAMPLES = 4      # supersampling per axis, for smooth edges


def pixel(x, y):
    """(gray, alpha) of one pixel, averaged over SAMPLES x SAMPLES points."""
    center = SIZE / 2.0
    inner = OUTER - RING
    gray = alpha = 0.0
    for sy in range(SAMPLES):
        for sx in range(SAMPLES):
            px = x + (sx + 0.5) / SAMPLES - center
            py = y + (sy + 0.5) / SAMPLES - center
            d = (px * px + py * py) ** 0.5
            if d <= inner:
                gray += 1.0
                alpha += 1.0
            elif d <= OUTER:
                gray += RING_SHADE
                alpha += 1.0
    n = SAMPLES * SAMPLES
    if alpha == 0:
        return 0.0, 0.0
    return gray / alpha, alpha / n


def main():
    body = bytearray()
    for y in range(SIZE):
        for x in range(SIZE):
            gray, alpha = pixel(x, y)
            v = round(gray * 255)
            body += bytes((v, v, v, round(alpha * 255)))  # BGRA
    # 32-bit uncompressed, top-left origin, 8 alpha bits
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, SIZE, SIZE, 32, 0x28)
    root = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "Map")  # the Map part of ForeverUI
    path = os.path.join(root, "Media", "Pins", "party_dot.tga")
    with open(path, "wb") as f:
        f.write(header + bytes(body))
    print("wrote", path)


if __name__ == "__main__":
    main()
