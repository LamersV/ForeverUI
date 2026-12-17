--[[
	ForeverUI - Dialogue: the Spoken voice-over addon's Play / Skip / Report buttons on our windows

	Spoken reads quests, gossip and books by itself from the game's events, which our windows leave
	alone, so the voices already play. This file only adds the buttons DialogueUI's windows get from
	Spoken: its row (Spoken:CreateDialogueUIRow) on our title bars, left of the close button.

	Skip is wired by Spoken's row itself. Play and Report are wired here, the way DialogueUI's
	bridges wire them (Spoken_Quests/UI/DialogueUIBridge.lua, Spoken_Readables/UI/DialogueUIBook.lua):
		quests  Addon:GetVisibleLine(event) finds the page's line, Addon:InvokeQuestHandler reads it
		        now (manual), Player:QueuedClipFor / Player:Remove stop it. Spoken_Quests keeps these on
		        the VoiceOver table (a global, its private environment); no function of Spoken's
		        public API reads a page, so this is the closest route, guarded at each step.
		books   the global SpokenReadables: SyncTo (read from the first page), StopReading,
		        IsNarrating, ShowReport.
	Without the addon or any of those functions the buttons stay away (Skip alone for quests when
	Play cannot be wired).
--]]

local _, F = ...
local D = F.Dialogue
local T = F.Theme

F.AddStrings({
	DLG_SPOKEN_PLAY = "Listen",
	DLG_SPOKEN_STOP = "Stop",
	DLG_SPOKEN_AUTOPLAY = "Read automatically",
	DLG_SPOKEN_RIGHT_CLICK = "Right-click to switch it.",
	DLG_SPOKEN_ON = "On",
	DLG_SPOKEN_OFF = "Off",
	DLG_SPOKEN_REPORT = "Report a problem with this voice-over",
}, {
	DLG_SPOKEN_PLAY = "Ouvir",
	DLG_SPOKEN_STOP = "Parar",
	DLG_SPOKEN_AUTOPLAY = "Ler automaticamente",
	DLG_SPOKEN_RIGHT_CLICK = "Clique com o botão direito para alternar.",
	DLG_SPOKEN_ON = "Ligado",
	DLG_SPOKEN_OFF = "Desligado",
	DLG_SPOKEN_REPORT = "Reportar um problema com esta narração",
})
local L = F.L

local TICK = 0.2

local function Loaded(name)
	return C_AddOns.IsAddOnLoaded(name)
end

local function HasRow()
	return _G.Spoken and Spoken.CreateDialogueUIRow
end

-- is the head of Spoken's queue this line, and not paused
local function Speaking(fileName)
	local head = Spoken.GetCurrent and Spoken:GetCurrent()
	return head ~= nil and fileName ~= nil and head.fileName == fileName
		and not (Spoken.IsPaused and Spoken:IsPaused())
end

local function SetEnabled(button, on)
	if (button:IsEnabled() and true or false) ~= on then
		if on then button:Enable() else button:Disable() end
	end
end

local function Tip(on)
	return on and L.DLG_SPOKEN_ON or L.DLG_SPOKEN_OFF
end

-- the "right-click to switch it" line under the autoplay one, in the titles' yellow
local function RightClickLine(tip)
	local r, g, b = T.RGBA("title")
	tip:AddLine(L.DLG_SPOKEN_RIGHT_CLICK, r, g, b, true)
end

-- the window's hook: fn every TICK while it is shown, and at once when it shows
local function Drive(window, fn)
	local since = 0
	window:HookScript("OnShow", function() since = TICK; fn() end)
	window:HookScript("OnUpdate", function(_, elapsed)
		since = since + elapsed
		if since >= TICK then
			since = 0
			fn()
		end
	end)
end


--[[ Quests and gossip (Spoken_Quests) ]]--

local EVENTS = {
	gossip = "GOSSIP_SHOW", greeting = "QUEST_GREETING",
	detail = "QUEST_DETAIL", progress = "QUEST_PROGRESS", complete = "QUEST_COMPLETE",
}

local function QuestAddon()
	local voice = _G.VoiceOver
	return voice and voice.Addon, voice and voice.Player
end

local function SetupQuests()
	local window = D.window
	local Addon, Player = QuestAddon()
	if not (window and HasRow() and Loaded("Spoken_Quests") and Addon and Player
		and Addon.GetVisibleLine and Addon.InvokeQuestHandler and Addon.IsPageOn) then
		return false
	end

	local row = Spoken:CreateDialogueUIRow(window, function() return GameTooltip end)
	local line, lineEvent, lineKey, tries = nil, nil, nil, 0

	-- the page's line, looked for again when the page changes (and a few times while none is found)
	local function Look()
		local event = EVENTS[D.kind]
		local key = tostring(D.kind) .. ":" .. tostring(GetQuestID and GetQuestID() or 0)
		if key == lineKey and (line or tries >= 3) then return end
		if key ~= lineKey then tries = 0 end
		lineKey, tries = key, tries + 1
		line, lineEvent = nil, nil
		if event then
			local ok, found = pcall(Addon.GetVisibleLine, Addon, event)
			if ok and found then line, lineEvent = found, event end
		end
	end

	local function Draw()
		local event = EVENTS[D.kind]
		local on = event ~= nil and Addon:IsPageOn(event)
		if not on then
			row.frame:Hide()
			row:HideTips()
			return
		end
		Look()
		row.frame:Show()
		SetEnabled(row.play, line ~= nil)
		local state = line and Speaking(line.fileName) and "stop" or "play"
		if row.play.state ~= state then row.play:SetState(state) end
		SetEnabled(row.skip, Spoken.GetCurrent ~= nil and Spoken:GetCurrent() ~= nil)
		row:Place({row.skip, row.play}, window.fuiClose)
	end

	row:SetTip(row.play, function(tip)
		local speaking = line ~= nil and Speaking(line.fileName)
		tip:SetText(speaking and L.DLG_SPOKEN_STOP or L.DLG_SPOKEN_PLAY)
		if Addon.IsAutoplayOn then
			tip:AddDoubleLine(L.DLG_SPOKEN_AUTOPLAY, Tip(Addon:IsAutoplayOn()), 1, 1, 1)
			RightClickLine(tip)
		end
	end)
	row.play:SetScript("OnClick", function(_, mouse)
		if mouse == "RightButton" then
			if Addon.SetAutoplay and Addon.IsAutoplayOn then Addon:SetAutoplay(not Addon:IsAutoplayOn()) end
		elseif line and Speaking(line.fileName) then
			-- stop: take the page's line out of the queue
			local clip = Player.QueuedClipFor and Player:QueuedClipFor(line)
			if clip and Player.Remove then Player:Remove(clip) end
		elseif line and lineEvent then
			-- read it now, in front of whatever speaks
			Player.playNow = true
			pcall(Addon.InvokeQuestHandler, Addon, lineEvent, "ForeverUI Play button", true)
			Player.playNow = nil
		end
		Draw()
		row:RefreshTip(row.play)
	end)

	window:HookScript("OnHide", function() row:HideTips() end)
	Drive(window, Draw)
	return true
end


--[[ Books (Spoken_Readables) ]]--

local function SetupBook(window)
	local Readables = _G.SpokenReadables
	if not (HasRow() and Loaded("Spoken_Readables") and Readables and Readables.SyncTo
		and Readables.IsNarrating and Readables.PlaceOf and Readables.BookById) then
		return
	end

	-- the open book: its key and its first page (the game stays on the last page it loaded)
	local function OpenBook()
		local pageId = Readables.lastPage
		local key = pageId and Readables:PlaceOf(pageId)
		local entry = key and Readables:BookById(key)
		if not entry then return nil, nil end
		return key, entry.pages[1] or pageId
	end

	-- the page being read, else the first: another readable can be read ahead of this one
	local function ReadingPage(key, first)
		local head = Spoken.GetCurrent and Spoken:GetCurrent()
		if key and head and head.pageId and Readables.IsQueued and Readables:IsQueued(head.pageId)
			and Readables:PlaceOf(head.pageId) == key then
			return head.pageId
		end
		return first
	end

	local row = Spoken:CreateDialogueUIRow(window, function() return GameTooltip end, true)

	local function Draw()
		local key = OpenBook()
		row.frame:SetShown(key ~= nil)
		if not key then
			row:HideTips()
			return
		end
		local hidden = Spoken.AreReportButtonsHidden and Spoken:AreReportButtonsHidden()
		row.report:SetShown(Readables.ShowReport ~= nil and not hidden)
		local state = Readables:IsNarrating(key) and "stop" or "play"
		if row.play.state ~= state then row.play:SetState(state) end
		SetEnabled(row.skip, Spoken.GetCurrent ~= nil and Spoken:GetCurrent() ~= nil)
		local list = {}
		if row.report:IsShown() then list[#list + 1] = row.report end
		list[#list + 1] = row.skip
		list[#list + 1] = row.play
		row:Place(list, window.fuiClose)
	end

	row:SetTip(row.play, function(tip)
		local key = OpenBook()
		tip:SetText(key and Readables:IsNarrating(key) and L.DLG_SPOKEN_STOP or L.DLG_SPOKEN_PLAY)
		local settings = _G.SpokenReadablesSettings
		if settings then
			tip:AddDoubleLine(L.DLG_SPOKEN_AUTOPLAY, Tip(settings.autoplay), 1, 1, 1)
			RightClickLine(tip)
		end
	end)
	row.play:SetScript("OnClick", function(_, mouse)
		if mouse == "RightButton" then
			local settings = _G.SpokenReadablesSettings
			if settings then settings.autoplay = not settings.autoplay end
		else
			local key, first = OpenBook()
			if key and Readables:IsNarrating(key) then
				if Readables.StopReading then Readables:StopReading(key) end
			elseif first then
				-- read the book from its first page
				Readables:SyncTo(first, nil, true)
			end
		end
		Draw()
		row:RefreshTip(row.play)
	end)
	row.report:SetScript("OnClick", function()
		local pageId = ReadingPage(OpenBook())
		if pageId and Readables.ShowReport then Readables:ShowReport(pageId) end
	end)
	row:SetTip(row.report, function(tip) tip:SetText(L.DLG_SPOKEN_REPORT) end)

	window:HookScript("OnHide", function() row:HideTips() end)
	Drive(window, Draw)
end

D.OnBookBuilt(SetupBook)

-- the quest window is built by its first page: the row on the first Open that finds Spoken loaded
local questsDone = false
hooksecurefunc(D, "Open", function()
	if questsDone then return end
	questsDone = SetupQuests()
end)
