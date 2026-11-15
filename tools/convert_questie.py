"""Writes Data\\Services.lua: where the town services are (innkeepers, bankers, mailboxes...).

The game draws them only on its own minimap, from the server, and tells addons nothing;
the own minimap (OwnMinimap.lua) draws ours from this list. Source: QuestieDB's Forever
database (GPL-3.0, in Questie's release zip), already in Forever's map coordinates.

    python -I tools\\convert_questie.py <Questie release .zip>

The zip is read as data only (nothing in it is run).
"""
import base64
import os
import re
import sys
import zipfile

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import cbor  # noqa: E402
import lualit  # noqa: E402

OUT = os.path.join(HERE, "..", "Map", "Data", "Services.lua")
TOC = "QuestieDB/QuestieDB_Forever.toc"
ZONES = "QuestieDB/support/Forever/Zones/areaIdToUiMapId.lua"

# Classic npcFlags (QuestieDB src/corrections/enum/expansions.lua)
VENDOR, TRAINER, INNKEEPER, BANKER = 4, 16, 128, 256
BATTLEMASTER, AUCTIONEER, STABLEMASTER, REPAIR = 2048, 4096, 8192, 16384

# kind -> its key in Media\Tracking (the same names Minimap.lua matches the game's tracking to)
KINDS = ["innkeeper", "banker", "auctioneer", "stablemaster", "repair", "battlemaster",
         "classtrainer", "professiontrainer", "food", "reagents", "mailbox"]
CLASSES = {"Warrior": "WARRIOR", "Paladin": "PALADIN", "Hunter": "HUNTER", "Rogue": "ROGUE",
           "Priest": "PRIEST", "Shaman": "SHAMAN", "Mage": "MAGE", "Warlock": "WARLOCK", "Druid": "DRUID"}
# Food, drink, reagent and poison vendors: those who sell these items (the item lists Questie's
# Townsfolk.lua uses), plus vendors whose title says so.
DRINK_ITEMS = [159, 8766, 1179, 1708, 1645, 1205, 17404, 19300, 19299]
FOOD_ITEMS = [8932, 4536, 8952, 19301, 13724, 8953, 3927, 11109, 8957, 4608, 4599, 4593, 4592, 117, 3770,
              3771, 4539, 8950, 8948, 7228, 2287, 4601, 422, 16166, 4537, 4602, 4542, 4594, 1707, 4540, 414,
              4538, 4607, 17119, 19225, 2070, 21552, 787, 4544, 18632, 16167, 4606, 16170, 4541, 4605,
              17408, 17406, 11444, 21033, 22324, 18635, 21030, 17407, 19305, 18633, 4604, 21031, 16168,
              19306, 16169, 19304, 17344, 19224, 19223]
REAGENT_ITEMS = [17031, 17032, 17020, 17030, 17029, 17028, 21177, 17033, 5565, 16583,
                 17034, 17026, 17035, 17021, 17038, 17036, 17037]
POISON_ITEMS = [5140, 2928, 8924, 5173, 2930, 8923]
FOOD = re.compile(r"food|drink|baker|butcher|fruit|mushroom|cheese|bread", re.I)
REAGENTS = re.compile(r"reagent|poison", re.I)
NOT_PROFESSION = re.compile(r"weapon master|pet trainer|portal trainer|riding|battle pet", re.I)


def text(v):
    return v.decode("utf-8", "replace") if isinstance(v, bytes) else v


def load(zf):
    kv = {}
    for line in zf.read(TOC).decode("utf-8", "replace").splitlines():
        if line.startswith("## X-"):
            key, _, value = line[3:].partition(": ")
            kv[key] = value

    def get(key):
        value = kv.get(key)
        if value and value.startswith("~") and value.endswith("~"):  # a value in numbered parts
            value = "".join(kv["%s-%d" % (key, i)] for i in range(1, int(value[1:-1]) + 1))
        value = value and cbor.loads(base64.b64decode(value))
        if isinstance(value, list):  # a Lua table with keys 1..n is stored as an array
            value = {i + 1: v for i, v in enumerate(value)}
        return value

    return kv, get


def area_maps(zf):
    """AreaTable ID -> uiMapID (the override wins)."""
    source = zf.read(ZONES).decode("utf-8", "replace")
    result = {}
    for name in ("areaIdToUiMapId", "areaIdToUiMapIdOverride"):
        start = source.index("ZoneDB.private.%s = [[return " % name)
        result.update(lualit.table_at(source, start)[0])
    return result


def sellers(get, items):
    """NPC IDs that sell any of these items."""
    found = set()
    for item in items:
        vendors = get("X-Item-%d-14" % item)
        if vendors:
            found.update(vendors.values())
    return found


def kinds_of(flags, sub, ident, food, reagents):
    sub = sub or ""
    found = []
    for flag, kind in ((INNKEEPER, "innkeeper"), (BANKER, "banker"), (AUCTIONEER, "auctioneer"),
                       (STABLEMASTER, "stablemaster"), (REPAIR, "repair"), (BATTLEMASTER, "battlemaster")):
        if flags & flag:
            found.append((kind, ""))
    if flags & TRAINER:
        m = re.match(r"(\w+) Trainer$", sub)
        if m and m.group(1) in CLASSES:
            found.append(("classtrainer", CLASSES[m.group(1)]))
        elif sub == "Portal Trainer":
            found.append(("classtrainer", "MAGE"))
        elif not NOT_PROFESSION.search(sub):
            found.append(("professiontrainer", ""))
    if flags & VENDOR:
        if ident in food or FOOD.search(sub):
            found.append(("food", ""))
        if ident in reagents or REAGENTS.search(sub):
            found.append(("reagents", ""))
    return found


def main():
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    zf = zipfile.ZipFile(sys.argv[1])
    kv, get = load(zf)
    to_map = area_maps(zf)
    food = sellers(get, FOOD_ITEMS + DRINK_ITEMS)
    reagents = sellers(get, REAGENT_ITEMS + POISON_ITEMS)
    maps = {}  # uiMapID -> [records]
    names = {}
    counts = {k: 0 for k in KINDS}
    unmapped = 0

    def add(kind, cls, faction, ident, spawns):
        nonlocal unmapped
        added = False
        for area, points in (spawns or {}).items():
            ui = to_map.get(area)
            if not ui:
                unmapped += 1
                continue
            for point in points:
                x, y = point[0], point[1]
                if x < 0 or y < 0 or x > 100 or y > 100:
                    continue
                maps.setdefault(ui, []).append("%d,%d,%d,%s,%d%s" % (
                    KINDS.index(kind) + 1, round(x * 100), round(y * 100), faction, ident, "," + cls if cls else ""))
                added = True
        if added:
            counts[kind] += 1
        return added

    for key in kv:
        m = re.fullmatch(r"X-Npc-(\d+)-S", key)
        if not m:
            continue
        ident = int(m.group(1))
        row = get(key)
        flags = row.get(15) or 0
        found = kinds_of(flags, text(row.get(14)), ident, food, reagents)
        if not found:
            continue
        faction = {"A": "A", "H": "H", "AH": "N"}.get(text(row.get(13)))
        if not faction:
            continue  # hostile to both
        spawns = get("X-Npc-%d-7" % ident)
        for kind, cls in found:
            if add(kind, cls, faction, ident, spawns):
                names[ident] = text(row.get(1)) or ("NPC %d" % ident)
    for key in kv:
        m = re.fullmatch(r"X-Object-(\d+)-S", key)
        if not m:
            continue
        row = get(key)
        if text(row.get(1)) == "Mailbox":
            add("mailbox", "", "N", 0, get("X-Object-%s-4" % m.group(1)))

    lines = [
        "-- Generated by tools\\convert_questie.py from QuestieDB's Forever database (GPL-3.0,",
        "-- github.com/Questie/Questie): do not edit.",
        "-- maps[uiMapID] = \"kind,x,y,faction,npcID[,class];...\": x and y in hundredths of a percent,",
        "-- faction A, H or N (both); kind is the index in kinds (the icon in Media\\Tracking).",
        "local _, ns = ...",
        "ns.Services = {",
        "\tkinds = {%s}," % ", ".join('"%s"' % k for k in KINDS),
        "\tnames = {",
    ]
    for ident in sorted(names):
        lines.append('\t\t[%d] = "%s",' % (ident, names[ident].replace("\\", "\\\\").replace('"', '\\"')))
    lines.append("\t},")
    lines.append("\tmaps = {")
    for ui in sorted(maps):
        lines.append('\t\t[%d] = "%s",' % (ui, ";".join(maps[ui])))
    lines.append("\t},")
    lines.append("}")
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    for kind in KINDS:
        print("%-18s %d" % (kind, counts[kind]))
    print("maps", len(maps), "spawn zones without a map", unmapped)
    print("wrote", os.path.normpath(OUT))


if __name__ == "__main__":
    main()
