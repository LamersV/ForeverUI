--[[
	ForeverUI - Bestiary: the Inspect window (docs/interfaces/inspecionar.html)

	680 x 500 (UI.Window with our medallion: the creature type's painted icon). The pages
	(Overview, Bestiary) are bookmarks on the right edge, as the other windows' side
	tabs (Kit.SideTabBox); the source chip ("Live" / "From the bestiary") and "Follow the target"
	sit in the title bar. Below, the model on the left (236 wide, our model
	backdrop, zoom / rotate / reset buttons, the rank and reaction tags and where it was seen)
	and a card with the tab's page on the right.

	The NPC shown is "live" while a unit token shows it (target, focus, mouseover, a nameplate):
	the model is SetUnit's and health, auras and casts follow the unit's events, registered for
	that token only and only while the window is open; each event redraws its own part (in a
	fight the health events alone come several times a second). Otherwise it comes from the
	bestiary: the model by its saved display id or SetCreature(npcID), the rest from the saved
	entry.

	Built the first time it opens. Nothing here writes on a game frame.
--]]

local _, F = ...
local ns = F.Bestiary
local L = ns.L
local T = F.Theme
local Skin = T.Skin
local Bars = T.Bars
local UI = F.UI
local Kit = F.SkinKit
local Rules = ns.Rules

local type, ipairs, pairs, pcall, tostring = type, ipairs, pairs, pcall, tostring
local floor, ceil, max, min = math.floor, math.ceil, math.max, math.min
local ReadableNumber, ReadableText, IsSecret = F.ReadableNumber, F.ReadableText, F.IsSecret

local NAME = "ForeverUIBestiaryFrame"
local WIDTH, HEIGHT = 680, 500
local PAD, GAP = T.space.md, T.space.sm
local MODEL_W = 236
local CARD_W = WIDTH - PAD * 2 - MODEL_W - PAD
local SCROLL_GAP = 6 -- between a page and its scroll bar (UI.ScrollArea's)
local PAGE_W = CARD_W - PAD * 2 - T.size.scrollBar - SCROLL_GAP
local LABEL_W = 56 -- the bars' names
local BAR_H = 20
local HEADER_H = 20 -- UI.Header's
-- the overview's fixed health block: its header, health and power, and the gap under it
local VITALS_H = HEADER_H + T.space.sm + BAR_H + T.space.xs + BAR_H + T.space.lg
local SHEET_ROW = 20
local AURA = 24
local AURAS_MAX = 12
local TAG_H = 18
local CONTROL = 22 -- the model's buttons
local CONTROL_ALPHA = 0.5
local ZOOM_MIN, ZOOM_MAX, ZOOM_STEP = 0.5, 2.5, 0.15
local TURN = 0.4 -- radians per click of a rotate button
local DRAG_TURN = 0.015 -- radians per pixel dragged
local MODEL_TRIES, MODEL_RETRY = 3, 1.5 -- a model not in the client's cache asked again
local BASE_SPEED = 7 -- yards per second of a normal run (100%)
local CROP = Skin.CROP

local frame -- the window
local current = {} -- the NPC shown: id, guid, unit (a live token, or nil), entry
local query, typeFilter, raresOnly = "", nil, false
local zoom, facing, dragX, modelLoaded, modelTries = 1, 0, 0, false, 0

-- forward declarations (the pieces call each other)
local Refresh, RefreshOverview, FillList, ShowTab, Resolve, FollowUnit


--[[ Small helpers ]]--

local function Num(value)
	value = floor(value + 0.5)
	return BreakUpLargeNumbers and BreakUpLargeNumbers(value) or tostring(value)
end

local function Crop(texture)
	texture:SetTexCoord(CROP, 1 - CROP, CROP, 1 - CROP)
end

-- "today, 21:04" or "16/11/2026 21:04"
local function When(stamp)
	if type(stamp) ~= "number" then return "?" end
	if date("%Y%m%d", stamp) == date("%Y%m%d") then return L.BES_TODAY:format(date("%H:%M", stamp)) end
	return date("%d/%m/%Y %H:%M", stamp)
end

-- a class file's name ("WARRIOR" -> "Guerreiro"), or nil (an NPC without a class of the game)
local function ClassName(class)
	local names = LOCALIZED_CLASS_NAMES_MALE
	return type(class) == "string" and type(names) == "table" and names[class] or nil
end

local function ReactionText(reaction)
	if reaction == "hostile" then return L.BES_HOSTILE end
	if reaction == "neutral" then return L.BES_NEUTRAL end
	if reaction == "friendly" then return L.BES_FRIENDLY end
end

-- a row of rows made on demand, reused across refreshes
local function Pool(make)
	local rows = {}
	return function(i)
		local row = rows[i]
		if not row then
			row = make()
			rows[i] = row
		end
		return row
	end, rows
end

local function HideAll(rows, from)
	for i = from or 1, #rows do rows[i]:Hide() end
end


--[[ Tags and the source chip ]]--

local function NewTag(parent, height)
	local tag = CreateFrame("Frame", nil, parent)
	tag:SetHeight(height or TAG_H)
	local _, rim = Skin.Panel(tag, {fill = "raised", rim = "rimSoft"})
	tag.rim = rim
	tag.text = UI.Label(tag, nil, "SmallText")
	tag.text:SetPoint("CENTER")
	return tag
end

-- text in (r, g, b) (nil: the text colour) with a rim of that colour
local function SetTag(tag, text, r, g, b, extra)
	tag.text:SetText(text or "")
	tag:SetWidth(ceil(tag.text:GetUnboundedStringWidth()) + T.space.sm * 2 + (extra or 0))
	if r then
		tag.text:SetTextColor(r, g, b)
		tag.rim:SetVertexColor(r, g, b, 0.5)
	else
		tag.text:SetTextColor(T.RGBA("text"))
		tag.rim:SetVertexColor(T.RGBA("rimSoft"))
	end
	tag:SetShown(text ~= nil and text ~= "")
end


--[[ The model ]]--

local model, modelMessage

local function Camera()
	pcall(model.SetCamDistanceScale, model, zoom)
	pcall(model.SetFacing, model, facing)
end

local function ModelText(text)
	modelMessage:SetText(text or "")
	modelMessage:SetShown(text ~= nil)
end

local function ClearModel()
	model:SetScript("OnUpdate", nil)
	if model.ClearModel then pcall(model.ClearModel, model) end
	modelLoaded = false
end

local function ModelSaved()
	local id, entry = current.id, current.entry
	if not id then return end
	local ok
	if entry and ReadableNumber(entry.d) and modelTries == 0 then
		ok = pcall(model.SetDisplayInfo, model, entry.d)
	else
		ok = pcall(model.SetCreature, model, id)
	end
	Camera()
	-- (a creature the client has not met yet loads later, or never: asked again a few times)
	if ok and modelTries < MODEL_TRIES then
		modelTries = modelTries + 1
		ns:Defer("model", function()
			if not modelLoaded and frame:IsShown() and current.id == id and not current.unit then ModelSaved() end
		end, MODEL_RETRY)
	end
end

-- The model of the NPC shown: the live unit's, or the saved one's.
local function ShowModel()
	ClearModel()
	modelTries = 0
	if not current.id then
		ModelText(L.BES_NO_NPC)
		return
	end
	ModelText(L.BES_LOADING)
	if current.unit then
		pcall(model.SetUnit, model, current.unit)
		Camera()
	else
		ModelSaved()
	end
end

local function OnModelLoaded()
	modelLoaded = true
	ModelText(nil)
	Camera()
	-- the display id saved, so the bestiary shows it later without asking the server
	local entry = current.entry
	if entry and current.id and ns.npcs and ns.npcs[current.id] == entry then
		local ok, display = pcall(model.GetDisplayInfo, model)
		display = ok and ReadableNumber(display)
		if display and display > 0 then entry.d = display end
	end
end

local function Turn(delta)
	facing = facing + delta
	pcall(model.SetFacing, model, facing)
end

local function Zoom(delta)
	zoom = max(ZOOM_MIN, min(ZOOM_MAX, zoom + delta))
	pcall(model.SetCamDistanceScale, model, zoom)
end

local function ResetCamera()
	zoom, facing = 1, 0
	pcall(model.SetPosition, model, 0, 0, 0)
	Camera()
end

-- (OnUpdate only while the left button drags the model)
local function DragUpdate()
	local x = GetCursorPosition()
	Turn((x - dragX) * DRAG_TURN)
	dragX = x
end

local function BuildModel(parent)
	local view = CreateFrame("Frame", nil, parent)
	Kit.ModelBackdrop(view)
	Skin.Panel(view, {fill = "none", rim = "edge"})

	model = CreateFrame("PlayerModel", nil, view)
	model:SetPoint("TOPLEFT", 2, -2)
	model:SetPoint("BOTTOMRIGHT", -2, 2)
	model:EnableMouse(true)
	model:EnableMouseWheel(true)
	model:SetScript("OnModelLoaded", OnModelLoaded)
	model:SetScript("OnMouseDown", function(self, button)
		if button ~= "LeftButton" then return end
		dragX = GetCursorPosition()
		self:SetScript("OnUpdate", DragUpdate)
	end)
	model:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)
	model:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
	model:SetScript("OnMouseWheel", function(_, delta) Zoom(-delta * ZOOM_STEP) end)

	-- over the model: its buttons, the message and the plate (frames above it)
	local over = CreateFrame("Frame", nil, view)
	over:SetAllPoints()
	over:SetFrameLevel(model:GetFrameLevel() + 2)

	local controls = CreateFrame("Frame", nil, over)
	controls:SetSize(CONTROL * 5 + T.space.xs * 4, CONTROL)
	controls:SetPoint("TOP", 0, -GAP)
	controls:SetAlpha(CONTROL_ALPHA)
	local buttons = {
		{"plus", function() Zoom(-ZOOM_STEP) end},
		{"minus", function() Zoom(ZOOM_STEP) end},
		{"chevron", function() Turn(-TURN) end, "left"},
		{"chevron", function() Turn(TURN) end, "right"},
		{"ring", ResetCamera},
	}
	for i, spec in ipairs(buttons) do
		local button = UI.IconButton(controls, {icon = spec[1], size = CONTROL, iconSize = 10, style = "button",
			onClick = spec[2]})
		button:SetPoint("LEFT", (i - 1) * (CONTROL + T.space.xs), 0)
		if spec[3] then Kit.PointChevron(button.fuiIcon, spec[3]) end
		button:HookScript("OnEnter", function() controls:SetAlpha(1) end)
		button:HookScript("OnLeave", function() controls:SetAlpha(CONTROL_ALPHA) end)
	end

	modelMessage = UI.Label(over, nil, "Small")
	modelMessage:SetPoint("TOPLEFT", GAP, -(GAP + CONTROL + T.space.lg))
	modelMessage:SetPoint("TOPRIGHT", -GAP, -(GAP + CONTROL + T.space.lg))
	modelMessage:SetJustifyH("CENTER")
	modelMessage:SetWordWrap(true)

	local plate = CreateFrame("Frame", nil, over)
	plate:SetPoint("BOTTOMLEFT", GAP, GAP)
	plate:SetPoint("BOTTOMRIGHT", -GAP, GAP)
	plate:SetHeight(TAG_H + T.space.xs + 14)
	frame.Where = UI.Label(plate, nil, "Small")
	frame.Where:SetPoint("BOTTOM")
	frame.RankTag = NewTag(plate)
	frame.ReactionTag = NewTag(plate)
	frame.RankTag:SetPoint("BOTTOMRIGHT", plate, "BOTTOM", -T.space.xs / 2, 14 + T.space.xs)
	frame.ReactionTag:SetPoint("BOTTOMLEFT", plate, "BOTTOM", T.space.xs / 2, 14 + T.space.xs)
	return view
end


--[[ Header: title, medallion, chip and plate ]]--

local function LiveLevel(unit)
	local level = ReadableNumber(UnitLevel(unit))
	if not level then return nil end
	return level > 0 and level or -1
end

local function LevelText(entry, unit)
	if unit then
		local level = LiveLevel(unit)
		if level then return level > 0 and tostring(level) or "??" end
	end
	return ns.LevelText(entry)
end

local function RefreshHeader()
	local entry, unit = current.entry, current.unit
	if not (current.id and entry) then
		frame:SetTitle(L.INSPECT_TITLE)
		frame:SetMedallion(ns.icon)
		frame.Chip:Hide()
		frame.RankTag:Hide()
		frame.ReactionTag:Hide()
		frame.Where:SetText("")
		return
	end
	local rank = unit and ReadableText(UnitClassification(unit)) or entry.c
	local typeName = unit and ReadableText(UnitCreatureType(unit)) or entry.t
	local parts = {L.BES_LEVEL .. " " .. LevelText(entry, unit)}
	if rank and rank ~= "normal" then parts[1] = parts[1] .. " " .. ns.RankText(rank) end
	if typeName then parts[#parts + 1] = typeName end
	frame:SetTitle((entry.n or "?") .. "  " .. T.Paint("textMuted", table.concat(parts, " · ")))
	frame:SetMedallion(ns.TypeIcon(typeName))

	local live = unit ~= nil
	frame.Chip.text:SetText(live and L.BES_LIVE or L.BES_SAVED)
	frame.Chip.dot:SetTexture(T.Texture(live and "dot" or "ring"))
	local token = live and "accent" or "textMuted"
	frame.Chip.text:SetTextColor(T.RGBA(token))
	frame.Chip.dot:SetVertexColor(T.RGBA(token))
	frame.Chip.rim:SetVertexColor(T.RGBA(live and "accent" or "edge", live and 0.45 or nil))
	frame.Chip:SetWidth(ceil(frame.Chip.text:GetUnboundedStringWidth()) + 8 + T.space.xs + T.space.sm * 2)
	frame.Chip.tip = live and L.BES_LIVE_TIP or L.BES_SAVED_TIP
	frame.Chip:Show()

	local gold = T.color.gold
	if ns.IsSpecial(rank) then
		SetTag(frame.RankTag, ns.RankText(rank), gold[1], gold[2], gold[3])
	else
		SetTag(frame.RankTag, ns.RankText(rank))
	end
	local reaction = unit and ns.Reaction(unit) or entry.r
	local color = reaction and T.reaction[reaction]
	SetTag(frame.ReactionTag, ReactionText(reaction), color and color[1], color and color[2], color and color[3])
	if not frame.ReactionTag:IsShown() then
		frame.RankTag:ClearAllPoints()
		frame.RankTag:SetPoint("BOTTOM", frame.Where, "TOP", 0, T.space.xs)
	else
		frame.RankTag:ClearAllPoints()
		frame.RankTag:SetPoint("BOTTOMRIGHT", frame.Where:GetParent(), "BOTTOM", -T.space.xs / 2, 14 + T.space.xs)
	end
	frame.Where:SetText(L.BES_WHERE:format(entry.z or (unit and ns.Zone()) or "?", tostring(current.id)))
end


--[[ Bars (health, power, cast) ]]--

local function NewBar(parent, label)
	local row = CreateFrame("Frame", nil, parent)
	row:SetSize(PAGE_W, BAR_H)
	local x = 0
	if label then
		row.name = UI.Label(row, label, "BodyMuted")
		row.name:SetPoint("LEFT")
		row.name:SetWidth(LABEL_W)
		row.name:SetJustifyH("LEFT")
		x = LABEL_W + GAP
	end
	row.x = x
	local bar = CreateFrame("StatusBar", nil, row)
	bar:SetPoint("TOPLEFT", x + 2, -2)
	bar:SetPoint("BOTTOMRIGHT", -2, 2)
	bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8x8")
	bar:SetMinMaxValues(0, 1)
	Bars.Track(row, bar, 2, 2, "OVERLAY", 2)
	row.round = Bars.RoundFill(bar, "ARTWORK", 1)
	Bars.RoundFillOn(row.round, bar:GetStatusBarTexture())
	row.text = UI.Label(bar, nil, "Number", "OVERLAY")
	row.text:SetPoint("CENTER")
	row.text:SetShadowOffset(1, -1)
	row.bar = bar
	return row
end

-- Only readable numbers reach a bar: a secret one would make the page's size secret too (its
-- scroll range then breaks the game's scroll code). A secret value: the bar full, the text "?".
local function SetBar(row, value, maximum)
	value, maximum = ReadableNumber(value), ReadableNumber(maximum)
	if not (value and maximum and maximum > 0) then value, maximum = 1, 1 end
	row.bar:SetMinMaxValues(0, maximum)
	row.bar:SetValue(value)
end

-- (an icon the game hides: the question mark; never a secret value on a texture of the page)
local UNKNOWN_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"
local function SetIcon(texture, icon)
	if icon == nil or IsSecret(icon) then icon = UNKNOWN_ICON end
	texture:SetTexture(icon)
end


--[[ Overview ]]--

local o = {} -- the overview's pieces

local function NewCell(parent, label)
	local cell = CreateFrame("Frame", nil, parent)
	cell:SetSize(floor((PAGE_W - PAD) / 2), SHEET_ROW)
	local name = UI.Label(cell, label, "BodyMuted")
	name:SetPoint("LEFT", T.space.xs, 0)
	cell.value = UI.Label(cell, nil, "Body")
	cell.value:SetPoint("RIGHT", -T.space.xs, 0)
	cell.value:SetJustifyH("RIGHT")
	return cell
end

local function SetCell(cell, text, r, g, b)
	cell.value:SetText(text or "—")
	if text and r then
		cell.value:SetTextColor(r, g, b)
	else
		cell.value:SetTextColor(T.RGBA(text and "text" or "textDisabled"))
	end
end

local function NewAura(parent)
	local button = CreateFrame("Button", nil, parent)
	button:SetSize(AURA, AURA)
	button.icon = button:CreateTexture(nil, "ARTWORK")
	button.icon:SetAllPoints()
	Crop(button.icon)
	button.rim = Skin.IconBox(button, button.icon, 1)
	button:SetScript("OnEnter", function(self)
		if not (self.unit and self.index) then return end
		GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
		if pcall(GameTooltip.SetUnitAura, GameTooltip, self.unit, self.index, self.filter) then GameTooltip:Show() end
	end)
	button:SetScript("OnLeave", function() GameTooltip:Hide() end)
	return button
end

-- The scrolling part of the overview: under the health block when it shows (top: its height).
local function PlaceArea(top)
	o.area:ClearAllPoints()
	o.area:SetPoint("TOPLEFT", PAD, -(PAD + top))
	o.area:SetPoint("BOTTOMRIGHT", -(PAD + T.size.scrollBar + SCROLL_GAP), PAD)
end

local function BuildOverview(page)
	-- health and power: fixed at the page's top, out of the scrolling part. They take the game's
	-- secret values as they are (as the unit frames do); inside a scroll child a secret value
	-- makes its scroll range secret, which breaks the game's scroll code.
	o.vitals = CreateFrame("Frame", nil, page)
	o.vitals:SetPoint("TOPLEFT", PAD, -PAD)
	o.vitals:SetSize(PAGE_W, VITALS_H)
	o.hHealth = UI.Header(o.vitals, L.BES_SEC_HEALTH, PAGE_W)
	o.hHealth:SetPoint("TOPLEFT")
	o.health = NewBar(o.vitals, L.BES_HEALTH)
	o.health:SetPoint("TOPLEFT", o.hHealth, "BOTTOMLEFT", 0, -GAP)
	Bars.PaintRoundFill(o.health.round, T.RGBA("success"))
	o.power = NewBar(o.vitals, L.BES_POWER)
	o.power:SetPoint("TOPLEFT", o.health, "BOTTOMLEFT", 0, -T.space.xs)
	o.vitals:Hide()

	local area, content = UI.ScrollArea(page)
	o.area, o.content = area, content
	PlaceArea(0)

	o.empty = UI.Note(content, L.BES_NO_NPC, PAGE_W)

	o.hSheet = UI.Header(content, L.BES_SEC_SHEET, PAGE_W)
	o.sheet = CreateFrame("Frame", nil, content)
	o.sheet:SetSize(PAGE_W, SHEET_ROW * 4)
	o.cells = {}
	local labels = {
		{"level", L.BES_LEVEL}, {"rank", L.BES_RANK}, {"type", L.BES_TYPE}, {"family", L.BES_FAMILY},
		{"class", L.BES_CLASS}, {"reaction", L.BES_REACTION}, {"speed", L.BES_SPEED}, {"threat", L.BES_THREAT},
	}
	for i, spec in ipairs(labels) do
		local cell = NewCell(o.sheet, spec[2])
		local column, line = (i - 1) % 2, floor((i - 1) / 2)
		cell:SetPoint("TOPLEFT", column * (cell:GetWidth() + PAD), -line * SHEET_ROW)
		o.cells[spec[1]] = cell
	end

	o.hAuras = UI.Header(content, L.BES_SEC_AURAS, PAGE_W)
	o.auras = CreateFrame("Frame", nil, content)
	o.auras:SetSize(PAGE_W, AURA)
	o.auraButton, o.auraButtons = Pool(function() return NewAura(o.auras) end)
	o.auraNote = UI.Note(content, nil, PAGE_W)

	o.hCast = UI.Header(content, L.BES_SEC_CAST, PAGE_W)
	o.cast = CreateFrame("Frame", nil, content)
	o.cast:SetSize(PAGE_W, BAR_H)
	o.castIcon = o.cast:CreateTexture(nil, "ARTWORK")
	o.castIcon:SetSize(BAR_H, BAR_H)
	o.castIcon:SetPoint("LEFT")
	Crop(o.castIcon)
	o.castBar = NewBar(o.cast)
	o.castBar:ClearAllPoints()
	o.castBar:SetPoint("LEFT", BAR_H + GAP, 0)
	o.castBar:SetWidth(PAGE_W - BAR_H - GAP)
	o.castNote = UI.Note(content, nil, PAGE_W)
	-- (a client without StatusBar:SetTimerDuration: an OnUpdate only while a cast with readable
	-- times runs)
	o.castDriver = CreateFrame("Frame", nil, o.cast)
	o.castDriver:Hide()
	o.castDriver:SetScript("OnUpdate", function()
		local cast = o.castInfo
		if not cast then return end
		local now = GetTime() * 1000
		local total = cast.finish - cast.start
		local done = max(0, min(total, now - cast.start))
		local shown = cast.channel and (total - done) or done
		pcall(o.castBar.bar.SetValue, o.castBar.bar, shown)
		o.castBar.text:SetText(("%s · %.1f / %.1f s"):format(cast.name, done / 1000, total / 1000))
		if now >= cast.finish then o.castDriver:Hide() end
	end)

	o.hCombat = UI.Header(content, L.BES_SEC_COMBAT .. "  " .. T.Paint("textMuted", L.BES_ALL_CHARS), PAGE_W)
	o.combat = UI.Note(content, nil, PAGE_W)

	-- where it was seen (Core.lua's entry.p): a link per place opens our map there with the waypoint
	o.hSpots = UI.Header(content, L.BES_SEC_SPOTS, PAGE_W)
	o.spotsNote = UI.Note(content, L.BES_SPOTS_NONE, PAGE_W)
	o.spots = {}
	for i = 1, 5 do
		local link = UI.Link(content, {onClick = function(self) ns.ShowSpot(self.spot, self.spotName) end})
		UI.AttachTooltip(link, {L.BES_SPOT_TIP_TITLE, L.BES_SPOT_TIP})
		o.spots[i] = link
	end
end

-- A value for a bar's text, secret or not: the game's formatter takes a secret one and hands
-- back a secret text the font string shows (as the unit frames' UF.Short).
local function Short(value)
	local ok, text = pcall(AbbreviateNumbers, value)
	if ok then return text end
	local number = ReadableNumber(value)
	return number and Num(number) or "?"
end

-- 0..100, secret or not (the game's curve takes a secret health), or nil
local function HealthPercent(unit)
	if UnitHealthPercent and CurveConstants and CurveConstants.ScaleTo100 then
		local ok, value = pcall(UnitHealthPercent, unit, true, CurveConstants.ScaleTo100)
		if ok and (IsSecret(value) or value ~= nil) then return value end
	end
	local h, m = ReadableNumber(UnitHealth(unit)), ReadableNumber(UnitHealthMax(unit))
	if h and m and m > 0 then return h / m * 100 end
end

-- a fixed bar (not in the scrolling part): the values as the game gives them
local function SetLiveBar(row, value, maximum)
	pcall(row.bar.SetMinMaxValues, row.bar, 0, maximum)
	pcall(row.bar.SetValue, row.bar, value)
end

local function SetValues(text, value, maximum, percent)
	local ok
	if IsSecret(percent) or percent ~= nil then
		ok = pcall(text.SetFormattedText, text, "%s / %s (%.0f%%)", Short(value), Short(maximum), percent)
	else
		ok = pcall(text.SetFormattedText, text, "%s / %s", Short(value), Short(maximum))
	end
	if not ok then text:SetText("?") end
end

-- Health and power of the live unit; false when it has no power.
local function RefreshHealth(unit)
	local health, maximum = UnitHealth(unit), UnitHealthMax(unit)
	SetLiveBar(o.health, health, maximum)
	SetValues(o.health.text, health, maximum, HealthPercent(unit))

	local powerType, token = UnitPowerType(unit)
	local power, powerMax = UnitPower(unit, powerType), UnitPowerMax(unit, powerType)
	if ReadableNumber(powerMax) == 0 then
		o.power:Hide()
		return false
	end
	o.power:Show()
	SetLiveBar(o.power, power, powerMax)
	SetValues(o.power.text, power, powerMax)
	token = ReadableText(token)
	local colors = _G.PowerBarColor
	local color = type(colors) == "table" and (token and colors[token] or colors[ReadableNumber(powerType) or 0])
	if type(color) == "table" and color.r then
		Bars.PaintRoundFill(o.power.round, color.r, color.g, color.b)
	else
		Bars.PaintRoundFill(o.power.round, T.RGBA("accent"))
	end
	local label = token and ReadableText(_G[token])
	o.power.name:SetText(label or L.BES_POWER)
	return true
end

-- your threat on the live NPC, in its cell (the threat events redraw only this)
local function RefreshThreat(unit)
	local threat
	if unit and UnitDetailedThreatSituation then
		local ok, _, status, percent = pcall(UnitDetailedThreatSituation, "player", unit)
		percent, status = ok and ReadableNumber(percent), ok and ReadableNumber(status)
		if percent then
			local r, g, b
			if status and GetThreatStatusColor then r, g, b = GetThreatStatusColor(status) end
			SetCell(o.cells.threat, L.BES_THREAT_YOU:format(floor(percent + 0.5)), r, g, b)
			threat = true
		end
	end
	if not threat then SetCell(o.cells.threat, nil) end
end

local function RefreshSheet(unit, entry)
	local c = o.cells
	-- level, in the difficulty colour
	local level = unit and LiveLevel(unit)
	if level and level > 0 then
		local color = GetQuestDifficultyColor and GetQuestDifficultyColor(level)
		SetCell(c.level, tostring(level), color and color.r, color and color.g, color and color.b)
	elseif level then
		SetCell(c.level, "??", T.RGBA("danger"))
	else
		SetCell(c.level, ns.LevelText(entry))
	end
	local rank = unit and ReadableText(UnitClassification(unit)) or entry.c
	if ns.IsSpecial(rank) then SetCell(c.rank, ns.RankText(rank), T.RGBA("gold")) else SetCell(c.rank, ns.RankText(rank)) end
	SetCell(c.type, unit and ReadableText(UnitCreatureType(unit)) or entry.t)
	SetCell(c.family, unit and UnitCreatureFamily and ReadableText(UnitCreatureFamily(unit)) or entry.f)
	-- (by the class file: the first value of UnitClass is the NPC's own name on this client)
	local className
	if unit then
		local _, classFile = UnitClass(unit)
		className = ClassName(ReadableText(classFile))
	end
	SetCell(c.class, className or ClassName(entry.cl))
	local reaction = unit and ns.Reaction(unit) or entry.r
	local color = reaction and T.reaction[reaction]
	SetCell(c.reaction, ReactionText(reaction), color and color[1], color and color[2], color and color[3])

	local speed
	if unit and GetUnitSpeed then
		local ok, now, run = pcall(GetUnitSpeed, unit)
		speed = ok and (ReadableNumber(run) or ReadableNumber(now))
	end
	SetCell(c.speed, speed and speed > 0 and ("%d%%"):format(floor(speed / BASE_SPEED * 100 + 0.5)) or nil)

	RefreshThreat(unit)
end

local function RefreshAuras(unit)
	local count, magic, mine = 0, 0, 0
	local typeRGB = F.AuraLook and F.AuraLook.TypeRGB
	for _, filter in ipairs({"HELPFUL", "HARMFUL"}) do
		for index = 1, 40 do
			local ok, data = pcall(C_UnitAuras.GetAuraDataByIndex, unit, index, filter)
			if not ok or type(data) ~= "table" then break end
			local dispel = ReadableText(data.dispelName)
			if filter == "HELPFUL" and dispel == "Magic" then magic = magic + 1 end
			if filter == "HARMFUL" then
				local source = ReadableText(data.sourceUnit)
				if source == "player" or source == "pet" then mine = mine + 1 end
			end
			if count < AURAS_MAX then
				count = count + 1
				local button = o.auraButton(count)
				button.unit, button.index, button.filter = unit, index, filter
				SetIcon(button.icon, data.icon)
				if dispel and typeRGB then
					local r, g, b = typeRGB(dispel)
					button.rim:SetVertexColor(r, g, b, 1)
				else
					button.rim:SetVertexColor(T.RGBA("rimSoft"))
				end
				button:ClearAllPoints()
				button:SetPoint("LEFT", (count - 1) * (AURA + T.space.xs + 2), 0)
				button:Show()
			end
		end
	end
	HideAll(o.auraButtons, count + 1)
	o.hasAuras = count > 0 -- (the stack shows the icons' row: RefreshOverview)

	local lines = {}
	if count == 0 then
		lines[1] = L.BES_AURAS_NONE
	elseif magic > 0 then
		local removers, yours = Rules.MagicRemovers()
		lines[1] = L.BES_AURAS_MAGIC:format(magic, removers)
		if yours then lines[1] = T.Paint("accent", lines[1]) end
	else
		lines[1] = L.BES_AURAS_MAGIC_NONE
	end
	if mine > 0 then lines[#lines + 1] = L.BES_AURAS_MINE:format(mine) end
	o.auraNote:SetLabel(table.concat(lines, "\n"))
end

-- (a secret name still means a cast: it is only shown, never tested)
local function Casting(ok, name)
	return ok and (IsSecret(name) or name ~= nil)
end

local function ReadCast(unit)
	local ok, name, _, texture, start, finish, _, _, locked = pcall(UnitCastingInfo, unit)
	local channel = false
	if not Casting(ok, name) then
		ok, name, _, texture, start, finish, _, locked = pcall(UnitChannelInfo, unit)
		channel = true
	end
	if not Casting(ok, name) then return nil end
	return {name = name, texture = texture, start = ReadableNumber(start), finish = ReadableNumber(finish),
		channel = channel, locked = locked}
end

local function RefreshCast(unit)
	local cast = ReadCast(unit)
	o.castInfo = nil
	o.castDriver:Hide()
	o.hasCast = cast ~= nil -- (the stack shows the bar: RefreshOverview)
	if not cast then
		o.castNote:SetLabel(L.BES_CAST_NONE)
		return
	end
	SetIcon(o.castIcon, cast.texture)
	local locked = cast.locked
	if IsSecret(locked) then locked = nil end
	local token = cast.channel and T.castColor.channel or (locked and T.castColor.uninterruptable or T.castColor.standard)
	Bars.PaintRoundFill(o.castBar.round, T.RGBA(token))
	local name = ReadableText(cast.name) or "?"
	-- the game drives the bar from the cast's duration (StatusBar:SetTimerDuration, as the unit
	-- frames' cast bars): no Lua per frame, and it runs with secret times too
	local duration
	if cast.channel and UnitChannelDuration then
		duration = UnitChannelDuration(unit)
	elseif not cast.channel and UnitCastingDuration then
		duration = UnitCastingDuration(unit)
	end
	local bar = o.castBar.bar
	if duration ~= nil and bar.SetTimerDuration and Enum.StatusBarTimerDirection and Enum.StatusBarInterpolation then
		local direction = cast.channel and Enum.StatusBarTimerDirection.RemainingTime or Enum.StatusBarTimerDirection.ElapsedTime
		if pcall(bar.SetTimerDuration, bar, duration, Enum.StatusBarInterpolation.Immediate, direction) then
			local total = cast.start and cast.finish and cast.finish > cast.start and (cast.finish - cast.start) / 1000
			o.castBar.text:SetText(total and ("%s · %.1f s"):format(name, total) or name)
			duration = true
		end
	end
	if duration == true then
		o.castInfo = nil -- (driven by the game)
	elseif cast.start and cast.finish and cast.finish > cast.start then
		cast.name = name
		pcall(o.castBar.bar.SetMinMaxValues, o.castBar.bar, 0, cast.finish - cast.start)
		o.castInfo = cast
		o.castDriver:Show()
	else
		SetBar(o.castBar, 1, 1)
		o.castBar.text:SetText(name)
	end
	if locked == nil then
		o.castNote:SetLabel("")
	else
		o.castNote:SetLabel(locked and T.Paint("danger", L.BES_CAST_LOCKED) or T.Paint("success", L.BES_CAST_KICK))
	end
end

local function CombatText(entry)
	if not entry or (entry.seen or 0) == 0 then return L.BES_COMBAT_NONE end
	return L.BES_COMBAT_SEEN:format(entry.seen, When(entry.last))
end

-- The overview: everything read again; or, with parts (the live NPC's events: FlushLive), only
-- the live parts named (parts.auras, parts.cast: their size may change), the rest kept as it is,
-- and the pieces stacked again.
RefreshOverview = function(parts)
	if not frame or not frame:IsShown() or ns.db.tab ~= "overview" then return end
	local entry, unit = current.entry, current.unit
	local stack = UI.Stack(o.content, 0, 0, GAP)
	local all = {o.empty, o.hSheet, o.sheet, o.hAuras, o.auras, o.auraNote,
		o.hCast, o.cast, o.castNote, o.hCombat, o.combat, o.hSpots, o.spotsNote}
	for _, piece in ipairs(all) do piece:Hide() end
	for _, link in ipairs(o.spots) do link:Hide() end
	if not parts or parts.cast then o.castDriver:Hide() end
	-- the fixed health block, live only
	local live = current.id and entry and unit
	o.vitals:SetShown(live and true or false)
	if live then
		if not parts then o.hasPower = RefreshHealth(unit) end
		PlaceArea(o.hasPower and VITALS_H or (VITALS_H - BAR_H - T.space.xs))
	else
		PlaceArea(0)
	end
	if not (current.id and entry) then
		o.empty:Show()
		stack:Add(o.empty)
		o.content:SetHeight(stack:Height())
		return
	end

	local function Add(piece, gap)
		piece:Show()
		stack:Add(piece, gap)
	end
	Add(o.hSheet)
	Add(o.sheet)
	if not parts then RefreshSheet(unit, entry) end
	if unit then
		Add(o.hAuras, T.space.lg)
		if not parts or parts.auras then RefreshAuras(unit) end
		if o.hasAuras then Add(o.auras) end
		Add(o.auraNote, T.space.xs)
		Add(o.hCast, T.space.lg)
		if not parts or parts.cast then RefreshCast(unit) end
		if o.hasCast then Add(o.cast) end
		if o.castNote.fuiLabel:GetText() ~= "" then Add(o.castNote, T.space.xs) end
	end
	Add(o.hCombat, T.space.lg)
	o.combat:SetLabel(CombatText(entry))
	Add(o.combat)
	Add(o.hSpots, T.space.lg)
	local spots = type(entry.p) == "table" and entry.p or {}
	for i, link in ipairs(o.spots) do
		local spot = spots[i]
		if type(spot) == "table" and type(spot[1]) == "number" then
			link.spot, link.spotName = spot, entry.n
			link:SetText(ns.SpotText(spot) .. "  " .. T.Paint("textDisabled", When(spot[4])))
			Add(link, i == 1 and T.space.xs or 2)
		end
	end
	if type(spots[1]) ~= "table" then Add(o.spotsNote) end
	o.content:SetHeight(stack:Height() + GAP)
end


--[[ Bestiary ]]--

local b = {} -- the bestiary's pieces
local items = {}

local function TypesSeen()
	local seen, list = {}, {}
	for _, entry in pairs(ns.npcs or {}) do
		local name = entry.t
		if name and not seen[name] then
			seen[name] = true
			list[#list + 1] = name
		end
	end
	table.sort(list)
	return list
end

local function ShowFilter()
	b.type:SetValue(typeFilter and L.BES_TYPE_FILTER:format(typeFilter) or L.BES_TYPE_ALL, true)
end

local function TypeMenu(root)
	root:CreateRadio(L.BES_TYPE_ALL, function() return typeFilter == nil end, function()
		typeFilter = nil
		ShowFilter()
		FillList()
	end)
	for _, name in ipairs(TypesSeen()) do
		root:CreateRadio(name, function() return typeFilter == name end, function()
			typeFilter = name
			ShowFilter()
			FillList()
		end)
	end
	root:CreateDivider()
	root:CreateCheckbox(L.BES_TYPE_RARES, function() return raresOnly end, function()
		raresOnly = not raresOnly
		FillList()
	end)
end

local function BuildRow(row)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(T.size.icon, T.size.icon)
	row.icon:SetPoint("LEFT", T.space.xs + 2, 0)
	row.count = UI.Label(row, nil, "Number")
	row.count:SetPoint("RIGHT", -(T.space.xs + 2), 0)
	row.count:SetWidth(34)
	row.count:SetJustifyH("RIGHT")
	row.count:SetTextColor(T.RGBA("textMuted"))
	row.level = UI.Label(row, nil, "Number")
	row.level:SetPoint("RIGHT", row.count, "LEFT", -GAP, 0)
	row.level:SetWidth(52)
	row.level:SetJustifyH("RIGHT")
	row.level:SetTextColor(T.RGBA("textMuted"))
	row.kind = UI.Label(row, nil, "Small")
	row.kind:SetPoint("RIGHT", row.level, "LEFT", -GAP, 0)
	row.kind:SetWidth(92)
	row.kind:SetJustifyH("LEFT")
	row.kind:SetWordWrap(false)
	row.name = UI.Label(row, nil, "Body")
	row.name:SetPoint("LEFT", row.icon, "RIGHT", GAP, 0)
	row.name:SetPoint("RIGHT", row.kind, "LEFT", -GAP, 0)
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
end

local function UpdateRow(row, data)
	local entry = data.entry
	row.icon:SetTexture(ns.TypeIconFile(entry.t), nil, nil, "TRILINEAR")
	row.name:SetText(entry.n or "?")
	row.name:SetTextColor(T.RGBA(ns.IsSpecial(entry.c) and "gold" or "text"))
	local kind = entry.t or ""
	if entry.f then kind = kind .. " · " .. entry.f end
	row.kind:SetText(kind)
	row.level:SetText(ns.LevelText(entry))
	row.count:SetText((entry.seen or 0) .. "×")
	Skin.SetStyle(row, data.id == current.id and "selected" or "row")
end

FillList = function()
	if not frame or not frame:IsShown() or ns.db.tab ~= "bestiary" then return end
	wipe(items)
	local total = 0
	for id, entry in pairs(ns.npcs or {}) do
		total = total + 1
		local name = entry.n or ""
		local ok = (not typeFilter or entry.t == typeFilter) and (not raresOnly or ns.IsSpecial(entry.c))
		if ok and query ~= "" then
			ok = ns.Fold(name):find(query, 1, true) ~= nil or ns.Fold(entry.z):find(query, 1, true) ~= nil
		end
		if ok then items[#items + 1] = {id = id, entry = entry, sort = ns.Fold(name)} end
	end
	table.sort(items, function(x, y)
		if x.sort ~= y.sort then return x.sort < y.sort end
		return x.id < y.id
	end)
	b.list.fuiEmpty:SetText(total == 0 and L.BES_EMPTY or L.BES_EMPTY_SEARCH)
	b.list:SetData(items)
	b.count:SetText(L.BES_COUNT:format(#items, total))
	local known = current.id and ns.npcs and ns.npcs[current.id]
	b.forget:SetEnabled(known ~= nil)
	b.view:SetEnabled(current.id ~= nil)
end

-- An NPC of the bestiary shown: live when a unit shows one of its kind (the target), else saved.
local function ShowSaved(id)
	local entry = ns.npcs and ns.npcs[id]
	if not entry then return end
	for _, unit in ipairs({"target", "focus", "mouseover"}) do
		local unitID, guid = ns.UnitNpc(unit)
		if unitID == id then
			current.id, current.guid, current.unit, current.entry = id, guid, unit, entry
			ShowModel()
			Refresh()
			return
		end
	end
	current.id, current.guid, current.unit, current.entry = id, nil, nil, entry
	ShowModel()
	Refresh()
end

local function BuildBestiary(page)
	b.search = UI.SearchBox(page, {width = 220, placeholder = L.BES_SEARCH, onChange = function(text)
		query = ns.Fold(text or "")
		FillList()
	end})
	b.search:SetPoint("TOPLEFT", PAD, -PAD)
	b.type = UI.Dropdown(page, {width = 148, menu = function(root) TypeMenu(root) end})
	b.type:SetPoint("LEFT", b.search, "RIGHT", GAP, 0)
	ShowFilter()

	b.view = UI.Button(page, {text = L.BES_VIEW, style = "primary", onClick = function()
		if current.id then frame.Tabs:Select("overview") end
	end})
	b.view:SetPoint("BOTTOMRIGHT", -PAD, PAD)
	b.forget = UI.Button(page, {text = L.BES_FORGET, onClick = function()
		local id = current.id
		local entry = id and ns.npcs and ns.npcs[id]
		if not entry then return end
		UI.Confirm({text = L.BES_FORGET_Q:format(entry.n or "?"), accept = L.BES_FORGET, danger = true,
			onAccept = function()
				ns.Forget(id)
				if current.id == id then
					current.id, current.guid, current.unit, current.entry = nil, nil, nil, nil
					ShowModel()
				end
				Refresh()
			end})
	end})
	b.forget:SetPoint("RIGHT", b.view, "LEFT", -GAP, 0)
	b.count = UI.Label(page, nil, "Small")
	b.count:SetPoint("LEFT", page, "BOTTOMLEFT", PAD, PAD + T.size.control / 2)

	b.list = UI.List(page, {rowHeight = T.size.row, empty = L.BES_EMPTY, build = BuildRow, update = UpdateRow,
		onClick = function(_, data)
			T.Play("click")
			ShowSaved(data.id)
		end})
	b.list:SetPoint("TOPLEFT", b.search, "BOTTOMLEFT", 0, -GAP)
	b.list:SetPoint("BOTTOMRIGHT", -PAD, PAD + T.size.control + GAP)
end


--[[ The live NPC's events ]]--

-- Its unit events, for its token only (the game filters them by unit), on a frame of ours that
-- follows the token shown (FollowUnit, from Refresh) and drops them when the window closes
-- (Listen). Each marks its part of the overview, redrawn on the next frame: health and power
-- the bars (a fight sends many a second), threat its cell, auras and casts their part and the
-- stack (they change size); level, faction and rank all of it.
local LIVE_EVENTS = {
	UNIT_HEALTH = "health", UNIT_MAXHEALTH = "health", UNIT_POWER_UPDATE = "health", UNIT_MAXPOWER = "health",
	UNIT_DISPLAYPOWER = "health", UNIT_AURA = "auras", UNIT_THREAT_LIST_UPDATE = "threat",
	UNIT_SPELLCAST_START = "cast", UNIT_SPELLCAST_STOP = "cast", UNIT_SPELLCAST_FAILED = "cast",
	UNIT_SPELLCAST_INTERRUPTED = "cast", UNIT_SPELLCAST_DELAYED = "cast", UNIT_SPELLCAST_CHANNEL_START = "cast",
	UNIT_SPELLCAST_CHANNEL_UPDATE = "cast", UNIT_SPELLCAST_CHANNEL_STOP = "cast",
	UNIT_SPELLCAST_INTERRUPTIBLE = "cast", UNIT_SPELLCAST_NOT_INTERRUPTIBLE = "cast",
	UNIT_LEVEL = "all", UNIT_FACTION = "all", UNIT_CLASSIFICATION_CHANGED = "all",
}
local liveFrame = CreateFrame("Frame")
local liveUnit -- the token its events are registered for
local livePending = {} -- part -> true, until the next frame

-- the events registered for this token (nil: none)
FollowUnit = function(unit)
	if unit == liveUnit then return end
	liveFrame:UnregisterAllEvents()
	wipe(livePending)
	liveUnit = unit
	if not unit then return end
	for event in pairs(LIVE_EVENTS) do pcall(liveFrame.RegisterUnitEvent, liveFrame, event, unit) end
end

local function FlushLive()
	local unit = current.unit
	if unit and unit == liveUnit and frame and frame:IsShown() and ns.db.tab == "overview" then
		-- (power came or went: the health block changes size, all of it again)
		if livePending.all or (livePending.health and RefreshHealth(unit) ~= o.hasPower) then
			RefreshOverview()
		else
			if livePending.threat then RefreshThreat(unit) end
			if livePending.auras or livePending.cast then RefreshOverview(livePending) end
		end
	end
	wipe(livePending)
end

liveFrame:SetScript("OnEvent", F:Track("bestiary:live", function(_, event)
	if ns.db.tab ~= "overview" then return end
	livePending[LIVE_EVENTS[event] or "all"] = true
	F:NextFrame("Bestiary:live", FlushLive)
end))


--[[ The window ]]--

ShowTab = function(key)
	frame.Pages.overview:SetShown(key == "overview")
	frame.Pages.bestiary:SetShown(key == "bestiary")
	Refresh()
end

Refresh = function()
	if not frame or not frame:IsShown() then return end
	FollowUnit(current.unit) -- (the live NPC's events follow the token shown)
	RefreshHeader()
	local tab = ns.db.tab
	if tab == "overview" then
		RefreshOverview()
	else
		FillList()
	end
end

-- The NPC behind a unit token shown, live (false: not an NPC).
local function ShowUnit(unit)
	local id, guid = ns.UnitNpc(unit)
	if not id then return false end
	local _, entry = ns.Record(unit)
	current.id, current.guid, current.unit = id, guid, unit
	current.entry = entry or (ns.npcs and ns.npcs[id]) or {n = ReadableText(UnitName(unit)), seen = 0}
	ShowModel()
	Refresh()
	return true
end

-- The live token of the NPC shown looked for again (a nameplate came or went, the target changed).
Resolve = function()
	if not frame or not frame:IsShown() or not current.guid then return end
	local unit = ns.LiveUnit(current.guid)
	if unit == current.unit then return end
	local wasLive = current.unit ~= nil
	current.unit = unit
	if (unit ~= nil) ~= wasLive then ShowModel() end
	Refresh()
end

local function OnTokens()
	F:NextFrame("Bestiary:tokens", Resolve)
end

local TOKEN_EVENTS = {"NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "UPDATE_MOUSEOVER_UNIT", "PLAYER_FOCUS_CHANGED"}

-- (the live NPC's own events follow the token shown: FollowUnit, from Refresh)
local function Listen(on)
	for _, event in ipairs(TOKEN_EVENTS) do
		if on then ns:RegisterEvent(event, OnTokens) else ns:UnregisterEvent(event, OnTokens) end
	end
	if not on then FollowUnit(nil) end
end

local function BuildChip(parent)
	local chip = CreateFrame("Frame", nil, parent)
	chip:SetHeight(TAG_H + 2)
	local _, rim = Skin.Panel(chip, {fill = "control", rim = "edge"})
	chip.rim = rim
	chip.dot = Skin.Glyph(chip, "dot", 8, "OVERLAY")
	chip.dot:SetPoint("LEFT", T.space.sm, 0)
	chip.text = UI.Label(chip, nil, "Small")
	chip.text:SetPoint("LEFT", chip.dot, "RIGHT", T.space.xs, 0)
	chip:EnableMouse(true)
	chip:SetScript("OnEnter", function(self) UI.ShowTooltip(self, self.text:GetText(), self.tip, "ANCHOR_BOTTOM") end)
	chip:SetScript("OnLeave", UI.HideTooltip)
	chip:Hide()
	return chip
end

-- The pages as bookmarks on the window's right edge, as the other windows' (Kit.SideTabBox: the
-- selected one cyan and further out); our painted icons. Returns {Select(key, silent)}.
local SIDE_TABS = {
	{"overview", "BES_TAB_OVERVIEW", "Media\\Tabs\\bestiary_overview"},
	{"bestiary", "BES_TAB_BESTIARY", "Media\\Creatures\\bestiary"},
}

local function BuildSideTabs()
	local tabs = {buttons = {}}
	function tabs:Select(key, silent)
		self.selected = key
		for _, tab in ipairs(self.buttons) do Kit.PaintTabBox(tab.box, tab.key == key) end
		if not silent then
			ns.db.tab = key
			ShowTab(key)
		end
	end
	local above
	for _, spec in ipairs(SIDE_TABS) do
		local tab = CreateFrame("Button", nil, frame)
		tab:SetSize(Kit.SIDE_TAB_WIDTH, Kit.SIDE_TAB_HEIGHT)
		if above then
			tab:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -Kit.SIDE_TAB_GAP)
		else
			tab:SetPoint("TOPLEFT", frame, "TOPRIGHT", 0, Kit.SIDE_TAB_TOP)
		end
		tab.key = spec[1]
		tab.box = Kit.SideTabBox(tab, 0, true)
		tab.box.icon:SetTexture(F.media .. spec[3], nil, nil, "TRILINEAR")
		UI.AttachTooltip(tab, L[spec[2]], "ANCHOR_RIGHT")
		tab:SetScript("OnClick", function(self)
			if tabs.selected == self.key then return end
			T.Play("tab")
			tabs:Select(self.key)
		end)
		tabs.buttons[#tabs.buttons + 1] = tab
		above = tab
	end
	tabs:Select(ns.db.tab, true)
	return tabs
end

local function Build()
	if frame then return end
	frame = UI.Window({name = NAME, store = ns.db.positions, medallion = ns.icon, title = L.INSPECT_TITLE,
		width = WIDTH, height = HEIGHT, point = {"CENTER", -180, 40},
		onClose = function()
			Listen(false)
			if o.castDriver then o.castDriver:Hide() end
		end})

	frame.Tabs = BuildSideTabs()

	-- the title bar: "Follow the target" and the source chip at its right, the title up to them
	frame.Follow = UI.Check(frame.titleBar, {label = L.BES_FOLLOW, tooltip = {L.BES_FOLLOW, L.BES_FOLLOW_TIP},
		get = function() return ns.db.follow end,
		onChange = function(value)
			ns.db.follow = value
			if value and ns.UnitNpc("target") then ShowUnit("target") end
		end})
	frame.Follow:SetPoint("RIGHT", frame.fuiClose, "LEFT", -PAD, 0)
	frame.Chip = BuildChip(frame.titleBar)
	frame.Chip:SetPoint("RIGHT", frame.Follow, "LEFT", -PAD, 0)
	frame.fuiTitle:SetPoint("RIGHT", frame.Chip, "LEFT", -GAP, 0)

	local top = frame.contentTop
	local view = BuildModel(frame)
	view:SetPoint("TOPLEFT", PAD, top)
	view:SetPoint("BOTTOMLEFT", PAD, PAD)
	view:SetWidth(MODEL_W)

	local card = CreateFrame("Frame", nil, frame)
	card:SetPoint("TOPLEFT", view, "TOPRIGHT", PAD, 0)
	card:SetPoint("BOTTOMRIGHT", -PAD, PAD)
	Skin.Box(card, "card")
	frame.Pages = {}
	for _, key in ipairs({"overview", "bestiary"}) do
		local page = CreateFrame("Frame", nil, card)
		page:SetAllPoints()
		page:Hide()
		frame.Pages[key] = page
	end
	BuildOverview(frame.Pages.overview)
	BuildBestiary(frame.Pages.bestiary)

	frame:HookScript("OnShow", function()
		Listen(true)
		Resolve()
		ShowTab(ns.db.tab)
	end)
end


--[[ What other files call ]]--

-- Opens the window on a unit (an NPC), else on the target when it is one, else on the bestiary.
function ns:Open(unit)
	Build()
	local shown = false
	if unit and ns.UnitNpc(unit) then
		shown = ShowUnit(unit)
	elseif ns.UnitNpc("target") and (ns.db.follow or not current.id) then
		shown = ShowUnit("target")
	end
	local tab = ns.db.tab
	if shown and tab == "bestiary" and unit then tab = "overview" end
	if not current.id then tab = "bestiary" end
	ns.db.tab = tab
	frame.Tabs:Select(tab, true)
	if frame:IsShown() then
		ShowTab(tab)
	else
		frame:Show()
	end
end

function ns:Toggle()
	if frame and frame:IsShown() then
		frame:Hide()
	else
		ns:Open()
	end
end

-- The bestiary with a search typed in.
function ns:OpenSearch(text)
	Build()
	ns.db.tab = "bestiary"
	frame.Tabs:Select("bestiary", true)
	frame:Show()
	b.search:SetValue(text)
	query = ns.Fold(text or "")
	FillList()
end

function ns:ConfirmForgetAll()
	UI.Confirm({text = L.BES_FORGET_ALL_Q:format(ns.Count()), accept = L.BES_SET_FORGET, danger = true,
		onAccept = function()
			ns.ForgetAll()
			if frame and frame:IsShown() then
				current.entry = current.id and current.unit and {n = current.entry and current.entry.n, seen = 0} or nil
				if not current.unit then current.id = nil end
				ShowModel()
				Refresh()
			end
		end})
end

function ns:ResetWindow()
	if frame then
		frame:ResetPosition()
	elseif ns.db then
		ns.db.positions[NAME] = nil
	end
end

-- the target changed: followed while the window is open
ns:On("TargetChanged", function()
	if not frame or not frame:IsShown() then return end
	if ns.db.follow and ns.UnitNpc("target") then
		ShowUnit("target")
	else
		OnTokens()
	end
end)

-- the bestiary's list follows NPCs added or forgotten (at most once a second)
local listPending = false
local function ListChanged()
	if listPending or not frame or not frame:IsShown() or ns.db.tab ~= "bestiary" then return end
	listPending = true
	C_Timer.After(1, function()
		listPending = false
		FillList()
	end)
end
ns:On("NpcAdded", ListChanged)
ns:On("NpcRemoved", ListChanged)
