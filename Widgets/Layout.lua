--[[
	ForeverUI - page elements

	UI.Header(parent, text, width)     section title in gold with a thin gold line after it
	UI.Separator(parent, width)        a neutral 1-pixel line
	UI.Note(parent, text, width)       grey wrapped text (descriptions, hints)
	UI.Card(parent, opts)              a dark box that groups controls; opts.width/height,
	                                   opts.title (a header inside), card.content (inside area)
	UI.ProgressBar(parent, opts)       opts.width (200), opts.height (8), opts.color (token,
	                                   "accent"), opts.min/max/value; bar:SetValue(v), SetColor(t)
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local UI = F.UI


function UI.Header(parent, text, width)
	local header = CreateFrame("Frame", nil, parent)
	header:SetSize(width or 300, 20)
	local label = UI.Label(header, text, "Heading")
	label:SetPoint("LEFT")
	local line = Skin.Line(header, "rimSoft")
	line:SetPoint("LEFT", label, "RIGHT", T.space.sm, 0)
	line:SetPoint("RIGHT")
	header.fuiLabel = label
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
		top = T.space.sm + 20 + T.space.sm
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
	-- every bar's look: our rounded fill over the bar's own (Blizzard/Window.lua's Kit, loaded
	-- after this file: read when a bar is made)
	local Kit = F.SkinKit
	local round = Kit.RoundFill(bar, "ARTWORK", 1)
	Kit.RoundFillOn(round, bar:GetStatusBarTexture())
	frame.fuiBar = bar
	frame.SetValue, frame.GetValue = BarSetValue, function(self) return self.fuiValue end
	frame.SetMinMax = function(self, min, max) self.fuiBar:SetMinMaxValues(min, max) end
	frame.SetColor = function(self, token) Kit.PaintRoundFill(round, T.RGBA(token)) end
	frame:SetColor(opts.color or "accent")
	frame:SetValue(opts.value or 0)
	return frame
end
