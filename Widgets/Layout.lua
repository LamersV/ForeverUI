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
	UI.ProgressBar(parent, opts)       opts.width (200), opts.height (8), opts.color (token,
	                                   "accent"), opts.min/max/value; bar:SetValue(v), SetColor(t)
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

function UI.ProgressBar(parent, opts)
	opts = opts or {}
	local frame = CreateFrame("Frame", nil, parent)
	frame:SetSize(opts.width or 200, opts.height or 8)
	Skin.Box(frame, "control")
	local bar = CreateFrame("StatusBar", nil, frame)
	bar:SetPoint("TOPLEFT", 2, -2)
	bar:SetPoint("BOTTOMRIGHT", -2, 2)
	bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8x8")
	bar:SetMinMaxValues(opts.min or 0, opts.max or 1)
	-- every bar's look (Theme/Bars.lua): our rounded fill over the bar's own
	local round = Bars.RoundFill(bar, "ARTWORK", 1)
	Bars.RoundFillOn(round, bar:GetStatusBarTexture())
	frame.fuiBar = bar
	frame.SetValue, frame.GetValue = BarSetValue, function(self) return self.fuiValue end
	frame.SetMinMax = function(self, min, max) self.fuiBar:SetMinMaxValues(min, max) end
	frame.SetColor = function(self, token) Bars.PaintRoundFill(round, T.RGBA(token)) end
	frame:SetColor(opts.color or "accent")
	frame:SetValue(opts.value or 0)
	return frame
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
