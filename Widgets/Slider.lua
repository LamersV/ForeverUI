--[[
	ForeverUI - slider with an editable value

	UI.Slider(parent, opts)
		opts.label, opts.min (0), opts.max (100), opts.step (1), opts.value
		opts.width (240), opts.format(value) -> text shown in the box (default: the number)
		opts.parse(text) -> value typed in the box (default: the number; a "%" is ignored)
		opts.onChange(value)   while dragging and on every accepted value
		opts.onCommit(value)   when the player lets go of the thumb having changed the value (a
		                       click that moves nothing commits nothing) or types a value
		opts.wheel             the mouse wheel moves it a step (off by default: the wheel
		                       scrolls the page the slider is on)

	The value box takes any number typed (comma or point as the decimal mark); it is kept
	within min..max and snapped to the step.
--]]

local _, F = ...
local T = F.Theme
local UI = F.UI

local THUMB = T.size.glyph
local BOX_WIDTH = 56

local function Snap(self, value)
	local min, max, step = self.fuiMin, self.fuiMax, self.fuiStep
	value = math.max(min, math.min(max, value))
	if step and step > 0 then
		value = min + math.floor((value - min) / step + 0.5) * step
		value = math.max(min, math.min(max, value))
	end
	-- (floating point: 0.1 * 3 is not 0.3)
	return tonumber(("%.4f"):format(value))
end

local function DefaultFormat(self, value)
	if (self.fuiStep or 1) >= 1 and value == math.floor(value) then
		return tostring(value)
	end
	return (("%.2f"):format(value):gsub("0+$", ""):gsub("%.$", ""))
end

local function ShowValue(self, value)
	local text = self.fuiFormat and self.fuiFormat(value) or DefaultFormat(self, value)
	self.fuiBoxInput:SetValue(text, true)
end

local function SetValue(self, value, silent)
	value = Snap(self, tonumber(value) or self.fuiMin)
	self.fuiValue = value
	self.fuiCommitted = value -- (set from outside or typed: letting go of the thumb on it commits nothing)
	self.fuiSilent = true
	self.fuiSlider:SetValue(value)
	self.fuiSilent = false
	ShowValue(self, value)
	if not silent then UI.Notify(self, value) end
end

local function Paint(self)
	local disabled, hover = self.fuiDisabled, self.fuiHover or self.fuiDragging
	self.fuiThumb:SetVertexColor(T.RGBA(disabled and "textDisabled" or (hover and "gold" or "text")))
	self.fuiFill:SetColorTexture(T.RGBA(disabled and "line" or "accent"))
	self.fuiTrack:SetColorTexture(T.RGBA(hover and not disabled and "edgeHover" or "edge"))
	self.fuiLabel:SetTextColor(T.RGBA(disabled and "textDisabled" or "text"))
end

local function SetEnabled(self, enabled)
	enabled = enabled ~= false
	self.fuiDisabled = not enabled
	if enabled then self.fuiSlider:Enable() else self.fuiSlider:Disable() end
	self.fuiBoxInput:SetEnabled(enabled)
	Paint(self)
end

local function Commit(self)
	self.fuiCommitted = self.fuiValue
	if self.fuiOnCommit then F.Call(self.fuiOnCommit, self.fuiValue, self) end
end

function UI.Slider(parent, opts)
	opts = opts or {}
	local frame = CreateFrame("Frame", nil, parent)
	frame:SetSize(opts.width or 240, T.size.label + T.space.xs + T.size.slider)
	frame.fuiMin, frame.fuiMax, frame.fuiStep = opts.min or 0, opts.max or 100, opts.step or 1
	frame.fuiFormat, frame.fuiOnChange, frame.fuiOnCommit = opts.format, opts.onChange, opts.onCommit

	local label = UI.Label(frame, opts.label, "Body")
	label:SetPoint("TOPLEFT", 0, -2)
	label:SetPoint("RIGHT", -(BOX_WIDTH + T.space.sm), 0)
	frame.fuiLabel = label

	local input = UI.Input(frame, {width = BOX_WIDTH, height = T.size.controlSmall, font = "Number",
		onCommit = function(text)
			-- (a decimal comma is fine; the extra parentheses keep gsub's count out of tonumber)
			local number
			if opts.parse then
				number = opts.parse(text)
			else
				number = tonumber(((text or ""):gsub("%%", ""):gsub(",", ".")))
			end
			if number then
				frame:SetValue(number)
				Commit(frame)
			else
				ShowValue(frame, frame.fuiValue) -- not a number: back to the value
			end
		end})
	input:SetPoint("TOPRIGHT")
	input:SetJustifyH("CENTER")
	input:SetTextInsets(T.space.xs, T.space.xs, 0, 0)
	frame.fuiBoxInput = input

	local slider = CreateFrame("Slider", nil, frame)
	slider:SetPoint("BOTTOMLEFT")
	slider:SetPoint("BOTTOMRIGHT")
	slider:SetHeight(T.size.slider)
	slider:SetOrientation("HORIZONTAL")
	slider:SetMinMaxValues(frame.fuiMin, frame.fuiMax)
	slider:SetValueStep(frame.fuiStep)
	if slider.SetObeyStepOnDrag then slider:SetObeyStepOnDrag(true) end
	slider:SetHitRectInsets(0, 0, -4, -4)
	frame.fuiSlider = slider

	local track = slider:CreateTexture(nil, "BACKGROUND")
	track:SetPoint("LEFT", THUMB / 2, 0)
	track:SetPoint("RIGHT", -THUMB / 2, 0)
	track:SetHeight(T.size.sliderTrack)
	frame.fuiTrack = track

	local thumb = slider:CreateTexture(nil, "OVERLAY")
	thumb:SetTexture(T.Texture("dot"))
	thumb:SetSize(THUMB, THUMB)
	slider:SetThumbTexture(thumb)
	frame.fuiThumb = thumb

	local fill = slider:CreateTexture(nil, "ARTWORK")
	fill:SetPoint("LEFT", track)
	fill:SetPoint("RIGHT", thumb, "CENTER")
	fill:SetHeight(T.size.sliderTrack)
	frame.fuiFill = fill

	frame.SetValue, frame.GetValue = SetValue, function(self) return self.fuiValue end
	frame.SetEnabled = SetEnabled
	frame.IsEnabled = function(self) return not self.fuiDisabled end
	frame.SetLabel = function(self, text) self.fuiLabel:SetText(text or "") end

	slider:SetScript("OnValueChanged", function(_, value)
		if frame.fuiSilent then return end
		value = Snap(frame, value)
		if value == frame.fuiValue then return end
		frame.fuiValue = value
		ShowValue(frame, value)
		UI.Notify(frame, value)
	end)
	slider:SetScript("OnEnter", function() frame.fuiHover = true; Paint(frame) end)
	slider:SetScript("OnLeave", function() frame.fuiHover = false; Paint(frame) end)
	slider:SetScript("OnMouseDown", function() frame.fuiDragging = true; Paint(frame) end)
	slider:SetScript("OnMouseUp", function()
		frame.fuiDragging = false
		Paint(frame)
		-- only a value that changed since the last commit (a click on the thumb that moved nothing:
		-- no apply, no "Changed" again)
		if not frame.fuiDisabled and frame.fuiValue ~= frame.fuiCommitted then Commit(frame) end
	end)
	if opts.wheel then
		slider:EnableMouseWheel(true)
		slider:SetScript("OnMouseWheel", function(_, delta)
			if frame.fuiDisabled then return end
			frame:SetValue(frame.fuiValue + delta * (frame.fuiStep or 1))
			Commit(frame)
		end)
	end

	UI.AttachTooltip(slider, opts.tooltip)
	frame:SetValue(opts.value or frame.fuiMin, true)
	Paint(frame)
	return frame
end
