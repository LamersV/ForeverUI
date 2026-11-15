--[[
	Errors - window and notifications
	The window is only built the first time it is opened.
--]]

local _, F = ...
local ns = F.Hub
local L = ns.L
local W = ns.Widgets
local Errors = ns.Errors

local Window = ns:NewModule("ErrorWindow")

local filter = "current"
local addonFilter -- nil: every addon; false: the game's own code; else that addon's name
local list, index = {}, 0
local frame
local linked = setmetatable({}, {__mode = "v"}) -- chat link id -> error


--[[ Formatting ]]--

local function Clean(text)
	text = text:gsub("Interface[/\\]AddOns[/\\]", "")
	return (text:gsub("|", "||"))
end

local function Colorize(text)
	text = text:gsub("([%w_%-%.!/\\]+%.lua)(%]?):(%d+)", "|cffffd200%1|r%2:|cff80ff80%3|r")
	return text
end

local function Format(err, colored)
	local header = Clean(err.message)
	local meta = ("%s  ·  %s"):format(date("%d/%m %H:%M:%S", err.time), L.ERROR_COUNTER:format(err.count))
	local stack = err.stack and Clean(err.stack)
	local locals = ns.db.errors.showLocals and err.locals and Clean(err.locals)

	if colored then
		header = "|cffff7070" .. Colorize(header) .. "|r"
		meta = "|cff999999" .. meta .. "|r"
		stack = stack and "|cffc8c8c8" .. Colorize(stack) .. "|r"
		locals = locals and "|cff7fb2ff" .. L.LOCALS .. ":|r\n|cffb0b0b0" .. locals .. "|r"
	elseif locals then
		locals = L.LOCALS .. ":\n" .. locals
	end

	local text = header .. "\n" .. meta
	if stack then
		text = text .. "\n\n" .. stack
	end
	if locals then
		text = text .. "\n\n" .. locals
	end
	return text
end


--[[ Window ]]--

local function Refresh()
	if not frame or not frame:IsShown() then return end

	local err = list[index]
	frame.colored = err and Format(err, true) or L.ERROR_NONE
	frame.plain = err and Format(err, false) or ""
	-- the same error again (its count went up): the text is kept where the reader is, and
	-- left alone while it is being selected for copying
	local changed = err ~= frame.shownErr
	frame.shownErr = err
	if changed then
		frame.Text:SetText(frame.Text:HasFocus() and frame.plain or frame.colored)
		frame.Text:SetCursorPosition(0)
		frame.Scroll:SetVerticalScroll(0)
	elseif not frame.Text:HasFocus() then
		local scroll = frame.Scroll:GetVerticalScroll()
		frame.Text:SetText(frame.colored)
		frame.Scroll:SetVerticalScroll(scroll)
	end

	frame.Index:SetText(#list > 0 and L.ERROR_INDEX:format(index, #list) or "")
	frame.Prev:SetEnabled(index > 1)
	frame.Next:SetEnabled(index < #list)
	for key, tab in pairs(frame.Tabs) do
		tab:SetEnabled(key ~= filter)
	end
	frame.Addon:SetText(L.ERR_ADDON_FILTER:format(addonFilter == nil and L.ERR_ADDON_ALL
		or addonFilter == false and L.ERR_ADDON_GAME or addonFilter))
	frame.Ignore:SetEnabled(err ~= nil)
	local counts = ns:Plural("ERRORS_COUNT", Errors:CountSession()) .. " · " .. L.ERRORS_TOTAL:format(Errors:CountAll())
	W.SetTitle(frame, ("%s%s|r %s  |cffaaaaaa(%s)|r"):format(ns.color, ns.name, L.ERRORS_TITLE, counts))
end

local function Reload(jumpToEnd)
	list = Errors:GetErrors(filter, addonFilter)
	if jumpToEnd or index > #list or index < 1 then
		index = #list
	end
	Refresh()
end

local function Build()
	frame = W.CreateWindow("ForeverHubErrorFrame", UIParent, ns.db.positions, true)
	frame:SetSize(620, 440)
	frame:RestorePosition("CENTER", 0, 60)

	-- session filter tabs
	frame.Tabs = {}
	local tabs = {{"current", L.SESSION_CURRENT}, {"previous", L.SESSION_PREVIOUS}, {"all", L.SESSION_ALL}}
	local anchor
	for _, info in ipairs(tabs) do
		local tab = W.CreateButton(frame, info[2], 90, function()
			filter = info[1]
			Reload(true)
		end)
		if anchor then
			tab:SetPoint("LEFT", anchor, "RIGHT", 4, 0)
		else
			tab:SetPoint("TOPLEFT", 14, -30)
		end
		frame.Tabs[info[1]] = tab
		anchor = tab
	end

	-- one addon only: a menu of the addons with errors in the session shown, with their count
	frame.Addon = W.CreateButton(frame, "", 150, function(self)
		if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
		local counts, names = {}, {}
		for _, err in ipairs(Errors:GetErrors(filter)) do
			local name = Errors:AddonOf(err) or false
			if not counts[name] then names[#names + 1] = name end
			counts[name] = (counts[name] or 0) + 1
		end
		table.sort(names, function(a, b)
			if a == false or b == false then return b == false and a ~= false end
			return a:lower() < b:lower()
		end)
		MenuUtil.CreateContextMenu(self, function(_, root)
			root:CreateRadio(L.ERR_ADDON_ALL, function() return addonFilter == nil end,
				function() addonFilter = nil; Reload(true) end)
			for _, name in ipairs(names) do
				local label = ("%s  |cff999999(%d)|r"):format(name == false and L.ERR_ADDON_GAME or name, counts[name])
				root:CreateRadio(label, function() return addonFilter == name end,
					function() addonFilter = name; Reload(true) end)
			end
		end)
	end)
	frame.Addon:SetPoint("LEFT", anchor, "RIGHT", 10, 0)

	local locals = W.CreateCheck(frame, L.LOCALS,
		function() return ns.db.errors.showLocals end,
		function(value) ns.db.errors.showLocals = value; Refresh() end)
	locals:SetPoint("TOPRIGHT", -70, -28)

	-- text area: the edit box itself is the scroll child, with an explicit width, so
	-- it grows with its text (a wrapper frame stays 1px tall and clips everything)
	local scroll = W.CreateWithTemplates("ScrollFrame", nil, frame, "ScrollFrameTemplate", "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", 14, -60)
	scroll:SetPoint("BOTTOMRIGHT", -32, 42)
	frame.Scroll = scroll

	local text = CreateFrame("EditBox", nil, scroll)
	scroll:SetScrollChild(text)
	text:SetMultiLine(true)
	text:SetAutoFocus(false)
	text:SetMaxLetters(0)
	text:EnableMouse(true)
	text:SetFontObject(GameFontHighlightSmall)
	text:SetTextColor(1, 1, 1, 1)
	text:SetWidth(frame:GetWidth() - 46)
	text:SetTextInsets(2, 2, 2, 2)
	scroll:HookScript("OnSizeChanged", function(_, width)
		if width and width > 0 then
			text:SetWidth(width)
		end
	end)
	text:SetScript("OnEscapePressed", text.ClearFocus)
	text:SetScript("OnTextChanged", function(self, userInput)
		if userInput then
			self:SetText(frame.plain) -- read-only
			self:HighlightText()
		end
	end)
	text:SetScript("OnEditFocusGained", function(self)
		self:SetText(frame.plain)
		self:HighlightText()
	end)
	text:SetScript("OnEditFocusLost", function(self)
		self:HighlightText(0, 0)
		self:SetText(frame.colored)
	end)
	W.AttachTooltip(text, L.CLICK_TO_COPY)
	text.tooltipAnchor = "ANCHOR_CURSOR"
	frame.Text = text

	-- bottom bar
	frame.Prev = W.CreateButton(frame, "<", 40, function()
		index = index - 1
		Refresh()
	end)
	frame.Prev:SetPoint("BOTTOMLEFT", 14, 12)

	frame.Next = W.CreateButton(frame, ">", 40, function()
		index = index + 1
		Refresh()
	end)
	frame.Next:SetPoint("LEFT", frame.Prev, "RIGHT", 4, 0)

	frame.Index = frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
	frame.Index:SetPoint("LEFT", frame.Next, "RIGHT", 12, 0)

	local clear = W.CreateButton(frame, L.CLEAR, 90, function()
		Errors:Clear()
		ns:Print(L.ERRORS_CLEARED)
	end)
	clear:SetPoint("BOTTOMRIGHT", -14, 12)

	-- copy as plain text in a separate window, already selected for Ctrl+C
	local copyAll = W.CreateButton(frame, L.ERR_COPY_ALL, 110, function()
		local texts = {}
		for i, err in ipairs(list) do
			texts[i] = Format(err, false)
		end
		if #texts > 0 then
			ns.Chat:OpenCopy(ns:Plural("ERR_COPY_TITLE", #texts), table.concat(texts, "\n\n----------\n\n"))
		end
	end)
	copyAll:SetPoint("RIGHT", clear, "LEFT", -6, 0)

	local copy = W.CreateButton(frame, L.ERR_COPY, 90, function()
		local err = list[index]
		if err then
			ns.Chat:OpenCopy(ns:Plural("ERR_COPY_TITLE", 1), Format(err, false))
		end
	end)
	copy:SetPoint("RIGHT", copyAll, "LEFT", -6, 0)

	-- a known error that is not worth seeing again
	frame.Ignore = W.CreateButton(frame, L.ERR_IGNORE, 90, function()
		local err = list[index]
		if err then
			Errors:Ignore(err)
			ns:Print(L.ERR_IGNORED)
		end
	end)
	frame.Ignore:SetPoint("RIGHT", copy, "LEFT", -6, 0)
	frame.Ignore:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_TOP")
		GameTooltip:SetText(L.ERR_IGNORE, 1, 1, 1)
		GameTooltip:AddLine(L.ERR_IGNORE_TIP:format(Errors:CountIgnored()), nil, nil, nil, true)
		GameTooltip:Show()
	end)
	frame.Ignore:SetScript("OnLeave", GameTooltip_Hide)

	frame:SetScript("OnShow", function() Reload(true) end)
end

function Window:Open(err)
	if not frame then
		Build()
	end
	if err then
		filter = err.session == Errors:GetSession() and "current" or "all"
		-- an error of another addon than the one chosen: all of them again, so it is there
		if (Errors:AddonOf(err) or false) ~= addonFilter then addonFilter = nil end
	end
	frame:Show()
	Reload(true)
	if err then
		for i, e in ipairs(list) do
			if e == err then
				index = i
				break
			end
		end
		Refresh()
	end
end

function Window:Toggle()
	if frame and frame:IsShown() then
		frame:Hide()
	else
		self:Open()
	end
end


--[[ Notifications ]]--

local function ChatLink(err)
	local id = tostring(err):match("0x%x+") or tostring(err):sub(8)
	linked[id] = err
	return ("|Haddon:ForeverHub:err:%s|h|cffff4040[%s]|r|h"):format(id, L.ERRORS_TITLE)
end

local lastChat = 0

local function OnError(err, isNew)
	if frame and frame:IsShown() then
		Reload(err ~= nil and index == #list)
	end
	if not err or not isNew then return end

	local settings = ns.db.errors
	local now = GetTime()
	if settings.chat and now - lastChat > 2 then
		lastChat = now
		local first = err.message:gsub("Interface[/\\]AddOns[/\\]", ""):match("^[^\n]*"):sub(1, 120)
		ns:Print(L.ERROR_CAUGHT:format(ChatLink(err) .. " |cffaaaaaa" .. first:gsub("|", "||") .. "|r"))
	end
	if settings.sound then
		PlaySound(SOUNDKIT.RAID_WARNING or 8959, "Master")
	end
	if settings.popup and not (frame and frame:IsShown()) then
		Window:Open(err)
	end
end

function Window:OnInitialize()
	if not Errors:IsActive() or not ns.db.modules.errors then return end

	Errors:RegisterListener(OnError)

	EventRegistry:RegisterCallback("SetItemRef", function(_, link)
		local id = link:match("^addon:ForeverHub:err:(.+)$")
		if id then
			Window:Open(linked[id])
		end
	end, Window) -- explicit owner: each module keeps its own SetItemRef callback

	local function Open(arg)
		if arg == "unignore" then
			ns:Print(ns:Plural("ERR_UNIGNORED", Errors:Unignore()))
			return
		end
		Window:Toggle()
	end
	ns:RegisterCommand("errors", Open, "Open the error window (unignore: catch the ignored errors again)")
	ns:RegisterCommand("bugs", Open, "Open the error window")
	ns:RegisterCommand("test", function() error("ForeverHub test error") end, "Raise a test error")
end

function Window:OnLogin()
	-- Errors raised while loading are announced once the chat is ready.
	if not Errors:IsActive() then return end
	local count = Errors:CountSession()
	if count > 0 and ns.db.errors.chat then
		ns:Print(ns:Plural("ERRORS_COUNT", count) .. " - |cffffd200/foui errors|r")
	end
end
