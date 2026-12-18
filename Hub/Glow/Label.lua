--[[
	Glow: the object's name and its kind's icon above the light (Glow.NewLabel; the preview
	has one of its own).
--]]

local _, F = ...
local ns = F.Hub
local T = F.Theme
local Glow = ns.Glow
local G = Glow.shared
local Look, fontFiles = G.Look, G.fontFiles

local db
G.OnData(function(data) db = data end)

-- Name and category icon of the object above the light: a small dark plate of ours (fill and
-- soft gold rim) hugging the icon in its box, the name in a light tint of the category's color
-- and the quest progress.
local Label = {}
Label.__index = Label

local PLATE_PAD, PLATE_GAP = 4, 4 -- plate around its content, between icon, name and progress
local ICON_CROP = 0.08

-- a theme texture on frame, nine-sliced, in a color token
local function Sliced(frame, file, layer, sublevel, color, alpha)
	local texture = T.Skin.Sliced(frame, file, layer, sublevel)
	texture:SetVertexColor(T.RGBA(color, alpha))
	texture:SetAllPoints()
	return texture
end

function Glow.NewLabel()
	local frame = CreateFrame("Frame")
	frame:SetSize(1, 1)
	frame:Hide()
	local label = setmetatable({frame = frame}, Label)
	Sliced(frame, "fill", "BACKGROUND", -8, "window", 0.75)
	Sliced(frame, "rim", "BORDER", 0, "rimSoft")
	local box = CreateFrame("Frame", nil, frame)
	box:SetSize(1, 1)
	Sliced(box, "fill", "BACKGROUND", 0, "control")
	Sliced(box, "rim", "OVERLAY", 0, "rimSoft")
	label.box = box
	label.icon = box:CreateTexture(nil, "ARTWORK")
	label.icon:SetPoint("TOPLEFT", 2, -2)
	label.icon:SetPoint("BOTTOMRIGHT", -2, 2)
	label.icon:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
	label.name = T.Text(frame, "Body", "OVERLAY")
	label.progress = T.Text(frame, "Number", "OVERLAY")
	label.progress:SetPoint("LEFT", label.name, "RIGHT", PLATE_GAP, 0)
	label.progress:SetTextColor(T.RGBA("text"))
	for _, text in ipairs({label.name, label.progress}) do
		text:SetShadowColor(0, 0, 0, 0.9)
		text:SetShadowOffset(1, -1)
	end
	label.font, label.height, label.flags = label.name:GetFont()
	label.numbers = label.progress:GetFont()
	return label
end

-- unit: the object (nil in the preview). category: whose look settings apply (nil: every
-- object's); iconCategory: whose icon shows, when not that one.
function Label:Show(anchor, unit, name, category, progress, followAlpha, iconCategory)
	local showName, showIcon = Look(category, "showName"), Look(category, "showIcon")
	if db.glowOnly or not (showName or showIcon) then
		self:Hide()
		return
	end
	local frame = self.frame
	local height = (self.height or 12) * Look(category, "textSize") / 100
	local iconPath = Glow.ICONS[iconCategory or category or "other"] or Glow.ICONS.other
	local hasIcon = showIcon and self.icon:SetTexture(iconPath) ~= false
	local crop = Glow.IsGameIcon(iconPath) and ICON_CROP or 0
	self.icon:SetTexCoord(crop, 1 - crop, crop, 1 - crop)
	self.box:SetShown(hasIcon)
	self.name:SetText(name or "")
	self.name:SetShown(showName)
	local hasProgress = showName and progress ~= nil
	self.progress:SetText(progress or "")
	self.progress:SetShown(hasProgress)
	local width, inner = 0, 0
	if showName then
		local file = fontFiles[Look(category, "font")] or self.font
		if not (file and pcall(self.name.SetFont, self.name, file, height, self.flags)) and self.font then
			self.name:SetFont(self.font, height, self.flags)
		end
		width, inner = self.name:GetStringWidth(), height
		if hasProgress then
			pcall(self.progress.SetFont, self.progress, self.numbers, height, self.flags)
			width = width + PLATE_GAP + self.progress:GetStringWidth()
		end
	end
	local side = hasIcon and math.floor(math.max(height * 1.6, 18) + 0.5) or 0
	if hasIcon then
		self.box:SetSize(side, side)
		self.box:ClearAllPoints()
		self.box:SetPoint("LEFT", frame, "LEFT", PLATE_PAD, 0)
		if showName then width = width + side + PLATE_GAP else width = side end
	end
	self.name:ClearAllPoints()
	self.name:SetPoint("LEFT", frame, "LEFT", PLATE_PAD + (hasIcon and side + PLATE_GAP or 0), 0)
	frame:SetSize(math.ceil(width) + 2 * PLATE_PAD, math.ceil(math.max(side, inner + 2)) + 2 * PLATE_PAD)
	if self.anchor ~= anchor then
		self.anchor = anchor
		frame:SetParent(anchor)
		frame:ClearAllPoints()
		frame:SetPoint("CENTER", anchor, "CENTER")
		local ok, level = pcall(anchor.GetFrameLevel, anchor)
		if ok and type(level) == "number" then frame:SetFrameLevel(level + 2) end
	end
	frame:SetIgnoreParentAlpha(not followAlpha)
	self.category = category
	frame:Show()
end

-- The name takes a light tint of the light's color, dimmed on a refused object.
function Label:SetState(stateName, r, g, b)
	self.name:SetTextColor(r + (1 - r) * 0.6, g + (1 - g) * 0.6, b + (1 - b) * 0.6)
	self.frame:SetAlpha(stateName == "locked" and (db.hideLocked and 0 or 0.6) or 1)
end

function Label:Hide()
	local frame = self.frame
	frame:Hide()
	frame:ClearAllPoints()
	frame:SetParent(nil)
	self.anchor = nil
end
