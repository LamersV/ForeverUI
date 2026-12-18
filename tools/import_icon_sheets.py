"""Turns the painted icon sheets (PNG, RGBA) into the addon's 64x64 TGA icons.

Each icon is found by its visible pixels (not by a fixed grid, the painted ones
cross their cells a little), cut to its own size, centered in a square and
shrunk with area averaging. Plain Python, no Pillow needed.

    python tools/import_icon_sheets.py temp

reads temp/<sheet>.png for every sheet in SHEETS and writes each icon to its path
(relative to ForeverUI's Map folder; the Hub's and Groups' icons go to their own folders).
"""

import os
import struct
import sys
import zlib

SIZE = 64      # final icon, power of two for the game
MARGIN = 2     # empty pixels kept around the art at SIZE
SOLID = 16     # alpha above which a pixel counts as part of an icon
SPECK = 40     # pieces smaller than this (pixels) are noise
OUTLINE = (0x14, 0x0D, 0x08)  # color of the empty pixels: no light fringe when the game filters

def folder(path, names):
    return [path + "/" + name if name else None for name in names]


# Every set is drawn in one simple style with thick outlines, to read at 14-30 px.
# (The first, more detailed sheets were dropped.)

# tracking menu, minimap buttons, the addons' own icons and the player's arrow
UI_A = folder("Media/Tracking", [
    "auctioneer", "banker", "battlemaster", "flightmaster", "food", "innkeeper",
    "mailbox", "classtrainer", "professiontrainer", "reagents", "repair", "stablemaster",
    "transmog", "lowquest", "poi", "target"])
UI_B = [
    "Media/Tracking/focus", "Media/Tracking/questpoi", "Media/Minimap/tracking", "Media/Minimap/calendar",
    "Media/Minimap/addons", "../Hub/Media/icon", "Media/icon", "../Groups/Media/icon",
    "../Hub/Media/bug", "Media/Pins/player_arrow",
] + [None] * 6
# map markers (Markers.lua keeps them by number: the order is fixed)
UI_C = folder("Media/Markers", [
    "star", "circle", "diamond", "triangle", "moon", "square", "cross", "skull",
    "chest", "herb", "ore", "fish", "map", "sword", "note", "question"])
# map pins
TINY_A = folder("Media/Pins", [
    "quest_available", "quest_turnin", "quest_turnin_incomplete", "quest_daily_available",
    "quest_daily_turnin", "quest_progress", "selection_ring", "capital",
    "flight_alliance", "flight_horde", "flight_neutral", "flight_unknown",
    "dungeon", "raid", "dungeon_raid", "dungeon_path"])
TINY_B = folder("Media/Pins", [
    "boat", "zeppelin", "tram", "rare",
    "rare_elite", "rare_dead", "convergence_elemental", "convergence_leyline"] + [None] * 8)
# death pins: the spirit healers' graveyards and the tombstone on the corpse
DEATH = folder("Media/Pins", ["graveyard", "corpse"]) + [None] * 14

# share of the icon's side the art fills, when not the usual (SIZE - 2 * MARGIN)
FILL = {
    # the game turns the player's arrow around the texture's center and draws it at the
    # size of its own arrow, whose art leaves a wide margin
    "Media/Pins/player_arrow": 0.72,
}

# the bag and bank windows' buttons and the leave-flight button (temp/prompts/icons/04-hud-icons.md)
HUD = ["../Hub/Media/sort", "../Hub/Media/buyslot", "../Hub/Media/bank", "../Hub/Media/leave"] + [None] * 12

# the object glow's categories (temp/prompts/icons/43-glow-category-icons.md)
GLOW = folder("../Hub/Glow/Media", ["cat_ore", "cat_herb", "cat_quest", "cat_chest", "cat_bobber", "cat_loot",
    "cat_other"]) + [None] * 9

# the character window's sub-tabs (temp/prompts/icons/44-character-tab-icons.md)
CHARACTER = folder("../Media/Character", ["tab_stats", "tab_titles", "tab_equipment"]) + [None] * 13

# the windows' side tabs (temp/prompts/icons/45-window-tab-icons.md)
TABS_A = folder("../Media/Tabs", ["char_reputation", "char_skills", "char_pvp", "char_currency", "char_statistics",
    "map_quests", "map_events", "map_legend", "lfg_listing", "lfg_browse", "lfg_who", "lfg_groups", "mail_inbox",
    "mail_send", "legacy_track", "legacy_challenges"])
TABS_B = folder("../Media/Tabs", ["legacy_tree", "guild_chat", "guild_roster", "guild_benefits", "guild_info",
    "guild_playstyle", "coll_mounts", "coll_pets", "coll_toys", "coll_heirlooms", "coll_appearances",
    "prof_overview"]) + [None] * 4
TABS_C = folder("../Media/Tabs", ["prof_alchemy", "prof_blacksmithing", "prof_enchanting", "prof_engineering",
    "prof_herbalism", "prof_leatherworking", "prof_mining", "prof_skinning", "prof_tailoring", "prof_cooking",
    "prof_firstaid", "prof_fishing"]) + [None] * 4

# the micro menu (temp/prompts/icons/46-micro-menu-icons.md)
MICRO = folder("../Media/Micro", ["micro_professions", "micro_spellbook", "micro_talents", "micro_achievements",
    "micro_legacy", "micro_questlog", "micro_guild", "micro_groupfinder", "micro_collections", "micro_journal",
    "micro_help", "micro_store", "micro_menu", "micro_housing"]) + [None] * 2

# the professions' secondary spells (temp/prompts/icons/47-profession-spell-icons.md)
PROF_SPELLS = folder("../Media/Tabs", ["sec_disenchant", "sec_smelting", "sec_findminerals", "sec_findherbs",
    "sec_tanning", "sec_baittackle", "sec_campfire", "sec_lockpicking", "sec_survey", "sec_other"]) + [None] * 6

# the equipment slots (temp/prompts/icons/48-equipment-slot-icons.md)
SLOTS = folder("../Media/Slots", ["slot_head", "slot_shoulder", "slot_back", "slot_chest", "slot_shirt",
    "slot_tabard", "slot_wrist", "slot_hands", "slot_waist", "slot_legs", "slot_feet", "slot_mainhand",
    "slot_offhand", "slot_ranged"]) + [None] * 2

# the classes (temp/prompts/icons/49-class-icons.md)
CLASSES = folder("../Media/Classes", ["class_warrior", "class_paladin", "class_hunter", "class_rogue",
    "class_priest", "class_shaman", "class_mage", "class_warlock", "class_druid", "role_tank",
    "role_healer", "role_damage"]) + [None] * 4

BAGS = folder("../Media/Bags", ["bag_backpack", "bag_keyring", "bag_reagent", "bag_bank"]) + [None] * 12

# the quest marks, redone (temp/prompts/icons/53-quest-icons.md): after TINY_A in SHEETS, so
# these replace its quest pins
QUESTS = folder("Media/Pins", ["quest_available", "quest_turnin", "quest_daily_available", "quest_daily_turnin",
    "quest_poi_complete", "quest_poi_complete_selected", "quest_poi_progress", "quest_poi_progress_selected",
    "quest_turnin_incomplete"]) + ["Media/Tracking/lowquest"] + [None] * 6

# the vendor window's tabs and buttons (temp/prompts/icons/52-merchant-icons.md)
MERCHANT = folder("../Media/Tabs", ["merchant_buy", "merchant_buyback", "merchant_repair", "merchant_repair_one",
    "merchant_repair_guild", "merchant_junk"]) + [None] * 10

# the slots left out of the first set (temp/prompts/icons/55-equipment-slot-icons-b.md)
SLOTS_B = folder("../Media/Slots", ["slot_neck", "slot_finger", "slot_trinket", "slot_ammo"]) + [None] * 12

# the auction house window's tabs (temp/prompts/icons/54-auction-icons.md)
AUCTION = folder("../Media/Tabs", ["auction_buy", "auction_sell", "auction_auctions"]) + [None] * 13

# the spellbook's training tab (temp/prompts/icons/56-training-icon.md)
TRAINING = folder("../Media/Tabs", ["spell_training"]) + [None] * 15

# the dialogue window: quest tags, gossip and book icons (temp/prompts/icons/57-dialogue-icons.md)
DIALOGUE = folder("../Media/Dialogue", [
    "tag_new", "tag_elite", "tag_group", "tag_pvp", "tag_daily", "tag_weekly", "tag_legendary",
    "gossip_talk", "gossip_tabard", "book", "letter", "plaque"]) + [None] * 4

# the group finder's roles and its "new players" button (temp/prompts/icons/62-groupfinder-roles.md)
GROUPFINDER = folder("../Media/GroupFinder", ["role_tank", "role_healer", "role_dps", "new_players"])

# the talent trees' spec icons, one class per row (temp/prompts/icons/59-spec-icons.md)
SPECS_A = folder("../Media/Specs", ["warrior_arms", "warrior_fury", "warrior_protection",
    "paladin_holy", "paladin_protection", "paladin_retribution",
    "hunter_beastmastery", "hunter_marksmanship", "hunter_survival"])
SPECS_B = folder("../Media/Specs", ["rogue_assassination", "rogue_combat", "rogue_subtlety",
    "priest_discipline", "priest_holy", "priest_shadow",
    "shaman_elemental", "shaman_enhancement", "shaman_restoration"])
SPECS_C = folder("../Media/Specs", ["mage_arcane", "mage_fire", "mage_frost",
    "warlock_affliction", "warlock_demonology", "warlock_destruction",
    "druid_balance", "druid_feral", "druid_restoration"])

# the social window's side tabs (temp/prompts/icons/63-social-icons.md)
SOCIAL = folder("../Media/Tabs", ["social_friends", "social_allies", "social_requests", "social_raid",
    "social_quickjoin", "social_raf"]) + [None] * 10

# the party frames' leader and assistant marks (temp/prompts/icons/64-group-marks.md)
GROUP_MARKS = folder("../Media/Classes", ["group_leader", "group_assist"]) + [None] * 2

# the social window's medallion (temp/prompts/icons/65-social-window.md)
SOCIAL_WINDOW = folder("../Media/Tabs", ["social_window"]) + [None] * 3

# the world map's "3D map" button (temp/prompts/icons/66-map3d.md)
MAP3D = ["Media/map3d"] + [None] * 3

# the Inspect window: creature types and the bestiary (temp/prompts/icons/67-bestiary-icons.md)
BESTIARY = folder("../Media/Creatures", ["beast", "undead", "humanoid", "elemental", "demon", "dragonkin",
    "giant", "mechanical", "critter", "totem", "unknown", "bestiary"]) + [None] * 4

# the Inspect window's side tabs (temp/prompts/icons/68-bestiary-tabs.md)
BESTIARY_TABS = folder("../Media/Tabs", ["bestiary_overview"]) + [None] * 3

# the character window's gold ledger tab (temp/prompts/icons/69-ledger-tab.md)
LEDGER_TAB = folder("../Media/Tabs", ["char_ledger"])

# the macro window's medallion (temp/prompts/icons/70-macro.md)
MACRO = folder("../Media/Tabs", ["macro"])

# a locked item in the bags (temp/prompts/icons/71-lock.md)
LOCK = ["../Hub/Media/lock"] + [None] * 3

# the character window's pages: characters, dungeon runs, gathering (temp/prompts/icons/72-character-pages.md)
CHAR_PAGES = folder("../Media/Tabs", ["char_alts", "char_dungeons", "char_gathering"]) + [None]

# Sheets 73-86 and 57-b (temp/prompts/icons/PENDENTES.md: what to generate, in which order). Where
# the code still shows another icon in the new file's place, it is switched after the import (the
# prompt says where); the drawn interim icons (tools/make_tool_icons.py) are simply written over.

# the reward card's "highest sell price" coin (second sheet of temp/prompts/icons/57-dialogue-icons.md)
DIALOGUE_B = folder("../Media/Dialogue", ["coin"]) + [None] * 3

# the mail window's medallion and a "take all" icon (temp/prompts/icons/73-mailbox.md; 2 x 1)
MAILBOX = ["../Media/Micro/micro_mail", "../Media/Tabs/mail_takeall"]

# the friends window's ignore list tab (temp/prompts/icons/75-social-ignored.md)
SOCIAL_IGNORED = folder("../Media/Tabs", ["social_ignored"]) + [None] * 3

# a Battle.net friend outside this game (temp/prompts/icons/76-social-bnet.md)
SOCIAL_BNET = folder("../Media/Tabs", ["social_bnet"]) + [None] * 3

# the professions window's recipes (temp/prompts/icons/77-crafting-recipes.md): no use in the code
# today, the recipes have one bookmark per profession
CRAFTING_RECIPES = folder("../Media/Tabs", ["crafting_recipes"])

# the professions window's "level up" tab (temp/prompts/icons/78-crafting-levelup.md)
CRAFTING_LEVELUP = folder("../Media/Tabs", ["crafting_levelup"])

# the auction house's options page (temp/prompts/icons/79-auction-house.md)
AUCTION_HOUSE = ["../Media/Micro/micro_auction"]

# a learned auction price (temp/prompts/icons/80-auction-price.md): optional, no use in the code today
AUCTION_PRICE = folder("../Media/Tabs", ["auction_price"])

# the spellbook's "all spells" tab (temp/prompts/icons/81-spellbook-all.md)
SPELLBOOK_ALL = folder("../Media/Tabs", ["spellbook_all"])

# the bag window's "view by type" button (temp/prompts/icons/82-bags-bytype.md)
BYTYPE = ["../Hub/Media/bytype"]

# the chat sidebar's "copy" button (temp/prompts/icons/83-chat-copy.md)
COPY = ["../Hub/Media/copy"] + [None] * 3

# the arrow on the minimap's edge and beside the destination's marker (temp/prompts/icons/84-edge-arrow.md)
EDGE_ARROW = ["Media/Pins/edge_arrow"] + [None] * 3

# the waypoint alone on the map and the minimap, its point on the spot (temp/prompts/icons/87-waypoint-pin.md)
WAYPOINT_PIN = ["Media/Pins/waypoint"] + [None] * 3

# the group finder's guild and friend marks and its "ask to join" button (temp/prompts/icons/85-groupfinder-marks.md)
GROUPMARKS = folder("../Media/GroupFinder", ["mark_guild", "mark_friend", "ask_join"]) + [None]

# an empty bag slot on the bag bar (temp/prompts/icons/86-bag-slot-empty.md)
BAGEMPTY = ["../Media/Bags/bag_empty"]

# file, grid columns and rows, output paths in grid order (None: empty cell)
SHEETS = [
    ("arte/icones/42-ui-a.png", 4, 4, UI_A),
    ("arte/icones/42-ui-b.png", 4, 4, UI_B),
    ("arte/icones/42-ui-c.png", 4, 4, UI_C),
    ("arte/icones/24-map-pins-a.png", 4, 4, TINY_A),
    ("arte/icones/24-map-pins-b.png", 4, 4, TINY_B),
    ("arte/icones/04-hud.png", 4, 4, HUD),
    ("arte/icones/43-glow-categories.png", 4, 4, GLOW),
    ("arte/icones/44-character-tabs.png", 4, 4, CHARACTER),
    ("arte/icones/45-window-tabs-a.png", 4, 4, TABS_A),
    ("arte/icones/45-window-tabs-b.png", 4, 4, TABS_B),
    ("arte/icones/45-window-tabs-c.png", 4, 4, TABS_C),
    ("arte/icones/46-micro-menu.png", 4, 4, MICRO),
    ("arte/icones/47-profession-spells.png", 4, 4, PROF_SPELLS),
    ("arte/icones/48-equipment-slots.png", 4, 4, SLOTS),
    ("arte/icones/49-classes.png", 4, 4, CLASSES),
    ("arte/icones/50-bag-bar.png", 4, 4, BAGS),
    ("arte/icones/52-merchant.png", 4, 4, MERCHANT),
    ("arte/icones/54-auction.png", 4, 4, AUCTION),
    ("arte/icones/55-equipment-slots-b.png", 4, 4, SLOTS_B),
    ("arte/icones/56-training.png", 4, 4, TRAINING),
    ("arte/icones/57-dialogue.png", 4, 4, DIALOGUE),
    ("arte/icones/53-quests.png", 4, 4, QUESTS),
    ("arte/icones/51-death-pins.png", 4, 4, DEATH),
    ("arte/icones/62-groupfinder-roles.png", 2, 2, GROUPFINDER),
    ("arte/icones/59-specs-a.png", 3, 3, SPECS_A),
    ("arte/icones/59-specs-b.png", 3, 3, SPECS_B),
    ("arte/icones/59-specs-c.png", 3, 3, SPECS_C),
    ("arte/icones/63-social.png", 4, 4, SOCIAL),
    ("arte/icones/64-group-marks.png", 2, 2, GROUP_MARKS),
    ("arte/icones/65-social-window.png", 2, 2, SOCIAL_WINDOW),
    ("arte/icones/66-map3d.png", 2, 2, MAP3D),
    ("arte/icones/67-bestiary.png", 4, 4, BESTIARY),
    ("arte/icones/68-bestiary-tabs.png", 2, 2, BESTIARY_TABS),
    ("arte/icones/69-ledger-tab.png", 1, 1, LEDGER_TAB),
    ("arte/icones/70-macro.png", 1, 1, MACRO),
    ("arte/icones/71-lock.png", 2, 2, LOCK),
    ("arte/icones/72-character-pages.png", 2, 2, CHAR_PAGES),
    ("arte/icones/57-dialogue-b.png", 2, 2, DIALOGUE_B),
    ("arte/icones/73-mailbox.png", 2, 1, MAILBOX),
    ("arte/icones/75-social-ignored.png", 2, 2, SOCIAL_IGNORED),
    ("arte/icones/76-social-bnet.png", 2, 2, SOCIAL_BNET),
    ("arte/icones/77-crafting-recipes.png", 1, 1, CRAFTING_RECIPES),
    ("arte/icones/78-crafting-levelup.png", 1, 1, CRAFTING_LEVELUP),
    ("arte/icones/79-auction-house.png", 1, 1, AUCTION_HOUSE),
    ("arte/icones/80-auction-price.png", 1, 1, AUCTION_PRICE),
    ("arte/icones/81-spellbook-all.png", 1, 1, SPELLBOOK_ALL),
    ("arte/icones/82-bags-bytype.png", 1, 1, BYTYPE),
    ("arte/icones/83-chat-copy.png", 2, 2, COPY),
    ("arte/icones/84-edge-arrow.png", 2, 2, EDGE_ARROW),
    ("arte/icones/87-waypoint-pin.png", 2, 2, WAYPOINT_PIN),
    ("arte/icones/85-groupfinder-marks.png", 2, 2, GROUPMARKS),
    ("arte/icones/86-bag-slot-empty.png", 1, 1, BAGEMPTY),
]


def read_png(path):
    data = open(path, "rb").read()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise ValueError(path + ": not a PNG")
    pos, idat = 8, []
    width = height = None
    while pos < len(data):
        length, kind = struct.unpack(">I4s", data[pos:pos + 8])
        body = data[pos + 8:pos + 8 + length]
        if kind == b"IHDR":
            width, height, depth, color, _, _, interlace = struct.unpack(">IIBBBBB", body)
            if depth != 8 or color not in (2, 6) or interlace:
                raise ValueError(path + ": needs 8-bit RGB/RGBA, not interlaced")
            channels = 4 if color == 6 else 3
        elif kind == b"IDAT":
            idat.append(body)
        elif kind == b"IEND":
            break
        pos += 12 + length
    raw = zlib.decompress(b"".join(idat))
    stride = width * channels
    out = bytearray(width * height * 4)
    prev = bytearray(stride)
    i = 0
    for y in range(height):
        kind = raw[i]
        line = bytearray(raw[i + 1:i + 1 + stride])
        i += 1 + stride
        if kind == 1:
            for x in range(channels, stride):
                line[x] = (line[x] + line[x - channels]) & 255
        elif kind == 2:
            for x in range(stride):
                line[x] = (line[x] + prev[x]) & 255
        elif kind == 3:
            for x in range(stride):
                left = line[x - channels] if x >= channels else 0
                line[x] = (line[x] + ((left + prev[x]) >> 1)) & 255
        elif kind == 4:
            for x in range(stride):
                a = line[x - channels] if x >= channels else 0
                b = prev[x]
                c = prev[x - channels] if x >= channels else 0
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                line[x] = (line[x] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        prev = line
        base = y * width * 4
        if channels == 4:
            out[base:base + stride] = line
        else:
            for x in range(width):
                out[base + x * 4:base + x * 4 + 3] = line[x * 3:x * 3 + 3]
                out[base + x * 4 + 3] = 255
    return width, height, out


def pieces(width, height, rgba):
    """Connected pieces of visible pixels: list of (pixel indexes, bbox, center)."""
    seen = bytearray(width * height)
    found = []
    for start in range(width * height):
        if seen[start] or rgba[start * 4 + 3] <= SOLID:
            continue
        seen[start] = 1
        stack, members = [start], []
        while stack:
            p = stack.pop()
            members.append(p)
            x, y = p % width, p // width
            for q, ok in ((p - 1, x > 0), (p + 1, x < width - 1), (p - width, y > 0), (p + width, y < height - 1)):
                if ok and not seen[q] and rgba[q * 4 + 3] > SOLID:
                    seen[q] = 1
                    stack.append(q)
        if len(members) < SPECK:
            continue
        xs = [p % width for p in members]
        ys = [p // width for p in members]
        box = (min(xs), min(ys), max(xs) + 1, max(ys) + 1)
        found.append((members, box, (sum(xs) / len(xs), sum(ys) / len(ys))))
    return found


def icon_from(width, rgba, members_list):
    """The icon's pixels (premultiplied floats) in a square around its art."""
    x0 = min(b[0] for _, b, _ in members_list)
    y0 = min(b[1] for _, b, _ in members_list)
    x1 = max(b[2] for _, b, _ in members_list)
    y1 = max(b[3] for _, b, _ in members_list)
    # every pixel of the box that the faint edge (alpha <= SOLID) of these pieces may hold,
    # but none of a neighbour: keep the box, drop pixels of pieces of other icons
    own = set()
    for members, _, _ in members_list:
        own.update(members)
    pad = 2
    x0, y0 = max(0, x0 - pad), max(0, y0 - pad)
    x1, y1 = x1 + pad, y1 + pad
    side = max(x1 - x0, y1 - y0)
    ox, oy = (side - (x1 - x0)) // 2, (side - (y1 - y0)) // 2
    square = [[0.0] * 4 for _ in range(side * side)]
    height = len(rgba) // 4 // width
    for y in range(y0, min(y1, height)):
        for x in range(x0, min(x1, width)):
            p = y * width + x
            a = rgba[p * 4 + 3]
            if a == 0 or (a > SOLID and p not in own):
                continue
            f = a / 255.0
            square[(y - y0 + oy) * side + (x - x0 + ox)] = [
                rgba[p * 4] * f, rgba[p * 4 + 1] * f, rgba[p * 4 + 2] * f, float(a)]
    return side, square


def shrink(side, pixels, target):
    """Area-averaged resize of a square of premultiplied pixels."""
    scale = side / target
    def weights(i):
        lo, hi = i * scale, (i + 1) * scale
        out, j = [], int(lo)
        while j < hi and j < side:
            w = min(hi, j + 1) - max(lo, j)
            if w > 0:
                out.append((j, w))
            j += 1
        return out
    spans = [weights(i) for i in range(target)]
    # rows first, then columns
    rows = []
    for y in range(side):
        row = pixels[y * side:(y + 1) * side]
        line = []
        for span in spans:
            acc = [0.0, 0.0, 0.0, 0.0]
            for j, w in span:
                px = row[j]
                for c in range(4):
                    acc[c] += px[c] * w
            line.append(acc)
        rows.append(line)
    area = scale * scale
    out = []
    for span in spans:
        for x in range(target):
            acc = [0.0, 0.0, 0.0, 0.0]
            for j, w in span:
                px = rows[j][x]
                for c in range(4):
                    acc[c] += px[c] * w
            out.append([v / area for v in acc])
    return out


def write_tga(path, size, pixels):
    """32-bit TGA, top-left origin; pixels: premultiplied floats, size x size."""
    body = bytearray()
    for r, g, b, a in pixels:
        if a < 0.5:
            body += bytes((OUTLINE[2], OUTLINE[1], OUTLINE[0], 0))
            continue
        f = 255.0 / a
        body += bytes((min(255, round(b * f)), min(255, round(g * f)), min(255, round(r * f)), min(255, round(a))))
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, size, size, 32, 0x28)
    with open(path, "wb") as f:
        f.write(header + bytes(body))


def main():
    source = sys.argv[1] if len(sys.argv) > 1 else "temp"
    root = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "Map")  # the Map part of ForeverUI
    only = sys.argv[2:]  # sheet files to import (default: all)
    for file, cols, rows, names in SHEETS:
        if only and file not in only:
            continue
        if not os.path.exists(os.path.join(source, file)):
            print("skip (no sheet yet):", file)
            continue
        width, height, rgba = read_png(os.path.join(source, file))
        cell_w, cell_h = width / cols, height / rows
        groups = {}
        for piece in pieces(width, height, rgba):
            x0, y0, x1, y1 = piece[1]
            if min(x1 - x0, y1 - y0) < 12 and len(piece[0]) < 600:
                continue  # a thin sliver: a painted cast shadow or a stray edge, not art
            cx, cy = piece[2]
            cell = int(cy // cell_h) * cols + int(cx // cell_w)
            groups.setdefault(cell, []).append(piece)
        for cell, name in enumerate(names):
            if name is None:
                if cell in groups:
                    print("  ! %s: art in the empty cell %d ignored" % (file, cell + 1))
                continue
            if cell not in groups:
                raise SystemExit("%s: no art in cell %d (%s)" % (file, cell + 1, name))
            side, square = icon_from(width, rgba, groups[cell])
            inner = round(SIZE * FILL[name]) if name in FILL else SIZE - MARGIN * 2
            offset = (SIZE - inner) // 2
            art = shrink(side, square, inner)
            full = [[0.0, 0.0, 0.0, 0.0] for _ in range(SIZE * SIZE)]
            for y in range(inner):
                for x in range(inner):
                    full[(y + offset) * SIZE + x + offset] = art[y * inner + x]
            path = os.path.normpath(os.path.join(root, name + ".tga"))
            os.makedirs(os.path.dirname(path), exist_ok=True)
            write_tga(path, SIZE, full)
            print("  %s.tga  (art %dpx, %d piece%s)" % (name, side, len(groups[cell]),
                                                       "" if len(groups[cell]) == 1 else "s"))


if __name__ == "__main__":
    main()
