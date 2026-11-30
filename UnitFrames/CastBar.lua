--[[
	ForeverUI - unit frames: target and focus cast bars

	A thin bar with the spell's icon on its own small plate (ForeverUI's box, soft gold rim),
	above or below the plate (the option "castSide"; automatic: the side the auras don't take,
	below when they are above, the default). On the auras' side, the auras go past it. It spans
	the bars' width, icon at the outer end; its height is an option (castHeight, the icon and
	the texts follow it). Options read through UF.Opt: the focus may have its own.

	The game drives it (FlareUI's way): the cast's duration object goes to
	StatusBar:SetTimerDuration and to a duration text binding for the time left, so both run
	even when the cast's data is secret. A cast that can't be interrupted is grey; when that flag
	is secret the fill picks the colour itself (SetVertexColorFromBoolean). On a client without
	the timer methods the bar falls back to an OnUpdate on readable start and end times (or stays
	hidden).

	Interrupted (UNIT_SPELLCAST_INTERRUPTED, or a channel's CHANNEL_STOP that names who
	interrupted it; a secret name counts as one): the bar holds red with "Interrupted" for a
	moment. The red and the Edit Mode sample are drawn on an overlay with the fill at alpha 0 and
	the time binding disabled (it can't be cleared, and it would keep writing the time), as
	FlareUI does; a new cast, a new unit behind the token or the end of the hold put them back.
	A channel restarted at once (chained, clipped) can read empty at its START: one more look on
	the next frame.

	The game's own target and focus cast bars are children of the parked frames; the player's
	cast bar (PlayerCastingBarFrame) is the game's and is not touched here (see Extras.lua for
	the one case where it would vanish with the player frame).
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local L = F.L
local UF = F.UnitFrames

local canaccess = canaccessvalue or function() return true end

local HEIGHT = 12
local GAP = 6 -- from the plate
local BAR_TEXTURE = "Interface\\Buttons\\WHITE8X8"
local QUESTION_MARK = 134400
local SAMPLE_ICON = "Interface\\Icons\\Spell_Fire_FlameBolt"
local HOLD = 0.7 -- seconds an interrupted cast stays red

-- the cast colours of every cast bar (Theme/Tokens.lua: the player's and the nameplates' too)
local function Colour(token)
	local r, g, b = T.RGBA(token)
	return {r, g, b}
end
local CAST = Colour(T.castColor.standard)
local CHANNEL = Colour(T.castColor.channel)
local LOCKED = Colour(T.castColor.uninterruptable) -- can't be interrupted
local INTERRUPTED = Colour(T.castColor.interrupted)

local BACK_STYLE = {normal = {"window", "rimSoft"}}
local BODY_FONT = T.font.Body:GetFont()
local NUMBER_FONT = T.font.Number:GetFont()

local formatter
local function Formatter()
	if formatter ~= nil then return formatter or nil end
	formatter = false
	if C_StringUtil then
		local ok, fmt = pcall(C_StringUtil.CreateNumericRuleFormatter)
		if ok and fmt and pcall(fmt.SetBreakpoints, fmt, {{threshold = 0, format = "%.1f"}}) then
			formatter = fmt
		else
			ok, fmt = pcall(C_StringUtil.CreateSecondsFormatter)
			if ok and fmt then formatter = fmt end
		end
	end
	return formatter or nil
end

function UF.CreateCastBar(f)
	local level = f:GetFrameLevel() + 8
	local back = CreateFrame("Frame", nil, f)
	back:SetFrameLevel(level)
	Skin.Box(back, "card")
	back.fuiStyle = BACK_STYLE
	Skin.SetState(back, "normal")
	back:Hide()

	local cast = CreateFrame("StatusBar", nil, back)
	cast:SetFrameLevel(level + 1)
	cast:SetStatusBarTexture(BAR_TEXTURE)
	cast:SetMinMaxValues(0, 1)
	-- every bar's look (Kit.RoundFill): a rounded dark track, our rounded fill over the bar's own
	cast.bg = F.SkinKit.Sliced(cast, "fill", "BACKGROUND", 0, "track")
	cast.bg:SetAllPoints()
	cast.round = F.SkinKit.RoundFill(cast, "ARTWORK", 1)
	F.SkinKit.RoundFillOn(cast.round, cast:GetStatusBarTexture())
	hooksecurefunc(cast, "SetStatusBarColor", function(self, r, g, b) F.SkinKit.PaintRoundFill(self.round, r, g, b) end)
	cast.Icon = back:CreateTexture(nil, "ARTWORK")
	cast.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	cast.Text = cast:CreateFontString(nil, "OVERLAY")
	cast.Text:SetFont(BODY_FONT, 10, "")
	cast.Text:SetShadowOffset(1, -1)
	cast.Text:SetShadowColor(0, 0, 0, 1)
	cast.Text:SetTextColor(T.RGBA("text"))
	cast.Text:SetJustifyH("LEFT")
	cast.Text:SetWordWrap(false)
	cast.Time = cast:CreateFontString(nil, "OVERLAY")
	cast.Time:SetFont(NUMBER_FONT, 10, "")
	cast.Time:SetShadowOffset(1, -1)
	cast.Time:SetShadowColor(0, 0, 0, 1)
	cast.Time:SetTextColor(T.RGBA("text"))
	cast.Time:SetJustifyH("RIGHT")
	cast.Time:SetPoint("RIGHT", cast, "RIGHT", -3, 0)
	cast.Text:SetPoint("LEFT", cast, "LEFT", 3, 0)
	cast.Text:SetPoint("RIGHT", cast.Time, "LEFT", -3, 0)

	-- the time left, written by the game (secret-safe)
	if C_DurationUtil and C_DurationUtil.CreateDurationTextBinding then
		local ok, binding = pcall(C_DurationUtil.CreateDurationTextBinding)
		if ok and binding then
			pcall(binding.SetFontString, binding, cast.Time)
			local fmt = Formatter()
			if fmt then pcall(binding.SetFormatter, binding, fmt) end
			pcall(binding.SetZeroDurationText, binding, "")
			pcall(binding.SetUpdateInterval, binding, 0.05)
			pcall(binding.Enable, binding)
			cast.binding = binding
		end
	end
	-- the interrupted flash and the Edit Mode sample: drawn over the fill, which goes to alpha 0
	-- (the game's timer keeps driving the bar underneath; FlareUI's FlashFill)
	cast.Overlay = F.SkinKit.Sliced(cast, "fill", "ARTWORK", 7)
	cast.Overlay:SetPoint("TOPLEFT")
	cast.Overlay:SetPoint("BOTTOMLEFT")
	cast.Overlay:Hide()
	cast.back = back
	f.Cast = cast
end

-- How far the cast bar reaches out from the plate (its plate's 2 past the bar included): the
-- auras go past it when they take the same side (Auras.lua).
function UF.CastSpan(f)
	return GAP + (UF.Opt(f, "castHeight") or HEIGHT) + 2
end

-- above or below the plate (UF.CastAbove: the option, else the side the auras don't take),
-- across the bars (out of combat, with the frame's layout)
function UF.LayoutCast(f)
	local cast = f.Cast
	if not cast then return end
	-- shown only once laid out with it on (turned on in a fight, the auras on its side would
	-- still sit where it goes: it waits for the layout after the fight)
	f.castLaid = UF.Opt(f, "castbar") and true or false
	local s = f.sizes
	local height = UF.Opt(f, "castHeight") or HEIGHT
	local above = UF.CastAbove(f)
	local H, inset, near = s.H, s.inset, f.castNear or (s.D - 2)
	local y = above and (H / 2 + GAP + height) or (-H / 2 - GAP)
	-- the texts follow the height (10 at the default 12)
	local text = math.max(8, math.min(14, height - 2))
	cast.Text:SetFont(BODY_FONT, text, "")
	cast.Time:SetFont(NUMBER_FONT, text, "")
	local icon = cast.Icon
	icon:ClearAllPoints()
	icon:SetSize(height, height)
	cast:ClearAllPoints()
	cast:SetHeight(height)
	if f.info.side == "RIGHT" then
		-- the outer end is the left
		icon:SetPoint("TOPLEFT", f, "LEFT", inset, y)
		cast:SetPoint("TOPLEFT", f, "LEFT", inset + height + 3, y)
		cast:SetPoint("TOPRIGHT", f, "RIGHT", -near, y)
	else
		icon:SetPoint("TOPRIGHT", f, "RIGHT", -inset, y)
		cast:SetPoint("TOPRIGHT", f, "RIGHT", -(inset + height + 3), y)
		cast:SetPoint("TOPLEFT", f, "LEFT", near, y)
	end
	local back = cast.back
	back:ClearAllPoints()
	back:SetPoint("TOP", icon, "TOP", 0, 2)
	back:SetPoint("BOTTOM", icon, "BOTTOM", 0, -2)
	if f.info.side == "RIGHT" then
		back:SetPoint("LEFT", icon, "LEFT", -2, 0)
		back:SetPoint("RIGHT", cast, "RIGHT", 2, 0)
	else
		back:SetPoint("LEFT", cast, "LEFT", -2, 0)
		back:SetPoint("RIGHT", icon, "RIGHT", 2, 0)
	end
end

local function SetColor(cast, color)
	cast:SetStatusBarColor(color[1], color[2], color[3])
end

local function SetDuration(cast, duration)
	if cast.binding then pcall(cast.binding.SetDuration, cast.binding, duration) end
end

-- the flash or the sample over the bar: the fill hidden, the time binding off
local function ShowOverlay(cast, color, share)
	local overlay = cast.Overlay
	overlay:SetVertexColor(color[1], color[2], color[3], 1)
	overlay:SetWidth(math.max(1, (cast:GetWidth() or 100) * share))
	overlay:Show()
	cast.round.fill:SetAlpha(0) -- (ours: the bar's own is held at alpha 0 under it)
	cast.round.gloss:SetAlpha(0)
	if cast.binding then pcall(cast.binding.Disable, cast.binding) end
	cast.Time:Hide()
end

-- back to the live bar (a new cast)
local function EndOverlay(cast)
	if cast.holdTimer then cast.holdTimer:Cancel() cast.holdTimer = nil end
	cast.flashing = nil
	cast.Overlay:Hide()
	cast.round.fill:SetAlpha(1)
	cast.round.gloss:SetAlpha(1)
	if cast.binding then pcall(cast.binding.Enable, cast.binding) end
	cast.Time:Show()
end

local function Hide(cast)
	EndOverlay(cast)
	cast:SetScript("OnUpdate", nil)
	cast.back:Hide()
end

-- interrupted: red, "Interrupted", gone after HOLD seconds
local function Flash(cast)
	cast:SetScript("OnUpdate", nil)
	ShowOverlay(cast, INTERRUPTED, 1)
	cast.Text:SetText(_G.INTERRUPTED or "Interrupted")
	cast.flashing = true
	if cast.holdTimer then cast.holdTimer:Cancel() end
	cast.holdTimer = C_Timer.NewTimer(HOLD, function()
		cast.holdTimer = nil
		Hide(cast)
	end)
end

-- the fallback without the game's timer: readable start / end times only
local function Tick(cast)
	local now = GetTime() * 1000
	local value = (now - cast.startMs) / math.max(1, cast.endMs - cast.startMs)
	if value >= 1 then
		cast:SetScript("OnUpdate", nil)
		value = 1
	end
	cast:SetValue(cast.channel and (1 - value) or value)
end

local function Sample(cast)
	cast:SetScript("OnUpdate", nil)
	if cast.holdTimer then cast.holdTimer:Cancel() cast.holdTimer = nil end
	cast.flashing = nil
	cast.Text:SetText(L.UF_SAMPLE_CAST)
	cast.Icon:SetTexture(SAMPLE_ICON)
	cast.back:Show()
	ShowOverlay(cast, CAST, 0.6)
end

-- event, by (who interrupted, from the event's 4th argument), barID: from the frame's cast
-- events; no event: the unit behind the token changed (or a redraw)
function UF.UpdateCast(f, event, by, barID)
	local cast = f.Cast
	if not cast then return end
	local unit = f.fuiUnit
	if not (UF.Opt(f, "castbar") and f.castLaid) then Hide(cast) return end
	if not UF.Exists(unit) then
		if UF.previewing then Sample(cast) else Hide(cast) end
		return
	end
	-- a new unit: an old "Interrupted" doesn't carry over
	if not event and (cast.flashing or cast.Overlay:IsShown()) then EndOverlay(cast) end

	-- a kicked channel only says so through CHANNEL_STOP's interrupter (a secret one is set)
	local interrupted = event == "UNIT_SPELLCAST_INTERRUPTED"
		or (event == "UNIT_SPELLCAST_CHANNEL_STOP" and cast.channel and not (canaccess(by) and by == nil))
	-- only the cast on screen: a late interrupt of an earlier cast must not cover the next one
	if interrupted and cast.back:IsShown() and not cast.flashing
		and (not canaccess(barID) or not canaccess(cast.castBarID) or barID == nil or cast.castBarID == nil
			or barID == cast.castBarID) then
		Flash(cast)
		return
	end

	local channeling = false
	local name, text, texture, startMs, endMs, isTradeskill, notInterruptible, spellID, castBarID
	local count = select("#", UnitCastingInfo(unit))
	if count > 0 then
		name, text, texture, startMs, endMs, isTradeskill, _, notInterruptible, spellID, castBarID = UnitCastingInfo(unit)
	else
		count = select("#", UnitChannelInfo(unit))
		if count > 0 then
			name, text, texture, startMs, endMs, isTradeskill, notInterruptible, spellID, _, _, castBarID = UnitChannelInfo(unit)
			channeling = true
		end
	end
	if count == 0 then
		if cast.flashing then return end -- (the STOP after an interrupt: the flash ends itself)
		-- a channel restarted at once can read empty at its START: one more look next frame,
		-- the bar left as it is until then
		if (event == "UNIT_SPELLCAST_CHANNEL_START" or event == "UNIT_SPELLCAST_START") and not cast.startRetry then
			cast.startRetry = true
			C_Timer.After(0, function()
				cast.startRetry = nil
				UF.UpdateCast(f, "retry")
			end)
			return
		end
		Hide(cast)
		return
	end
	EndOverlay(cast) -- a new cast replaces the flash
	cast.castBarID, cast.channel = castBarID, channeling

	local duration
	if channeling and UnitChannelDuration then
		duration = UnitChannelDuration(unit)
	elseif not channeling and UnitCastingDuration then
		duration = UnitCastingDuration(unit)
	end
	cast:SetScript("OnUpdate", nil)
	local hasDuration = not (canaccess(duration) and not duration) -- (a secret one is there)
	if hasDuration and cast.SetTimerDuration and Enum.StatusBarTimerDirection then
		local direction = channeling and Enum.StatusBarTimerDirection.RemainingTime or Enum.StatusBarTimerDirection.ElapsedTime
		cast:SetTimerDuration(duration, Enum.StatusBarInterpolation.Immediate, direction)
		SetDuration(cast, duration)
	elseif canaccess(startMs) and canaccess(endMs) and type(startMs) == "number" and type(endMs) == "number" then
		cast:SetMinMaxValues(0, 1)
		cast.startMs, cast.endMs = startMs, endMs
		cast.Time:SetText("")
		cast:SetScript("OnUpdate", Tick)
	else
		Hide(cast)
		return
	end

	-- the label: `text or name` would test a secret, so only when readable
	local label = text
	if canaccess(text) then label = text or name or "" end
	cast.Text:SetText(label)
	local icon = texture
	if canaccess(texture) and (not texture or texture == 0 or texture == QUESTION_MARK) then
		local id = canaccess(spellID) and spellID or nil
		icon = id and C_Spell.GetSpellTexture(id) or QUESTION_MARK
	end
	cast.Icon:SetTexture(icon)

	local color = channeling and CHANNEL or CAST
	local own = UnitIsUnit(unit, "player")
	own = (canaccess(own) and own) or (canaccess(isTradeskill) and isTradeskill) or false
	local fill = cast:GetStatusBarTexture()
	if own then
		fill:SetVertexColor(1, 1, 1, 1)
		SetColor(cast, color)
	elseif canaccess(notInterruptible) then
		fill:SetVertexColor(1, 1, 1, 1)
		SetColor(cast, notInterruptible and LOCKED or color)
	elseif fill.SetVertexColorFromBoolean then
		-- secret on enemy casts in a fight: the fill picks the colour itself
		cast:SetStatusBarColor(1, 1, 1)
		cast.lockedColor = cast.lockedColor or CreateColor(LOCKED[1], LOCKED[2], LOCKED[3])
		cast.baseColor = cast.baseColor or CreateColor(1, 1, 1)
		cast.baseColor:SetRGB(color[1], color[2], color[3])
		fill:SetVertexColorFromBoolean(notInterruptible, cast.lockedColor, cast.baseColor)
		-- (on ours too, flat: the flag can't be read for the gradient; painted again in full
		-- by the next readable colour)
		cast.round.fill:SetVertexColorFromBoolean(notInterruptible, cast.lockedColor, cast.baseColor)
		cast.round.r = nil
	else
		SetColor(cast, color)
	end
	cast.back:Show()
end
