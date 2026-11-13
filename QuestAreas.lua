--[[
	ForeverMap: quest areas (the shaded zones where a quest's objectives are), on our own
	map (OwnMap.lua) and our own minimap (OwnMinimap.lua).

	Drawn by the game's own kind of frame for this (QuestPOIFrame, as on the game's map),
	so the shapes are the game's: such a frame covers a whole map and draws, for that map,
	the areas of the quests given to it. Shown by the option "questAreas", for the quests of
	the log not complete yet (the game's map shows only the tracked quest's area).

	A frame draws all its areas with one texture and takes no color, and it loads only the
	game's own textures (an addon's, TGA or BLP, comes out as the missing-texture green). So
	the colors are textures the game has: its quest (blue), archaeology (rust) and bonus
	objective (green) areas, and plain button fills (red, yellow, white). One color for all
	("questAreaColor"), or by the quest's difficulty ("questAreaByLevel"): then there is a
	frame per difficulty, each drawing its quests. The game's own minimap (back indoors)
	takes the chosen color too.
--]]

local _, ns = ...

local QuestAreas = {}
ns.QuestAreas = QuestAreas

local issecret = ns.issecret

local QUEST_BORDER = "Interface\WorldMap\UI-QuestBlob-Outside"
local RUST_BORDER = "Interface\WorldMap\UI-ArchaeologyBlob-Outside"
local GREEN_BORDER = "Interface\WorldMap\UI-BonusObjectiveBlob-Outside"
local GOLD_BORDER = "Interface\Minimap\UI-BonusObjectiveBlob-Outside"

-- The colors to choose from: {key, r, g, b (of the option's square), fill, border}.
QuestAreas.COLORS = {
	{"game", 0.16, 0.45, 1, "Interface\WorldMap\UI-QuestBlob-Inside", QUEST_BORDER},
	{"red", 0.85, 0.15, 0.15, "Interface\Buttons\RedGrad64", RUST_BORDER},
	{"rust", 0.55, 0.15, 0.03, "Interface\WorldMap\UI-ArchaeologyBlob-Inside", RUST_BORDER},
	{"yellow", 1, 0.72, 0.05, "Interface\Buttons\YellowOrange64", GOLD_BORDER},
	{"green", 0.15, 0.7, 0.2, "Interface\WorldMap\UI-BonusObjectiveBlob-Inside", GREEN_BORDER},
	{"white", 0.92, 0.92, 0.92, "Interface\Buttons\WHITE8X8", GOLD_BORDER},
}
local ART = {}
for _, color in ipairs(QuestAreas.COLORS) do
	ART[color[1]] = color
end

-- Difficulties, as the game colors quest levels (one frame each when colored by level),
-- and the color each is drawn in.
local LEVELS = {red = "red", orange = "rust", yellow = "yellow", green = "green", gray = "white"}

local containers = {}

local function Strength()
	local strength = ns.db.questAreaAlpha or 0.45
	return math.floor(255 * strength + 0.5), math.floor(255 * math.min(1, strength * 1.7) + 0.5)
end

local function SetArt(blob, color)
	local art = ART[color] or ART.game
	blob:SetFillTexture(art[5])
	blob:SetBorderTexture(art[6])
	local fill, border = Strength()
	blob:SetFillAlpha(fill)
	blob:SetBorderAlpha(border)
end

local function Style(container)
	for key, blob in pairs(container.blobs) do
		SetArt(blob, key == "all" and ns.db.questAreaColor or LEVELS[key])
	end
end

-- The game's minimap (shown indoors and where ours is off) in the chosen color too; its
-- areas all have one color, so by difficulty it keeps the game's blue.
local function StyleGameMinimap()
	if not (Minimap and Minimap.SetQuestBlobInsideTexture) then return end
	local art = not ns.db.questAreaByLevel and ART[ns.db.questAreaColor] or ART.game
	local fill, border = Strength()
	pcall(Minimap.SetQuestBlobInsideTexture, Minimap, art[5])
	pcall(Minimap.SetQuestBlobOutsideTexture, Minimap, art[6])
	if Minimap.SetQuestBlobInsideAlpha then
		pcall(Minimap.SetQuestBlobInsideAlpha, Minimap, fill / 255)
		pcall(Minimap.SetQuestBlobOutsideAlpha, Minimap, border / 255)
	end
end
ns:On("Login", StyleGameMinimap)

-- A frame (with one drawing frame per color inside) covering a map, or nil when this
-- client cannot draw quest areas.
function QuestAreas:Create(parent)
	local ok, test = pcall(CreateFrame, "QuestPOIFrame", nil, parent)
	if not (ok and test and test.DrawBlob) then return end
	local container = CreateFrame("Frame", nil, parent)
	container:EnableMouse(false) -- clicks and the wheel go to the map under it
	container.blobs = {}
	local function Blob(key, blob)
		blob = blob or CreateFrame("QuestPOIFrame", nil, container)
		blob:SetParent(container)
		blob:SetAllPoints(container)
		blob:SetBorderScalar(1.0)
		blob:EnableMouse(false)
		container.blobs[key] = blob
	end
	Blob("all", test)
	for key in pairs(LEVELS) do Blob(key) end
	Style(container)
	containers[#containers + 1] = container
	return container
end

-- The color options changed: every frame takes them, and draws again.
function QuestAreas:Restyle()
	for _, container in ipairs(containers) do
		Style(container)
	end
	StyleGameMinimap()
	ns:Fire("QuestAreasChanged")
end

-- How hard a quest of the log is for the character, as the game colors its level.
local function Difficulty(info)
	local level = info.difficultyLevel or info.level
	if type(level) ~= "number" or level <= 0 then return "yellow" end
	local diff = level - UnitLevel("player")
	if diff >= 5 then return "red" end
	if diff >= 3 then return "orange" end
	if diff >= -2 then return "yellow" end
	local green = GetQuestGreenRange and GetQuestGreenRange() or 8
	if -diff <= green then return "green" end
	return "gray"
end

-- Quests of the log whose areas are drawn (not complete: a complete one is turned in at a
-- pin), with the frame each goes to.
local list, frameOf = {}, {}
local function QuestsToDraw(byLevel)
	wipe(list)
	wipe(frameOf)
	if not (C_QuestLog and C_QuestLog.GetNumQuestLogEntries) then return list end
	for i = 1, C_QuestLog.GetNumQuestLogEntries() do
		local info = C_QuestLog.GetInfo(i)
		local questID = info and not info.isHeader and not info.isHidden and info.questID
		if questID and questID > 0 and not C_QuestLog.IsComplete(questID) then
			list[#list + 1] = questID
			frameOf[questID] = byLevel and Difficulty(info) or "all"
		end
	end
	return list
end

-- Draws the areas the quests have on a map.
function QuestAreas:Draw(container, mapID)
	if not container then return end
	for _, blob in pairs(container.blobs) do
		blob:DrawNone()
	end
	if not (mapID and ns.db.questAreas) then return end
	for _, blob in pairs(container.blobs) do
		blob:SetMapID(mapID)
	end
	for _, questID in ipairs(QuestsToDraw(ns.db.questAreaByLevel)) do
		local blob = container.blobs[frameOf[questID]]
		pcall(blob.DrawBlob, blob, questID, true)
	end
end

-- The quest whose area is under (x, y) (0-1 on the frame's map) in the tooltip, as the
-- game's map does; false when there is none.
function QuestAreas:Tooltip(container, owner, x, y)
	if not (container and ns.db.questAreas) then return false end
	local questID
	for _, blob in pairs(container.blobs) do
		local ok, id = pcall(blob.UpdateMouseOverTooltip, blob, x, y)
		if ok and id then
			questID = id
			break
		end
	end
	local index = questID and C_QuestLog.GetLogIndexForQuestID(questID)
	if not index then return false end
	local title = C_QuestLog.GetTitleForQuestID(questID)
	if type(title) ~= "string" or issecret(title) then return false end
	local info = C_QuestLog.GetInfo(index)
	local level = info and (info.difficultyLevel or info.level)
	GameTooltip:SetOwner(owner, "ANCHOR_CURSOR_RIGHT", 12, 0)
	if level and level > 0 then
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
	ns:Defer("questAreas", function() ns:Fire("QuestAreasChanged") end, 0.3)
end
for _, event in ipairs({"QUEST_LOG_UPDATE", "QUEST_POI_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "PLAYER_LEVEL_UP"}) do
	ns:RegisterEvent(event, Changed)
end
