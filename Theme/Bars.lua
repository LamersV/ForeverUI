--[[
	ForeverUI - bars: the one look of every bar

	A dark track, a rounded fill with a soft vertical gradient and a faint highlight line along
	its top. Our own bars (UI.ProgressBar, the unit frames, the cast bars) and the game's (the
	experience, timer, cast, nameplate, group frame and profession bars) all draw it from here.

		Bars.GradientFill(fill, r, g, b, lift, dim)   a fill's soft vertical gradient
		Bars.RoundFill(owner, layer, sublevel)        our rounded fill and highlight line: refs
		Bars.RoundFillOn(refs, region)                ours over a fill region (a StatusBar's fill
		                                              texture), that one held at alpha 0 under it
		Bars.RoundFillOff(refs)                       the region's own fill back, ours hidden
		Bars.PaintRoundFill(refs, r, g, b)            ours in a colour (a secret one: the game's shows)
		Bars.FillSpark(owner, region, sublevel)       a thin accent spark on the fill's end
		Bars.Track(owner, region, outX, outY, rimLayer, rimSublevel)   the dark track and its
		                                              soft gold rim around a bar

	Ours takes the region's rect by anchors, so a bar's value is never read (it may be secret).
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin

local Bars = {}
T.Bars = Bars

-- A bar fill's soft vertical gradient: (r, g, b) darkened by dim at the bottom, lifted toward
-- white by lift at the top (flat on a client without gradients). The status, timer and
-- profession bars' fills.
local function Lift(c, lift)
	return math.min(c + (1 - c) * lift, 1)
end
function Bars.GradientFill(fill, r, g, b, lift, dim)
	local low = 1 - dim
	if fill.SetGradient and CreateColor then
		fill:SetGradient("VERTICAL", CreateColor(r * low, g * low, b * low, 1),
			CreateColor(Lift(r, lift), Lift(g, lift), Lift(b, lift), 1))
	else
		fill:SetVertexColor(r, g, b, 1)
	end
end

--[[ Rounded bars: the one look of every bar (a dark track, a rounded fill with a soft gradient
	and a faint highlight line along its top) ]]--

Bars.BAR_LIFT, Bars.BAR_DIM, Bars.BAR_GLOSS = 0.12, 0.3, 0.1 -- the fill's gradient and highlight line
Bars.SPARK_WIDTH, Bars.SPARK_ALPHA = 1, 0.85 -- a spark on the fill's end: thin, in the accent

local fillRefs = setmetatable({}, {__mode = "k"}) -- a game fill region -> our fill over it
local holdFill = setmetatable({}, {__mode = "k"}) -- ... -> true while ours stands in for it
local followed = setmetatable({}, {__mode = "k"}) -- ... -> its SetAlpha and Show / Hide followed

-- (both run in hooks on the game's fills, hot paths: through F.Call, an error of ours goes to the
-- error window and never into the game's call; a secret alpha is never compared, held at 0 too)
local function HoldFillNow(region, alpha)
	if holdFill[region] and (F.IsSecret(alpha) or alpha ~= 0) then region:SetAlpha(0) end
end
local function HoldFill(region, alpha)
	F.Call(HoldFillNow, region, alpha)
end

-- ours shown with the game's region (the game hides its fill at 0: a texture at width 0 would
-- show at its full size)
local function SyncFillShownNow(region)
	local refs = fillRefs[region]
	if not (refs and refs.region == region) then return end
	local shown = refs.ours and region:IsShown() and true or false
	refs.fill:SetShown(shown)
	refs.gloss:SetShown(shown)
end
local function SyncFillShown(region)
	F.Call(SyncFillShownNow, region)
end

-- ours (true) or the game's (false) fill on show
local function Stand(refs, ours)
	refs.ours = ours
	local region = refs.region
	if not region then
		refs.fill:Hide()
		refs.gloss:Hide()
		return
	end
	holdFill[region] = ours or nil
	region:SetAlpha(ours and 0 or 1)
	SyncFillShown(region)
end

-- Our rounded fill and its highlight line on owner (layer, sublevel: under the bar's texts and
-- rim); placed over a game fill region with Bars.RoundFillOn, painted with Bars.PaintRoundFill.
function Bars.RoundFill(owner, layer, sublevel)
	layer, sublevel = layer or "ARTWORK", sublevel or 1
	local fill = Skin.Sliced(owner, "fill", layer, sublevel)
	fill:Hide()
	local gloss = owner:CreateTexture(nil, layer, nil, sublevel + 1)
	gloss:SetColorTexture(1, 1, 1, Bars.BAR_GLOSS)
	gloss:SetHeight(1)
	gloss:SetPoint("TOPLEFT", fill, "TOPLEFT", 3, -1)
	gloss:SetPoint("TOPRIGHT", fill, "TOPRIGHT", -3, -1)
	gloss:Hide()
	return {fill = fill, gloss = gloss}
end

-- Ours over region: the game's fill now (a StatusBar's fill texture, a progress bar's Fill),
-- held at alpha 0 under it. Ours takes its rect by anchors, so the bar's value is never read
-- (it may be secret); a reversed fill comes along. Again after the game may have made a new one.
function Bars.RoundFillOn(refs, region)
	local old = refs.region
	if old and old ~= region then
		holdFill[old] = nil
		old:SetAlpha(1)
	end
	if not F.IsFrame(region) then
		refs.region = nil
		Stand(refs, false)
		return
	end
	refs.region = region
	fillRefs[region] = refs
	if not followed[region] then
		followed[region] = true
		hooksecurefunc(region, "SetAlpha", HoldFill)
		for _, method in ipairs({"Show", "Hide", "SetShown"}) do
			if type(region[method]) == "function" then hooksecurefunc(region, method, SyncFillShown) end
		end
	end
	refs.fill:ClearAllPoints()
	refs.fill:SetAllPoints(region)
	Stand(refs, not refs.secret) -- (a secret colour last: the game's stays)
end

-- the game's fill back and ours hidden (a state the game draws itself: the empowered cast)
function Bars.RoundFillOff(refs)
	Stand(refs, false)
end

-- Our fill in (r, g, b) with the soft gradient, painted again only when the colour changes. A
-- secret colour is never handled: the game's fill shows (flat, in its colour) until a readable one.
function Bars.PaintRoundFill(refs, r, g, b)
	if F.IsSecret(r) or F.IsSecret(g) or F.IsSecret(b) or type(r) ~= "number" then
		refs.r, refs.secret = nil, true
		if refs.region then Stand(refs, false) end
		return
	end
	refs.secret = false
	if refs.region and not refs.ours then Stand(refs, true) end
	if refs.r == r and refs.g == g and refs.b == b then return end
	refs.r, refs.g, refs.b = r, g, b
	Bars.GradientFill(refs.fill, r, g, b, Bars.BAR_LIFT, Bars.BAR_DIM)
end

-- A thin spark of ours on the right end of a game fill region (shown by the caller).
function Bars.FillSpark(owner, region, sublevel)
	local spark = owner:CreateTexture(nil, "OVERLAY", nil, sublevel or 6)
	spark:SetColorTexture(T.RGBA("accent", Bars.SPARK_ALPHA))
	spark:SetWidth(Bars.SPARK_WIDTH)
	spark:SetPoint("TOP", region, "TOPRIGHT", 0, 0)
	spark:SetPoint("BOTTOM", region, "BOTTOMRIGHT", 0, 0)
	spark:Hide()
	return spark
end


-- A bar's track: our dark rounded box (opaque: it hides the game's art) and its soft gold rim
-- (every bar's, the same colour), region's rect grown by outX at the sides and outY (default
-- outX) at the top and bottom. The rim on rimLayer / rimSublevel (default OVERLAY 7: over the
-- fill; a bar with texts over the fill passes a lower one). Returns track, rim.
function Bars.Track(owner, region, outX, outY, rimLayer, rimSublevel)
	outY = outY or outX
	local track = Skin.Sliced(owner, "fill", "BACKGROUND", -8, "track")
	local rim = Skin.Sliced(owner, "rim", rimLayer or "OVERLAY", rimSublevel or 7, "rimSoft")
	for _, texture in ipairs({track, rim}) do
		texture:SetPoint("TOPLEFT", region, "TOPLEFT", -outX, outY)
		texture:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", outX, -outY)
	end
	return track, rim
end
