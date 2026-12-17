--[[
	ForeverUI - colour swatch

	UI.ColorSwatch(parent, opts)
		opts.label, opts.color = {r, g, b, a}, opts.hasAlpha (opacity slider in the picker)
		opts.onChange(color)   live while picking; {r, g, b, a} (a copy)
		opts.tooltip

	A click opens the game's colour picker; Cancel there puts the previous colour back.
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local UI = F.UI

local BOX = T.size.check + 2

local function Copy(color)
	return {color[1] or color.r or 1, color[2] or color.g or 1, color[3] or color.b or 1, color[4] or color.a or 1}
end

local function SetValue(self, color, silent)
	self.fuiColor = Copy(color or {1, 1, 1, 1})
	local c = self.fuiColor
	self.fuiSample:SetColorTexture(c[1], c[2], c[3], c[4])
	if not silent then UI.Notify(self, Copy(c)) end
end

local function Open(self)
	local start = Copy(self.fuiColor)
	local function Picked()
		local r, g, b = ColorPickerFrame:GetColorRGB()
		local a = start[4]
		if self.fuiHasAlpha and ColorPickerFrame.GetColorAlpha then a = ColorPickerFrame:GetColorAlpha() end
		self:SetValue({r, g, b, a})
	end
	ColorPickerFrame:SetupColorPickerAndShow({
		r = start[1], g = start[2], b = start[3], opacity = start[4],
		hasOpacity = self.fuiHasAlpha and true or false,
		swatchFunc = Picked,
		opacityFunc = Picked,
		cancelFunc = function() self:SetValue(start) end,
	})
end

function UI.ColorSwatch(parent, opts)
	opts = opts or {}
	local swatch = CreateFrame("Button", nil, parent)
	UI.Mixin(swatch)
	swatch:SetHeight(math.max(BOX, T.size.textLine))

	local box = CreateFrame("Frame", nil, swatch)
	box:SetSize(BOX, BOX)
	box:SetPoint("LEFT")
	Skin.Box(box, "control")
	local sample = box:CreateTexture(nil, "ARTWORK")
	sample:SetPoint("TOPLEFT", 3, -3)
	sample:SetPoint("BOTTOMRIGHT", -3, 3)
	swatch.fuiSample = sample

	local label = UI.Label(swatch, opts.label, "Body")
	label:SetPoint("LEFT", box, "RIGHT", T.space.sm, 0)
	swatch.fuiLabel = label
	swatch:SetWidth(BOX + T.space.sm + math.ceil(label:GetUnboundedStringWidth()) + 2)

	swatch.fuiHasAlpha, swatch.fuiOnChange = opts.hasAlpha, opts.onChange
	swatch.SetValue, swatch.GetValue = SetValue, function(self) return Copy(self.fuiColor) end
	swatch.SetLabel = function(self, text) self.fuiLabel:SetText(text or "") end

	UI.Interactive(swatch, box)
	swatch:SetScript("OnClick", function(self)
		if self.fuiDisabled then return end
		T.Play("click")
		Open(self)
	end)
	UI.AttachTooltip(swatch, opts.tooltip)
	swatch:SetValue(opts.color, true)
	return swatch
end
