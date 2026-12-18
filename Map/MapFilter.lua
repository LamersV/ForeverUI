--[[
	ForeverMap: what the world map shows, chosen from a menu on the map (the filter button
	by the zoom buttons, MapZoom.lua). The same switches as the options page, one click away;
	a change shows on the map at once and the menu stays open.
--]]

local _, F = ...
local ns = F.Map
local L = ns.L

F.AddStrings({
	-- settings
	FILTER_MARKERS = "My markers",
	FILTER_SERVICES_ON = "Show town services",
	FILTER_MORE = "More options...",
}, {
	FILTER_MARKERS = "Meus marcadores",
	FILTER_SERVICES_ON = "Mostrar os serviços das cidades",
	FILTER_MORE = "Mais opções...",
})

local MapFilter = {}
ns.MapFilter = MapFilter

local TRACKING = ns.MEDIA .. "Tracking\\"

local function Pins() ns.Pins:MarkDirty() end

-- {label, saved setting, what to redo after a change (only for a setting with no options row: a
-- row's own apply runs, Map/Settings.lua), the setting it depends on}
local ENTRIES = {
	{L.OPT_DUNGEONS, "dungeons", Pins},
	{L.OPT_PIERS, "piers", Pins},
	{L.OPT_FLIGHTS, "flights", Pins},
	{L.OPT_GRAVEYARDS, "graveyards", Pins},
	{L.OPT_CORPSE, "corpse", Pins},
	{L.OPT_QUESTS, "quests", Pins},
	{L.OPT_TURNINS, "turnins", Pins},
	{L.OPT_TURNINS_PENDING, "turninsPending", Pins, "turnins"},
	{L.OPT_REPEATABLES, "repeatables", function() ns.Quests:Reset() end, "quests"},
	{L.OPT_CONVERGENCES, "convergences", Pins},
	{L.OPT_RARES, "rares", function() ns.Rares:Apply() end},
	{L.FILTER_MARKERS, "markersShown", function()
		ns.Pins:MarkDirty()
		ns.MapZoom:RefreshButtons() -- (only the markers button: no rebuild of the game's map)
	end},
	{L.OPT_QUEST_AREAS, "questAreas", function() ns:Fire("QuestAreasChanged") end},
	{L.OPT_MAP_LEVELS, "mapLevels", function() ns.OwnMap:RefreshExplored() end},
}

-- A switch of the options (its row in the registry: S:Set runs the option's own apply and tells
-- an open options window), or of a saved value with no row (after: what to redo).
local function Checkbox(parent, label, key, after)
	local box = parent:CreateCheckbox(label,
		function() return ns.db[key] and true or false end,
		function()
			local row = F.Settings:FindRow("map", key)
			if row then
				F.Settings:Set(row, not F.Settings:Get(row))
			else
				ns.db[key] = not ns.db[key]
				if after then after() end
			end
			return MenuResponse and MenuResponse.Refresh -- keep the menu open
		end)
	return box
end

function MapFilter:Open(owner)
	if not (MenuUtil and MenuUtil.CreateContextMenu) then
		ns:OpenSettings()
		return
	end
	MenuUtil.CreateContextMenu(owner, function(_, root)
		root:CreateTitle(L.FILTER_TITLE)
		for _, entry in ipairs(ENTRIES) do
			local box = Checkbox(root, entry[1], entry[2], entry[3])
			local parentKey = entry[4] -- (a sub-option does nothing while its parent is off)
			if parentKey and box and box.SetEnabled then
				box:SetEnabled(function() return ns.db[parentKey] and true or false end)
			end
		end

		-- town services, by kind (Services.lua)
		local services = root:CreateButton(L.SEC_SERVICES)
		Checkbox(services, L.FILTER_SERVICES_ON, "mapServices", Pins)
		services:CreateDivider()
		for _, kind in ipairs(ns.ServicePins.KINDS) do
			local label = ("|T%s%s:16:16|t %s"):format(TRACKING, kind, ns.ServicePins.LABELS[kind])
			Checkbox(services, label, "svc_" .. kind, Pins)
		end

		root:CreateDivider()
		root:CreateButton(L.FILTER_MORE, function() ns:OpenSettings("map") end)
	end)
end
