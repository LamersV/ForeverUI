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
	off too (as the game's map shows the selected quest's area). So are, by the option
	"questAreaInside", the quests whose area you stand in (the game tells: IsInsideQuestBlob),
	with a sound on the way in by "questAreaInsideSound".

	Also read here, as the quests on a map are: the selected quest's next step on a map when its
	objective is on another one (QuestAreas.WaypointOn: our map's and minimap's pin of the way).

	Only in the game's blue: the frame takes no color, and it draws well only with the
	game's quest area textures. Tried and dropped: recolored copies of them (TGA or BLP,
	an addon's texture comes out as the missing-texture green) and other textures of the
	game (archaeology, bonus objective, button fills: dark shapes with no soft edge).

	The game's data. The game keeps the areas' data for one map at a time and points it at its
	own map at each quest event: the world map's while it is open, else the map you are in
	(QuestLogMixin:SyncQuestSystemWithCurrentMap, on every QUEST_LOG_UPDATE and QUEST_POI_UPDATE,
	map open or not). A QuestPOIFrame draws LIVE from that data (/foui map areas test, 17/11: the
	data pointed at another map, the minimap's areas went at once; the selected quest's stays, the
	game keeps its data apart). So:
	  * while the world map is closed the data is kept on our minimap's zone (QuestAreas:SetHome):
	    pointed there at once, and again right after each of the game's own pointings (a post-hook
	    on its sync: the game's rebuild that follows is then for our zone too). Never a tug of war:
	    when the game takes it back at once again and again, it is left to the game for a while;
	  * while the world map is open the data is the game's (its map shows that map): the minimap's
	    areas are out of sight meanwhile and come back when it closes. It cannot be kept on another
	    map then: every QUEST_POI_UPDATE (our pointing's echo too) makes the game point it at its map
	    again (QuestMapFrame_UpdateAll -> UpdatePOIs -> SyncQuestSystemWithCurrentMap), a tug of war
	    (19/11: tried for the map ours browses to, the guard left it to the game at once);
	  * the quests ON a map (the badges, pins, the arrow) are read by QuestAreas.QuestsOn: from the
	    data when it is held for that map, else from a snapshot (pointed there, read, pointed back
	    in the same call: no event and no drawing comes in between, so the game never sees it);
	  * a frame is given its quests (DrawBlob) only from data held for its map, and not given them
	    again while the data misses a quest it had (the game rebuilding after a kill or a loot):
	    what it was given shows again by itself when the data is whole.
	(Before, 16/11: the data was pointed at our map, drawn, and pointed back in the same call:
	with a live frame the areas went as soon as it was pointed back.)

	Drawn again: when the quests or their done objectives change (QUEST_LOG_UPDATE comes with
	every loot: only a real change draws again), when the quests in focus change, when the
	frame's map or size changes (its owner asks), after each of the game's pointings, and once more
	LATE seconds after a new map or a new quest (the game may get a quest's data from the server a
	moment later). A call that would draw what is drawn does nothing.
--]]

local _, F = ...
local ns = F.Map

local QuestAreas = {}
ns.QuestAreas = QuestAreas

local FILL = "Interface\\WorldMap\\UI-QuestBlob-Inside"
local BORDER = "Interface\\WorldMap\\UI-QuestBlob-Outside"
local issecret = ns.issecret

local LATE = 2 -- a second look after a new map or quest
local HOLDS, HOLD_EVERY = 3, 1 -- an empty answer over areas: kept, looked at again
local ECHO = 0.5 -- a QUEST_POI_UPDATE this soon after our pointing is its echo
local POI_REDRAWS, POI_WINDOW = 3, 30 -- drawings for other QUEST_POI_UPDATEs, at most, per window

local EMPTY = {}
local frames = {}
local focusOf = {} -- frame -> its focus frame
local isFocus = {} -- focus frame -> true
local frameNumber = {} -- frame -> its number in /foui map areas

-- What happened lately (the game's pointing of its data, our drawings, the minimap's own changes),
-- for /foui map areas log: a ring of LOG_SIZE lines, written only on events (never per frame).
local LOG_SIZE = 80
local log, logNext = {}, 1
function QuestAreas.Log(text)
	log[logNext] = ("%.1f  %s"):format(GetTime(), text)
	logNext = logNext % LOG_SIZE + 1
end
local Log = QuestAreas.Log
local frozen = false -- (/foui map areas test: no drawing while it runs)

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
	frameNumber[frame] = #frames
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

local function Redraw() ns:Fire("QuestAreasChanged") end

-- The strength option changed: every frame takes it, and draws again.
function QuestAreas:Restyle()
	for _, frame in ipairs(frames) do
		Style(frame)
	end
	Redraw()
end

-- The quests whose area the character stands in (the game tells: C_Minimap.IsInsideQuestBlob and
-- PLAYER_INSIDE_QUEST_BLOB_STATE_CHANGED), questID -> true. By the option "questAreaInside" they are
-- in focus too: drawn stronger on the map and the minimap while you are inside.
local inside = {}

-- The quests in focus: the selected one, the one pointed at in the quest log, the ones you stand
-- in (reused list, and the same as a set).
local focused, focusedSet = {}, {}
local function Focus(questID)
	if questID and not focusedSet[questID] then
		focusedSet[questID] = true
		focused[#focused + 1] = questID
	end
end

local function FocusQuests()
	wipe(focused)
	wipe(focusedSet)
	Focus(ns.SuperTrackedQuest())
	Focus(ns.QuestLog and ns.QuestLog:PointedQuest())
	if ns.db.questAreaInside then
		for questID in pairs(inside) do Focus(questID) end
	end
	return focused
end

-- Quests of the log whose areas are drawn: not complete (a complete one is turned in at a pin).
-- Read again only when the log changes: the zoom draws again every frame while it glides.
-- (listVersion: how many times it was read, for the drawing's key: QuestsKey)
local list, listDirty, listVersion = {}, true, 0
local function QuestsToDraw()
	if not listDirty then return list end
	listDirty = false
	listVersion = listVersion + 1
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


--[[ The game's data, kept on our minimap's zone (see above) ]]--

-- The map the game points its data at by itself (QuestLogMixin:GetCurrentMapID).
local function GameMap()
	if WorldMapFrame and WorldMapFrame:IsShown() then
		return WorldMapFrame:GetMapID()
	end
	return C_Map.GetBestMapForUnit("player")
end

-- The map the data is held for, or nil when this client does not tell.
local function HeldMap()
	if not C_QuestLog.GetMapForQuestPOIs then return end
	local ok, mapID = pcall(C_QuestLog.GetMapForQuestPOIs)
	if ok and type(mapID) == "number" and not issecret(mapID) then return mapID end
end

QuestAreas.HeldMap = HeldMap -- (OwnMap's quest badges: the data's positions are for that map)

local function Rebuild()
	if type(QuestMapUpdateAllQuests) == "function" then QuestMapUpdateAllQuests() end
end

local function WorldMapOpen()
	return WorldMapFrame ~= nil and WorldMapFrame:IsShown()
end

local stamp, rebuilt = 0, -1 -- quest events seen; the one the data was last rebuilt after
local home -- the map our minimap draws (QuestAreas:SetHome): the data is kept on it, map closed
local pointedAt = -math.huge -- our last pointing (a QUEST_POI_UPDATE right after it is its echo)
local burstAt, burst, restUntil = 0, 0, 0
local pointings, rests = 0, 0 -- (for /foui map areas)
local countingSince = GetTime() -- (the pointings per minute: how hard the game pulls its data back)

-- Points the game's data at home while the world map is closed. If the game takes it back at once,
-- again and again (more than BURST times in a second: each pointing answered by its own), it is
-- left to the game for REST seconds: never a tug of war every frame. True when held on home now.
-- afterSync: called right after the game's own pointing (the post-hook below), whose callers all
-- rebuild the data next (QuestLogMixin:Refresh and :UpdatePOIs, QuestMapUpdateAllQuests right after
-- the sync): then for our zone, so no rebuild of ours before it (twice per quest event, else).
local BURST, REST = 4, 15
local function KeepHome(afterSync)
	if not (home and C_QuestLog.SetMapForQuestPOIs) or WorldMapOpen() then return false end
	if HeldMap() == home then return true end
	local now = GetTime()
	if now < restUntil then return false end
	if now - burstAt > 1 then burstAt, burst = now, 0 end
	burst = burst + 1
	if burst > BURST then
		restUntil, rests = now + REST, rests + 1
		Log(("the game takes its data back at once: left to it for %d s"):format(REST))
		return false
	end
	pointedAt, pointings = now, pointings + 1
	C_QuestLog.SetMapForQuestPOIs(home)
	if not afterSync then Rebuild() end
	rebuilt = stamp
	Log("data pointed at our zone " .. home)
	return not C_QuestLog.GetMapForQuestPOIs or HeldMap() == home
end

-- The map our minimap draws (nil: none, the game's minimap shows): the data is kept on it.
function QuestAreas:SetHome(mapID)
	if mapID == home then return end
	home = mapID
	Log("our zone: " .. tostring(mapID))
	if mapID then KeepHome() end
end

-- True when the data held is for mapID (pointed at it first when it is home), rebuilt when a quest
-- event came since (what the game's map does when it opens).
local function DataFor(mapID)
	if not C_QuestLog.SetMapForQuestPOIs then return true end
	local held = HeldMap()
	if held == nil and not C_QuestLog.GetMapForQuestPOIs then held = GameMap() end
	if held ~= mapID then
		return mapID == home and KeepHome()
	end
	if rebuilt ~= stamp then
		rebuilt = stamp
		Rebuild()
	end
	return true
end

-- The quests on mapID (C_QuestLog.GetQuestsOnMap's list), the one way every part reads them (our
-- map's badges, the minimap's pins, the selected quest's spot, the arrow, the turn-ins the game
-- marks). The game answers only for the map its data is held for: asked for another, it gives the
-- held map's quests at that map's own positions (18/11: a zone's badges out in the sea). So for
-- another map the data is pointed there, rebuilt, read and pointed back, rebuilt, in this one call
-- (no event nor drawing comes in between: the game, and the areas drawn live from the data, never
-- see it; the QUEST_POI_UPDATE the pointings bring is their echo, let go). Kept per map until the
-- next quest event; an empty answer (the server may still be sending a map's data) read again
-- after LATE seconds, at most SNAPSHOT_TRIES times.
local SNAPSHOT_TRIES = 3
local snapshots, snapshotStamp = {}, -1 -- mapID -> {list, at, tries}; the quest event they were read after
local snapshotCount = 0 -- (for /foui map areas)

local function SnapshotMaps()
	local count = 0
	for _ in pairs(snapshots) do count = count + 1 end
	return count
end

-- The next step the game gives for a quest on a map (GetNextWaypointForMap: where to go on that map
-- for an objective on another one, the way out, a flight master, a boat), or nil.
local function ReadWaypoint(questID, mapID)
	if not (questID and C_QuestLog.GetNextWaypointForMap) then return end
	local ok, x, y = pcall(C_QuestLog.GetNextWaypointForMap, questID, mapID)
	if ok and type(x) == "number" and type(y) == "number" and not issecret(x) and not issecret(y) then
		return x, y
	end
end

local function FreshSnapshots()
	if snapshotStamp ~= stamp then
		wipe(snapshots)
		snapshotStamp = stamp
	end
end

-- The data pointed at mapID, read (its quests, and the selected quest's next step there, which the
-- game may work out from the same data), pointed back: one call, nothing drawn in between.
local function TakeSnapshot(mapID, held, entry, now)
	local selected = ns.SuperTrackedQuest()
	pointedAt = now
	C_QuestLog.SetMapForQuestPOIs(mapID)
	Rebuild()
	local ok, found = pcall(C_QuestLog.GetQuestsOnMap, mapID)
	local wx, wy = ReadWaypoint(selected, mapID)
	C_QuestLog.SetMapForQuestPOIs(held)
	Rebuild()
	snapshotCount = snapshotCount + 1
	entry = {ok and type(found) == "table" and found or {}, now, (entry and entry[3] or 0) + 1,
		quest = selected or false, wx = wx, wy = wy}
	snapshots[mapID] = entry
	return entry
end

function QuestAreas.QuestsOn(mapID)
	if type(mapID) ~= "number" then return end
	local held = HeldMap()
	if held == nil or held == mapID or not C_QuestLog.SetMapForQuestPOIs then
		local ok, list = pcall(C_QuestLog.GetQuestsOnMap, mapID)
		if ok and type(list) == "table" then return list end
		return
	end
	FreshSnapshots()
	local now = GetTime()
	local entry = snapshots[mapID]
	if entry and (#entry[1] > 0 or entry[3] >= SNAPSHOT_TRIES or now - entry[2] < LATE) then
		return entry[1]
	end
	return TakeSnapshot(mapID, held, entry, now)[1]
end

-- The selected quest's next step on mapID (x, y on that map), or nil: what the game's map shows as
-- a pin when the quest's objective is on another map (QuestDataProviderMixin:RefreshAllData). Read
-- as QuestsOn reads (a snapshot for a map the data is not held for, taken again for another quest).
function QuestAreas.WaypointOn(questID, mapID)
	if type(questID) ~= "number" or type(mapID) ~= "number" or not C_QuestLog.GetNextWaypointForMap then return end
	local held = HeldMap()
	if held == nil or held == mapID or not C_QuestLog.SetMapForQuestPOIs then
		return ReadWaypoint(questID, mapID)
	end
	FreshSnapshots()
	local entry = snapshots[mapID]
	if not entry or entry.quest ~= questID then
		if questID ~= ns.SuperTrackedQuest() then return ReadWaypoint(questID, mapID) end
		entry = TakeSnapshot(mapID, held, entry, GetTime())
	end
	if entry.wx then return entry.wx, entry.wy end
end


--[[ Drawing ]]--

-- What each frame shows: the map it was drawn for, a key of what it drew (map, size on screen,
-- quests: the same key, nothing to do), the quests it was given that the data had on
-- the map, and how many passing answers in a row were held over.
local drawnMap, drawnKey, good, holds = {}, {}, {}, {}
local drawnQuests = {} -- frame -> the key of what it drew without its size (a drawing logged when it changes)
local lastDraw = setmetatable({}, {__mode = "k"}) -- the last drawing of each frame, for /foui map areas

-- The frame's stats for a new look (its table reused: a zoom gliding on our map draws at each frame).
local function NewStats(frame, mapID)
	local stats = lastDraw[frame]
	if stats then wipe(stats) else stats = {} end
	stats.at, stats.map, stats.drawn, stats.failed = GetTime(), mapID, 0, 0
	lastDraw[frame] = stats
	return stats
end

-- The quests of a list the data has on the map (all of them when it does not tell) into keyParts.
local keyParts = {}
local function KeyQuests(list, onMap)
	for _, questID in ipairs(list) do
		if not onMap or onMap[questID] then keyParts[#keyParts + 1] = questID end
	end
	keyParts[#keyParts + 1] = "|"
end

local function SizeOnScreen(frame)
	return (frame:GetWidth() or 0) * frame:GetEffectiveScale()
end

local function Clear(frame, mapID)
	frame:DrawNone()
	local focus = focusOf[frame]
	if focus then focus:DrawNone() end
	drawnMap[frame], drawnKey[frame], good[frame] = mapID, nil, nil
end

-- The quests the data now held has on mapID (a reused set), or nil when the client does not tell.
-- Read once per map until the next quest event (stamp): a zoom gliding on our map draws at each
-- frame, the same quests. (onMapFill: how many times the set was read, for the key: QuestsKey)
local onMapIDs = {}
local onMapFor, onMapStamp, onMapFill = nil, -1, 0

-- The second look (LATE seconds after a new map or quest) reads the data again: the server may have
-- sent the map's quests since, without a quest event.
local function LateLook()
	onMapFor = nil
	Redraw()
end
local function OnMap(mapID)
	if not C_QuestLog.GetQuestsOnMap then return end
	if onMapFor == mapID and onMapStamp == stamp then return onMapIDs end
	local ok, found = pcall(C_QuestLog.GetQuestsOnMap, mapID)
	if not ok or type(found) ~= "table" then return end
	wipe(onMapIDs)
	for _, quest in ipairs(found) do
		local id = quest.questID
		if type(id) == "number" and not issecret(id) then onMapIDs[id] = true end
	end
	onMapFor, onMapStamp, onMapFill = mapID, stamp, onMapFill + 1
	return onMapIDs
end

-- The quests part of a drawing's key (the map, the quests to draw and those in focus, as the data has
-- them on the map), made again only when one of those changed: while a zoom glides, only the size
-- changes from one frame to the next.
local keyOf = {focus = {}}
local function QuestsKey(mapID, quests, inFocus, onMap)
	local fill = onMap and onMapFill or -1
	local same = keyOf.map == mapID and keyOf.fill == fill and keyOf.quests == quests
		and keyOf.version == listVersion and #keyOf.focus == #inFocus
	for i = 1, same and #inFocus or 0 do
		if keyOf.focus[i] ~= inFocus[i] then
			same = false
			break
		end
	end
	if same then return keyOf.key end
	wipe(keyParts)
	keyParts[1] = mapID
	KeyQuests(quests, onMap)
	KeyQuests(inFocus, onMap)
	keyOf.key = table.concat(keyParts, ",")
	keyOf.map, keyOf.fill, keyOf.quests, keyOf.version = mapID, fill, quests, listVersion
	wipe(keyOf.focus)
	for i = 1, #inFocus do keyOf.focus[i] = inFocus[i] end
	return keyOf.key
end

-- The quests a frame was given (good), two sets per frame used in turn: a zoom draws at each frame.
local spareGiven = {}

local function DrawQuests(target, mapID, quests, skip, stats)
	target:SetMapID(mapID)
	for _, questID in ipairs(quests) do
		if not skip[questID] then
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

-- Draws on a frame the areas the quests have on a map. Its owner calls it when the map or the size
-- changed and at each QuestAreasChanged; the game's own pointing of its data asks for it too (after
-- each of its quest events, QuestMapFrame's sync below). A call that would draw what is drawn does
-- nothing. The frame draws live from the data held (/foui map areas test, 17/11): while the data is
-- for another map its areas are out of sight, and back by themselves when it returns; what it was
-- given (DrawBlob) is kept meanwhile, never given again from data that does not hold it.
function QuestAreas:Draw(frame, mapID)
	if not frame or frozen then return end
	local size = SizeOnScreen(frame)
	-- out of sight or with no size yet: nothing to see, and what it would draw is for no size
	-- (its owner draws it again when it shows)
	if not frame:IsVisible() or size < 1 then
		if drawnMap[frame] then Clear(frame, nil) end
		return
	end
	local focus = focusOf[frame]
	local inFocus = focus and FocusQuests() or EMPTY
	local quests = ns.db.questAreas and QuestsToDraw() or EMPTY
	if not mapID or (#quests == 0 and #inFocus == 0) then
		if drawnKey[frame] ~= false then
			Clear(frame, mapID)
			drawnKey[frame] = false
		end
		return
	end
	if not DataFor(mapID) then
		-- the data is for another map (the world map open on it, or the game keeping it): what the
		-- frame was given stays, and shows again when the data comes back (drawn again then). Only
		-- for the map it was given for: the frame draws live from the data held, so a frame now on
		-- another map (ours from the zone up to its continent, the data still the zone's) would draw
		-- the zone's areas at the zone's own positions over the whole continent, out in the sea
		-- (18/11). Cleared then.
		if drawnMap[frame] ~= mapID then
			Clear(frame, mapID)
			drawnKey[frame], drawnQuests[frame] = nil, nil
		end
		NewStats(frame, mapID).away = true
		return
	end
	local onMap = OnMap(mapID)
	local questsKey = QuestsKey(mapID, quests, inFocus, onMap)
	local key = questsKey .. "@" .. math.floor(size + 0.5)
	if key == drawnKey[frame] then return end -- (drawn as it is)
	local stats = NewStats(frame, mapID)

	-- a quest given on this map before, still to draw, that the data no longer holds: most likely
	-- the game rebuilding its data (after a kill, a loot); kept, looked at again (HOLDS times, then
	-- taken: its area left this map)
	local newMap = drawnMap[frame] ~= mapID
	local before = good[frame]
	if onMap and before and not newMap and (holds[frame] or 0) < HOLDS then
		for _, questID in ipairs(quests) do
			if before[questID] and not onMap[questID] then
				stats.held = true
				break
			end
		end
	end
	if stats.held then
		holds[frame] = (holds[frame] or 0) + 1
		Log(("draw f%d map %s: a quest drawn before is not in the data now, kept (%d)"):format(
			frameNumber[frame] or 0, tostring(mapID), holds[frame]))
		onMapFor = nil -- (the next look reads the data again: it may be whole by then, OnMap)
		ns:Defer("questAreasHold", Redraw, HOLD_EVERY)
		return
	end
	holds[frame] = 0
	Clear(frame, mapID)
	-- (the ones in focus only on the focus frame: drawn twice, they would darken twice)
	DrawQuests(frame, mapID, quests, inFocus == EMPTY and EMPTY or focusedSet, stats)
	if inFocus[1] then
		-- (at its parent's level: a child draws over its parent anyway, and one more would put it at
		-- the minimap rim's level, over its inner edge)
		focus:SetFrameLevel(frame:GetFrameLevel())
		DrawQuests(focus, mapID, inFocus, EMPTY, stats)
	end
	local given, count = spareGiven[frame] or {}, 0
	wipe(given)
	for _, questID in ipairs(quests) do
		if not onMap or onMap[questID] then
			given[questID] = true
			count = count + 1
		end
	end
	spareGiven[frame] = before -- (the set it had, free now: the next drawing's)
	good[frame], drawnKey[frame] = given, key
	stats.onMap = onMap and count or nil
	-- (logged when the map or the quests change: not for a new size only, at each frame of a zoom)
	if questsKey ~= drawnQuests[frame] then
		drawnQuests[frame] = questsKey
		Log(("draw f%d map %s %dpx: %d given, %s of them in the data"):format(frameNumber[frame] or 0,
			tostring(mapID), size, stats.drawn, tostring(stats.onMap)))
	end
	if newMap then ns:Defer("questAreasLate", LateLook, LATE) end
end


--[[ Tooltip ]]--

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


--[[ When to draw again ]]--

-- What the areas depend on: the quests to draw and, for each, how many of its objectives are
-- done (an area changes when an objective is done, not with each count).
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

-- After a burst of quest events: drawn again only when the quests or their done objectives
-- changed, and once more a moment later (a new quest's data may come from the server then).
local function AfterQuestEvents()
	local now = Signature()
	if now == signature then return end
	signature = now
	Redraw()
	ns:Defer("questAreasLate", LateLook, LATE)
end

local function QuestEvent()
	stamp = stamp + 1
	shownQuest = nil -- (its objectives may have changed)
	listDirty = true
	ns:Defer("questAreasQuests", AfterQuestEvents, 0.3)
end
for _, event in ipairs({"QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "PLAYER_ENTERING_WORLD"}) do
	ns:RegisterEvent(event, QuestEvent)
end

-- The game's data changed by itself (the game pointed it at another map, or data came from the
-- server): drawn again, POI_REDRAWS times at most per POI_WINDOW seconds. The echo of our own
-- pointing says nothing new and is let go.
local poiRedraws, poiWindowAt = 0, -math.huge
ns:RegisterEvent("QUEST_POI_UPDATE", function()
	local now = GetTime()
	if now - pointedAt < ECHO then return end
	Log("QUEST_POI_UPDATE (the game's), data at " .. tostring(HeldMap()))
	QuestEvent()
	if now - poiWindowAt > POI_WINDOW then
		poiWindowAt, poiRedraws = now, 0
	end
	if poiRedraws < POI_REDRAWS then
		poiRedraws = poiRedraws + 1
		ns:Defer("questAreasPoi", Redraw, 0.3)
	end
end)

-- The quests in focus changed: drawn again at once.
local function FocusChanged()
	shownQuest = nil
	ns:Defer("questAreasFocus", Redraw, 0)
end
ns:RegisterEvent("SUPER_TRACKING_CHANGED", FocusChanged)
ns:On("QuestPointedChanged", FocusChanged)

-- Into or out of a quest's area: in focus while inside (by option), a sound on the way in (by
-- option, at most once every INSIDE_SOUND_EVERY seconds: walking along an edge goes in and out).
local INSIDE_SOUND_EVERY = 5
local insideSoundAt = -math.huge

local function SetInside(questID, isInside, quiet)
	if type(questID) ~= "number" or issecret(questID) or issecret(isInside) then return end
	isInside = isInside and true or nil
	if inside[questID] == isInside then return end
	inside[questID] = isInside
	if not ns.db.questAreaInside then return end
	if isInside and not quiet and ns.db.questAreaInsideSound and not C_QuestLog.IsComplete(questID) then
		local now = GetTime()
		if now - insideSoundAt >= INSIDE_SOUND_EVERY then
			insideSoundAt = now
			F.Theme.Play("notice")
		end
	end
	FocusChanged()
end

ns:RegisterEvent("PLAYER_INSIDE_QUEST_BLOB_STATE_CHANGED", function(_, questID, isInside)
	SetInside(questID, isInside)
end)

-- What the game says now, for the log's quests (after a login, a new quest): the event only tells
-- the changes.
local function ReadInside()
	if not (C_Minimap and C_Minimap.IsInsideQuestBlob) then return end
	local seen = {}
	for _, questID in ipairs(QuestsToDraw()) do
		seen[questID] = true
		local ok, isInside = pcall(C_Minimap.IsInsideQuestBlob, questID)
		if ok then SetInside(questID, isInside, true) end -- (no sound: you did not just walk in)
	end
	for questID in pairs(inside) do
		if not seen[questID] then inside[questID] = nil end -- (turned in, complete, abandoned)
	end
end

for _, event in ipairs({"PLAYER_ENTERING_WORLD", "QUEST_ACCEPTED", "QUEST_REMOVED"}) do
	ns:RegisterEvent(event, function() ns:Defer("questAreasInside", ReadInside, 1) end)
end

-- The option switched: the areas in focus again.
function QuestAreas:ApplyInside()
	ReadInside()
	FocusChanged()
end

-- The game pointing its data at its own map (QuestLogMixin:SyncQuestSystemWithCurrentMap, on its
-- quest events and when its map opens or closes). Right after it (a post-hook: the game's call is
-- left as it is), with the world map closed, the data goes back to our zone, before the game's
-- rebuild that follows (QuestMapUpdateAllQuests: then for our zone). The frames are looked at a
-- moment later, once rebuilt (a frame whose data did not change does nothing).
local loggedHeld
ns:On("Login", function()
	local questMap = _G.QuestMapFrame
	if not (questMap and type(questMap.SyncQuestSystemWithCurrentMap) == "function") then return end
	hooksecurefunc(questMap, "SyncQuestSystemWithCurrentMap", function()
		if frozen then return end
		local held = HeldMap()
		if held ~= loggedHeld then
			loggedHeld = held
			Log("the game points its data at " .. tostring(held))
		end
		if home and held ~= home then KeepHome(true) end
		ns:Defer("questAreasSync", Redraw, 0.2)
	end)
	-- the world map closed: its own sync may run while it still counts as open, so the data goes
	-- back to our zone once it is hidden (a moment later: after the game's own closing work)
	if WorldMapFrame then
		WorldMapFrame:HookScript("OnHide", function()
			ns:Defer("questAreasMapClosed", function()
				if home and KeepHome() then Redraw() end
			end, 0.1)
		end)
	end
end)


--[[ /foui map areas ]]--

-- The state of the quest areas, to see why they are missing (english, a diagnostic: kept
-- short). With "refresh": every frame drawn again from scratch.
local function MapLabel(id)
	if type(id) ~= "number" then return tostring(id) end
	local info = C_Map.GetMapInfo(id)
	return ("%d %s (type %s)"):format(id, info and info.name or "?", info and tostring(info.mapType) or "?")
end

-- The test that tells how the game's frame draws: the minimap's areas are drawn, then the game's
-- data is pointed at another map (the zone's parent) for TEST_SECONDS without drawing again. If
-- the areas stay, a frame keeps what it drew; if they go, it draws live from the data held.
local TEST_SECONDS = 4
local function Test()
	local mapID
	for _, frame in ipairs(frames) do
		if not isFocus[frame] and frame:IsVisible() and type(drawnMap[frame]) == "number" then mapID = drawnMap[frame] end
	end
	local info = mapID and C_Map.GetMapInfo(mapID)
	local other = info and info.parentMapID
	if not (other and other > 0 and C_QuestLog.SetMapForQuestPOIs) then
		ns:Print("quest areas test: no area frame shown with a map (open the minimap with areas first)")
		return
	end
	frozen = true
	pointedAt = GetTime() + TEST_SECONDS -- (its QUEST_POI_UPDATEs are ours)
	C_QuestLog.SetMapForQuestPOIs(other)
	Rebuild()
	Log(("TEST: data pointed at %d for %d s, nothing drawn meanwhile"):format(other, TEST_SECONDS))
	ns:Print(("quest areas test: the game's data now points at %s for %d s. Stand still and watch the "
		.. "minimap: do its quest areas STAY or GO?"):format(MapLabel(other), TEST_SECONDS))
	C_Timer.After(TEST_SECONDS, function()
		frozen = false
		local back = GameMap()
		if back then
			C_QuestLog.SetMapForQuestPOIs(back)
			Rebuild()
		end
		Log("TEST over, data back at " .. tostring(back))
		Redraw()
		ns:Print("quest areas test over: data back at " .. MapLabel(back) .. ", drawn again. Tell whether the areas stayed or went.")
	end)
end

function QuestAreas:Report(rest)
	if rest == "test" then
		Test()
		return
	elseif rest == "log" then
		ns:Print(("quest areas: the last %d events (seconds since the game started)"):format(LOG_SIZE))
		for i = 0, LOG_SIZE - 1 do
			local line = log[(logNext + i - 1) % LOG_SIZE + 1]
			if line then ns:Print("  " .. line) end
		end
		return
	end
	if rest == "refresh" then
		signature, listDirty, stamp = nil, true, stamp + 1
		restUntil, burst = 0, 0
		for _, frame in ipairs(frames) do
			drawnMap[frame], drawnKey[frame], drawnQuests[frame], holds[frame] = nil, nil, nil, 0
		end
		KeepHome()
		Redraw()
		ns:Print("quest areas: drawn again from scratch")
		return
	end
	ns:Print(("quest areas: option %s, world map %s"):format(tostring(ns.db.questAreas),
		WorldMapFrame and WorldMapFrame:IsShown() and "open" or "closed"))
	ns:Print("  where you are: " .. MapLabel(C_Map.GetBestMapForUnit("player")))
	ns:Print("  data held for: " .. (C_QuestLog.GetMapForQuestPOIs and MapLabel(HeldMap()) or "(not told)")
		.. "  ·  game's map: " .. MapLabel(GameMap()))
	ns:Print(("  quests read by snapshot: %d times (%d maps kept now)"):format(snapshotCount, SnapshotMaps()))
	local minutes = math.max(1 / 60, (GetTime() - countingSince) / 60)
	ns:Print(("  our zone %s; data pointed there %d times, %.1f a minute (last %s); left to the game %d times%s"):format(
		MapLabel(home), pointings, pointings / minutes,
		pointedAt > 0 and ("%.0fs ago"):format(GetTime() - pointedAt) or "never",
		rests, GetTime() < restUntil and " (now)" or ""))
	ns:Print("  selected quest: " .. tostring((ns.SuperTrackedQuest())))
	listDirty = true
	local quests = QuestsToDraw()
	for i, frame in ipairs(frames) do
		if not isFocus[frame] then
			local mapID = drawnMap[frame]
			local onMap = {}
			if type(mapID) == "number" and C_QuestLog.GetQuestsOnMap then
				-- (what the data held now has on it: nothing when held for another map)
				local ok, found = pcall(C_QuestLog.GetQuestsOnMap, mapID)
				if ok and type(found) == "table" then
					for _, quest in ipairs(found) do onMap[quest.questID] = true end
				end
			end
			local ids = {}
			for _, questID in ipairs(quests) do
				ids[#ids + 1] = questID .. (onMap[questID] and "+" or "-")
			end
			ns:Print(("  frame %d: %s, drawn for %s, %d px; quests to draw (+ on that map): %s"):format(i,
				frame:IsVisible() and "shown" or "hidden", MapLabel(mapID), SizeOnScreen(frame),
				#ids > 0 and table.concat(ids, " ") or "none"))
			local stats = lastDraw[frame]
			if stats then
				ns:Print(("    last look %.0fs ago: %d given, %d refused, %s in the data%s%s%s"):format(
					GetTime() - stats.at, stats.drawn, stats.failed, tostring(stats.onMap),
					stats.held and ", a quest missing from the data: kept" or "",
					stats.away and ", the data was for another map" or "",
					stats.error and (" (" .. stats.error .. ")") or ""))
			end
		end
	end
end
