--[[
	ForeverUI - widget library: shared behaviour

	F.UI holds every widget constructor: UI.Window, UI.Button, UI.Check, UI.Slider... Each takes
	(parent, opts) and returns a frame with the same small API where it applies:

		widget:SetValue(value, silent)   silent: no onChange
		widget:GetValue()
		widget:SetEnabled(enabled)
		widget:SetLabel(text)

	and calls opts.onChange(value, widget) when the player changes it. opts.tooltip
	({title, text} or a string) shows a tooltip on hover.

	This file: the hover/press/focus state machine every control shares, tooltips and a
	vertical stack that lays out a page.
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin

local UI = {}
F.UI = UI

-- The texts the own windows share (the widgets show none of their own: the caller passes these,
-- docs/DESIGN.md rule 3). Those of the core's F.Ago and F.Try are in Core/Locale.lua.
F.AddStrings({
	WIN_GAME_WINDOW = "Game window",
	WIN_EDIT = "Edit",
	WIN_COPY_Q = "Copy with Ctrl+C:",
	WIN_MAX = "Max",
}, {
	WIN_GAME_WINDOW = "Janela do jogo",
	WIN_EDIT = "Editar",
	WIN_COPY_Q = "Copie com Ctrl+C:",
	WIN_MAX = "Máx.",
})


--[[ Tooltips ]]--

-- title (gold, the "title" token) and an optional wrapped body ("text"). (Written with SetText:
-- the game's GameTooltip_SetTitle paints the title white, HIGHLIGHT_FONT_COLOR, unless told.)
function UI.ShowTooltip(owner, title, text, anchor)
	GameTooltip:SetOwner(owner, anchor or "ANCHOR_RIGHT")
	GameTooltip:SetText(title or "", T.RGBA("title"))
	if text and text ~= "" then
		local r, g, b = T.RGBA("text")
		GameTooltip:AddLine(text, r, g, b, true)
	end
	GameTooltip:Show()
end

function UI.HideTooltip()
	GameTooltip:Hide()
end

-- tooltip: a string (title only) or {title, text}.
function UI.AttachTooltip(frame, tooltip, anchor)
	if not tooltip then return end
	local title, text = tooltip, nil
	if type(tooltip) == "table" then title, text = tooltip[1] or tooltip.title, tooltip[2] or tooltip.text end
	frame.fuiTooltip = {title, text, anchor}
	if frame.fuiTooltipHooked then return end
	frame.fuiTooltipHooked = true
	frame:HookScript("OnEnter", function(self)
		local tip = self.fuiTooltip
		if tip and tip[1] then UI.ShowTooltip(self, tip[1], tip[2], tip[3]) end
	end)
	frame:HookScript("OnLeave", UI.HideTooltip)
end


--[[ States ]]--

-- The state a control shows now, from what it knows: disabled > focused > pressed >
-- hovered, with "checked" variants for check boxes.
local function Resolve(frame)
	if frame.fuiDisabled then return "disabled" end
	if frame.fuiFocused then return "focus" end
	if frame.fuiChecked then return frame.fuiHover and "checkedHover" or "checked" end
	if frame.fuiPressed then return "pressed" end
	if frame.fuiHover then return "hover" end
	return "normal"
end

-- Repaints the box of target (default frame) and calls frame.fuiOnState(state) if set.
function UI.Refresh(frame)
	local state = Resolve(frame)
	local target = frame.fuiBox or frame
	Skin.SetState(target, state)
	if frame.fuiOnState then frame:fuiOnState(state) end
end

-- Hover and press tracking on frame (mouse-enabled). box: the frame whose skin follows
-- (default frame itself), when the visible box is a child.
function UI.Interactive(frame, box)
	frame.fuiBox = box
	frame:EnableMouse(true)
	frame:HookScript("OnEnter", function(self) self.fuiHover = true; UI.Refresh(self) end)
	frame:HookScript("OnLeave", function(self) self.fuiHover = false; self.fuiPressed = false; UI.Refresh(self) end)
	frame:HookScript("OnMouseDown", function(self, button)
		if button == "LeftButton" and not self.fuiDisabled then self.fuiPressed = true; UI.Refresh(self) end
	end)
	frame:HookScript("OnMouseUp", function(self) self.fuiPressed = false; UI.Refresh(self) end)
end

-- Turns a control on or off: state, mouse and the colour of its label.
function UI.SetEnabled(frame, enabled)
	enabled = enabled ~= false
	frame.fuiDisabled = not enabled
	if frame.fuiNativeSetEnabled then frame:fuiNativeSetEnabled(enabled) end -- (buttons stop clicking)
	if frame.fuiLabel then
		frame.fuiLabel:SetTextColor(T.RGBA(enabled and (frame.fuiLabelColor or "text") or "textDisabled"))
	end
	UI.Refresh(frame)
end

-- Gives frame the shared API methods, so every widget answers the same calls.
function UI.Mixin(frame)
	if frame.SetEnabled and frame:IsObjectType("Button") then
		frame.fuiNativeSetEnabled = frame.SetEnabled -- the widget's own, before ours replaces it
	end
	frame.SetEnabled = UI.SetEnabled
	frame.IsEnabled = function(self) return not self.fuiDisabled end
	return frame
end

function UI.Notify(frame, value)
	local callback = frame.fuiOnChange
	if callback then F.Call(callback, value, frame) end
end


--[[ Labels and layout ]]--

-- A font string in a theme font (Theme/Fonts.lua).
function UI.Label(parent, text, font, layer)
	local label = T.Text(parent, font or "Body", layer)
	label:SetText(text or "")
	return label
end

-- Vertical stack: widgets placed one under the other from (x, y) of parent.
--	local stack = UI.Stack(content, 16, -16)
--	stack:Add(widget)             at the stack's x
--	stack:Add(widget, 12, 20)     12 px gap above, 20 px further right
--	stack:Space(8)
local Stack = {}
Stack.__index = Stack

function UI.Stack(parent, x, y, gap)
	return setmetatable({parent = parent, x = x or 0, y = y or 0, gap = gap or T.space.sm, first = true}, Stack)
end

function Stack:Add(widget, gap, indent)
	if not self.first then self.y = self.y - (gap or self.gap) end
	self.first = false
	widget:ClearAllPoints()
	widget:SetPoint("TOPLEFT", self.parent, "TOPLEFT", self.x + (indent or 0), self.y)
	self.y = self.y - widget:GetHeight()
	return widget
end

function Stack:Space(height)
	self.y = self.y - height
end

-- the height used so far (to size a scroll child)
function Stack:Height()
	return -self.y
end
