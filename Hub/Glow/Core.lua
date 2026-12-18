--[[
	Glow: what every file of the object glow shares. The module, its settings (defaults,
	limits, the look of each kind of object), the small helpers and the state of the light.

	The files, in load order:
	  Effects.lua     the effects drawn on a nameplate (ns.GlowFX)
	  Core.lua        this one
	  CVars.lua       the game's soft targeting settings while the glow is on
	  Classify.lua    what the targeted object is (ore, herb, quest, chest...) and its state
	  Label.lua       the object's name and icon above the light
	  Silhouette.lua  the light passing behind the character
	  Glow.lua        the target, the decision, the driver, the settings API and the module
	  Preview.lua and Window.lua: the glow window
--]]

local _, F = ...
local ns = F.Hub

local Glow = ns:NewModule("Glow")

-- What the glow's files share among themselves (not an API: the window and the preview use
-- Glow's methods).
local G = {}
Glow.shared = G

-- ns.db.glow reaches each file through G.OnData when the saved data opens (Glow:OnInitialize).
local dataUsers = {}

function G.OnData(func)
	dataUsers[#dataUsers + 1] = func
end

function G.OpenData(data)
	for _, func in ipairs(dataUsers) do func(data) end
end

F.AddStrings({
	GLOW_CAT_ORE = "Ore",
	GLOW_CAT_HERB = "Herbs",
	GLOW_CAT_QUEST = "Quests",
	GLOW_CAT_CHEST = "Chests",
	GLOW_CAT_BOBBER = "Fishing bobber",
	GLOW_CAT_LOOT = "Loot",
	GLOW_CAT_OTHER = "Other objects",
	GLOW_CAT_NONE = "nothing",
	GLOW_CAT_ORE_TIP = "Mining veins.",
	GLOW_CAT_HERB_TIP = "Herbs to gather.",
	GLOW_CAT_QUEST_TIP = "Objects one of your quests still needs. The progress (3/8) shows beside the name.",
	GLOW_CAT_CHEST_TIP = "Chests, crates and anything you looted before.",
	GLOW_CAT_BOBBER_TIP = "Your fishing bobber, even far away while the line is out.",
	GLOW_CAT_LOOT_TIP = "Corpses that still hold loot for you.",
	GLOW_CAT_OTHER_TIP = "Everything else you can use: doors, levers, mailboxes, books...",
}, {
	GLOW_CAT_ORE = "Minério",
	GLOW_CAT_HERB = "Ervas",
	GLOW_CAT_QUEST = "Missões",
	GLOW_CAT_CHEST = "Baús",
	GLOW_CAT_BOBBER = "Boia de pesca",
	GLOW_CAT_LOOT = "Saque",
	GLOW_CAT_OTHER = "Outros objetos",
	GLOW_CAT_NONE = "nada",
	GLOW_CAT_ORE_TIP = "Veios de mineração.",
	GLOW_CAT_HERB_TIP = "Ervas para colher.",
	GLOW_CAT_QUEST_TIP = "Objetos que uma missão sua ainda precisa. O progresso (3/8) aparece ao lado do nome.",
	GLOW_CAT_CHEST_TIP = "Baús, caixotes e tudo que você já saqueou antes.",
	GLOW_CAT_BOBBER_TIP = "A sua boia de pesca, mesmo longe enquanto a linha está na água.",
	GLOW_CAT_LOOT_TIP = "Corpos que ainda têm saque para você.",
	GLOW_CAT_OTHER_TIP = "Todo o resto que dá para usar: portas, alavancas, caixas de correio, livros...",
})

Glow.CATEGORIES = {"ore", "herb", "quest", "chest", "bobber", "loot", "other"}
-- The category's icon on the label and in the window: our painted icons
-- (temp/prompts/icons/43-glow-category-icons.md, tools/import_icon_sheets.py), drawn whole
-- (a game icon, Interface\Icons, would be cropped: Glow.IsGameIcon).
local ICON_PATH = F.media .. "Hub\\Glow\\Media\\cat_"
Glow.ICONS = {}
for _, category in ipairs(Glow.CATEGORIES) do Glow.ICONS[category] = ICON_PATH .. category end

function Glow.IsGameIcon(path)
	return type(path) == "string" and path:lower():find("^interface\\icons\\") ~= nil
end

Glow.LIMITS = {
	range = {5, 15}, -- the game loses the interaction target past 15 yards
	arc = {0, 2},
	offsetY = {-200, 200},
	size = {40, 300},
	intensity = {30, 150},
	textSize = {60, 200},
	bodyScale = {40, 300},
	bodyShift = {-100, 100},
}

-- Look settings: one value for every object, which a category may override (db.own).
local LOOK = {effect = true, size = true, intensity = true, offsetY = true, followAlpha = true, silhouette = true,
	showName = true, showIcon = true, textSize = true, font = true}
Glow.LOOK = LOOK

-- Fonts the name can use: the interface's ("game", the theme's Body font), or one of the
-- other fonts every client has.
Glow.FONTS = {
	{"game"},
	{"arial", "Arial Narrow", "Fonts\\ARIALN.TTF"},
	{"friz", "Friz Quadrata", "Fonts\\FRIZQT__.TTF"},
	{"morpheus", "Morpheus", "Fonts\\MORPHEUS.TTF"},
	{"skurri", "Skurri", "Fonts\\SKURRI.TTF"},
}
local fontFiles = {}
for _, font in ipairs(Glow.FONTS) do
	if font[3] then fontFiles[font[1]] = font[3] end
end

ns.defaults.glow = {
	enabled = true,
	range = 15, arc = 2, -- arc: 0 straight ahead, 1 in front, 2 all around
	exclusive = true, -- the game marks (nameplate, icon) only the objects that glow
	glowOnly = false, -- the light alone: no name or icon of ours, the nameplate left to the game
	effect = "marker", size = 120, intensity = 100, offsetY = -45,
	followAlpha = false, -- fades with the nameplate (object behind scenery...)
	silhouette = true, -- the light passes behind the character instead of over it
	showName = true, showIcon = true, textSize = 100, font = "game",
	own = {}, -- category -> its own look settings
	categories = {ore = true, herb = true, quest = true, chest = true, bobber = true, loot = true, other = false},
	colors = {
		ore = {1, 0.62, 0.25}, herb = {0.45, 0.9, 0.5}, quest = {1, 0.82, 0.3}, chest = {0.31, 0.76, 0.97},
		bobber = {1, 0.5, 0.45}, loot = {0.75, 0.6, 1}, other = {0.85, 0.87, 0.92},
	},
	hideInCombat = false, hideInInstance = false,
	hideLocked = false, -- no light on an object the game refuses for now
	hideUntrained = true, -- no light on ore or herbs this character cannot gather
	bodyScale = 100, bodyShift = 0, -- the area cut out around the character
	ignored = {}, -- folded name -> name: objects never lit
	containers = {}, -- object ID -> true: things looted before, counted as chests
	questObjects = {}, -- normalized object name -> quest title, learned from tooltips
	debug = false,
}
G.fontFiles = fontFiles

local db
G.OnData(function(data) db = data end)
local IsSecret = F.IsSecret

-- Unit calls can error or answer with secret values in instances: both mean "unknown".
local function Ask(func, ...)
	if not func then return nil end
	local ok, value = pcall(func, ...)
	if ok and not IsSecret(value) then return value end
end

local function Clamp(value, low, high)
	return math.max(low, math.min(high, value))
end

-- Lowercase without accents, so names match however they are typed.
local ACCENTS = {
	["á"] = "a", ["à"] = "a", ["â"] = "a", ["ã"] = "a", ["ä"] = "a", ["é"] = "e", ["è"] = "e", ["ê"] = "e", ["ë"] = "e",
	["í"] = "i", ["ì"] = "i", ["î"] = "i", ["ï"] = "i", ["ó"] = "o", ["ò"] = "o", ["ô"] = "o", ["õ"] = "o", ["ö"] = "o",
	["ú"] = "u", ["ù"] = "u", ["û"] = "u", ["ü"] = "u", ["ç"] = "c", ["ñ"] = "n",
	["Á"] = "a", ["À"] = "a", ["Â"] = "a", ["Ã"] = "a", ["É"] = "e", ["Ê"] = "e", ["Í"] = "i", ["Ó"] = "o", ["Ô"] = "o",
	["Õ"] = "o", ["Ú"] = "u", ["Ç"] = "c", ["Ä"] = "a", ["È"] = "e", ["Ë"] = "e", ["Ì"] = "i", ["Î"] = "i",
	["Ï"] = "i", ["Ò"] = "o", ["Ö"] = "o", ["Ù"] = "u", ["Û"] = "u", ["Ü"] = "u", ["Ñ"] = "n",
}

local function Fold(text)
	text = text:gsub("\194\160", " "):gsub("\226\128\153", "'")
	return (text:gsub("[\195][\128-\191]", ACCENTS):lower():gsub("^%s+", ""):gsub("%s+$", ""))
end
G.Ask, G.Clamp, G.Fold = Ask, Clamp, Fold


--[[ Settings ]]--

local function Look(category, key)
	local own = category and db.own[category]
	local value = own and own[key]
	if value == nil then return db[key] end
	return value
end

function Glow:Get(key, category)
	if LOOK[key] then return Look(category, key) end
	return db[key]
end

function Glow:GetColor(category)
	local color = db.colors[category] or db.colors.other
	return color[1], color[2], color[3]
end

function Glow:IsCategoryShown(category)
	return db.categories[category] == true
end

function Glow:HasOwn(category)
	return category ~= nil and db.own[category] ~= nil
end

local listeners = {}

-- Called with no argument whenever a setting changes (the window refreshes itself).
function Glow:OnChange(func)
	listeners[#listeners + 1] = func
end

local function Notify()
	for _, func in ipairs(listeners) do func() end
end
G.Look, G.Notify = Look, Notify


--[[ State ]]--

local state = {
	active = false, -- module on and glow enabled
	gate = nil, -- the game's nameplate/icon on the interaction target: open, closed, nil = to apply
	pending = nil, -- "apply" or "restore" once combat ends
	combat = false,
	line = false, -- the fishing line is in the water
	leaving = false,
}
G.state = state

G.current = {} -- the lit target: anchor, unit, category, state, pending, since, name, progress, guid
