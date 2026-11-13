--[[
	ForeverMap: town services on our own minimap (innkeepers, bankers, mailboxes...).

	The game draws them only on its own minimap, from the server, and tells addons
	nothing; while our minimap (OwnMinimap.lua) covers the game's, these pins stand in
	for them, in our painted look (Media\Tracking). The places come from QuestieDB's
	Forever database (Data\Services.lua, made by tools\convert_questie.py).

	Shown as the game would: only the kinds whose tracking is on in the tracking menu,
	only the character's side (and both sides' neutral ones), class trainers of the
	character's class. An NPC with several services shows one icon, the first tracked.
--]]

local _, ns = ...
local L = ns.L

local Services = {miniOnly = true}
ns.ServicePins = Services

local MEDIA = "Interface\\AddOns\\ForeverMap\\Media\\Tracking\\"
local LABELS = {
	innkeeper = L.SVC_INNKEEPER, banker = L.SVC_BANKER, auctioneer = L.SVC_AUCTIONEER,
	stablemaster = L.SVC_STABLEMASTER, repair = L.SVC_REPAIR, battlemaster = L.SVC_BATTLEMASTER,
	classtrainer = L.SVC_CLASSTRAINER, professiontrainer = L.SVC_PROFESSIONTRAINER,
	food = L.SVC_FOOD, reagents = L.SVC_REAGENTS, mailbox = L.SVC_MAILBOX,
}

local parsed = {} -- uiMapID -> {{kind, x, y, faction, npc, class}, ...}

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

function Services:IsEnabled()
	return ns.OwnMinimap and ns.OwnMinimap:IsCovering() and ns.db.ownMinimapServices
end

function Services:Collect(mapID, _, add)
	local list = Parse(mapID)
	if #list == 0 then return end
	local tracked = ns.Minimap.ActiveTrackingKeys()
	local group = UnitFactionGroup("player")
	local side = group == "Alliance" and "A" or group == "Horde" and "H" or nil
	local _, class = UnitClass("player")
	local seen = {}
	for _, item in ipairs(list) do
		local kind, faction, npc = item[1], item[4], item[5]
		if tracked[kind] and (faction == "N" or faction == side) and (not item[6] or item[6] == class)
			and (npc == 0 or not seen[npc]) then
			if npc ~= 0 then seen[npc] = true end
			add({x = item[2], y = item[3], icon = MEDIA .. kind, kind = kind, npc = npc, miniScale = 0.8})
		end
	end
end

function Services:Tooltip(_, list)
	for i, entry in ipairs(list) do
		if i > 1 then GameTooltip:AddLine(" ") end
		local name = entry.npc ~= 0 and ns.Services.names[entry.npc]
		if name then
			GameTooltip:AddLine(ns.Name(name), 1, 1, 1)
			GameTooltip:AddLine(LABELS[entry.kind] or entry.kind, 1, 0.82, 0)
		else
			GameTooltip:AddLine(LABELS[entry.kind] or entry.kind, 1, 1, 1)
		end
	end
end

ns.Pins:Register(Services)

-- The tracking menu changed what is tracked.
ns:RegisterEvent("MINIMAP_UPDATE_TRACKING", function()
	if ns.Minimap.RefreshPins then ns.Minimap:RefreshPins() end
end)
