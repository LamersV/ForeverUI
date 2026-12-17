--[[
	ForeverUI - Dialogue: books, letters and plaques (our window, ITEM_TEXT_*)

	In place of ItemTextFrame (Blizzard_UIPanels_Game/Mainline/ItemTextFrame.lua) while the dialogue
	window is active and the option is on. Like the game's frame it listens to ITEM_TEXT_BEGIN
	(title, material), ITEM_TEXT_TRANSLATION (a progress bar while the text is translated) and
	ITEM_TEXT_READY (a page), and ITEM_TEXT_CLOSED; the buttons and keys call ItemTextPrevPage /
	ItemTextNextPage and closing calls CloseItemText, the game's API only.

	The page text is shown in a SimpleHTML frame, as the game does: the text may be HTML (<p>, <h1>,
	<h2>, <h3>) and SimpleHTML draws plain text too, with the font and colour of the frame itself.

	Taint: ItemTextFrame only gets UnregisterAllEvents / RegisterEvent; it is never shown or written to.
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local UI = F.UI
local L = F.L
local D = F.Dialogue

F.AddStrings({
	DLG_BOOK_PAGE = "Page %d",
	DLG_BOOK_PREV = "Previous page",
	DLG_BOOK_NEXT = "Next page",
	DLG_BOOK_TRANSLATING = "Translating...",
}, {
	DLG_BOOK_PAGE = "Página %d",
	DLG_BOOK_PREV = "Página anterior",
	DLG_BOOK_NEXT = "Próxima página",
	DLG_BOOK_TRANSLATING = "Traduzindo...",
})

local WIDTH, HEIGHT = 440, 500
local PAD = 12 -- UI.Window's default padding
local BAR = 16 -- room for the scroll bar
local GAP = T.space.sm
local HEADER_H = 32 -- the item's name (two lines at most); its book / letter / plaque in the medallion
local FOOTER_H = T.size.control
local TEXT_W = WIDTH - PAD * 2 - BAR - 4
local STATUS_W, STATUS_H = 220, 12 -- the translation's progress bar

-- ItemTextFrameMixin:OnLoad's events: given back to the game when we step aside
local GAME_EVENTS = {"ITEM_TEXT_BEGIN", "ITEM_TEXT_TRANSLATION", "ITEM_TEXT_READY", "ITEM_TEXT_CLOSED"}

-- materials drawn as a stone plaque (ItemTextGetMaterial; the others are paper)
local PLAQUE = {Stone = true, Marble = true, Bronze = true, Silver = true}

local window, header, area, content, html, footer, pageText, prev, nextButton, status
local translation = 1 -- the translation's delay (seconds: the bar's maximum)
local quiet -- hidden by the game (ITEM_TEXT_CLOSED) or by us stepping aside: no CloseItemText
local active = false
local hooks = {} -- fn(window) once the window is built (Spoken.lua)

-- fn(window): the window exists (built the first time a text opens)
function D.OnBookBuilt(fn)
	if window then F.Call(fn, window) else hooks[#hooks + 1] = fn end
end

local function Material()
	return ItemTextGetMaterial()
end

local function Fonts()
	-- (this client's SimpleHTML takes the text type first, always; plain text uses "P", as
	-- ItemTextFrame sets it)
	for tag, key in pairs({P = "Dialogue", H1 = "DialogueTitle", H2 = "Heading", H3 = "Heading"}) do
		html:SetFontObject(tag, T.font[key])
	end
	html:SetTextColor("P", T.RGBA("text"))
	for _, tag in ipairs({"H1", "H2", "H3"}) do
		html:SetTextColor(tag, T.RGBA("title"))
	end
end

local function PageButton(parent, direction, tip)
	local button = UI.IconButton(parent, {icon = "chevron", tooltip = tip,
		onClick = function() if direction < 0 then ItemTextPrevPage() else ItemTextNextPage() end end})
	-- (the art points down: a quarter turn either way)
	button.fuiIcon:SetRotation(direction * math.pi / 2)
	return button
end

-- the window's keys (D.Keyboard): Escape closes it, Right or Space and Left turn the page
local function BookKey(key)
	if IsModifierKeyDown() then return false end
	if key == "ESCAPE" then
		window:Hide()
		return true
	elseif (key == "RIGHT" or key == "SPACE") and ItemTextHasNextPage() then
		ItemTextNextPage()
		return true
	elseif key == "LEFT" and ItemTextGetPage() > 1 then
		ItemTextPrevPage()
		return true
	end
	return false
end

local function Build()
	window = UI.Window({name = "ForeverUIBook", title = "", width = WIDTH, height = HEIGHT,
		store = D.db(), key = "bookPosition", strata = "HIGH", medallion = "Media/Dialogue/book",
		onClose = function()
			if not quiet then CloseItemText() end
		end})
	local root = window.content

	header = CreateFrame("Frame", nil, root)
	header:SetPoint("TOPLEFT")
	header:SetPoint("TOPRIGHT")
	header:SetHeight(HEADER_H)
	header.title = T.Text(header, "DialogueTitle")
	header.title:SetWordWrap(true)
	header.title:SetMaxLines(2)
	header.title:SetPoint("LEFT")
	header.title:SetPoint("RIGHT")
	local line = Skin.Line(header, "rimSoft")
	line:SetPoint("BOTTOMLEFT", 0, -GAP)
	line:SetPoint("BOTTOMRIGHT", 0, -GAP)

	footer = CreateFrame("Frame", nil, root)
	footer:SetPoint("BOTTOMLEFT")
	footer:SetPoint("BOTTOMRIGHT")
	footer:SetHeight(FOOTER_H)
	local footerLine = Skin.Line(footer, "line")
	footerLine:SetPoint("TOPLEFT", 0, GAP)
	footerLine:SetPoint("TOPRIGHT", 0, GAP)
	prev = PageButton(footer, -1, L.DLG_BOOK_PREV)
	prev:SetPoint("LEFT")
	nextButton = PageButton(footer, 1, L.DLG_BOOK_NEXT)
	nextButton:SetPoint("RIGHT")
	pageText = T.Text(footer, "Small")
	pageText:SetPoint("CENTER")

	local body = CreateFrame("Frame", nil, root)
	body:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -GAP * 2)
	body:SetPoint("BOTTOMRIGHT", footer, "TOPRIGHT", 0, GAP * 2)
	area, content = UI.ScrollArea(body)
	area:SetPoint("TOPLEFT")
	area:SetPoint("BOTTOMRIGHT", -BAR, 0)

	html = CreateFrame("SimpleHTML", nil, content)
	html:SetPoint("TOPLEFT")
	html:SetWidth(TEXT_W)
	html:SetHeight(1)
	Fonts()

	-- the translation's progress (ITEM_TEXT_TRANSLATION): the game's status bar, as the widgets'
	-- progress bar (every bar's look), filled over the delay while it shows
	status = UI.ProgressBar(body, {width = STATUS_W, height = STATUS_H, color = "accent"})
	status:SetPoint("CENTER")
	status.label = T.Text(status, "Small")
	status.label:SetPoint("BOTTOM", status, "TOP", 0, 4)
	status.label:SetText(L.DLG_BOOK_TRANSLATING)
	status:Hide()
	status:SetScript("OnUpdate", function(self, elapsed)
		self:SetValue(math.min(translation, (self:GetValue() or 0) + elapsed))
	end)

	-- keys, out of combat only (D.Keyboard)
	D.Keyboard(window, BookKey)

	for _, fn in ipairs(hooks) do F.Call(fn, window) end
	wipe(hooks)
end

local function Pager()
	local page, hasNext = ItemTextGetPage(), ItemTextHasNextPage()
	prev:SetShown(page > 1)
	nextButton:SetShown(hasNext)
	pageText:SetText(L.DLG_BOOK_PAGE:format(page))
	pageText:SetShown(hasNext or page > 1)
end

local function Begin()
	if not window then Build() end
	local material = Material()
	local file = "book"
	if ItemTextGetCreator() then
		file = "letter"
	elseif material and PLAQUE[material] then
		file = "plaque"
	end
	window:SetMedallion("Media/Dialogue/" .. file)
	header.title:SetText(ItemTextGetItem() or "")
	-- (the page hides until ITEM_TEXT_READY brings its text)
	area:Hide()
	status:Hide()
	prev:Hide()
	nextButton:Hide()
	pageText:Hide()
end

local function Ready()
	if not window then Begin() end
	local text = ItemTextGetText() or ""
	local creator = ItemTextGetCreator()
	if creator then
		-- as the game closes a letter: "From" and the sender
		text = text .. "\n\n" .. ITEM_TEXT_FROM .. "\n" .. creator .. "\n"
	end
	html:SetWidth(TEXT_W)
	html:SetText(text)
	local height = math.ceil((html.GetContentHeight and html:GetContentHeight()) or 0)
	height = math.max(height, 1)
	html:SetHeight(height)
	content:SetHeight(height + PAD)
	area:SetVerticalScroll(0)
	status:Hide()
	area:Show()
	Pager()
	window:Show()
end

local function Translation(delay)
	if not window then Begin() end
	area:Hide()
	prev:Hide()
	nextButton:Hide()
	pageText:Hide()
	translation = delay or 1
	status:SetMinMax(0, translation)
	status:SetValue(0)
	status:Show()
	window:Show()
end

local function Closed()
	if window and window:IsShown() then
		quiet = true
		window:Hide()
		quiet = nil
	end
end

local HANDLERS = {
	ITEM_TEXT_BEGIN = Begin,
	ITEM_TEXT_READY = Ready,
	ITEM_TEXT_CLOSED = Closed,
	ITEM_TEXT_TRANSLATION = Translation,
	-- (the keys in and out of combat: D.Keyboard)
}

local listener = CreateFrame("Frame")
listener:SetScript("OnEvent", function(_, event, ...)
	F.Call(HANDLERS[event], ...)
end)

local function SetActive(on)
	on = on and true or false
	if on == active then return end
	active = on
	if on then
		if ItemTextFrame then ItemTextFrame:UnregisterAllEvents() end
		for event in pairs(HANDLERS) do
			if D.Valid(event) then listener:RegisterEvent(event) end
		end
	else
		listener:UnregisterAllEvents()
		if ItemTextFrame then
			for _, event in ipairs(GAME_EVENTS) do
				if D.Valid(event) then ItemTextFrame:RegisterEvent(event) end
			end
		end
		Closed()
	end
end

D.OnActive(function(on)
	if D.blocked then return end
	SetActive(on and D.db().dialogueBook)
end)
