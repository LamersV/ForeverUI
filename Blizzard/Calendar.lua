--[[
	ForeverUI - Calendar: the game's calendar window in our look (see Blizzard/Core.lua for the rules)

	One window like ours (Blizzard/Window.lua): dark body, thin gold rim, our close button; the
	month plate as our title area (the month in our title font, the year under it in our small
	font, the page arrows as our square boxes with chevrons, dimmed while disabled), the filter
	button in our button box. The weekday header as our dark strip with a thin gold line under it,
	the day names in our font, gold (the selected day's column glow tinted cyan). Each of the 42
	days as our card: a dark fill and a neutral rim, a gold rim under the mouse (on the day or
	one of its events), today's rim cyan (its number too), a cyan wash on the selected day, the
	other months' days at a lower alpha under a dark veil; the day number in our number font, top
	left. The event and holiday art (the day's picture, the holiday banner, the pending invite)
	stays the game's. The side windows (holiday, raid, event, create event, mass invite, the
	event and texture pickers) get our body, title font and close button, their buttons our
	button boxes, their check boxes and scroll bars ours; their dropdowns, input boxes and lists
	stay the game's. What everything does stays the game's.

	What this client's code is (Blizzard_Calendar, load on demand; Mainline files):
	  * CalendarFrame (a plain Frame, 659 x 624, toplevel, strata HIGH): its art as textures of its
	    own (CalendarFrame*Texture: the top, sides and bottom; CalendarWeekday1..7Background, 91 x
	    28 from 12, -46; CalendarMonthBackground / CalendarYearBackground, the plates the month and
	    year are anchored on; CalendarLastDayDarkTexture, re-parented to a day by
	    CalendarFrame_SetLastDay; CalendarWeekdaySelectedTexture (ADD), placed over the selected
	    day's weekday by CalendarFrame_SetSelectedDay), never given an alpha. Its font strings
	    CalendarMonthName / CalendarYearName (SetText by CalendarFrame_UpdateTitle) and
	    CalendarWeekday1..7Name (SetText by CalendarFrame_Update), colours from the XML only.
	    CalendarPrevMonthButton / CalendarNextMonthButton (square file art; Enable / Disable by
	    the global CalendarFrame_UpdateMonthOffsetButtons: followed), FilterButton
	    (WowStyle1FilterDropdownTemplate), CalendarCloseButton (UIPanelCloseButton)
	  * CalendarDayButton1..42 (CalendarDayButtonTemplate, 91 x 91, made by CalendarFrame_OnLoad):
	    the parchment as the normal texture (SetTexCoord once by CalendarFrame_InitDay), the ADD
	    highlight (its alpha set by InitDay and CalendarFrame_SetSelectedDay: neutralised black,
	    so whatever alpha the game gives it adds nothing), $parentEventTexture (the day's picture,
	    BORDER), $parentEventBackgroundTexture, $parentPendingInviteTexture, $parentOverlayFrame
	    (the holiday banner), $parentDateFrame ($parentDateFrameDate: SetText only),
	    $parentDarkFrame (raised one level; Top / Bottom shadows given tex coords and the frame
	    shown on another month's day by CalendarFrame_UpdateDay), EventButton1..4.
	    CalendarFrame_Update (followed) fills them; CalendarTodayFrame (CalendarTodayTexture, the
	    pulsing CalendarTodayTextureGlow: ADD, its alpha set every frame: neutralised black) is
	    re-parented to today's button by CalendarFrame_SetToday; CalendarFrame_SetSelectedDay
	    (followed) from a click and from the update. The selected date is the frame's
	    selectedDay / Month / Year (read only), a day's is its day and monthOffset (read only).
	    Hover: the globals CalendarDayButton_OnEnter / OnLeave, called by the day, its events
	    and its "more" arrow with the day (followed)
	  * the side windows (DialogBorderDarkTemplate Border, DialogHeaderTemplate Header with Text,
	    a CalendarEventCloseButtonTemplate close button, UIPanelButtonTemplate buttons with a
	    UI-Button-Borders texture of their own, MinimalScrollBars, UICheckButtonTemplate boxes)

	Taint: as every skin, only looks: our textures are made on the game's frames but kept in
	Blizzard/Window.lua's weak table; art is faded with alpha 0 (the two ADD textures whose alpha
	the game sets are also made black); hooks are hooksecurefunc only (the globals
	CalendarFrame_Update, CalendarFrame_SetSelectedDay, CalendarFrame_UpdateMonthOffsetButtons,
	CalendarDayButton_OnEnter / OnLeave). The frames of ours (a body behind each window, one
	level under it so the window's own text and art stay over it; a frame over each day for its
	rim, wash and veil) take no mouse. The only geometry of the game's we touch is the day
	number's anchor (no code of the game's anchors it again; none of these frames is
	protected). The first pass waits for the end of combat.
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local Kit = F.SkinKit
local IsFrame, Fade, FadeRegions, Sliced = Kit.IsFrame, Kit.Fade, Kit.FadeRegions, Kit.Sliced

F.AddStrings({
	OPT_SKIN_CALENDAR = "Calendar in ForeverUI's look",
	OPT_SKIN_CALENDAR_TIP = "The game's calendar like ForeverUI's windows: dark body, the month title with our page buttons, the weekday header and every day in our cards (today cyan, the selected day washed cyan, the other months' days dimmed), the event windows' bodies, buttons and scroll bars in our look. The event and holiday art stays the game's.",
}, {
	OPT_SKIN_CALENDAR = "Calendário no visual do ForeverUI",
	OPT_SKIN_CALENDAR_TIP = "O calendário do jogo como as janelas do ForeverUI: fundo escuro, o título do mês com nossos botões de página, o cabeçalho dos dias da semana e cada dia nos nossos cartões (hoje em ciano, o dia selecionado com um fundo ciano, os dias dos outros meses escurecidos), o fundo, os botões e as barras de rolagem das janelas de evento no nosso visual. A arte dos eventos e feriados continua do jogo.",
})

local Calendar = {}
local parts = Kit.parts
local window -- CalendarFrame
local dressed = false

local DAYS = 42 -- CALENDAR_MAX_DAYS_PER_MONTH: 6 weeks
local TITLE_H = 46 -- the month plate's band (the weekday header starts 46 down)
local SIDE_TITLE_H = 22 -- the side windows' title (their content starts 26 down)
local SQUARE = 24 -- our box on the page arrows (32 x 32)
local CELL_INSET = 1 -- a day's card: 1 in from its button (the buttons touch: a 2 px gap)
local DARK_ALPHA = 0.5 -- another month's day: our card's alpha times this
local VEIL_ALPHA = 0.4 -- and a dark veil over its art and number (the game's darkening)
local DATE_X, DATE_Y, DATE_SIZE = 6, -5, 13 -- the day number, from the button's top left
local NUMBER_FONT = T.font.Number:GetFont()


--[[ Pieces ]]--

-- texture in token's colour, its alpha times factor (never SetAlpha on ours: it replaces the
-- vertex colour's alpha)
local function Colour(texture, token, factor)
	local r, g, b, a = T.RGBA(token)
	texture:SetVertexColor(r, g, b, a * (factor or 1))
end

-- An ADD texture whose alpha the game sets (a highlight, a pulse): alpha 0 and black, so the
-- alpha the game gives it later adds nothing.
local function Neutralise(texture)
	if not (IsFrame(texture) and texture:IsObjectType("Texture")) then return end
	texture:SetAlpha(0)
	texture:SetVertexColor(0, 0, 0, 0)
end

-- every texture region of frame to alpha 0 but keep
local function FadeRegionsBut(frame, keep)
	if not (IsFrame(frame) and frame.GetRegions) then return end
	for _, region in ipairs({frame:GetRegions()}) do
		if region ~= keep and region:IsObjectType("Texture") then region:SetAlpha(0) end
	end
end

-- Our body behind a window: Kit.Body, its frame one level under the window's, so the window's
-- own font strings and art (the month, the weekday names, a holiday's picture) stay over it.
local function Body(frame, titleH)
	local body = Kit.Body(frame, titleH)
	local level = frame:GetFrameLevel()
	if level > 0 then body:SetFrameLevel(level - 1) end
	return body
end

-- UIPanelButtonTemplate: its three pieces faded (the game gives them files only), our button
-- box; the calendar's frame of UI-Button-Borders around it ($parentBorder) faded too.
local function DressPanelButton(button)
	if not (IsFrame(button) and IsFrame(button.Left) and IsFrame(button.Right)) or parts[button] then return end
	Fade(button.Left)
	Fade(button.Middle)
	Fade(button.Right)
	Fade(button:GetHighlightTexture())
	local name = button.GetName and button:GetName()
	if name then Fade(_G[name .. "Border"]) end
	local fill = Sliced(button, "fill", "BACKGROUND", -8, "raised")
	fill:SetAllPoints(button)
	Sliced(button, "rim", "BORDER", -8, "rimSoft"):SetAllPoints(fill)
	Sliced(button, "rim", "HIGHLIGHT", 0, "rimStrong"):SetAllPoints(fill)
	parts[button] = fill
end


--[[ Window: body, month plate, filter, close ]]--

-- A page arrow: its art faded, our square box and our chevron (dimmed while disabled).
local function DressPage(button, direction)
	if not IsFrame(button) or parts[button] then return end
	Fade(button:GetNormalTexture())
	Fade(button:GetPushedTexture())
	Fade(button:GetDisabledTexture())
	Fade(button:GetHighlightTexture())
	local fill = Sliced(button, "fill", "BACKGROUND", -8, "raised")
	fill:SetSize(SQUARE, SQUARE)
	fill:SetPoint("CENTER")
	Sliced(button, "rim", "BORDER", -8, "rimSoft"):SetAllPoints(fill)
	Sliced(button, "rim", "HIGHLIGHT", 0, "rimStrong"):SetAllPoints(fill)
	local chevron = Kit.Glyph(button, "chevron", 10, "OVERLAY", 1, "text")
	chevron:SetPoint("CENTER", fill)
	Kit.PointChevron(chevron, direction)
	parts[button] = chevron
end

local function PaintPage(button)
	local chevron = IsFrame(button) and parts[button]
	if not IsFrame(chevron) then return end
	chevron:SetVertexColor(T.RGBA(button:IsEnabled() and "text" or "textDisabled"))
end

local function PaintPages()
	PaintPage(_G.CalendarPrevMonthButton)
	PaintPage(_G.CalendarNextMonthButton)
end

-- WowStyle1FilterDropdown: its background atlas faded (set again on each state), our box
local function DressFilter(button)
	if not IsFrame(button) or parts[button] then return end
	Fade(button.Background)
	local fill = Sliced(button, "fill", "BACKGROUND", -8, "raised")
	fill:SetAllPoints(button)
	Sliced(button, "rim", "BORDER", -8, "rimSoft"):SetAllPoints(fill)
	Sliced(button, "rim", "HIGHLIGHT", 0, "rimStrong"):SetAllPoints(fill)
	parts[button] = fill
end

-- The weekday header: our dark strip over the seven (faded) backgrounds on our body, a thin gold
-- line under it; the names in our font, gold; the selected day's column glow (ADD, placed and
-- shown by the game) tinted cyan.
local function DressWeekdays(body)
	local first, last = _G.CalendarWeekday1Background, _G.CalendarWeekday7Background
	if IsFrame(first) and IsFrame(last) then
		local strip = body:CreateTexture(nil, "BACKGROUND", nil, -4)
		strip:SetColorTexture(T.RGBA("control"))
		strip:SetPoint("TOPLEFT", first, "TOPLEFT")
		strip:SetPoint("BOTTOMRIGHT", last, "BOTTOMRIGHT")
		local line = Skin.Line(body, "rim", false, "BORDER")
		line:SetPoint("TOPLEFT", strip, "BOTTOMLEFT")
		line:SetPoint("TOPRIGHT", strip, "BOTTOMRIGHT")
	end
	for i = 1, 7 do
		local name = _G["CalendarWeekday" .. i .. "Name"]
		if Kit.Font(name, "Heading", "gold") then Kit.Shadowed(name) end
	end
	local selected = _G.CalendarWeekdaySelectedTexture
	if IsFrame(selected) and selected:IsObjectType("Texture") then
		selected:SetDesaturated(true)
		Colour(selected, "accent", 0.7)
	end
end

local function DressWindow()
	local body = Body(window, TITLE_H)
	-- the frame's art (the weekday glow is tinted, not faded)
	FadeRegionsBut(window, _G.CalendarWeekdaySelectedTexture)
	Fade(_G.CalendarLastDayDarkTexture) -- (re-parented to a day by the game: alpha holds)
	-- the month plate: the month and year in our fonts (their faded plates stay their anchors)
	if Kit.Font(_G.CalendarMonthName, "Title", "title") then Kit.Shadowed(_G.CalendarMonthName) end
	if Kit.Font(_G.CalendarYearName, "Small", "textMuted") then Kit.Shadowed(_G.CalendarYearName) end
	F.Call(DressPage, _G.CalendarPrevMonthButton, "left")
	F.Call(DressPage, _G.CalendarNextMonthButton, "right")
	PaintPages()
	F.Call(DressFilter, window.FilterButton)
	Kit.TitleButton(_G.CalendarCloseButton, Kit.TITLE_RIGHT, "close")
	F.Call(DressWeekdays, body)
end


--[[ Days ]]--

-- the month and year of each month offset the grid shows (-1, 0, 1), as the game reads them
local function ShownMonths()
	local months = {}
	local api = _G.C_Calendar
	if not (type(api) == "table" and type(api.GetMonthInfo) == "function") then return months end
	for offset = -1, 1 do
		local ok, info = pcall(api.GetMonthInfo, offset)
		if ok and type(info) == "table" then months[offset] = info end
	end
	return months
end

local function IsSelected(button, months)
	local day, info = button.day, months[button.monthOffset]
	if not (day and info and window.selectedDay) then return false end
	return day == window.selectedDay and info.month == window.selectedMonth and info.year == window.selectedYear
end

-- The day's card in its state: another month's day dimmed (the game shows its dark frame),
-- today's rim and number cyan (the game's today frame is on it), the selected day washed cyan.
local function PaintCell(button, months)
	local cell = parts[button]
	if type(cell) ~= "table" or not cell.cell then return end
	-- (alpha holds; faded again in case another addon showed them)
	Fade(button:GetNormalTexture())
	Neutralise(button:GetHighlightTexture())
	local dark = IsFrame(cell.darkFrame) and cell.darkFrame:IsShown() or false
	local today = _G.CalendarTodayFrame
	local isToday = IsFrame(today) and today:IsShown() and today:GetParent() == button or false
	local factor = dark and DARK_ALPHA or 1
	Colour(cell.fill, "surface", factor)
	Colour(cell.rim, isToday and "accent" or "edge", isToday and 1 or factor)
	cell.veil:SetShown(dark)
	cell.wash:SetShown(IsSelected(button, months))
	-- (the hooks show / hide it; a leave the window's closing swallowed is righted here)
	cell.hover:SetShown(button:IsVisible() and button:IsMouseOver() and true or false)
	if cell.date then cell.date:SetTextColor(T.RGBA(isToday and "accent" or "text")) end
end

local function PaintCells()
	if not window then return end
	local months = ShownMonths()
	for i = 1, DAYS do
		local button = _G["CalendarDayButton" .. i]
		if IsFrame(button) then PaintCell(button, months) end
	end
end

-- A day: the parchment faded and the highlight neutralised, the game's darkening faded; our
-- fill on the button, and over its art (the event picture, the holiday banner) a frame of ours
-- (no mouse) with the veil, the wash, the rim and the gold rim under the mouse; the number in
-- our number font, top left.
local function DressCell(button)
	if parts[button] then return end
	local name = button:GetName()
	if not name then return end
	Fade(button:GetNormalTexture())
	Neutralise(button:GetHighlightTexture())
	local darkFrame = _G[name .. "DarkFrame"]
	Fade(_G[name .. "DarkFrameTop"])
	Fade(_G[name .. "DarkFrameBottom"])

	local fill = Sliced(button, "fill", "BACKGROUND", -8, "surface")
	fill:SetPoint("TOPLEFT", button, "TOPLEFT", CELL_INSET, -CELL_INSET)
	fill:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", -CELL_INSET, CELL_INSET)

	-- (the dark frame is the highest of the day's own frames: one level over the banner and
	-- the events; ours on its level, its shadows faded)
	local over = CreateFrame("Frame", nil, button)
	over:SetAllPoints(button)
	local level = button:GetFrameLevel() + 2
	if IsFrame(darkFrame) then level = math.max(level, darkFrame:GetFrameLevel()) end
	over:SetFrameLevel(level)
	local veil = Sliced(over, "fill", "BACKGROUND", -8)
	veil:SetAllPoints(fill)
	veil:SetVertexColor(0, 0, 0, VEIL_ALPHA)
	veil:Hide()
	local wash = Sliced(over, "fill", "BACKGROUND", -7, "accentSoft")
	wash:SetAllPoints(fill)
	wash:Hide()
	local rim = Sliced(over, "rim", "BORDER", -8, "edge")
	rim:SetAllPoints(fill)
	local hover = Sliced(over, "rim", "BORDER", -7, "rimStrong")
	hover:SetAllPoints(fill)
	hover:Hide()

	local date = _G[name .. "DateFrameDate"]
	if IsFrame(date) and date:IsObjectType("FontString") then
		if NUMBER_FONT then date:SetFont(NUMBER_FONT, DATE_SIZE, "") end
		Kit.Shadowed(date)
		date:ClearAllPoints()
		date:SetPoint("TOPLEFT", button, "TOPLEFT", DATE_X, DATE_Y)
	else
		date = nil
	end
	parts[button] = {cell = true, fill = fill, rim = rim, wash = wash, veil = veil, hover = hover,
		darkFrame = darkFrame, date = date}
end

local function Hover(button, shown)
	local cell = parts[button]
	if type(cell) == "table" and cell.cell then cell.hover:SetShown(shown) end
end

local function DressCells()
	for i = 1, DAYS do
		local button = _G["CalendarDayButton" .. i]
		if IsFrame(button) then F.Call(DressCell, button) end
	end
	-- today: the gold frame faded, its pulsing glow (alpha set every frame) neutralised
	Fade(_G.CalendarTodayTexture)
	Neutralise(_G.CalendarTodayTextureGlow)
	PaintCells()
end


--[[ Side windows: holiday, raid, event, create event, mass invite, pickers ]]--

-- Our body and title, the dialog border and the header's art faded, our close button.
local function DressSide(frame, close)
	if not IsFrame(frame) or parts[frame] then return end
	Body(frame, SIDE_TITLE_H)
	Fade(frame.Border)
	local header = frame.Header
	if IsFrame(header) then
		FadeRegions(header)
		if Kit.Font(header.Text, "Title", "title", true) then Kit.Shadowed(header.Text) end
	end
	local name = frame:GetName()
	if name then Fade(_G[name .. "ButtonBackground"]) end -- (the bar of button borders)
	Kit.TitleButton(close, Kit.TITLE_RIGHT, "close")
end

-- a divider of the game's faded, our line through it
local function DressDivider(owner, divider)
	if not (IsFrame(owner) and IsFrame(divider)) or parts[divider] then return end
	Fade(divider)
	local line = Skin.Line(owner, "rimSoft", false, "BORDER")
	line:SetPoint("LEFT", divider, "LEFT", T.space.sm, 0)
	line:SetPoint("RIGHT", divider, "RIGHT", -T.space.sm, 0)
	parts[divider] = line
end

local function ScrollBarOf(frame)
	return IsFrame(frame) and frame.ScrollBar or nil
end

local function DressButtons(names)
	for _, name in ipairs(names) do F.Call(DressPanelButton, _G[name]) end
end

local function DressSides()
	F.Call(DressSide, _G.CalendarViewHolidayFrame, _G.CalendarViewHolidayCloseButton)
	F.Call(DressSide, _G.CalendarViewRaidFrame, _G.CalendarViewRaidCloseButton)

	local view = _G.CalendarViewEventFrame
	F.Call(DressSide, view, _G.CalendarViewEventCloseButton)
	F.Call(DressDivider, _G.CalendarViewEventInviteListSection, _G.CalendarViewEventDivider)
	DressButtons({"CalendarViewEventAcceptButton", "CalendarViewEventTentativeButton",
		"CalendarViewEventDeclineButton", "CalendarViewEventRemoveButton"})
	F.Call(Kit.ScrollBar, ScrollBarOf(_G.CalendarViewEventDescriptionContainer))
	F.Call(Kit.ScrollBar, ScrollBarOf(_G.CalendarViewEventInviteList))

	F.Call(DressSide, _G.CalendarCreateEventFrame, _G.CalendarCreateEventCloseButton)
	F.Call(DressDivider, _G.CalendarCreateEventInviteListSection, _G.CalendarCreateEventDivider)
	F.Call(Kit.Check, _G.CalendarCreateEventAutoApproveCheck)
	F.Call(Kit.Check, _G.CalendarCreateEventLockEventCheck)
	DressButtons({"CalendarCreateEventInviteButton", "CalendarCreateEventMassInviteButton",
		"CalendarCreateEventRaidInviteButton", "CalendarCreateEventCreateButton"})
	F.Call(Kit.ScrollBar, ScrollBarOf(_G.CalendarCreateEventDescriptionContainer))
	F.Call(Kit.ScrollBar, ScrollBarOf(_G.CalendarCreateEventInviteList))

	F.Call(DressSide, _G.CalendarMassInviteFrame, _G.CalendarMassInviteCloseButton)
	DressButtons({"CalendarMassInviteAcceptButton"})

	-- (the pickers close with a button of the bottom bar: no title button)
	local picker = _G.CalendarEventPickerFrame
	F.Call(DressSide, picker)
	DressButtons({"CalendarEventPickerCloseButton"})
	F.Call(Kit.ScrollBar, ScrollBarOf(picker))

	local textures = _G.CalendarTexturePickerFrame
	F.Call(DressSide, textures)
	DressButtons({"CalendarTexturePickerCancelButton", "CalendarTexturePickerAcceptButton"})
	F.Call(Kit.ScrollBar, ScrollBarOf(textures))
end


--[[ Setup ]]--

local function Hook(name, fn)
	if type(_G[name]) == "function" then hooksecurefunc(name, fn) end
end

local function Setup()
	if dressed then return end
	local frame = _G.CalendarFrame
	-- not the frame we know (the month plate and the 42 days): nothing is touched
	if not (IsFrame(frame) and IsFrame(_G.CalendarMonthName) and IsFrame(_G.CalendarDayButton1)
		and IsFrame(_G["CalendarDayButton" .. DAYS])) then
		return
	end
	if InCombatLockdown() then
		F:RegisterEventOnce("PLAYER_REGEN_ENABLED", function() F.Call(Setup) end)
		return
	end
	dressed = true
	window = frame

	-- (each part on its own: one that fails leaves the others dressed)
	F.Call(DressWindow)
	F.Call(DressCells)
	F.Call(DressSides)
	Hook("CalendarFrame_Update", function() F.Call(PaintCells) end)
	Hook("CalendarFrame_SetSelectedDay", function() F.Call(PaintCells) end)
	Hook("CalendarFrame_UpdateMonthOffsetButtons", function() F.Call(PaintPages) end)
	Hook("CalendarDayButton_OnEnter", function(button) F.Call(Hover, button, true) end)
	Hook("CalendarDayButton_OnLeave", function(button) F.Call(Hover, button, false) end)
end

function Calendar.Apply()
	Kit.WhenLoaded("Blizzard_Calendar", function() Kit.OutOfCombat(Setup) end)
end

F.Skins:Register("calendar", Calendar)
