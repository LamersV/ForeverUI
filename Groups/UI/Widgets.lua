--[[
	ForeverGroups: the group finder's own building blocks, as thin wrappers over the
	ForeverUI widgets (F.UI, Widgets/*.lua), so the look is the design system's
	(docs/DESIGN.md) and the window's files keep calling the same names.

	Only templates that exist in the base UI are used here (no LFG templates: those load on
	demand with Blizzard's finder).
--]]

local _, F = ...
local ns = F.Groups
local T = F.Theme
local Skin = T.Skin
local UI = F.UI

local W = {}
ns.Widgets = W

local LINK_HEIGHT = 16
local ICON = 18


--[[ Text link: "Reset filters", "Select all"... (a small ghost button) ]]--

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

function W.Link(parent, label, onClick, height)
	local link = UI.Button(parent, {style = "ghost", height = height or LINK_HEIGHT, sound = false,
		onClick = onClick and function(self, ...)
			T.Play("click")
			onClick(self, ...)
		end})
	link:RegisterForClicks("LeftButtonUp")
	link.fuiAutoWidth = false
	link.fuiLabel:SetFontObject(T.font.Small)
	link.fuiLabelColor = "textMuted"
	link.fuiOnState = LinkOnState
	link.SetText, link.SetLabel = LinkSetText, LinkSetText
	link:SetText(label)
	UI.Refresh(link)
	return link
end

-- A thin vertical line between two links.
function W.Separator(parent)
	local line = Skin.Line(parent, "edgeHover", true, "OVERLAY")
	line:SetHeight(10)
	return line
end


--[[ Check box with an icon (roles, classes) ]]--

-- onClick(check, checked) when the player clicks it; check:SetChecked(value) is silent.
-- width: a fixed width (the label is cut with "..." past it).
-- icon: a file path (our painted icons) or an atlas name
function W.IconCheck(parent, icon, label, onClick, width)
	local check = UI.Check(parent, {label = label, width = width,
		onChange = onClick and function(value, widget) onClick(widget, value) end})
	local art = check:CreateTexture(nil, "ARTWORK")
	art:SetSize(ICON, ICON)
	art:SetPoint("LEFT", check.fuiBox, "RIGHT", T.space.xs, 0)
	if type(icon) == "string" then
		if icon:find("\\", 1, true) then art:SetTexture(icon) else art:SetAtlas(icon, false) end
	end
	check.Icon = art

	local text = check.fuiLabel
	text:ClearAllPoints()
	text:SetPoint("LEFT", art, "RIGHT", T.space.xs, 0)
	if width then
		text:SetPoint("RIGHT")
	else
		check:SetWidth(check:GetWidth() + ICON + T.space.xs)
	end
	check.Text = text
	check.SetChecked = function(self, value) self:SetValue(value, true) end
	return check
end


--[[ Dropdown (the game's menu system in our box) ]]--

-- The text is set by the caller (dropdown:OverrideText) or comes from the menu's choices.
function W.Dropdown(parent, width, defaultText)
	return UI.Dropdown(parent, {width = width, placeholder = defaultText})
end


--[[ Scroll list with its bar and an empty-list notice ]]--

function W.ScrollList(parent)
	local box = CreateFrame("Frame", nil, parent, "WowScrollBoxList")
	box:SetPoint("TOPLEFT", 4, -4)
	box:SetPoint("BOTTOMRIGHT", -(4 + T.size.scrollBar + 6), 4)
	local bar = CreateFrame("EventFrame", nil, parent, "MinimalScrollBar")
	bar:SetPoint("TOPLEFT", box, "TOPRIGHT", 6, -2)
	bar:SetPoint("BOTTOMLEFT", box, "BOTTOMRIGHT", 6, 2)
	UI.SkinScrollBar(bar)
	local notice = UI.Label(parent, nil, "BodyMuted")
	notice:SetPoint("LEFT", box, T.space.sm, 0)
	notice:SetPoint("RIGHT", box, -T.space.sm, 0)
	notice:SetJustifyH("CENTER")
	notice:SetWordWrap(true)
	notice:Hide()
	return box, bar, notice
end

-- The bar only while there is something to scroll (call after ScrollUtil.InitScrollBoxListWithScrollBar).
function W.ManageScrollBar(box, bar)
	if ScrollUtil.AddManagedScrollBarVisibilityBehavior then
		ScrollUtil.AddManagedScrollBarVisibilityBehavior(box, bar)
	end
end


--[[ Small square action button on a row (invite, ask to join) ]]--

-- icon: a theme icon name ("plus"), or an atlas with atlas = true.
function W.ActionButton(parent, icon, tooltip, atlas)
	local button = UI.IconButton(parent, {icon = icon, atlas = atlas, size = 22, iconSize = 14,
		style = "button", color = "text", sound = false, tooltip = tooltip,
		onClick = function(self) ns.RunAction(self.action) end})
	button:RegisterForClicks("LeftButtonUp")
	button.Icon = button.fuiIcon
	ns.RegisterActionButton(button)
	button:Hide()
	return button
end

-- A text link that runs through the shared action cooldown.
function W.ActionLink(parent, label, height)
	local link = W.Link(parent, label, nil, height)
	link:SetScript("OnClick", function(self) ns.RunAction(self.action) end)
	ns.RegisterActionButton(link)
	return link
end


--[[
	Collapsible section: a gold title with +/- and a gold rule under it, and a Content frame
	of a fixed height. A folded section whose filters differ from the defaults shows a
	warning dot, since those filters still apply. static: a plain title (no folding).
--]]

local HEADER_HEIGHT, RULE_GAP = 18, 4

local function PaintHeader(header)
	local token = header.fuiHover and "text" or "title"
	header.Text:SetTextColor(T.RGBA(token))
	header.Icon:SetVertexColor(T.RGBA(token))
end

function W.Section(parent, title, contentHeight, onToggle, static)
	local section = CreateFrame("Frame", nil, parent)
	section.contentHeight = contentHeight

	local header = CreateFrame("Button", nil, section)
	header:SetPoint("TOPLEFT")
	header:SetPoint("TOPRIGHT")
	header:SetHeight(HEADER_HEIGHT)
	local icon = Skin.Icon(header, "minus", 12, "title")
	icon:SetPoint("LEFT")
	header.Icon = icon
	local text = UI.Label(header, title, "Heading")
	if static then
		icon:Hide()
		text:SetPoint("LEFT")
	else
		text:SetPoint("LEFT", icon, "RIGHT", T.space.xs + 2, 0)
	end
	header.Text = text
	section.Header = header

	local warning = CreateFrame("Frame", nil, header)
	warning:SetSize(14, 14)
	warning:SetPoint("LEFT", text, "RIGHT", T.space.xs, 0)
	local dot = Skin.Icon(warning, "dot", 8, "warning")
	dot:SetPoint("CENTER")
	warning:SetScript("OnEnter", function(self) ns.ShowTooltip(self, ns.L.SECTION_CHANGED) end)
	warning:SetScript("OnLeave", GameTooltip_Hide)
	warning:Hide()
	section.Warning = warning

	local rule = Skin.Line(section, "rimSoft")
	rule:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -RULE_GAP)
	rule:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", 0, -RULE_GAP)
	section.Rule = rule

	local content = CreateFrame("Frame", nil, section)
	content:SetPoint("TOPLEFT", rule, "BOTTOMLEFT", 0, -4)
	content:SetPoint("TOPRIGHT", rule, "BOTTOMRIGHT", 0, -4)
	content:SetHeight(contentHeight)
	section.Content = content

	-- returns true when the section's filters differ from the defaults
	section.IsChanged = function() return false end

	function section:Refresh()
		local collapsed = self.collapsed
		icon:SetTexture(T.Texture(collapsed and "plus" or "minus"))
		content:SetShown(not collapsed)
		warning:SetShown(collapsed and self:IsChanged() or false)
		self:SetHeight(HEADER_HEIGHT + RULE_GAP + 1 + (collapsed and 0 or (4 + self.contentHeight)))
	end

	function section:SetCollapsed(collapsed)
		self.collapsed = collapsed and true or false
		self:Refresh()
	end

	if not static then
		header:SetScript("OnEnter", function(self) self.fuiHover = true; PaintHeader(self) end)
		header:SetScript("OnLeave", function(self) self.fuiHover = false; PaintHeader(self) end)
		header:SetScript("OnClick", function()
			T.Play("click")
			section:SetCollapsed(not section.collapsed)
			if onToggle then onToggle(section) end
		end)
	end

	section:SetCollapsed(false)
	return section
end


--[[ Settings controls (the options page is Groups/Settings.lua now; kept for old callers) ]]--

function W.Check(parent, label, get, set, tooltip)
	local check = UI.Check(parent, {label = label, value = get(), tooltip = tooltip and {label, tooltip} or nil,
		onChange = function(value) set(value) end})
	check.Text = check.fuiLabel
	check:HookScript("OnShow", function(self) self:SetValue(get(), true) end)
	return check
end

function W.Button(parent, label, width, onClick)
	return UI.Button(parent, {text = label, width = width or 140, onClick = function(self) onClick(self) end})
end

-- A one-line message box with a label; saves when focus leaves or Enter is pressed.
function W.MessageBox(parent, label, width, get, set)
	local holder = CreateFrame("Frame", nil, parent)
	holder:SetSize(width, 18 + T.space.xs + T.size.control)
	local title = UI.Label(holder, label, "Body")
	title:SetPoint("TOPLEFT")
	local box
	box = UI.Input(holder, {width = width, maxLetters = 255, value = get(),
		onCommit = function(text)
			set(text)
			box:SetValue(get(), true)
		end})
	box:SetPoint("BOTTOMLEFT")
	holder:SetScript("OnShow", function() box:SetValue(get(), true) end)
	holder.EditBox = box
	return holder
end

function W.Slider(parent, label, low, high, step, get, set, format)
	local slider = UI.Slider(parent, {label = label, min = low, max = high, step = step, width = 260,
		value = get(), format = function(value) return (format or "%d"):format(value) end,
		onChange = function(value) set(value) end})
	slider:HookScript("OnShow", function(self) self:SetValue(get(), true) end)
	return slider
end

-- A button that cycles through choices: "Sort players: Newest first".
function W.Cycle(parent, label, choices, get, set, width)
	local button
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
	button = UI.Button(parent, {width = width or 260, onClick = function()
		local current, index = get(), 1
		for i, choice in ipairs(choices) do
			if choice[1] == current then index = i end
		end
		set(choices[index % #choices + 1][1])
		Refresh()
	end})
	button:HookScript("OnShow", Refresh)
	Refresh()
	return button
end
