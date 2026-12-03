"""Regenerates ForeverMap's Data files from an installed MapUtils (personal use only).

    python -I convert_maputils.py [MapUtils dir] [ForeverUI Map dir]

Writes Data\\Dungeons.lua, Piers.lua, Graveyards.lua, Names.lua, QuestGivers.lua and Convergences.lua with
MapUtils' Forever rules applied (forever-only entries kept, TBC and build-gated ones left out,
the Forever positions used where it has them).
"""

import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from lualit import Parser, table_at  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "..", "MapUtils")
OUT = sys.argv[2] if len(sys.argv) > 2 else os.path.join(HERE, "..", "Map")
# MapUtils' version (its Camelot toc), stamped in every file: what the data was taken from
_toc = open(os.path.join(SRC, "MapUtils_Camelot.toc"), encoding="utf-8").read()
_version = re.search(r"^## Version:\s*(\S+)", _toc, re.M)
VERSION = _version.group(1) if _version else "?"
HEADER = ("-- Generated from MapUtils %s (D4KiR, all rights reserved) for personal use. Do not distribute.\n"
          % VERSION)
# ForeverUI's map namespace (the files were ForeverMap's own addon table before the merge)
PREAMBLE = "local _, F = ...\nlocal ns = F.Map\n"
QUEST_FIELDS = 17  # the quest info fields ForeverMap reads (level, side, requirements...)


def read(*parts):
    return open(os.path.join(SRC, *parts), encoding="utf-8").read()


def write(name, text):
    with open(os.path.join(OUT, "Data", name), "w", encoding="utf-8", newline="\n") as f:
        f.write(text)


def get(t, k, default=None):
    if isinstance(t, dict):
        return t.get(k, default)
    if isinstance(k, int) and 1 <= k <= len(t):
        return t[k - 1]
    return default


def items(t):
    if isinstance(t, list):
        return t
    return [t[i] for i in sorted(k for k in t if isinstance(k, int))]


def lua(v):
    if v is None:
        return "nil"
    if v is True:
        return "true"
    if v is False:
        return "false"
    if isinstance(v, float):
        return repr(round(v, 5))
    if isinstance(v, int):
        return str(v)
    if isinstance(v, str):
        return '"' + v.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'
    if isinstance(v, list):
        return "{" + ", ".join(lua(x) for x in v) + "}"
    if isinstance(v, dict):
        parts = []
        for k, x in v.items():
            key = k if isinstance(k, str) and re.match(r"^[A-Za-z_]\w*$", k) else "[" + lua(k) + "]"
            parts.append("%s = %s" % (key, lua(x)))
        return "{" + ", ".join(parts) + "}"
    raise ValueError(v)


def map_table(var, data):
    lines = [HEADER, PREAMBLE, "ns.%s = {\n" % var]
    for map_id in sorted(data):
        lines.append("\t[%d] = {\n" % map_id)
        for entry in data[map_id]:
            lines.append("\t\t%s,\n" % lua(entry))
        lines.append("\t},\n")
    lines.append("}\n")
    return "".join(lines)


def round5(v):
    return round(v, 5)


# --- dungeon entrances and piers (pins.lua) -------------------------------------
pins = read("pins.lua")

dungeons = {}
added = []
for m in re.finditer(r"\nAddDungeon\(", pins):
    info, end = table_at(pins, m.end())
    positions, _ = table_at(pins, end)
    if not get(info, "tbc"):
        added.append((info, positions))
# An entrance Forever names apart ("Maraudon (Orange Entrance)": renamed by forever.name, or a
# Forever-only pin of the same instance) keeps the dungeon's own name in b, so the pin still
# finds the dungeon's runs. (Not by instanceMap alone: Dire Maul's wings share one.)
base = {}
for info, _ in added:
    if isinstance(get(info, "instanceMap"), int) and not get(info, "foreverOnly"):
        base.setdefault(info["instanceMap"], info["name"])
for info, positions in added:
    for map_id, pos in positions.items():
        x, y, name = get(pos, 1), get(pos, 2), info["name"]
        forever = get(pos, "forever")
        if forever:  # Forever's own spot, sometimes with its own name ({x, y, name = ...})
            x, y = get(forever, 1), get(forever, 2)
            name = get(forever, "name", name)
        entry = {"n": name, "x": round5(x), "y": round5(y)}
        own = info["name"] if name != info["name"] else (
            get(info, "foreverOnly") and base.get(get(info, "instanceMap")))
        if own and own != name:
            entry["b"] = own
        for src, dst in (("minLevel", "min"), ("maxLevel", "max"), ("entrance", "e"), ("contains", "c"), ("lfg", "lfg")):
            if get(info, src):
                entry[dst] = info[src]
        dungeons.setdefault(map_id, []).append(entry)

piers = {}
for m in re.finditer(r"\npiers\[(\d+)\]\s*=\s*", pins):
    map_id = int(m.group(1))
    for pier in items(table_at(pins, m.end())[0]):
        if get(pier, "minBuildNr") is not None:
            continue
        x, y = pier["x"], pier["y"]
        if get(pier, "forever"):
            x, y = pier["forever"]
        entry = {"n": pier["name"], "x": round5(x), "y": round5(y)}
        for src, dst in (("faction", "f"), ("transport", "t"), ("nameMapID", "nm")):
            if get(pier, src):
                entry[dst] = pier[src]
        entry["r"] = [dict([("m", get(r, "mapID"))] + ([("d", r["dest"])] if get(r, "dest") else []))
                      for r in items(get(pier, "routes", [])) if get(r, "minBuildNr") is None]
        piers.setdefault(map_id, []).append(entry)

write("Dungeons.lua", map_table("dungeons", dungeons))
write("Piers.lua", map_table("piers", piers))

# --- graveyards: the spirit healers' places (MapUtils.SPIRITHEALERS, per uiMapID) --
healers, _ = table_at(pins, pins.index("MapUtils.SPIRITHEALERS ="))
graveyards = {}
for map_id, lst in healers.items():
    for spot in items(lst):
        if get(spot, "kind", "spirithealer") != "spirithealer":
            continue
        graveyards.setdefault(map_id, []).append({"x": round5(spot["x"]), "y": round5(spot["y"])})
write("Graveyards.lua", map_table("graveyards", graveyards))

# --- ptBR names -----------------------------------------------------------------
names = re.findall(r'MapUtils:AddName\("ptBR", (".*?"), (".*?")\)\s*$', read("locale", "names.lua"), re.M)
write("Names.lua", HEADER + PREAMBLE + 'if GetLocale() ~= "ptBR" then return end\n' + "ns.names = {\n"
      + "".join("\t[%s] = %s,\n" % pair for pair in names) + "}\n")

# --- quest givers (same compact format; quest info cut to the fields used) -----
q = read("data", "forever", "questgivers.lua")
givers_at = q.index("MapUtils.QUESTGIVERS = {")
info_at = q.index("MapUtils.QUESTINFO = {")
givers = q[givers_at:info_at].replace("MapUtils.QUESTGIVERS = {", "ns.questGivers = {", 1)
# Since 1.10.1 an entry can carry [6] = kind (1 object, 2+ an item that starts the quest: dropped,
# in a dungeon, world drop, sold) and [7..] where the item comes from. Map/Quests.lua reads [1..5]
# and has no tooltip for item sources: keep NPCs and objects, cut the extra fields.
ITEM_KIND = 2
giver_lines = []
for line in givers.splitlines(keepends=True):
    m = re.match(r'(\s*)\{"', line)
    if not m:
        giver_lines.append(line)
        continue
    fields = items(Parser(line, m.end(1)).value())
    if len(fields) > 5 and (fields[5] or 0) >= ITEM_KIND:
        continue
    fields = fields[:5]
    while fields and fields[-1] is None:
        fields.pop()
    giver_lines.append("%s%s,\n" % (m.group(1), lua(fields)))
givers = "".join(giver_lines)
info_lines = []
for line in q[info_at:].splitlines()[1:]:
    if line.startswith("}"):  # end of QUESTINFO (QUESTITEMS, QUESTNPCS... follow, unused)
        break
    m = re.match(r"\s*\[(\d+)\]\s*=\s*", line)
    if not m:
        continue
    fields = items(Parser(line, m.end()).value())[:QUEST_FIELDS]
    while fields and fields[-1] is None:
        fields.pop()
    info_lines.append("\t[%s] = %s,\n" % (m.group(1), lua(fields)))
assert "MapUtils" not in givers
write("QuestGivers.lua", HEADER + PREAMBLE +
      "-- Wrapped in a function: the tables only exist once quest givers are first shown,\n"
      "-- so the memory is not spent when the option is off.\n"
      "function ns.LoadQuestData()\n" + givers.rstrip() + "\n"
      "ns.questInfo = {\n" + "".join(info_lines) + "}\nns.LoadQuestData = nil\nend\n")

# --- convergences: MapUtils' own points and its Wowhead ones, merged in the game -
CODE = {"elemental": "e", "leyline": "l"}


def points(name, var):
    text = read(name)
    data = table_at(text, text.index(var))[0]
    out = {}
    for map_id, lst in data.items():
        for p in items(lst):
            c = round(p["x"] * 10000) * 10000 + round(p["y"] * 10000)
            out.setdefault(map_id, {}).setdefault(CODE[p["variant"]], []).append(c)
    return out


own = points("convergences.lua", "MapUtils.CONVERGENCES =")
wowhead = points("convergences_wowhead.lua", "MapUtils.CONVERGENCESWOWHEAD =")
lines = ["--[[",
         "\tForeverMap: elemental convergences (Horde) and ley lines (Alliance), the places a",
         "\tSkyborne draws power from.", "",
         "\tFrom MapUtils %s (D4KiR, all rights reserved), personal use only. Generated by" % VERSION,
         "\ttools\\convert_maputils.py.", "",
         "\tns.convergences[mapID] = {e = {...}, l = {...}, we = {...}, wl = {...}}: e/l are MapUtils'",
         "\town points, we/wl its Wowhead ones (merged in the game as MapUtils does: a Wowhead point",
         "\treplaces the own ones within 40 yards). coord = x * 100000000 + y * 10000 (ten-thousandths).",
         "--]]", "", "local _, F = ...", "local ns = F.Map", "", "ns.convergences = {"]
total = 0
for map_id in sorted(set(own) | set(wowhead)):
    parts = []
    for prefix, src in (("", own), ("w", wowhead)):
        for code in ("e", "l"):
            lst = src.get(map_id, {}).get(code)
            if lst:
                total += len(lst)
                parts.append("%s%s = {%s}" % (prefix, code, ", ".join(str(c) for c in lst)))
    lines.append("\t[%d] = {%s}," % (map_id, ", ".join(parts)))
lines.append("}")
write("Convergences.lua", "\n".join(lines) + "\n")

print("dungeons:", sum(len(v) for v in dungeons.values()), "in", len(dungeons), "maps")
print("piers:", sum(len(v) for v in piers.values()), "in", len(piers), "maps")
print("graveyards:", sum(len(v) for v in graveyards.values()), "in", len(graveyards), "maps")
print("names:", len(names))
print("quest info:", len(info_lines))
print("convergence points (before merging):", total)
