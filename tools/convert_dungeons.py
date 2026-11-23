"""Regenerates Map\\Data\\DungeonMaps.lua: the map of each dungeon, for our map inside it (DungeonMap.lua).

    python -I convert_dungeons.py [AddOns dir]

Taken from two installed addons:
  * OpenMap (MIT): the classic dungeons' floors (the game's own art, by file ID) and where each
    boss is on them (Data\\Forever\\DungeonMaps.lua, DungeonBosses.lua);
  * DungeonJournal (Exehn): WoW Forever's own dungeons (their drawn art, copied into
    Map\\Media\\Dungeons: the game has none of them) and their bosses' places, the bosses' encounter IDs (a kill
    reported by ENCOUNTER_END, the same number in every language) and their Portuguese names.
ForeverUI is internal, not sold (the user, 22/11/2026): its art is ours to carry.
"""

import os
import re
import shutil
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lualit import table_at  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
ADDONS = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "..")
OPENMAP = os.path.join(ADDONS, "OpenMap")
JOURNAL = os.path.join(ADDONS, "ForeverDungeonJournal")
OUT = os.path.join(HERE, "..", "Map", "Data", "DungeonMaps.lua")
ART_OUT = os.path.join(HERE, "..", "Map", "Media", "Dungeons")

# DungeonJournal's names of WoW Forever's dungeons -> the instance's map ID (GetInstanceInfo's 8th),
# from OpenMap's DungeonDrawn.lua (Alcaz Prison: the Map table, 22/11).
FOREVER = {
    "City of Dalaran": 2959,
    "The Drowned City": 2970,
    "Blackmaw Hold": 2974,
    "Excavation Site: Wetlands": 2998,
    "Ruins of Lordaeron": 2999,
    "Shaper's Terrace": 3001,
    "Krol'dok Stronghold": 3039,
    "Hall of Thanes": 3065,
    "Alcaz Prison": 2994,
}
# Classic dungeons whose bosses OpenMap has not placed: the DungeonJournal's, on the same art (its
# floor "Interface\WorldMap\<Name>\<Name><n>_" is the game's floor n, OpenMap's n-th).
CLASSIC_FROM_JOURNAL = {
    34: ["The Stockade"],
    189: ["Scarlet Monastery: Graveyard", "Scarlet Monastery: Library", "Scarlet Monastery: Armory",
          "Scarlet Monastery: Cathedral"],
    289: ["Scholomance"],
    389: ["Ragefire Chasm"],
}


def read(path):
    with open(path, encoding="utf-8") as f:
        return f.read()


def version(toc):
    m = re.search(r"^## Version:\s*(\S+)", read(toc), re.M)
    return m.group(1) if m else "?"


def as_list(t):
    if t is None:
        return []
    if isinstance(t, list):
        return t
    return [t[i] for i in sorted(k for k in t if isinstance(k, int))]


def table(path, marker, fractions=False):
    text = read(path)
    if fractions:  # (683 / 1024: a number for the parser)
        text = re.sub(r"(\d+(?:\.\d+)?)\s*/\s*(\d+(?:\.\d+)?)",
                      lambda m: repr(float(m.group(1)) / float(m.group(2))), text)
    return table_at(text, text.index(marker))[0]


def lua(v):
    if v is None:
        return "nil"
    if v is True:
        return "true"
    if v is False:
        return "false"
    if isinstance(v, float):
        return repr(round(v, 4))
    if isinstance(v, int):
        return str(v)
    if isinstance(v, str):
        return '"' + v.replace("\\", "\\\\").replace('"', '\\"') + '"'
    if isinstance(v, list):
        return "{" + ", ".join(lua(x) for x in v) + "}"
    if isinstance(v, dict):
        parts = []
        for k, x in v.items():
            if x is None:
                continue
            key = k if re.match(r"^[A-Za-z_]\w*$", k) else "[" + lua(k) + "]"
            parts.append("%s = %s" % (key, lua(x)))
        return "{" + ", ".join(parts) + "}"
    raise TypeError(type(v))


def main():
    om_maps_path = os.path.join(OPENMAP, "Data", "Forever", "DungeonMaps.lua")
    om_maps = table(om_maps_path, "ns.MapDungeonMaps = {")
    om_bosses = table(os.path.join(OPENMAP, "Data", "Forever", "DungeonBosses.lua"), "ns.MapDungeonBosses = {")
    names = dict((int(m.group(1)), m.group(2).strip())
                 for m in re.finditer(r"^\t\[(\d+)\] = \{ -- (.+)$", read(om_maps_path), re.M))
    dj_maps = table(os.path.join(JOURNAL, "Core", "Journal.lua"), "FDJ.DUNGEON_MAPS = {", fractions=True)
    encounters = table(os.path.join(JOURNAL, "Data", "RunLogEncounters.lua"), "FDJ.RUNLOG_ENCOUNTERS = {")
    content_pt = os.path.join(JOURNAL, "Localization", "Content_ptBR.lua")
    pt_bosses = table(content_pt, "FDJ.ContentLocales.ptBR.bosses = {")
    pt_dungeons = table(content_pt, "FDJ.ContentLocales.ptBR.dungeons = {")

    # boss name -> its encounter IDs (a boss may have several)
    ids = {}
    for eid, row in sorted(encounters.items()):
        row = as_list(row)  # { dungeon, boss, also = {...} }
        ids.setdefault(row[1], []).append(eid)

    def boss(name, floor, x, y):
        entry = {"n": name, "f": floor, "x": x, "y": y}
        if pt_bosses.get(name) and pt_bosses[name] != name:
            entry["pt"] = pt_bosses[name]
        if ids.get(name):
            entry["e"] = ids[name]
        return entry

    out = []
    # the classic dungeons, the game's art (OpenMap)
    for inst in sorted(om_maps):
        floors = []
        for f in as_list(om_maps[inst]):
            floors.append({"name": f.get("name"), "tiles": as_list(f["tiles"])})
        bosses = []
        for name, (floor, x, y) in sorted((om_bosses.get(inst) or {}).items(), key=lambda kv: (kv[1][0], kv[1][2])):
            bosses.append(boss(name, int(floor), float(x), float(y)))
        if not bosses:
            for dj_name in CLASSIC_FROM_JOURNAL.get(inst, []):
                d = dj_maps[dj_name]
                game_floor = []
                for f in as_list(d.get("floors")):
                    m = re.search(r"(\d+)_$", f.get("tiles") or "")
                    game_floor.append(int(m.group(1)) if m else None)
                for b in as_list(d.get("bosses")):
                    index = int(b.get("floor") or 1) - 1
                    if b.get("name") and b.get("x") and index < len(game_floor) and game_floor[index]:
                        bosses.append(boss(b["name"], game_floor[index], float(b["x"]), float(b["y"])))
            bosses.sort(key=lambda b: (b["f"], b["y"]))
        out.append((inst, names.get(inst, ""), {"floors": floors, "bosses": bosses}))
    # WoW Forever's own, the DungeonJournal's art
    for dj_name, inst in FOREVER.items():
        d = dj_maps.get(dj_name)
        if not d:
            print("not in the DungeonJournal:", dj_name)
            continue
        floors = []
        for f in as_list(d.get("floors")):
            if not f.get("texture"):
                continue
            # (the picture copied into ours, named as in the DungeonJournal's Media)
            art = f["texture"].replace("/", "\\").split("\\")[-1]
            os.makedirs(ART_OUT, exist_ok=True)
            shutil.copy2(os.path.join(JOURNAL, "Media", art + ".tga"), os.path.join(ART_OUT, art + ".tga"))
            floors.append({"name": f.get("label"), "art": art,
                           "right": f.get("texRight"), "bottom": f.get("texBottom")})
        bosses = [boss(b["name"], int(b.get("floor") or 1), float(b["x"]), float(b["y"]))
                  for b in as_list(d.get("bosses")) if b.get("name") and b.get("x")]
        entry = {"floors": floors, "bosses": bosses, "credit": "DungeonJournal"}
        e = d.get("entrance")
        if e and e.get("x"):
            entry["entrance"] = {"f": int(e.get("floor") or 1), "x": float(e["x"]), "y": float(e["y"])}
        if inst is None:
            pt = (pt_dungeons.get(dj_name) or {}).get("name")
            entry["names"] = [dj_name] + ([pt] if pt else [])
        out.append((inst if inst else dj_name, dj_name, entry))

    # New dungeons neither table above knows of (a new release of either addon): name them, so
    # FOREVER or CLASSIC_FROM_JOURNAL can take them in.
    drawn = dict((int(m.group(1)), m.group(2).strip()) for m in re.finditer(
        r"^\t\[(\d+)\] = \{ -- (.+)$", read(os.path.join(OPENMAP, "Data", "Forever", "DungeonDrawn.lua")), re.M))
    for inst, name in sorted(drawn.items()):
        if inst not in FOREVER.values():
            print("drawn by OpenMap, not in FOREVER:", inst, name)
    taken = set(FOREVER) | {n for v in CLASSIC_FROM_JOURNAL.values() for n in v}
    for dj_name in sorted(dj_maps):
        if dj_name in taken or any(n and n in dj_name for n in names.values()):
            continue
        print("in the DungeonJournal, not converted:", dj_name)

    lines = [
        "-- Generated by tools\\convert_dungeons.py from OpenMap %s (MIT: the classic dungeons' floors and"
        % version(os.path.join(OPENMAP, "OpenMap.toc")),
        "-- bosses) and DungeonJournal %s (Exehn: WoW Forever's dungeons, encounter IDs, Portuguese names)."
        % version(os.path.join(JOURNAL, "ForeverDungeonJournal.toc")),
        "-- Internal (not sold); regenerate rather than edit.",
        "--   [instance map ID (GetInstanceInfo's 8th), or a name for one with no known ID] = {",
        "--     floors = { {name, tiles = 12 file IDs (4 x 3 of 256 px, 1002 x 668 shown)} or",
        "--       {name, art = a picture in Map\\Media\\Dungeons, right/bottom = the art's share of it} },",
        "--     bosses = { {n = name, pt = in Portuguese, f = floor, x, y (0-1 on the floor), e = encounter IDs} },",
        "--     entrance = {f, x, y}, credit = whose art, names = to find it by name }",
        "local _, F = ...",
        "local ns = F.Map",
        "ns.DungeonMaps = {",
    ]
    for key, name, entry in out:
        lines.append("\t[%s] = { -- %s" % (lua(key), name))
        for field in ("credit", "names", "entrance"):
            if entry.get(field):
                lines.append("\t\t%s = %s," % (field, lua(entry[field])))
        lines.append("\t\tfloors = {")
        for f in entry["floors"]:
            lines.append("\t\t\t%s," % lua(f))
        lines.append("\t\t},")
        lines.append("\t\tbosses = {")
        for b in entry["bosses"]:
            lines.append("\t\t\t%s," % lua(b))
        lines.append("\t\t},")
        lines.append("\t},")
    lines.append("}")
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    print("wrote", OUT, len(out), "dungeons")


if __name__ == "__main__":
    main()
