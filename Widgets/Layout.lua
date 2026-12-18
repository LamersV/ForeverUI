--[[
	ForeverUI - page elements

	UI.Header(parent, text, width)     section title in gold with a thin gold line after it
	                                   (header.fuiLabel, header.fuiLine: re-anchor its right end
	                                   to leave room for a link)
	UI.Separator(parent, width)        a neutral 1-pixel line
	UI.Divider(parent, height)         a short vertical line between items of a row (links)
	UI.Section(parent, opts)           a collapsible section: a gold title with +/- and a gold rule,
	                                   section.Content (opts.height high); opts.title, opts.height,
	                                   opts.onToggle(section), opts.static (no folding),
	                                   opts.changedTip (a folded section whose section.IsChanged()
	                                   is true shows a warning dot with this tip);
	                                   section:SetCollapsed(b), section:Refresh(), section.Header
	UI.Note(parent, text, width)       grey wrapped text (descriptions, hints)
	UI.Card(parent, opts)              a dark box that groups controls; opts.width/height,
	                                   opts.title (a header inside), card.content (inside area)
	UI.ProgressBar(parent, opts)       opts.width (200), opts.height (8: the whole bar, its track
	                                   included; the fill 2 in), opts.color (token, "accent"),
	                                   opts.min/max/value; opts.text: a centred text over the fill
	                                   (opts.font, "Number"): bar:SetText(text), bar.text;
	                                   bar:SetValue(v), SetMinMax(min, max), SetColor(token),
	                                   SetColorRGB(r, g, b). The track is Bars.Track's, on the
	                                   bar's own frame: it hides with the bar
	UI.Quantity(parent, opts)          "−", a number box, "+" and a "Max" link in a row (one frame
	                                   as wide as they are): opts.max() (the most allowed; default
	                                   none), opts.step (1, or a function), opts.width (the box,
	                                   44), opts.digits (3), opts.maxText / opts.maxTip (the link:
	                                   L.WIN_MAX; none without), opts.value (1), opts.onChange(v)
	                                   after each change the player makes; q:GetValue(),
	                                   q:SetValue(v, silent) (kept between 1 and max()), q:SetEnabled(b)
	UI.DetailCard(parent, opts)        a card on the right of a page (a list item's details, as the
	                                   guild's member, the friend's): see the comment at its code
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local Bars = T.Bars
local UI = F.UI


function UI.Header(parent, text, width)
	local header = CreateFrame("Frame", nil, parent)
	header:SetSize(width or 300, T.size.textLine)
	local label = UI.Label(header, text, "Heading")
	label:SetPoint("LEFT")
	local line = Skin.Line(header, "rimSoft")
	line:SetPoint("LEFT", label, "RIGHT", T.space.sm, 0)
	line:SetPoint("RIGHT")
	header.fuiLabel, header.fuiLine = label, line
	header.SetLabel = function(self, value) self.fuiLabel:SetText(value or "") end
	return header
end

function UI.Separator(parent, width)
	local holder = CreateFrame("Frame", nil, parent)
	holder:SetSize(width or 300, 1)
	local line = Skin.Line(holder, "line")
	line:SetPoint("LEFT")
	line:SetPoint("RIGHT")
	return holder
end

function UI.Divider(parent, height)
	local line = Skin.Line(parent, "edgeHover", true, "OVERLAY")
	line:SetHeight(height or 10)
	return line
end

function UI.Note(parent, text, width)
	local holder = CreateFrame("Frame", nil, parent)
	holder:SetWidth(width or 300)
	local label = UI.Label(holder, nil, "Small")
	label:SetPoint("TOPLEFT")
	label:SetWidth(width or 300)
	label:SetWordWrap(true)
	label:SetJustifyV("TOP")
	holder.fuiLabel = label
	holder.SetLabel = function(self, value)
		self.fuiLabel:SetText(value or "")
		self:SetHeight(math.max(1, math.ceil(self.fuiLabel:GetStringHeight())))
	end
	holder:SetLabel(text)
	return holder
end

function UI.Card(parent, opts)
	opts = opts or {}
	local card = CreateFrame("Frame", nil, parent)
	card:SetSize(opts.width or 300, opts.height or 100)
	Skin.Box(card, "card")
	local top = T.space.md
	if opts.title then
		local header = UI.Header(card, opts.title)
		header:SetPoint("TOPLEFT", T.space.md, -T.space.sm)
		header:SetPoint("TOPRIGHT", -T.space.md, -T.space.sm)
		card.fuiHeader = header
		top = T.space.sm + T.size.textLine + T.space.sm
	end
	local content = CreateFrame("Frame", nil, card)
	content:SetPoint("TOPLEFT", T.space.md, -top)
	content:SetPoint("BOTTOMRIGHT", -T.space.md, T.space.md)
	card.content = content
	return card
end


--[[ Progress bar ]]--

local function BarSetValue(self, value)
	self.fuiValue = value
	self.fuiBar:SetValue(value)
end

local BAR_INSET = 2 -- the fill inside the track (Bars.Track's outset)

function UI.ProgressBar(parent, opts)
	opts = opts or {}
	local frame = CreateFrame("Frame", nil, parent)
	frame:SetSize(opts.width or 200, opts.height or 8)
	local bar = CreateFrame("StatusBar", nil, frame)
	bar:SetPoint("TOPLEFT", BAR_INSET, -BAR_INSET)
	bar:SetPoint("BOTTOMRIGHT", -BAR_INSET, BAR_INSET)
	bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8x8")
	bar:SetMinMaxValues(opts.min or 0, opts.max or 1)
	-- every bar's look (Theme/Bars.lua): the dark track and its soft gold rim on this frame (they
	-- hide with it), our rounded fill over the bar's own
	Bars.Track(frame, bar, BAR_INSET, BAR_INSET, "OVERLAY", 2)
	local round = Bars.RoundFill(bar, "ARTWORK", 1)
	Bars.RoundFillOn(round, bar:GetStatusBarTexture())
	frame.fuiBar = bar
	frame.SetValue, frame.GetValue = BarSetValue, function(self) return self.fuiValue end
	frame.SetMinMax = function(self, min, max) self.fuiBar:SetMinMaxValues(min, max) end
	frame.SetColor = function(self, token) Bars.PaintRoundFill(round, T.RGBA(token)) end
	frame.SetColorRGB = function(self, r, g, b) Bars.PaintRoundFill(round, r, g, b) end
	if opts.text then
		local text = UI.Label(bar, nil, opts.font or "Number", "OVERLAY")
		text:SetPoint("CENTER")
		text:SetShadowOffset(1, -1)
		frame.text = text
		frame.SetText = function(self, value) self.text:SetText(value or "") end
	end
	frame:SetColor(opts.color or "accent")
	frame:SetValue(opts.value or 0)
	return frame
end


--[[ Quantity: − [n] + Max ]]--

local QTY_STEP = T.size.controlSmall -- the − and + buttons

function UI.Quantity(parent, opts)
	opts = opts or {}
	local q = CreateFrame("Frame", nil, parent)
	q:SetHeight(T.size.control)
	local value = 1

	local function Top()
		local top = opts.max and tonumber(opts.max()) or math.huge
		return math.max(1, math.floor(top))
	end
	local function Step()
		local step = opts.step
		if type(step) == "function" then step = step() end
		return math.max(1, math.floor(tonumber(step) or 1))
	end
	local function Set(v, silent)
		value = math.max(1, math.min(math.floor(tonumber(v) or 1), Top()))
		q.box:SetValue(value, true)
		if not silent and opts.onChange then F.Call(opts.onChange, value, q) end
	end

	local small, gap = T.space.xs, T.space.sm
	q.minus = UI.IconButton(q, {icon = "minus", size = QTY_STEP, iconSize = T.size.glyphSmall,
		onClick = function() Set(value - Step()) end})
	q.minus:SetPoint("LEFT")
	local boxW = opts.width or 44
	q.box = UI.Input(q, {width = boxW, numeric = true, maxLetters = opts.digits or 3, value = 1,
		onCommit = function(text) Set(text) end})
	q.box:SetJustifyH("CENTER")
	q.box:SetPoint("LEFT", q.minus, "RIGHT", small, 0)
	q.plus = UI.IconButton(q, {icon = "plus", size = QTY_STEP, iconSize = T.size.glyphSmall,
		onClick = function() Set(value + Step()) end})
	q.plus:SetPoint("LEFT", q.box, "RIGHT", small, 0)
	local width = QTY_STEP + small + boxW + small + QTY_STEP
	if opts.maxText then
		q.max = UI.Link(q, {text = opts.maxText, onClick = function() Set(Top()) end})
		q.max:SetPoint("LEFT", q.plus, "RIGHT", gap, 0)
		UI.AttachTooltip(q.max, opts.maxTip)
		width = width + gap + q.max:GetWidth()
	end
	q:SetWidth(width)

	function q:GetValue() return value end
	function q:SetValue(v, silent) Set(v, silent) end
	function q:SetEnabled(enabled)
		for _, part in ipairs({self.minus, self.box, self.plus, self.max}) do
			if part and part.SetEnabled then part:SetEnabled(enabled) end
		end
	end

	Set(opts.value or 1, true)
	return q
end


--[[ Detail card: an item's details at the right of a page ]]--

-- UI.DetailCard(parent, opts): from opts.top (the y of its top under the parent's top, 0) to the
-- parent's foot at its right, opts.width (240) wide, hidden until card:Open(true). opts.list: the
-- list it narrows while shown (its BOTTOMRIGHT on the card's left; on the parent's when hidden).
-- opts.onClose(): its close button.
-- The head: card.icon (32, top left), card.name (Heading) and card.sub (Small) right of it.
-- Then, top to bottom, each under the one before:
--	card:AddLine(font)          a line of text as wide as the inside (Body; one line)
--	card:AddRule()              a thin neutral line
--	card:AddBlock(title, edit)  a titled block: {head (SmallTitle), label (SmallText, wrapped),
--	                            edit}; edit = {text, onClick}: a link at the title's right.
--	                            card:SetBlock(block, text, empty, canEdit) shows it (empty in
--	                            grey when text is ""; the link unless canEdit is false),
--	                            card:HideBlock(block)
-- At the foot:
--	card:AddButtons(first, second)  two buttons side by side ({text, onClick}; the first the
--	                            primary unless first.style) over the links' rule: card.buttons
--	card:AddLinks(links)        {{key, text, onClick}, ...} in a row at the very foot: card.links[key];
--	                            card:PlaceLinks() lays out those shown, left to right, and the
--	                            rule over them while one shows
local CARD_W, CARD_ICON = 240, 32

local function CardNext(card, region, gap)
	local last = card.fuiLast
	if last then
		region:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -gap)
	else
		region:SetPoint("TOPLEFT", card.icon, "BOTTOMLEFT", 0, -T.space.md)
	end
	card.fuiLast = region
end

local function CardFootRule(card)
	if not card.footRule then
		local y = T.space.md + T.size.link + T.space.sm
		local rule = Skin.Line(card, "line")
		rule:SetPoint("BOTTOMLEFT", T.space.md, y)
		rule:SetPoint("BOTTOMRIGHT", -T.space.md, y)
		card.footRule = rule
	end
	return card.footRule
end

local Card = {}

function Card:AddLine(font)
	local label = UI.Label(self, nil, font or "Body")
	CardNext(self, label, self.fuiLast and T.space.xs or T.space.md)
	label:SetWidth(self.fuiInner)
	return label
end

function Card:AddRule()
	local line = Skin.Line(self, "line")
	CardNext(self, line, T.space.md)
	line:SetWidth(self.fuiInner)
	return line
end

function Card:AddBlock(title, edit)
	local block = {}
	block.head = UI.Label(self, title, "SmallTitle")
	CardNext(self, block.head, T.space.md)
	block.label = UI.Label(self, nil, "SmallText")
	block.label:SetPoint("TOPLEFT", block.head, "BOTTOMLEFT", 0, -T.space.xs)
	block.label:SetWidth(self.fuiInner)
	block.label:SetJustifyH("LEFT")
	block.label:SetWordWrap(true)
	if edit then
		block.edit = UI.Link(self, {text = edit.text or edit[1], onClick = edit.onClick or edit[2]})
		block.edit:SetPoint("TOPRIGHT", block.head, "TOPLEFT", self.fuiInner + T.space.xs, 2)
	end
	self.fuiLast = block.label
	return block
end

function Card:SetBlock(block, text, empty, canEdit)
	text = text or ""
	block.label:SetText(text ~= "" and text or (empty or ""))
	block.label:SetTextColor(T.RGBA(text ~= "" and "text" or "textMuted"))
	block.head:Show()
	block.label:Show()
	if block.edit then block.edit:SetShown(canEdit ~= false) end
end

function Card:HideBlock(block)
	block.head:Hide()
	block.label:Hide()
	if block.edit then block.edit:Hide() end
end

function Card:AddButtons(first, second)
	local rule = CardFootRule(self)
	local gap = T.space.sm
	local half = math.floor((self.fuiInner - gap) / 2)
	local a = UI.Button(self, {text = first.text or first[1], style = first.style or "primary", width = half,
		onClick = first.onClick or first[2]})
	a:SetPoint("BOTTOMLEFT", rule, "TOPLEFT", 0, gap)
	self.buttons = {a}
	if second then
		local b = UI.Button(self, {text = second.text or second[1], style = second.style, width = half,
			onClick = second.onClick or second[2]})
		b:SetPoint("LEFT", a, "RIGHT", gap, 0)
		self.buttons[2] = b
	end
	return a, self.buttons[2]
end

function Card:AddLinks(links)
	CardFootRule(self)
	self.links, self.fuiLinkOrder = self.links or {}, self.fuiLinkOrder or {}
	for _, spec in ipairs(links) do
		local link = UI.Link(self, {text = spec.text or spec[2], onClick = spec.onClick or spec[3]})
		self.links[spec.key or spec[1]] = link
		self.fuiLinkOrder[#self.fuiLinkOrder + 1] = link
	end
	return self.links
end

function Card:PlaceLinks()
	local x = 0
	for _, link in ipairs(self.fuiLinkOrder or {}) do
		if link:IsShown() then
			link:ClearAllPoints()
			link:SetPoint("BOTTOMLEFT", T.space.md + x, T.space.md)
			x = x + link:GetWidth() + T.space.sm
		end
	end
	CardFootRule(self):SetShown(x > 0)
end

function Card:Open(shown)
	shown = shown and true or false
	if self:IsShown() == shown then return end
	self:SetShown(shown)
	local list = self.fuiList
	if not list then return end
	if shown then
		list:SetPoint("BOTTOMRIGHT", self, "BOTTOMLEFT", -T.space.sm, 0)
	else
		list:SetPoint("BOTTOMRIGHT", self:GetParent(), "BOTTOMRIGHT")
	end
end

function UI.DetailCard(parent, opts)
	opts = opts or {}
	local width = opts.width or CARD_W
	local pad, gap, small = T.space.md, T.space.sm, T.space.xs
	local card = CreateFrame("Frame", nil, parent)
	card:SetWidth(width)
	card:SetPoint("TOPRIGHT", 0, opts.top or 0)
	card:SetPoint("BOTTOMRIGHT")
	Skin.Box(card, "card")
	card:Hide()
	for key, func in pairs(Card) do card[key] = func end
	card.fuiInner, card.fuiList = width - 2 * pad, opts.list

	local close = UI.IconButton(card, {icon = "close", size = T.size.controlSmall, tooltip = CLOSE,
		onClick = function() if opts.onClose then opts.onClose() end end})
	close:SetPoint("TOPRIGHT", -small, -small)
	card.close = close

	-- (the name and the line under it short of the close button)
	local nameW = width - pad - CARD_ICON - gap - (T.size.controlSmall + 2 * small)
	card.icon = card:CreateTexture(nil, "ARTWORK")
	card.icon:SetSize(CARD_ICON, CARD_ICON)
	card.icon:SetPoint("TOPLEFT", pad, -pad)
	card.name = UI.Label(card, nil, "Heading")
	card.name:SetPoint("TOPLEFT", card.icon, "TOPRIGHT", gap, -1)
	card.name:SetWidth(nameW)
	card.sub = UI.Label(card, nil, "Small")
	card.sub:SetPoint("TOPLEFT", card.name, "BOTTOMLEFT", 0, -3)
	card.sub:SetWidth(nameW)
	return card
end


--[[ Collapsible section ]]--

local SECTION_HEADER, SECTION_RULE_GAP, SECTION_CONTENT_GAP = T.size.label, T.space.xs, T.space.xs

local function PaintSectionHeader(header)
	local token = header.fuiHover and "text" or "title"
	header.Text:SetTextColor(T.RGBA(token))
	header.Icon:SetVertexColor(T.RGBA(token))
end

local function SectionRefresh(self)
	local collapsed = self.collapsed
	self.Header.Icon:SetTexture(T.Texture(collapsed and "plus" or "minus"))
	self.Content:SetShown(not collapsed)
	self.Warning:SetShown(collapsed and self:IsChanged() or false)
	self:SetHeight(SECTION_HEADER + SECTION_RULE_GAP + 1
		+ (collapsed and 0 or (SECTION_CONTENT_GAP + self.contentHeight)))
end

local function SectionSetCollapsed(self, collapsed)
	self.collapsed = collapsed and true or false
	self:Refresh()
end

function UI.Section(parent, opts)
	opts = opts or {}
	local section = CreateFrame("Frame", nil, parent)
	section.contentHeight = opts.height or 0

	local header = CreateFrame("Button", nil, section)
	header:SetPoint("TOPLEFT")
	header:SetPoint("TOPRIGHT")
	header:SetHeight(SECTION_HEADER)
	local icon = Skin.Glyph(header, "minus", T.size.glyphSmall, "ARTWORK", nil, "title")
	icon:SetPoint("LEFT")
	header.Icon = icon
	local text = UI.Label(header, opts.title, "Heading")
	if opts.static then
		icon:Hide()
		text:SetPoint("LEFT")
	else
		text:SetPoint("LEFT", icon, "RIGHT", T.space.xs + 2, 0)
	end
	header.Text = text
	section.Header = header

	local warning = CreateFrame("Frame", nil, header)
	warning:SetSize(T.size.glyph, T.size.glyph)
	warning:SetPoint("LEFT", text, "RIGHT", T.space.xs, 0)
	Skin.Glyph(warning, "dot", 8, "ARTWORK", nil, "warning"):SetPoint("CENTER")
	if opts.changedTip then
		warning:SetScript("OnEnter", function(self) UI.ShowTooltip(self, opts.changedTip) end)
		warning:SetScript("OnLeave", UI.HideTooltip)
	end
	warning:Hide()
	section.Warning = warning

	local rule = Skin.Line(section, "rimSoft")
	rule:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -SECTION_RULE_GAP)
	rule:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", 0, -SECTION_RULE_GAP)
	section.Rule = rule

	local content = CreateFrame("Frame", nil, section)
	content:SetPoint("TOPLEFT", rule, "BOTTOMLEFT", 0, -SECTION_CONTENT_GAP)
	content:SetPoint("TOPRIGHT", rule, "BOTTOMRIGHT", 0, -SECTION_CONTENT_GAP)
	content:SetHeight(section.contentHeight)
	section.Content = content

	-- true when what the section holds differs from its defaults (set by the caller)
	section.IsChanged = function() return false end
	section.Refresh, section.SetCollapsed = SectionRefresh, SectionSetCollapsed

	if not opts.static then
		header:SetScript("OnEnter", function(self) self.fuiHover = true; PaintSectionHeader(self) end)
		header:SetScript("OnLeave", function(self) self.fuiHover = false; PaintSectionHeader(self) end)
		header:SetScript("OnClick", function()
			T.Play("click")
			section:SetCollapsed(not section.collapsed)
			if opts.onToggle then opts.onToggle(section) end
		end)
	end

	section:SetCollapsed(false)
	return section
end
