--[[
	ForeverUI - Meter: the panel on the HUD (Core.lua explains the data and its secrets).

	A frame of ours (not UI.Window: no close button, no Escape, no sound; a HUD piece as the
	dungeon tracker): our window body (dark gradient, thin gold rim, shadow; its opacity the
	option "alpha"), the header (the mode with a chevron: click or right-click for the menu;
	the fight's time in the numbers' font; the session in cyan, its menu with the past fights
	and Clear; our cog to the options) and the rows. A row: our class icon in a small box, the
	bar as every bar of ours (Bars.Track + Bars.RoundFill on a StatusBar) in the class colour,
	"1. Name" on the left and "amount (per second)" on the right in Arial Narrow, a cyan rim on
	the player's row (cyan = state), a gold rim under the mouse. The rows are a fixed pool, as
	many as the height holds, scrolled by the wheel (no scroll frame: a secret value in a bar
	must never reach a scroll range); the player's row, when scrolled out, takes the last place
	(as the game's window does).

	Secrets: nothing read from a source is compared or computed here (Core.lua). Each call that
	takes one is a pcall: a client that refuses it leaves the row empty, never an error loop.

	Moved by the header and sized by the corner's grip (shown under the mouse; neither when
	locked), and in Edit Mode (Layout/EditMode.lua) by its box; place and size in
	ForeverUIDB.meter.positions (F.SavePoint with the size).

	Redrawn on the session events at most every REFRESH seconds while shown (Core.lua filters
	them), at once on a change of mode or session, and after the fight (the numbers readable
	again). The fight's time: a one-second ticker only in combat while shown.
--]]

local _, F = ...
local ns = F.Meter
local L = ns.L
local T = F.Theme
local Skin = T.Skin
local Bars = T.Bars
local UI = F.UI

local type, pcall, ipairs = type, pcall, ipairs
local ReadableNumber, ReadableText, Readable, IsSecret = F.ReadableNumber, F.ReadableText, F.Readable, F.IsSecret
local ReadableTable = ns.ReadableTable

local Window = {}
ns.Window = Window

local KEY = "ForeverUIMeter"
local WIDTH, HEIGHT = 280, 196 -- its size until resized
local MIN_W, MIN_H, MAX_W, MAX_H = 200, 72, 640, 800
local DEFAULT_POINT = {"BOTTOMRIGHT", -24, 260}
local HEADER_H = T.size.tab
local PAD = T.space.sm
local ROW_GAP = T.size.stroke
local VALUE_W = T.size.buttonMin + T.space.lg -- the amounts' column ("123.4K (5.6K)" in Arial Narrow)
local REFRESH = 0.3 -- seconds between redraws in a fight
local AFTER_FIGHT = 0.5 -- the redraw after the fight (the numbers readable again)
local LINGER = 10 -- "in combat": still shown this long after the fight
local TIP_SPELLS = 8
local TIP_ICON = T.size.glyph
local BAR_TEXTURE = "Interface\\Buttons\\WHITE8x8"
local RANK = "%d. %s"
local VALUE = "%s " .. T.Hex("textMuted") .. "(%s)|r"
local PERCENT = "%.1f%%"
local WHO = "%s (%s)"
local ENEMY = Enum and Enum.DamageMeterSourceDisplayType and Enum.DamageMeterSourceDisplayType.Enemy or 2

local Abbreviate = AbbreviateLargeNumbers or AbbreviateNumbers

local panel, header, modeButton, modeText, sessionLink, timer, message, grip
local rows = {}
local laidOut = 0 -- rows placed for the height
local offset = 0 -- the scroll
local cache = {state = "empty", count = 0} -- the last read: state, sources, count, max, total, localIndex, session
local pending = false
local ticker
local lingering = false
local sizing = false
local sessionName -- the past fight's name, as its menu gave it


--[[ Small helpers (a value that may be secret: only asked whether it is there) ]]--

local function Given(value)
	return IsSecret(value) or value ~= nil
end

local function Try(func, ...)
	return (pcall(func, ...))
end

-- an amount as the game abbreviates it ("12.3K"); a secret one gives a secret text, for SetText
local function Abbrev(value)
	if not Given(value) then return "" end
	if Abbreviate then
		local ok, text = pcall(Abbreviate, value)
		if ok then return text end
		return ""
	end
	if IsSecret(value) or type(value) ~= "number" then return "" end
	return tostring(math.floor(value + 0.5))
end

local function ClassColour(class, source)
	local colour = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
	if colour then return colour.r, colour.g, colour.b end
	-- a creature: red for an enemy, yellow for the others
	local reaction = (source and ReadableNumber(source.sourceDisplayType) == ENEMY) and T.reaction.hostile
		or T.reaction.neutral
	return reaction[1], reaction[2], reaction[3]
end


--[[ Body and place ]]--

local function PaintBody()
	if not panel then return end
	local alpha = tonumber(ns.db.alpha) or ns.defaults.alpha
	local top, bottom = T.color.windowTop, T.color.window
	panel.fuiFill:SetGradient("VERTICAL", CreateColor(bottom[1], bottom[2], bottom[3], bottom[4] * alpha),
		CreateColor(top[1], top[2], top[3], top[4] * alpha))
	local r, g, b, a = T.RGBA("rim")
	panel.fuiRim:SetVertexColor(r, g, b, a * (0.3 + 0.7 * alpha))
	panel.fuiShadow:SetVertexColor(T.RGBA("shadow", 0.9 * alpha))
end

local function Save()
	if panel then F.SavePoint(ns.db.positions, KEY, panel, true) end
end

local function Place()
	panel:ClearAllPoints()
	panel:SetSize(WIDTH, HEIGHT)
	if not F.ApplyPoint(ns.db.positions, KEY, panel, true) then
		panel:SetPoint(DEFAULT_POINT[1], UIParent, DEFAULT_POINT[1], DEFAULT_POINT[2], DEFAULT_POINT[3])
	end
	-- (a size saved out of today's bounds)
	local width, height = panel:GetSize()
	panel:SetSize(math.min(math.max(width, MIN_W), MAX_W), math.min(math.max(height, MIN_H), MAX_H))
end

function Window.ResetPosition()
	ns.db.positions[KEY] = nil
	if panel then Place() end
end


--[[ The grip: under the mouse only ]]--

local function CheckGrip()
	if not panel then return end
	grip:SetShown(sizing or (not ns.db.locked and panel:IsShown() and panel:IsMouseOver()))
end

local function SoonCheckGrip()
	ns:Defer("grip", CheckGrip, 0.15)
end

local function Hovered(frame)
	frame:HookScript("OnEnter", SoonCheckGrip)
	frame:HookScript("OnLeave", SoonCheckGrip)
end


--[[ Menus (the game's context menu, dressed by Blizzard/Menus.lua) ]]--

local function ModeMenu(owner)
	if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
	MenuUtil.CreateContextMenu(owner, function(_, root)
		for _, category in ipairs(ns.CATEGORIES) do
			root:CreateTitle(category[1])
			for _, kind in ipairs(category[2]) do
				root:CreateRadio(ns.modeNames[kind], function() return ns.db.mode == kind end,
					function() ns.SetMode(kind) end)
			end
		end
	end)
end

local function SessionMenu(owner)
	if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
	local past = ns.PastSessions()
	MenuUtil.CreateContextMenu(owner, function(_, root)
		root:CreateTitle(L.MTR_SESSIONS)
		for _, session in ipairs(past) do
			local label = session.seconds and ("%s [%s]"):format(session.name, ns.Clock(session.seconds)) or session.name
			root:CreateRadio(label, function() return ns.sessionID == session.id end, function()
				sessionName = session.name
				ns.SetSession(session.id)
			end)
		end
		if #past > 0 then root:CreateDivider() end
		root:CreateRadio(L.MTR_S_CURRENT_LONG, function() return not ns.sessionID and ns.db.session ~= "overall" end,
			function() ns.SetSession("current") end)
		root:CreateRadio(L.MTR_S_OVERALL_LONG, function() return not ns.sessionID and ns.db.session == "overall" end,
			function() ns.SetSession("overall") end)
		root:CreateDivider()
		root:CreateButton(L.MTR_RESET, function() ns.AskReset() end)
	end)
end


--[[ Tooltip ]]--

local function AddSpells(source)
	local detail = ns.ReadSource(source.sourceGUID, source.sourceCreatureID)
	local spells = detail and ReadableTable(detail.combatSpells)
	if not (spells and #spells > 0) then return end
	local sum = ReadableNumber(detail.totalAmount)
	local tr, tg, tb = T.RGBA("text")
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine(L.MTR_TIP_SPELLS, T.RGBA("title"))
	local shown = 0
	for i = 1, #spells do
		if shown >= TIP_SPELLS then break end
		local spell = ReadableTable(spells[i])
		local id = spell and ReadableNumber(spell.spellID)
		local amount = spell and ReadableNumber(spell.totalAmount)
		if id and amount then
			shown = shown + 1
			local label = C_Spell and C_Spell.GetSpellName and ReadableText(C_Spell.GetSpellName(id)) or ("#" .. id)
			local who = ReadableText(spell.creatureName)
			if not who then
				local details = ReadableTable(spell.combatSpellDetails)
				who = details and ReadableText(details.unitName)
			end
			if who then label = WHO:format(label, who) end
			local icon = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(id)
			if icon and not IsSecret(icon) then
				label = ("|T%s:%d:%d:0:0:64:64:5:59:5:59|t %s"):format(icon, TIP_ICON, TIP_ICON, label)
			end
			local right = Abbrev(amount)
			if sum and sum > 0 then right = right .. "  " .. PERCENT:format(amount / sum * 100) end
			GameTooltip:AddDoubleLine(label, right, tr, tg, tb, tr, tg, tb)
		end
	end
	if #spells > shown and shown > 0 then
		GameTooltip:AddLine(L.MTR_TIP_MORE:format(#spells - shown), T.RGBA("textMuted"))
	end
end

-- Only what can be read: in a fight, the name if the game lets us and a line saying the rest waits.
local function ShowTip(row)
	local source = row.source
	if not source then return end
	local mode = ns.db.mode
	GameTooltip:SetOwner(row, "ANCHOR_LEFT")
	local name = ReadableText(source.name) or L.MTR_UNKNOWN
	local colour = row.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[row.class]
	if colour then
		GameTooltip:SetText(name, colour.r, colour.g, colour.b)
	else
		GameTooltip:SetText(name, T.RGBA("title"))
	end
	local tr, tg, tb = T.RGBA("text")
	local mr, mg, mb = T.RGBA("textMuted")
	if row.deathID then
		local seconds = ReadableNumber(source.deathTimeSeconds)
		if seconds and seconds >= 0 then GameTooltip:AddLine(L.MTR_TIP_DEATH:format(ns.Clock(seconds)), tr, tg, tb) end
		if type(_G.OpenDeathRecapUI) == "function" then GameTooltip:AddLine(L.MTR_TIP_DEATH_CLICK, T.RGBA("accent")) end
		GameTooltip:Show()
		return
	end
	local total = ReadableNumber(source.totalAmount)
	if not total then
		GameTooltip:AddLine(L.MTR_TIP_COMBAT, mr, mg, mb, true)
	else
		GameTooltip:AddDoubleLine(L.MTR_TIP_TOTAL, Abbrev(total), mr, mg, mb, tr, tg, tb)
		local perSecond = ReadableNumber(source.amountPerSecond)
		if perSecond and not ns.noPerSecond[mode] then
			GameTooltip:AddDoubleLine(L.MTR_TIP_PER_SECOND, Abbrev(perSecond), mr, mg, mb, tr, tg, tb)
		end
		local sessionTotal = ReadableNumber(cache.total)
		if sessionTotal and sessionTotal > 0 then
			GameTooltip:AddDoubleLine(L.MTR_TIP_SHARE, PERCENT:format(total / sessionTotal * 100), mr, mg, mb, tr, tg, tb)
		end
		F.Call(AddSpells, source)
	end
	GameTooltip:AddLine(L.MTR_TIP_HINT, mr, mg, mb, true)
	GameTooltip:Show()
end


--[[ Rows ]]--

local function Scroll(delta)
	offset = offset - (delta > 0 and 1 or -1)
	Window.Render()
end

local function NewRow()
	local row = CreateFrame("Button", nil, panel)
	row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	row:EnableMouseWheel(true)

	local icon = row:CreateTexture(nil, "ARTWORK")
	icon:SetPoint("TOPLEFT", row, "TOPLEFT", 1, -1)
	row.icon = icon
	row.iconFill, row.iconRim = Skin.Panel(row, {region = icon, outset = 1, fill = "control", rim = "rimSoft"})

	local bar = CreateFrame("StatusBar", nil, row)
	bar:SetStatusBarTexture(BAR_TEXTURE)
	bar:SetMinMaxValues(0, 1)
	bar:SetValue(0)
	bar:EnableMouse(false)
	row.bar = bar
	Bars.Track(row, bar, 1, 1, "OVERLAY", 2)
	row.round = Bars.RoundFill(bar, "ARTWORK", 1)
	Bars.RoundFillOn(row.round, bar:GetStatusBarTexture())
	-- the player's row (cyan: the state) and the row under the mouse (gold), over the fill
	row.mark = Skin.Around(Skin.Sliced(bar, "rim", "OVERLAY", 1, "accent"), bar, 1)
	row.mark:Hide()
	row.hover = Skin.Around(Skin.Sliced(bar, "rim", "OVERLAY", 2, "rimStrong"), bar, 1)
	row.hover:Hide()

	local name = UI.Label(bar, nil, "SmallText", "OVERLAY")
	name:SetDrawLayer("OVERLAY", 7)
	name:SetPoint("LEFT", bar, "LEFT", T.space.xs, 0)
	name:SetPoint("RIGHT", bar, "RIGHT", -(VALUE_W + T.space.xs), 0)
	name:SetJustifyH("LEFT")
	row.name = name
	local value = UI.Label(bar, nil, "Number", "OVERLAY")
	value:SetDrawLayer("OVERLAY", 7)
	value:SetPoint("RIGHT", bar, "RIGHT", -T.space.xs, 0)
	value:SetWidth(VALUE_W)
	value:SetJustifyH("RIGHT")
	row.value = value

	row:SetScript("OnEnter", function(self)
		self.hover:Show()
		F.Call(ShowTip, self)
	end)
	row:SetScript("OnLeave", function(self)
		self.hover:Hide()
		if GameTooltip:IsOwned(self) then GameTooltip:Hide() end
	end)
	row:SetScript("OnClick", function(self, button)
		if button == "RightButton" then
			ModeMenu(self)
		elseif self.deathID and type(_G.OpenDeathRecapUI) == "function" then
			pcall(_G.OpenDeathRecapUI, self.deathID)
		end
	end)
	row:SetScript("OnMouseWheel", function(_, delta) Scroll(delta) end)
	Hovered(row)
	row.withIcon = nil
	return row
end

-- the bar after the icon, or from the row's left without one
local function SetIcon(row, file)
	local withIcon = file ~= nil
	if withIcon then row.icon:SetTexture(file) end
	row.icon:SetShown(withIcon)
	row.iconFill:SetShown(withIcon)
	row.iconRim:SetShown(withIcon)
	if row.withIcon == withIcon then return end
	row.withIcon = withIcon
	local bar = row.bar
	bar:ClearAllPoints()
	if withIcon then
		bar:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", T.space.xs, 0)
	else
		bar:SetPoint("TOPLEFT", row, "TOPLEFT", 1, -1)
	end
	bar:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -1, 1)
end

-- the bar's value and maximum as they come (secret ones too); refused: empty
local function SetBar(row, value, maximum)
	local bar = row.bar
	if not (Given(value) and Given(maximum)) then value, maximum = 0, 1 end
	if not (Try(bar.SetMinMaxValues, bar, 0, maximum) and Try(bar.SetValue, bar, value)) then
		bar:SetMinMaxValues(0, 1)
		bar:SetValue(0)
	end
end

local function Fill(row, index, source)
	local mode = ns.db.mode
	source = ReadableTable(source)
	row.source = source
	row.deathID, row.class = nil, nil
	if not source then
		SetIcon(row, nil)
		Bars.PaintRoundFill(row.round, T.RGBA("textDisabled"))
		row.mark:Hide()
		row.name:SetText("?")
		row.value:SetText("")
		SetBar(row, 0, 1)
		return
	end
	local class = ReadableText(source.classFilename) -- (NeverSecret)
	local deathID = ReadableNumber(source.deathRecapID) -- (NeverSecret)
	if deathID == 0 then deathID = nil end
	row.deathID, row.class = deathID, class

	SetIcon(row, ns.db.classIcons and not ns.noIcon[mode] and class and F.ClassIcon(class) or nil)
	Bars.PaintRoundFill(row.round, ClassColour(class, source))
	row.mark:SetShown(Readable(source.isLocalPlayer) == true) -- (NeverSecret)

	-- the name as it comes (secret in some fights): straight to the font string
	local name = source.name
	if not Given(name) then name = L.MTR_UNKNOWN end
	if deathID then
		if not Try(row.name.SetText, row.name, name) then row.name:SetText("") end
	elseif not Try(row.name.SetFormattedText, row.name, RANK, index, name) then
		row.name:SetText("")
	end

	if deathID then
		SetBar(row, 1, 1)
		local seconds = ReadableNumber(source.deathTimeSeconds)
		row.value:SetText(seconds and seconds >= 0 and ns.Clock(seconds) or "")
		return
	end
	SetBar(row, source.totalAmount, cache.max)
	local main, second = source.totalAmount, source.amountPerSecond
	if ns.perSecondFirst[mode] then main, second = second, main end
	if ns.noPerSecond[mode] or not Given(second) then
		if not Try(row.value.SetText, row.value, Abbrev(main)) then row.value:SetText("") end
	elseif not Try(row.value.SetFormattedText, row.value, VALUE, Abbrev(main), Abbrev(second)) then
		if not Try(row.value.SetText, row.value, Abbrev(main)) then row.value:SetText("") end
	end
end


--[[ Drawing ]]--

local function SessionLabel()
	if ns.sessionID then return sessionName or L.MTR_S_FIGHT:format(ns.sessionID) end
	return ns.db.session == "overall" and L.MTR_S_OVERALL or L.MTR_S_CURRENT
end

local function UpdateTimer()
	if not panel then return end
	local seconds = ns.Duration(cache.session)
	timer:SetText(seconds and seconds > 0 and ns.Clock(seconds) or "")
end

local function MessageFor(state)
	if state == "unavailable" then return cache.reason or L.MTR_UNAVAILABLE end
	if state == "hidden" then return L.MTR_HIDDEN end
	local text = L.MTR_EMPTY
	local avoidable = _G.DAMAGE_METER_AVOIDABLE_DAMAGE_NOT_ACTIVE
	if ns.db.mode == ns.TYPE.AvoidableDamageTaken and type(avoidable) == "string" then text = avoidable end
	-- (nothing at all in any fight: maybe the game's switch off stops its data too)
	if ns.db.hideGame and not F:InCombat() and #ns.PastSessions() == 0 then
		text = text .. "\n\n" .. L.MTR_NO_DATA_HINT
	end
	return text
end

function Window.Render()
	if not panel then return end
	local db = ns.db
	modeText:SetText(ns.modeNames[db.mode] or "")
	sessionLink:SetText(SessionLabel())
	UpdateTimer()
	if cache.state ~= "ok" then
		for _, row in ipairs(rows) do
			row.source = nil
			row:Hide()
		end
		message:SetText(MessageFor(cache.state))
		message:Show()
		return
	end
	message:Hide()
	local count, shown = cache.count, laidOut
	offset = math.max(0, math.min(offset, count - shown))
	local mine = ns.alwaysPlayer[db.mode] and cache.localIndex or nil
	for i, row in ipairs(rows) do
		local index = i <= shown and offset + i or nil
		if index and index > count then index = nil end
		if index and i == shown and mine and (mine <= offset or mine > offset + shown) then index = mine end
		if index then
			F.Call(Fill, row, index, cache.sources[index])
			row:Show()
		else
			row.source = nil
			row:Hide()
		end
	end
end

-- The session read again (its values kept as they come: maybe secret).
function Window.Refresh()
	if not (panel and panel:IsShown()) then return end
	cache.session, cache.sources, cache.count, cache.localIndex = nil, nil, 0, nil
	cache.max, cache.total, cache.reason = nil, nil, nil
	local available, reason = ns.Available()
	if not available then
		cache.state, cache.reason = "unavailable", reason
	else
		local raw = ns.ReadSession()
		local session = ReadableTable(raw)
		if session then
			local sources = ReadableTable(session.combatSources)
			if sources then
				cache.session, cache.sources, cache.count = session, sources, #sources
				cache.max, cache.total = session.maxAmount, session.totalAmount
				for i = 1, cache.count do
					local source = ReadableTable(sources[i])
					if source and Readable(source.isLocalPlayer) == true then
						cache.localIndex = i
						break
					end
				end
				cache.state = cache.count > 0 and "ok" or "empty"
			else
				cache.state = "hidden"
			end
		elseif type(raw) == "table" then
			cache.state = "hidden"
		else
			cache.state = "empty"
		end
	end
	Window.Render()
end

-- a redraw soon: at most one per REFRESH while shown (hidden: its OnShow reads it anew)
local function Queue(delay)
	if not (panel and panel:IsShown()) then return end
	if pending then return end
	pending = true
	ns:Defer("refresh", function()
		pending = false
		Window.Refresh()
	end, delay or REFRESH)
end

-- The rows the height holds, placed; then drawn.
local function Layout()
	if not panel then return end
	local height = math.floor(tonumber(ns.db.barHeight) or ns.defaults.barHeight)
	local top = HEADER_H + T.space.xs
	local room = panel:GetHeight() - top - T.space.xs
	local count = math.max(1, math.floor((room + ROW_GAP) / (height + ROW_GAP)))
	for i = 1, count do
		local row = rows[i]
		if not row then
			row = NewRow()
			rows[i] = row
		end
		local y = -(top + (i - 1) * (height + ROW_GAP))
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, y)
		row:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -PAD, y)
		row:SetHeight(height)
		row.icon:SetSize(height - 2, height - 2)
	end
	for i = count + 1, #rows do
		rows[i].source = nil
		rows[i]:Hide()
	end
	laidOut = count
	Window.Render()
end


--[[ The fight's time ]]--

local function StopTicker()
	if ticker then
		ticker:Cancel()
		ticker = nil
	end
end

local function StartTicker()
	if ticker or not (panel and panel:IsShown()) then return end
	ticker = C_Timer.NewTicker(1, function() F.Call(UpdateTimer) end)
end


--[[ Shown or not ]]--

local function Wanted()
	local db = ns.db
	if not (db and db.enabled) then return false end
	if db.visibility == "group" then return IsInGroup() and true or false end
	if db.visibility == "combat" then return F:InCombat() or lingering end
	return true
end

local Build

function Window.UpdateShown()
	local want = Wanted()
	if want then Build() end
	if panel then panel:SetShown(want) end
end


--[[ Building ]]--

function Build()
	if panel then return end
	panel = CreateFrame("Frame", KEY, UIParent)
	panel:SetFrameStrata("MEDIUM")
	panel:SetClampedToScreen(true)
	panel:SetMovable(true)
	panel:SetResizable(true)
	if panel.SetResizeBounds then panel:SetResizeBounds(MIN_W, MIN_H, MAX_W, MAX_H) end
	-- (its place is ours, in ForeverUIDB.meter: the client keeps no layout of its own for it)
	if panel.SetDontSavePosition then panel:SetDontSavePosition(true) end
	panel:EnableMouse(true)
	panel:EnableMouseWheel(true)
	panel:Hide()
	local _, _, shadow = Skin.Window(panel)
	panel.fuiShadow = shadow
	PaintBody()
	Place()

	-- the header: drags the panel; right-click: the mode
	header = CreateFrame("Frame", nil, panel)
	header:SetPoint("TOPLEFT")
	header:SetPoint("TOPRIGHT")
	header:SetHeight(HEADER_H)
	header:EnableMouse(true)
	header:RegisterForDrag("LeftButton")
	local function DragStart()
		if not ns.db.locked then panel:StartMoving() end
	end
	local function DragStop()
		panel:StopMovingOrSizing()
		Save()
	end
	header:SetScript("OnDragStart", DragStart)
	header:SetScript("OnDragStop", DragStop)
	header:SetScript("OnMouseUp", function(self, button)
		if button == "RightButton" then ModeMenu(self) end
	end)
	local line = Skin.Line(panel, "rimSoft")
	line:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, -HEADER_H)
	line:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -PAD, -HEADER_H)

	local cog = UI.IconButton(header, {icon = "cog", size = T.size.controlSmall, iconSize = T.size.glyph,
		tooltip = L.MTR_OPTIONS, onClick = function() F.Settings:Open("meter") end})
	cog:SetPoint("RIGHT", header, "RIGHT", -T.space.xs, 0)
	sessionLink = UI.Link(header, {text = L.MTR_S_CURRENT, onClick = function(self) SessionMenu(self) end,
		tooltip = {L.MTR_SESSIONS, L.MTR_SESSION_TIP}})
	sessionLink.fuiLabelColor = "accent" -- (cyan: the session is the state chosen)
	UI.Refresh(sessionLink)
	sessionLink:SetPoint("RIGHT", cog, "LEFT", 0, 0)
	timer = UI.Label(header, "", "Number")
	timer:SetTextColor(T.RGBA("textMuted"))
	timer:SetPoint("RIGHT", sessionLink, "LEFT", 0, 0)

	modeButton = CreateFrame("Button", nil, header)
	modeButton:SetHeight(T.size.controlSmall)
	modeButton:SetPoint("LEFT", header, "LEFT", PAD, 0)
	modeButton:SetPoint("RIGHT", timer, "LEFT", -T.space.xs, 0)
	modeButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	modeButton:RegisterForDrag("LeftButton")
	modeButton:SetScript("OnDragStart", DragStart)
	modeButton:SetScript("OnDragStop", DragStop)
	local chevron, bright = Skin.HoverGlyph(modeButton, "chevron", T.size.glyphTiny, "textMuted", "text", false)
	chevron:SetPoint("LEFT", modeButton, "LEFT", 0, 0)
	bright:SetPoint("LEFT", modeButton, "LEFT", 0, 0)
	modeText = UI.Label(modeButton, "", "Heading")
	modeText:SetPoint("LEFT", chevron, "RIGHT", T.space.xs, 0)
	modeText:SetPoint("RIGHT", modeButton, "RIGHT", 0, 0)
	modeText:SetJustifyH("LEFT")
	modeButton:SetScript("OnClick", function(self) ModeMenu(self) end)
	UI.AttachTooltip(modeButton, {L.MTR_MODES, L.MTR_MODE_TIP})

	message = UI.Label(panel, "", "Small")
	message:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD, -(HEADER_H + T.space.sm))
	message:SetPoint("RIGHT", panel, "RIGHT", -PAD, 0)
	message:SetJustifyH("LEFT")
	message:SetJustifyV("TOP")
	message:SetWordWrap(true)
	message:Hide()

	-- the corner's grip: sizes the panel (under the mouse, unless locked)
	grip = CreateFrame("Button", nil, panel)
	grip:SetSize(T.size.icon, T.size.icon)
	grip:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -2, 2)
	grip:SetFrameLevel(panel:GetFrameLevel() + 10)
	Skin.HoverGlyph(grip, "grip", T.size.icon, "rimSoft", "rimStrong")
	grip:SetScript("OnMouseDown", function(_, button)
		if button == "LeftButton" and not ns.db.locked then
			sizing = true
			panel:StartSizing("BOTTOMRIGHT")
		end
	end)
	grip:SetScript("OnMouseUp", function()
		if not sizing then return end
		sizing = false
		panel:StopMovingOrSizing()
		Save()
		Layout()
		SoonCheckGrip()
	end)
	grip:Hide()

	panel:SetScript("OnMouseUp", function(self, button)
		if button == "RightButton" then ModeMenu(self) end
	end)
	panel:SetScript("OnMouseWheel", function(_, delta) Scroll(delta) end)
	panel:SetScript("OnSizeChanged", function() ns:Defer("layout", Layout, 0) end)
	panel:SetScript("OnShow", function()
		Window.Refresh()
		if F:InCombat() then StartTicker() end
	end)
	panel:SetScript("OnHide", function()
		StopTicker()
		if sizing then
			sizing = false
			panel:StopMovingOrSizing()
			Save()
		end
		grip:Hide()
	end)
	Hovered(panel)
	Hovered(header)
	Hovered(modeButton)
	Hovered(grip)

	Layout()

	-- moved and sized in the game's Edit Mode too (Layout/EditMode.lua): the same place
	if F.HUD then
		F.HUD:Register(panel, {key = KEY, label = L.MTR_TITLE,
			options = {page = "meter", paths = {"visibility", "barHeight", "alpha", "locked"}},
			save = function() Save() end,
			reset = function() Window.ResetPosition() end,
			shown = function() return ns.db.enabled end})
	end
end


--[[ The domain's messages (Core.lua) ]]--

ns:On("Apply", function(on)
	if on then
		Window.UpdateShown()
	else
		StopTicker()
		if panel then panel:Hide() end
	end
end)

ns:On("Dirty", function() Queue() end)

-- a change of mode or session (true: back to the top), a new fight, the world entered
ns:On("Changed", function(toTop)
	if toTop then offset = 0 end
	if panel and panel:IsShown() then Window.Refresh() end
end)

ns:On("Visibility", function() Window.UpdateShown() end)

ns:On("Combat", function(inCombat)
	if not (ns.db and ns.db.enabled) then return end
	if inCombat then
		lingering = false
		F:CancelAfter("Meter:linger")
		Window.UpdateShown()
		StartTicker()
	else
		StopTicker()
		lingering = true
		ns:Defer("linger", function()
			lingering = false
			Window.UpdateShown()
		end, LINGER)
		Window.UpdateShown()
		-- (its own key: a redraw already queued from the fight may still read secrets)
		ns:Defer("afterFight", function() Window.Refresh() end, AFTER_FIGHT)
	end
end)

ns:On("ResetPosition", function() Window.ResetPosition() end)

-- the options of the look: opacity, bar height, icons, lock
ns:On("Look", function()
	if not panel then return end
	PaintBody()
	Layout()
	CheckGrip()
end)
