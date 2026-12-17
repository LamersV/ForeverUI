--[[
	ForeverUI - buttons

	UI.Button(parent, opts)       text button
		opts.text, opts.width (default: fits the text, at least 80), opts.height (24)
		opts.style: "button" (default), "primary" (the window's main action, gold) or "ghost"
		opts.onClick(button, mouseButton), opts.tooltip, opts.sound (false: silent),
		opts.rightClick (also answers the right button; default: left only)

	UI.IconButton(parent, opts)   square button with a theme icon (Theme/Media) or any texture
		opts.icon ("close", "plus", "search"... or a file path / atlas with opts.atlas = true)
		opts.size (24), opts.iconSize (16), opts.color (icon token, "textMuted"), opts.onClick

	UI.Link(parent, opts)         a small text link ("Reset", "Select all"): a ghost button in the
		small font, grey, white under the mouse; its width follows the text
		opts.text, opts.onClick(link, mouseButton), opts.height (16), opts.sound (false: silent),
		opts.tooltip

	A click runs onClick through F.Call (an error is reported, as every widget's callback).
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local UI = F.UI

local PAD_X = T.space.md
local MIN_WIDTH = T.size.buttonMin


--[[ Text button ]]--

local function ButtonOnState(self, state)
	local disabled = state == "disabled"
	local token = disabled and "textDisabled" or (self.fuiLabelColor or "text")
	self.fuiLabel:SetTextColor(T.RGBA(token))
	-- pressed: the label sinks a pixel
	self.fuiLabel:SetPoint("CENTER", 0, state == "pressed" and -1 or 0)
end

local function SetText(self, text)
	self.fuiLabel:SetText(text or "")
	if self.fuiAutoWidth then
		self:SetWidth(math.max(MIN_WIDTH, math.ceil(self.fuiLabel:GetUnboundedStringWidth()) + PAD_X * 2))
	end
end

function UI.Button(parent, opts)
	opts = opts or {}
	local button = CreateFrame("Button", nil, parent)
	UI.Mixin(button)
	button:SetHeight(opts.height or T.size.control)
	-- left button only (a right-click must not clear or buy by accident); opts.rightClick: both
	if opts.rightClick then
		button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	else
		button:RegisterForClicks("LeftButtonUp")
	end
	local style = opts.style or "button"
	Skin.Box(button, style)
	button.fuiPrimary = style == "primary"

	local label = UI.Label(button, nil, "Body")
	label:SetPoint("CENTER")
	button.fuiLabel = label
	button.fuiLabelColor = button.fuiPrimary and "title" or "text"
	button.fuiOnState = ButtonOnState
	button.SetText = SetText
	button.SetLabel = SetText
	button.GetText = function(self) return self.fuiLabel:GetText() end

	if opts.width then
		button:SetWidth(opts.width)
		label:SetWidth(opts.width - T.space.md) -- (a long text is cut with "...", centred)
	else
		button.fuiAutoWidth = true
	end
	button:SetText(opts.text)

	UI.Interactive(button)
	button:SetScript("OnClick", function(self, mouse)
		if opts.sound ~= false then T.Play("click") end
		if opts.onClick then F.Call(opts.onClick, self, mouse) end
	end)
	UI.AttachTooltip(button, opts.tooltip)
	UI.Refresh(button)
	return button
end


--[[ Icon button ]]--

local function IconOnState(self, state)
	local token = state == "disabled" and "textDisabled" or ((state == "hover" or state == "pressed") and "text" or self.fuiIconColor)
	self.fuiIcon:SetVertexColor(T.RGBA(token))
end

local function SetIcon(self, icon, atlas)
	local texture = self.fuiIcon
	if atlas then
		texture:SetAtlas(icon)
	elseif type(icon) == "string" and not icon:find("[/\\]") then
		texture:SetTexture(T.Texture(icon)) -- a theme icon by name
	else
		texture:SetTexture(icon)
	end
end

function UI.IconButton(parent, opts)
	opts = opts or {}
	local size = opts.size or T.size.iconButton
	local button = CreateFrame("Button", nil, parent)
	UI.Mixin(button)
	button:SetSize(size, size)
	-- left button only (a right-click must not clear or buy by accident); opts.rightClick: both
	if opts.rightClick then
		button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	else
		button:RegisterForClicks("LeftButtonUp")
	end
	Skin.Box(button, opts.style or "ghost")

	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetSize(opts.iconSize or T.size.icon, opts.iconSize or T.size.icon)
	icon:SetPoint("CENTER")
	button.fuiIcon = icon
	button.fuiIconColor = opts.color or "textMuted"
	button.fuiOnState = IconOnState
	button.SetIcon = SetIcon
	button:SetIcon(opts.icon or "plus", opts.atlas)

	UI.Interactive(button)
	button:SetScript("OnClick", function(self, mouse)
		if opts.sound ~= false then T.Play("click") end
		if opts.onClick then F.Call(opts.onClick, self, mouse) end
	end)
	UI.AttachTooltip(button, opts.tooltip, opts.tooltipAnchor)
	UI.Refresh(button)
	return button
end


--[[ Text link ]]--

local LINK_HEIGHT = T.size.link

local function LinkOnState(self, state)
	local token = state == "disabled" and "textDisabled"
		or ((state == "hover" or state == "pressed") and "text" or self.fuiLabelColor)
	self.fuiLabel:SetTextColor(T.RGBA(token))
end

-- the width follows the text
local function LinkSetText(self, text)
	self.fuiLabel:SetText(text or "")
	self:SetWidth(math.ceil(self.fuiLabel:GetUnboundedStringWidth()) + T.space.sm * 2)
end

function UI.Link(parent, opts)
	opts = opts or {}
	local link = UI.Button(parent, {style = "ghost", height = opts.height or LINK_HEIGHT, onClick = opts.onClick,
		sound = opts.sound, tooltip = opts.tooltip})
	link.fuiAutoWidth = false
	link.fuiLabel:SetFontObject(T.font.Small)
	link.fuiLabelColor = "textMuted"
	link.fuiOnState = LinkOnState
	link.SetText, link.SetLabel = LinkSetText, LinkSetText
	link:SetText(opts.text)
	UI.Refresh(link)
	return link
end
