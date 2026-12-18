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

	UI.TextArea(parent, opts)    text of several lines in a box, scrolling when longer than it
		opts.placeholder (grey while empty), opts.maxLetters, opts.font ("Body")
		opts.box (a Skin style, "control": the rim lights up with the focus; false: no box)
		opts.inset (T.space.sm): the text from the box's edges (the scroll bar's room on the right)
		opts.onChange(text)   on every change the player types
		opts.onEscape(area)   Escape (default: the field loses the focus)
		opts.count            a "n / max" under the box's right (with opts.maxLetters)
		area:SetValue(text), area:GetValue(), area:SetFocus(), area:ClearFocus(), area:HasFocus(),
		area:SetPlaceholder(text); area.edit (the EditBox: Tab, Enter... set on it)
		A click anywhere in the box puts the cursor in it; the view follows the cursor.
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


--[[ Text of several lines ]]--

local AREA_BAR_GAP = 6 -- UI.ScrollArea's bar, right of the area

-- the view moved so the cursor shows (the game's ScrollingEdit_OnUpdate, once, a frame after the
-- cursor moved: the text and the scroll range are laid out by then)
local function FollowCursor(area)
	area.fuiFollow = false
	local scroll = area.fuiScroll
	local height, range = scroll:GetHeight(), scroll:GetVerticalScrollRange()
	if not height or height <= 0 or F.IsSecret(range) or (range or 0) <= 0 then return end
	local top, bottom = -(area.fuiCursorY or 0), -(area.fuiCursorY or 0) + (area.fuiCursorH or 0)
	local at = scroll:GetVerticalScroll()
	if top < at then
		at = top
	elseif bottom > at + height then
		at = bottom - height
	end
	scroll:SetVerticalScroll(math.max(0, math.min(at, range)))
end

local function PaintArea(area)
	local edit = area.edit
	local text = edit:GetText()
	area.fuiPlaceholder:SetShown(text == "" and not edit:HasFocus())
	if area.fuiFill then Skin.SetState(area, edit:HasFocus() and "focus" or "normal") end
	if area.count then area.count:SetText(("%d / %d"):format(edit:GetNumLetters(), area.fuiMax or 0)) end
end

function UI.TextArea(parent, opts)
	opts = opts or {}
	local area = CreateFrame("Frame", nil, parent)
	if opts.box ~= false then Skin.Box(area, opts.box or "control") end
	area:EnableMouse(true)
	local inset = opts.inset or INSET

	local scroll, content = UI.ScrollArea(area)
	scroll:SetPoint("TOPLEFT", inset, -inset)
	scroll:SetPoint("BOTTOMRIGHT", -(inset + T.size.scrollBar + AREA_BAR_GAP), inset)
	area.fuiScroll = scroll

	-- (a multi-line edit box grows with its text: the content as high, at least the view's height)
	local edit = CreateFrame("EditBox", nil, content)
	edit:SetPoint("TOPLEFT")
	edit:SetPoint("TOPRIGHT")
	edit:SetHeight(1) -- (as the game's InputScrollFrameTemplate: it grows from there)
	edit:SetMultiLine(true)
	edit:SetAutoFocus(false)
	edit:SetFontObject(T.font[opts.font or "Body"])
	edit:SetTextColor(T.RGBA("text"))
	if edit.SetSpacing then edit:SetSpacing(3) end
	if opts.maxLetters then edit:SetMaxLetters(opts.maxLetters) end
	area.edit, area.fuiMax = edit, opts.maxLetters
	local function Fit()
		content:SetHeight(math.max(edit:GetHeight() or 0, scroll:GetHeight() or 0, 1))
	end
	edit:SetScript("OnSizeChanged", Fit)
	scroll:HookScript("OnSizeChanged", Fit)

	local placeholder = UI.Label(area, opts.placeholder, "Small")
	placeholder:SetPoint("TOPLEFT", inset, -inset)
	area.fuiPlaceholder = placeholder
	if opts.count then
		area.count = UI.Label(parent, nil, "Small")
		area.count:SetPoint("TOPRIGHT", area, "BOTTOMRIGHT", 0, -T.space.xs)
	end

	edit:SetScript("OnTextChanged", function(self, userInput)
		PaintArea(area)
		if userInput and opts.onChange then F.Call(opts.onChange, self:GetText(), area) end
	end)
	edit:SetScript("OnEditFocusGained", function() PaintArea(area) end)
	edit:SetScript("OnEditFocusLost", function() PaintArea(area) end)
	edit:SetScript("OnEscapePressed", function(self)
		if opts.onEscape then F.Call(opts.onEscape, area) else self:ClearFocus() end
	end)
	edit:SetScript("OnCursorChanged", function(_, _, y, _, h)
		area.fuiCursorY, area.fuiCursorH = y, h
		if area.fuiFollow then return end
		area.fuiFollow = true
		C_Timer.After(0, function() FollowCursor(area) end)
	end)
	area:SetScript("OnMouseUp", function() edit:SetFocus() end)

	function area:SetValue(text)
		edit:SetText(text or "")
		edit:SetCursorPosition(0)
		scroll:SetVerticalScroll(0)
		PaintArea(self)
	end
	function area:GetValue() return edit:GetText() end
	function area:SetFocus() edit:SetFocus() end
	function area:ClearFocus() edit:ClearFocus() end
	function area:HasFocus() return edit:HasFocus() end
	function area:SetPlaceholder(text) placeholder:SetText(text or "") end

	PaintArea(area)
	return area
end
