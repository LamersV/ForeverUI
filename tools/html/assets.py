r"""Images for the HTML mockups in docs/interfaces (uso pessoal; nada no jogo muda).

  python -I tools/html/assets.py                 the addon's own art (every .tga) -> docs/interfaces/img/<path>.png
  python -I tools/html/assets.py icon NAME ...   game icons (Interface\Icons\NAME) -> docs/interfaces/img/game/<name>.png
  python -I tools/html/assets.py file PATH ...   any game texture by path (interface/...blp) -> img/game/<basename>.png

Textures wider than 512 px are shrunk (box filter) to keep the pages light.
"""

import os
import struct
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
OUT = os.path.join(ROOT, "docs", "interfaces", "img")
sys.path.insert(0, os.path.join(ROOT, "tools", "game"))
import blp  # noqa: E402

FOLDERS = ["Media", "Theme/Media", "Hub/Media", "Hub/Glow/Media", "Map/Media", "Groups/Media"]
MAX = 512


def shrink(w, h, px):
    f = 1
    while max(w, h) // f > MAX:
        f *= 2
    if f == 1:
        return w, h, px
    nw, nh = w // f, h // f
    out = bytearray(nw * nh * 4)
    n = f * f
    for y in range(nh):
        for x in range(nw):
            acc = [0, 0, 0, 0]
            for dy in range(f):
                row = ((y * f + dy) * w + x * f) * 4
                for dx in range(f):
                    i = row + dx * 4
                    acc[0] += px[i]; acc[1] += px[i + 1]; acc[2] += px[i + 2]; acc[3] += px[i + 3]
            o = (y * nw + x) * 4
            out[o:o + 4] = bytes(v // n for v in acc)
    return nw, nh, out


def read_tga(path):
    data = open(path, "rb").read()
    idlen, kind = data[0], data[2]
    w, h = struct.unpack("<HH", data[12:16])
    bpp, desc = data[16], data[17]
    if kind not in (2, 10) or bpp not in (24, 32):
        raise ValueError("unsupported tga %s" % path)
    step = bpp // 8
    pos = 18 + idlen
    if kind == 2:
        src = data[pos:pos + w * h * step]
    else:  # run-length (the DungeonJournal's art, the 3D maps)
        out, need = bytearray(), w * h * step
        while len(out) < need:
            head = data[pos]
            pos += 1
            count = (head & 0x7F) + 1
            if head & 0x80:
                out += data[pos:pos + step] * count
                pos += step
            else:
                out += data[pos:pos + count * step]
                pos += count * step
        src = bytes(out[:need])
    if step == 3:  # no alpha: opaque
        src = b"".join(src[i:i + 3] + b"\xff" for i in range(0, len(src), 3))
    px = bytearray(w * h * 4)
    px[0::4], px[1::4], px[2::4], px[3::4] = src[2::4], src[1::4], src[0::4], src[3::4]
    if not desc & 0x20:  # bottom-left origin
        rows = [px[y * w * 4:(y + 1) * w * 4] for y in range(h)]
        px = bytearray(b"".join(reversed(rows)))
    return w, h, px


def save(path, w, h, px):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    w, h, px = shrink(w, h, px)
    blp.write_png(path, w, h, px)


def own():
    count = 0
    for folder in FOLDERS:
        base = os.path.join(ROOT, folder)
        for dirpath, _dirs, files in os.walk(base):
            for name in files:
                if not name.lower().endswith(".tga"):
                    continue
                src = os.path.join(dirpath, name)
                rel = os.path.relpath(src, ROOT).replace("\\", "/")[:-4] + ".png"
                dst = os.path.join(OUT, rel)
                if os.path.exists(dst) and os.path.getmtime(dst) >= os.path.getmtime(src):
                    continue
                save(dst, *read_tga(src))
                count += 1
    print("own art:", count, "converted")


def game(paths):
    from casc import Casc
    casc = Casc(r"D:\Programs\World of Warcraft", "wowf")
    for path in paths:
        name = os.path.basename(path)[:-4].lower()
        dst = os.path.join(OUT, "game", name + ".png")
        if os.path.exists(dst):
            continue
        fid = casc.id_by_name(path)
        data = fid and casc.file_by_id(fid)
        if not data:
            print("missing:", path)
            continue
        save(dst, *blp.decode(data))
        print("ok:", name)


if __name__ == "__main__":
    args = sys.argv[1:]
    if not args:
        own()
    elif args[0] == "icon":
        game(["interface/icons/%s.blp" % n.lower().replace("\\", "/").split("/")[-1] for n in args[1:]])
    elif args[0] == "file":
        game([p.lower().replace("\\", "/") if p.lower().endswith(".blp") else p.lower().replace("\\", "/") + ".blp"
              for p in args[1:]])
