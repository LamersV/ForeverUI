"""Builds the "real" map of each dungeon from the game's own minimap pictures (what the minimap
draws inside it), for our dungeon map's second view (Map\\DungeonMap.lua). Read-only on the game.

    python -P dungeon_real.py                 every dungeon of Map\\Data\\DungeonMaps.lua
    python -P dungeon_real.py --survey 70     one dungeon's rooms and their heights (to set floors)
    python -P dungeon_real.py --preview DIR   also writes each floor as a PNG there

After OpenMap's tools/map-dungeons/minimap.py (MIT, https://github.com/openmap-world/openmap), each
step as it is there:
  * the instance's WDT places its buildings (WMO, MODF: the global one, or the object files of a
    dungeon with terrain), and has its terrain's minimap pictures (MAID: 533 1/3 yards each);
  * a building's root lists its rooms (MOGI: flags, box); a room inside (flag 0x2000) has its
    pictures in WMOMinimapTexture: 2 px a yard, 128-yard blocks from its box's corner;
  * all laid out from above, the higher rooms over the lower ones; a floor per height band of
    FLOORS (set by hand where the rooms overlap), else one.
Tables (Map: each instance's WDT; WMOMinimapTexture) from wago.tools' public CSVs of this build,
kept in temp\\jogo\\db2. Needs Pillow (python -m pip install --user pillow).

Writes Map\\Media\\DungeonsReal\\<mapID>_<floor>_<n>.tga (4 x 3 tiles of 256 px, 1002 x 668 shown)
and Map\\Data\\DungeonReal.lua.
"""
import csv
import io
import math
import os
import re
import struct
import sys
import time
import urllib.request

from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from casc import Casc  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
ADDON = os.path.normpath(os.path.join(HERE, "..", ".."))
GAME = r"D:\Programs\World of Warcraft"
CACHE = os.path.join(ADDON, "temp", "jogo", "db2")
OUT_ART = os.path.join(ADDON, "Map", "Media", "DungeonsReal")
OUT_DATA = os.path.join(ADDON, "Map", "Data", "DungeonReal.lua")
MAPS = os.path.join(ADDON, "Map", "Data", "DungeonMaps.lua")
UA = {"User-Agent": "foui-tools/1"}

PIC_W, PIC_H = 1002, 668
O = 32 * 1600 / 3  # yards from the world's corner to its middle
TILE = 1600 / 3
INTERIOR = 0x2000
DRAW_PX = 2  # px a yard the pictures are laid at (their own), then fitted to the page
PAD = 6  # yards round a floor's rooms
GAP, KEEP, SPREAD = 150, 0.1, 4  # parts far apart (Dungeon.parts)
BACK = (13, 10, 8)

# Floors set by hand: [mapID] = [(name, lowest, highest room floor height), ...]. Others: one floor.
FLOORS = {
    2999: [("Lordaeron", 0, 200), ("The Undercity", -200, 0)],  # OpenMap's minimap.json
}


def get(url, path):
    if os.path.exists(path) and os.path.getsize(path) > 50:
        return path
    for _ in range(3):
        try:
            print("  fetching", url, flush=True)
            data = urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=60).read()
            with open(path, "wb") as f:
                f.write(data)
            time.sleep(0.3)
            return path
        except Exception as e:  # noqa: BLE001
            print("  failed:", e, flush=True)
            time.sleep(2)
    sys.exit("couldn't fetch " + url)


def table(name, build):
    os.makedirs(CACHE, exist_ok=True)
    path = get("https://wago.tools/db2/%s/csv?build=%s" % (name, build), os.path.join(CACHE, "%s-%s.csv" % (name, build)))
    with open(path, encoding="utf-8") as f:
        return list(csv.DictReader(f))


def chunks(data):
    out, i = [], 0
    while i + 8 <= len(data):
        tag = data[i:i + 4][::-1].decode("latin-1")
        size = struct.unpack_from("<I", data, i + 4)[0]
        out.append((tag, data[i + 8:i + 8 + size]))
        i += 8 + size
    return out


def modf(d):
    out = []
    for k in range(len(d) // 64):
        fid, uid = struct.unpack_from("<II", d, k * 64)
        pos = struct.unpack_from("<3f", d, k * 64 + 8)
        rot = struct.unpack_from("<3f", d, k * 64 + 20)
        scale = struct.unpack_from("<H", d, k * 64 + 62)[0]
        out.append({"fid": fid, "uid": uid, "pos": pos, "yaw": rot[1], "scale": (scale or 1024) / 1024})
    return out


def blp(data):
    try:
        return Image.open(io.BytesIO(data)).convert("RGBA")
    except Exception:  # noqa: BLE001  (uncompressed BGRA, which PIL's reader doesn't take)
        w, h = struct.unpack("<II", data[12:20])
        off = struct.unpack("<16I", data[20:84])[0]
        return Image.frombytes("RGBA", (w, h), data[off:off + w * h * 4], "raw", "BGRA")


class Reader:
    def __init__(self, casc):
        self.casc = casc

    def read(self, fid):
        try:
            data = self.casc.file_by_id(fid)
        except Exception:  # noqa: BLE001  (encrypted)
            data = None
        if data is None:
            raise KeyError(fid)
        return data


class Dungeon:
    """An instance map's rooms (inside groups with pictures) and terrain tiles."""

    def __init__(self, files, mid, wdt, blocks):
        self.files, self.mid = files, mid
        cd = dict(chunks(files.read(wdt)))
        placed, self.tiles = [], []
        if "MODF" in cd:
            placed += modf(cd["MODF"])
        if "MAIN" in cd and "MAID" in cd:
            seen = set()
            for n in range(64 * 64):
                if not struct.unpack_from("<I", cd["MAIN"], n * 8)[0] & 1:
                    continue
                ids = struct.unpack_from("<8I", cd["MAID"], n * 32)
                ty, tx = divmod(n, 64)
                if ids[7]:
                    self.tiles.append((tx, ty, ids[7]))
                if not ids[1]:
                    continue
                try:
                    obj = files.read(ids[1])
                except KeyError:
                    continue
                for tag, d in chunks(obj):
                    if tag != "MODF":
                        continue
                    for p in modf(d):
                        if p["uid"] not in seen:
                            seen.add(p["uid"])
                            placed.append(p)
        self.groups = []
        roots = {}
        for p in placed:
            if p["fid"] not in roots:
                try:
                    rc = dict(chunks(files.read(p["fid"])))
                    ng = struct.unpack_from("<I", rc["MOHD"], 4)[0]
                    roots[p["fid"]] = (struct.unpack_from("<I", rc["MOHD"], 32)[0],
                                       [(struct.unpack_from("<I", rc["MOGI"], g * 32)[0],
                                         struct.unpack_from("<6f", rc["MOGI"], g * 32 + 4)) for g in range(ng)])
                except Exception:  # noqa: BLE001
                    roots[p["fid"]] = None
            root = roots[p["fid"]]
            if not root:
                continue
            wid, groups = root
            for g, rows in sorted(blocks.get(wid, {}).items()):
                if g >= len(groups) or not groups[g][0] & INTERIOR:
                    continue
                box = groups[g][1]
                pics = []
                for bx, by, fid in rows:
                    try:
                        data = files.read(fid)
                    except KeyError:
                        continue
                    if data[:4] != b"BLP2":
                        continue
                    w, h = struct.unpack("<II", data[12:20])
                    pics.append((fid, w, h, box[0] + bx * 128, box[1] + by * 128))
                if pics:
                    self.groups.append({"id": "%d:%d" % (p["uid"], g), "p": p, "g": g, "pics": pics,
                                        "z0": p["pos"][1] + box[2] * p["scale"], "z1": p["pos"][1] + box[5] * p["scale"]})

    @staticmethod
    def world(p, lx, ly):
        """A WMO's local (x, y) -> yards (east, south) on the instance's map."""
        a = math.radians(p["yaw"] + 180)
        s = p["scale"]
        X = O - p["pos"][2] + (lx * math.cos(a) - ly * math.sin(a)) * s
        Y = O - p["pos"][0] + (lx * math.sin(a) + ly * math.cos(a)) * s
        return O - Y, O - X

    def corners(self, grp):
        for _, w, h, lx0, ly0 in grp["pics"]:
            for c, r in ((0, 0), (w, 0), (0, h), (w, h)):
                yield self.world(grp["p"], lx0 + c / 2, ly0 + (h - r) / 2)

    def extent(self, groups):
        pts = [pt for g in groups for pt in self.corners(g)]
        if not pts:
            return None
        return (min(p[0] for p in pts), min(p[1] for p in pts), max(p[0] for p in pts), max(p[1] for p in pts))

    def band(self, lo, hi):
        return [g for g in self.groups if lo <= g["z0"] <= hi]

    def parts(self):
        """The rooms in parts far apart (a wing each: Scarlet Monastery's, Dire Maul's), else all in one.
        Rooms within GAP yards of each other are one part; a part with less than KEEP of the pictures
        is left out (the scenery's houses round a dungeon with terrain: Shadowfang Keep's). Apart only
        when they lie far apart (the whole is SPREAD times their area)."""
        boxes = [self.extent([g]) for g in self.groups]
        parent = list(range(len(boxes)))

        def find(i):
            while parent[i] != i:
                parent[i] = parent[parent[i]]
                i = parent[i]
            return i

        def gap(a, b):
            return max(a[0] - b[2], b[0] - a[2], a[1] - b[3], b[1] - a[3], 0)

        for i in range(len(boxes)):
            for j in range(i + 1, len(boxes)):
                if gap(boxes[i], boxes[j]) <= GAP:
                    parent[find(i)] = find(j)
        clusters = {}
        for i in range(len(boxes)):
            clusters.setdefault(find(i), []).append(i)
        total = sum(len(g["pics"]) for g in self.groups)
        parts = [[self.groups[i] for i in c] for c in clusters.values()]
        parts = [p for p in parts if sum(len(g["pics"]) for g in p) >= KEEP * total]
        if len(parts) <= 1:
            return parts or [self.groups]

        def area(e):
            return (e[2] - e[0]) * (e[3] - e[1])
        whole = area(self.extent(self.groups))
        if whole < SPREAD * sum(area(self.extent(p)) for p in parts):
            return [[g for p in parts for g in p]]
        # west to east, then north to south
        return sorted(parts, key=lambda p: (round(self.extent(p)[0] / 200), self.extent(p)[1]))

    def draw(self, groups, px=DRAW_PX):
        """A part's picture at px a yard: its rooms over the terrain (the ground in and round
        them), or the terrain alone where there are no rooms."""
        terrain = not groups and self.tiles
        if terrain:
            xs = [t[0] for t in self.tiles]
            ys = [t[1] for t in self.tiles]
            rect = (min(xs) * TILE, min(ys) * TILE, (max(xs) + 1) * TILE, (max(ys) + 1) * TILE)
            px = min(px, 2048 / max(rect[2] - rect[0], rect[3] - rect[1]))
        else:
            rect = self.extent(groups)
            if not rect:
                return None, None
            rect = (rect[0] - PAD, rect[1] - PAD, rect[2] + PAD, rect[3] + PAD)
        W, H = max(1, int((rect[2] - rect[0]) * px)), max(1, int((rect[3] - rect[1]) * px))
        canvas = Image.new("RGBA", (W, H), BACK + (255,))
        for tx, ty, fid in self.tiles:
            e0, s0 = tx * TILE, ty * TILE
            if e0 > rect[2] or s0 > rect[3] or e0 + TILE < rect[0] or s0 + TILE < rect[1]:
                continue
            try:
                img = blp(self.files.read(fid))
            except KeyError:
                continue
            size = int(round(TILE * px))
            img = img.resize((size, size), Image.BILINEAR)
            # (paste: the tile may start left of or above the canvas)
            canvas.paste(img, (int(round((e0 - rect[0]) * px)), int(round((s0 - rect[1]) * px))), img)
        for grp in sorted(groups, key=lambda g: g["z0"]):  # (higher rooms over lower ones)
            for fid, w, h, lx0, ly0 in grp["pics"]:
                img = blp(self.files.read(fid))

                def f(c, r, grp=grp, lx0=lx0, ly0=ly0, h=h):
                    return self.world(grp["p"], lx0 + c / 2, ly0 + (h - r) / 2)
                o, cx, cy = [((e - rect[0]) * px, (s - rect[1]) * px) for e, s in (f(0, 0), f(1, 0), f(0, 1))]
                a, b, c_, d = cx[0] - o[0], cy[0] - o[0], cx[1] - o[1], cy[1] - o[1]
                # (only the box the picture lands in is transformed, not the whole canvas)
                xs = [o[0], o[0] + a * w, o[0] + b * h, o[0] + a * w + b * h]
                ys = [o[1], o[1] + c_ * w, o[1] + d * h, o[1] + c_ * w + d * h]
                x0, y0 = max(0, int(min(xs))), max(0, int(min(ys)))
                x1, y1 = min(W, int(math.ceil(max(xs)))), min(H, int(math.ceil(max(ys))))
                if x1 <= x0 or y1 <= y0:
                    continue
                ox, oy = o[0] - x0, o[1] - y0
                det = a * d - b * c_
                ia, ib, ic, id_ = d / det, -b / det, -c_ / det, a / det
                t = img.transform((x1 - x0, y1 - y0), Image.AFFINE,
                                  (ia, ib, -(ia * ox + ib * oy), ic, id_, -(ic * ox + id_ * oy)),
                                  resample=Image.BILINEAR)
                canvas.alpha_composite(t, (x0, y0))
        return canvas.convert("RGB"), rect


def page_of(img):
    """The floor fitted into the dungeon map's picture, in the middle (a 1024 x 768 page)."""
    W, H = img.size
    k = min(PIC_W / W, PIC_H / H)
    w, h = max(1, int(round(W * k))), max(1, int(round(H * k)))
    page = Image.new("RGB", (1024, 768), BACK)
    page.paste(img.resize((w, h), Image.LANCZOS), ((PIC_W - w) // 2, (PIC_H - h) // 2))
    return page


def dungeons():
    """The instances our dungeon map knows (Data\\DungeonMaps.lua's numeric keys) and their names."""
    with open(MAPS, encoding="utf-8") as f:
        return [(int(m.group(1)), m.group(2).strip()) for m in re.finditer(r"^\t\[(\d+)\] = \{ -- (.*)$", f.read(), re.M)]


def install():
    casc = Casc(GAME, "wowf")
    build = casc.version
    blocks = {}
    for r in table("WMOMinimapTexture", build):
        blocks.setdefault(int(r["WMOID"]), {}).setdefault(int(r["GroupNum"]), []).append(
            (int(r["BlockX"]), int(r["BlockY"]), int(r["FileDataID"])))
    wdts = {int(r["ID"]): int(r["WdtFileDataID"] or 0) for r in table("Map", build)}
    return Reader(casc), blocks, wdts, build


def main():
    args = sys.argv[1:]
    files, blocks, wdts, build = install()
    if "--survey" in args:
        mid = int(args[args.index("--survey") + 1])
        d = Dungeon(files, mid, wdts[mid], blocks)
        print("terrain tiles:", len(d.tiles))
        for g in sorted(d.groups, key=lambda g: g["z0"]):
            e = d.extent([g])
            print("%-14s z %7.1f .. %7.1f  pictures %3d  %s" % (g["id"], g["z0"], g["z1"], len(g["pics"]),
                                                               [round(v) for v in e]))
        return
    preview = args[args.index("--preview") + 1] if "--preview" in args else None
    os.makedirs(OUT_ART, exist_ok=True)
    for f in os.listdir(OUT_ART):  # (a floor taken out: its tiles go too)
        if f.endswith((".tga", ".blp")):
            os.remove(os.path.join(OUT_ART, f))
    if preview:
        os.makedirs(preview, exist_ok=True)
    lines = [
        "-- Generated by tools\\game\\dungeon_real.py from the game's minimap pictures (build %s): do not edit." % build,
        "-- [instance map ID] = { {name = the floor's (nil: the only one), tiles = 12 pictures in",
        "-- Map\\Media\\DungeonsReal (4 x 3 of 256 px, 1002 x 668 shown)} }",
        "local _, F = ...",
        "local ns = F.Map",
        "ns.DungeonReal = {",
    ]
    for mid, name in dungeons():
        if not wdts.get(mid):
            print("%d %s: no WDT in the Map table" % (mid, name))
            continue
        try:
            d = Dungeon(files, mid, wdts[mid], blocks)
        except KeyError:
            print("%d %s: its WDT is not readable here (encrypted, or not installed)" % (mid, name))
            continue
        if mid in FLOORS:
            floors = [(fname, d.band(lo, hi)) for fname, lo, hi in FLOORS[mid]]
        else:
            floors = [(None, part) for part in d.parts()]
        out = []
        for index, (fname, groups) in enumerate(floors, 1):
            img, _ = d.draw(groups)
            if img is None:
                continue
            page = page_of(img)
            tiles = []
            for n in range(12):
                col, row = n % 4, n // 4
                tile = "%d_%d_%d" % (mid, index, n + 1)
                # TGA of 24 bits, RLE: as the DungeonJournal's pictures, which the game shows. (Pillow's
                # BLP2 of 256 colours was smaller, but the game drew it green: not loaded, 22/11.)
                piece = page.crop((col * 256, row * 256, col * 256 + 256, row * 256 + 256))
                piece.save(os.path.join(OUT_ART, tile + ".tga"), compression="tga_rle")
                tiles.append('"%s"' % tile)
            if preview:
                page.crop((0, 0, PIC_W, PIC_H)).save(os.path.join(preview, "%d_%d.png" % (mid, index)))
            out.append("\t\t{%stiles = {%s}}," % (('name = "%s", ' % fname) if fname else "", ", ".join(tiles)))
        print("%d %s: %d floor(s), %d rooms, %d terrain tiles" % (mid, name, len(out), len(d.groups), len(d.tiles)))
        if out:
            lines.append("\t[%d] = { -- %s" % (mid, name))
            lines += out
            lines.append("\t},")
    lines.append("}")
    with open(OUT_DATA, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    print("wrote", OUT_DATA)


if __name__ == "__main__":
    main()
