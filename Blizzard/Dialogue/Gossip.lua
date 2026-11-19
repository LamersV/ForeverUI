--[[
	ForeverUI - Dialogue: the NPC's options and quest list

	GOSSIP_SHOW (C_GossipInfo) and QUEST_GREETING (the older quest API) fill the same page: the
	NPC's card (portrait, name, <title>, the reputation with its faction), the greeting as the NPC's
	speech, then numbered cards (keys 1-9) in two sections: the quests (to turn in, to accept, in
	progress, each with its state at the right) and the gossip options. The confirmation and the
	code entry the game asks for in a popup (GOSSIP_CONFIRM, GOSSIP_ENTER_CODE) are shown inside
	this window instead, and the game's popup is closed the way DialogueUI does it (Show then
	Hide, a frame later, from our own code).
--]]

local _, F = ...
local D = F.Dialogue
local T = F.Theme
local Skin = T.Skin
local UI = F.UI
local L = F.L

F.AddStrings({
	DLG_GOSSIP_NEW = "New to Forever",
	DLG_GOSSIP_DAILY = "Daily quest",
	DLG_GOSSIP_WEEKLY = "Weekly quest",
	DLG_GOSSIP_REPEATABLE = "Repeatable quest",
	DLG_GOSSIP_DUNGEON = "Dungeon quest",
	DLG_GOSSIP_RAID = "Raid quest",
	DLG_GOSSIP_CHOSEN = "Already chosen",
	DLG_GOSSIP_COST = "Cost:",
	DLG_GOSSIP_CODE = "Enter the code:",
	DLG_GOSSIP_CODE_HINT = "Code",
}, {
	DLG_GOSSIP_NEW = "Nova no Forever",
	DLG_GOSSIP_DAILY = "Missão diária",
	DLG_GOSSIP_WEEKLY = "Missão semanal",
	DLG_GOSSIP_REPEATABLE = "Missão repetível",
	DLG_GOSSIP_DUNGEON = "Missão de masmorra",
	DLG_GOSSIP_RAID = "Missão de raide",
	DLG_GOSSIP_CHOSEN = "Já escolhida",
	DLG_GOSSIP_COST = "Custo:",
	DLG_GOSSIP_CODE = "Digite o código:",
	DLG_GOSSIP_CODE_HINT = "Código",
})

local PINS = F.media .. "Map\\Media\\Pins\\"
local TRACKING = F.media .. "Map\\Media\\Tracking\\"
local TALK = D.media .. "gossip_talk"

local ROW_MIN = 40
local BADGE = 22
local ICON = 20
local TAG = 14
local CHECK = 14
local TEXT_X = 8 + BADGE + 10 + ICON + 10 -- badge, icon, then the text
local ROW_GAP = 6
local FOREVER_FIRST_QUEST = 9665 -- quests above this id are ours (the "new to Forever" tag)
local MAX_KEYS = 9

-- the game's gossip option icons (fileIDs of Interface\GossipFrame\*GossipIcon) -> ours.
-- 132050 banker, 132051 battlemaster, 132052 binder, 132053 gossip, 132056 tabard, 132057 taxi,
-- 132058 trainer, 132060 vendor are the ids DialogueUI and the client files agree on; any other
-- (petition, skinner...) falls back to the talk bubble.
local OPTION_ICONS = {
	[132050] = TRACKING .. "banker",
	[132051] = TRACKING .. "battlemaster",
	[132052] = TRACKING .. "innkeeper",
	[132053] = TALK,
	[132056] = D.media .. "gossip_tabard",
	[132061] = D.media .. "gossip_tabard",
	[132057] = TRACKING .. "flightmaster",
	[132058] = TRACKING .. "classtrainer",
	[132060] = TRACKING .. "reagents",
}

local STATE_TEXT = {ready = "DLG_STATE_READY", available = "DLG_STATE_AVAILABLE", progress = "DLG_STATE_PROGRESS"}

local chosen = {}   -- [npc guid .. ":" .. option] = true: the options picked this session
local page = {}     -- what the window shows now: mode "list" / "confirm" / "code", kind, sig
local pending       -- a refresh of the list is already scheduled


--[[ The NPC's card: <title> and reputation ]]--

local function Secret(value)
	return F.IsSecret ~= nil and F.IsSecret(value)
end

-- the player's factions by name -> their index in the reputation list (built when first asked,
-- dropped at UPDATE_FACTION). Only the factions of open headers are listed by the game.
local factionIndex

local function FactionAt(index)
	local rep = C_Reputation
	if rep and rep.GetFactionDataByIndex then
		local data = rep.GetFactionDataByIndex(index)
		if not data then return end
		return data.name, data.reaction, data.currentReactionThreshold, data.nextReactionThreshold,
			data.currentStanding, data.isHeader and not data.isHeaderWithRep
	end
	local GetFactionInfo = _G.GetFactionInfo
	if GetFactionInfo then
		local name, _, standing, low, high, value, _, _, isHeader, _, hasRep = GetFactionInfo(index)
		return name, standing, low, high, value, isHeader and not hasRep
	end
end

local function NumFactions()
	local rep = C_Reputation
	if rep and rep.GetNumFactions then return rep.GetNumFactions() or 0 end
	local count = _G.GetNumFactions
	return count and count() or 0
end

local function Factions()
	if factionIndex then return factionIndex end
	factionIndex = {}
	for i = 1, NumFactions() do
		local name, _, _, _, _, headerOnly = FactionAt(i)
		if type(name) == "string" and not headerOnly then factionIndex[name] = i end
	end
	return factionIndex
end

F:RegisterEvent("UPDATE_FACTION", function() factionIndex = nil end)

local function StandingLabel(reaction)
	local key = "FACTION_STANDING_LABEL" .. tostring(reaction)
	local GetText = _G.GetText
	local text = GetText and GetText(key, UnitSex("player"))
	return text or _G[key] or ""
end

local function Reputation(name)
	local index = Factions()[name]
	if not index then return end
	local found, reaction, low, high, value = FactionAt(index)
	if found ~= name then -- (the list changed under us: once more from scratch)
		factionIndex = nil
		index = Factions()[name]
		if not index then return end
		found, reaction, low, high, value = FactionAt(index)
		if found ~= name then return end
	end
	if type(reaction) ~= "number" or type(value) ~= "number" then return end
	local color = reaction <= 3 and "danger" or (reaction == 4 and "gold" or "success")
	return {name = name, standing = StandingLabel(reaction), value = value,
		min = low or value, max = high or value, color = color}
end

-- the NPC's <title> line and its faction (a tooltip line that names one of the player's factions)
local function NpcCard(unit)
	local card = {npc = true, title = unit and UnitName(unit) or nil}
	local GetUnit = C_TooltipInfo and C_TooltipInfo.GetUnit
	if not (unit and GetUnit) then return card end
	local ok, data = pcall(GetUnit, unit)
	local lines = ok and not Secret(data) and type(data) == "table" and data.lines
	if type(lines) ~= "table" then return card end
	for i = 2, #lines do
		local text = lines[i] and lines[i].leftText
		if not Secret(text) and type(text) == "string" and text ~= "" then
			if not card.subtitle and i <= 3 and text:match("^<.+>$") then
				card.subtitle = text
			elseif not card.rep then
				card.rep = Reputation(text)
			end
		end
	end
	return card
end


--[[ Rows ]]--

local function Frequency(frequency, repeatable)
	local daily = Enum.QuestFrequency and Enum.QuestFrequency.Daily or 1
	local weekly = Enum.QuestFrequency and Enum.QuestFrequency.Weekly or 2
	if frequency == daily then return "daily" end
	if frequency == weekly then return "weekly" end
	if repeatable then return "repeatable" end
end

-- the small type icons left of the state: new to Forever, daily/weekly, dungeon/raid
local function QuestTags(questID, frequency, repeatable)
	local tags = {}
	if questID and questID > FOREVER_FIRST_QUEST and D.db().dialogueForeverIcon then
		tags[#tags + 1] = {icon = D.media .. "tag_new", tip = L.DLG_GOSSIP_NEW}
	end
	local freq = Frequency(frequency, repeatable)
	if freq == "weekly" then
		tags[#tags + 1] = {icon = D.media .. "tag_weekly", tip = L.DLG_GOSSIP_WEEKLY}
	elseif freq then
		tags[#tags + 1] = {icon = D.media .. "tag_daily", tip = freq == "daily" and L.DLG_GOSSIP_DAILY or L.DLG_GOSSIP_REPEATABLE}
	end
	local info = questID and questID > 0 and C_QuestLog and C_QuestLog.GetQuestTagInfo and C_QuestLog.GetQuestTagInfo(questID)
	local tag = info and info.tagID
	local kinds = Enum.QuestTag
	if tag and kinds then
		if tag == kinds.Dungeon then
			tags[#tags + 1] = {icon = PINS .. "dungeon", tip = L.DLG_GOSSIP_DUNGEON}
		elseif tag == kinds.Raid or tag == kinds.Raid10 or tag == kinds.Raid25 then
			tags[#tags + 1] = {icon = PINS .. "raid", tip = L.DLG_GOSSIP_RAID}
		end
	end
	return tags
end

-- the game's difficulty colours (QuestDifficultyColors) -> ours (D.color)
local DIFFICULTY = {
	impossible = "veryhard", verydifficult = "hard", difficult = "normal", standard = "easy",
	trivial = "trivial", header = "normal",
}

local function Difficulty(level, trivial)
	if trivial then return "trivial" end
	local color = GetQuestDifficultyColor and GetQuestDifficultyColor(level)
	if color and QuestDifficultyColors then
		for key, c in pairs(QuestDifficultyColors) do
			if c == color and DIFFICULTY[key] then return DIFFICULTY[key] end
		end
	end
	local diff = level - (UnitLevel("player") or level)
	if diff >= 5 then return "veryhard" end
	if diff >= 3 then return "hard" end
	if diff >= -2 then return "normal" end
	local green = GetQuestGreenRange and GetQuestGreenRange() or 8
	return -diff <= green and "easy" or "trivial"
end

-- the quest's level and its difficulty key, or nil
local function QuestLevel(questID, fallbackLevel, trivial)
	local level = questID and questID > 0 and C_QuestLog.GetQuestDifficultyLevel and C_QuestLog.GetQuestDifficultyLevel(questID)
	if not level or level <= 0 then level = fallbackLevel end
	if not level or level <= 0 then return end
	return level, Difficulty(level, trivial)
end

local function QuestIcon(complete, frequency, repeatable)
	local recurring = Frequency(frequency, repeatable) and true
	if complete == nil then -- (available)
		return PINS .. (recurring and "quest_daily_available" or "quest_available")
	end
	if complete then return PINS .. (recurring and "quest_daily_turnin" or "quest_turnin") end
	return PINS .. "quest_turnin_incomplete"
end

local function OptionLabel(info)
	local flags = info.flags or 0
	local kinds = Enum.GossipOptionRecFlags
	if not kinds then return info.name end
	local prepends = {}
	if bit.band(flags, kinds.QuestLabelPrepend) ~= 0 then prepends[#prepends + 1] = QUEST_PREPEND end
	if bit.band(flags, kinds.PlayMovieLabelPrepend) ~= 0 then prepends[#prepends + 1] = PLAY_MOVIE_PREPEND end
	if #prepends == 0 then return info.name end
	return GOSSIP_OPTION_PREPEND:format(table.concat(prepends, " "), info.name)
end

local function OptionIcon(info)
	local kinds = Enum.GossipOptionRecFlags
	if kinds and bit.band(info.flags or 0, kinds.QuestLabelPrepend) ~= 0 then return PINS .. "quest_available" end
	return OPTION_ICONS[info.overrideIconID or info.icon or 0] or TALK
end

-- hover on the type icons shows their meaning; the rest of the row shows the spell, if any
local function RowTooltip(row)
	if row.tipTag then GameTooltip:Hide(); row.tipTag = nil end
	if row.spellID then
		GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
		GameTooltip:SetSpellByID(row.spellID)
		GameTooltip:Show()
		row.tipSpell = true
	end
end

-- (runs only while the mouse is over the row: OnEnter sets it, OnLeave clears it)
local function RowUpdate(row)
	local over
	for i = 1, #row.tags do
		local tex = row.tagTex[i]
		if tex and tex:IsShown() and tex:IsMouseOver() then over = i; break end
	end
	if over == row.tipTag then return end
	if over then
		row.tipSpell = nil
		row.tipTag = over
		UI.ShowTooltip(row, row.tags[over].tip)
	else
		RowTooltip(row)
	end
end

local function CreateRow(parent)
	local row = CreateFrame("Button", nil, parent)
	Skin.Box(row, "dialogueCard")

	row.badge = CreateFrame("Frame", nil, row)
	row.badge:SetSize(BADGE, BADGE)
	row.badge:SetPoint("LEFT", 8, 0)
	Skin.Box(row.badge, "control")
	row.number = T.Text(row.badge, "Number")
	row.number:SetPoint("CENTER", 0, 0)
	row.number:SetTextColor(T.RGBA("accent"))

	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(ICON, ICON)
	row.icon:SetPoint("LEFT", 8 + BADGE + 10, 0)

	row.label = T.Text(row, "Dialogue")
	row.label:SetWordWrap(true)
	row.label:SetJustifyH("LEFT")
	row.label:SetJustifyV("MIDDLE")
	row.label:SetSpacing(1)
	row.label:SetPoint("LEFT", TEXT_X, 0)

	row.level = T.Text(row, "Number")

	row.chip = D.NewChip(row)
	row.chip:EnableMouse(false) -- (the row takes the clicks)

	row.check = Skin.Glyph(row, "check", CHECK, "ARTWORK", nil, "success")

	row.tagTex = {}
	for i = 1, 3 do
		local tex = row:CreateTexture(nil, "ARTWORK")
		tex:SetSize(TAG, TAG)
		row.tagTex[i] = tex
	end
	row.tags = {}

	row:SetScript("OnClick", function(self)
		if self.onClick then self.onClick() end
	end)
	row:SetScript("OnEnter", function(self)
		RowTooltip(self)
		self:SetScript("OnUpdate", RowUpdate)
	end)
	row:SetScript("OnLeave", function(self)
		self:SetScript("OnUpdate", nil)
		self.tipTag, self.tipSpell = nil, nil
		UI.HideTooltip()
	end)
	UI.Interactive(row)
	return row
end

D.Pool("gossipRow", CreateRow)

-- one row from a spec: {icon, text, muted, tags, chosen, state, level, difficulty, spellID,
-- onClick}; number: 1-9 or nil
local function PlaceRow(spec, number)
	local row = D.Get("gossipRow")
	local width = D.Width()
	row.onClick = spec.onClick
	row.spellID = spec.spellID
	row.tags = spec.tags or {}
	row.tipTag, row.tipSpell = nil, nil
	row:SetScript("OnUpdate", nil)
	row.fuiHover, row.fuiPressed = false, false
	Skin.SetStyle(row, spec.chosen and "dialogueCardMuted" or "dialogueCard")
	UI.Refresh(row)

	row.badge:SetShown(number ~= nil)
	if number then row.number:SetText(number) end
	row.number:SetAlpha(spec.chosen and 0.55 or 1)
	row.icon:SetTexture(spec.icon or TALK)
	row.icon:SetDesaturated(spec.muted and true or false)
	row.icon:SetAlpha(spec.muted and 0.6 or 1)

	-- right side, from the edge inwards: the check or the state chip, the type icons, the level
	local right = 10
	row.check:ClearAllPoints()
	row.check:SetShown(spec.chosen and true or false)
	if spec.chosen then
		row.check:SetPoint("RIGHT", row, "RIGHT", -right, 0)
		right = right + CHECK + 6
	end
	row.chip:ClearAllPoints()
	row.chip:SetShown(spec.state ~= nil)
	if spec.state then
		local w = D.PaintChip(row.chip, {text = L[STATE_TEXT[spec.state]], color = spec.state})
		row.chip:SetPoint("RIGHT", row, "RIGHT", -right, 0)
		right = right + w + 6
	end
	for i, tex in ipairs(row.tagTex) do
		local tag = row.tags[i]
		tex:ClearAllPoints()
		if tag then
			tex:SetPoint("RIGHT", row, "RIGHT", -right, 0)
			tex:SetTexture(tag.icon)
			tex:SetAlpha(spec.muted and 0.6 or 1)
			tex:Show()
			right = right + TAG + 4
		else
			tex:Hide()
		end
	end
	if row.tags[1] then right = right + 2 end
	row.level:ClearAllPoints()
	row.level:SetShown(spec.level ~= nil)
	if spec.level then
		row.level:SetText(spec.level)
		row.level:SetTextColor(D.RGB(spec.difficulty or "normal"))
		row.level:SetPoint("RIGHT", row, "RIGHT", -right, 0)
		right = right + math.ceil(row.level:GetUnboundedStringWidth()) + 8
	end

	row.label:SetWidth(width - TEXT_X - right)
	row.label:SetText(spec.text or "")
	row.label:SetTextColor(T.RGBA(spec.muted and "textMuted" or "text"))
	local height = math.max(ROW_MIN, math.ceil(row.label:GetStringHeight()) + 18)
	row:SetSize(width, height)
	D.Place(row, height)
	D.Gap(ROW_GAP - D.GAP) -- (Place leaves a paragraph's gap: rows sit closer)
	return row
end


--[[ The list ]]--

local function ChosenKey(id)
	return (UnitGUID("npc") or "?") .. ":" .. tostring(id)
end

local function Remember(key, fn)
	return function()
		if key then chosen[key] = true end
		fn()
	end
end

-- a quest row's spec; complete: true (to turn in), false (in progress) or nil (to accept)
local function QuestSpec(sig, title, id, level, trivial, complete, frequency, repeatable, onClick)
	local number, difficulty = QuestLevel(id, level, trivial)
	return {
		quest = true,
		sig = sig,
		icon = QuestIcon(complete, frequency, repeatable),
		text = title,
		level = number,
		difficulty = difficulty,
		state = complete == nil and "available" or (complete and "ready" or "progress"),
		muted = trivial,
		tags = QuestTags(id, frequency, repeatable),
		onClick = onClick,
	}
end

-- the rows of a gossip page, in order: to turn in, to accept, in progress, options
local function GossipRows()
	local rows = {}
	local active = C_GossipInfo.GetActiveQuests() or {}
	local available = C_GossipInfo.GetAvailableQuests() or {}

	local function Quest(info, complete)
		local id = info.questID
		local pick = complete == nil and C_GossipInfo.SelectAvailableQuest or C_GossipInfo.SelectActiveQuest
		local sig = (complete == nil and "a" or "c") .. id .. (complete and "+" or "-")
		rows[#rows + 1] = QuestSpec(sig, info.title, id, info.questLevel, info.isTrivial or info.isIgnored,
			complete, info.frequency, info.repeatable, function() pick(id) end)
	end

	for _, info in ipairs(active) do
		if info.isComplete then Quest(info, true) end
	end
	for _, info in ipairs(available) do Quest(info) end
	for _, info in ipairs(active) do
		if not info.isComplete then Quest(info, false) end
	end

	local options = C_GossipInfo.GetOptions() or {}
	table.sort(options, function(a, b) return (a.orderIndex or 0) < (b.orderIndex or 0) end)
	for _, info in ipairs(options) do
		local key = ChosenKey(info.gossipOptionID or info.name)
		local index = info.orderIndex
		rows[#rows + 1] = {
			sig = "o" .. tostring(info.gossipOptionID or index),
			icon = OptionIcon(info),
			text = OptionLabel(info),
			spellID = info.spellID,
			chosen = chosen[key],
			muted = chosen[key],
			onClick = Remember(key, function() C_GossipInfo.SelectOptionByIndex(index) end),
		}
	end
	return rows, options
end

-- the older quest API: the NPC's greeting window
local function GreetingRows()
	local rows = {}
	local numActive = GetNumActiveQuests()
	local numAvailable = GetNumAvailableQuests()

	local function Active(i, complete)
		local id = GetActiveQuestID(i)
		local sig = "c" .. tostring(id) .. i .. (complete and "+" or "-")
		rows[#rows + 1] = QuestSpec(sig, GetActiveTitle(i), id, nil, IsActiveQuestTrivial(i), complete,
			nil, nil, function() SelectActiveQuest(i) end)
	end

	local completed = {}
	for i = 1, numActive do
		local _, isComplete = GetActiveTitle(i)
		completed[i] = isComplete and true or false
		if isComplete then Active(i, true) end
	end
	for i = 1, numAvailable do
		local trivial, frequency, repeatable, _, id = GetAvailableQuestInfo(i)
		rows[#rows + 1] = QuestSpec("a" .. tostring(id) .. i, GetAvailableTitle(i), id, nil, trivial, nil,
			frequency, repeatable, function() SelectAvailableQuest(i) end)
	end
	for i = 1, numActive do
		if not completed[i] then Active(i, false) end
	end
	return rows
end

local function Signature(rows)
	local parts = {}
	for i, row in ipairs(rows) do parts[i] = row.sig end
	return table.concat(parts, "|")
end

-- the page for a list of rows; keepScroll: a refresh, not a new page
local function Render(kind, greeting, rows, keepScroll)
	local area = D.content and D.content:GetParent()
	local scroll = keepScroll and area and area:GetVerticalScroll() or 0
	local unit = kind == "gossip" and "npc" or "questnpc"

	D.Open(kind, unit, keepScroll)
	D.SetHeader(NpcCard(unit))
	page = {mode = "list", kind = kind, sig = Signature(rows)}
	D.Quote(greeting)

	-- the quests come first in rows, then the options: one section each, numbered on through both
	local choices = {}
	local count, section = 0, nil
	for _, spec in ipairs(rows) do
		local want = spec.quest and "quests" or "talk"
		if want ~= section then
			section = want
			D.Section(want == "quests" and L.DLG_SEC_QUESTS or L.DLG_SEC_TALK)
		end
		count = count + 1
		local number = count <= MAX_KEYS and count or nil
		PlaceRow(spec, number)
		if number then choices[number] = spec.onClick end
	end
	D.SetChoices(choices)
	D.SetButtons(nil, {text = GOODBYE, onClick = D.Close})
	D.SetBack(nil)
	D.Finish()

	if keepScroll then
		D.content.fade:Stop()
		D.content:SetAlpha(1)
		if area and scroll > 0 then area:SetVerticalScroll(math.min(scroll, area:GetVerticalScrollRange() or scroll)) end
	end
end

local function ShowGossip(keepScroll)
	local rows = GossipRows()
	Render("gossip", C_GossipInfo.GetText(), rows, keepScroll)
end

local function ShowGreeting(keepScroll)
	Render("greeting", GetGreetingText(), GreetingRows(), keepScroll)
end


--[[ The game's popups ]]--

-- closes the game's confirmation / code popups without touching their frames beyond Show and
-- Hide (as DialogueUI does), a frame later so the game has shown them by then
local function CloseGamePopups()
	if not StaticPopup_FindVisible then return end
	C_Timer.After(0, function()
		for _, which in ipairs({"GOSSIP_CONFIRM", "GOSSIP_ENTER_CODE"}) do
			local dialog = StaticPopup_FindVisible(which)
			if dialog then
				dialog:Show()
				dialog:Hide()
			end
		end
	end)
end

local function Confirm(gossipID, text, cost)
	CloseGamePopups()
	D.Open("gossip", "npc")
	D.SetHeader(nil)
	page = {mode = "confirm", kind = "gossip"}
	D.Paragraph(text, "Dialogue", "text")

	cost = tonumber(cost) or 0
	if cost > 0 then
		local short = cost > GetMoney()
		D.Paragraph(L.DLG_GOSSIP_COST .. " " .. F.SkinKit.Coins(cost), "Body", short and "danger" or "text")
	end

	-- a costly choice waits longer before it can be accepted: 500 gold or 5% of what you have
	local careful = cost >= 500 * 10000 or cost > GetMoney() * 0.05
	D.SetChoices(nil)
	D.SetButtons({
		text = ACCEPT,
		lock = careful and 4 or 1,
		enabled = cost <= GetMoney(),
		reason = cost > GetMoney() and ERR_NOT_ENOUGH_MONEY or nil,
		onClick = function() C_GossipInfo.SelectOption(gossipID, "", true) end,
	}, {text = CANCEL, onClick = function() ShowGossip() end})
	D.SetBack(function() ShowGossip() end)
	D.Finish()
end

D.Pool("gossipCode", function(parent)
	return UI.Input(parent, {width = D.Width(), placeholder = L.DLG_GOSSIP_CODE_HINT})
end)

local function EnterCode(gossipID)
	CloseGamePopups()
	D.Open("gossip", "npc")
	D.SetHeader(nil)
	page = {mode = "code", kind = "gossip"}
	D.Paragraph(L.DLG_GOSSIP_CODE, "Dialogue", "text")

	local input = D.Get("gossipCode")
	input:SetValue("", true)
	local function Submit() C_GossipInfo.SelectOption(gossipID, input:GetText(), true) end
	input:SetScript("OnEnterPressed", function(self)
		self:ClearFocus()
		Submit()
	end)
	D.Place(input, input:GetHeight())

	D.SetChoices(nil)
	D.SetButtons({text = ACCEPT, onClick = Submit}, {text = CANCEL, onClick = function() ShowGossip() end})
	D.SetBack(function() ShowGossip() end)
	D.Finish()
	input:SetFocus()
end


--[[ Events ]]--

D.On("GOSSIP_SHOW", function(textureKit)
	local manager = CustomGossipFrameManager
	if textureKit and manager and manager:GetHandler(textureKit) then
		manager:HandleOpenEvent(textureKit) -- (a themed frame of the game's own, as before)
		return
	end

	-- the game's own shortcut: one option and nothing else goes straight to it
	local options = C_GossipInfo.GetOptions() or {}
	table.sort(options, function(a, b) return (a.orderIndex or 0) < (b.orderIndex or 0) end)
	if C_GossipInfo.GetNumAvailableQuests() == 0 and C_GossipInfo.GetNumActiveQuests() == 0
			and #options == 1 and not C_GossipInfo.ForceGossip() and options[1].selectOptionWhenOnlyOption then
		C_GossipInfo.SelectOptionByIndex(options[1].orderIndex)
		return
	end
	ShowGossip()
end)

D.On("QUEST_GREETING", function()
	ShowGreeting()
end)

-- the quest log changed while the list is open (a kill, an item): redraw if the rows changed
-- (not while a click is under way: the row under the mouse would go, and the click with it)
local function CheckRows()
	if D.Pressing() then
		C_Timer.After(0.15, CheckRows)
		return
	end
	pending = false
	if page.mode ~= "list" or D.kind ~= page.kind or not (D.window and D.window:IsShown()) then return end
	if page.kind == "gossip" then
		local rows = GossipRows()
		if Signature(rows) ~= page.sig then Render("gossip", C_GossipInfo.GetText(), rows, true) end
	else
		local rows = GreetingRows()
		if Signature(rows) ~= page.sig then Render("greeting", GetGreetingText(), rows, true) end
	end
end

D.On("QUEST_LOG_UPDATE", function()
	if pending or page.mode ~= "list" or D.kind ~= page.kind then return end
	pending = true
	C_Timer.After(0.3, CheckRows)
end)

D.On("GOSSIP_CONFIRM", Confirm)
D.On("GOSSIP_ENTER_CODE", EnterCode)

D.On("GOSSIP_CONFIRM_CANCEL", function()
	CloseGamePopups()
	if D.kind == "gossip" and (page.mode == "confirm" or page.mode == "code") then ShowGossip() end
end)
