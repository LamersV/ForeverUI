"""Regenerates Map\\Data\\DungeonMaps.lua: the map of each dungeon, for our map inside it (DungeonMap.lua).

    python -P convert_dungeons.py [AddOns dir]   (-P, not -I: Pillow, in the user's site-packages)

Taken from three installed addons:
  * OpenMap (MIT): the classic dungeons' floors (the game's own art, by file ID) and where each
    boss is on them (Data\\Forever\\DungeonMaps.lua, DungeonBosses.lua);
  * DungeonJournal (Exehn): WoW Forever's own dungeons (their drawn art, copied into
    Map\\Media\\Dungeons, a .blp turned into a .tga: the game has none of them) and their bosses'
    places, the bosses' encounter IDs (a kill reported by ENCOUNTER_END, the same number in every
    language), their Portuguese names, their NPC IDs and portraits (Media\\Portraits, copied into Map\\Media\\Portraits) and each dungeon's rares, for the
    dungeon tracker (Map\\DungeonRun.lua);
  * MapUtils (D4KiR, all rights reserved: personal use, the header says "Do not distribute"): its
    pins inside the dungeons (shared\\InstancePins), on our floors (the same art: the game's, or
    the DungeonJournal's), matched by name, by the bosses both place, or by order: the entrances,
    the ways between floors, the quests given and turned in, their items and objectives (and those
    outside, in the zones: ns.DungeonWorldPins), and the places of the bosses the
    others leave out (not its "parking row" of the unplaced ones); and the floors it draws where
    the game has none (Sunken Temple's, Santiago Reyes', its .blp turned into our .tga).
ForeverUI is internal, not sold (the user, 22/11/2026): its art is ours to carry.
"""

import math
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
MAPUTILS = os.path.join(ADDONS, "MapUtils")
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
    "Hyjal Summit": 2981,  # MapUtils data\forever\instances.lua (not in OpenMap)
    "Barrow Deeps": 3052,  # MapUtils pins.lua, instanceMap (not in OpenMap)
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
# The DungeonJournal's dungeons (FDJ.DB) of each classic one, where the names differ: its bosses'
# NPC IDs, portraits and rares. The rest are matched by name.
JOURNAL_OF = {
    34: ["The Stockade"],
    36: ["The Deadmines"],
    189: ["Scarlet Monastery: Graveyard", "Scarlet Monastery: Library", "Scarlet Monastery: Armory",
          "Scarlet Monastery: Cathedral"],
    229: ["Lower Blackrock Spire", "Upper Blackrock Spire"],
    329: ["Stratholme: Living", "Stratholme: Undead"],
    429: ["Dire Maul: East", "Dire Maul: West", "Dire Maul: North"],
}
PORTRAIT_OUT = os.path.join(HERE, "..", "Map", "Media", "Portraits")
# The journal's groups of bosses (one portrait on the tracker) it has no Portuguese name for.
GROUP_PT = {
    "Ring of Law": "Anel da Lei",
    "Altar Bosses": "Guardiões do altar",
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


def journal_db():
    """FDJ.DB: every dungeon's page (its bosses: name, npcID, rare, aliases)."""
    text = read(os.path.join(JOURNAL, "Data", "Dungeons.lua"))
    db = dict(table_at(text, text.index("FDJ.DB = {") + len("FDJ.DB = "))[0])
    for m in re.finditer(r'^(?:FDJ\.)?DB\["([^"]+)"\] = \{', text, re.M):
        db[m.group(1)] = table_at(text, m.end() - 1)[0]
    return db


def journal_art(art):
    """A floor's picture from the DungeonJournal's Media into Map\\Media\\Dungeons\\<art>.tga.

    A .tga is copied. A .blp (since 3.0.11: the same art, through the lossy DXT compression) is
    turned into a .tga, unless ours is the same picture: same size, under 0.1% of the pixels more
    than 48 apart in a channel (the compression's whole loss measured 0.005% at most; a redrawn
    floor is far above). Ours, from the .tga before, then stays: lossless, and no churn in git.
    """
    os.makedirs(ART_OUT, exist_ok=True)
    source, ours = os.path.join(JOURNAL, "Media", art), os.path.join(ART_OUT, art + ".tga")
    if os.path.exists(source + ".tga"):
        shutil.copy2(source + ".tga", ours)
        return
    from PIL import Image, ImageChops  # (python -P: Pillow is in the user's site-packages)
    image = Image.open(source + ".blp").convert("RGBA")
    if os.path.exists(ours):
        old = Image.open(ours).convert("RGBA")
        if old.size == image.size:
            d = ImageChops.difference(old, image).split()
            far = ImageChops.lighter(ImageChops.lighter(d[0], d[1]), ImageChops.lighter(d[2], d[3])).histogram()
            if sum(far[49:]) < 0.001 * sum(far):
                return
    if image.getchannel("A").getextrema() == (255, 255):
        image = image.convert("RGB")
    image.save(ours, compression=None)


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


def mu_parked(x, y):
    """MapUtils' parking row: the bosses it has no place for, in a grid at the top left (instancepinrows.lua)."""
    column, row = (x - 0.05) / 0.075, (y - 0.08) / 0.11
    return (-0.01 < column < 7.01 and row > -0.01 and abs(column - math.floor(column + 0.5)) < 0.01
            and abs(row - math.floor(row + 0.5)) < 0.01)


def mu_levels():
    """MapUtils' floors of each instance: {instance map ID: [(pin key, name, credit)]} (data\\*\\instances.lua)."""
    info = os.path.join(MAPUTILS, "shared", "InstancePins", "instance_pin_info.lua")
    key_of = {v: k for k, v in table(info, '["keys"] = {').items()}  # "220_3" -> 220003
    levels, alias = {}, {}
    for flavor in ("classic", "forever"):
        text = read(os.path.join(MAPUTILS, "data", flavor, "instances.lua"))
        for var, value in re.findall(r'^local (\w+) = ("[^"\n]*")$', text, re.M):  # (ATLAS_FOREVER)
            text = re.sub(r"\b%s\b(?! =)" % var, lambda _, v=value: v, text)
        for m in re.finditer(r"^data\.art\[(\d+)\] = (\{.*\})$", text, re.M):
            floors = as_list(table_at(m.group(2), 0)[0])[1]
            found = []
            for f in as_list(floors):
                f = as_list(f)
                art = f[0]
                key = art if isinstance(art, int) else key_of.get(art)
                found.append((key, art, f[1] if len(f) > 1 else None, f[2] if len(f) > 2 else None))
            levels[int(m.group(1))] = found
        for a, b in re.findall(r"^data\.art\[(\d+)\] = data\.art\[(\d+)\]$", text, re.M):
            alias[int(a)] = int(b)
    for a, b in alias.items():
        levels[a] = levels[b]
    return levels


def with_maputils(out):
    """MapUtils (D4KiR): on our floors, the bosses' places we lack, the entrances, the ways between
    floors and the quests given or turned in; Sunken Temple's floors drawn by Santiago Reyes."""
    pins_path = os.path.join(MAPUTILS, "shared", "InstancePins", "instance_map_pins.lua")
    pins = table(pins_path, "Addon.INSTANCEMAPPINS = {")
    info = os.path.join(MAPUTILS, "shared", "InstancePins", "instance_pin_info.lua")
    mu_bosses = table(info, '["bosses"] = {')
    mu_quests = table(info, '["quests"] = {')
    levels = mu_levels()
    # every floor key of an instance (left out of the zones' pins below), and those put on ours
    used = {lv[0] for floors in levels.values() for lv in floors}
    # an item's quests (a negative ID: the item starts it): MapUtils' own list for its pins
    # (instance_pins.lua) and its quest data's (QUESTITEMS)
    item_quests = {}
    for path, marker in ((os.path.join(MAPUTILS, "shared", "InstancePins", "instance_pins.lua"),
                          "local ITEM_PIN_QUESTS = {"),
                         (os.path.join(MAPUTILS, "data", "forever", "questgivers.lua"), "MapUtils.QUESTITEMS = {")):
        for item, qs in table(path, marker).items():
            for q in (qs if isinstance(qs, list) else as_list(qs) if isinstance(qs, dict) else [qs]):
                if isinstance(q, int) and q != 0 and q not in item_quests.setdefault(item, []):
                    item_quests[item].append(q)

    def thing(row):
        """An item or an objective pin: {x, y, item = item ID | icon = texture, n = name, q = quests,
        start = the item starts one, patrol = carried by a patrolling enemy, hint = MapUtils' note}."""
        p = as_list(row)
        named = row if isinstance(row, dict) else {}
        hint = named.get("hint")
        out = {"x": p[1], "y": p[2]}
        if p[0] == "item":
            qs = item_quests.get(p[3], [])
            out.update(item=p[3], start=any(q < 0 for q in qs) or None)
        else:
            q = named.get("quest")
            qs = q if isinstance(q, list) else as_list(q) if isinstance(q, dict) else [q] if q else []
            first = abs(qs[0]) if qs else None
            name = named.get("tip") or (first in mu_quests and as_list(mu_quests[first])[0]) or None
            out.update(icon=p[3], n=name)
        seen = []
        for q in qs:
            if abs(q) not in seen:
                seen.append(abs(q))
        out.update(q=seen or None, patrol=hint == "PAT" or None, hint=hint if hint and hint != "PAT" else None)
        return out

    def bare(name):
        return re.sub(r"\s*<.*?>", "", name).strip()

    for inst, where, entry in out:
        mine = levels.get(inst)
        if not mine:
            continue
        floors = entry["floors"]
        by_id = {b["id"]: b for b in entry["bosses"] if b.get("id")}
        by_name = {b["n"]: b for b in entry["bosses"]}

        def ours(npc):
            b = by_id.get(npc)
            if b is None and npc in mu_bosses:
                for n in re.split(r" / ", bare(as_list(mu_bosses[npc])[0])):
                    b = b or by_name.get(n)
            return b

        # each MapUtils floor -> ours: the same name, else the bosses both place, else the same place
        # in the list (the game's floors), else (its own art) a floor of ours added
        floor_of = {}
        named = {}
        for i, f in enumerate(floors, 1):
            if f.get("name"):
                named.setdefault(f["name"], []).append(i)
        game = [lv for lv in mine if isinstance(lv[1], int)]
        for key, art, name, credit in mine:
            if name and len(named.get(name, [])) == 1:
                floor_of[key] = named[name][0]
                continue
            votes = {}
            for p in as_list(pins.get(key)):
                p = as_list(p)
                b = p[0] == "boss" and ours(p[3])
                if b and b.get("f") and abs(b["x"] - p[1]) < 0.05 and abs(b["y"] - p[2]) < 0.05:
                    votes[b["f"]] = votes.get(b["f"], 0) + 1
            if votes:
                floor_of[key] = max(votes, key=votes.get)
            elif isinstance(art, int) and len(game) == len([f for f in floors if f.get("tiles") or f.get("art")]):
                floor_of[key] = game.index((key, art, name, credit)) + 1
            elif isinstance(art, str) and inst not in FOREVER.values():
                # (MapUtils' own picture of a classic dungeon's floor the game has no art of)
                from PIL import Image  # (python -P: Pillow is in the user's site-packages)
                file = "MapUtils_%s" % art
                Image.open(os.path.join(MAPUTILS, "media", art + ".blp")).convert("RGBA").save(
                    os.path.join(ART_OUT, file + ".tga"), compression=None)
                floors.append({"name": name, "art": file, "bottom": 683 / 1024,
                               "credit": re.sub(r"\s*-\s*sreyesmaps\.com$", "", credit or "") or None})
                floor_of[key] = len(floors)
            else:
                print("MapUtils floor not matched:", where, "/", art, name)

        doors = [entry["entrance"]] if entry.get("entrance") else []
        links, quests, objects = [], [], []
        for key, f in floor_of.items():
            used.add(key)
            for row in as_list(pins.get(key)):
                p = as_list(row)
                kind, x, y = p[0], p[1], p[2]
                if kind in ("item", "objective"):
                    objects.append(dict(f=f, **thing(row)))
                    continue
                if mu_parked(x, y):
                    continue
                if kind == "boss":
                    b = ours(p[3])
                    if b is not None and not b.get("f"):
                        b.update({"f": f, "x": x, "y": y})
                elif kind == "entrance":
                    if not any(d["f"] == f and abs(d["x"] - x) < 0.03 and abs(d["y"] - y) < 0.03 for d in doors):
                        doors.append({"f": f, "x": x, "y": y})
                elif kind == "level" and floor_of.get(p[3]) and floor_of[p[3]] != f:
                    links.append({"f": f, "x": x, "y": y, "to": floor_of[p[3]]})
                elif kind in ("queststart", "questend") and p[3] in mu_quests:
                    quests.append({"f": f, "x": x, "y": y, "q": p[3], "n": as_list(mu_quests[p[3]])[0],
                                   "start": kind == "queststart" or None})
        entry.pop("entrance", None)
        for field, rows in (("entrances", doors), ("links", links), ("quests", quests), ("objects", objects)):
            if rows:
                entry[field] = rows

    # the zones' (outside the instances: a UiMap ID, not a floor) pins of these quests: items and
    # objectives only (a raid's floors not taken above hold bosses)
    world = {}
    for key, rows in pins.items():
        rows = as_list(rows)
        if key in used or not rows or not isinstance(key, int):
            continue
        if all(as_list(r)[0] in ("item", "objective") for r in rows):
            world[key] = [thing(r) for r in rows]
    return world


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

    fdj = journal_db()
    static_display = table(os.path.join(JOURNAL, "Data", "Bosses.lua"), "FDJ.STATIC_DISPLAY_IDS = {")
    portraits = os.path.join(JOURNAL, "Media", "Portraits")
    baked = set(int(f[:-4]) for f in os.listdir(portraits) if re.match(r"^\d+\.tga$", f))
    used_portraits = set()

    def journal_bosses(dj_names):
        """The journal's bosses of these pages: [(names it answers to, the boss)]."""
        found = []
        for dj_name in dj_names:
            for b in as_list((fdj.get(dj_name) or {}).get("bosses")):
                if b.get("name"):
                    found.append(({b["name"]} | set(as_list(b.get("aliases"))), b))
        return found

    def identity(entry, b):
        """The journal's NPC ID and baked portrait (copied into ours) of a boss."""
        npc = b.get("npcID")
        if npc:
            entry["id"] = int(npc)
        display = b.get("displayID") or (static_display.get(npc) if npc else None)
        if display and int(display) in baked:
            entry["p"] = int(display)
            used_portraits.add(int(display))

    def named(name):
        entry = {"n": name}
        if pt_bosses.get(name) and pt_bosses[name] != name:
            entry["pt"] = pt_bosses[name]
        if ids.get(name):
            entry["e"] = ids[name]
        return entry

    def boss(name, floor, x, y):
        entry = named(name)
        entry.update({"f": floor, "x": x, "y": y})
        return entry

    def marks(e, jb):
        """The journal's word on the tracker: shown only once killed, one faction's only, hidden."""
        if jb.get("trackerOnlyIfKilled"):
            e["opt"] = True
        if jb.get("factionOnly"):
            e["fa"] = jb["factionOnly"]
        if jb.get("rare") and (jb.get("trackerHidden") or jb.get("runLogHidden")):
            e["hide"] = True

    def enrich(entry, dj_names, where):
        """Each boss's NPC ID and portrait; the rares; the journal's bosses with no place on the map;
        the tracker's portraits (panel)."""
        journal = journal_bosses(dj_names)
        if not journal:
            print("no DungeonJournal page for:", where)
            return
        ours_of = {}  # journal index -> our boss (or rare)
        for b in entry["bosses"]:
            for i, (names, jb) in enumerate(journal):
                if b["n"] in names and i not in ours_of:
                    ours_of[i] = b
                    identity(b, jb)
                    marks(b, jb)
                    break
            else:
                print("boss not in the DungeonJournal:", where, "/", b["n"])
        rares = []
        for i, (names, jb) in enumerate(journal):
            if i in ours_of:
                continue
            if not jb.get("npcID"):
                continue  # (its loot pages: "Trash Drops", a chest, a group of bosses)
            extra = named(jb["name"])
            identity(extra, jb)
            marks(extra, jb)
            ours_of[i] = extra
            if jb.get("rare"):
                rares.append(extra)
            else:
                entry["bosses"].append(extra)  # (no f/x/y: listed, not on the map)
        if rares:
            entry["rares"] = rares
        entry["panel"] = panel_of(entry, journal, ours_of)

    def panel_of(entry, journal, ours_of):
        """The tracker's portraits, in the journal's order (its route): a boss's name, or a group as one
        {n, pt, p, one = any of them (the Ring of Law's fighter) else all, m = its members, with = the
        bosses whose death ends it too}. The journal's hidden ones and its loot pages left out; our
        bosses it does not know of last."""
        panel, groups, known = [], {}, set()

        def group(name):
            if name not in groups:
                g = named(name)
                g.pop("e", None)
                if not g.get("pt") and GROUP_PT.get(name):
                    g["pt"] = GROUP_PT[name]
                g["m"] = []
                groups[name] = g
            return groups[name]

        for i, (_, jb) in enumerate(journal):
            b = ours_of.get(i)
            if b is not None:
                known.add(b["n"])
            if jb.get("rare") or jb.get("trash") or jb.get("recipeTab"):
                continue
            if jb.get("children"):  # (the altar's six trolls: one portrait, down when all are)
                g = group(jb["name"])
                with_ = [jb["deadWith"]] if jb.get("deadWith") else []
                g["with"] = with_ + as_list(jb.get("deadWithAlso")) or None
                if jb.get("portraitNpcID"):
                    face = {}
                    identity(face, {"npcID": jb["portraitNpcID"]})
                    g["p"] = face.get("p")
                panel.append(g)
            elif jb.get("childOf"):
                if b is not None:
                    group(jb["childOf"])["m"].append(b["n"])
            elif jb.get("trackerHidden") or jb.get("runLogHidden") or b is None:
                continue
            elif jb.get("fightGroup"):  # (the Ring of Law: one of six fighters, at random)
                fresh = jb["fightGroup"] not in groups
                g = group(jb["fightGroup"])
                g["one"] = True
                g["m"].append(b["n"])
                if fresh:
                    panel.append(g)
            else:
                panel.append(b["n"])
        for b in entry["bosses"]:
            if b["n"] not in known and b["n"] not in groups and b["n"] not in panel:
                panel.append(b["n"])
        return panel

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
                    if b.get("alt"):
                        continue  # (another place the same boss may stand)
                    if b.get("name") and b.get("x") and index < len(game_floor) and game_floor[index]:
                        bosses.append(boss(b["name"], game_floor[index], float(b["x"]), float(b["y"])))
            bosses.sort(key=lambda b: (b["f"], b["y"]))
        entry = {"floors": floors, "bosses": bosses}
        name = names.get(inst, "")
        enrich(entry, JOURNAL_OF.get(inst) or [name], name)
        out.append((inst, name, entry))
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
            # (a .tga copied as it is; since 3.0.11 a .blp, turned into our .tga: journal_art)
            art = re.sub(r"\.(blp|tga)$", "", f["texture"].replace("/", "\\").split("\\")[-1], flags=re.I)
            journal_art(art)
            floors.append({"name": f.get("label"), "art": art,
                           "right": f.get("texRight"), "bottom": f.get("texBottom")})
        bosses = [boss(b["name"], int(b.get("floor") or 1), float(b["x"]), float(b["y"]))
                  for b in as_list(d.get("bosses")) if b.get("name") and b.get("x") and not b.get("alt")]
        entry = {"floors": floors, "bosses": bosses, "credit": "DungeonJournal"}
        enrich(entry, [dj_name], dj_name)
        e = d.get("entrance")
        if e and e.get("x"):
            entry["entrance"] = {"f": int(e.get("floor") or 1), "x": float(e["x"]), "y": float(e["y"])}
        if inst is None:
            pt = (pt_dungeons.get(dj_name) or {}).get("name")
            entry["names"] = [dj_name] + ([pt] if pt else [])
        out.append((inst if inst else dj_name, dj_name, entry))

    world = with_maputils(out)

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

    os.makedirs(PORTRAIT_OUT, exist_ok=True)
    for old in os.listdir(PORTRAIT_OUT):
        if old.endswith(".tga") and old[:-4].isdigit() and int(old[:-4]) not in used_portraits:
            os.remove(os.path.join(PORTRAIT_OUT, old))
    for display in sorted(used_portraits):
        shutil.copy2(os.path.join(portraits, "%d.tga" % display), os.path.join(PORTRAIT_OUT, "%d.tga" % display))

    lines = [
        "-- Generated by tools\\convert_dungeons.py from OpenMap %s (MIT: the classic dungeons' floors and"
        % version(os.path.join(OPENMAP, "OpenMap.toc")),
        "-- bosses) and DungeonJournal %s (Exehn: WoW Forever's dungeons, encounter IDs, Portuguese names)."
        % version(os.path.join(JOURNAL, "ForeverDungeonJournal.toc")),
        "-- And MapUtils %s (D4KiR, all rights reserved) for personal use: the entrances, the ways between floors,"
        % version(os.path.join(MAPUTILS, "MapUtils_Camelot.toc")),
        "-- the quests, their items and objectives, and the bosses' places the others lack; Sunken Temple's",
        "-- drawn floors. Do not distribute.",
        "-- Internal (not sold); regenerate rather than edit.",
        "--   [instance map ID (GetInstanceInfo's 8th), or a name for one with no known ID] = {",
        "--     floors = { {name, tiles = 12 file IDs (4 x 3 of 256 px, 1002 x 668 shown)} or",
        "--       {name, art = a picture in Map\\Media\\Dungeons, right/bottom = the art's share of it,",
        "--       credit = whose art, if not the dungeon's} },",
        "--     bosses = { {n = name, pt = in Portuguese, f = floor, x, y (0-1 on the floor), e = encounter IDs,",
        "--       id = NPC ID, p = portrait (Map\\Media\\Portraits\\<p>.tga)} } (no f/x/y: not on the map),",
        "--       opt = the tracker shows it only once killed, fa = \"Horde\"/\"Alliance\": that faction's only,",
        "--     panel = the tracker's portraits in the journal's order: a boss's n, or a group as one {n, pt, p,",
        "--       one = down with any member (else with all), m = the members' n, with = bosses ending it too},",
        "--     rares = { {n, pt, e, id, p, fa, hide = not on the tracker} }, entrances = { {f, x, y} }, links = { {f, x, y, to = the floor",
        "--     it leads to} }, quests = { {f, x, y, q = quest ID, n = its name, start = given here, else",
        "--     turned in} }, objects = { {f, x, y, item = item ID | icon = a texture, n = name, q = its",
        "--     quests, start = the item starts one, patrol = carried by a patrolling enemy, hint = a note} },",
        "--     credit = whose art, names = to find it by name }",
        "-- ns.DungeonWorldPins: [zone's UiMap ID] = the objects (no f) of these quests outside the instances",
        "local _, F = ...",
        "local ns = F.Map",
        "ns.DungeonMaps = {",
    ]
    for key, name, entry in out:
        lines.append("\t[%s] = { -- %s" % (lua(key), name))
        for field in ("credit", "names", "entrances"):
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
        for field in ("panel", "rares", "links", "quests", "objects"):
            if entry.get(field):
                lines.append("\t\t%s = {" % field)
                for b in entry[field]:
                    lines.append("\t\t\t%s," % lua(b))
                lines.append("\t\t},")
        lines.append("\t},")
    lines.append("}")
    lines.append("ns.DungeonWorldPins = {")
    for key in sorted(world):
        lines.append("\t[%d] = {" % key)
        for row in world[key]:
            lines.append("\t\t%s," % lua(row))
        lines.append("\t},")
    lines.append("}")
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    print("wrote", OUT, len(out), "dungeons,", len(used_portraits), "portraits,",
          sum(len(e.get("objects", [])) for _, _, e in out), "items and objectives,",
          sum(len(v) for v in world.values()), "in", len(world), "zones")


if __name__ == "__main__":
    main()
