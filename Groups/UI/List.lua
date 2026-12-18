--[[
	ForeverGroups: results list (left side of the window)

	Rows are Blizzard's own search entries (LFGBrowseSearchEntryTemplate), for
	Blizzard's role/member display and tooltip, dressed in the theme's fonts, colours
	and row highlight (gold under the mouse). Their own scripts are replaced: the
	default ones talk to Blizzard's browse panel, which is not ours.

	Nothing is rebuilt while the window is closed: a finished search, a changed
	sort or a reported listing only marks the list as stale.
--]]

local _, F = ...
local ns = F.Groups

F.AddStrings({
	-- list
	SEARCHING = "Searching...",
	NO_SEARCH_YET = "Choose a category and click Search.",
	NO_RESULTS = "No groups or players found with these filters.",
	SEARCH_FAILED = "Search failed. Wait a moment and try again.",
	SEARCH_REPLACED = "The game's group finder searched for something else. Search again to see yours.",
	GROUPS = "Groups",
	PLAYERS = "Players",
	ACTIVITY_COUNT = "%d activities",
	ASK_TO_JOIN = "Ask to join (whisper the leader)",
	RELATION_GUILD = "Guild member",
	RELATION_FRIEND = "Friend",
	FOOTER_COUNTS = "%d groups, %d players",
	FOOTER_TIME = "searched at %s",
}, {
	SEARCHING = "Buscando...",
	NO_SEARCH_YET = "Escolha uma categoria e clique em Buscar.",
	NO_RESULTS = "Nenhum grupo ou jogador encontrado com esses filtros.",
	SEARCH_FAILED = "A busca falhou. Aguarde um pouco e tente de novo.",
	SEARCH_REPLACED = "O localizador do jogo fez outra busca. Busque de novo para ver a sua.",
	GROUPS = "Grupos",
	PLAYERS = "Jogadores",
	ACTIVITY_COUNT = "%d atividades",
	ASK_TO_JOIN = "Pedir para entrar (sussurra o líder)",
	RELATION_GUILD = "Membro da guilda",
	RELATION_FRIEND = "Amigo",
	FOOTER_COUNTS = "%d grupos, %d jogadores",
	FOOTER_TIME = "busca às %s",
})

local T = F.Theme
local Skin = T.Skin
local UI = F.UI
local L, Data
local Readable, canaccess, ReadableTable = ns.Readable, ns.canaccess, ns.ReadableTable
-- the parts of the game's data display (LFGBrowseGroupDataDisplayTemplate) one of them shows
local DISPLAY_PARTS = {"Solo", "RoleCount", "Enumerate", "PlayerCount", "Comment", "DelistButton"}

local List = {}
ns.List = List

local ROW_TEMPLATE = "LFGBrowseSearchEntryTemplate"
local DIVIDER_TEMPLATE = "LFGBrowseSearchEntryGroupingTemplate"
local INVITE_ICON = "plus" -- a theme icon
-- Our painted icons, borrowed from other parts until the finder's own sheet exists
-- (temp/prompts/icons/85-groupfinder-marks.md): the dialogue's speech bubble, the guild's
-- micro button and the friends tab.
local ASK_ICON = F.media .. "Media\\Dialogue\\gossip_talk"
local RELATION_ICON = {guild = F.media .. "Media\\Micro\\micro_guild", friend = F.media .. "Media\\Tabs\\social_friends"}
ns.RELATION_ICON = RELATION_ICON -- (the whispers' list shows the same marks)


--[[ Row contents ]]--

local function CanAct(row, info)
	return not row.isDelisted and not row.hasSelf and canaccess(info.leaderName)
end

local function UpdateButtons(row, info, isSolo)
	local invite, ask = row.FGInvite, row.FGAsk
	invite.action, ask.action = nil, nil
	ns.PaintActionButton(invite)
	ns.PaintActionButton(ask)
	if not CanAct(row, info) then
		invite:Hide()
		ask:Hide()
		row.DataDisplay:SetPoint("RIGHT", row, "RIGHT", -4, -1)
		return
	end
	local leader = info.leaderName

	-- Blizzard decides what "invite" means here (invite a player, or ask the group's leader)
	local _, inviteFunc = LFGBrowseUtil_GetInviteActionForResult(row.resultID)
	if inviteFunc then
		invite.action = function()
			inviteFunc()
			ns.Whisper(leader, Data:BuildInviteMessage(leader))
		end
	end
	invite:SetShown(inviteFunc ~= nil)

	-- groups only: whisper the leader the "ask to join" message (or open a whisper)
	if isSolo then
		ask:Hide()
	else
		ask.action = function()
			local message = Data:BuildAskMessage(leader)
			if not message then
				ChatFrameUtil.SendTell(leader)
				return false
			end
			ns.Whisper(leader, message)
		end
		ask:Show()
	end
	-- right to left: invite, ask, then Blizzard's role/member display
	ask:ClearAllPoints()
	if invite:IsShown() then
		ask:SetPoint("RIGHT", invite, "LEFT", -2, 0)
	else
		ask:SetPoint("RIGHT", row, "RIGHT", -4, 0)
	end
	local last = ask:IsShown() and ask or invite:IsShown() and invite
	if last then
		row.DataDisplay:SetPoint("RIGHT", last, "LEFT", -2, -1)
	else
		row.DataDisplay:SetPoint("RIGHT", row, "RIGHT", -4, -1)
	end
end

local function LayOutName(row, isSolo, member, relation)
	row.PartyIcon:SetShown(not isSolo)
	local icon = row.FGRelation
	local file = relation and RELATION_ICON[relation]
	local anchor, x, y
	if isSolo then
		anchor, x, y = "TOPLEFT", row.NameSoloOffsetX or 0, row.NameSoloOffsetY or 0
	else
		anchor, x, y = "TOPRIGHT", row.NameGroupOffsetX or 0, row.NameGroupOffsetY or 0
	end
	row.Name:ClearAllPoints()
	if file then
		icon.Icon:SetTexture(file)
		icon.relation = relation
		icon:ClearAllPoints()
		icon:SetPoint("TOPLEFT", row.PartyIcon, anchor, x, y)
		icon:Show()
		row.Name:SetPoint("TOPLEFT", icon, "TOPRIGHT", 2, 0)
	else
		icon:Hide()
		row.Name:SetPoint("TOPLEFT", row.PartyIcon, anchor, x, y)
	end

	if not isSolo then
		row.ClassIcon:Hide()
		row.Level:Hide()
		row.NewPlayerFriendlyIcon:SetPoint("LEFT", row.Name, "RIGHT", 2, 0)
		return file and 18 or 0
	end
	row.NewPlayerFriendlyIcon:SetPoint("LEFT", row.ClassIcon, "RIGHT", 2, 0)
	local classIcon = member and ns.ClassIcon(member.classFilename)
	local level = member and member.level
	if not classIcon or not level then -- (a test, not a comparison: allowed on a secret number)
		row.ClassIcon:Hide()
		row.Level:Hide()
	else
		row.ClassIcon:SetTexture(classIcon)
		row.ClassIcon:SetTexCoord(0, 1, 0, 1)
		row.ClassIcon:Show()
		if canaccess(level) then
			row.Level:SetFormattedText("%s %s", L.LEVEL_ABBR, level)
		else
			row.Level:SetText(level)
		end
		row.Level:Show()
	end
	return file and 18 or 0
end

-- "|| Zone || Playstyle" after the activity name.
local function UpdateExtras(row, info, isSolo, member)
	local zone, style = row.FGZone, row.FGStyle
	local area = isSolo and member and member.areaName
	if area and (not canaccess(area) or area ~= "") then
		zone:SetText(canaccess(area) and ("|| " .. area) or area)
		zone:Show()
	else
		zone:Hide()
	end
	style:ClearAllPoints()
	style:SetPoint("BOTTOMLEFT", zone:IsShown() and zone or row.ActivityName, "BOTTOMRIGHT", 4, 0)
	local word = Data:PlaystyleName(Readable(info.generalPlaystyle, nil))
	if word ~= "" then
		style:SetText("|| " .. word)
		style:Show()
	else
		style:Hide()
	end
end

local function Colorize(row, info, isDelisted)
	local leader = C_LFGList.GetSearchResultLeaderInfo and ReadableTable(C_LFGList.GetSearchResultLeaderInfo(row.resultID))
	local color = leader and ns.ClassColor(leader.classFilename)
	if isDelisted then
		row.Name:SetTextColor(T.RGBA("textDisabled"))
	elseif color then
		row.Name:SetTextColor(color.r, color.g, color.b)
	else
		row.Name:SetTextColor(T.RGBA("title"))
	end
	local dim = isDelisted and "textDisabled" or "textMuted"
	for _, region in ipairs({row.Level, row.ActivityName, row.FGZone, row.FGStyle}) do
		region:SetTextColor(T.RGBA(dim))
	end
	row.ClassIcon:SetDesaturated(isDelisted)
	row.NewPlayerFriendlyIcon:SetDesaturated(isDelisted)
end

-- A listing the game hides from addons (its whole table secret, in the chat lockdown): not even
-- the leader's name can be read, so the row only says so, with nothing to act on.
local function UpdateHiddenRow(row)
	row.isDelisted, row.hasSelf = false, false
	LayOutName(row, false, nil, nil)
	row.Name:SetWidth(0)
	row.Name:SetText(UNKNOWN or "?")
	row.Name:SetTextColor(T.RGBA("textDisabled"))
	row.ActivityName:SetText("")
	row.NewPlayerFriendlyIcon:Hide()
	row.FGZone:Hide()
	row.FGStyle:Hide()
	row.FGInvite:Hide()
	row.FGAsk:Hide()
	local display = row.DataDisplay
	display:SetPoint("RIGHT", row, "RIGHT", -4, -1)
	for _, key in ipairs(DISPLAY_PARTS) do
		if display[key] then display[key]:Hide() end
	end
end

local function UpdateRow(row, node)
	local raw = C_LFGList.GetSearchResultInfo(node.resultID)
	local info = ReadableTable(raw)
	row.resultID = node.resultID
	row.unreadable = nil
	if not info then
		if F.IsSecret(raw) or type(raw) == "table" then
			row:Show()
			row.unreadable = true
			UpdateHiddenRow(row)
		else
			row:Hide()
		end
		return
	end
	row:Show()
	row.isDelisted = Readable(info.isDelisted, false) == true
	row.hasSelf = Readable(info.hasSelf, false) == true
	local members = Readable(info.numMembers, nil)
	local isSolo = members ~= nil and members <= 1
	local member = isSolo and ReadableTable(C_LFGList.GetSearchResultPlayerInfo(node.resultID, 1)) or nil

	local relationWidth = LayOutName(row, isSolo, member, node.relation)
	row.Name:SetWidth(0)
	row.Name:SetText(info.leaderName)
	local maxWidth = (row.NameMaxWidth or 150) - relationWidth
	local width = row.Name:GetWidth()
	if not canaccess(width) or width > maxWidth then
		row.Name:SetWidth(maxWidth)
	end

	local activityIDs = ReadableTable(info.activityIDs) or {}
	if #activityIDs == 1 then
		row.ActivityName:SetText(Data:ActivityName(C_LFGList.GetActivityInfoTable(activityIDs[1])))
	elseif #activityIDs > 1 then
		row.ActivityName:SetFormattedText(L.ACTIVITY_COUNT, #activityIDs)
	else
		row.ActivityName:SetText("") -- (none we can read: not "0 activities")
	end
	row.NewPlayerFriendlyIcon:SetShown(Readable(info.newPlayerFriendly, false) == true)
	UpdateExtras(row, info, isSolo, member)
	Colorize(row, info, row.isDelisted)
	UpdateButtons(row, info, isSolo)

	-- The game's helper runs in our (tainted) call: it only gets values it may test. Without a
	-- display type it returns before hiding the last result's parts: hidden here (a recycled row).
	local display = row.DataDisplay
	local displayType, maxPlayers = LFGBrowseUtil_GetBestDisplayTypeForActivityIDs(activityIDs)
	if not displayType then
		for _, key in ipairs(DISPLAY_PARTS) do
			if display[key] then display[key]:Hide() end
		end
		return
	end
	local counts = ReadableTable(C_LFGList.GetSearchResultMemberCounts(node.resultID))
	local roles = member and ReadableTable(member.lfgRoles)
	if type(roles) == "table" then
		roles = {tank = Readable(roles.tank, false) == true, healer = Readable(roles.healer, false) == true,
			dps = Readable(roles.dps, false) == true}
	end
	LFGBrowseGroupDataDisplay_Update(display, displayType, maxPlayers, counts, row.isDelisted, isSolo,
		roles, Readable(info.comment, ""), row.hasSelf)
end


--[[ Row setup (once per recycled frame) ]]--

local function HideTooltips()
	if LFGBrowseSearchEntryTooltip then LFGBrowseSearchEntryTooltip:Hide() end
	GameTooltip:Hide()
end

-- The fields the game's tooltip tests or compares with no guard (an error when one is secret).
local TOOLTIP_FIELDS = {"comment", "numMembers", "isDelisted", "newPlayerFriendly", "leaderName", "name"}

local function TooltipReadable(info)
	for _, key in ipairs(TOOLTIP_FIELDS) do
		if not canaccess(info[key]) then return false end
	end
	return true
end

local function ShowRowTooltip(row)
	local info = row.resultID and ReadableTable(C_LFGList.GetSearchResultInfo(row.resultID))
	if not info then return end
	if LFGBrowseSearchEntryTooltip and TooltipReadable(info) then
		LFGBrowseSearchEntryTooltip_UpdateAndShow(LFGBrowseSearchEntryTooltip, row.resultID)
		LFGBrowseSearchEntryTooltip:ClearAllPoints()
		LFGBrowseSearchEntryTooltip:SetPoint("TOPLEFT", row, "TOPRIGHT", 8, 38)
	elseif info.leaderName then -- (may be secret: a test, not a comparison)
		GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
		GameTooltip:SetText(info.leaderName)
		GameTooltip:Show()
	end
end

local function SetUpRow(row)
	if row.FGReady then return end
	row.FGReady = true
	row:UnregisterAllEvents()
	row:SetScript("OnEvent", nil)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row:SetScript("OnClick", function(self, button)
		if self.isDelisted or self.hasSelf or self.unreadable then return end
		T.Play("click")
		if button == "RightButton" then
			if LFGBrowseFrame and LFGBrowseFrame.CreateSearchEntryMenu then
				LFGBrowseFrame:CreateSearchEntryMenu(self) -- Blizzard's menu: whisper, report...
			end
		elseif IsShiftKeyDown() then
			local info = ReadableTable(C_LFGList.GetSearchResultInfo(self.resultID))
			if info and canaccess(info.leaderName) then
				ChatFrameUtil.SendTell(info.leaderName)
			end
		end
	end)
	-- the theme's row highlight instead of Blizzard's blue bar (above any art of the template)
	if row.Highlight then row.Highlight:SetAlpha(0) end
	Skin.Box(row, "row")
	row.fuiFill:SetDrawLayer("BACKGROUND", 7)
	row:SetScript("OnEnter", function(self)
		Skin.SetState(self, "hover")
		ShowRowTooltip(self)
	end)
	row:SetScript("OnLeave", function(self)
		Skin.SetState(self, "normal")
		HideTooltips()
	end)
	row.Name:SetFontObject(T.font.Body)
	row.Level:SetFontObject(T.font.Small)
	row.ActivityName:SetFontObject(T.font.Small)

	row.FGInvite = ns.ActionButton(row, INVITE_ICON, L.INVITE)
	row.FGInvite:SetPoint("RIGHT", row, "RIGHT", -4, 0)
	row.FGAsk = ns.ActionButton(row, ASK_ICON, L.ASK_TO_JOIN)

	local relation = CreateFrame("Frame", nil, row)
	relation:SetSize(16, 16)
	relation.Icon = relation:CreateTexture(nil, "ARTWORK")
	relation.Icon:SetAllPoints()
	relation:SetScript("OnEnter", function(self)
		ns.ShowTooltip(self, self.relation == "guild" and L.RELATION_GUILD or L.RELATION_FRIEND)
	end)
	relation:SetScript("OnLeave", GameTooltip_Hide)
	relation:Hide()
	row.FGRelation = relation

	for _, key in ipairs({"FGZone", "FGStyle"}) do
		local text = T.Text(row, "Small", "ARTWORK")
		text:SetHeight(15)
		text:SetMaxLines(1)
		row[key] = text
	end
	row.FGZone:SetPoint("BOTTOMLEFT", row.ActivityName, "BOTTOMRIGHT", 4, 0)
	if row.DataDisplay then
		-- (up to the template's data column: the list is narrower beside the side rail)
		row.FGZone:SetPoint("RIGHT", row.DataDisplay, "LEFT", -4, 0)
	else
		row.FGZone:SetWidth(180)
	end
end


-- The "Groups" / "Players" divider: a gold heading with +/- and a rule, like a section.
local function SetUpDivider(frame)
	if frame.FGReady then return end
	frame.FGReady = true
	for _, region in ipairs({frame:GetRegions()}) do
		if region:IsObjectType("Texture") then region:SetAlpha(0) end -- (Blizzard's art)
	end
	-- (its +/- may be child frames rather than textures)
	if frame.ExpandIcon then frame.ExpandIcon:SetAlpha(0) end
	if frame.CollapseIcon then frame.CollapseIcon:SetAlpha(0) end
	Skin.Box(frame, "row")
	frame:SetScript("OnEnter", function(self) Skin.SetState(self, "hover") end)
	frame:SetScript("OnLeave", function(self) Skin.SetState(self, "normal") end)
	local icon = Skin.Glyph(frame, "minus", 12, "OVERLAY", nil, "title")
	icon:SetPoint("LEFT", T.space.sm, 0)
	frame.FGIcon = icon
	local label = frame.CategoryLabel
	label:SetFontObject(T.font.Heading)
	label:ClearAllPoints()
	label:SetPoint("LEFT", icon, "RIGHT", T.space.xs + 2, 0)
	local rule = Skin.Line(frame, "rimSoft")
	rule:SetPoint("LEFT", label, "RIGHT", T.space.sm, 0)
	rule:SetPoint("RIGHT", -T.space.sm, 0)
end


--[[ Panel ]]--

local panel, provider
local collapsed = {group = false, solo = false}
local stale, query, lastSearch = true, nil, nil

local function SetNotice(text)
	panel.Notice:SetText(text or "")
	panel.Notice:SetShown(text ~= nil)
end

local function Footer(result)
	if not panel.Footer then return end
	local text = L.FOOTER_COUNTS:format(#result.groups, #result.solos)
	if lastSearch then
		text = text .. "  ·  " .. L.FOOTER_TIME:format(date("%H:%M", lastSearch))
	end
	panel.Footer:SetText(text)
end

function List:Refresh()
	if not panel or not panel:IsVisible() then
		stale = true
		return
	end
	stale = false
	if Data.searching then return end
	if Data.foreign then
		provider = nil
		panel.ScrollBox:SetDataProvider(CreateTreeDataProvider())
		SetNotice(L.SEARCH_REPLACED)
		return
	end
	if not Data:EnsureFinder() then
		SetNotice(L.FINDER_COMBAT)
		return
	end

	local result = Data:Build(Data.filters, query)
	provider = CreateTreeDataProvider()
	local function AddDivider(kind, nodes)
		if #nodes == 0 then return end
		local tree = provider:Insert({divider = kind})
		for _, node in ipairs(nodes) do tree:Insert(node) end
		tree:SetCollapsed(collapsed[kind], TreeDataProviderConstants.RetainChildCollapse,
			TreeDataProviderConstants.SkipInvalidation)
	end
	AddDivider("group", result.groups)
	AddDivider("solo", result.solos)
	for _, node in ipairs(result.unknown) do provider:Insert(node) end

	panel.ScrollBox:SetDataProvider(provider, ScrollBoxConstants.RetainScrollPosition)
	if provider:IsEmpty() then
		SetNotice(Data.searchFailed and L.SEARCH_FAILED or (lastSearch and L.NO_RESULTS or L.NO_SEARCH_YET))
	else
		SetNotice(nil)
	end
	Footer(result)
end

-- Redraw one listing in place (a late leader name, a delisting). The event comes once per
-- result after each search: the visitor is made once, not a closure per event.
local wantedResult
local function VisitRow(frame, elementData)
	local node = elementData and elementData.data
	if node and node.resultID == wantedResult then
		UpdateRow(frame, node)
		return true
	end
end

local function UpdateResult(resultID)
	if not panel or not panel:IsVisible() or not panel.ScrollBox:GetDataProvider() then return end
	wantedResult = resultID
	panel.ScrollBox:ForEachFrame(VisitRow)
	wantedResult = nil
end

function List:SetQuery(text)
	query = text
	ns:Defer("list-query", function() List:Refresh() end, 0.15)
end

function List:Create(parent)
	L, Data = ns.L, ns.Data
	panel = CreateFrame("Frame", nil, parent)
	Skin.Box(panel, "card")
	local box, bar, notice = UI.ScrollBox(panel)
	panel.ScrollBox, panel.ScrollBar, panel.Notice = box, bar, notice

	local spinner = CreateFrame("Frame", nil, panel, "LoadingSpinnerTemplate")
	spinner:SetPoint("CENTER")
	spinner:Hide()
	local label = UI.Label(spinner, L.SEARCHING, "Title")
	label:SetPoint("BOTTOM", spinner, "TOP", 0, T.space.xs)
	panel.Spinner = spinner

	local view = CreateScrollBoxListTreeListView(0, 0, 0, 0, 0, 0)
	view:SetElementFactory(function(factory, elementData)
		local data = elementData.data
		if data.divider then
			factory(DIVIDER_TEMPLATE, function(frame, node)
				SetUpDivider(frame)
				frame.CategoryLabel:SetText(data.divider == "solo" and L.PLAYERS or L.GROUPS)
				frame.CategoryLabel:Show()
				frame.FGIcon:SetTexture(T.Texture(node:IsCollapsed() and "plus" or "minus"))
				frame:SetScript("OnClick", function()
					T.Play("click")
					collapsed[data.divider] = node:ToggleCollapsed()
					panel.ScrollBox:SetDataProvider(provider, ScrollBoxConstants.RetainScrollPosition)
				end)
			end)
		else
			factory(ROW_TEMPLATE, function(frame)
				SetUpRow(frame)
				UpdateRow(frame, data)
			end)
		end
	end)
	UI.SetScrollView(box, bar, view)

	panel:HookScript("OnShow", function()
		if Data.searching then return end
		if stale then
			List:Refresh()
		elseif provider then
			-- rows were not redrawn while hidden
			panel.ScrollBox:SetDataProvider(provider, ScrollBoxConstants.RetainScrollPosition)
		end
	end)

	ns:On("SearchStarted", function()
		SetNotice(nil)
		spinner:Show()
		provider = nil
		panel.ScrollBox:SetDataProvider(CreateTreeDataProvider())
	end)
	ns:On("SearchFinished", function(failed)
		spinner:Hide()
		if not failed then lastSearch = time() end
		List:Refresh()
	end)
	ns:On("ResultUpdated", UpdateResult)
	ns:On("ResultsChanged", function() List:Refresh() end)
	ns:On("SortChanged", function() List:Refresh() end)

	SetNotice(L.NO_SEARCH_YET)
	return panel
end
