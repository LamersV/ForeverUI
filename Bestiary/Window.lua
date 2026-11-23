--[[
	ForeverUI - Bestiary: the Inspect window (docs/interfaces/inspecionar.html)

	680 x 500 (UI.Window with our medallion: the creature type's painted icon). The pages
	(Overview, Weaknesses, Bestiary) are bookmarks on the right edge, as the other windows' side
	tabs (Kit.SideTabBox); the source chip ("Live" / "From the bestiary") and "Follow the target"
	sit in the title bar. Below, the model on the left (236 wide, our model
	backdrop, zoom / rotate / reset buttons, the rank and reaction tags and where it was seen)
	and a card with the tab's page on the right.

	The NPC shown is "live" while a unit token shows it (target, focus, mouseover, a nameplate):
	the model is SetUnit's and health, auras and casts follow the unit's events, which are only
	registered while the window is open. Otherwise it comes from the bestiary: the model by its
	saved display id or SetCreature(npcID), the rest from the saved entry.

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
local SPELL_ROW = T.size.row
local SPELL_ICON = 20
local SPELL_NAME_W = 128
local SCHOOL_ROW = 18
local ABILITY_ROW = 24
local CHIP_H = 22
local TAG_H = 18
local CONTROL = 22 -- the model's buttons
local CONTROL_ALPHA = 0.5
local ZOOM_MIN, ZOOM_MAX, ZOOM_STEP = 0.5, 2.5, 0.15
local TURN = 0.4 -- radians per click of a rotate button
local DRAG_TURN = 0.015 -- radians per pixel dragged
local MODEL_TRIES, MODEL_RETRY = 3, 1.5 -- a model not in the client's cache asked again
local FEW_HITS = 5 -- below this a school's resistance is not judged
local PARTIAL = 10 -- % resisted from which a school "resists in part"
local BASE_SPEED = 7 -- yards per second of a normal run (100%)
local CROP = Skin.CROP

local frame -- the window
local current = {} -- the NPC shown: id, guid, unit (a live token, or nil), entry
local query, typeFilter, raresOnly = "", nil, false
local zoom, facing, dragX, modelLoaded, modelTries = 1, 0, 0, false, 0

-- forward declarations (the pieces call each other)
local Refresh, RefreshOverview, RefreshWeakness, FillList, ShowTab, Resolve


--[[ Small helpers ]]--

local function Num(value)
	value = floor(value + 0.5)
	return BreakUpLargeNumbers and BreakUpLargeNumbers(value) or tostring(value)
end

local function SpellName(id)
	local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)
	return ReadableText(name) or ("#" .. tostring(id))
end

local function SpellIcon(id)
	return C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id)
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

-- a row that lights up gold under the mouse and shows a spell's tooltip
local function SpellTipRow(row)
	Skin.Box(row, "row")
	row:SetScript("OnEnter", function(self)
		Skin.SetState(self, "hover")
		if self.spellID then
			GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
			if pcall(GameTooltip.SetSpellByID, GameTooltip, self.spellID) then GameTooltip:Show() end
		end
	end)
	row:SetScript("OnLeave", function(self)
		Skin.SetState(self, "normal")
		GameTooltip:Hide()
	end)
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
	-- (OnUpdate only while a cast with readable times runs)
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

	local threat
	if unit and UnitDetailedThreatSituation then
		local ok, _, status, percent = pcall(UnitDetailedThreatSituation, "player", unit)
		percent, status = ok and ReadableNumber(percent), ok and ReadableNumber(status)
		if percent then
			local r, g, b
			if status and GetThreatStatusColor then r, g, b = GetThreatStatusColor(status) end
			SetCell(c.threat, L.BES_THREAT_YOU:format(floor(percent + 0.5)), r, g, b)
			threat = true
		end
	end
	if not threat then SetCell(c.threat, nil) end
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
	o.auras:SetShown(count > 0)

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
	if not cast then
		o.cast:Hide()
		o.castNote:SetLabel(L.BES_CAST_NONE)
		return
	end
	o.cast:Show()
	SetIcon(o.castIcon, cast.texture)
	local locked = cast.locked
	if IsSecret(locked) then locked = nil end
	local token = cast.channel and T.castColor.channel or (locked and T.castColor.uninterruptable or T.castColor.standard)
	Bars.PaintRoundFill(o.castBar.round, T.RGBA(token))
	local name = ReadableText(cast.name) or "?"
	if cast.start and cast.finish and cast.finish > cast.start then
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
	if not entry or not (entry.big or (entry.k or 0) > 0 or (entry.seen or 0) > 0) then return L.BES_COMBAT_NONE end
	local lines = {L.BES_COMBAT_SEEN:format(entry.seen or 0, entry.k or 0, When(entry.last))}
	if entry.big then
		local source = (entry.bigS or 0) == 0 and L.BES_MELEE or SpellName(entry.bigS)
		local average = (entry.dn or 0) > 0 and entry.ds / entry.dn or entry.big
		lines[2] = L.BES_COMBAT_HIT:format(Num(entry.big), source, Num(average))
	end
	return table.concat(lines, "\n")
end

RefreshOverview = function()
	if not frame or not frame:IsShown() or ns.db.tab ~= "overview" then return end
	local entry, unit = current.entry, current.unit
	local stack = UI.Stack(o.content, 0, 0, GAP)
	local all = {o.empty, o.hSheet, o.sheet, o.hAuras, o.auras, o.auraNote,
		o.hCast, o.cast, o.castNote, o.hCombat, o.combat}
	for _, piece in ipairs(all) do piece:Hide() end
	o.castDriver:Hide()
	-- the fixed health block, live only
	local live = current.id and entry and unit
	o.vitals:SetShown(live and true or false)
	if live then
		PlaceArea(RefreshHealth(unit) and VITALS_H or (VITALS_H - BAR_H - T.space.xs))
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
	RefreshSheet(unit, entry)
	if unit then
		Add(o.hAuras, T.space.lg)
		RefreshAuras(unit)
		if o.auras:IsShown() then stack:Add(o.auras) end
		Add(o.auraNote, T.space.xs)
		Add(o.hCast, T.space.lg)
		RefreshCast(unit)
		if o.cast:IsShown() then stack:Add(o.cast) end
		if o.castNote.fuiLabel:GetText() ~= "" then Add(o.castNote, T.space.xs) end
	end
	Add(o.hCombat, T.space.lg)
	o.combat:SetLabel(CombatText(entry))
	Add(o.combat)
	o.content:SetHeight(stack:Height() + GAP)
end


--[[ Weaknesses ]]--

local w = {} -- the weaknesses' pieces

local function NewSpellRow()
	local row = CreateFrame("Button", nil, w.content)
	row:SetSize(PAGE_W, SPELL_ROW)
	SpellTipRow(row)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(SPELL_ICON, SPELL_ICON)
	row.icon:SetPoint("LEFT", T.space.xs + 2, 0)
	Crop(row.icon)
	row.name = UI.Label(row, nil, "Body")
	row.name:SetPoint("LEFT", row.icon, "RIGHT", GAP, 0)
	row.name:SetWidth(SPELL_NAME_W)
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
	row.state = UI.Label(row, nil, "Small")
	row.state:SetPoint("RIGHT", -(T.space.xs + 2), 0)
	row.mark = Skin.Glyph(row, "check", 11, "OVERLAY")
	row.mark:SetPoint("RIGHT", row.state, "LEFT", -T.space.xs, 0)
	row.why = UI.Label(row, nil, "Small")
	row.why:SetPoint("LEFT", row.name, "RIGHT", GAP, 0)
	row.why:SetPoint("RIGHT", row.mark, "LEFT", -GAP, 0)
	row.why:SetJustifyH("LEFT")
	row.why:SetWordWrap(false)
	return row
end

local function SetSpellRow(row, spell, why, good)
	row.spellID = spell.id
	pcall(row.icon.SetTexture, row.icon, spell.icon)
	row.name:SetText(spell.name)
	row.why:SetText(why or "")
	local token = good and "success" or "danger"
	row.state:SetText(good and L.BES_WORKS or (spell.notTaken and L.BES_NOT_TAKEN or L.BES_NO_WORK))
	row.state:SetTextColor(T.RGBA(token))
	row.mark:SetTexture(T.Texture(good and "check" or "close"))
	row.mark:SetVertexColor(T.RGBA(token))
end

local SCHOOL_COLUMNS = {dot = T.space.xs, name = 18, hits = 168, resisted = 236, state = 250}

local function NewSchoolRow(parent, y)
	local row = CreateFrame("Frame", nil, parent)
	row:SetSize(PAGE_W, SCHOOL_ROW)
	row:SetPoint("TOPLEFT", 0, -y)
	row.dot = Skin.Glyph(row, "dot", 8, "ARTWORK")
	row.dot:SetPoint("LEFT", SCHOOL_COLUMNS.dot, 0)
	row.name = UI.Label(row, nil, "Body")
	row.name:SetPoint("LEFT", SCHOOL_COLUMNS.name, 0)
	row.hits = UI.Label(row, nil, "Number")
	row.hits:SetPoint("RIGHT", row, "LEFT", SCHOOL_COLUMNS.hits, 0)
	row.resisted = UI.Label(row, nil, "Number")
	row.resisted:SetPoint("RIGHT", row, "LEFT", SCHOOL_COLUMNS.resisted, 0)
	row.state = UI.Label(row, nil, "Body")
	row.state:SetPoint("LEFT", SCHOOL_COLUMNS.state, 0)
	return row
end

local function NewChip(parent)
	local chip = CreateFrame("Frame", nil, parent)
	chip:SetHeight(CHIP_H)
	local _, rim = Skin.Panel(chip, {fill = "control", rim = "edge"})
	chip.rim = rim
	chip.mark = Skin.Glyph(chip, "check", 10, "OVERLAY")
	chip.mark:SetPoint("LEFT", GAP, 0)
	chip.text = UI.Label(chip, nil, "SmallText")
	chip.count = UI.Label(chip, nil, "Number")
	chip:EnableMouse(true)
	chip:SetScript("OnEnter", function(self) UI.ShowTooltip(self, self.title, self.tip, "ANCHOR_TOP") end)
	chip:SetScript("OnLeave", UI.HideTooltip)
	return chip
end

local function NewAbilityRow()
	local row = CreateFrame("Button", nil, w.content)
	row:SetSize(PAGE_W, ABILITY_ROW)
	SpellTipRow(row)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(18, 18)
	row.icon:SetPoint("LEFT", T.space.xs + 2, 0)
	Crop(row.icon)
	row.hit = UI.Label(row, nil, "Number")
	row.hit:SetPoint("RIGHT", -(T.space.xs + 2), 0)
	row.hit:SetWidth(80)
	row.hit:SetJustifyH("RIGHT")
	row.count = UI.Label(row, nil, "Number")
	row.count:SetPoint("RIGHT", row.hit, "LEFT", -GAP, 0)
	row.count:SetWidth(44)
	row.count:SetJustifyH("RIGHT")
	row.count:SetTextColor(T.RGBA("textMuted"))
	row.name = UI.Label(row, nil, "Body")
	row.name:SetPoint("LEFT", row.icon, "RIGHT", GAP, 0)
	row.name:SetPoint("RIGHT", row.count, "LEFT", -GAP, 0)
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
	return row
end

local function BuildWeakness(page)
	local area, content = UI.ScrollArea(page)
	area:SetPoint("TOPLEFT", PAD, -PAD)
	area:SetPoint("BOTTOMRIGHT", -(PAD + T.size.scrollBar + SCROLL_GAP), PAD)
	w.content = content

	w.empty = UI.Note(content, L.BES_NO_NPC, PAGE_W)
	w.hBook = UI.Header(content, L.BES_SEC_SPELLBOOK, PAGE_W)
	w.spellRow, w.spellRows = Pool(NewSpellRow)
	w.bookNote = UI.Note(content, nil, PAGE_W)

	w.hSchools = UI.Header(content, L.BES_SEC_SCHOOLS .. "  " .. T.Paint("textMuted", L.BES_LEARNED), PAGE_W)
	w.schools = CreateFrame("Frame", nil, content)
	w.schools:SetSize(PAGE_W, SCHOOL_ROW * (#Rules.schools + 1))
	local head = NewSchoolRow(w.schools, 0)
	head.dot:Hide()
	head.name:SetPoint("LEFT", SCHOOL_COLUMNS.dot, 0)
	for _, label in ipairs({head.name, head.hits, head.resisted, head.state}) do
		label:SetFontObject(T.font.Small)
	end
	head.name:SetText(L.BES_COL_SCHOOL)
	head.hits:SetText(L.BES_COL_HITS)
	head.resisted:SetText(L.BES_COL_RESISTED)
	head.state:SetText(L.BES_COL_STATE)
	local line = Skin.Line(head, "line")
	line:SetPoint("BOTTOMLEFT")
	line:SetPoint("BOTTOMRIGHT")
	w.schoolRows = {}
	for i, bitValue in ipairs(Rules.schools) do
		local row = NewSchoolRow(w.schools, i * SCHOOL_ROW)
		local color = T.school[bitValue]
		row.dot:SetVertexColor(color[1], color[2], color[3], 1)
		row.name:SetText(L["BES_SCHOOL_" .. bitValue])
		w.schoolRows[bitValue] = row
	end

	w.hControl = UI.Header(content, L.BES_SEC_CONTROL .. "  " .. T.Paint("textMuted", L.BES_LEARNED), PAGE_W)
	w.control = CreateFrame("Frame", nil, content)
	w.control:SetWidth(PAGE_W)
	w.chips = {}
	for _, category in ipairs(Rules.controlOrder) do
		local chip = NewChip(w.control)
		chip.text:SetText(L["BES_CC_" .. category])
		chip.title = L["BES_CC_" .. category]
		w.chips[category] = chip
	end

	w.hAbilities = UI.Header(content, L.BES_SEC_ABILITIES, PAGE_W)
	w.abilityRow, w.abilityRows = Pool(NewAbilityRow)
	w.abilityNote = UI.Note(content, L.BES_AB_NONE, PAGE_W)
end

-- the state of a school: text, colour token, resisted text
local function SchoolState(bitValue, s)
	if not s or (s.h == 0 and s.im == 0) then return L.BES_ST_UNTESTED, "textDisabled", "—" end
	if s.h == 0 then return L.BES_ST_IMMUNE, "danger", "—" end
	local percent = s.tot > 0 and s.rs / s.tot * 100 or (s.fr > 0 and 100 or 0)
	local resisted = bitValue == 1 and "—" or ("%d%%"):format(floor(percent + 0.5))
	if s.h < FEW_HITS then return L.BES_ST_FEW, "textMuted", resisted end
	if bitValue == 1 then return L.BES_ST_NORMAL, "text", resisted end
	if percent >= PARTIAL or s.fr / s.h >= PARTIAL / 100 then return L.BES_ST_PARTIAL, "warning", resisted end
	if percent < 1 then return L.BES_ST_NO_RESIST, "success", resisted end
	return L.BES_ST_NORMAL, "text", resisted
end

-- the spellbook rows: the typed rules, then the pure control spells with something learned
local function BookRows(entry)
	local typeKey = ns.TypeKey(entry.t)
	local rows, listed = {}, {}
	if typeKey then
		for _, spell in ipairs(Rules.Typed(typeKey)) do
			listed[spell.id] = true
			rows[#rows + 1] = {spell, L.BES_ONLY_ON:format(spell.types), spell.works}
		end
	end
	for _, category in ipairs(Rules.controlOrder) do
		local c = entry.cc and entry.cc[category]
		if c and (c.ok > 0 or c.no > 0) then
			for _, spell in ipairs(Rules.KnownControl(category)) do
				if not listed[spell.id] then
					listed[spell.id] = true
					if c.ok == 0 then
						spell.notTaken = true
						rows[#rows + 1] = {spell, L.BES_IMMUNE_SEEN:format(L["BES_CC_" .. category]:lower(), c.no), false}
					else
						rows[#rows + 1] = {spell, L.BES_TOOK:format(c.ok, c.ok + c.no), true}
					end
				end
			end
		end
	end
	return rows, typeKey
end

local function LayoutChips(entry)
	local x, y = 0, 0
	for _, category in ipairs(Rules.controlOrder) do
		local chip = w.chips[category]
		local c = entry.cc and entry.cc[category]
		local ok, no = c and c.ok or 0, c and c.no or 0
		local token, glyph = "textDisabled", nil
		if ok > 0 and no == 0 then
			token, glyph = "success", "check"
		elseif no > 0 and ok == 0 then
			token, glyph = "danger", "close"
		elseif ok > 0 then
			token, glyph = "warning", "check"
		end
		chip.text:SetTextColor(T.RGBA(token))
		chip.rim:SetVertexColor(T.RGBA(token == "textDisabled" and "edge" or token, token == "textDisabled" and nil or 0.45))
		chip.mark:SetShown(glyph ~= nil)
		if glyph then
			chip.mark:SetTexture(T.Texture(glyph))
			chip.mark:SetVertexColor(T.RGBA(token))
		end
		chip.text:ClearAllPoints()
		chip.text:SetPoint("LEFT", glyph and (GAP + 10 + T.space.xs) or GAP, 0)
		chip.count:SetText(ok + no > 0 and ("%d/%d"):format(ok, ok + no) or "")
		chip.count:SetTextColor(T.RGBA("textMuted"))
		chip.count:ClearAllPoints()
		chip.count:SetPoint("LEFT", chip.text, "RIGHT", T.space.xs, 0)
		chip.tip = ok + no > 0 and L.BES_CC_TIP:format(ok, no) or L.BES_CC_UNTESTED
		local width = (glyph and (GAP + 10 + T.space.xs) or GAP) + ceil(chip.text:GetUnboundedStringWidth())
			+ (ok + no > 0 and (T.space.xs + ceil(chip.count:GetUnboundedStringWidth())) or 0) + GAP
		chip:SetWidth(width)
		if x > 0 and x + width > PAGE_W then
			x, y = 0, y + CHIP_H + T.space.xs + 2
		end
		chip:ClearAllPoints()
		chip:SetPoint("TOPLEFT", x, -y)
		x = x + width + T.space.xs + 2
	end
	w.control:SetHeight(y + CHIP_H)
end

RefreshWeakness = function()
	if not frame or not frame:IsShown() or ns.db.tab ~= "weakness" then return end
	local entry = current.entry
	local stack = UI.Stack(w.content, 0, 0, GAP)
	for _, piece in ipairs({w.empty, w.hBook, w.bookNote, w.hSchools, w.schools, w.hControl, w.control,
		w.hAbilities, w.abilityNote}) do
		piece:Hide()
	end
	HideAll(w.spellRows)
	HideAll(w.abilityRows)
	if not (current.id and entry) then
		w.empty:Show()
		stack:Add(w.empty)
		w.content:SetHeight(stack:Height())
		return
	end
	local function Add(piece, gap)
		piece:Show()
		stack:Add(piece, gap)
	end

	-- from the spellbook
	local _, class = UnitClass("player")
	local typeName = entry.t
	w.hBook:SetLabel(L.BES_SEC_SPELLBOOK .. "  " .. T.Paint("textMuted",
		L.BES_SPELLBOOK_NOTE:format(ClassName(class) or "?", typeName or "?")))
	Add(w.hBook)
	local rows, typeKey = BookRows(entry)
	for i, spec in ipairs(rows) do
		local row = w.spellRow(i)
		SetSpellRow(row, spec[1], spec[2], spec[3])
		Add(row, i == 1 and GAP or 0)
	end
	if #rows == 0 then
		w.bookNote:SetLabel(typeKey and L.BES_SPELLBOOK_NONE or L.BES_TYPE_UNKNOWN)
		Add(w.bookNote)
	end

	-- schools
	Add(w.hSchools, T.space.lg)
	for _, bitValue in ipairs(Rules.schools) do
		local row = w.schoolRows[bitValue]
		local s = entry.sch and entry.sch[bitValue]
		local state, token, resisted = SchoolState(bitValue, s)
		local hits = s and s.h or 0
		row.hits:SetText(hits > 0 and Num(hits) or "0")
		row.hits:SetTextColor(T.RGBA(hits > 0 and "text" or "textDisabled"))
		row.resisted:SetText(resisted)
		row.resisted:SetTextColor(T.RGBA(resisted == "—" and "textDisabled" or "text"))
		row.state:SetText(state)
		row.state:SetTextColor(T.RGBA(token))
	end
	Add(w.schools)

	-- control
	Add(w.hControl, T.space.lg)
	LayoutChips(entry)
	Add(w.control)

	-- abilities: melee first, then the spells by casts
	Add(w.hAbilities, T.space.lg)
	local list = {}
	if (entry.mn or 0) > 0 then list[1] = {id = 6603, name = L.BES_MELEE, n = entry.mn, m = entry.mh, melee = true} end
	for id, s in pairs(entry.sp or {}) do
		list[#list + 1] = {id = id, name = SpellName(id), n = s.n, m = s.m}
	end
	table.sort(list, function(a, b)
		if a.melee ~= b.melee then return a.melee == true end
		if a.n ~= b.n then return a.n > b.n end
		return (a.m or 0) > (b.m or 0)
	end)
	for i, item in ipairs(list) do
		local row = w.abilityRow(i)
		row.spellID = not item.melee and item.id or nil
		pcall(row.icon.SetTexture, row.icon, SpellIcon(item.id))
		row.name:SetText(item.name)
		row.count:SetText(item.n > 0 and (item.n .. "×") or "")
		if (item.m or 0) > 0 then
			row.hit:SetText(L.BES_AB_UPTO:format(Num(item.m)))
		else
			row.hit:SetText("")
		end
		Add(row, i == 1 and GAP or 0)
	end
	if #list == 0 then Add(w.abilityNote) end
	w.content:SetHeight(stack:Height() + GAP)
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


--[[ The window ]]--

ShowTab = function(key)
	frame.Pages.overview:SetShown(key == "overview")
	frame.Pages.weakness:SetShown(key == "weakness")
	frame.Pages.bestiary:SetShown(key == "bestiary")
	Refresh()
end

Refresh = function()
	if not frame or not frame:IsShown() then return end
	RefreshHeader()
	local tab = ns.db.tab
	if tab == "overview" then
		RefreshOverview()
	elseif tab == "weakness" then
		RefreshWeakness()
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

-- unit events of the NPC shown: its overview redrawn on the next frame
local function OnUnitEvent(_, unit)
	if unit == current.unit and current.unit and ns.db.tab == "overview" then
		F:NextFrame("Bestiary:live", RefreshOverview)
	end
end

local function OnTokens()
	F:NextFrame("Bestiary:tokens", Resolve)
end

local UNIT_EVENTS = {
	"UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_UPDATE", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER", "UNIT_AURA",
	"UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED",
	"UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_UPDATE",
	"UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_INTERRUPTIBLE", "UNIT_SPELLCAST_NOT_INTERRUPTIBLE",
	"UNIT_THREAT_LIST_UPDATE", "UNIT_LEVEL", "UNIT_FACTION", "UNIT_CLASSIFICATION_CHANGED",
}
local TOKEN_EVENTS = {"NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "UPDATE_MOUSEOVER_UNIT", "PLAYER_FOCUS_CHANGED"}

local function Listen(on)
	for _, event in ipairs(UNIT_EVENTS) do
		if on then ns:RegisterEvent(event, OnUnitEvent) else ns:UnregisterEvent(event, OnUnitEvent) end
	end
	for _, event in ipairs(TOKEN_EVENTS) do
		if on then ns:RegisterEvent(event, OnTokens) else ns:UnregisterEvent(event, OnTokens) end
	end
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
	{"weakness", "BES_TAB_WEAKNESS", "Media\\Tabs\\bestiary_weakness"},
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
	for _, key in ipairs({"overview", "weakness", "bestiary"}) do
		local page = CreateFrame("Frame", nil, card)
		page:SetAllPoints()
		page:Hide()
		frame.Pages[key] = page
	end
	BuildOverview(frame.Pages.overview)
	BuildWeakness(frame.Pages.weakness)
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

-- learned something about the NPC shown: its page redrawn, at most twice a second
local learnedPending = false
ns:On("Learned", function(id)
	if learnedPending or id ~= current.id or not frame or not frame:IsShown() or ns.db.tab == "bestiary" then return end
	learnedPending = true
	C_Timer.After(0.5, function()
		learnedPending = false
		if ns.db.tab == "weakness" then RefreshWeakness() elseif ns.db.tab == "overview" then RefreshOverview() end
	end)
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
