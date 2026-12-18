--[[
	Quests:
	  - the quest level before its name, in the color of its difficulty, in the
	    objective tracker and in the quest log;
	  - the XP of the quests ready to hand in (read by Experience.lua);
	  - on a reward choice, the most valuable item at a vendor and the biggest upgrade,
	    marked on the reward buttons and told in the chat (DialogueUI shows its own
	    window, so the chat line is what is always seen).
--]]

local _, F = ...
local ns = F.Hub
local L = ns.L

F.AddStrings({
	-- equipment
	QUEST_ITEM_FOR = "Quest: %s",
	-- automation
	REWARD_VALUE = "most valuable: %s (%s)",
	REWARD_UPGRADE = "best upgrade: %s %s",
}, {
	QUEST_ITEM_FOR = "Missão: %s",
	REWARD_VALUE = "mais valiosa: %s (%s)",
	REWARD_UPGRADE = "melhor melhoria: %s %s",
})

local Quests = ns:NewModule("Quests")

local GetItemInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
local IsSecret = F.IsSecret
local settings


--[[ Levels ]]--

local function QuestLevel(questID)
	local index = C_QuestLog.GetLogIndexForQuestID and C_QuestLog.GetLogIndexForQuestID(questID)
	local info = index and C_QuestLog.GetInfo(index)
	local level = info and info.level
	if type(level) == "number" and level > 0 then
		return level
	end
end

-- "[16] Name", the number in the difficulty color; nil when already tagged or unknown.
-- Forever's quest log already writes "[16] Name" itself, so any leading "[number]"
-- (colored or not) counts as tagged.
local function Tagged(level, text)
	if type(text) ~= "string" or text == "" then return end
	local plain = text:gsub("^%s*|c%x%x%x%x%x%x%x%x", "")
	if plain:find("^%s*%[%d") then return end
	local color = GetQuestDifficultyColor(level)
	return ("|cff%02x%02x%02x[%d]|r %s"):format(color.r * 255, color.g * 255, color.b * 255, level, text)
end

local QUEST_MODULES = {}

local function TagBlock(block)
	if not settings.questLevels or not block then return end
	local module = block.parentModule
	if module and next(QUEST_MODULES) and not QUEST_MODULES[module] then return end
	local questID, header = block.id, block.HeaderText
	if type(questID) ~= "number" or not header then return end
	local level = QuestLevel(questID)
	local text = level and Tagged(level, header:GetText())
	if text then
		header:SetText(text)
	end
end

local function TagLog()
	if not settings.questLevels then return end
	local pool = QuestScrollFrame and QuestScrollFrame.titleFramePool
	if pool and pool.EnumerateActive then
		for button in pool:EnumerateActive() do
			local level = button.questID and QuestLevel(button.questID)
			local fontString = button.Text or (button.GetFontString and button:GetFontString())
			local text = level and fontString and Tagged(level, fontString:GetText())
			if text then
				fontString:SetText(text)
			end
		end
	end
end

-- Older quest log (QuestLogFrame with QuestLogTitleN buttons).
local function TagClassicLog()
	if not settings.questLevels or not GetQuestLogTitle then return end
	for i = 1, QUESTS_DISPLAYED or 0 do
		local button = _G["QuestLogTitle" .. i]
		if button and button:IsShown() then
			local title, level, _, isHeader = GetQuestLogTitle(button:GetID())
			local text = not isHeader and type(level) == "number" and level > 0 and Tagged(level, title)
			if text then
				button:SetText(text)
			end
		end
	end
end

local function HookTracker()
	local tag = ns:Track("quests:tracker", TagBlock) -- /foui mem
	for _, name in ipairs({"QuestObjectiveTracker", "CampaignQuestObjectiveTracker"}) do
		local module = _G[name]
		if module then
			QUEST_MODULES[module] = true
			if module.UpdateSingle then
				hooksecurefunc(module, "UpdateSingle", function(self, quest)
					local questID = quest and quest.GetID and quest:GetID()
					local block = questID and self.GetExistingBlock and self:GetExistingBlock(questID)
					if block then tag(block) end
				end)
			end
		end
	end
	if ObjectiveTrackerBlockMixin and ObjectiveTrackerBlockMixin.SetHeader then
		hooksecurefunc(ObjectiveTrackerBlockMixin, "SetHeader", tag)
	end
	-- older tracker
	if QUEST_TRACKER_MODULE and QUEST_TRACKER_MODULE.SetBlockHeader then
		QUEST_MODULES[QUEST_TRACKER_MODULE] = true
		hooksecurefunc(QUEST_TRACKER_MODULE, "SetBlockHeader", function(_, block) tag(block) end)
	end
	if QuestLogQuests_Update then
		hooksecurefunc("QuestLogQuests_Update", ns:Track("quests:log", TagLog))
	end
	if QuestLog_Update then
		hooksecurefunc("QuestLog_Update", ns:Track("quests:log", TagClassicLog))
	end
end


--[[ XP of the quests ready to hand in (and of the others in the log) ]]--

local readyXP, readyCount, logXP, readyDirty = 0, 0, 0, true

local function IsReady(questID)
	if C_QuestLog.ReadyForTurnIn and C_QuestLog.ReadyForTurnIn(questID) then return true end
	return C_QuestLog.IsComplete and C_QuestLog.IsComplete(questID) or false
end

-- The XP of the quests ready to hand in, how many they are, and the XP of the other quests of
-- the log (the experience bar shows both: Blizzard/StatusBars.lua). Read again after each change
-- of the log.
function Quests:ReadyXP()
	if readyDirty then
		readyDirty = false
		readyXP, readyCount, logXP = 0, 0, 0
		for index = 1, C_QuestLog.GetNumQuestLogEntries() do
			local info = C_QuestLog.GetInfo(index)
			local questID = info and not info.isHeader and info.questID
			if questID and questID > 0 then
				local ok, xp = pcall(GetQuestLogRewardXP, questID)
				xp = ok and F.ReadableNumber(xp) or 0
				if IsReady(questID) then
					readyCount = readyCount + 1
					readyXP = readyXP + xp
				else
					logXP = logXP + xp
				end
			end
		end
	end
	return readyXP, readyCount, logXP
end


--[[ What a quest item is for ]]--

-- Item name (lowercase) -> the quest objectives that ask for it: {title, have, need, done}.
-- Read from the quest log when a tooltip needs it after the log changed.
local itemQuests, itemsDirty = {}, true

local function BuildItemQuests()
	itemsDirty = false
	wipe(itemQuests)
	if not C_QuestLog.GetQuestObjectives then return end
	for index = 1, C_QuestLog.GetNumQuestLogEntries() do
		local info = C_QuestLog.GetInfo(index)
		if info and not info.isHeader and info.questID and F.ReadableText(info.title) then
			local ok, objectives = pcall(C_QuestLog.GetQuestObjectives, info.questID)
			for _, objective in ipairs(ok and type(objectives) == "table" and objectives or {}) do
				local text = objective.text
				if objective.type == "item" and F.ReadableText(text) then
					-- "Linen Cloth: 3/8" (some clients write "3/8 Linen Cloth")
					local name, have, need = text:match("^%s*(.-)%s*:%s*(%d+)%s*/%s*(%d+)")
					if not name then
						have, need, name = text:match("^%s*(%d+)%s*/%s*(%d+)%s+(.-)%s*$")
					end
					if F.ReadableText(name) then
						local key = name:lower()
						itemQuests[key] = itemQuests[key] or {}
						-- the counts the game gives, else those of the text
						local fulfilled, required = objective.numFulfilled, objective.numRequired
						if type(fulfilled) ~= "number" or IsSecret(fulfilled) then fulfilled = tonumber(have) end
						if type(required) ~= "number" or IsSecret(required) then required = tonumber(need) end
						table.insert(itemQuests[key], {title = info.title, have = fulfilled, need = required,
							done = objective.finished and true or false})
					end
				end
			end
		end
	end
end

-- Under the item's tooltip: each quest that asks for it, with the progress.
local function AddItemQuests(tooltip, data)
	if not ns.db.tooltip.questItem or (tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip) then return end
	local id = data and data.id
	if not id or IsSecret(id) then return end
	local name = GetItemInfo(id)
	if not F.ReadableText(name) then return end
	if itemsDirty then BuildItemQuests() end
	local list = itemQuests[name:lower()]
	if not list then return end
	tooltip:AddLine(" ")
	for _, entry in ipairs(list) do
		local r, g, b = 1, 1, 1
		if entry.done then r, g, b = 0.25, 1, 0.25 end
		local progress = entry.need and entry.have and ("%d/%d"):format(entry.have, entry.need) or ""
		tooltip:AddDoubleLine(L.QUEST_ITEM_FOR:format(entry.title), progress, 1, 0.82, 0, r, g, b)
	end
end


--[[ Best reward ]]--

local marks = {} -- reward button -> {Coin, Upgrade}

-- Only buttons the game already made are read: creating one from here (QuestInfo_GetRewardButton)
-- would write into the game's reward frame from addon code.
local function RewardButton(index)
	local frame = QuestInfoFrame and QuestInfoFrame.rewardsFrame or QuestInfoRewardsFrame
	local list = frame and frame.RewardButtons
	return list and list[index] or _G["QuestInfoRewardsFrameQuestInfoItem" .. index]
end

local function Mark(index, value, upgrade)
	local button = RewardButton(index)
	if not button then return end
	local mark = marks[button]
	if not mark then
		mark = {}
		mark.Coin = button:CreateTexture(nil, "OVERLAY", nil, 7)
		mark.Coin:SetTexture(F.media .. "Media\\Dialogue\\coin") -- (the dialogue window's mark)
		mark.Coin:SetSize(14, 14)
		mark.Coin:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
		mark.Upgrade = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
		mark.Upgrade:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", 2, 2)
		mark.Upgrade:SetTextColor(0.2, 1, 0.2)
		marks[button] = mark
	end
	mark.Coin:SetShown(value)
	mark.Upgrade:SetText(upgrade or "")
end

local function ClearMarks()
	for _, mark in pairs(marks) do
		mark.Coin:Hide()
		mark.Upgrade:SetText("")
	end
end

local function UpgradeText(result)
	if result == "new" then return "+" end
	if type(result) == "number" and result >= 0.5 then
		return ("+%d%%"):format(math.floor(result + 0.5))
	end
end

-- an item's upgrade score (ns.Upgrade): 0.5% or more, or 1000 for a slot with nothing in it;
-- and the result itself (for its text)
local function UpgradeScore(link)
	local upgrade = ns.Upgrade
	if not (upgrade and upgrade.Compare) then return end
	local ok, result = pcall(upgrade.Compare, upgrade, link)
	if not ok then return end
	local score = (result == "new" and 1000) or (type(result) == "number" and result) or nil
	if score and score >= 0.5 then return score, result end
end

local LOOT_CURRENCY = 1 -- GetQuestItemInfoLootType of a currency choice (LOOT_LIST_CURRENCY)

-- The best of the quest's reward choices (the reward page, QUEST_COMPLETE): the one worth most at
-- a vendor (price x count) and the biggest upgrade. One rule for the game's quest window (the
-- marks and the chat line below) and for ForeverUI's dialogue window (Blizzard/Dialogue/Rewards.lua,
-- read at run time: the Hub knows nothing of the dialogue). Item data still loading: up to 3 more
-- looks, 0.4 s apart, while valid() (optional) says the page is still the same. Currency choices
-- are left out. done(best) once: nil with fewer than 2 choices, else
--   {count, links = {[index] = link}, value = index, price = copper, upgrade = index,
--    upgradeText = "+N%" or "+"}  (value / price and upgrade / upgradeText nil when none)
function Quests:BestChoices(done, valid, tries)
	if valid and not valid() then return end
	local count = tonumber(GetNumQuestChoices and GetNumQuestChoices()) or 0
	if count < 2 then
		done(nil)
		return
	end
	local best = {count = count, links = {}}
	local bestValue, bestUp, missing = 0, 0, false
	for index = 1, count do
		local lootType = GetQuestItemInfoLootType and tonumber(GetQuestItemInfoLootType("choice", index))
		if lootType ~= LOOT_CURRENCY then
			local link = GetQuestItemLink("choice", index)
			local _, _, amount = GetQuestItemInfo("choice", index)
			best.links[index] = link
			if link then
				local price = select(11, GetItemInfo(link))
				local stack = math.max(1, tonumber(amount) or 0)
				if price == nil then
					missing = true
				elseif price * stack > bestValue then
					bestValue, best.value = price * stack, index
				end
				local score, result = UpgradeScore(link)
				if score and score > bestUp then
					bestUp, best.upgrade, best.upgradeText = score, index, UpgradeText(result)
				end
			else
				missing = true
			end
		end
	end
	if missing and (tries or 0) < 3 then
		C_Timer.After(0.4, function() self:BestChoices(done, valid, (tries or 0) + 1) end)
		return
	end
	best.price = best.value and bestValue
	done(best)
end

local rewardRound = 0 -- a new QUEST_COMPLETE makes the pending retries of the last one stop

local function CheckRewards()
	rewardRound = rewardRound + 1
	local round = rewardRound
	ClearMarks()
	if not settings.bestReward then return end
	Quests:BestChoices(function(best)
		if not best then return end
		for index = 1, best.count do
			local value, upgrade = index == best.value, index == best.upgrade and best.upgradeText or nil
			if value or upgrade then Mark(index, value, upgrade) end
		end
		local parts = {}
		local valueLink, upLink = best.value and best.links[best.value], best.upgrade and best.links[best.upgrade]
		if valueLink then
			parts[#parts + 1] = L.REWARD_VALUE:format(valueLink, GetMoneyString(best.price, true))
		end
		if upLink then
			parts[#parts + 1] = L.REWARD_UPGRADE:format(upLink, best.upgradeText or "")
		end
		if #parts > 0 then
			ns:Print(table.concat(parts, "  ·  "))
		end
	end, function() return round == rewardRound end)
end


--[[ Module ]]--

function Quests:OnInitialize()
	settings = ns.db.qol
end

function Quests:OnLogin()
	HookTracker()
	if TooltipDataProcessor and Enum.TooltipDataType then
		TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, ns:Track("quests:item-tip", AddItemQuests))
	end
	local function Changed()
		readyDirty, itemsDirty = true, true
		ns:Defer("quests-ready", function()
			if ns.Experience and ns.Experience.UpdateText then ns.Experience:UpdateText() end
		end)
	end
	ns:RegisterEvent("QUEST_LOG_UPDATE", Changed)
	ns:RegisterEvent("PLAYER_LEVEL_UP", Changed)
	-- next frame: the game fills the reward buttons on the same event
	ns:RegisterEvent("QUEST_COMPLETE", function() C_Timer.After(0, function() CheckRewards() end) end)
	-- the reward buttons are shared with the other quest panels: the marks go with the window
	local function Leave()
		rewardRound = rewardRound + 1
		ClearMarks()
	end
	for _, event in ipairs({"QUEST_FINISHED", "QUEST_DETAIL", "QUEST_PROGRESS"}) do
		ns:RegisterEvent(event, Leave)
	end
end

-- After an option change: the blocks already drawn are tagged here. Asking the game's
-- tracker to redraw would run it from addon code (and its item buttons are protected).
-- Turned off, the tags go with the tracker's next redraw.
local function TagBlocks(list)
	for _, entry in pairs(list) do
		if type(entry) == "table" then
			if entry.HeaderText then
				TagBlock(entry)
			else
				for _, block in pairs(entry) do
					if type(block) == "table" and block.HeaderText then TagBlock(block) end
				end
			end
		end
	end
end

function Quests:Refresh()
	for module in pairs(QUEST_MODULES) do
		if type(module.usedBlocks) == "table" then TagBlocks(module.usedBlocks) end
	end
	TagLog()
	TagClassicLog()
end
