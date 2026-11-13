"""Extracts the classic world maps (_c60) and the minimap art of the Forever build.

Output (out_dir):
  worldmap/<zone>/blp/*.blp        the game's files, untouched
  worldmap/<zone>/<zone>.png       the base map, its 12 tiles joined (1002 x 668)
  worldmap/<zone>/overlays/*.png   the explored-area pieces, one PNG each
  minimap/blp/*.blp, minimap/*.png the minimap art (icons, arrows, tracking)
"""

import os
import re
import sys
from multiprocessing import Pool

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from casc import Casc  # noqa: E402
import blp  # noqa: E402

ROOT = r"D:\Programs\World of Warcraft"
casc = None


def init():
    global casc
    casc = Casc(ROOT, "wowf")


def save(job):
    fid, name, out_blp, out_png = job
    data = casc.file_by_id(fid)
    if data is None:
        return name, None
    os.makedirs(os.path.dirname(out_blp), exist_ok=True)
    with open(out_blp, "wb") as f:
        f.write(data)
    if out_png and data[:4] == b"BLP2":
        try:
            w, h, px = blp.decode(data)
            os.makedirs(os.path.dirname(out_png), exist_ok=True)
            blp.write_png(out_png, w, h, px)
            return name, (w, h)
        except Exception as e:  # noqa: BLE001
            return name, "error: %s" % e
    return name, "raw"


def stitch(zone_dir, zone):
    """Joins <zone>1..12 (4 x 3 tiles of 256) into one PNG of the visible 1002 x 668."""
    tiles = []
    for i in range(1, 13):
        path = os.path.join(zone_dir, "blp", "%s%d.blp" % (zone, i))
        if not os.path.exists(path):
            return False
        tiles.append(blp.decode(open(path, "rb").read()))
    width, height = 1002, 668
    out = bytearray(width * height * 4)
    for i, (tw, th, px) in enumerate(tiles):
        ox, oy = (i % 4) * 256, (i // 4) * 256
        for y in range(th):
            if oy + y >= height:
                break
            row_w = min(tw, width - ox)
            if row_w <= 0:
                continue
            dst = ((oy + y) * width + ox) * 4
            src = y * tw * 4
            out[dst:dst + row_w * 4] = px[src:src + row_w * 4]
    blp.write_png(os.path.join(zone_dir, zone + ".png"), width, height, out)
    return True


def main():
    out_dir = sys.argv[1]
    here = os.path.dirname(os.path.abspath(__file__))
    jobs, zones = [], set()
    for line in open(os.path.join(here, "present.csv"), encoding="utf-8"):
        fid, name = line.strip().split(";", 1)
        fid = int(fid)
        parts = name.split("/")
        file = parts[-1]
        if parts[1] == "worldmap" and len(parts) == 4 and parts[2].endswith("_c60"):
            zone = parts[2]
            zones.add(zone)
            zone_dir = os.path.join(out_dir, "worldmap", zone)
            base = re.fullmatch(re.escape(zone) + r"\d+\.blp", file)
            png = None if base else os.path.join(zone_dir, "overlays", file[:-4] + ".png")
            jobs.append((fid, name, os.path.join(zone_dir, "blp", file), png))
        elif parts[1] == "minimap" and len(parts) <= 4 and parts[2] != "torghast" and file.endswith(".blp"):
            sub = parts[2:-1]
            jobs.append((fid, name, os.path.join(out_dir, "minimap", "blp", *sub, file),
                         os.path.join(out_dir, "minimap", *sub, file[:-4] + ".png")))
    print("files:", len(jobs), "zones:", len(zones), flush=True)
    errors = 0
    with Pool(8, initializer=init) as pool:
        for i, (name, result) in enumerate(pool.imap_unordered(save, jobs, chunksize=8)):
            if result is None or (isinstance(result, str) and result.startswith("error")):
                errors += 1
                print("  !", name, result, flush=True)
            if (i + 1) % 300 == 0:
                print("  %d/%d" % (i + 1, len(jobs)), flush=True)
    print("extracted, errors:", errors, flush=True)
    joined = 0
    for zone in sorted(zones):
        if stitch(os.path.join(out_dir, "worldmap", zone), zone):
            joined += 1
        else:
            print("  no full base map:", zone)
    print("base maps joined:", joined, "of", len(zones), flush=True)


if __name__ == "__main__":
    main()
