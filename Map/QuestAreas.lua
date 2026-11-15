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
local pointedMap, pointedAt = nil, 0
local function PointQuestDataAt(mapID)
	if not (C_QuestLog.SetMapForQuestPOIs and WorldMapFrame) then return end
	if WorldMapFrame:IsShown() and mapID ~= ns.ShownMapID() then return end
	local current = C_QuestLog.GetMapForQuestPOIs and C_QuestLog.GetMapForQuestPOIs()
	if current == mapID then return end
	if pointedMap == mapID and GetTime() - pointedAt < 2 then return end
	pointedMap, pointedAt = mapID, GetTime()
	C_QuestLog.SetMapForQuestPOIs(mapID)
end

-- Draws on a frame the areas the quests have on a map.
function QuestAreas:Draw(frame, mapID)
	if not frame then return end
	frame:DrawNone()
	local focus = focusOf[frame]
	if focus then focus:DrawNone() end
	if not mapID then return end
	local inFocus = focus and FocusQuests()
	if not (ns.db.questAreas or (inFocus and inFocus[1])) then return end
	PointQuestDataAt(mapID)
	if ns.db.questAreas then
		frame:SetMapID(mapID)
		for _, questID in ipairs(QuestsToDraw()) do
			-- (the ones in focus only on the focus frame: drawn twice, they would darken twice)
			if not (inFocus and (questID == inFocus[1] or questID == inFocus[2])) then
				pcall(frame.DrawBlob, frame, questID, true)
			end
		end
	end
	if inFocus and inFocus[1] then
		focus:SetFrameLevel(frame:GetFrameLevel() + 1)
		focus:SetMapID(mapID)
		for _, questID in ipairs(inFocus) do
			pcall(focus.DrawBlob, focus, questID, true)
		end
	end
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

-- The quests or their areas changed: "QuestAreasChanged", once for a burst of events.
local function Changed()
	shownQuest = nil -- (its objectives may have changed)
	listDirty = true
	ns:Defer("questAreas", function() ns:Fire("QuestAreasChanged") end, 0.3)
end
for _, event in ipairs({"QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED"}) do
	ns:RegisterEvent(event, Changed)
end
-- (the areas' data arrived: drawn again, the list of quests is the same)
ns:RegisterEvent("QUEST_POI_UPDATE", function()
	ns:Defer("questAreas", function() ns:Fire("QuestAreasChanged") end, 0.3)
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
