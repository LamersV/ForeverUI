--[[
	ForeverUI - Auras: the player's buffs and debuffs (top right of the screen) in our look
	(see Blizzard/Core.lua for the rules)

	Each aura button gets the action buttons' dress (Blizzard/ActionBars.lua): the icon cropped a
	little on our rounded dark box with a thin rim around it, the stack count in the number font
	and the duration under the icon in our small font. The rim says what the aura is: the debuff
	type's colour for a debuff (Magic, Curse, Disease, Poison: the game's DebuffTypeColor; red
	for one without a type), the soft gold for a buff, a soft purple for a weapon enchant. The
	collapse / expand arrow of the buffs becomes our chevron. The unit frames' aura icons
	(UnitFrames/Auras.lua) use F.AuraLook from here, so both match.

	What the game does with them (Blizzard_BuffFrame: BuffFrame.lua, BuffFrame.xml,
	BuffFrameTemplates.xml, read from this client; no Camelot or family file of it ships here):
	  * BuffFrame and DebuffFrame (AuraFrameTemplate) make all their buttons in OnLoad
	    (AuraFrame_OnLoad: maxAuras AuraButtonTemplate buttons in self.auraFrames, plus the
	    debuffs' private aura anchors, which are the game's secure code and left alone); the
	    pool never grows, so one pass at login reaches them all. DeadlyDebuffFrame.Debuff is
	    one more AuraButtonTemplate
	  * a button (AuraButtonArtTemplate) has Icon (BACKGROUND, only SetTexture), Duration
	    (BACKGROUND, under the icon: text and vertex colour every frame from UpdateDuration;
	    SetFontObject only for Edit Mode's samples, and in OnUpdate when
	    SMALLER_AURA_DURATION_FONT_MIN_THRESHOLD is set, which only a family file does): held at
	    alpha 0 (the game never sets it) under a text of ours, written only when its number
	    changes (UpdateDuration, followed, runs every frame; the game's again for Edit Mode's
	    samples and a secret time),
	    DebuffBorder and TempEnchantBorder (OVERLAY, shown / hidden by UpdateAuraType, the
	    border's atlas set by AuraUtil.SetAuraBorderAtlas; no alpha set: alpha 0 holds), Symbol
	    and Count (OVERLAY, text only)
	  * AuraButtonMixin:Update(buttonInfo) fills a pooled button for an aura (buttonInfo.auraType
	    "Buff" / "Debuff" / "DeadlyDebuff" / "TempEnchant", buttonInfo.debuffType); it is
	    followed (hooksecurefunc on each button) to paint our rim. Edit Mode's samples only go
	    through UpdateAuraType (followed too) and TryEditModeUpdateAuraButtons on the frame
	    (followed: their duration's font is set again)
	  * the collapse / expand arrow (BuffFrame.CollapseAndExpandButton, a CheckButton) turns
	    its three "bag-arrow" textures with SetRotation in UpdateOrientation: they go to alpha 0
	    (never set by the game) and our chevron, turned the same way, takes their place
	Secret auras: the debuff type is read only when it is not secret; otherwise, when this client
	has colour curves, C_UnitAuras.GetAuraDispelTypeColor maps it to a colour the rim takes
	without our code reading it; failing that the rim keeps the plain debuff colour.

	Taint: our textures are made on the game's buttons but kept in our own weak table (no field
	is written on a game frame); hooks are hooksecurefunc only (each button's Update and
	UpdateAuraType, the frames' TryEditModeUpdateAuraButtons, the arrow's UpdateOrientation);
	nothing of the game's is shown, hidden, moved, sized or scripted (right-click to cancel
	stays the game's). The pass waits for the end of combat when the game loads in combat.
--]]

local _, F = ...
local T = F.Theme

F.AddStrings({
	OPT_SKIN_AURAS = "Buffs and debuffs in ForeverUI's look",
	OPT_SKIN_AURAS_TIP = "Your buffs, debuffs and weapon enchants (top right of the screen) on our rounded box with a thin rim: the debuff type's colour on debuffs, soft gold on buffs, purple on weapon enchants. Counts and durations in the theme's fonts. Clicks and tooltips stay the game's.",
}, {
	OPT_SKIN_AURAS = "Bônus e penalidades no visual do ForeverUI",
	OPT_SKIN_AURAS_TIP = "Seus bônus, penalidades e encantamentos de arma (no canto superior direito da tela) numa caixa arredondada com filete fino: a cor do tipo nas penalidades, dourado suave nos bônus, roxo nos encantamentos de arma. Contagens e durações nas fontes do tema. Cliques e dicas continuam como no jogo.",
})

local SLICE = T.slice.box
local OUTSET = 2 -- our box past the icon (corner radius 6: the icon's corners stay inside)
local CROP = 0.08
local NUMBER_FONT = T.font.Number:GetFont()
local BODY_FONT = T.font.Body:GetFont()
local DURATION_SIZE = 10 -- the duration under the icon: short ("52m"), so it fits the icon's width
local IsSecret = F.IsSecret or function() return false end
local DEBUFF_ALPHA = 0.9
local ENCHANT = {0.68, 0.46, 0.94, 0.8} -- a weapon enchant's rim: soft purple
-- dispel type ids (the curve's x) -> DebuffTypeColor keys
local DISPEL_IDS = {[0] = "none", [1] = "Magic", [2] = "Curse", [3] = "Disease", [4] = "Poison"}

local Auras = {}
local dressed = setmetatable({}, {__mode = "k"}) -- button -> {fill, rim}
local durations = setmetatable({}, {__mode = "k"}) -- button -> our duration text and what it shows
local arrows = setmetatable({}, {__mode = "k"}) -- arrow button -> {normal, highlight}


--[[ The look (shared with UnitFrames/Auras.lua) ]]--

-- A theme texture ("fill" / "rim") nine-sliced around anchor, outset px past its edges.
local function Sliced(owner, anchor, file, layer, sublevel, outset)
	local texture = owner:CreateTexture(nil, layer, nil, sublevel)
	texture:SetTexture(T.Texture(file))
	if texture.SetTextureSliceMargins then
		texture:SetTextureSliceMargins(SLICE, SLICE, SLICE, SLICE)
		if Enum.UITextureSliceMode then texture:SetTextureSliceMode(Enum.UITextureSliceMode.Stretched) end
	elseif file == "fill" then
		texture:SetColorTexture(1, 1, 1, 1)
	end
	texture:SetPoint("TOPLEFT", anchor, "TOPLEFT", -outset, outset)
	texture:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", outset, -outset)
	return texture
end

-- r, g, b of a debuff type ("Magic"...; nil or unknown: the game's colour for none)
local function TypeRGB(name)
	local colours = _G.DebuffTypeColor
	local c = type(colours) == "table" and (colours[name or "none"] or colours.none)
	if type(c) == "table" and c.r then return c.r, c.g, c.b end
	return 0.8, 0, 0
end

F.AuraLook = {
	OUTSET = OUTSET,
	CROP = CROP,
	NUMBER_FONT = NUMBER_FONT,
	-- (owner, anchor, outset): our dark box behind anchor (BACKGROUND -8) and its rim (BORDER -8)
	Box = function(owner, anchor, outset)
		local fill = Sliced(owner, anchor, "fill", "BACKGROUND", -8, outset or OUTSET)
		fill:SetVertexColor(T.RGBA("control"))
		local rim = Sliced(owner, anchor, "rim", "BORDER", -8, outset or OUTSET)
		rim:SetVertexColor(T.RGBA("rimSoft"))
		return fill, rim
	end,
	Sliced = Sliced,
	TypeRGB = TypeRGB,
	DEBUFF_ALPHA = DEBUFF_ALPHA,
}


--[[ Secret debuff types: a colour curve the game reads for us ]]--

local curve -- false: none on this client
local function Curve()
	if curve ~= nil then return curve end
	curve = false
	local util = _G.C_CurveUtil
	if not (util and util.CreateColorCurve and C_UnitAuras and C_UnitAuras.GetAuraDispelTypeColor and CreateColor) then return curve end
	local ok, made = pcall(util.CreateColorCurve)
	if not ok or not made then return curve end
	if Enum.LuaCurveType then pcall(made.SetType, made, Enum.LuaCurveType.Step) end
	for id = 0, 11 do
		local r, g, b = TypeRGB(DISPEL_IDS[id])
		pcall(made.AddPoint, made, id, CreateColor(r, g, b, DEBUFF_ALPHA))
	end
	curve = made
	return curve
end

-- the rim of a debuff whose type is secret: the game's colour through the curve, or none
local function SecretDebuffRim(rim, info)
	local id = info.auraInstanceID
	local c = Curve()
	if c and type(id) == "number" and not IsSecret(id) then
		local ok, colour = pcall(C_UnitAuras.GetAuraDispelTypeColor, (_G.PlayerFrame and _G.PlayerFrame.unit) or "player", id, c)
		if ok and colour and colour.GetRGB then
			local r, g, b = colour:GetRGB()
			if pcall(rim.SetVertexColor, rim, r, g, b, DEBUFF_ALPHA) then return end
		end
	end
	local r, g, b = TypeRGB(nil)
	rim:SetVertexColor(r, g, b, DEBUFF_ALPHA)
end


--[[ Buttons ]]--

local function PaintRim(button)
	local refs = dressed[button]
	if not refs then return end
	local kind = button.auraType
	local rim = refs.rim
	if kind == "TempEnchant" then
		rim:SetVertexColor(ENCHANT[1], ENCHANT[2], ENCHANT[3], ENCHANT[4])
	elseif kind == "Debuff" or kind == "DeadlyDebuff" then
		local info = not button.isExample and button.buttonInfo
		local name = type(info) == "table" and info.debuffType
		if name ~= nil and IsSecret(name) then
			SecretDebuffRim(rim, info)
		else
			local r, g, b = TypeRGB(name)
			rim:SetVertexColor(r, g, b, DEBUFF_ALPHA)
		end
	else
		rim:SetVertexColor(T.RGBA("rimSoft"))
	end
end

-- Sharp small text: no outline (blurry at this size), a full shadow, on the pixel grid.
local function Crisp(text, font, size)
	text:SetFont(font, size, "")
	text:SetShadowColor(0, 0, 0, 1)
	text:SetShadowOffset(1, -1)
	if text.SetSnapToPixelGrid then text:SetSnapToPixelGrid(true) end
end

local function SetFonts(button)
	local duration = button.Duration
	if duration and duration.SetFont and BODY_FONT then Crisp(duration, BODY_FONT, DURATION_SIZE) end
end

-- Which duration shows: ours, or the game's (Edit Mode's samples, which the game writes itself;
-- a secret time, which only the game can format).
local function UseGame(button, d, game)
	if d.game == game then return end
	d.game = game
	button.Duration:SetAlpha(game and 1 or 0)
	if game then
		d.text:Hide()
		d.shown = false
	end
end

-- after button:UpdateDuration(timeLeft), every frame of a timed aura: the game's "52 min" (wider
-- than the icon: two neighbours ran together) shows as "52m", "2h", "3d", seconds as the bare
-- number, in our own text (the game's held at alpha 0), written only when it changes; white
-- under the game's warning time, gold above, as the game's.
local function ShortDuration(button, timeLeft)
	local d = durations[button]
	if not d then return end
	if button.isExample or IsSecret(timeLeft) then
		UseGame(button, d, true)
		return
	end
	UseGame(button, d, false)
	local shown = type(timeLeft) == "number" and button.Duration:IsShown()
	if shown ~= d.shown then
		d.shown = shown
		d.text:SetShown(shown)
	end
	if not shown then return end
	local n, unit
	if timeLeft >= 86400 then
		n, unit = math.ceil(timeLeft / 86400), "d"
	elseif timeLeft >= 3600 then
		n, unit = math.ceil(timeLeft / 3600), "h"
	elseif timeLeft >= 60 then
		n, unit = math.ceil(timeLeft / 60), "m"
	else
		n, unit = math.floor(timeLeft + 0.5), ""
	end
	if n ~= d.n or unit ~= d.unit then
		d.n, d.unit = n, unit
		d.text:SetFormattedText("%d%s", n, unit)
	end
	local warn = timeLeft < (BUFF_DURATION_WARNING_TIME or 60)
	if warn ~= d.warn then
		d.warn = warn
		local color = warn and HIGHLIGHT_FONT_COLOR or NORMAL_FONT_COLOR
		d.text:SetTextColor(color.r, color.g, color.b)
	end
end

-- our duration text, where the game's is (it stays the game's for samples and secret times)
local function DressDuration(button)
	local duration = button.Duration
	if not (duration and duration.GetObjectType and BODY_FONT) then return end
	local text = button:CreateFontString(nil, "OVERLAY")
	Crisp(text, BODY_FONT, DURATION_SIZE)
	text:SetPoint("TOP", duration, "TOP")
	text:Hide()
	local d = {text = text, shown = false}
	durations[button] = d
	UseGame(button, d, button.isExample and true or false)
	-- (the game hides it when the aura has no time left to show, then stops updating it)
	hooksecurefunc(duration, "Hide", function()
		if d.shown then
			d.shown = false
			text:Hide()
		end
	end)
	if type(button.UpdateDuration) == "function" then hooksecurefunc(button, "UpdateDuration", ShortDuration) end
end

local function Dress(button)
	if dressed[button] or type(button) ~= "table" or button.isAuraAnchor then return end
	if type(button.IsForbidden) == "function" and button:IsForbidden() then return end
	local icon = button.Icon
	if type(icon) ~= "table" or type(icon.SetTexCoord) ~= "function" then return end

	local fill, rim = F.AuraLook.Box(button, icon)
	icon:SetTexCoord(CROP, 1 - CROP, CROP, 1 - CROP)
	if button.DebuffBorder then button.DebuffBorder:SetAlpha(0) end
	if button.TempEnchantBorder then button.TempEnchantBorder:SetAlpha(0) end

	local count = button.Count
	if count and count.GetFont then
		local _, size = count:GetFont()
		Crisp(count, NUMBER_FONT, type(size) == "number" and size > 0 and size or 12)
	end
	SetFonts(button)
	DressDuration(button)
	local duration = button.Duration
	if duration and duration.SetTextColor then duration:SetTextColor(1, 1, 1) end -- (the game's vertex colour decides)

	dressed[button] = {fill = fill, rim = rim}
	PaintRim(button)
	if type(button.Update) == "function" then hooksecurefunc(button, "Update", PaintRim) end
	if type(button.UpdateAuraType) == "function" then hooksecurefunc(button, "UpdateAuraType", PaintRim) end
end

-- after TryEditModeUpdateAuraButtons(self): the samples' duration font again
local function AfterEditMode(frame)
	if type(frame.auraFrames) ~= "table" then return end
	for _, button in ipairs(frame.auraFrames) do
		if dressed[button] then
			SetFonts(button)
			local d = durations[button]
			if d then UseGame(button, d, button.isExample and true or false) end
		end
	end
end


--[[ The collapse / expand arrow ]]--

-- after CollapseAndExpandButtonMixin:UpdateOrientation(): our chevron (pointing down) turned
-- as the game's arrow (pointing right at 0), so a quarter turn more
local function AfterOrientation(button)
	local refs = arrows[button]
	local normal = refs and button:GetNormalTexture()
	if not normal or type(normal.GetRotation) ~= "function" then return end
	local rotation = normal:GetRotation()
	if type(rotation) ~= "number" or IsSecret(rotation) then return end
	refs.normal:SetRotation(rotation + math.pi / 2)
	refs.highlight:SetRotation(rotation + math.pi / 2)
end

local function DressArrow(button)
	if type(button) ~= "table" or arrows[button] or type(button.GetNormalTexture) ~= "function" then return end
	local AB = F.ActionButtons
	if not (AB and AB.Chevron) then return end
	AB.Fade(button:GetNormalTexture())
	AB.Fade(button:GetPushedTexture())
	AB.Fade(button:GetHighlightTexture())
	local normal = AB.Chevron(button, 12, "down", "OVERLAY", 0)
	normal:SetPoint("CENTER")
	local highlight = AB.Chevron(button, 12, "down", "HIGHLIGHT", 1, "gold")
	highlight:SetPoint("CENTER")
	arrows[button] = {normal = normal, highlight = highlight}
	AfterOrientation(button)
	if type(button.UpdateOrientation) == "function" then hooksecurefunc(button, "UpdateOrientation", AfterOrientation) end
end


--[[ Module ]]--

local function DressFrame(frame)
	if type(frame) ~= "table" or type(frame.auraFrames) ~= "table" then return end
	for _, button in ipairs(frame.auraFrames) do F.Call(Dress, button) end
	if type(frame.TryEditModeUpdateAuraButtons) == "function" then
		hooksecurefunc(frame, "TryEditModeUpdateAuraButtons", AfterEditMode)
	end
end

local function DressAll()
	DressFrame(_G.BuffFrame)
	DressFrame(_G.DebuffFrame)
	local deadly = _G.DeadlyDebuffFrame
	if type(deadly) == "table" then F.Call(Dress, deadly.Debuff) end
	if type(_G.BuffFrame) == "table" then F.Call(DressArrow, _G.BuffFrame.CollapseAndExpandButton) end
end

function Auras.Apply()
	if InCombatLockdown() then
		F:RegisterEventOnce("PLAYER_REGEN_ENABLED", DressAll) -- (a reload in combat)
	else
		DressAll()
	end
end

F.Skins:Register("auras", Auras)
