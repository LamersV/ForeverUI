"""Extracts the game's talent-window and group-finder art as PNGs (local, personal use only).

  python -I extract_ui_art.py <out_dir>        (out_dir gets talents/ and groupfinder/ and atlas.json)

Atlas art (UiTextureAtlas / UiTextureAtlasMember / UiTextureAtlasElement DB2 tables, read with
db2.py) is cropped from its sheet; the per-spec classic art (TalentTab.db2: Name, BackgroundFile,
icon file ID; Interface\TalentFrame\<BackgroundFile>-TopLeft... pieces) is kept as pieces and stitched.
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import blp  # noqa: E402
from casc import Casc  # noqa: E402
from db2 import Db2  # noqa: E402

ROOT = r"D:\Programs\World of Warcraft"
CLASSES = {1: "warrior", 2: "paladin", 4: "hunter", 8: "rogue", 16: "priest", 64: "shaman",
           128: "mage", 256: "warlock", 1024: "druid"}  # TalentTab class masks
CLASS_ATLAS = ["warrior", "paladin", "hunter", "rogue", "priest", "shaman", "mage", "warlock", "druid"]
LFG_ATLASES = {
    "lfg-role-tank": "UI-LFG-RoleIcon-Tank",
    "lfg-role-healer": "UI-LFG-RoleIcon-Healer",
    "lfg-role-dps": "UI-LFG-RoleIcon-DPS",
    "lfg-role-tank-bg": "UI-LFG-RoleIcon-Tank-Background",
    "lfg-role-healer-bg": "UI-LFG-RoleIcon-Healer-Background",
    "lfg-role-dps-bg": "UI-LFG-RoleIcon-DPS-Background",
    "lfg-role-leader": "UI-LFG-RoleIcon-Leader",
    "lfg-newplayer-flag": "newplayerchat-chaticon-newcomer",
    "lfg-cat-dungeons": "groupfinder-button-dungeons",
    "lfg-cat-raids": "groupfinder-button-raids-warlords",
    "lfg-cat-quests": "groupfinder-button-questing",
    "lfg-cat-battlegrounds": "groupfinder-button-battlegrounds",
    "lfg-cat-custom": "groupfinder-button-custom-pve",
    "lfg-cat-cover": "groupfinder-button-cover",
    "lfg-cat-cover-down": "groupfinder-button-cover-down",
    "lfg-cat-cover-hover": "groupfinder-button-cover-hover",
    "lfg-roles-section-bg": "groupfinder-roles-background",
    "lfg-inset-bg": "groupfinder-background",
}


def table(casc, fid):
    return Db2(casc.file_by_id(fid))


def load_atlas(casc):
    sheets = {r: v for r, v in table(casc, 897470).rows}  # id -> [id, fileID, ?, w, h, ?]
    el = table(casc, 1989276)
    names = {}
    for i, (rid, v) in enumerate(el.rows):
        names[rid] = el.str_at(i, 0, v[0])
    mem = {}
    for rid, v in table(casc, 897532).rows:
        name = names.get(v[9])
        if name:
            mem.setdefault(name.lower(), []).append(
                dict(name=name, atlas=v[2], file=sheets[v[2]][1], sheet=(sheets[v[2]][3], sheets[v[2]][4]),
                     w=v[3], h=v[4], left=v[5], right=v[6], top=v[7], bottom=v[8]))
    return mem


_sheet_cache = {}


def crop(casc, m, path):
    key = m["file"]
    if key not in _sheet_cache:
        _sheet_cache.clear()
        _sheet_cache[key] = blp.decode(casc.file_by_id(key))
    sw, sh, px = _sheet_cache[key]
    w, h = m["right"] - m["left"], m["bottom"] - m["top"]
    out = bytearray(w * h * 4)
    for y in range(h):
        s = ((m["top"] + y) * sw + m["left"]) * 4
        out[y * w * 4:(y + 1) * w * 4] = px[s:s + w * 4]
    os.makedirs(os.path.dirname(path), exist_ok=True)
    blp.write_png(path, w, h, bytes(out))
    return w, h


def save_blp(casc, fid, path):
    d = casc.file_by_id(fid)
    if d is None:
        return None
    w, h, px = blp.decode(d)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    blp.write_png(path, w, h, px)
    return w, h, px


def stitch(pieces, path):
    """pieces: {'topleft': (w,h,px), ...} -> one PNG (TopLeft + TopRight over BottomLeft + BottomRight)."""
    tl, tr, bl, br = (pieces[k] for k in ("topleft", "topright", "bottomleft", "bottomright"))
    W, H = tl[0] + tr[0], tl[1] + bl[1]
    out = bytearray(W * H * 4)

    def put(p, ox, oy):
        for y in range(p[1]):
            out[((oy + y) * W + ox) * 4:((oy + y) * W + ox + p[0]) * 4] = p[2][y * p[0] * 4:(y + 1) * p[0] * 4]
    put(tl, 0, 0)
    put(tr, tl[0], 0)
    put(bl, 0, tl[1])
    put(br, bl[0], tl[1])
    blp.write_png(path, W, H, bytes(out))
    return W, H


def main(out_dir):
    casc = Casc(ROOT, "wowf")
    atlas = load_atlas(casc)
    report = {"atlas": {}, "talenttab": [], "missing": []}

    # Talent window: class backgrounds (atlas talent-background-<class>), as UpdateSpecBackground sets them
    for cls in CLASS_ATLAS:
        name = "talent-background-" + cls
        ms = atlas.get(name)
        if not ms:
            report["missing"].append(name)
            continue
        m = ms[0]
        size = crop(casc, m, os.path.join(out_dir, "talents", "%s-bg-atlas.png" % cls))
        report["atlas"][name] = dict(m, png="talents/%s-bg-atlas.png" % cls, size=size)

    # Classic per-spec art: TalentTab.db2 (name, BackgroundFile, icon file ID) and the -TopLeft... pieces
    tt = table(casc, 2178102)
    for i, (rid, v) in enumerate(tt.rows):
        cls = CLASSES.get(v[5])
        bg = tt.str_at(i, 1, v[1])
        name = tt.str_at(i, 0, v[0])
        spec = bg[len(cls):].lower() if cls and bg.lower().startswith(cls) else bg.lower()
        if bg.lower().startswith("mage") or cls == "mage":
            spec = bg[4:].lower()
        base = "%s-%s" % (cls, spec)
        icon = save_blp(casc, v[7], os.path.join(out_dir, "talents", base + "-icon.png"))
        pieces = {}
        for part in ("topleft", "topright", "bottomleft", "bottomright"):
            path = "interface/talentframe/%s-%s.blp" % (bg.lower(), part)
            fid = casc.id_by_name(path)
            r = fid and save_blp(casc, fid, os.path.join(out_dir, "talents", "pieces", "%s-bg-%s.png" % (base, part)))
            if r:
                pieces[part] = r
        sz = stitch(pieces, os.path.join(out_dir, "talents", base + "-bg.png")) if len(pieces) == 4 else None
        report["talenttab"].append(dict(tabID=rid, cls=cls, name=name, background=bg, order=v[3], iconFileID=v[7],
                                        iconSize=icon and icon[:2], bgSize=sz, base=base))

    # Group finder (Blizzard_GroupFinder_VanillaStyle mainline XML / lfgvanilla_constants.lua)
    for out, name in LFG_ATLASES.items():
        ms = atlas.get(name.lower())
        if not ms:
            report["missing"].append(name)
            continue
        m = ms[0]
        size = crop(casc, m, os.path.join(out_dir, "groupfinder", out + ".png"))
        report["atlas"][name] = dict(m, png="groupfinder/%s.png" % out, size=size)
    with open(os.path.join(out_dir, "atlas.json"), "w", encoding="utf-8") as f:
        json.dump(report, f, indent=1, default=list)
    print("atlas crops:", len(report["atlas"]), "talent tabs:", len(report["talenttab"]), "missing:", report["missing"])


if __name__ == "__main__":
    main(sys.argv[1])
