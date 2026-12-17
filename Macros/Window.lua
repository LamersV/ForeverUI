--[[
	ForeverUI - Macros: the window (docs/interfaces/macros.html)

	760 x 520, resizable (UI.Window with our medallion). The title bar: "Macros", the counts
	(account n / 120, character n / 30), "Game window" at its right.
	  * left, the list: search (name or text; no accents, any case), "Not on the bars", then the
	    account's macros and the character's under a header each (its count): the icon in our
	    box, the name, the text's first line, "not on the bars" in amber when no bar holds it.
	    A click selects; a drag (from the row) puts it on the cursor for the bars. Under the list:
	    + Account and + Character (a new empty macro, selected)
	  * right, the editor: the icon (a click opens the icon picker in place of the text; a drag
	    takes the macro), the name, the set it is in with "Move to the character / account", the
	    text (255 letters) with its count, "Not saved" while it changed, Delete, Undo and Save.
	    Switching to another macro (or closing) saves what changed, as the game's window does.
	    In combat the game refuses changes: the editor says so and its buttons are off
	  * the icon picker: search (spells and items by name, the game's icons by file name), a grid
	    of every icon the game's picker offers, the question mark first; a click picks it (saved
	    with Save), "Back to the text"

	Built the first time it opens. While it is open (and only then) it listens to UPDATE_MACROS,
	ACTIONBAR_SLOT_CHANGED and the combat's start and end; nothing here writes on a game frame.
--]]

local _, F = ...
local ns = F.Macros
local L = ns.L
local T = F.Theme
local Skin = T.Skin
local UI = F.UI
local Book = ns.Book

local ipairs = ipairs
local floor, max, min = math.floor, math.max, math.min
local wipe = wipe

local NAME = "ForeverUIMacrosFrame"
local WIDTH, HEIGHT, MIN_W, MIN_H = 760, 520, 680, 440
local PAD, GAP, SMALL = T.space.md, T.space.sm, T.space.xs
local LIST_W = 300
local ROW = 36
local ICON = 28
local EDIT_ICON = 40
local CELL, CELL_GAP, COLS = 34, 4, 9 -- the icon picker's grid
local ICON_SEARCH_DELAY = 0.15 -- seconds: the icon search waits this long after the last key

local frame
local R = {view = {}} -- the list
local E = {} -- the editor: sel (index), name, icon, body (what is typed), dirty
local P = {rows = {}} -- the icon picker


--[[ Small pieces ]]--

local function FirstLine(body)
	local line = (body or ""):match("^[^\n]*") or ""
	return line
end

local function Selected()
	return E.sel and ns.Find(E.sel) or nil
end

local function UpdateTitle()
	local counts = L.MAC_ACCOUNT .. " " .. L.MAC_COUNT:format(Book.account, ns.MAX_ACCOUNT) .. "  ·  "
		.. L.MAC_CHARACTER .. " " .. L.MAC_COUNT:format(Book.character, ns.MAX_CHARACTER)
	frame:SetTitle(L.MAC_TITLE .. "  " .. T.Paint("textMuted", counts))
end


--[[ The list ]]--

local LoadEditor, SaveIfChanged

local function Fill()
	if not (frame and frame:IsShown()) then return end
	local view, query = R.view, R.query
	wipe(view)
	local sets = {{false, L.MAC_ACCOUNT, Book.account, ns.MAX_ACCOUNT}, {true, L.MAC_CHARACTER, Book.character, ns.MAX_CHARACTER}}
	for _, set in ipairs(sets) do
		local header = {header = true, text = set[2], count = L.MAC_COUNT:format(set[3], set[4])}
		local any = false
		for _, entry in ipairs(Book.list) do
			if entry.character == set[1]
				and (not ns.db.offBars or not entry.onBars)
				and (not query or query == "" or ns.SearchText(entry):find(query, 1, true)) then
				if not any then
					view[#view + 1] = header
					any = true
				end
				view[#view + 1] = entry
			end
		end
	end
	R.list:SetData(view)
	R.list.fuiEmpty:SetText(#Book.list == 0 and L.MAC_EMPTY or L.MAC_NO_MATCH)
	UpdateTitle()
end

local function BuildRow(row)
	row.iconBox = CreateFrame("Frame", nil, row)
	row.iconBox:SetSize(ICON, ICON)
	row.iconBox:SetPoint("LEFT", SMALL, 0)
	row.icon = row.iconBox:CreateTexture(nil, "ARTWORK")
	row.icon:SetAllPoints()
	row.icon:SetTexCoord(Skin.CROP, 1 - Skin.CROP, Skin.CROP, 1 - Skin.CROP)
	Skin.IconBox(row.iconBox, row.icon, 1)
	row.right = UI.Label(row, nil, "Small")
	row.right:SetPoint("TOPRIGHT", -GAP, -SMALL)
	row.name = UI.Label(row, nil, "Body")
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
	row.line = UI.Label(row, nil, "SmallText")
	row.line:SetJustifyH("LEFT")
	row.line:SetWordWrap(false)
	row.sel = Skin.Sliced(row, "fill", "BACKGROUND", -5, "accentSoft")
	row.sel:SetAllPoints()
	row:RegisterForDrag("LeftButton")
	row:SetScript("OnDragStart", function(self)
		local entry = self.fuiData
		if entry and not entry.header then ns.Pickup(entry) end
	end)
	row:HookScript("OnEnter", function(self)
		local entry = self.fuiData
		if entry and not entry.header then UI.ShowTooltip(self, entry.name, entry.body ~= "" and entry.body or nil, "ANCHOR_RIGHT") end
	end)
	row:HookScript("OnLeave", UI.HideTooltip)
end

local function UpdateRow(row, item)
	row.name:ClearAllPoints()
	if item.header then
		row.iconBox:Hide()
		row.line:Hide()
		row.sel:Hide()
		row.name:SetPoint("LEFT", GAP, 0)
		row.name:SetPoint("RIGHT", row.right, "LEFT", -GAP, 0)
		row.name:SetText(item.text)
		row.name:SetTextColor(T.RGBA("title"))
		row.right:ClearAllPoints()
		row.right:SetPoint("RIGHT", -GAP, 0)
		row.right:SetText(T.Paint("textMuted", item.count))
		return
	end
	row.iconBox:Show()
	row.line:Show()
	row.icon:SetTexture(item.icon or ns.QUESTION)
	row.right:ClearAllPoints()
	row.right:SetPoint("TOPRIGHT", -GAP, -SMALL)
	row.right:SetText(item.onBars and "" or T.Paint("warning", L.MAC_OFF_BARS))
	row.name:SetPoint("TOPLEFT", row.iconBox, "TOPRIGHT", GAP, 0)
	row.name:SetPoint("RIGHT", row.right, "LEFT", -GAP, 0)
	row.name:SetText(item.name)
	row.name:SetTextColor(T.RGBA("text"))
	row.line:ClearAllPoints()
	row.line:SetPoint("BOTTOMLEFT", row.iconBox, "BOTTOMRIGHT", GAP, 0)
	row.line:SetPoint("RIGHT", -GAP, 0)
	row.line:SetText(FirstLine(item.body))
	row.sel:SetShown(E.sel == item.index)
end

local function Select(index)
	if E.sel == index then return end
	-- (in combat what was typed cannot be saved: the selection stays, so it is not lost)
	if E.dirty and InCombatLockdown() then
		F:Print(L.MAC_COMBAT)
		return
	end
	-- (saving may move the indices, the set being sorted by name: the target found again after)
	local target = ns.Find(index)
	if SaveIfChanged() then
		Book:Read()
		local again = ns.FindLike(target)
		index = again and again.index or nil
	end
	E.sel = index
	LoadEditor()
	R.list:Refresh()
end

local function ClickRow(_, item)
	if not item or item.header then return end
	if E.sel == item.index then return end
	T.Play("click")
	Select(item.index)
end


--[[ The editor ]]--

local PaintEditor, ShowPicker

-- what the editor shows: the selected macro as saved (what was typed goes)
LoadEditor = function()
	local entry = Selected()
	E.dirty = false
	E.name, E.icon, E.body = entry and entry.name or "", entry and entry.icon or ns.QUESTION, entry and entry.body or ""
	if E.nameBox then
		E.nameBox:SetValue(E.name, true)
		E.text:SetText(E.body)
		E.text:SetCursorPosition(0)
		ShowPicker(false)
	end
	PaintEditor()
end

-- what was typed, saved (switching to another macro, closing): nothing in combat. True when it
-- saved (the indices may have moved).
SaveIfChanged = function()
	if not E.dirty or InCombatLockdown() then return false end
	local entry = Selected()
	if not entry then return false end
	local index = ns.Save(entry, E.name, ns.IconForSaving(E.icon), E.body)
	if index and E.sel == entry.index then E.sel = index end
	E.dirty = false
	return index ~= nil
end

local function Save()
	local entry = Selected()
	if not entry then return end
	local index = ns.Save(entry, E.name, ns.IconForSaving(E.icon), E.body)
	if index then
		E.sel = index
		E.dirty = false
		E.nameBox:ClearFocus()
		E.text:ClearFocus()
	end
	PaintEditor()
end

local function Changed()
	E.dirty = true
	PaintEditor()
end

PaintEditor = function()
	if not E.panel then return end
	local entry = Selected()
	local has = entry ~= nil
	E.body_:SetShown(has)
	E.empty:SetShown(not has)
	if not has then return end
	E.icon_:SetTexture(E.icon or ns.QUESTION)
	E.set:SetText(T.Paint("textMuted", entry.character and L.MAC_CHARACTER or L.MAC_ACCOUNT))
	E.move:SetText(entry.character and L.MAC_TO_ACCOUNT or L.MAC_TO_CHARACTER)
	E.count:SetText(L.MAC_CHARS:format(#E.body, ns.MAX_TEXT))
	E.count:SetTextColor(T.RGBA(#E.body >= ns.MAX_TEXT and "warning" or "textMuted"))
	E.placeholder:SetShown(E.body == "" and not E.text:HasFocus())
	local combat = ns.InCombat()
	E.combat:SetShown(combat)
	E.unsaved:SetShown(E.dirty and not combat)
	E.save:SetEnabled(E.dirty and not combat)
	E.revert:SetEnabled(E.dirty)
	E.delete:SetEnabled(not combat)
	E.move:SetEnabled(not combat)
	E.newAccount:SetEnabled(not combat)
	E.newCharacter:SetEnabled(not combat)
end

local function BuildEditor(content)
	local panel = CreateFrame("Frame", nil, content)
	panel:SetPoint("TOPLEFT", content, "TOPLEFT", LIST_W + GAP, 0)
	panel:SetPoint("BOTTOMRIGHT")
	Skin.Box(panel, "card")
	E.panel = panel

	E.empty = UI.Label(panel, L.MAC_PICK, "Small")
	E.empty:SetPoint("CENTER")

	local body = CreateFrame("Frame", nil, panel)
	body:SetPoint("TOPLEFT", PAD, -PAD)
	body:SetPoint("BOTTOMRIGHT", -PAD, PAD)
	E.body_ = body

	-- the icon: a click opens the picker, a drag takes the macro
	local iconButton = CreateFrame("Button", nil, body)
	iconButton:SetSize(EDIT_ICON, EDIT_ICON)
	iconButton:SetPoint("TOPLEFT")
	E.icon_ = iconButton:CreateTexture(nil, "ARTWORK")
	E.icon_:SetAllPoints()
	E.icon_:SetTexCoord(Skin.CROP, 1 - Skin.CROP, Skin.CROP, 1 - Skin.CROP)
	Skin.IconBox(iconButton, E.icon_, 1)
	local hover = Skin.Sliced(iconButton, "fill", "HIGHLIGHT", 0, "goldSoft")
	hover:SetAllPoints()
	iconButton:RegisterForDrag("LeftButton")
	iconButton:SetScript("OnClick", function()
		T.Play("click")
		ShowPicker(not P.frame:IsShown())
	end)
	iconButton:SetScript("OnDragStart", function() ns.Pickup(Selected()) end)
	UI.AttachTooltip(iconButton, {L.MAC_ICON, L.MAC_ICON_TIP .. "\n" .. L.MAC_DRAG}, "ANCHOR_RIGHT")

	E.nameBox = UI.Input(body, {width = 220, maxLetters = ns.MAX_NAME,
		onChange = function(text)
			E.name = text
			Changed()
		end,
		onCommit = function(text) E.name = text end})
	E.nameBox:SetPoint("TOPLEFT", iconButton, "TOPRIGHT", GAP, 0)
	E.nameBox:HookScript("OnEnterPressed", function() Save() end)
	E.set = UI.Label(body, nil, "Small")
	E.set:SetPoint("LEFT", E.nameBox, "RIGHT", GAP, 0)
	E.move = UI.Link(body, {text = L.MAC_TO_CHARACTER, onClick = function()
		-- (what the editor holds goes along, saved or not: no save first, which would move the indices)
		local index = ns.Move(Selected(), E.name, ns.IconForSaving(E.icon), E.body)
		if index then
			E.sel = index
			E.dirty = false
		end
	end})
	E.move:SetPoint("BOTTOMLEFT", iconButton, "BOTTOMRIGHT", GAP, 0)
	UI.AttachTooltip(E.move, L.MAC_MOVE_TIP)

	-- the foot: Delete on the left, Undo and Save on the right, the notes between
	E.save = UI.Button(body, {text = L.MAC_SAVE, style = "primary", width = 100, tooltip = {L.MAC_SAVE, L.MAC_SAVE_TIP},
		onClick = Save})
	E.save:SetPoint("BOTTOMRIGHT")
	E.revert = UI.Button(body, {text = L.MAC_REVERT, tooltip = {L.MAC_REVERT, L.MAC_REVERT_TIP},
		onClick = function() LoadEditor() end})
	E.revert:SetPoint("RIGHT", E.save, "LEFT", -GAP, 0)
	E.delete = UI.Button(body, {text = L.MAC_DELETE, onClick = function()
		ns.Delete(Selected(), function() E.sel = nil end)
	end})
	E.delete:SetPoint("BOTTOMLEFT")
	E.unsaved = UI.Label(body, L.MAC_UNSAVED, "Small")
	E.unsaved:SetTextColor(T.RGBA("warning"))
	E.unsaved:SetPoint("RIGHT", E.revert, "LEFT", -PAD, 0)
	E.combat = UI.Label(body, L.MAC_COMBAT, "Small")
	E.combat:SetTextColor(T.RGBA("danger"))
	E.combat:SetPoint("LEFT", E.delete, "RIGHT", PAD, 0)
	E.combat:SetPoint("RIGHT", E.revert, "LEFT", -PAD, 0)
	E.combat:SetWordWrap(true)

	-- the text: a card from under the icon to over the foot, the count under it
	local card = CreateFrame("Frame", nil, body)
	card:SetPoint("TOPLEFT", iconButton, "BOTTOMLEFT", 0, -PAD)
	card:SetPoint("RIGHT")
	card:SetPoint("BOTTOM", E.save, "TOP", 0, PAD + 14)
	Skin.Box(card, "control")
	card:EnableMouse(true)
	E.card = card
	local text = CreateFrame("EditBox", nil, card)
	text:SetPoint("TOPLEFT", GAP, -GAP)
	text:SetPoint("BOTTOMRIGHT", -GAP, GAP)
	text:SetMultiLine(true)
	text:SetAutoFocus(false)
	text:SetMaxLetters(ns.MAX_TEXT)
	text:SetFontObject(T.font.Body)
	text:SetTextColor(T.RGBA("text"))
	if text.SetSpacing then text:SetSpacing(3) end
	E.text = text
	E.placeholder = UI.Label(card, L.MAC_TEXT_HINT, "Small")
	E.placeholder:SetPoint("TOPLEFT", GAP, -GAP)
	text:SetScript("OnTextChanged", function(self, userInput)
		if userInput then
			E.body = self:GetText()
			Changed()
		end
	end)
	text:SetScript("OnEditFocusGained", function() PaintEditor() end)
	text:SetScript("OnEditFocusLost", function() PaintEditor() end)
	text:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	card:SetScript("OnMouseUp", function() text:SetFocus() end)
	E.count = UI.Label(body, nil, "Small")
	E.count:SetPoint("TOPRIGHT", card, "BOTTOMRIGHT", 0, -SMALL)
	local drag = UI.Label(body, L.MAC_DRAG, "Small")
	drag:SetPoint("TOPLEFT", card, "BOTTOMLEFT", 0, -SMALL)
	drag:SetPoint("RIGHT", E.count, "LEFT", -GAP, 0)
	drag:SetJustifyH("LEFT")
	drag:SetWordWrap(false)
end


--[[ The icon picker (over the text) ]]--

local function PickIcon(icon)
	E.icon = icon
	Changed()
	ShowPicker(false)
end

-- (only while the picker shows: a search's late call after it went would make the icons again)
local function FillIcons()
	if not (P.frame and P.frame:IsShown()) then return end
	local icons = ns.IconsFor(P.query)
	local rows = P.rows
	wipe(rows)
	for i = 1, #icons, COLS do
		local row = {}
		for j = i, min(i + COLS - 1, #icons) do row[#row + 1] = icons[j] end
		rows[#rows + 1] = row
	end
	P.list:SetData(rows)
end

local function BuildIconRow(row)
	row.cells = {}
	for c = 1, COLS do
		local cell = CreateFrame("Button", nil, row)
		cell:SetSize(CELL, CELL)
		cell:SetPoint("LEFT", (c - 1) * (CELL + CELL_GAP) + SMALL, 0)
		cell.icon = cell:CreateTexture(nil, "ARTWORK")
		cell.icon:SetAllPoints()
		cell.icon:SetTexCoord(Skin.CROP, 1 - Skin.CROP, Skin.CROP, 1 - Skin.CROP)
		cell.rim = Skin.IconBox(cell, cell.icon, 1)
		local hover = Skin.Sliced(cell, "fill", "HIGHLIGHT", 0, "goldSoft")
		hover:SetAllPoints()
		cell:SetScript("OnClick", function(self)
			if self.value then
				T.Play("click")
				PickIcon(self.value)
			end
		end)
		row.cells[c] = cell
	end
end

local function UpdateIconRow(row, icons)
	for c, cell in ipairs(row.cells) do
		local icon = icons[c]
		cell.value = icon
		cell:SetShown(icon ~= nil)
		if icon then
			cell.icon:SetTexture(icon)
			F.SkinKit.PaintQualityRim(cell.rim, T.RGBA(icon == E.icon and "accent" or "rimSoft"))
		end
	end
end

ShowPicker = function(shown)
	if not P.frame then return end
	P.frame:SetShown(shown)
	E.card:SetShown(not shown)
	if shown then
		P.query = nil
		P.search:SetValue("", true)
		FillIcons()
	else
		ns.ReleaseIcons()
	end
end

local function BuildPicker()
	local picker = CreateFrame("Frame", nil, E.body_)
	picker:SetAllPoints(E.card)
	picker:Hide()
	P.frame = picker
	P.search = UI.SearchBox(picker, {width = 200, placeholder = L.MAC_ICON_SEARCH,
		onChange = function(text)
			P.query = F.Fold(text)
			-- (once typing pauses: a search goes through every icon)
			ns:Defer("icons", FillIcons, ICON_SEARCH_DELAY)
		end})
	P.search:SetPoint("TOPLEFT")
	local back = UI.Link(picker, {text = L.MAC_ICON_BACK, onClick = function() ShowPicker(false) end})
	back:SetPoint("LEFT", P.search, "RIGHT", PAD, 0)
	UI.AttachTooltip(P.search, {L.MAC_ICON, L.MAC_ICON_HINT})
	P.list = UI.List(picker, {rowHeight = CELL + CELL_GAP, spacing = 0, empty = L.MAC_NO_MATCH,
		build = BuildIconRow, update = UpdateIconRow})
	P.list:SetPoint("TOPLEFT", P.search, "BOTTOMLEFT", 0, -GAP)
	P.list:SetPoint("BOTTOMRIGHT")
end


--[[ The list's column ]]--

local function BuildList(content)
	R.search = UI.SearchBox(content, {width = 160, placeholder = L.MAC_SEARCH,
		onChange = function(text)
			R.query = F.Fold(text)
			Fill()
		end})
	R.search:SetPoint("TOPLEFT")
	R.offBars = UI.Check(content, {label = L.MAC_F_OFFBAR, tooltip = {L.MAC_F_OFFBAR, L.MAC_F_OFFBAR_TIP},
		value = ns.db.offBars,
		onChange = function(value)
			ns.db.offBars = value and true or false
			Fill()
		end})
	R.offBars:SetPoint("LEFT", R.search, "RIGHT", GAP, 0)

	local function New(character)
		SaveIfChanged()
		local index = ns.New(character)
		if index then
			E.sel = index
			E.dirty = false
		end
	end
	E.newAccount = UI.Button(content, {text = "+ " .. L.MAC_ACCOUNT, width = floor((LIST_W - GAP) / 2),
		tooltip = L.MAC_NEW_ACCOUNT, onClick = function() New(false) end})
	E.newAccount:SetPoint("BOTTOMLEFT")
	E.newCharacter = UI.Button(content, {text = "+ " .. L.MAC_CHARACTER, width = floor((LIST_W - GAP) / 2),
		tooltip = L.MAC_NEW_CHARACTER, onClick = function() New(true) end})
	E.newCharacter:SetPoint("LEFT", E.newAccount, "RIGHT", GAP, 0)

	R.list = UI.List(content, {rowHeight = ROW, spacing = 2, empty = L.MAC_EMPTY,
		build = BuildRow, update = UpdateRow, onClick = ClickRow})
	R.list:SetPoint("TOPLEFT", R.search, "BOTTOMLEFT", 0, -GAP)
	R.list:SetPoint("BOTTOM", E.newAccount, "TOP", 0, GAP)
	R.list:SetWidth(LIST_W)
end


--[[ Events, only while open ]]--

local function OnChange()
	ns.ReadSoon()
end

local function OnCombat()
	PaintEditor()
end

local function Listen(on)
	if frame.listening == on then return end
	frame.listening = on
	local fn = on and ns.RegisterEvent or ns.UnregisterEvent
	fn(ns, "UPDATE_MACROS", OnChange)
	fn(ns, "ACTIONBAR_SLOT_CHANGED", OnChange)
	fn(ns, "PLAYER_REGEN_DISABLED", OnCombat)
	fn(ns, "PLAYER_REGEN_ENABLED", OnCombat)
end

ns:On("Macros", function()
	if not (frame and frame:IsShown()) then return end
	-- (the selected macro gone: the first one; what is being typed stays)
	if not Selected() then
		local first = Book.list[1]
		E.sel = first and first.index or nil
		F.Call(LoadEditor)
	elseif not E.dirty then
		F.Call(LoadEditor)
	end
	F.Call(Fill)
end)


--[[ The window ]]--

function ns.ApplyScale()
	if frame then frame:SetScale(max(0.7, min(tonumber(ns.db.scale) or 1, 1.5))) end
end

local function Build()
	if frame then return end
	frame = UI.Window({name = NAME, store = ns.db.positions, medallion = ns.icon, title = L.MAC_TITLE,
		width = WIDTH, height = HEIGHT, resizable = true, minWidth = MIN_W, minHeight = MIN_H,
		point = {"LEFT", 60, 40},
		onClose = function()
			F.Call(SaveIfChanged)
			ShowPicker(false)
			Listen(false)
		end})
	local game = UI.Link(frame.titleBar, {text = L.MAC_GAME_WINDOW, onClick = function()
		F.Call(SaveIfChanged)
		ns.OpenGameWindow()
	end})
	game:SetPoint("RIGHT", frame.fuiClose, "LEFT", -PAD, 0)
	UI.AttachTooltip(game, {L.MAC_GAME_WINDOW, L.MAC_GAME_WINDOW_TIP}, "ANCHOR_BOTTOM")
	frame.fuiTitle:SetPoint("RIGHT", game, "LEFT", -PAD, 0)
	frame.fuiTitle:SetWordWrap(false)

	local content = frame.content
	BuildEditor(content)
	BuildPicker()
	BuildList(content)
	ns.ApplyScale()
	frame:HookScript("OnShow", function()
		Listen(true)
		F.Call(Book.Read, Book)
	end)
end

function ns:Open()
	Build()
	if frame:IsShown() then
		F.Call(Book.Read, Book)
	else
		frame:Show()
	end
end

function ns:Close()
	if frame then frame:Hide() end
end

function ns:Toggle()
	if ns.IsShown() then ns:Close() else ns:Open() end
end

function ns.IsShown()
	return frame ~= nil and frame:IsShown()
end

function ns:ResetWindow()
	if frame then
		frame:ResetPosition()
	elseif ns.db then
		ns.db.positions[NAME] = nil
	end
end
