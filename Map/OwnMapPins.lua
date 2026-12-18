--[[
	ForeverMap: the game's things on our own map, as our pins (OwnMap.lua is the view; the files of
	our map are listed there). The game's canvas is hidden under ours, so what it showed is drawn
	here by pin providers (Pins.lua), only while our map is on: the quests of the log (LogQuests;
	the same quests on the minimap, MiniQuests), points of interest (capitals and the like) and
	the game's waypoint. And the quest log's bursts, looked at once (QuestLogSettled).
--]]

local _, F = ...
local ns = F.Map
local L = ns.L

F.AddStrings({
	-- settings
	GAME_QUEST_HINT = "Click: select in the quest log  ·  Shift+click: track/untrack  ·  Right-click: back",
	QUEST_READY = "Ready to turn in",
	QUEST_STEP = "Next step: on the way to the objective, on another map",
	WAYPOINT = "Waypoint",
	WAYPOINT_HINT = "Click: remove  ·  Right-click: back",
	MINI_QUEST_HINT = "Click: select the quest  ·  Shift+click: track/untrack",
}, {
	GAME_QUEST_HINT = "Clique: selecionar no registro  ·  Shift+clique: acompanhar/parar  ·  Clique direito: voltar",
	QUEST_READY = "Pronta para entregar",
	QUEST_STEP = "Próximo passo: no caminho do objetivo, em outro mapa",
	WAYPOINT = "Destino",
	WAYPOINT_HINT = "Clique: remover  ·  Clique direito: voltar",
	MINI_QUEST_HINT = "Clique: selecionar a missão  ·  Shift+clique: acompanhar/parar",
})

local OwnMap = ns.OwnMap
local S = ns.OwnMapState
local TITLE_R, TITLE_G, TITLE_B = F.Theme.RGBA("title") -- (the game's gold, from the theme)

local POI_ICONS = "Interface\\Minimap\\POIIcons"
local floor = math.floor
local issecret = ns.issecret

--[[ The game's things on our map (pin providers, only while it is on) ]]--

-- What the next refresh of our pins collects: everything (whole), or one provider's entries only
-- (only: the waypoint's, RefreshWaypoint below; Pins:RefreshProvider).
local whole, only = false, nil

local function RunRefresh()
	local provider = not whole and only or nil
	whole, only = false, nil
	if provider then
		ns.Pins:RefreshProvider(provider)
	else
		ns.Pins:Refresh()
	end
end

-- (a moment after, the next refreshes of a burst joined in one; closed: only marked, rebuilt when it opens)
local function QueueRefresh()
	if S.map:IsShown() then
		ns:Defer("ownMapPins", RunRefresh, 0.3)
	else
		RunRefresh()
	end
end

-- Our pins again; with the map closed they are only marked to be rebuilt when it opens.
local function Refresh()
	if not OwnMap:IsActive() then return end
	whole = true
	QueueRefresh()
end

-- Quests of the log where the game shows them: a dark "..." badge in progress, dark "?" ready
-- to turn in. Selected as on the game's map and in its quest log: a light badge for the
-- super-tracked quest (its area stronger, marked and scrolled to in the list: QuestLog.lua).
-- Quests closer than a pin share one (stacked, only the top one could be reached).
local LogQuests = {worldOnly = true, hint = L.GAME_QUEST_HINT}

function LogQuests:IsEnabled()
	return OwnMap:IsActive()
end

-- The quests the game shows on map id: how many, into shownIDs / shownX / shownY (positions on id).
-- Read for the map shown (QuestAreas.QuestsOn: the game's data is held for one map at a time, the
-- game's own map's while it is open; another map is read by a snapshot of the data pointed there).
-- When the map shown has none and the held one lies inside it (a zone on its continent: this client
-- may keep a continent's quests empty), the held map's quests are put in place through the maps'
-- rectangles (ns.ChildRect, as our pins and the player's arrow), as before. A position off the map
-- shown is left out. Entries the game leaves off its own map are left out too (isMapIndicatorQuest:
-- QuestDataProviderMixin:ShouldShowQuest).
local shownIDs, shownX, shownY = {}, {}, {}
local function QuestsShown(id)
	local scaleX, scaleY, offsetX, offsetY = 1, 1, 0, 0
	local list = ns.QuestAreas.QuestsOn(id)
	if not list or #list == 0 then
		local held = ns.QuestAreas.HeldMap()
		local rect = held and held ~= id and ns.ChildRect(held, id)
		if not rect then return 0 end
		-- x on id = left + x on held * width
		scaleX, scaleY, offsetX, offsetY = rect[2] - rect[1], rect[4] - rect[3], rect[1], rect[3]
		list = ns.QuestAreas.QuestsOn(held)
		if not list then return 0 end
	end
	local count = 0
	for _, quest in ipairs(list) do
		local questID, x, y, indicator = quest.questID, quest.x, quest.y, quest.isMapIndicatorQuest
		if type(questID) == "number" and type(x) == "number" and type(y) == "number"
			and not issecret(questID) and not issecret(x) and not issecret(y)
			and not (indicator ~= nil and not issecret(indicator) and indicator) then
			x, y = offsetX + x * scaleX, offsetY + y * scaleY
			if x >= 0 and x <= 1 and y >= 0 and y <= 1 then
				count = count + 1
				shownIDs[count], shownX[count], shownY[count] = questID, x, y
			end
		end
	end
	return count
end

local function QuestEntry(questID, x, y, waypoint)
	local complete = C_QuestLog.IsComplete(questID)
	local icon = complete and "quest_poi_complete" or "quest_poi_progress"
	return {x = x, y = y, questID = questID, complete = complete, waypoint = waypoint, level = 4, cluster = true,
		icon = ns.PIN_MEDIA .. icon, iconSelected = ns.PIN_MEDIA .. icon .. "_selected"}
end

-- The selected quest's next step on map id when its objective is on another map (the way out,
-- the flight master, the boat): x, y, or nil. The game's map shows it as a pin of the quest
-- (QuestDataProviderMixin:RefreshAllData); ours hides the game's canvas, so it is drawn here.
-- onMap: the quests on the map at their own spot (none for them).
local function SelectedStep(id, onMap)
	local selected = ns.SuperTrackedQuest()
	if not selected or onMap[selected] then return end
	local x, y = ns.QuestAreas.WaypointOn(selected, id)
	if x and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
		return selected, x, y
	end
end

local onMapScratch = {}
function LogQuests:Collect(id, _, add)
	wipe(onMapScratch)
	for i = 1, QuestsShown(id) do
		local questID = shownIDs[i]
		onMapScratch[questID] = true
		add(QuestEntry(questID, shownX[i], shownY[i]))
	end
	local questID, x, y = SelectedStep(id, onMapScratch)
	if questID then add(QuestEntry(questID, x, y, true)) end
end

-- Selected, or pointed at in the quest log (under the mouse there, or its details open).
-- (context: Pins' table for one pass over every entry of every pin, the selected and the pointed
-- quest read once for all of them)
function LogQuests:IsTracked(entry, context)
	local questID = entry.questID
	if not context then
		return ns.SuperTrackedQuest() == questID or (ns.QuestLog and ns.QuestLog:PointedQuest() == questID)
	end
	if not context.quests then
		context.quests = true
		context.selected = ns.SuperTrackedQuest()
		context.pointed = ns.QuestLog and ns.QuestLog:PointedQuest()
	end
	return questID ~= nil and (questID == context.selected or questID == context.pointed)
end

-- Each quest of the pin: "[31] Title" in the color of its difficulty (as in the quest log),
-- the selected one marked with the theme's check in the accent (a click on a shared pin steps to the next).
local SELECTED_MARK
local function SelectedMark()
	if not SELECTED_MARK then
		local r, g, b = F.Theme.RGBA("accent")
		SELECTED_MARK = ("|T%s:14:14:0:0:32:32:0:32:0:32:%d:%d:%d|t"):format(F.Theme.Texture("check"),
			floor(r * 255 + 0.5), floor(g * 255 + 0.5), floor(b * 255 + 0.5))
	end
	return SELECTED_MARK
end

function LogQuests:Tooltip(_, list)
	local selected = #list > 1 and ns.SuperTrackedQuest()
	for i, entry in ipairs(list) do
		if i > 1 then GameTooltip:AddLine(" ") end
		local title = C_QuestLog.GetTitleForQuestID(entry.questID)
		title = type(title) == "string" and not issecret(title) and title or ("#" .. entry.questID)
		title = ns.QuestTitleText(title, ns.LogQuestLevel(entry.questID))
		if entry.questID == selected then title = SelectedMark() .. title end
		GameTooltip:AddLine(title, TITLE_R, TITLE_G, TITLE_B)
		if entry.complete then
			ns.TipLine(L.QUEST_READY, "success")
		end
		-- the next step (a pin of the way to another map), as the game's quest pin says it
		local step = entry.waypoint and C_QuestLog.GetNextWaypointText and C_QuestLog.GetNextWaypointText(entry.questID)
		if type(step) == "string" and step ~= "" and not issecret(step) then
			ns.TipLine("- " .. step, "text", true)
		elseif entry.waypoint then
			ns.TipLine(L.QUEST_STEP, "text", true)
		end
		local objectives = C_QuestLog.GetQuestObjectives(entry.questID)
		for _, objective in ipairs(objectives or {}) do
			local text = objective.text
			if type(text) == "string" and text ~= "" and not issecret(text) then
				ns.TipLine("- " .. text, objective.finished and "textMuted" or "text")
			end
		end
		-- items that drop for it, still to get (GetQuestLogItemDrop: the game's quest pin lists them too)
		local index = not entry.complete and GetNumQuestItemDrops and C_QuestLog.GetLogIndexForQuestID(entry.questID)
		for drop = 1, index and GetNumQuestItemDrops(index) or 0 do
			local text, _, finished = GetQuestLogItemDrop(drop, index)
			if type(text) == "string" and text ~= "" and not issecret(text) and not finished then
				ns.TipLine("- " .. text, "text", true)
			end
		end
	end
end

-- Shift+click: tracked in the objectives or not, as Shift+click does in the quest log.
local function ToggleWatch(questID)
	if not (C_QuestLog.GetQuestWatchType and C_QuestLog.AddQuestWatch) then return end
	if C_QuestLog.GetQuestWatchType(questID) ~= nil then
		C_QuestLog.RemoveQuestWatch(questID)
		F.Theme.Play("checkOff")
	elseif C_QuestLog.AddQuestWatch(questID) == false then
		if OBJECTIVES_WATCH_TOO_MANY then
			UIErrorsFrame:AddMessage(OBJECTIVES_WATCH_TOO_MANY, 1, 0.1, 0.1, 1)
		end
	else
		F.Theme.Play("checkOn")
	end
end

-- Click: selects the quest (as the game's pin does), or none when it was the selected one; on
-- a pin shared by several, the next of them at each click, then none.
-- (no Shift+click to the quest's details: the game's function changes the game's map)
function LogQuests:OnClick(pin, button, entry)
	if button ~= "LeftButton" then return end
	local list = pin.list or {entry}
	local selected = ns.SuperTrackedQuest()
	local at -- the selected quest's place in the pin's list
	for i, item in ipairs(list) do
		if item.questID == selected then
			at = i
			break
		end
	end
	if IsShiftKeyDown() then
		ToggleWatch(list[at or 1].questID)
		return true
	end
	if not (C_SuperTrack and C_SuperTrack.SetSuperTrackedQuestID) then return true end
	local nextQuest = list[(at or 0) + 1]
	F.Theme.Play(nextQuest and "checkOn" or "checkOff")
	C_SuperTrack.SetSuperTrackedQuestID(nextQuest and nextQuest.questID or 0)
	return true
end

-- The quest pointed at in the quest log changed: its pins get the ring.
ns:On("QuestPointedChanged", function()
	if OwnMap:IsActive() and S.map and S.map:IsShown() then ns.Pins:UpdateWaypoint() end
end)

ns.Pins:Register(LogQuests)

-- The same quests on the minimap. Our own (OwnMinimap.lua) covers the game's minimap and its
-- "?" where a complete quest is turned in (Quests.lua leaves those to the game): the complete
-- ones there (the game's minimap marks a quest in progress by its area, drawn by ours). And on
-- both, the game's or ours, the selected quest (super-tracked) with its light badge: the game's
-- minimap marks it with its own gold mark (an engine icon, no addon can repaint it), which our
-- badge, on the pins' layer over the game's minimap, covers. A click selects the quest as on
-- the map.
local MiniQuests = {miniOnly = true, hint = L.GAME_QUEST_HINT, miniHint = L.MINI_QUEST_HINT,
	Tooltip = LogQuests.Tooltip, OnClick = LogQuests.OnClick, IsTracked = LogQuests.IsTracked}

function MiniQuests:IsEnabled()
	return true
end

-- (context.neighbor: a zone beside yours, for the pins near its border. The game's data is held for
-- your zone: reading a neighbor's quests would point it there and back for each. Its quests are
-- left out; the selected quest's way there is the step on your zone.)
local miniOnMap = {}
function MiniQuests:Collect(id, _, add, context)
	if context and context.neighbor then return end
	local list = ns.QuestAreas.QuestsOn(id)
	if not list then return end
	local covering = ns.OwnMinimap and ns.OwnMinimap:IsCovering()
	local selected = ns.SuperTrackedQuest()
	wipe(miniOnMap)
	for _, quest in ipairs(list) do
		local questID, x, y = quest.questID, quest.x, quest.y
		if type(questID) == "number" and type(x) == "number" and type(y) == "number"
			and not issecret(questID) and not issecret(x) and not issecret(y) then
			miniOnMap[questID] = true
			local complete = C_QuestLog.IsComplete(questID)
			if (covering and complete) or questID == selected then
				local entry = QuestEntry(questID, x, y)
				-- (the selected one a little larger: it covers the game's mark, ~19 px)
				entry.miniScale, entry.cluster = questID == selected and 1 or 0.9, nil
				add(entry)
			end
		end
	end
	local questID, x, y = SelectedStep(id, miniOnMap)
	if questID then
		local entry = QuestEntry(questID, x, y, true)
		entry.miniScale, entry.cluster = 1, nil
		add(entry)
	end
end

ns.Pins:Register(MiniQuests)

-- Another quest selected, or the selected one's spot moved (its next objective): the minimap's
-- pins collected again (only then: the quest log updates at every kill).
local selectedKey
local function SelectedSpot()
	local questID = ns.SuperTrackedQuest()
	local zone = ns.Minimap and ns.Minimap.ZoneMap and ns.Minimap.ZoneMap()
	if not (questID and zone) then return tostring(questID) end
	local list = ns.QuestAreas.QuestsOn(zone.mapID)
	if list then
		for _, quest in ipairs(list) do
			if quest.questID == questID and not issecret(quest.x) and not issecret(quest.y) then
				return questID .. ":" .. tostring(quest.x) .. ":" .. tostring(quest.y)
			end
		end
	end
	-- (not on your zone: its next step there, which moves as the quest goes on)
	local x, y = ns.QuestAreas.WaypointOn(questID, zone.mapID)
	return questID .. (x and (":w" .. x .. ":" .. y) or "")
end

local function SelectedMoved()
	local key = SelectedSpot()
	if key == selectedKey then return end
	selectedKey = key
	if ns.Minimap and ns.Minimap.RefreshPins then ns.Minimap:RefreshPins() end
end

ns:RegisterEvent("SUPER_TRACKING_CHANGED", SelectedMoved) -- (and after the quest log's bursts: QuestLogSettled)

-- Points of interest (capitals and the like); the towns' and cities' art becomes our house.
local POIs = {worldOnly = true}

function POIs:IsEnabled()
	return OwnMap:IsActive()
end

local function PoiIcon(info)
	if ns.IsTownPOI(info) then return ns.PIN_MEDIA .. "capital" end
	local atlas = info.atlasName
	if type(atlas) == "string" and not issecret(atlas) and atlas ~= "" and ns.HasAtlas(atlas) then
		return atlas
	end
	local index = info.textureIndex
	if type(index) == "number" and not issecret(index) then
		if C_Minimap and C_Minimap.GetPOITextureCoords then
			local x1, x2, y1, y2 = C_Minimap.GetPOITextureCoords(index)
			if x1 then return POI_ICONS, {x1, x2, y1, y2} end
		end
	end
end

function POIs:Collect(id, _, add)
	if not (C_AreaPoiInfo and C_AreaPoiInfo.GetAreaPOIForMap) then return end
	local ok, ids = pcall(C_AreaPoiInfo.GetAreaPOIForMap, id)
	if not ok or type(ids) ~= "table" then return end
	for _, poiID in ipairs(ids) do
		local info = C_AreaPoiInfo.GetAreaPOIInfo(id, poiID)
		local position = info and info.position
		if position then
			local x, y = position:GetXY()
			local icon, coords = PoiIcon(info)
			if icon and type(x) == "number" and type(y) == "number" and not issecret(x) and not issecret(y) then
				add({x = x, y = y, icon = icon, coords = coords, level = 1,
					name = info.name, description = info.description})
			end
		end
	end
end

function POIs:Tooltip(_, list)
	for i, entry in ipairs(list) do
		if i > 1 then GameTooltip:AddLine(" ") end
		if type(entry.name) == "string" and not issecret(entry.name) then
			ns.TipLine(entry.name, "text")
		end
		if type(entry.description) == "string" and entry.description ~= "" and not issecret(entry.description) then
			GameTooltip:AddLine(entry.description, TITLE_R, TITLE_G, TITLE_B, true)
		end
	end
end

ns.Pins:Register(POIs)

-- The game's waypoint (its own pin is on the hidden canvas): on its map and the maps above. Where another
-- entry is at the same place (the waypoint was set from it) it is not shown at all: that entry's cyan
-- ring marks the destination (Pins.lua, yieldToEntries). Alone (a /way, a Ctrl+click, the game's "Map
-- Pin"): our map pin in the accent, its point on the spot, no ring.
local Waypoint = {worldOnly = true, hint = L.WAYPOINT_HINT, yieldToEntries = true}
local WAYPOINT_ICON = ns.MEDIA .. "Pins\\waypoint"

function Waypoint:IsEnabled()
	return OwnMap:IsActive()
end

function Waypoint:Collect(id, _, add)
	local wmap, wx, wy = ns:GetWaypoint()
	if not wmap then return end
	local x, y
	if wmap == id then
		x, y = wx, wy
	else
		x, y = ns.OnAncestor(wmap, id, wx, wy)
		if not x then return end
	end
	add({x = x, y = y, wmap = wmap, wx = wx, wy = wy, level = 6, icon = WAYPOINT_ICON, iconSelected = WAYPOINT_ICON,
		tint = "accent", anchor = "BOTTOM"})
end

function Waypoint:Tooltip(_, list)
	local entry = list[1]
	ns.TipLine(L.WAYPOINT, "text")
	GameTooltip:AddLine(("%s %.1f, %.1f"):format(ns.MapName(entry.wmap) or "", entry.wx * 100, entry.wy * 100), TITLE_R, TITLE_G, TITLE_B)
end

ns.Pins:Register(Waypoint)

-- The waypoint moved: only its entry collected again (the ring on the pin at its place is Pins' own,
-- at once: Pins:UpdateWaypoint), not every provider's.
local function RefreshWaypoint()
	if not OwnMap:IsActive() then return end
	only = Waypoint
	QueueRefresh()
end

-- The quest log changes often, in bursts (each kill of an objective, each loot, several times a
-- second in a fight): looked at once, QUESTS_SETTLE after the first of a burst (the later ones do
-- not put it off: a fight's steady stream would put it off for good). Then:
--   * the minimap's pins collected again when the selected quest's spot moved (SelectedMoved);
--   * our map's pins rebuilt only when the quests the game shows on it, or which of them are
--     complete, change. Closed, nothing is looked at: the pins are only marked to be collected again
--     when it opens (Pins' own OnShow), and the key is taken again then.
local QUESTS_SETTLE = 0.2
local questKey, questsQueued

local function QuestLogSettled()
	questsQueued = false
	SelectedMoved()
	local mapID = OwnMap:MapID()
	if not (OwnMap:IsActive() and mapID) then return end
	if not S.map:IsShown() then
		questKey = nil
		ns.Pins:Refresh() -- (closed: only marks the pins to be collected when it opens)
		return
	end
	-- (the quests our badges show, read as LogQuests:Collect reads them)
	local parts = {}
	wipe(onMapScratch)
	for i = 1, QuestsShown(mapID) do
		local questID = shownIDs[i]
		onMapScratch[questID] = true
		parts[i] = questID .. (C_QuestLog.IsComplete(questID) and "c" or "")
	end
	-- (and the selected quest's step to another map, which moves as the quest goes on)
	local stepQuest, stepX, stepY = SelectedStep(mapID, onMapScratch)
	if stepQuest then parts[#parts + 1] = ("w%d:%.4f:%.4f"):format(stepQuest, stepX, stepY) end
	local key = table.concat(parts, ",")
	if key ~= questKey then
		questKey = key
		Refresh()
	end
end

ns:RegisterEvent("QUEST_LOG_UPDATE", function()
	if questsQueued then return end
	questsQueued = true
	ns:Defer("ownMapQuests", QuestLogSettled, QUESTS_SETTLE)
end)
ns:RegisterEvent("AREA_POIS_UPDATED", Refresh)
ns:RegisterEvent("SUPER_TRACKING_CHANGED", function()
	if OwnMap:IsActive() and S.map:IsShown() then ns.Pins:UpdateWaypoint() end
	-- (another quest selected: its step to another map, when it has one, comes or goes)
	if not questsQueued then
		questsQueued = true
		ns:Defer("ownMapQuests", QuestLogSettled, QUESTS_SETTLE)
	end
end)

ns:On("WaypointChanged", RefreshWaypoint)
ns:On("QuestAreasChanged", function()
	if OwnMap:IsActive() and S.map:IsShown() then
		OwnMap.DrawAreas()
		-- (the quest data may have come since the map was shown: the badges looked at again)
		if not questsQueued then
			questsQueued = true
			ns:Defer("ownMapQuests", QuestLogSettled, QUESTS_SETTLE)
		end
	end
end)
