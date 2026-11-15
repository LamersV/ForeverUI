"""BLP2 (WoW texture) -> RGBA pixels, and a small PNG writer. Plain Python."""

import struct
import zlib


def _rgb565(c):
    r = (c >> 11) & 31
    g = (c >> 5) & 63
    b = c & 31
    return (r << 3 | r >> 2, g << 2 | g >> 4, b << 3 | b >> 2)


def _dxt_colors(data, pos, dxt1):
    c0, c1 = struct.unpack_from("<HH", data, pos)
    a, b = _rgb565(c0), _rgb565(c1)
    if c0 > c1 or not dxt1:
        cols = [a + (255,), b + (255,),
                tuple((2 * a[i] + b[i]) // 3 for i in range(3)) + (255,),
                tuple((a[i] + 2 * b[i]) // 3 for i in range(3)) + (255,)]
    else:
        cols = [a + (255,), b + (255,), tuple((a[i] + b[i]) // 2 for i in range(3)) + (255,), (0, 0, 0, 0)]
    bits = struct.unpack_from("<I", data, pos + 4)[0]
    return cols, bits


def decode_dxt(data, width, height, kind):
    out = bytearray(width * height * 4)
    block = 8 if kind == 1 else 16
    pos = 0
    for by in range(0, height, 4):
        for bx in range(0, width, 4):
            alphas = None
            if kind == 3:
                raw = data[pos:pos + 8]
                alphas = [((raw[i // 2] >> (4 * (i % 2))) & 15) * 17 for i in range(16)]
                cpos = pos + 8
            elif kind == 5:
                a0, a1 = data[pos], data[pos + 1]
                if a0 > a1:
                    table = [a0, a1] + [((7 - i) * a0 + i * a1) // 7 for i in range(1, 7)]
                else:
                    table = [a0, a1] + [((5 - i) * a0 + i * a1) // 5 for i in range(1, 5)] + [0, 255]
                abits = int.from_bytes(data[pos + 2:pos + 8], "little")
                alphas = [table[(abits >> (3 * i)) & 7] for i in range(16)]
                cpos = pos + 8
            else:
                cpos = pos
            cols, bits = _dxt_colors(data, cpos, kind == 1)
            for i in range(16):
                x, y = bx + (i & 3), by + (i >> 2)
                if x < width and y < height:
                    r, g, b, a = cols[(bits >> (2 * i)) & 3]
                    if alphas is not None:
                        a = alphas[i]
                    o = (y * width + x) * 4
                    out[o:o + 4] = bytes((r, g, b, a))
            pos += block
    return out


def decode(data):
    """-> (width, height, rgba bytes) of the largest mip."""
    if data[:4] != b"BLP2":
        raise ValueError("not BLP2")
    encoding, alpha_depth, alpha_type, _mips = data[8], data[9], data[10], data[11]
    width, height = struct.unpack_from("<II", data, 12)
    offset = struct.unpack_from("<I", data, 20)[0]
    size = struct.unpack_from("<I", data, 84)[0]
    mip = data[offset:offset + size]
    if encoding == 2:  # DXT
        kind = 1 if alpha_type == 0 else (3 if alpha_type == 1 else 5)
        if alpha_type == 0 and alpha_depth == 0:
            kind = 1
        return width, height, decode_dxt(mip, width, height, kind)
    if encoding == 3:  # BGRA
        out = bytearray(width * height * 4)
        for i in range(width * height):
            b, g, r, a = mip[i * 4:i * 4 + 4]
            out[i * 4:i * 4 + 4] = bytes((r, g, b, a))
        return width, height, out
    if encoding == 1:  # palette
        palette = data[148:148 + 1024]
        n = width * height
        out = bytearray(n * 4)
        for i in range(n):
            p = mip[i] * 4
            b, g, r = palette[p], palette[p + 1], palette[p + 2]
            if alpha_depth == 0:
                a = 255
            elif alpha_depth == 1:
                a = 255 if (mip[n + i // 8] >> (i % 8)) & 1 else 0
            elif alpha_depth == 4:
                a = ((mip[n + i // 2] >> (4 * (i % 2))) & 15) * 17
            else:
                a = mip[n + i]
            out[i * 4:i * 4 + 4] = bytes((r, g, b, a))
        return width, height, out
    raise ValueError("unknown BLP encoding %d" % encoding)


def write_png(path, width, height, rgba):
    raw = b"".join(b"\0" + bytes(rgba[y * width * 4:(y + 1) * width * 4]) for y in range(height))

    def chunk(kind, body):
        return struct.pack(">I", len(body)) + kind + body + struct.pack(">I", zlib.crc32(kind + body) & 0xFFFFFFFF)

    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b""))
