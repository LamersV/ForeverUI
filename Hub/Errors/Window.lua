--[[
	Errors - window and notifications
	The window is only built the first time it is opened.
--]]

local _, F = ...
local ns = F.Hub
local L = ns.L
local T = F.Theme
local Skin = T.Skin
local UI = F.UI
local Errors = ns.Errors

local Window = ns:NewModule("ErrorWindow")

F.AddStrings({
	ERR_CLEAR_Q = "Delete every error kept, of all sessions? They can't be brought back.",
	-- /foui commands (the help of each in the command list)
	CMD_ERRORS = "Open the error window (unignore: catch the ignored errors again)",
	CMD_BUGS = "Open the error window",
	CMD_TEST = "Raise a test error",
	-- errors
	ERRORS_TITLE = "Errors",
	ERRORS_COUNT = "%d errors this session",
	ERRORS_COUNT_ONE = "%d error this session",
	ERRORS_TOTAL = "%d in total",
	ERROR_CAUGHT = "error caught: %s",
	ERROR_NONE = "No errors. Nice!",
	ERROR_INDEX = "%d / %d",
	ERROR_COUNTER = "x%d",
	ERRORS_CLEARED = "all errors deleted.",
	SESSION_CURRENT = "Session",
	SESSION_PREVIOUS = "Previous",
	SESSION_ALL = "All",
	LOCALS = "Locals",
	CLICK_TO_COPY = "Click the text to select it for copying (Ctrl+C).",
	-- errors: copy
	ERR_COPY = "Copy",
	ERR_COPY_ALL = "Copy all",
	ERR_ADDON_FILTER = "Addon: %s",
	ERR_ADDON_ALL = "all",
	ERR_ADDON_GAME = "the game's own",
	ERR_IGNORE = "Ignore",
	ERR_IGNORE_TIP = "Hides this error for good: it is no longer caught nor counted (also in the next sessions).|n|n|cffffd200/foui errors unignore|r brings back the ignored ones (%d now).",
	ERR_IGNORED = "error ignored: it will not be caught again (|cffffd200/foui errors unignore|r undoes it).",
	ERR_UNIGNORED = "%d ignored errors will be caught again.",
	ERR_UNIGNORED_ONE = "%d ignored error will be caught again.",
	ERR_COPY_TITLE = "%d errors  |cffaaaaaa(Ctrl+C to copy)|r",
	ERR_COPY_TITLE_ONE = "%d error  |cffaaaaaa(Ctrl+C to copy)|r",
}, {
	ERR_CLEAR_Q = "Apagar todos os erros guardados, de todas as sessões? Não dá para trazê-los de volta.",
	CMD_ERRORS = "Abre a janela de erros (unignore: volta a capturar os erros ignorados)",
	CMD_BUGS = "Abre a janela de erros",
	CMD_TEST = "Gera um erro de teste",
	ERRORS_TITLE = "Erros",
	ERRORS_COUNT = "%d erros nesta sessão",
	ERRORS_COUNT_ONE = "%d erro nesta sessão",
	ERRORS_TOTAL = "%d no total",
	ERROR_CAUGHT = "erro capturado: %s",
	ERROR_NONE = "Nenhum erro. Que beleza!",
	ERRORS_CLEARED = "todos os erros foram apagados.",
	SESSION_CURRENT = "Sessão",
	SESSION_PREVIOUS = "Anterior",
	SESSION_ALL = "Todos",
	LOCALS = "Locais",
	CLICK_TO_COPY = "Clique no texto para selecioná-lo e copiar (Ctrl+C).",
	ERR_COPY = "Copiar",
	ERR_COPY_ALL = "Copiar todos",
	ERR_ADDON_FILTER = "Addon: %s",
	ERR_ADDON_ALL = "todos",
	ERR_ADDON_GAME = "do próprio jogo",
	ERR_IGNORE = "Ignorar",
	ERR_IGNORE_TIP = "Esconde este erro de vez: ele não é mais capturado nem contado (também nas próximas sessões).|n|n|cffffd200/foui errors unignore|r traz de volta os ignorados (%d agora).",
	ERR_IGNORED = "erro ignorado: não será mais capturado (|cffffd200/foui errors unignore|r desfaz).",
	ERR_UNIGNORED = "%d erros ignorados voltarão a ser capturados.",
	ERR_UNIGNORED_ONE = "%d erro ignorado voltará a ser capturado.",
	ERR_COPY_TITLE = "%d erros  |cffaaaaaa(Ctrl+C para copiar)|r",
	ERR_COPY_TITLE_ONE = "%d erro  |cffaaaaaa(Ctrl+C para copiar)|r",
})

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

-- file names in gold, line numbers in green
local function Colorize(text)
	local replace = T.Hex("title") .. "%1|r%2:" .. T.Hex("success") .. "%3|r"
	text = text:gsub("([%w_%-%.!/\\]+%.lua)(%]?):(%d+)", replace)
	return text
end

local function Format(err, colored)
	local header = Clean(err.message)
	local meta = ("%s  ·  %s"):format(date("%d/%m %H:%M:%S", err.time), L.ERROR_COUNTER:format(err.count))
	local stack = err.stack and Clean(err.stack)
	local locals = ns.db.errors.showLocals and err.locals and Clean(err.locals)

	if colored then
		header = T.Hex("danger") .. Colorize(header) .. "|r"
		meta = T.Paint("textMuted", meta)
		stack = stack and T.Hex("text") .. Colorize(stack) .. "|r"
		locals = locals and T.Paint("title", L.LOCALS .. ":") .. "\n" .. T.Paint("textMuted", locals)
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
	frame.colored = err and Format(err, true) or T.Paint("textMuted", L.ERROR_NONE)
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
	frame.Tabs:Select(filter, true)
	-- (the dropdown shows the filter as its text; the menu is built from the errors when opened)
	frame.Addon:SetValue(L.ERR_ADDON_FILTER:format(addonFilter == nil and L.ERR_ADDON_ALL
		or addonFilter == false and L.ERR_ADDON_GAME or addonFilter), true)
	frame.Ignore:SetEnabled(err ~= nil)
	local counts = ns:Plural("ERRORS_COUNT", Errors:CountSession()) .. " · " .. L.ERRORS_TOTAL:format(Errors:CountAll())
	frame:SetTitle(("%s  %s"):format(L.ERRORS_TITLE, T.Paint("textMuted", "(" .. counts .. ")")))
end

local function Reload(jumpToEnd)
	list = Errors:GetErrors(filter, addonFilter)
	if jumpToEnd or index > #list or index < 1 then
		index = #list
	end
	Refresh()
end

-- the chevron art points down: turned to point left or right (texture corners UL, LL, UR, LR)
local function PointChevron(button, left)
	if left then
		button.fuiIcon:SetTexCoord(0, 1, 1, 1, 0, 0, 1, 0)
	else
		button.fuiIcon:SetTexCoord(1, 0, 0, 0, 1, 1, 0, 1)
	end
end

-- The addon filter's menu: the addons with errors in the session shown, with their count.
local function AddonMenu(root)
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
	root:CreateRadio(L.ERR_ADDON_ALL, function() return addonFilter == nil end,
		function() addonFilter = nil; Reload(true) end)
	for _, name in ipairs(names) do
		local label = ("%s  %s"):format(name == false and L.ERR_ADDON_GAME or name, T.Paint("textMuted", "(" .. counts[name] .. ")"))
		root:CreateRadio(label, function() return addonFilter == name end,
			function() addonFilter = name; Reload(true) end)
	end
end

local function Build()
	frame = UI.Window({name = "ForeverHubErrorFrame", store = ns.db.positions, medallion = "Hub/Media/bug",
		width = 620, height = 440, point = {"CENTER", 0, 60}})
	local pad, gap = T.space.md, T.space.sm

	-- top: the session tabs, with the addon filter and the locals at their right
	frame.Tabs = UI.Tabs(frame, {
		tabs = {{"current", L.SESSION_CURRENT}, {"previous", L.SESSION_PREVIOUS}, {"all", L.SESSION_ALL}},
		selected = filter,
		onSelect = function(key)
			filter = key
			Reload(true)
		end,
	})
	frame.Tabs:SetPoint("TOPLEFT", pad, frame.contentTop)
	frame.Tabs:SetPoint("TOPRIGHT", -pad, frame.contentTop)

	local locals = UI.Check(frame, {label = L.LOCALS,
		get = function() return ns.db.errors.showLocals end,
		onChange = function(value) ns.db.errors.showLocals = value; Refresh() end})
	locals:SetPoint("RIGHT", frame.Tabs, "RIGHT", 0, 2)

	frame.Addon = UI.Dropdown(frame, {width = 180, menu = function(root) AddonMenu(root) end})
	frame.Addon:SetPoint("RIGHT", locals, "LEFT", -T.space.md, 0)

	-- bottom: navigation at the left, actions at the right
	frame.Prev = UI.IconButton(frame, {icon = "chevron", style = "button", size = T.size.controlSmall,
		iconSize = T.size.icon, onClick = function()
			index = index - 1
			Refresh()
		end})
	PointChevron(frame.Prev, true)
	frame.Prev:SetPoint("BOTTOMLEFT", pad, pad)

	frame.Next = UI.IconButton(frame, {icon = "chevron", style = "button", size = T.size.controlSmall,
		iconSize = T.size.icon, onClick = function()
			index = index + 1
			Refresh()
		end})
	PointChevron(frame.Next, false)
	frame.Next:SetPoint("LEFT", frame.Prev, "RIGHT", T.space.xs, 0)

	frame.Index = UI.Label(frame, nil, "Number")
	frame.Index:SetPoint("LEFT", frame.Next, "RIGHT", T.space.md, 0)

	-- copy as plain text in a separate window, already selected for Ctrl+C
	local copy = UI.Button(frame, {text = L.ERR_COPY, width = 90, style = "primary", onClick = function()
		local err = list[index]
		if err then
			ns.Chat:OpenCopy(ns:Plural("ERR_COPY_TITLE", 1), Format(err, false))
		end
	end})
	copy:SetPoint("BOTTOMRIGHT", -pad, pad)

	local copyAll = UI.Button(frame, {text = L.ERR_COPY_ALL, width = 110, onClick = function()
		local texts = {}
		for i, err in ipairs(list) do
			texts[i] = Format(err, false)
		end
		if #texts > 0 then
			ns.Chat:OpenCopy(ns:Plural("ERR_COPY_TITLE", #texts), table.concat(texts, "\n\n----------\n\n"))
		end
	end})
	copyAll:SetPoint("RIGHT", copy, "LEFT", -gap, 0)

	-- a known error that is not worth seeing again
	frame.Ignore = UI.Button(frame, {text = L.ERR_IGNORE, width = 90, onClick = function()
		local err = list[index]
		if err then
			Errors:Ignore(err)
			ns:Print(L.ERR_IGNORED)
		end
	end})
	frame.Ignore:SetPoint("RIGHT", copyAll, "LEFT", -T.space.lg, 0)
	-- (hooked: the button's own scripts keep its hover look)
	frame.Ignore:HookScript("OnEnter", function(self)
		UI.ShowTooltip(self, L.ERR_IGNORE, L.ERR_IGNORE_TIP:format(Errors:CountIgnored()), "ANCHOR_TOP")
	end)
	frame.Ignore:HookScript("OnLeave", UI.HideTooltip)

	local clear = UI.Button(frame, {text = L.CLEAR, width = 90, onClick = function()
		UI.Confirm({text = L.ERR_CLEAR_Q, accept = L.CLEAR, danger = true, onAccept = function()
			Errors:Clear()
			ns:Print(L.ERRORS_CLEARED)
		end})
	end})
	clear:SetPoint("RIGHT", frame.Ignore, "LEFT", -gap, 0)

	-- middle: the error's text on a card. The edit box itself is the scroll child, with an
	-- explicit width, so it grows with its text (a wrapper frame stays 1px tall and clips)
	local card = CreateFrame("Frame", nil, frame)
	card:SetPoint("TOPLEFT", frame.Tabs, "BOTTOMLEFT", 0, -gap)
	card:SetPoint("BOTTOMRIGHT", -pad, pad + copy:GetHeight() + gap)
	Skin.Box(card, "card")

	local scroll = UI.ScrollArea(card)
	scroll:SetPoint("TOPLEFT", gap, -gap)
	scroll:SetPoint("BOTTOMRIGHT", -(gap + T.size.scrollBar + 6), gap) -- (the bar sits 6 px right of it)
	frame.Scroll = scroll

	local text = CreateFrame("EditBox", nil, scroll)
	scroll:SetScrollChild(text)
	text:SetMultiLine(true)
	text:SetAutoFocus(false)
	text:SetMaxLetters(0)
	text:EnableMouse(true)
	text:SetFontObject(T.font.SmallText)
	text:SetTextColor(T.RGBA("text"))
	text:SetWidth(frame:GetWidth() - 2 * pad - 2 * gap - T.size.scrollBar - 6)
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
	UI.AttachTooltip(text, L.CLICK_TO_COPY, "ANCHOR_CURSOR")
	frame.Text = text

	-- (hooked: the window's own OnShow plays its sound)
	frame:HookScript("OnShow", function() Reload(true) end)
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
	return ("|Haddon:ForeverHub:err:%s|h%s[%s]|r|h"):format(id, T.Hex("danger"), L.ERRORS_TITLE)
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
		ns:Print(L.ERROR_CAUGHT:format(ChatLink(err) .. " " .. T.Paint("textMuted", (first:gsub("|", "||")))))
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
	ns:RegisterCommand("errors", Open, L.CMD_ERRORS)
	ns:RegisterCommand("bugs", Open, L.CMD_BUGS)
	ns:RegisterCommand("test", function() error("ForeverUI test error") end, L.CMD_TEST)
end

function Window:OnLogin()
	-- Errors raised while loading are announced once the chat is ready.
	if not Errors:IsActive() then return end
	local count = Errors:CountSession()
	if count > 0 and ns.db.errors.chat then
		ns:Print(ns:Plural("ERRORS_COUNT", count) .. " - " .. T.Paint("title", "/foui errors"))
	end
end
