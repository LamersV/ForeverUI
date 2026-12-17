--[[
	ForeverUI - dropdown

	UI.Dropdown(parent, opts)
		opts.options = {{value, text}, ...} or a function returning that list (built when opened)
		opts.value, opts.onChange(value), opts.width (180), opts.tooltip
		opts.menu(root, dropdown)   builds the menu itself instead (root: the game's menu
		                            description: root:CreateRadio, CreateCheckbox, CreateButton,
		                            CreateTitle, CreateDivider...), for menus that are not a list

	It is the game's dropdown (the modern menu system, so menus look and behave like the
	game's, keyboard and gamepad included) with our box, chevron and text on top.
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local UI = F.UI

local function Options(self)
	local options = self.fuiOptions
	if type(options) == "function" then options = options() end
	return options or {}
end

local function TextOf(self, value)
	for _, option in ipairs(Options(self)) do
		if option[1] == value then return option[2] end
	end
	return value ~= nil and tostring(value) or ""
end

local function ShowText(self)
	local text = self.fuiPlaceholder and self.fuiValue == nil and self.fuiPlaceholder or TextOf(self, self.fuiValue)
	if self.OverrideText then
		self:OverrideText(text)
	elseif self.fuiText then
		self.fuiText:SetText(text)
	end
end

local function SetValue(self, value, silent)
	self.fuiValue = value
	ShowText(self)
	if not silent then UI.Notify(self, value) end
end

local function DropdownOnState(self, state)
	if self.fuiText then
		self.fuiText:SetTextColor(T.RGBA(state == "disabled" and "textDisabled" or "text"))
	end
	self.fuiChevron:SetVertexColor(T.RGBA(state == "disabled" and "textDisabled" or (self.fuiHover and "text" or "textMuted")))
end

function UI.Dropdown(parent, opts)
	opts = opts or {}
	local dropdown = CreateFrame("DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
	local native = dropdown.SetEnabled
	UI.Mixin(dropdown)
	dropdown.fuiNativeSetEnabled = native
	dropdown:SetSize(opts.width or T.size.field, T.size.control)

	-- the template's art goes (its text stays): textures keep alpha 0 whatever atlas it sets later
	local text
	for _, region in ipairs({dropdown:GetRegions()}) do
		if region:IsObjectType("Texture") then
			region:SetAlpha(0)
		elseif region:IsObjectType("FontString") and not text then
			text = region
		end
	end
	-- (an arrow or a background may sit on a child frame instead)
	for _, child in ipairs({dropdown:GetChildren()}) do
		for _, region in ipairs({child:GetRegions()}) do
			if region:IsObjectType("Texture") then region:SetAlpha(0) end
		end
	end
	text = dropdown.Text or text
	Skin.Box(dropdown, "control")
	local chevron = Skin.Glyph(dropdown, "chevron", T.size.glyph, "OVERLAY", nil, "textMuted")
	chevron:SetPoint("RIGHT", -6, 0)
	dropdown.fuiChevron = chevron
	if text then
		text:SetFontObject(T.font.Body)
		text:ClearAllPoints()
		text:SetPoint("LEFT", T.space.sm, 0)
		text:SetPoint("RIGHT", chevron, "LEFT", -T.space.xs, 0)
		text:SetJustifyH("LEFT")
		dropdown.fuiText = text
	end

	dropdown.fuiOptions, dropdown.fuiOnChange, dropdown.fuiPlaceholder = opts.options, opts.onChange, opts.placeholder
	dropdown.SetValue, dropdown.GetValue = SetValue, function(self) return self.fuiValue end
	dropdown.SetOptions = function(self, options) self.fuiOptions = options; ShowText(self) end
	dropdown.fuiOnState = DropdownOnState

	dropdown:SetupMenu(function(owner, root)
		if opts.menu then
			opts.menu(root, owner)
			return
		end
		for _, option in ipairs(Options(owner)) do
			root:CreateRadio(option[2],
				function(value) return owner.fuiValue == value end,
				function(value)
					T.Play("checkOn")
					owner:SetValue(value)
				end,
				option[1])
		end
	end)

	UI.Interactive(dropdown)
	UI.AttachTooltip(dropdown, opts.tooltip)
	dropdown:SetValue(opts.value, true)
	UI.Refresh(dropdown)
	return dropdown
end
