--[[
	ForeverMap: the quest panel beside the world map (the game's QuestMapFrame).

	  * height: the quest's details had a fixed height; on a taller window (MapZoom.lua)
	    an empty band was left under them. They now reach the bottom of the window (always,
	    with the option off too)
	  * details: a line under the title with the quest's level in its difficulty color (and
	    the lowest level to take it, from Data\QuestGivers.lua), its zone, the XP and the
	    share of your level it is worth, and "ready to hand in"
	  * list: the quests ready to hand in get a green band; the others show how many of
	    their objectives are done (2/3)
	  * look: the parchment stays, down to the rewards on a taller window; the quest's
	    title, headers and text in the game's standard font instead of the quest font. What
	    is ours (the line, the band, the count) takes the theme's fonts and colors; on the
	    parchment, as inks darkened from the theme's tokens

	  * selection: one selected quest, the game's own, the super-tracked one (C_SuperTrack).
	    The list marks it with its icon's selected look; here also with a cyan band and
	    edge over the whole quest. Selected from the map (a quest pin, OwnMap.lua, or the
	    game's own) it is brought into view in the list: its header opened, scrolled to (out
	    of combat only: the scroll runs the list's scroll bar code from ours). Its area is
	    drawn stronger on our map (QuestAreas.lua)
	  * the quest pointed at in the list (under the mouse, or its details open) is told to
	    our map: its pins get the selection ring, its area drawn stronger

	Only looks and anchors are touched: buttons, clicks, tracking and the quest data are the
	game's. Nothing here writes into the game's tables (our marks are kept apart), so the
	map's pins are not affected (see MapZoom.lua for why that matters in combat). The game's
	map is only hooked (hooksecurefunc) to learn the quest pointed at.
--]]

local _, F = ...
local ns = F.Map
local L = ns.L

F.AddStrings({
	-- settings
	QL_LEVEL = "Level %d",
	QL_MIN_LEVEL = "(from %d)",
	QL_XP = "%s XP",
	QL_XP_SHARE = "(%d%% of the level)",
	QL_READY = "Ready to hand in",
}, {
	QL_LEVEL = "Nível %d",
	QL_MIN_LEVEL = "(a partir do %d)",
	QL_XP = "%s XP",
	QL_XP_SHARE = "(%d%% do nível)",
	QL_READY = "Pronta para entregar",
})

local T = F.Theme

local QuestLog = {}
ns.QuestLog = QuestLog

-- The list's band (on its dark background): the theme's green.
local READY = "success"

-- Inks for the line under the title, on the game's parchment. The theme's colors are made for
-- dark panels (their yellow and light greens were lost on the parchment), so each ink is a
-- token darkened (and saturated) to read there; a token changed still changes its ink.
-- other: a second token mixed half and half before darkening.
local function Ink(token, depth, other)
	local r, g, b = T.RGBA(token)
	if other then
		local r2, g2, b2 = T.RGBA(other)
		r, g, b = (r + r2) / 2, (g + g2) / 2, (b + b2) / 2
	end
	return {r * depth, g * depth, b * depth}
end
local INK = Ink("warning", 0.18) -- dark brown: the separators, the objectives still to do
local INK_SOFT = Ink("warning", 0.22) -- the zone
local INK_XP = Ink("accent", 0.5)
local INK_READY = Ink("success", 0.45)
-- the quest's level by its difficulty for you (the game's difficulty colors are made for dark
-- backgrounds: its yellow is lost on the parchment)
local LEVEL_INK = {
	impossible = Ink("danger", 0.65),
	difficult = Ink("danger", 0.62, "warning"),
	fair = Ink("title", 0.38),
	easy = INK_READY,
	trivial = Ink("textMuted", 0.4),
}
-- the plain font of the quest's headers and text: the theme's (the game's own font for the
-- client's language)
local PLAIN_FONT = (T.font.Body and T.font.Body:GetFont()) or STANDARD_TEXT_FONT
local floor = math.floor

local frame, details, infoLine
local marks = setmetatable({}, {__mode = "k"}) -- a list button -> our regions on it

local function On()
	return ns.db.questLog
end


--[[ Height ]]--

-- The details down to the bottom of the panel, and their text with them (the rewards and
-- the buttons are anchored to the bottom already). The list's own background follows too.
local function Fill()
	local parent = details:GetParent()
	if parent then
		details:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", 0, 3)
	end
	if details.ScrollFrame then
		details.ScrollFrame:SetPoint("BOTTOMRIGHT", details, "BOTTOMRIGHT", -5, 29)
	end
	local list = QuestScrollFrame
	if list and list.Background then
		list.Background:SetPoint("BOTTOMRIGHT", list, "BOTTOMRIGHT")
	end
end


--[[ Parchment ]]--

-- The game sizes the parchment to the panel but stops at 440 high: on a taller window it now
-- reaches down to the rewards (stretched a little).
local function FillParchment()
	if details.Bg then
		details.Bg:SetPoint("BOTTOM", details, "BOTTOM", 0, 23)
	end
end

-- An earlier version turned on the game's dark "quest text contrast": the player's own
-- value goes back (only if it is still the one that version set).
local CONTRAST_CVAR, CONTRAST_DARK = "QuestTextContrast", 4
local function GiveBackContrast()
	local was = ns.db.questContrastWas
	if was == nil then return end
	ns.db.questContrastWas = nil
	if C_CVar and C_CVar.GetCVarInfo and C_CVar.GetCVarInfo(CONTRAST_CVAR) ~= nil
		and tonumber(GetCVar(CONTRAST_CVAR)) == CONTRAST_DARK then
		SetCVar(CONTRAST_CVAR, was)
	end
end


--[[ Headers in the game's standard font ]]--

-- The quest's title and headers use the game's quest font (decorated): on the panel they get
-- the standard one, a little smaller. The title is shared with the quest giver's window, so
-- its own font goes back whenever another window shows a quest. (SetFont, not
-- SetFontObject: the colors the game set stay.)
local HEADER_SCALE = 0.85
local TITLE_SCALE = 1 -- the quest's name, above its headers
local BODY_SCALE = 1 -- the summary, the objectives and the description: all of one size
local saved = {} -- font string -> {file, size, flags} the game gave it

local function PlainFont(region, plain, scale)
	if not region then return end
	local font = saved[region]
	if not font then
		local file, size, flags = region:GetFont()
		if not file then return end
		font = {file, size, flags or ""}
		saved[region] = font
	end
	if plain then
		region:SetFont(PLAIN_FONT, floor(font[2] * (scale or HEADER_SCALE) + 0.5), font[3])
	else
		region:SetFont(font[1], font[2], font[3])
	end
end

-- Headers and text of the quest (shared with the quest giver's window, like the title).
local BODY = {"QuestInfoObjectivesText", "QuestInfoDescriptionText", "QuestInfoGroupSize", "QuestInfoRewardText",
	"QuestInfoTimerText", "QuestInfoSpellObjectiveLearnLabel", "QuestInfoRequiredMoneyText"}

local function PlainHeaders(plain)
	PlainFont(QuestInfoTitleHeader, plain, TITLE_SCALE)
	PlainFont(QuestInfoDescriptionHeader, plain)
	PlainFont(QuestInfoObjectivesHeader, plain)
	for _, name in ipairs(BODY) do
		PlainFont(_G[name], plain, BODY_SCALE)
	end
	-- the objectives' lines (the game makes more as quests need them)
	local objectives = QuestInfoObjectivesFrame and QuestInfoObjectivesFrame.Objectives
	for _, line in ipairs(objectives or {}) do
		PlainFont(line, plain, BODY_SCALE)
	end
end

-- The objectives in inks of the parchment: the game greys out the ones done (a color made
-- for dark backgrounds), here they turn green; the others dark. The game colors them again
-- on every display, also in the quest giver's window, so nothing needs giving back.
local function Near(r, g, b, color)
	return math.abs(r - color[1]) < 0.02 and math.abs(g - color[2]) < 0.02 and math.abs(b - color[3]) < 0.02
end

local function InkObjectives()
	local objectives = QuestInfoObjectivesFrame and QuestInfoObjectivesFrame.Objectives
	local done = {0.5, 0.5, 0.5}
	local doneColor = QUEST_OBJECTIVE_COMPLETED_FONT_COLOR
	if doneColor and doneColor.GetRGB then done = {doneColor:GetRGB()} end
	for _, line in ipairs(objectives or {}) do
		if line:IsShown() then
			local r, g, b = line:GetTextColor()
			-- (already ours from an earlier pass: stays as it is)
			if Near(r, g, b, done) or Near(r, g, b, INK_READY) then
				line:SetTextColor(INK_READY[1], INK_READY[2], INK_READY[3])
			else
				line:SetTextColor(INK[1], INK[2], INK[3])
			end
		end
	end
end

local function PlainRewardsLabel(plain)
	local rewards = details.RewardsFrameContainer and details.RewardsFrameContainer.RewardsFrame
	PlainFont(rewards and rewards.Label, plain)
end


--[[ Details: a line under the title ]]--

local function Colored(text, r, g, b)
	return ("|cff%02x%02x%02x%s|r"):format(floor(r * 255), floor(g * 255), floor(b * 255), text)
end

-- How hard a quest of this level is for you, as the game colors it: red 5 levels above you,
-- orange 3, yellow near you, green below, gray when it no longer gives much.
local function Difficulty(level)
	local diff = level - (UnitLevel("player") or level)
	if diff >= 5 then return "impossible" end
	if diff >= 3 then return "difficult" end
	if diff >= -2 then return "fair" end
	local range = GetQuestGreenRange and GetQuestGreenRange() or 8
	if -diff <= range then return "easy" end
	return "trivial"
end

local function InfoText(questID)
	local parts = {}
	local index = C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(questID)
	local info = index and C_QuestLog.GetInfo(index)
	local level = info and info.level
	if type(level) == "number" and level > 0 then
		local text = L.QL_LEVEL:format(level)
		local data = ns.questInfo and ns.questInfo[questID]
		local minLevel = data and data[2]
		if type(minLevel) == "number" and minLevel > 0 and minLevel < level then
			text = text .. " " .. L.QL_MIN_LEVEL:format(minLevel)
		end
		local ink = LEVEL_INK[Difficulty(level)]
		parts[#parts + 1] = Colored(text, ink[1], ink[2], ink[3])
	end

	local mapID = GetQuestUiMapID and GetQuestUiMapID(questID)
	local mapInfo = type(mapID) == "number" and mapID > 0 and C_Map.GetMapInfo(mapID)
	if mapInfo and mapInfo.name and mapInfo.name ~= "" then
		parts[#parts + 1] = Colored(mapInfo.name, INK_SOFT[1], INK_SOFT[2], INK_SOFT[3])
	end

	local ok, xp = pcall(GetQuestLogRewardXP, questID)
	local maxXP = UnitXPMax("player")
	if ok and type(xp) == "number" and xp > 0 then
		local text = L.QL_XP:format(BreakUpLargeNumbers(xp))
		if type(maxXP) == "number" and maxXP > 0 then
			text = text .. " " .. L.QL_XP_SHARE:format(floor(xp / maxXP * 100 + 0.5))
		end
		parts[#parts + 1] = Colored(text, INK_XP[1], INK_XP[2], INK_XP[3])
	end

	if C_QuestLog.IsComplete(questID) then
		parts[#parts + 1] = Colored(L.QL_READY, INK_READY[1], INK_READY[2], INK_READY[3])
	end
	return #parts > 0 and table.concat(parts, "  ·  ") or nil
end

-- What the game laid under the title: moved under our line, with the same gap.
local function MoveUnderLine(contents)
	for _, region in ipairs({contents:GetRegions()}) do
		if region ~= infoLine and region:IsShown() then
			local point, relative, relativePoint, x, y = region:GetPoint(1)
			if relative == QuestInfoTitleHeader and point == "TOPLEFT" and relativePoint == "BOTTOMLEFT" then
				region:SetPoint("TOPLEFT", infoLine, "BOTTOMLEFT", x, y)
				return
			end
		end
	end
	for _, child in ipairs({contents:GetChildren()}) do
		if child:IsShown() then
			local point, relative, relativePoint, x, y = child:GetPoint(1)
			if relative == QuestInfoTitleHeader and point == "TOPLEFT" and relativePoint == "BOTTOMLEFT" then
				child:SetPoint("TOPLEFT", infoLine, "BOTTOMLEFT", x, y)
				return
			end
		end
	end
end

local function OnDisplay(template)
	if template == QUEST_TEMPLATE_MAP_REWARDS then return end -- (shown right after the details)
	local contents = details.ScrollFrame and details.ScrollFrame.Contents
	if not contents or not QuestInfoTitleHeader then return end
	if template ~= QUEST_TEMPLATE_MAP_DETAILS or not On() then
		-- another window took the title (the quest giver's): our line stays out of it, and
		-- the headers get the game's font back
		if infoLine then infoLine:Hide() end
		if next(saved) then PlainHeaders(false) end
		return
	end
	PlainHeaders(true)
	InkObjectives()
	local questID = details.questID
	local text = questID and InfoText(questID)
	if not text then
		if infoLine then infoLine:Hide() end
		return
	end
	if not infoLine then
		-- (the size of the text below it: the small font was hard to read in color)
		infoLine = contents:CreateFontString(nil, "ARTWORK")
		infoLine:SetFontObject(T.font.Body)
		infoLine:SetJustifyH("LEFT")
		infoLine:SetWordWrap(true)
		infoLine:SetTextColor(INK[1], INK[2], INK[3]) -- (the separators; each part has its own color)
		infoLine:SetShadowColor(0, 0, 0, 0)
	end
	infoLine:SetWidth(math.max(100, (QuestInfoTitleHeader:GetWidth() or 280)))
	infoLine:ClearAllPoints()
	infoLine:SetPoint("TOPLEFT", QuestInfoTitleHeader, "BOTTOMLEFT", 0, -4)
	infoLine:SetText(text)
	infoLine:Show()
	MoveUnderLine(contents)
end


--[[ List: ready quests and objectives done ]]--

-- The selected quest: a cyan wash over the whole quest fading to the right and a cyan edge (the
-- selection's colour; the hover band, Blizzard/WorldMap.lua's, is gold).
local SELECTED_ALPHA, SELECTED_EDGE = 0.16, 0.9

local function Mark(button)
	local mark = marks[button]
	if mark then return mark end
	mark = {}
	local r, g, b = T.RGBA("accent")
	mark.selected = button:CreateTexture(nil, "BACKGROUND", nil, 3)
	mark.selected:SetColorTexture(1, 1, 1, 1)
	if mark.selected.SetGradient and CreateColor then
		mark.selected:SetGradient("HORIZONTAL", CreateColor(r, g, b, SELECTED_ALPHA), CreateColor(r, g, b, 0))
	else
		mark.selected:SetColorTexture(r, g, b, SELECTED_ALPHA / 2)
	end
	mark.selected:SetPoint("TOPLEFT", 2, -2)
	mark.selected:SetPoint("BOTTOMRIGHT", -2, 2)
	mark.selected:Hide()
	mark.selectedEdge = button:CreateTexture(nil, "ARTWORK", nil, 3)
	mark.selectedEdge:SetColorTexture(r, g, b, SELECTED_EDGE)
	mark.selectedEdge:SetWidth(2)
	mark.selectedEdge:SetPoint("TOPLEFT", 2, -2)
	mark.selectedEdge:SetPoint("BOTTOMLEFT", 2, 2)
	mark.selectedEdge:Hide()
	mark.band = button:CreateTexture(nil, "BACKGROUND")
	mark.band:SetColorTexture(T.RGBA(READY, 0.1))
	mark.band:SetPoint("TOPLEFT", 2, -2)
	mark.band:SetPoint("BOTTOMRIGHT", -2, 2)
	mark.edge = button:CreateTexture(nil, "ARTWORK")
	mark.edge:SetColorTexture(T.RGBA(READY, 0.9))
	mark.edge:SetWidth(2)
	mark.edge:SetPoint("TOPLEFT", 2, -2)
	mark.edge:SetPoint("BOTTOMLEFT", 2, 2)
	mark.count = button:CreateFontString(nil, "ARTWORK")
	mark.count:SetFontObject(T.font.Small)
	-- (under the track box, its right edge on the box's: the box may sit off the edge, Blizzard/WorldMap.lua)
	local box = button.Checkbox
	if box and box.GetObjectType then
		mark.count:SetPoint("TOPRIGHT", box, "BOTTOMRIGHT", 0, -6)
	else
		mark.count:SetPoint("TOPRIGHT", button, "TOPRIGHT", -6, -28)
	end
	mark.count:SetJustifyH("RIGHT")
	marks[button] = mark
	return mark
end

local function HideMark(mark)
	mark.selected:Hide()
	mark.selectedEdge:Hide()
	mark.band:Hide()
	mark.edge:Hide()
	mark.count:Hide()
end

-- Objectives done and in all, or nil when the quest has none.
local function Progress(questLogIndex)
	local total = GetNumQuestLeaderBoards(questLogIndex) or 0
	if total == 0 then return end
	local done = 0
	for i = 1, total do
		local _, _, finished = GetQuestLogLeaderBoard(i, questLogIndex)
		if finished then done = done + 1 end
	end
	return done, total
end

-- (the selection is marked with the option off too: it is how the map's selection shows here)
local function UpdateList()
	local list = QuestScrollFrame
	if not (list and list.titleFramePool) then return end
	local selected = ns.SuperTrackedQuest()
	for button in list.titleFramePool:EnumerateActive() do
		local questID, index = button.questID, button.questLogIndex
		local isSelected = selected ~= nil and questID == selected
		local mark = (On() or isSelected or marks[button]) and Mark(button)
		if mark then
			HideMark(mark)
			mark.selected:SetShown(isSelected)
			mark.selectedEdge:SetShown(isSelected)
			if On() and type(questID) == "number" and type(index) == "number" then
				if C_QuestLog.IsComplete(questID) then
					mark.band:Show()
					mark.edge:Show()
				elseif (button:GetHeight() or 0) >= 40 then -- (room under the tracking box: its objectives show)
					local done, total = Progress(index)
					if done then
						mark.count:SetText(("%d/%d"):format(done, total))
						mark.count:SetTextColor(T.RGBA(done > 0 and "gold" or "textMuted"))
						mark.count:Show()
					end
				end
			end
		end
	end
end


--[[ Selection ]]--

-- The selected quest (super-tracked) brought into view in the list: tried again after each
-- rebuild of the list for a while (a header opening, the details closing to the list).
local REVEAL_FOR = 2 -- seconds
local reveal, revealUntil = nil, 0

-- Top and bottom of a quest in the list: its title and its objectives' lines.
local function QuestBlock(list, questID)
	local top, bottom
	for button in list.titleFramePool:EnumerateActive() do
		if button.questID == questID then
			top, bottom = button:GetTop(), button:GetBottom()
			break
		end
	end
	if not (top and bottom) then return end
	if list.objectiveFramePool then
		for line in list.objectiveFramePool:EnumerateActive() do
			local lineBottom = line.questID == questID and line:IsShown() and line:GetBottom()
			if lineBottom and lineBottom < bottom then bottom = lineBottom end
		end
	end
	return top, bottom
end

local function Reveal()
	local questID = reveal
	if not questID then return end
	if GetTime() > revealUntil or InCombatLockdown() then
		reveal = nil
		return
	end
	local list = QuestScrollFrame
	if not (list and list.titleFramePool and list:IsVisible()) then return end -- (after the next rebuild)
	local top, bottom = QuestBlock(list, questID)
	if not top then
		-- under a closed header: opened, and tried again once the list is rebuilt
		local header = C_QuestLog.GetHeaderIndexForQuest and C_QuestLog.GetHeaderIndexForQuest(questID)
		local info = header and C_QuestLog.GetInfo(header)
		if info and info.isCollapsed and ExpandQuestHeader then
			ExpandQuestHeader(header)
		else
			reveal = nil -- (not listed: hidden by the search)
		end
		return
	end
	reveal = nil
	local listTop, listBottom = list:GetTop(), list:GetBottom()
	local range = list:GetVerticalScrollRange() or 0
	if not (listTop and listBottom) or range <= 0 then return end
	if top <= listTop and bottom >= listBottom then return end -- in view already
	-- its middle to the middle of the list; taller than the list, its title at the top
	local offset = list:GetVerticalScroll() or 0
	if top - bottom >= listTop - listBottom then
		offset = offset + (listTop - top)
	else
		offset = offset + ((listTop + listBottom) - (top + bottom)) / 2
	end
	list:SetVerticalScroll(math.max(0, math.min(range, offset)))
end

-- The selection changed: marked in the list and, the map open, brought into view.
local function SelectionChanged()
	UpdateList()
	local questID = ns.SuperTrackedQuest()
	if questID and WorldMapFrame and WorldMapFrame:IsShown() then
		reveal, revealUntil = questID, GetTime() + REVEAL_FOR
		-- (after the game's own answer: it closes the details of another quest)
		ns:Defer("questReveal", Reveal, 0.05)
	end
end

-- The quest pointed at in the list: under the mouse there, else the one whose details are
-- open (the game tells its map; our map follows, Quests in OwnMap.lua and QuestAreas.lua).
local hovered, detailed

local function QuestArg(questID)
	if type(questID) == "number" and not ns.issecret(questID) and questID > 0 then
		return questID
	end
end

function QuestLog:PointedQuest()
	return hovered or detailed
end

local function Point(newHovered, newDetailed)
	if newHovered == hovered and newDetailed == detailed then return end
	hovered, detailed = newHovered, newDetailed
	ns:Fire("QuestPointedChanged")
end


--[[ Module ]]--

function QuestLog:Apply()
	if not frame then return end
	GiveBackContrast()
	PlainRewardsLabel(On() and true or false)
	if not On() then
		if infoLine then infoLine:Hide() end
		if next(saved) then PlainHeaders(false) end
	end
	UpdateList()
end

local function Setup()
	frame = QuestMapFrame
	details = frame and frame.DetailsFrame
	if not details then return end
	Fill()
	FillParchment()
	-- the details closed: the shared quest text gets the game's fonts back before another
	-- window (the quest giver's) lays it out with them
	details:HookScript("OnHide", function()
		if next(saved) then PlainHeaders(false) end
		if infoLine then infoLine:Hide() end
	end)
	if QuestInfo_Display then
		hooksecurefunc("QuestInfo_Display", OnDisplay)
	end
	if QuestLogQuests_Update then
		hooksecurefunc("QuestLogQuests_Update", function()
			UpdateList()
			if reveal then ns:Defer("questReveal", Reveal, 0.05) end
		end)
	end
	local map = WorldMapFrame
	if map and map.SetHighlightedQuestID and map.ClearHighlightedQuestID then
		hooksecurefunc(map, "SetHighlightedQuestID", function(_, questID) Point(QuestArg(questID), detailed) end)
		hooksecurefunc(map, "ClearHighlightedQuestID", function() Point(nil, detailed) end)
	end
	if map and map.SetFocusedQuestID and map.ClearFocusedQuestID then
		hooksecurefunc(map, "SetFocusedQuestID", function(_, questID) Point(hovered, QuestArg(questID)) end)
		hooksecurefunc(map, "ClearFocusedQuestID", function() Point(hovered, nil) end)
	end
	ns:RegisterEvent("SUPER_TRACKING_CHANGED", SelectionChanged)
	QuestLog:Apply()
end

ns:On("Login", function()
	if QuestMapFrame then
		Setup()
	elseif EventUtil and EventUtil.ContinueOnAddOnLoaded then
		EventUtil.ContinueOnAddOnLoaded("Blizzard_WorldMap", function()
			if QuestMapFrame then Setup() end
		end)
	end
end)
