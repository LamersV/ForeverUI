--[[
	ForeverUI - Hub (what was ForeverHub): its settings, modules and shared helpers.

	The events, the combat queue, deferred calls, slash commands and the allocation profile
	are the core's (Core/Core.lua); this domain reads them through F.
--]]

local _, F = ...
local ns = F:NewDomain("Hub", {defer = "frame"})
ns.L = F.L -- (every string is in F.L: each file adds its own with F.AddStrings)

F.AddStrings({
	-- /foui commands (the help of each in the command list)
	CMD_MEM = "Measure what allocates memory (run again to see the result)",
	-- performance
	MEM_STARTED = "measuring memory allocations. Play normally for a few minutes, then type /foui mem again.",
	MEM_REPORT = "allocated in %.1f min: %.1f MB (%.1f MB/min). What allocated most:",
	MEM_CALLS = "%d calls",
	MEM_NOTHING = "nothing allocated.",
}, {
	CMD_MEM = "Mede o que aloca memória (rode de novo para ver o resultado)",
	MEM_STARTED = "medindo a memória alocada. Jogue normalmente por alguns minutos e digite /foui mem de novo.",
	MEM_REPORT = "alocado em %.1f min: %.1f MB (%.1f MB/min). O que mais alocou:",
	MEM_CALLS = "%d chamadas",
	MEM_NOTHING = "nada alocado.",
})


--[[ Saved variables ]]--

ns.defaults = {
	modules = {bags = true, mover = true, errors = true, disenchant = true, sparkles = true},
	positions = {}, -- the Hub's own windows
	errors = {
		chat = true,
		sound = false,
		showLocals = false,
		popup = false,
		suppressBlizzard = true,
		ignored = {}, -- error key (message without addresses) -> true: never caught again
	},
	mover = {
		save = "session", -- "off" | "session" | "always"
		modifier = "NONE", -- modifier key required to drag
		scaling = true,
		hold = true, -- an open window keeps its place and size while others open and close
		positions = {},
	},
	bags = {
		columns = 12,
		bankColumns = 16,
		itemScale = 1,
		spacing = 2,
		reverseBags = false,
		qualityBorder = true,
		junkIcon = true,
		questIcon = true,
		tooltipCounts = true,
		splitBags = true, -- profession bags in their own groups
		colorBags = true, -- tint the slots of profession bags
		sellJunkButton = true,
		unusable = true, -- red tint on items this character cannot use
		newGlow = true,
		itemLevel = true,
		boe = true,
		lowSpace = 4, -- free slots left when the counter turns red
		upgrade = true, -- % better/worse than the equipped item
		upgradeMode = "stats", -- "stats" (class weighted) or "level"
		upgradeOnly = false, -- show only improvements
		disenchantMark = true, -- icon on gear worth disenchanting (enchanters)
		disenchantMarkAlways = false, -- ...also on characters without Enchanting
		junkMarked = {}, -- itemID -> true: sold as junk although not gray
		junkKeep = {}, -- itemID -> true: gray items never sold
		locked = {}, -- itemID -> true: locked (Alt+right-click): never junk, sold or marked to disenchant
		showBagBar = {inventory = false, bank = false},
		byType = {inventory = true, bank = true}, -- items in sections by type (Bags/Categories.lua); false: bag by bag
		hiddenBags = {},
		positions = {},
	},
	minimap = {hide = false, angle = 205},
	merchant = {
		restockEnabled = true,
		restock = {}, -- character key (F:CharKey) -> {itemID -> amount to keep in the bags}
		autoSell = true, -- sell junk when a merchant opens
		autoRepair = true,
		guildRepair = true, -- use guild funds first when allowed
		knownGray = true, -- grey out in the vendor window what the character already knows
	},
	automation = {
		fasterLoot = true, -- take everything at once when auto loot is on
		lootLimit = true, -- warn when a stack does not fit the item's unique limit
		autoRes = true, -- accept resurrections (not from someone in combat)
		hideErrors = true, -- hide the red error spam, keep the important ones
		keepTracking = true, -- spell tracking (Find Herbs...) back on after death or a loading screen
		tracking = {}, -- character key (F:CharKey) -> {spellID = true}: the tracking wanted (Tracking.lua)
		popupEnter = true, -- Enter presses a dialog's first button (PopupKeys.lua)
		deathLog = true, -- a chat line at each death, its link opens the death log (DeathLog.lua)
		deathRecap = true, -- the game's death recap window opens the death log instead (DeathLog.lua)
		fishing = true, -- a double right-click on the world casts Fishing with a pole on (Fishing.lua)
		fishingLure = true, -- ...putting a lure on first when the pole has none (Fishing.lua)
		fishingLine = true, -- a notice when the line comes back without a fish (Fishing.lua)
		fishingSound = true, -- the splash easy to hear while the line is out (Fishing.lua)
		fishingMaster = 1, -- ...the volumes then (0-1)
		fishingMusic = 0,
		fishingAmbience = 0,
		fishingEffects = 1,
		fishingCounter = true, -- the fishing counter: casts, catches, fish per hour, what came out (Fishing.lua)
		positions = {},
	},
	durability = {show = true, warn = true, threshold = 20, repairCost = true},
	xp = {show = true},
	actionbars = {manaCost = true, attackFlash = true},
	professions = {
		shopping = true, -- shopping list, its window and the merchant button
		guide = true, -- leveling suggestions beside the profession window
		guideCollapsed = false,
		tooltip = true, -- recipes that use a material
		skinning = true, -- Skinning skill on creature tooltips
		recipes = {}, -- recipeID -> {n = name, r = {itemID, amount...}, o = product, i = icon}
		chars = {}, -- character key (F:CharKey) -> {[skill line] = {name, skill, max, known = {[recipeID] = difficulty}}}
		list = {}, -- character key (F:CharKey) -> {[recipeID] = crafts}
		vendor = {}, -- itemID -> unit price at a vendor
	},
	performance = {show = true, fps = true, latency = true, memory = false, clock = false},
	gold = {
		show = true,
		days = {}, -- character key (F:CharKey) -> {day = "YYYY-MM-DD", gained, spent}
		ledger = {}, -- character key -> {["YYYY-MM-DD"] = {source = {gained, spent}}} (Ledger.lua)
	},
	tooltip = {itemLevel = true, ids = false, unitPrice = true, targetOfTarget = true, disenchant = true, disenchantModifier = "NONE",
		questItem = true, -- questItem: the quests that ask for an item
		anchor = "default"}, -- anchor: "default" (the game's fixed corner) or "cursor" (Tooltips.lua)
	chat = {
		copyButton = false, -- a copy button on each chat window (the sidebar's copies the dock's tab)
		urls = true,
		tooltips = true, -- tooltip when the mouse is over a link
		itemInfo = true, -- icon, item level and upgrade next to item links
		shortChannels = true, -- [2. Trade - City] -> [T]
		playerInfo = true, -- class icon and level before the name of who speaks
		highlight = true, keywords = "", highlightSound = true, -- the character's name and chosen words
		history = true, -- lines and typed text back after /reload and login
		arrows = true, -- arrow keys go through what was typed, without Alt
		altInvite = true, -- Alt+click on a name invites
		hideButtons = true, -- look (after /reload)
		channelBar = true, -- a button per channel: a click opens a tab with only that channel
		filterButton = true, -- button on each chat window: open a tab with only one channel
		skin = true, -- tabs, windows and edit box in the look of the channel bar (after /reload)
		sidebar = true, -- buttons left of the chat: friends, copy, chat shortcuts, options (after /reload)
		terms = true, -- WoW terms (LFM, LoS, RFC...) become links with their meaning
		compactLoot = true, -- loot lines shortened: + [item] x3
	},
	sparkles = {
		questLoot = true, -- the game's sparkle on quest items, kept on (the object glow: ns.db.glow)
		questMobs = true, -- quest beacon on every nameplate of a creature a quest needs
		questStyle = "icon", -- "icon" (our quest icon beside the plate) or "beacon"
		questProgress = true, questBeam = true, -- "3/8" beside the mark, beam rising from it
		questColor = "gold", questScale = 100, -- beacon color and size (%)
		questIntensity = 50, -- strength of the light (%); the mark and progress stay sharp
		questHalo = true, questHaloAlpha = 50, -- icon style: soft light around the plate, its strength (%)
	},
	qol = {
		questLevels = true, -- [16] before quest names (tracker and log)
		readyXP = true, -- XP of the quests ready to hand in, on the experience line
		bestReward = true, -- most valuable and best upgrade among the reward choices
		mailRecipients = true,
		openBoxes = true, -- button that opens the next container in the bags
		ammo = true, ammoWarn = true, ammoLow = 200, -- ammo and soul shards: footer counter, warning
		slotLevels = true, -- item level on the character and inspect slots
		avgItemLevel = true, -- average item level under the level line of the same windows
		buffReminders = true, petReminders = true,
		cooldownAlerts = true, -- a chat line when a profession cooldown is ready, any character (Characters.lua)
		pvpEncounters = true, -- keep the enemy players fought, killed and killed by (Encounters.lua)
	},
	alts = {}, -- character key (F:CharKey) -> what the characters window shows of it (Characters.lua)
	pvp = {}, -- character key -> enemy GUID -> the encounters with that enemy player (Encounters.lua)
	cvars = {}, -- console variable -> value chosen in the options (only these are managed)
	cvarHolds = {}, -- console variable -> {player, held}: held by one of our parts (CVars:Hold)
	fishingLog = {}, -- character key (F:CharKey) -> {session = {...}, zones = {zone name -> {catches, items}}} (Fishing.lua)
}

-- Modules register themselves here and are initialised in TOC order.
local modules = {}

function ns:NewModule(name)
	local module = {name = name}
	modules[#modules + 1] = module
	ns[name] = module
	return module
end

local function SafeCall(module, method)
	local func = module[method]
	if func then
		F.Call(func, module) -- (reported where it happened: its stack and locals kept)
	end
end

-- After the core opened the saved data (Core/Data.lua registers its handler first).
ns:OnLoad(function()
	ns.db = F.MergeDefaults((F:DomainData("hub")), ns.defaults)
	ns.playerName = F.me.name or ns.playerName
	ns.playerKey = F:CharKey() -- this character's key, nil while unknown (see ns.playerName)

	for i = 1, #modules do
		SafeCall(modules[i], "OnInitialize")
	end
end)

-- (after Core/Character.lua's PLAYER_LOGIN: the GUID is known and old keys can be adopted)
ns:RegisterEventOnce("PLAYER_LOGIN", function()
	ns.playerName = F.me.name or ns.playerName
	ns.playerKey = F:CharKey()
	for i = 1, #modules do
		SafeCall(modules[i], "OnLogin")
	end
end)

-- The parts that can be turned off as a whole (bags, mover, errors, disenchant, sparkles).
function ns:IsModuleActive(module)
	return ns.db.modules[module] and true or false
end


--[[ Helpers ]]--

-- Every chat window: the ten fixed ones and the whisper windows the game opens later
-- (ChatFrame11 and up, listed in CHAT_FRAMES).
function ns:ChatWindows()
	local list, seen = {}, {}
	local function Add(frame)
		if frame and not seen[frame] then
			seen[frame] = true
			list[#list + 1] = frame
		end
	end
	for i = 1, NUM_CHAT_WINDOWS or 10 do Add(_G["ChatFrame" .. i]) end
	for _, name in ipairs(CHAT_FRAMES or {}) do Add(_G[name]) end
	return list
end

-- L[key] formatted with count (and the rest), or L[key .. "_ONE"] when count is 1:
-- "1 error", not "1 errors".
function ns:Plural(key, count, ...)
	local L = ns.L
	local text = count == 1 and L[key .. "_ONE"] or L[key]
	return text:format(count, ...)
end

-- This character's first name and realm, for what is shown and matched by name (chat, quest
-- credit). Per-character data is keyed by F:CharKey() (the GUID, Core/Character.lua), never by
-- the name: on this server two characters can share a first name. Keys that were written
-- before ("Name-Realm"; "Name" in realms[realm]) are moved to the GUID on that character's
-- login (F:CharData / F:AdoptCharData, from OnLogin: nothing is adopted before PLAYER_LOGIN);
-- until then they are shown with F:CharName. Without a GUID nothing is saved (session tables).
ns.playerName = F.me.name -- (Core/Character.lua already asked UnitName and skipped a secret value)
ns.realm = F.me.realm or GetRealmName()



--[[ /foui mem: what allocates memory ]]--

local PROFILE_ROWS = 15

local function ProfileReport(profile)
	local L = ns.L
	local minutes = math.max((GetTime() - profile.at) / 60, 1 / 60)
	local keys, total = {}, 0
	for key, kb in pairs(profile.kb) do
		keys[#keys + 1] = key
		total = total + kb
	end
	table.sort(keys, function(a, b) return profile.kb[a] > profile.kb[b] end)
	ns:Print(L.MEM_REPORT:format(minutes, total / 1024, total / 1024 / minutes))
	for i = 1, math.min(#keys, PROFILE_ROWS) do
		local key = keys[i]
		local kb = profile.kb[key]
		print(("  |cffffd200%s|r  %.0f KB (%.0f KB/min)  %s"):format(key, kb, kb / minutes,
			L.MEM_CALLS:format(profile.calls[key] or 0)))
	end
	if #keys == 0 then print("  " .. L.MEM_NOTHING) end
end

-- (the profile is the core's, shared with /foui cpu rec: either command stops what the other started)
ns:RegisterCommand("mem", function()
	if F:IsProfiling() then
		local profile = F:StopProfile()
		if profile then ProfileReport(profile) end
	else
		F:StartProfile()
		ns:Print(ns.L.MEM_STARTED)
	end
end, function() return ns.L.CMD_MEM end)
