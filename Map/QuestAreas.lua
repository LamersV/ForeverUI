--[[
	ForeverMap: quest areas (the shaded zones where a quest's objectives are), on our own
	map (OwnMap.lua) and our own minimap (OwnMinimap.lua).

	Drawn by the game's own kind of frame for this (QuestPOIFrame, as on the game's map),
	so the shapes are the game's: one frame covers a whole map and draws, for that map, the
	areas of the quests of the log that are not complete yet. Shown by the option
	"questAreas"; "questAreaAlpha" is how strong they are. The game's map shows only the
	tracked quest's area; ours shows them all.

	Focus: the selected quest (super-tracked) and the one pointed at in the quest log
	(QuestLog.lua) are drawn by a second frame over the first, stronger, and with the option
	off too (as the game's map shows the selected quest's area).

	Only in the game's blue: the frame takes no color, and it draws well only with the
	game's quest area textures. Tried and dropped: recolored copies of them (TGA or BLP,
	an addon's texture comes out as the missing-texture green) and other textures of the
	game (archaeology, bonus objective, button fills: dark shapes with no soft edge).
--]]

local _, F = ...
local ns = F.Map

local QuestAreas = {}
ns.QuestAreas = QuestAreas

local FILL = "Interface\\WorldMap\\UI-QuestBlob-Inside"
local BORDER = "Interface\\WorldMap\\UI-QuestBlob-Outside"
local issecret = ns.issecret

local frames = {}
local focusOf = {} -- frame -> its focus frame
local isFocus = {} -- focus frame -> true

local function Style(frame)
	local strength = ns.db.questAreaAlpha or 0.45
	if isFocus[frame] then
		strength = math.min(0.9, strength + 0.3)
		frame:SetFillAlpha(math.floor(255 * strength + 0.5))
		frame:SetBorderAlpha(255)
		return
	end
	frame:SetFillAlpha(math.floor(255 * strength + 0.5))
	frame:SetBorderAlpha(math.floor(255 * math.min(1, strength * 1.7) + 0.5))
end

local function NewFrame(parent, focus)
	local ok, frame = pcall(CreateFrame, "QuestPOIFrame", nil, parent)
	if not (ok and frame and frame.DrawBlob) then return end
	isFocus[frame] = focus
	frame:SetFillTexture(FILL)
	frame:SetBorderTexture(BORDER)
	frame:SetBorderScalar(1.0)
	Style(frame)
	frame:EnableMouse(false) -- clicks and the wheel go to the map under it
	frames[#frames + 1] = frame
	return frame
end

-- A frame drawing quest areas, or nil when this client has none. Its focus frame is its
-- child: placed, sized, shown and hidden with it.
function QuestAreas:Create(parent)
	local frame = NewFrame(parent)
	if not frame then return end
	local focus = NewFrame(frame, true)
	if focus then
		focus:SetAllPoints()
		focusOf[frame] = focus
	end
	return frame
end

-- The strength option changed: every frame takes it, and draws again.
function QuestAreas:Restyle()
	for _, frame in ipairs(frames) do
		Style(frame)
	end
	ns:Fire("QuestAreasChanged")
end

-- The quests in focus: the selected one, the one pointed at in the quest log (reused list).
local focused = {}
local function FocusQuests()
	wipe(focused)
	local selected = ns.SuperTrackedQuest()
	local pointed = ns.QuestLog and ns.QuestLog:PointedQuest()
	if selected then focused[1] = selected end
	if pointed and pointed ~= selected then focused[#focused + 1] = pointed end
	return focused
end

-- Quests of the log whose areas are drawn: not complete (a complete one is turned in at a pin).
-- Read again only when the log changes: the zoom draws again every frame while it glides.
local list, listDirty = {}, true
local function QuestsToDraw()
	if not listDirty then return list end
	listDirty = false
	wipe(list)
	if not (C_QuestLog and C_QuestLog.GetNumQuestLogEntries) then return list end
	for i = 1, C_QuestLog.GetNumQuestLogEntries() do
		local info = C_QuestLog.GetInfo(i)
		local questID = info and not info.isHeader and not info.isHidden and info.questID
		if questID and questID > 0 and not C_QuestLog.IsComplete(questID) then
			list[#list + 1] = questID
		end
	end
	return list
end

-- The game keeps the quest areas of one map at a time: the map it shows, else the one you
-- are in (often a smaller map than the zone, which our minimap draws). Drawing another map
-- without asking first draws nothing: the minimap's areas went missing until the map was
-- opened and closed. So the game is pointed at the map drawn, unless its own map is open on
-- another one (it keeps its own; ours draw again when it closes, below). It answers with
-- QUEST_POI_UPDATE, which draws again.
-- The game points it back at its own map at its own updates (its quest log syncs to the map
-- it shows, or to where you are): when it took it back right after we pointed it, it is not
-- taken again for 2 seconds, so the two never pull it back and forth every frame.
-- When it keeps taking it back (its own updates while our map shows another one), we point it
-- again at most REPOINTS times within REPOINT_WINDOW seconds of the last time, then rest until
-- that window is over: no tug of war every 2 seconds for as long as the map is open.
local pointedMap, pointedAt = nil, 0
local GUARD = 2
local REPOINTS, REPOINT_WINDOW = 2, 15
local repoints = 0
local function Redraw() ns:Fire("QuestAreasChanged") end

-- True when the game's data is for mapID (now, or pointed at it just now), so it can be drawn.
local function PointQuestDataAt(mapID)
	if not C_QuestLog.SetMapForQuestPOIs then return true end
	-- (a client that does not tell the map held: taken as held once pointed at)
	local Current = C_QuestLog.GetMapForQuestPOIs or function() return pointedMap end
	if Current() == mapID then return true end
	if WorldMapFrame and WorldMapFrame:IsShown() and mapID ~= ns.ShownMapID() then
		return false -- (drawn again when it closes, below)
	end
	local wait = pointedMap == mapID and GUARD - (GetTime() - pointedAt)
	if wait and wait > 0 then
		-- taken back right after we pointed it: pointed again (and drawn) once the 2 s are over;
		-- without this the areas stayed missing until the next change of the quest log
		ns:Defer("questAreas", Redraw, wait + 0.05)
		return false
	end
	local now = GetTime()
	if pointedMap == mapID and now - pointedAt < REPOINT_WINDOW then
		if repoints >= REPOINTS then
			ns:Defer("questAreas", Redraw, REPOINT_WINDOW - (now - pointedAt) + 0.05)
			return false
		end
		repoints = repoints + 1
	else
		repoints = 0
	end
	pointedMap, pointedAt = mapID, now
	C_QuestLog.SetMapForQuestPOIs(mapID)
	-- (its data may come a moment later: drawn once more then, also if no QUEST_POI_UPDATE says so)
	ns:Defer("questAreas", Redraw, 0.3)
	return Current() == mapID
end

-- What a frame's drawing is for (the map, and its size on screen: drawn for one size).
local drawnMap, drawnSize = {}, {}
local function SizeOnScreen(frame)
	return (frame:GetWidth() or 0) * frame:GetEffectiveScale()
end

-- The game rebuilds its quest data after a quest event (a kill, a pick-up, a turn-in): for a
-- moment the map holds none of its quests' spots, and an area drawn then draws nothing. An
-- area frame that already shows this map at this size is not wiped while the data has none of
-- the quests it would draw: it is kept and drawn again a moment later, RETRIES times at most
-- (then the data is taken as it is: those quests have no area here any more). Each retry asks
-- the game to rebuild the data for the map it holds (QuestMapUpdateAllQuests, what its own map
-- does when it opens: with its map closed nothing else rebuilds it). Before this the minimap's
-- areas vanished after each kill until the map was opened and closed.
local RETRIES, RETRY_EVERY = 4, 1
local retries = 0
local onMapIDs = {}

-- true when the game's data for mapID holds at least one of the quests to draw
local function DataReady(mapID, quests, inFocus)
	if not C_QuestLog.GetQuestsOnMap then return true end
	local ok, onMap = pcall(C_QuestLog.GetQuestsOnMap, mapID)
	if not ok or type(onMap) ~= "table" then return true end
	wipe(onMapIDs)
	for _, quest in ipairs(onMap) do
		local id = quest.questID
		if type(id) == "number" and not issecret(id) then onMapIDs[id] = true end
	end
	for _, questID in ipairs(quests) do
		if onMapIDs[questID] then return true end
	end
	if inFocus then
		for _, questID in ipairs(inFocus) do
			if onMapIDs[questID] then return true end
		end
	end
	return false
end

local function Wipe(frame, focus, mapID)
	frame:DrawNone()
	if focus then focus:DrawNone() end
	drawnMap[frame], drawnSize[frame] = mapID, SizeOnScreen(frame)
end

-- Draws on a frame the areas the quests have on a map.
-- The game's data is for one map at a time: while it holds another one (the game took it back
-- for its own map, or its map is open on another), drawing would draw nothing and the areas
-- went missing for a while. Then what the frame drew for this map at this size is kept, and
-- it is drawn again once the data is back (QUEST_POI_UPDATE, the map closed, the guard over).
-- A drawing comes out empty now and then even with the data held for the right map (seen with
-- /foui map areas: the right map, the right quests; only the selected quest's area drawn): a
-- second look SETTLE seconds after each real drawing draws it again, once.
local SETTLE = 1.5
local settling = false
local function Settle()
	settling = true
	Redraw()
	settling = false
end

-- the last drawing of each frame, for /foui map areas: when, how many areas drawn, how many the
-- game refused (and the first refusal's message)
local lastDraw = setmetatable({}, {__mode = "k"})

local function DrawQuests(target, mapID, quests, skip, stats)
	target:SetMapID(mapID)
	for _, questID in ipairs(quests) do
		if not (skip and (questID == skip[1] or questID == skip[2])) then
			local ok, err = pcall(target.DrawBlob, target, questID, true)
			if ok then
				stats.drawn = stats.drawn + 1
			else
				stats.failed = stats.failed + 1
				stats.error = stats.error or tostring(err)
			end
		end
	end
end

function QuestAreas:Draw(frame, mapID)
	if not frame then return end
	local focus = focusOf[frame]
	-- a frame out of sight or with no size yet (our world map closed) is not drawn: nothing to
	-- see, and what it would draw is for no size; its owner draws it again when it shows
	if not frame:IsVisible() or SizeOnScreen(frame) < 1 then
		frame:DrawNone()
		if focus then focus:DrawNone() end
		drawnMap[frame], drawnSize[frame] = nil, nil
		return
	end
	local inFocus = focus and FocusQuests()
	if not (mapID and (ns.db.questAreas or (inFocus and inFocus[1]))) then
		Wipe(frame, focus, mapID)
		return
	end
	if not PointQuestDataAt(mapID) then
		if drawnMap[frame] ~= mapID or drawnSize[frame] ~= SizeOnScreen(frame) then
			Wipe(frame, focus, mapID) -- (another zone's, or another size's: out of place)
		end
		return
	end
	local shown = drawnMap[frame] == mapID and drawnSize[frame] == SizeOnScreen(frame)
	if shown and retries < RETRIES and not DataReady(mapID, QuestsToDraw(), inFocus) then
		retries = retries + 1
		if type(QuestMapUpdateAllQuests) == "function" then QuestMapUpdateAllQuests() end
		ns:Defer("questAreasRetry", Redraw, RETRY_EVERY)
		return -- (what it drew is kept meanwhile)
	end
	retries = 0
	Wipe(frame, focus, mapID)
	local stats = {at = GetTime(), drawn = 0, failed = 0}
	if ns.db.questAreas then
		-- (the ones in focus only on the focus frame: drawn twice, they would darken twice)
		DrawQuests(frame, mapID, QuestsToDraw(), inFocus, stats)
	end
	if inFocus and inFocus[1] then
		-- (at its parent's level: a child draws over its parent anyway, and one more would put it
		-- at the minimap rim's level, over its inner edge)
		focus:SetFrameLevel(frame:GetFrameLevel())
		DrawQuests(focus, mapID, inFocus, nil, stats)
	end
	lastDraw[frame] = stats
	if not settling then ns:Defer("questAreasSettle", Settle, SETTLE) end
end

-- The quest of the log whose area is drawn under (x, y) by a frame, or nil.
local function QuestUnder(frame, x, y)
	if not (frame and frame.UpdateMouseOverTooltip) then return end
	local ok, questID = pcall(frame.UpdateMouseOverTooltip, frame, x, y)
	if ok and type(questID) == "number" and not issecret(questID) and questID > 0 then
		return questID
	end
end

-- The quest whose area is under (x, y) (0-1 on the frame's map) in the tooltip, as the
-- game's map does, its title in the color of its difficulty; false when there is none.
local shownQuest -- the quest whose tooltip is up (built once while the cursor stays on it)

function QuestAreas:Tooltip(frame, owner, x, y)
	if not frame then return false end
	-- (the areas in focus first: drawn over the others)
	local questID = QuestUnder(focusOf[frame], x, y) or (ns.db.questAreas and QuestUnder(frame, x, y))
	local index = questID and C_QuestLog.GetLogIndexForQuestID(questID)
	if not index then
		shownQuest = nil
		return false
	end
	if questID == shownQuest and GameTooltip:IsOwned(owner) then return true end
	shownQuest = questID
	local title = C_QuestLog.GetTitleForQuestID(questID)
	if type(title) ~= "string" or issecret(title) then return false end
	local info = C_QuestLog.GetInfo(index)
	local level = info and (info.difficultyLevel or info.level)
	GameTooltip_SetDefaultAnchor(GameTooltip, owner) -- (the tooltip position option, Hub/Tooltips.lua)
	if type(level) == "number" and level > 0 then
		local color = GetQuestDifficultyColor(level)
		GameTooltip:SetText(("[%d] %s"):format(level, title), color.r, color.g, color.b)
	else
		GameTooltip:SetText(title)
	end
	for i = 1, GetNumQuestLeaderBoards(index) or 0 do
		local text, _, finished = GetQuestLogLeaderBoard(i, index)
		if text and not finished then
			GameTooltip:AddLine(QUEST_DASH .. text, 1, 1, 1, true)
		end
	end
	GameTooltip:Show()
	return true
end

-- What the areas depend on: the quests to draw and, for each, how many of its objectives are
-- done (an area changes when an objective is done, not with each count). QUEST_LOG_UPDATE comes
-- with every loot, interaction and count: a redraw then wiped areas that were right and, at those
-- moments, drew them back empty (only the selected quest's stayed, until the world map was
-- opened and closed). Now the areas are drawn again only when this changes.
local signature
local function Signature()
	local parts = {}
	for _, questID in ipairs(QuestsToDraw()) do
		local done = 0
		local ok, objectives = pcall(C_QuestLog.GetQuestObjectives, questID)
		if ok and type(objectives) == "table" then
			for _, objective in ipairs(objectives) do
				if objective.finished == true then done = done + 1 end
			end
		end
		parts[#parts + 1] = questID .. ":" .. done
	end
	return table.concat(parts, ",")
end

-- after a burst of quest events: drawn again only when the quests or their done objectives changed
local function AfterLogBurst()
	local now = Signature()
	if now == signature then return end
	signature = now
	ns:Fire("QuestAreasChanged")
end

-- The quests may have changed: looked at once for a burst of events.
local function Changed()
	shownQuest = nil -- (its objectives may have changed)
	listDirty = true
	ns:Defer("questAreas", AfterLogBurst, 0.3)
end
for _, event in ipairs({"QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED"}) do
	ns:RegisterEvent(event, Changed)
end
-- The areas' data arrived: drawn again when we had pointed it at our map just before (its answer
-- to SetMapForQuestPOIs), else only if the quests changed (it also comes with the quest events).
ns:RegisterEvent("QUEST_POI_UPDATE", function()
	if pointedMap and GetTime() - pointedAt < 5 then
		ns:Defer("questAreas", Redraw, 0.3)
	else
		Changed()
	end
end)
-- the quests in focus changed: drawn again at once (the same key: a pending draw is this one)
local function FocusChanged()
	shownQuest = nil
	ns:Defer("questAreas", function() ns:Fire("QuestAreasChanged") end, 0)
end
ns:RegisterEvent("SUPER_TRACKING_CHANGED", FocusChanged)
ns:On("QuestPointedChanged", FocusChanged)
-- the game's map closed: the minimap's areas are drawn again for your zone (see above)
ns:On("Login", function()
	if WorldMapFrame then
		WorldMapFrame:HookScript("OnHide", function()
			pointedMap = nil -- (the minimap's zone is pointed at again at once, not after 2 s)
			ns:Defer("questAreas", function() ns:Fire("QuestAreasChanged") end, 0.3)
		end)
	end
end)

-- /foui map areas: the state of the quest areas, to see why they are missing (english, a
-- diagnostic: kept short). With "refresh": what the world map does when it opens (the data
-- pointed at the drawn map, the quest data rebuilt), then drawn.
local function MapLabel(id)
	if type(id) ~= "number" then return tostring(id) end
	local info = C_Map.GetMapInfo(id)
	return ("%d %s (type %s)"):format(id, info and info.name or "?", info and tostring(info.mapType) or "?")
end

function QuestAreas:Report(rest)
	if rest == "refresh" then
		pointedMap, repoints, retries, signature = nil, 0, 0, nil
		local mapID
		for _, frame in ipairs(frames) do
			if not isFocus[frame] and type(drawnMap[frame]) == "number" then mapID = drawnMap[frame] end
		end
		if mapID and C_QuestLog.SetMapForQuestPOIs then C_QuestLog.SetMapForQuestPOIs(mapID) end
		if type(QuestMapUpdateAllQuests) == "function" then QuestMapUpdateAllQuests() end
		if type(QuestPOIUpdateIcons) == "function" then QuestPOIUpdateIcons() end
		listDirty = true
		Redraw()
		ns:Print("quest areas: data pointed at " .. MapLabel(mapID) .. ", rebuilt and drawn")
		return
	end
	local held = C_QuestLog.GetMapForQuestPOIs and C_QuestLog.GetMapForQuestPOIs()
	ns:Print(("quest areas: option %s, world map %s"):format(tostring(ns.db.questAreas),
		WorldMapFrame and WorldMapFrame:IsShown() and "open" or "closed"))
	ns:Print("  where you are: " .. MapLabel(C_Map.GetBestMapForUnit("player")))
	ns:Print("  data held for: " .. (C_QuestLog.GetMapForQuestPOIs and MapLabel(held) or "(no GetMapForQuestPOIs)")
		.. "  ·  we pointed: " .. MapLabel(pointedMap)
		.. (pointedMap and (" %.0fs ago, repoints %d"):format(GetTime() - pointedAt, repoints) or "")
		.. ", retries " .. retries)
	ns:Print("  selected quest: " .. tostring((ns.SuperTrackedQuest())))
	listDirty = true
	local quests = QuestsToDraw()
	for i, frame in ipairs(frames) do
		if not isFocus[frame] then
			local mapID = drawnMap[frame]
			local onMap = {}
			if type(mapID) == "number" and C_QuestLog.GetQuestsOnMap then
				local ok, list = pcall(C_QuestLog.GetQuestsOnMap, mapID)
				if ok and type(list) == "table" then
					for _, quest in ipairs(list) do onMap[quest.questID] = true end
				end
			end
			local ids = {}
			for _, questID in ipairs(quests) do
				ids[#ids + 1] = questID .. (onMap[questID] and "+" or "-")
			end
			local stats = lastDraw[frame]
			ns:Print(("  frame %d: %s, drawn for %s, %d px; quests to draw (+ on that map): %s"):format(i,
				frame:IsVisible() and "shown" or "hidden", MapLabel(mapID), SizeOnScreen(frame),
				#ids > 0 and table.concat(ids, " ") or "none"))
			if stats then
				ns:Print(("    last drawing %.0fs ago: %d drawn, %d refused%s"):format(GetTime() - stats.at,
					stats.drawn, stats.failed, stats.error and (" (" .. stats.error .. ")") or ""))
			end
		end
	end
end
