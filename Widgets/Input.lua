--[[
	ForeverUI - text input and search box

	UI.Input(parent, opts)
		opts.width (180), opts.height (24), opts.value, opts.placeholder (grey text while empty)
		opts.numeric (digits only), opts.maxLetters, opts.font ("Body")
		opts.onChange(text)   on every change the player types
		opts.onCommit(text)   on Enter or when the field loses focus
		opts.search           a magnifier on the left and a clear button on the right

	UI.SearchBox(parent, opts)   UI.Input with opts.search = true

	Enter commits and leaves the field; Escape restores the text it had when focused.
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local UI = F.UI

local INSET = T.space.sm


local function UpdatePlaceholder(self)
	local text = self:GetText()
	self.fuiPlaceholder:SetShown(text == "" and not self:HasFocus())
	if self.fuiClear then self.fuiClear:SetShown(text ~= "") end
end

local function SetValue(self, text, silent)
	self.fuiSilent = true
	self:SetText(text ~= nil and tostring(text) or "")
	self.fuiSilent = false
	self:SetCursorPosition(0)
	UpdatePlaceholder(self)
	if not silent then UI.Notify(self, self:GetText()) end
end

local function SetEnabled(self, enabled)
	enabled = enabled ~= false
	self.fuiDisabled = not enabled
	self:EnableMouse(enabled)
	if not enabled then self:ClearFocus() end
	self:SetTextColor(T.RGBA(enabled and "text" or "textDisabled"))
	UI.Refresh(self)
end

function UI.Input(parent, opts)
	opts = opts or {}
	local input = CreateFrame("EditBox", nil, parent)
	input:SetSize(opts.width or T.size.field, opts.height or T.size.control)
	input:SetAutoFocus(false)
	input:SetFontObject(T.font[opts.font or "Body"])
	input:SetTextColor(T.RGBA("text"))
	if opts.numeric then input:SetNumeric(true) end
	if opts.maxLetters then input:SetMaxLetters(opts.maxLetters) end
	Skin.Box(input, "control")

	local left, right = INSET, INSET
	if opts.search then
		local icon = Skin.Glyph(input, "search", T.size.glyph, "ARTWORK", nil, "textMuted")
		icon:SetPoint("LEFT", 6, 0)
		left = 6 + T.size.glyph + T.space.xs
		local clear = UI.IconButton(input, {icon = "close", size = 18, iconSize = T.size.glyphSmall, sound = false,
			onClick = function() input:SetValue(""); input:ClearFocus() end})
		clear:SetPoint("RIGHT", -3, 0)
		clear:Hide()
		input.fuiClear = clear
		right = 22
	end
	input:SetTextInsets(left, right, 0, 0)

	local placeholder = UI.Label(input, opts.placeholder, "Small")
	placeholder:SetPoint("LEFT", left, 0)
	placeholder:SetPoint("RIGHT", -right, 0)
	input.fuiPlaceholder = placeholder

	input.SetValue = SetValue
	input.GetValue = function(self) return self:GetText() end
	input.SetEnabled = SetEnabled
	input.IsEnabled = function(self) return not self.fuiDisabled end
	input.SetPlaceholder = function(self, text) self.fuiPlaceholder:SetText(text or "") end
	input.fuiOnChange = opts.onChange

	input:SetScript("OnEnter", function(self) self.fuiHover = true; UI.Refresh(self) end)
	input:SetScript("OnLeave", function(self) self.fuiHover = false; UI.Refresh(self) end)
	input:SetScript("OnEditFocusGained", function(self)
		self.fuiFocused = true
		self.fuiBefore = self:GetText()
		UpdatePlaceholder(self)
		UI.Refresh(self)
	end)
	input:SetScript("OnEditFocusLost", function(self)
		self.fuiFocused = false
		self:HighlightText(0, 0)
		UpdatePlaceholder(self)
		UI.Refresh(self)
		if opts.onCommit and self.fuiBefore ~= self:GetText() then F.Call(opts.onCommit, self:GetText(), self) end
		self.fuiBefore = nil
	end)
	input:SetScript("OnTextChanged", function(self, userInput)
		UpdatePlaceholder(self)
		if userInput and not self.fuiSilent then UI.Notify(self, self:GetText()) end
	end)
	input:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
	input:SetScript("OnEscapePressed", function(self)
		-- (onChange heard every keystroke: it hears the restored text too)
		if self.fuiBefore and self.fuiBefore ~= self:GetText() then SetValue(self, self.fuiBefore) end
		self.fuiBefore = self:GetText() -- (nothing to commit)
		self:ClearFocus()
	end)

	UI.AttachTooltip(input, opts.tooltip)
	input:SetValue(opts.value, true)
	return input
end

function UI.SearchBox(parent, opts)
	opts = opts or {}
	opts.search = true
	opts.placeholder = opts.placeholder or SEARCH
	return UI.Input(parent, opts)
end
