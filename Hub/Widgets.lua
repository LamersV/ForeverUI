--[[
	Building blocks of the Hub's windows, in ForeverUI's look (Theme/, Widgets/).

	The API is the one the windows were written against (CreateWindow, CreateButton,
	CreateCheck...), now drawn with the design system: dark body, thin gold rim, our title
	bar, buttons and check boxes. New code uses F.UI directly; these stay for the windows
	that call them.

	Window geometry: title bar of T.size.titleBar (30) px; Widgets.CONTENT_TOP is the y where
	a window's content starts (below the bar and its line), Widgets.PAD the side margin.
	A window with our medallion (CreateWindow's medallion) has a title bar as high as it:
	its content starts at Widgets.MEDAL_TOP, Widgets.MEDAL_EXTRA px lower (make the window as
	much higher); frame.contentTop is the one of that window.
--]]

local _, F = ...
local ns = F.Hub
local T = F.Theme
local Skin = T.Skin
local UI = F.UI

local Widgets = {}
ns.Widgets = Widgets

Widgets.PAD = T.space.md
Widgets.CONTENT_TOP = -(T.size.titleBar + T.space.sm)
local MEDAL_BAR = math.max(T.size.titleBar, UI.MedallionSize()) -- a medallion window's title bar
Widgets.MEDAL_TOP = -(MEDAL_BAR + T.space.sm)
Widgets.MEDAL_EXTRA = Widgets.CONTENT_TOP - Widgets.MEDAL_TOP

-- Creates a frame with the first template that exists in this client.
function Widgets.CreateWithTemplates(frameType, name, parent, ...)
	for i = 1, select("#", ...) do
		local ok, frame = pcall(CreateFrame, frameType, name, parent, (select(i, ...)))
		if ok and frame then
			return frame
		end
	end
	return CreateFrame(frameType, name, parent)
end

function Widgets.SetTitle(frame, text)
	if frame.SetTitle then
		frame:SetTitle(text)
	elseif frame.TitleText then
		frame.TitleText:SetText(text)
	end
end


--[[ Window ]]--

--[[
	A window that drags, stays on screen, closes with Escape and remembers its position
	(positions: the table where it is stored, under key name).
	Fields kept from the old template: frame.TitleText, frame.CloseButton, frame.portrait
	(a small icon at the left of the title; nil with noPortrait), frame:SetTitle(text),
	frame:RestorePosition(point, x, y). New: frame.titleBar.
	medallion (optional): our medallion in the top left corner (UI.Medallion) with this painted
	icon ("Hub/Media/bug"); the title bar then as high (see MEDAL_TOP above), the portrait and
	the title right of it. frame.titleLeft: where the portrait (else the title) starts.
--]]
function Widgets.CreateWindow(name, parent, positions, noPortrait, medallion)
	local frame = CreateFrame("Frame", name, parent or UIParent)
	frame:SetFrameStrata("HIGH")
	frame:SetToplevel(true)
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	Skin.Window(frame)
	frame:SetScript("OnDragStart", frame.StartMoving)
	frame:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		self:SetUserPlaced(false)
		if positions then
			ns:SavePosition(positions, name, self)
		end
	end)

	local bar = CreateFrame("Frame", nil, frame)
	bar:SetPoint("TOPLEFT")
	bar:SetPoint("TOPRIGHT")
	bar:SetHeight(medallion and MEDAL_BAR or T.size.titleBar)
	frame.titleBar = bar
	frame.contentTop = medallion and Widgets.MEDAL_TOP or Widgets.CONTENT_TOP

	local medal = medallion and UI.MedallionSize() or 0
	local x = medallion and medal + T.space.sm or T.space.md
	frame.titleLeft = x
	if not noPortrait then
		local portrait = bar:CreateTexture(nil, "ARTWORK")
		portrait:SetSize(20, 20)
		portrait:SetPoint("LEFT", x, 0)
		frame.portrait = portrait
		x = x + 20 + T.space.sm
	end
	local title = UI.Label(bar, nil, "Title")
	title:SetPoint("LEFT", x, 0)
	title:SetPoint("RIGHT", -64, 0)
	title:SetJustifyH("LEFT")
	frame.TitleText = title
	function frame:SetTitle(text) self.TitleText:SetText(text or "") end

	local close = UI.IconButton(bar, {icon = "close", size = 22, iconSize = 14, tooltip = CLOSE,
		onClick = function() frame:Hide() end})
	close:SetPoint("RIGHT", -5, 0)
	frame.CloseButton = close

	local line = Skin.Line(frame, "rimSoft")
	line:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", medal + T.space.sm, 0)
	line:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", -T.space.sm, 0)
	if medallion then UI.Medallion(frame, medallion) end

	function frame:RestorePosition(defaultPoint, px, py)
		self:ClearAllPoints()
		if not ns:ApplyPosition(positions, name, self) then
			self:SetPoint(defaultPoint, UIParent, defaultPoint, px, py)
		end
	end

	frame:HookScript("OnShow", function() T.Play("open") end)
	frame:HookScript("OnHide", function(self)
		self:StopMovingOrSizing()
		T.Play("close")
	end)

	tinsert(UISpecialFrames, name)
	frame:Hide()
	return frame
end


--[[ Controls ]]--

local function Enable(self) self:SetEnabled(true) end
local function Disable(self) self:SetEnabled(false) end

-- A text button (22 px tall, as before). Enable/Disable/SetEnabled grey it out properly.
function Widgets.CreateButton(parent, text, width, onClick, style)
	local button = UI.Button(parent, {text = text, width = width or 90, height = 22, style = style,
		onClick = onClick})
	button.Enable, button.Disable = Enable, Disable
	button.GetFontString = function(self) return self.fuiLabel end
	return button
end

function Widgets.AttachTooltip(frame, text, title)
	if title then
		UI.AttachTooltip(frame, {title, text}, "ANCHOR_TOP")
	else
		UI.AttachTooltip(frame, text, "ANCHOR_TOP")
	end
end

-- Square button with an icon (a file), used in window title bars and toolbars.
function Widgets.CreateIconButton(parent, icon, size, tooltip)
	local button = CreateFrame("Button", nil, parent)
	button:SetSize(size, size)
	Skin.Box(button, "ghost")
	button:SetNormalTexture(icon)
	button:SetPushedTexture(icon)
	local normal, pushed = button:GetNormalTexture(), button:GetPushedTexture()
	normal:ClearAllPoints()
	normal:SetPoint("TOPLEFT", 2, -2)
	normal:SetPoint("BOTTOMRIGHT", -2, 2)
	pushed:ClearAllPoints()
	pushed:SetPoint("TOPLEFT", 3, -3)
	pushed:SetPoint("BOTTOMRIGHT", -1, 1)
	pushed:SetVertexColor(0.7, 0.7, 0.7)
	UI.Mixin(button)
	UI.Interactive(button)
	button.Enable, button.Disable = Enable, Disable
	if tooltip then
		Widgets.AttachTooltip(button, tooltip)
	end
	return button
end

-- Check box bound to get/set callbacks; check.Label is its text.
function Widgets.CreateCheck(parent, label, get, set, tooltip)
	local check = UI.Check(parent, {label = label, value = get(), tooltip = tooltip and {label, tooltip} or nil,
		onChange = function(value) set(value and true or false) end})
	check.Label = check.fuiLabel -- (SetChecked does not run set(): silent, as the game's)
	check:HookScript("OnShow", function(self) self:SetValue(get(), true) end)
	check.Enable, check.Disable = Enable, Disable
	return check
end

-- Slider with its value box; set(value) runs when the thumb is let go or a value is typed
-- (a graphics setting would otherwise be rebuilt at every step). holder.Slider: the slider.
function Widgets.CreateSlider(parent, label, minValue, maxValue, step, get, set, format)
	local formatter = format
	if type(format) == "string" or format == nil then
		local pattern = format or "%d"
		formatter = function(value) return pattern:format(value) end
	end
	local holder = UI.Slider(parent, {label = label, min = minValue, max = maxValue, step = step,
		width = 240, value = get(), format = formatter, onCommit = function(value) set(value) end})
	holder.Slider = holder.fuiSlider
	holder:HookScript("OnShow", function(self) self:SetValue(get(), true) end)
	return holder
end

-- Button that cycles through a list of {value, text} choices.
function Widgets.CreateCycle(parent, label, choices, get, set, width)
	local button = Widgets.CreateButton(parent, "", width or 220)

	local function Refresh()
		local current = get()
		for _, choice in ipairs(choices) do
			if choice[1] == current then
				button:SetText(("%s: %s"):format(label, T.Paint("text", choice[2])))
				return
			end
		end
		button:SetText(label)
	end

	button:HookScript("OnShow", Refresh)
	button:SetScript("OnClick", function()
		T.Play("click")
		local current = get()
		local index = 1
		for i, choice in ipairs(choices) do
			if choice[1] == current then
				index = i % #choices + 1
				break
			end
		end
		set(choices[index][1])
		Refresh()
	end)
	Refresh()
	return button
end

-- Scrolling content: returns the scroll frame (place it; its bar sits 6 px right of it) and
-- the child to fill (set the child's height to what it holds).
function Widgets.CreateScrollFrame(parent)
	return UI.ScrollArea(parent)
end
