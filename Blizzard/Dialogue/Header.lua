--[[
	ForeverUI - Dialogue: the title bar and the page's header (the API: Blizzard/Dialogue/Core.lua)

	The quest's kind as a thin stripe along the top (D.SetStripe), the NPC's face and name in the
	title bar (or "Talk" when the NPC is in the header), and the header (D.SetHeader): a quest's
	icon, title and tags (chips: D.NewChip, D.PaintChip), or the NPC's round portrait, name, title
	and reputation. Window.lua's Build makes them (D.BuildHeader).
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local UI = F.UI
local L = F.L
local D = F.Dialogue
local ui = D.ui

local BAR, GAP = D.BAR, D.GAP
local ICON_BOX = 52 -- the quest header's icon box
local PORTRAIT = 64 -- the NPC header's portrait (its ring reaches 4 px further)
local REP_W, REP_H = 120, 8 -- the NPC header's reputation bar (as high as the turn-in cards' bars)
local PORTRAIT_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local QUEST_ICON = F.media .. "Map\\Media\\Pins\\quest_available"

local window, header, stripe

-- the unit's face; with no unit (a board, an object, an item that starts a quest) our painted book
local function Portrait(texture, unit)
	if unit and UnitExists(unit) then
		SetPortraitTexture(texture, unit)
	else
		texture:SetTexture(D.media .. "book")
	end
end
D.Portrait = Portrait

local function NewChip(parent)
	local chip = CreateFrame("Frame", nil, parent)
	chip:SetHeight(18)
	Skin.Box(chip, "card")
	chip.icon = chip:CreateTexture(nil, "ARTWORK")
	chip.icon:SetSize(14, 14)
	chip.icon:SetPoint("LEFT", 4, 0)
	chip.text = T.Text(chip, "Small")
	chip.text:SetPoint("LEFT", chip.icon, "RIGHT", 3, 0)
	chip:EnableMouse(true)
	chip:SetScript("OnEnter", function(self)
		if self.tip then UI.ShowTooltip(self, self.text:GetText(), self.tip) end
	end)
	chip:SetScript("OnLeave", UI.HideTooltip)
	return chip
end
D.NewChip = NewChip

-- paints a chip for tag {text, color, icon, atlas, tip}; returns its width (set on it)
function D.PaintChip(chip, tag)
	local icon = tag.icon
	if icon then
		if tag.atlas then chip.icon:SetAtlas(icon) else chip.icon:SetTexture(icon) end
	end
	chip.icon:SetShown(icon ~= nil)
	chip.text:ClearAllPoints()
	if icon then
		chip.text:SetPoint("LEFT", chip.icon, "RIGHT", 3, 0)
	else
		chip.text:SetPoint("LEFT", chip, "LEFT", 8, 0)
	end
	chip.text:SetText(tag.text or "")
	chip.text:SetTextColor(D.RGB(tag.color or "text"))
	local r, g, b = D.RGB(tag.color or "edge")
	if tag.color then
		chip.fuiFill:SetVertexColor(r, g, b, 0.12)
		chip.fuiRim:SetVertexColor(r, g, b, 0.45)
	else
		chip.fuiFill:SetVertexColor(r, g, b, 0.05)
		chip.fuiRim:SetVertexColor(r, g, b, 0.16)
	end
	chip.tip = tag.tip
	local w = math.ceil(chip.text:GetUnboundedStringWidth()) + (icon and 27 or 16)
	chip:SetWidth(w)
	return w
end

local function BuildHeader(parent)
	local frame = CreateFrame("Frame", nil, parent)
	frame:SetPoint("TOPLEFT")
	frame:SetPoint("TOPRIGHT")
	frame:SetHeight(ICON_BOX)

	-- quest: the icon in a square box
	local box = CreateFrame("Frame", nil, frame)
	box:SetSize(ICON_BOX, ICON_BOX)
	box:SetPoint("TOPLEFT")
	Skin.Box(box, "card")
	box.icon = box:CreateTexture(nil, "ARTWORK")
	box.icon:SetPoint("CENTER")
	frame.box = box

	-- npc: the round portrait in a gold ring
	local portrait = frame:CreateTexture(nil, "ARTWORK")
	portrait:SetSize(PORTRAIT, PORTRAIT)
	portrait:SetPoint("TOPLEFT", 4, -4)
	local mask = frame:CreateMaskTexture()
	mask:SetTexture(PORTRAIT_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	mask:SetAllPoints(portrait)
	portrait:AddMaskTexture(mask)
	local ring = frame:CreateTexture(nil, "OVERLAY")
	ring:SetTexture(T.Texture("ring"))
	ring:SetPoint("TOPLEFT", portrait, "TOPLEFT", -4, 4)
	ring:SetPoint("BOTTOMRIGHT", portrait, "BOTTOMRIGHT", 4, -4)
	ring:SetVertexColor(T.RGBA("rim", 1))
	frame.portrait, frame.ring = portrait, ring

	local title = T.Text(frame, "ReadingTitle")
	title:SetWordWrap(true)
	title:SetMaxLines(2)
	frame.title = title
	frame.subtitle = T.Text(frame, "Small")

	-- npc: the reputation with the NPC's faction (the widgets' progress bar: every bar's look)
	local rep = CreateFrame("Frame", nil, frame)
	rep:SetHeight(14)
	rep.name = T.Text(rep, "Small")
	rep.name:SetPoint("LEFT")
	local bar = UI.ProgressBar(rep, {width = REP_W, height = REP_H, color = "success"})
	bar:SetPoint("LEFT", rep.name, "RIGHT", 8, 0)
	rep.bar = bar
	rep.standing = T.Text(rep, "Number")
	rep.standing:SetPoint("LEFT", bar, "RIGHT", 8, 0)
	rep.value = T.Text(rep, "Number")
	rep.value:SetPoint("LEFT", rep.standing, "RIGHT", 8, 0)
	rep.value:SetTextColor(T.RGBA("textMuted"))
	frame.rep = rep

	frame.chips = {}
	local line = Skin.Line(frame, "line")
	line:SetPoint("BOTTOMLEFT", 0, -GAP / 2)
	line:SetPoint("BOTTOMRIGHT", 0, -GAP / 2)
	frame:Hide()
	return frame
end

-- the title bar: the NPC's face and name (a quest page) or only "Talk" (the NPC is in the header)
local function TitleMode(npc)
	local title = window.fuiTitle
	title:ClearAllPoints()
	if npc then
		window.face:Hide()
		title:SetPoint("LEFT", window.fuiTitleX, 0)
		title:SetTextColor(T.RGBA("textMuted"))
		title:SetText(L.DLG_TALK)
	else
		window.face:Show()
		title:SetPoint("LEFT", window.face, "RIGHT", T.space.sm, 0)
		title:SetTextColor(T.RGBA("title"))
		title:SetText(D.npcName or "")
	end
	title:SetPoint("RIGHT", -40, 0)
end

-- the stripe, the NPC's face in the title bar and the header, on our window (Window.lua's Build)
function D.BuildHeader(frame)
	window = frame

	-- the quest's kind: a thin stripe along the top, inside the rim (from the medallion's edge)
	stripe = window:CreateTexture(nil, "BORDER", nil, 0)
	stripe:SetColorTexture(1, 1, 1, 1)
	stripe:SetPoint("TOPLEFT", UI.MedallionSize(), -1)
	stripe:SetPoint("TOPRIGHT", -2, -1)
	stripe:SetHeight(3)
	stripe:Hide()

	-- the NPC's portrait before its name in the title bar
	local face = window.titleBar:CreateTexture(nil, "ARTWORK")
	face:SetSize(20, 20)
	face:SetPoint("LEFT", window.fuiTitleX, 0)
	local mask = window.titleBar:CreateMaskTexture()
	mask:SetTexture(PORTRAIT_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	mask:SetAllPoints(face)
	face:AddMaskTexture(mask)
	window.face = face
	TitleMode(false)

	header = BuildHeader(window.content)
	return header
end


--[[ Stripe and header ]]--

function D.SetStripe(name)
	if not stripe then return end
	if not name then
		stripe:Hide()
		return
	end
	local r, g, b = D.RGB(name)
	stripe:SetGradient("HORIZONTAL", CreateColor(r, g, b, 1), CreateColor(r, g, b, 0.25))
	stripe:Show()
end

-- a game icon (a file id or Interface\Icons\...) loses its built-in border; our painted ones do not
local function IsGameIcon(icon)
	return type(icon) == "number" or (type(icon) == "string" and icon:lower():find("^interface[\\/]icons[\\/]") ~= nil)
end

local function QuestHeader(opts)
	local room = D.Width() + BAR
	local box, icon = header.box, header.box.icon
	box:Show()
	header.portrait:Hide()
	header.ring:Hide()
	header.subtitle:Hide()
	header.rep:Hide()

	local source = opts.icon or QUEST_ICON
	if opts.iconAtlas then icon:SetAtlas(source) else icon:SetTexture(source) end
	if IsGameIcon(source) then
		icon:SetSize(ICON_BOX - 8, ICON_BOX - 8)
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	else
		icon:SetSize(30, 30)
		icon:SetTexCoord(0, 1, 0, 1)
	end
	if opts.iconColor then
		local r, g, b = D.RGB(opts.iconColor)
		box.fuiFill:SetVertexColor(r, g, b, 0.14)
		box.fuiRim:SetVertexColor(r, g, b, 0.7)
	else
		box.fuiFill:SetVertexColor(T.RGBA("surface"))
		box.fuiRim:SetVertexColor(T.RGBA("edge"))
	end

	local left = ICON_BOX + T.space.md
	local title = header.title
	title:SetWidth(room - left)
	title:SetTextColor(T.RGBA("title"))
	title:SetText(opts.title or "")
	local titleH = math.ceil(title:GetStringHeight())

	-- tags under the title, left to right, wrapped to a second row when needed
	for _, chip in ipairs(header.chips) do chip:Hide() end
	local x, row = 0, 0
	local spots = {}
	for i, tag in ipairs(opts.tags or {}) do
		local chip = header.chips[i] or NewChip(header)
		header.chips[i] = chip
		local w = D.PaintChip(chip, tag)
		if x > 0 and x + w > room - left then x, row = 0, row + 1 end
		spots[i] = {x, row}
		x = x + w + 4
	end
	local tagsH = #spots > 0 and (6 + (row + 1) * 22) or 0
	local stackH = titleH + tagsH
	local top = math.max(0, math.floor((ICON_BOX - stackH) / 2)) -- (short: centred on the icon)
	title:ClearAllPoints()
	title:SetPoint("TOPLEFT", header, "TOPLEFT", left, -top)
	for i, spot in ipairs(spots) do
		local chip = header.chips[i]
		chip:ClearAllPoints()
		chip:SetPoint("TOPLEFT", header, "TOPLEFT", left + spot[1], -(top + titleH + 6 + spot[2] * 22))
		chip:Show()
	end
	header:SetHeight(math.max(ICON_BOX, stackH + 2))
end

local function NpcHeader(opts)
	local room = D.Width() + BAR
	local size = PORTRAIT + 8
	header.box:Hide()
	for _, chip in ipairs(header.chips) do chip:Hide() end
	Portrait(header.portrait, D.unit)
	header.portrait:Show()
	header.ring:Show()

	local left = size + T.space.md
	local title = header.title
	title:SetWidth(room - left)
	title:SetTextColor(T.RGBA("title"))
	title:SetText(opts.title or D.npcName or "")
	local stackH = math.ceil(title:GetStringHeight())

	local subtitle = header.subtitle
	subtitle:SetShown(opts.subtitle ~= nil)
	local subTop
	if opts.subtitle then
		subtitle:SetWidth(room - left)
		subtitle:SetText(opts.subtitle)
		subTop = stackH + 3
		stackH = subTop + math.ceil(subtitle:GetStringHeight())
	end

	local rep, info = header.rep, opts.rep
	rep:SetShown(info ~= nil)
	local repTop
	if info then
		rep.name:SetText(info.name or "")
		local min, max, value = info.min or 0, info.max or 0, info.value or 0
		local span = max - min
		-- (min to max, the bar's 0 to 1: a level with no span, the last one, shows full)
		local share = span > 0 and math.min(1, math.max(0, (value - min) / span)) or 1
		rep.bar:SetColor(T.color[info.color] and info.color or "success")
		rep.bar:SetValue(share)
		rep.standing:SetText(info.standing or "")
		rep.standing:SetTextColor(D.RGB(info.color or "success"))
		if span > 0 then
			rep.value:SetText(BreakUpLargeNumbers(value - min) .. " / " .. BreakUpLargeNumbers(span))
		else
			rep.value:SetText("")
		end
		rep:SetWidth(room - left)
		repTop = stackH + 6
		stackH = repTop + 14
	end

	local top = math.max(0, math.floor((size - stackH) / 2))
	title:ClearAllPoints()
	title:SetPoint("TOPLEFT", header, "TOPLEFT", left, -top)
	if subTop then
		subtitle:ClearAllPoints()
		subtitle:SetPoint("TOPLEFT", header, "TOPLEFT", left, -(top + subTop))
	end
	if repTop then
		rep:ClearAllPoints()
		rep:SetPoint("TOPLEFT", header, "TOPLEFT", left, -(top + repTop))
	end
	header:SetHeight(math.max(size, stackH + 2))
end

function D.SetHeader(opts)
	local body = ui.body
	TitleMode(opts ~= nil and opts.npc)
	if not opts then
		header:Hide()
		body:SetPoint("TOPLEFT", window.content, "TOPLEFT")
		body:SetPoint("TOPRIGHT", window.content, "TOPRIGHT")
		return
	end
	header:Show()
	if opts.npc then NpcHeader(opts) else QuestHeader(opts) end
	body:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -GAP * 1.5)
	body:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", 0, -GAP * 1.5)
end
