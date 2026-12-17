--[[
	ForeverUI - check box, radio button and radio group

	UI.Check(parent, opts)        a box and its label; the whole row clicks
		opts.label, opts.value (boolean), opts.onChange(checked), opts.tooltip, opts.width
		opts.get()    the value read again each time the box shows (a setting that may change
		              elsewhere); opts.value then defaults to it
		opts.icon     an icon between the box and the label (a file path or an atlas): roles,
		              classes; check.fuiIcon

	UI.RadioGroup(parent, opts)   one choice among a few, side by side or stacked
		opts.options = {{value, text}, ...}, opts.value, opts.onChange(value)
		opts.vertical (stacked), opts.gap (between the choices)

	Checked is shown in the accent (cyan) with a dark mark; the label dims when disabled.
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local UI = F.UI

local BOX = T.size.check
local GAP = T.space.sm
local ICON = T.size.check -- opts.icon (as big as the box)
local LINE = T.size.textLine -- a row's least height


--[[ Check box ]]--

local function CheckSetValue(self, value, silent)
	value = value and true or false
	self.fuiChecked = value
	self.fuiMark:SetShown(value)
	UI.Refresh(self)
	if not silent then UI.Notify(self, value) end
end

-- checked and disabled: a grey box with a grey mark, instead of the cyan one
local function CheckOnState(self, state)
	local disabled = state == "disabled"
	if disabled and self.fuiChecked then Skin.SetState(self.fuiBox, "checkedDisabled") end
	self.fuiMark:SetVertexColor(T.RGBA(disabled and "textMuted" or "textOnAccent"))
end

local function SetLabel(self, text)
	self.fuiLabel:SetText(text or "")
	if not self.fuiFixedWidth then
		self:SetWidth(BOX + GAP + (self.fuiLead or 0) + math.ceil(self.fuiLabel:GetUnboundedStringWidth()) + 2)
	end
end

function UI.Check(parent, opts)
	opts = opts or {}
	local check = CreateFrame("Button", nil, parent)
	UI.Mixin(check)
	check:SetHeight(math.max(BOX, LINE))

	local box = CreateFrame("Frame", nil, check)
	box:SetSize(BOX, BOX)
	box:SetPoint("LEFT")
	Skin.Box(box, "control")
	local mark = Skin.Glyph(box, "check", BOX - 2, "OVERLAY", nil, "textOnAccent")
	mark:SetPoint("CENTER")
	mark:Hide()
	check.fuiMark = mark

	local label = UI.Label(check, nil, "Body")
	label:SetPoint("LEFT", box, "RIGHT", GAP, 0)
	check.fuiLabel = label
	if opts.icon then
		local art = check:CreateTexture(nil, "ARTWORK")
		art:SetSize(ICON, ICON)
		art:SetPoint("LEFT", box, "RIGHT", T.space.xs, 0)
		if opts.icon:find("\\", 1, true) then art:SetTexture(opts.icon) else art:SetAtlas(opts.icon, false) end
		check.fuiIcon = art
		check.fuiLead = ICON + 2 * T.space.xs - GAP -- (the label starts after it)
		label:SetPoint("LEFT", art, "RIGHT", T.space.xs, 0)
	end
	if opts.width then
		check.fuiFixedWidth = true
		check:SetWidth(opts.width)
		label:SetPoint("RIGHT")
	end

	check.SetValue, check.GetValue = CheckSetValue, function(self) return self.fuiChecked end
	-- (SetChecked is silent, as the game's CheckButton: no onChange; SetValue tells)
	check.SetChecked = function(self, value) CheckSetValue(self, value, true) end
	check.GetChecked = check.GetValue
	check.SetLabel = SetLabel
	check.fuiOnState = CheckOnState
	check.fuiOnChange = opts.onChange
	check:SetLabel(opts.label)

	UI.Interactive(check, box)
	check:SetScript("OnClick", function(self)
		if self.fuiDisabled then return end
		local value = not self.fuiChecked
		T.Play(value and "checkOn" or "checkOff")
		self:SetValue(value)
	end)
	UI.AttachTooltip(check, opts.tooltip)
	local get = opts.get
	if get then
		check:HookScript("OnShow", function(self) self:SetValue(get(), true) end)
	end
	if opts.value ~= nil then check:SetValue(opts.value, true) else check:SetValue(get and get(), true) end
	return check
end


--[[ Radio button ]]--

local function RadioOnState(self, state)
	local disabled, selected = state == "disabled", self.fuiChecked
	local hover = self.fuiHover and not disabled
	local ring = disabled and "line" or (selected and "accent" or (hover and "edgeHover" or "edge"))
	self.fuiRing:SetVertexColor(T.RGBA(ring))
	self.fuiDot:SetShown(selected)
	self.fuiDot:SetVertexColor(T.RGBA(disabled and "textDisabled" or "accent"))
end

local function Radio(parent, text)
	local radio = CreateFrame("Button", nil, parent)
	UI.Mixin(radio)
	radio:SetHeight(math.max(BOX, LINE))
	local back = Skin.Glyph(radio, "dot", BOX, "BACKGROUND", nil, "control")
	back:SetPoint("LEFT")
	local ring = Skin.Glyph(radio, "ring", BOX, "BORDER", nil, "edge")
	ring:SetPoint("CENTER", back)
	local dot = Skin.Glyph(radio, "dot", BOX - 10, "OVERLAY", nil, "accent")
	dot:SetPoint("CENTER", back)
	radio.fuiRing, radio.fuiDot = ring, dot
	radio.fuiOnState = RadioOnState
	local label = UI.Label(radio, text, "Body")
	label:SetPoint("LEFT", back, "RIGHT", GAP, 0)
	radio.fuiLabel = label
	radio:SetWidth(BOX + GAP + math.ceil(label:GetUnboundedStringWidth()) + 2)
	UI.Interactive(radio)
	return radio
end


--[[ Radio group ]]--

local function GroupSetValue(self, value, silent)
	self.fuiValue = value
	for _, radio in ipairs(self.fuiRadios) do
		radio.fuiChecked = radio.fuiOptionValue == value
		UI.Refresh(radio)
	end
	if not silent then UI.Notify(self, value) end
end

local function GroupSetEnabled(self, enabled)
	self.fuiDisabled = enabled == false
	for _, radio in ipairs(self.fuiRadios) do UI.SetEnabled(radio, enabled) end
end

function UI.RadioGroup(parent, opts)
	opts = opts or {}
	local group = CreateFrame("Frame", nil, parent)
	UI.Mixin(group) -- (IsEnabled; its own SetEnabled below)
	group.fuiRadios = {}
	group.fuiOnChange = opts.onChange
	local gap = opts.gap or (opts.vertical and T.space.xs or T.space.lg)
	local x, y, width = 0, 0, 0
	for _, option in ipairs(opts.options or {}) do
		local radio = Radio(group, option[2])
		radio.fuiOptionValue = option[1]
		radio:SetPoint("TOPLEFT", x, -y)
		radio:SetScript("OnClick", function(self)
			if self.fuiDisabled or group.fuiValue == self.fuiOptionValue then return end
			T.Play("checkOn")
			group:SetValue(self.fuiOptionValue)
		end)
		group.fuiRadios[#group.fuiRadios + 1] = radio
		if opts.vertical then
			y = y + radio:GetHeight() + gap
			width = math.max(width, radio:GetWidth())
		else
			x = x + radio:GetWidth() + gap
		end
	end
	if opts.vertical then
		group:SetSize(width, math.max(0, y - gap))
	else
		group:SetSize(math.max(0, x - gap), math.max(BOX, LINE))
	end
	group.SetValue, group.GetValue = GroupSetValue, function(self) return self.fuiValue end
	group.SetEnabled = GroupSetEnabled
	group:SetValue(opts.value, true)
	return group
end
