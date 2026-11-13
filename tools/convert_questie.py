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

OUT = os.path.join(HERE, "..", "Data", "Services.lua")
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
FOOD = re.compile(r"food|drink|baker|butcher|fruit|mushroom|cook|innkeeper|cheese|bread", re.I)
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


def kinds_of(flags, sub):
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
        if FOOD.search(sub):
            found.append(("food", ""))
        if REAGENTS.search(sub):
            found.append(("reagents", ""))
    return found


def main():
    if len(sys.argv) != 2:
        raise SystemExit(__doc__)
    zf = zipfile.ZipFile(sys.argv[1])
    kv, get = load(zf)
    to_map = area_maps(zf)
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
        found = kinds_of(flags, text(row.get(14)))
        if not found:
            continue
        faction = {"A": "A", "H": "H", "AH": "N"}.get(text(row.get(13)))
        if not faction:
            continue  # hostile to both
        spawns = get("X-Npc-%d-7" % ident)
        for kind, cls in found:
            if add(kind, cls, faction, ident, spawns):
                names[ident] = text(row.get(1))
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
