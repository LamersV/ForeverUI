--[[
	ForeverMap: quest areas (the shaded zones where a quest's objectives are), on our own
	map (OwnMap.lua) and our own minimap (OwnMinimap.lua).

	Drawn by the game's own kind of frame for this (QuestPOIFrame, as on the game's map),
	so the shapes are the game's: one frame covers a whole map and draws, for that map, the
	areas of the quests of the log that are not complete yet. Shown by the option
	"questAreas". The game's map shows only the tracked quest's area; ours shows them all.
--]]

local _, ns = ...

local QuestAreas = {}
ns.QuestAreas = QuestAreas

local GAME_FILL = "Interface\\WorldMap\\UI-QuestBlob-Inside"
local GAME_BORDER = "Interface\\WorldMap\\UI-QuestBlob-Outside"
local MEDIA = "Interface\\AddOns\\ForeverMap\\Media\\QuestAreas\\"
local issecret = ns.issecret

-- The colors to choose from (option "questAreaColor"): the game's blue, or the game's art
-- recolored by tools\game\quest_area_colors.py (the frame takes textures, not a color).
QuestAreas.COLORS = {
	{"game", 0.16, 0.45, 1},
	{"red", 0.92, 0.18, 0.14},
	{"orange", 1, 0.53, 0.08},
	{"yellow", 1, 0.84, 0.14},
	{"green", 0.22, 0.8, 0.22},
	{"purple", 0.69, 0.27, 0.92},
	{"white", 0.96, 0.96, 0.96},
}

local frames = {}

local function Style(frame)
	local color = ns.db.questAreaColor
	if color and color ~= "game" then
		frame:SetFillTexture(MEDIA .. color .. "_inside")
		frame:SetBorderTexture(MEDIA .. color .. "_outside")
	else
		frame:SetFillTexture(GAME_FILL)
		frame:SetBorderTexture(GAME_BORDER)
	end
	local strength = ns.db.questAreaAlpha or 0.45
	frame:SetFillAlpha(math.floor(255 * strength + 0.5))
	frame:SetBorderAlpha(math.floor(255 * math.min(1, strength * 1.7) + 0.5))
end

-- A frame drawing quest areas, or nil when this client has none.
function QuestAreas:Create(parent)
	local ok, frame = pcall(CreateFrame, "QuestPOIFrame", nil, parent)
	if not (ok and frame and frame.DrawBlob) then return end
	Style(frame)
	frame:SetBorderScalar(1.0)
	frame:EnableMouse(false) -- clicks and the wheel go to the map under it
	frames[#frames + 1] = frame
	return frame
end

-- The color or strength option changed: every frame takes it, and draws again.
function QuestAreas:Restyle()
	for _, frame in ipairs(frames) do
		Style(frame)
	end
	ns:Fire("QuestAreasChanged")
end

-- Quests of the log whose areas are drawn: not complete (a complete one is turned in at a pin).
local list = {}
local function QuestsToDraw()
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

-- Draws on a frame the areas the quests have on a map.
function QuestAreas:Draw(frame, mapID)
	if not frame then return end
	frame:DrawNone()
	if not (mapID and ns.db.questAreas) then return end
	frame:SetMapID(mapID)
	for _, questID in ipairs(QuestsToDraw()) do
		pcall(frame.DrawBlob, frame, questID, true)
	end
end

-- The quest whose area is under (x, y) (0-1 on the frame's map) in the tooltip, as the
-- game's map does; false when there is none.
function QuestAreas:Tooltip(frame, owner, x, y)
	if not (frame and ns.db.questAreas and frame.UpdateMouseOverTooltip) then return false end
	local ok, questID = pcall(frame.UpdateMouseOverTooltip, frame, x, y)
	local index = ok and questID and C_QuestLog.GetLogIndexForQuestID(questID)
	if not index then return false end
	local title = C_QuestLog.GetTitleForQuestID(questID)
	if type(title) ~= "string" or issecret(title) then return false end
	GameTooltip:SetOwner(owner, "ANCHOR_CURSOR_RIGHT", 12, 0)
	GameTooltip:SetText(title)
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
	ns:Defer("questAreas", function() ns:Fire("QuestAreasChanged") end, 0.3)
end
for _, event in ipairs({"QUEST_LOG_UPDATE", "QUEST_POI_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED"}) do
	ns:RegisterEvent(event, Changed)
end
