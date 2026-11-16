--[[
	ForeverUI - Dialogue: the NPC's options and quest list

	GOSSIP_SHOW (C_GossipInfo) and QUEST_GREETING (the older quest API) fill the same page: the
	greeting text, then numbered rows (keys 1-9): quests to turn in, quests to accept, quests in
	progress, and the gossip options. The confirmation and the code entry the game asks for in a
	popup (GOSSIP_CONFIRM, GOSSIP_ENTER_CODE) are shown inside this window instead, and the game's
	popup is closed the way DialogueUI does it (Show then Hide, a frame later, from our own code).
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

local ROW_MIN = 26
local BADGE = 18
local ICON = 16
local TAG = 14
local TEXT_X = 4 + BADGE + 6 + ICON + 6 -- badge, icon, then the text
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

local chosen = {}   -- [npc guid .. ":" .. option] = true: the options picked this session
local page = {}     -- what the window shows now: mode "list" / "confirm" / "code", kind, sig
local pending       -- a refresh of the list is already scheduled


--[[ Rows ]]--

local function Frequency(frequency, repeatable)
	local daily = Enum.QuestFrequency and Enum.QuestFrequency.Daily or 1
	local weekly = Enum.QuestFrequency and Enum.QuestFrequency.Weekly or 2
	if frequency == daily then return "daily" end
	if frequency == weekly then return "weekly" end
	if repeatable then return "repeatable" end
end

-- the small tags at the right of a quest: new to Forever, daily/weekly, dungeon/raid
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

-- "[N] title" with the level in the game's difficulty colour (dimmed when trivial)
local function QuestLabel(title, questID, fallbackLevel, dim)
	local level = questID and questID > 0 and C_QuestLog.GetQuestDifficultyLevel and C_QuestLog.GetQuestDifficultyLevel(questID)
	if not level or level <= 0 then level = fallbackLevel end
	if not level or level <= 0 then return title end
	local prefix
	local color = GetQuestDifficultyColor and GetQuestDifficultyColor(level)
	if color and not dim then
		prefix = ("|cff%02x%02x%02x[%d]|r"):format(math.floor(color.r * 255), math.floor(color.g * 255), math.floor(color.b * 255), level)
	else
		prefix = T.Paint("textMuted", "[" .. level .. "]")
	end
	return prefix .. " " .. title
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

-- hover on the tags shows their meaning; the rest of the row shows the spell, if any
local function RowTooltip(row)
	if row.tipTag then GameTooltip:Hide(); row.tipTag = nil end
	if row.spellID then
		GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
		GameTooltip:SetSpellByID(row.spellID)
		GameTooltip:Show()
		row.tipSpell = true
	end
end

local function RowUpdate(row)
	local over
	for i = 1, #row.tags do
		local tex = row.tagTex[i]
		if tex:IsShown() and MouseIsOver(tex) then over = i; break end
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
	Skin.Box(row, "row")

	row.badge = CreateFrame("Frame", nil, row)
	row.badge:SetSize(BADGE, BADGE)
	row.badge:SetPoint("TOPLEFT", 4, -4)
	Skin.Box(row.badge, "control")
	row.number = T.Text(row.badge, "Number")
	row.number:SetPoint("CENTER", 0, 0)
	row.number:SetTextColor(T.RGBA("accent"))

	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(ICON, ICON)
	row.icon:SetPoint("TOPLEFT", 4 + BADGE + 6, -5)

	row.label = T.Text(row, "Body")
	row.label:SetWordWrap(true)
	row.label:SetJustifyH("LEFT")
	row.label:SetJustifyV("TOP")
	row.label:SetPoint("TOPLEFT", TEXT_X, -5)

	row.check = Skin.Icon(row, "check", 12, "success")
	row.check:SetPoint("TOPRIGHT", -6, -7)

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

-- one row from a spec: {icon, text, muted, tags, chosen, spellID, onClick}; number: 1-9 or nil
local function PlaceRow(spec, number)
	local row = D.Get("gossipRow")
	local width = D.Width()
	row.onClick = spec.onClick
	row.spellID = spec.spellID
	row.tags = spec.tags or {}
	row.tipTag, row.tipSpell = nil, nil
	row:SetScript("OnUpdate", nil)
	row.fuiHover = false
	UI.Refresh(row)

	row.badge:SetShown(number ~= nil)
	if number then row.number:SetText(number) end
	row.icon:SetTexture(spec.icon or TALK)
	row.icon:SetDesaturated(spec.muted and true or false)
	row.icon:SetAlpha(spec.muted and 0.6 or 1)

	-- right side: the check, then the tags towards the left
	local right = 6
	row.check:SetShown(spec.chosen and true or false)
	if spec.chosen then right = right + 12 + 4 end
	for i, tex in ipairs(row.tagTex) do
		local tag = row.tags[i]
		if tag then
			tex:ClearAllPoints()
			tex:SetPoint("TOPRIGHT", row, "TOPRIGHT", -right, -6)
			tex:SetTexture(tag.icon)
			tex:SetAlpha(spec.muted and 0.6 or 1)
			tex:Show()
			right = right + TAG + 3
		else
			tex:Hide()
		end
	end

	row.label:SetWidth(width - TEXT_X - right - 2)
	row.label:SetText(spec.text)
	row.label:SetTextColor(T.RGBA(spec.muted and "textMuted" or "text"))
	local height = math.max(ROW_MIN, math.ceil(row.label:GetStringHeight()) + 10)
	row:SetSize(width, height)
	D.Place(row, height)
	D.Gap(2 - T.space.sm) -- (Place leaves a paragraph's gap: rows sit closer)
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

-- the rows of a gossip page, in order: to turn in, to accept, in progress, options
local function GossipRows()
	local rows = {}
	local active = C_GossipInfo.GetActiveQuests() or {}
	local available = C_GossipInfo.GetAvailableQuests() or {}

	local function Quest(info, complete)
		local id = info.questID
		local trivial = info.isTrivial or info.isIgnored
		local pick = complete == nil and C_GossipInfo.SelectAvailableQuest or C_GossipInfo.SelectActiveQuest
		rows[#rows + 1] = {
			sig = (complete == nil and "a" or "c") .. id .. (complete and "+" or "-"),
			icon = QuestIcon(complete, info.frequency, info.repeatable),
			text = QuestLabel(info.title, id, info.questLevel, trivial),
			muted = trivial,
			tags = QuestTags(id, info.frequency, info.repeatable),
			onClick = function() pick(id) end,
		}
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
		local title = GetActiveTitle(i)
		local id = GetActiveQuestID(i)
		local trivial = IsActiveQuestTrivial(i)
		rows[#rows + 1] = {
			sig = "c" .. tostring(id) .. i .. (complete and "+" or "-"),
			icon = QuestIcon(complete),
			text = QuestLabel(title, id, nil, trivial),
			muted = trivial,
			tags = QuestTags(id),
			onClick = function() SelectActiveQuest(i) end,
		}
	end

	local completed = {}
	for i = 1, numActive do
		local _, isComplete = GetActiveTitle(i)
		completed[i] = isComplete and true or false
		if isComplete then Active(i, true) end
	end
	for i = 1, numAvailable do
		local trivial, frequency, repeatable, _, id = GetAvailableQuestInfo(i)
		rows[#rows + 1] = {
			sig = "a" .. tostring(id) .. i,
			icon = QuestIcon(nil, frequency, repeatable),
			text = QuestLabel(GetAvailableTitle(i), id, nil, trivial),
			muted = trivial,
			tags = QuestTags(id, frequency, repeatable),
			onClick = function() SelectAvailableQuest(i) end,
		}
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

	D.Open(kind, kind == "gossip" and "npc" or "questnpc")
	D.SetHeader(nil)
	page = {mode = "list", kind = kind, sig = Signature(rows)}
	D.Paragraph(greeting, "Dialogue", "text")

	local choices = {}
	for i, spec in ipairs(rows) do
		local number = i <= MAX_KEYS and i or nil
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
		if area and scroll > 0 then area:SetVerticalScroll(scroll) end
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
D.On("QUEST_LOG_UPDATE", function()
	if pending or page.mode ~= "list" or D.kind ~= page.kind then return end
	pending = true
	C_Timer.After(0.3, function()
		pending = false
		if page.mode ~= "list" or D.kind ~= page.kind or not (D.window and D.window:IsShown()) then return end
		if page.kind == "gossip" then
			local rows = GossipRows()
			if Signature(rows) ~= page.sig then Render("gossip", C_GossipInfo.GetText(), rows, true) end
		else
			local rows = GreetingRows()
			if Signature(rows) ~= page.sig then Render("greeting", GetGreetingText(), rows, true) end
		end
	end)
end)

D.On("GOSSIP_CONFIRM", Confirm)
D.On("GOSSIP_ENTER_CODE", EnterCode)

D.On("GOSSIP_CONFIRM_CANCEL", function()
	CloseGamePopups()
	if D.kind == "gossip" and (page.mode == "confirm" or page.mode == "code") then ShowGossip() end
end)
