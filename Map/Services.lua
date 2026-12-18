--[[
	ForeverMap: town services on the minimap (innkeepers, bankers, mailboxes...).

	The game draws them only on its own minimap, from the server, in its own art, and
	tells addons nothing; these pins stand in for them, in our painted look
	(Media\Tracking), on our minimap (OwnMinimap.lua) and on the game's (indoors), with the
	game's tracking of them off (Minimap\Zoom.lua). The places come from QuestieDB's
	Forever database (Data\Services.lua, made by tools\convert_questie.py).

	Shown as the game would: only the kinds whose tracking is on in the tracking menu,
	only the character's side (and both sides' neutral ones), class trainers of the
	character's class. An NPC with several services shows one icon, the first tracked.
--]]

local _, F = ...
local ns = F.Map
local TITLE_R, TITLE_G, TITLE_B = F.Theme.RGBA("title") -- (the game's gold, from the theme)
local L = ns.L

F.AddStrings({
	-- settings
	SVC_INNKEEPER = "Innkeeper",
	SVC_BANKER = "Banker",
	SVC_AUCTIONEER = "Auctioneer",
	SVC_STABLEMASTER = "Stable Master",
	SVC_REPAIR = "Repair",
	SVC_BATTLEMASTER = "Battlemaster",
	SVC_CLASSTRAINER = "Class Trainer",
	SVC_PROFESSIONTRAINER = "Profession Trainer",
	SVC_FOOD = "Food & Drink",
	SVC_REAGENTS = "Reagents",
	SVC_MAILBOX = "Mailbox",
}, {
	SVC_INNKEEPER = "Estalajadeiro",
	SVC_BANKER = "Banqueiro",
	SVC_AUCTIONEER = "Leiloeiro",
	SVC_STABLEMASTER = "Mestre de estábulo",
	SVC_REPAIR = "Conserto",
	SVC_BATTLEMASTER = "Mestre de batalha",
	SVC_CLASSTRAINER = "Instrutor de classe",
	SVC_PROFESSIONTRAINER = "Instrutor de profissão",
	SVC_FOOD = "Comida e bebida",
	SVC_REAGENTS = "Reagentes",
	SVC_MAILBOX = "Caixa de correio",
})

local Services = {miniOnly = true}
ns.ServicePins = Services

local MEDIA = ns.MEDIA .. "Tracking\\"
local LABELS = {
	innkeeper = L.SVC_INNKEEPER, banker = L.SVC_BANKER, auctioneer = L.SVC_AUCTIONEER,
	stablemaster = L.SVC_STABLEMASTER, repair = L.SVC_REPAIR, battlemaster = L.SVC_BATTLEMASTER,
	classtrainer = L.SVC_CLASSTRAINER, professiontrainer = L.SVC_PROFESSIONTRAINER,
	food = L.SVC_FOOD, reagents = L.SVC_REAGENTS, mailbox = L.SVC_MAILBOX,
}

local parsed = {} -- uiMapID -> {{kind, x, y, faction, npc, class}, ...}


--[[ Names in the game's language ]]--

-- The data has English names only. The server tells the client an NPC's name and title
-- (as on its tooltip) when asked through a creature link; the answer is kept in
-- ForeverUIDB.map.npcNames (per language), so each NPC is asked once.
local LINK = "unit:Creature-0-0-0-0-%d-0000000000"
local scanner
local pending, asking = {}, false
local unanswered = {} -- NPCs the server never told about (not on this realm): not asked again this session

-- The lines of a creature link's tooltip, or nil while the server has not answered.
local function TooltipLines(npc)
	local link = LINK:format(npc)
	if C_TooltipInfo and C_TooltipInfo.GetHyperlink then
		local data = C_TooltipInfo.GetHyperlink(link)
		local lines = data and data.lines
		if lines and lines[1] then
			return lines[1].leftText, lines[2] and lines[2].leftText
		end
		return
	end
	if not scanner then
		scanner = CreateFrame("GameTooltip", "ForeverMapScanTooltip", nil, "GameTooltipTemplate")
	end
	scanner:SetOwner(WorldFrame, "ANCHOR_NONE")
	scanner:SetHyperlink(link)
	local left1, left2 = _G.ForeverMapScanTooltipTextLeft1, _G.ForeverMapScanTooltipTextLeft2
	local name = left1 and left1:GetText()
	local title = scanner:NumLines() > 1 and left2 and left2:GetText() or nil
	scanner:Hide()
	return name, title
end

-- Asks for one NPC; true when its name is known now.
local function Ask(npc)
	if ns.db.npcNames[npc] then return true end
	local ok, name, title = pcall(TooltipLines, npc)
	if not (ok and F.ReadableText(name)) then return false end
	-- the second line is the title (<Innkeeper>), unless the NPC has none and it is the level line
	if not F.ReadableText(title) or title:find(LEVEL or "Level", 1, true) then
		title = ""
	end
	ns.db.npcNames[npc] = name .. "\n" .. title
	return true
end

-- Asks for the NPCs of the zone a few at a time; those not answered yet are asked again later.
local function AskPending()
	local tries = 0
	for npc, count in pairs(pending) do
		if Ask(npc) then
			pending[npc] = nil
		elseif count >= 5 then
			pending[npc] = nil
			unanswered[npc] = true
		else
			pending[npc] = count + 1
		end
		tries = tries + 1
		if tries >= 8 then break end
	end
	if next(pending) then
		C_Timer.After(0.5, AskPending)
	else
		asking = false
	end
end

local function Want(npc)
	if npc == 0 or ns.db.npcNames[npc] or pending[npc] or unanswered[npc] then return end
	pending[npc] = 0
	if not asking then
		asking = true
		C_Timer.After(0.5, AskPending)
	end
end

-- Name and title in the game's language, when known.
local function LocalName(npc)
	local known = ns.db.npcNames[npc]
	if not known then return end
	local name, title = known:match("^(.-)\n(.*)$")
	return name, title ~= "" and title or nil
end

-- An NPC's name in the game's language (asked from the server the first time), or nil
-- until the server has answered. (the graveyards' spirit healer, Death.lua)
function ns.NpcName(npc)
	local name = LocalName(npc)
	if not name then Want(npc) end
	return name
end

ns:On("Loaded", function()
	-- names of another language are of no use
	if ns.db.npcNamesLocale ~= GetLocale() then
		ns.db.npcNames = {}
		ns.db.npcNamesLocale = GetLocale()
	end
end)


local function Parse(mapID)
	local list = parsed[mapID]
	if list then return list end
	list = {}
	local data = ns.Services and ns.Services.maps[mapID]
	local kinds = ns.Services and ns.Services.kinds
	if data then
		for record in data:gmatch("[^;]+") do
			local kind, x, y, faction, npc, class = record:match("^(%d+),(%d+),(%d+),(%a),(%d+),?(%u*)$")
			if kind then
				list[#list + 1] = {kinds[tonumber(kind)], tonumber(x) / 10000, tonumber(y) / 10000, faction,
					tonumber(npc), class ~= "" and class or nil}
			end
		end
	end
	parsed[mapID] = list
	return list
end

-- The services of a map for the character (its side, its class' trainers), of the kinds
-- shown(kind) allows; an NPC with several services gets one entry, of its first shown kind.
local function CollectFor(mapID, add, shown, extra)
	local list = Parse(mapID)
	if #list == 0 then return end
	local group = UnitFactionGroup("player")
	local side = group == "Alliance" and "A" or group == "Horde" and "H" or nil
	local _, class = UnitClass("player")
	local kinds = ns.Services.kinds
	local seen = {}
	for _, item in ipairs(list) do
		local kind, faction, npc = item[1], item[4], item[5]
		if shown(kind) and (faction == "N" or faction == side) and (not item[6] or item[6] == class)
			and (npc == 0 or not seen[npc]) then
			if npc ~= 0 then
				seen[npc] = true
				Want(npc)
			end
			local entry = {x = item[2], y = item[3], icon = MEDIA .. kind, kind = kind, npc = npc}
			for key, value in pairs(extra) do entry[key] = value end
			-- clustered on the world map with their own kind only
			entry.clusterKey = 1000 + (tIndexOf(kinds, kind) or 0)
			add(entry)
		end
	end
end

-- On our own minimap and on the game's (indoors, in dungeons, as a ghost): one pin layer
-- for both (Minimap\Pins.lua), drawn once. The game's tracking of these kinds is off then
-- (Minimap\Zoom.lua), so its own art is not drawn under ours.
function Services:IsEnabled()
	return ns.db.miniOwnServices
end

-- On the minimap: what the tracking menu has on, as the game's minimap does (the player's
-- choice kept by Zoom.lua while the game's tracking of them is off). Sized as the flight masters.
local MINI_EXTRA = {}
function Services:Collect(mapID, _, add)
	local tracked = ns.Minimap.TrackedServiceKeys()
	CollectFor(mapID, add, function(kind) return tracked[kind] end, MINI_EXTRA)
end

function Services:Tooltip(_, list)
	for i, entry in ipairs(list) do
		if i > 1 then GameTooltip:AddLine(" ") end
		local name = entry.npc ~= 0 and ns.Services.names[entry.npc]
		if name then
			Want(entry.npc) -- (asked in the background: the name in the game's language at the next hover)
			local localName, title = LocalName(entry.npc)
			ns.TipLine(localName or ns.Name(name), "text")
			GameTooltip:AddLine(title or LABELS[entry.kind] or entry.kind, TITLE_R, TITLE_G, TITLE_B)
		else
			ns.TipLine(LABELS[entry.kind] or entry.kind, "text")
		end
	end
end

ns.Pins:Register(Services)

-- Kept by map (Pins:Remember), by the character's side and what the tracking menu has on (Want: the
-- NPCs' names were asked for when the entries were made).
local tracking = {}
ns.Pins:Remember(Services, function()
	local tracked = ns.Minimap.TrackedServiceKeys()
	for i, kind in ipairs(ns.Services and ns.Services.kinds or {}) do
		tracking[i] = tracked[kind] and "1" or "0"
	end
	return (UnitFactionGroup("player") or "-") .. table.concat(tracking)
end)


--[[ On the world map ]]--

-- The kinds chosen in the options (ns.db["svc_" .. kind]), on zone and city maps.
local WorldServices = {worldOnly = true, Tooltip = Services.Tooltip}
ns.WorldServicePins = WorldServices
Services.KINDS = {"innkeeper", "banker", "auctioneer", "mailbox", "classtrainer", "professiontrainer",
	"stablemaster", "battlemaster", "repair", "food", "reagents"}
Services.LABELS = LABELS

local ZONE = ns.MAP_ZONE
local WORLD_EXTRA = {cluster = true, level = 0, scale = 0.85}

local function ShownOnMap(kind)
	return ns.db["svc_" .. kind]
end

function WorldServices:IsEnabled()
	return ns.db.mapServices
end

function WorldServices:Collect(mapID, info, add)
	if info.mapType < ZONE then return end -- not on continents: too many
	CollectFor(mapID, add, ShownOnMap, WORLD_EXTRA)
end

ns.Pins:Register(WorldServices)
-- (by the character's side; the kinds shown are options: Pins:MarkDirty())
ns.Pins:Remember(WorldServices, function() return UnitFactionGroup("player") or "-" end)

-- The tracking menu changed what is tracked.
ns:RegisterEvent("MINIMAP_UPDATE_TRACKING", function()
	if Services:IsEnabled() then ns.Minimap:RefreshPins() end
end)
