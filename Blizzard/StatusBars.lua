--[[
	ForeverUI - StatusBars: the experience / reputation bars in our look (see Blizzard/Core.lua for the rules)

	Each of the game's two bar containers (the long bars above the action bars) is covered by a
	bar of ours, drawn over everything the game puts there: a dark rounded track with a thin
	neutral rim, a rounded fill with a soft vertical gradient and a faint highlight line along
	its top (experience purple, blue while rested, reputation in its standing's colour as the
	game picks it), the rested band as a soft blue glass past the fill, faint hairline segment
	marks (the skins page's statusbarTicks) and the text in the theme's font, always shown
	(the current value and what the next level needs). Which bar shows,
	where, how wide, the fades and the tooltips stay the game's: ours only reads them.

	Why a cover and not the game's bar repainted: the game's art (the container's frame, the
	bar's background, the segment dividers from a frame pool, the fill atlas and its gain
	animation) has many owners and timings; fading each piece left some of it showing. Our bar
	is opaque and ten frame levels above the container (its dividers and bars are its
	children; the bars are in the LOW strata anyway), so whatever the game draws there is
	hidden under it; the game's frame art and background still go to alpha 0 so nothing shows
	past our rounded corners.

	What the game does with these bars (Blizzard_StatusTrackingBar, this client's files:
	Mainline/StatusTrackingBar.xml, Mainline/StatusTrackingBarTemplate.xml,
	Mainline/StatusTrackingManagerOverrides.lua, Shared/StatusTrackingManager.lua,
	Camelot/StatusTrackingBarConstants.lua, Mainline/ExpBar.xml):
	  * StatusTrackingBarManager (strata MEDIUM) holds MainStatusTrackingBarContainer and
	    SecondaryStatusTrackingBarContainer (barContainers); each makes all its bars in OnLoad
	    (InitializeBars: container.bars by index) and shows one at a time (SetShownBar: Hide /
	    Show); the container itself fades in and out (alpha animations): our cover is its
	    child, so it fades with it
	  * a bar (StatusTrackingBarTemplate, fixed strata LOW) holds a StatusBar (value from
	    SetMinMaxValues / SetValue, every step of the gain animation too; its fill an atlas set
	    by SetBarTexture: "UI-HUD-ExperienceBar-Fill-<kind>") and an OverlayFrame (strata
	    MEDIUM) with Text (TextStatusBarText: text set, shown / hidden by the game). The
	    dividers are frames of the container's HorizontalDividersPool (UpdateDividers: container
	    width / segments * i). The experience bar's rested band is ExhaustionLevelFillBar (from
	    its bar's left, shown / sized by the tick); ExhaustionTick (a Button, strata MEDIUM)
	    shows the rested tooltip
	  * our cover takes no mouse: the bars' and the tick's tooltips work through it. The game's
	    text is under it: ours shows its text all the time (hooksecurefunc on the
	    font string's SetText / Show / Hide)
	  * what we follow: each bar's Show / Hide (the bar shown), its StatusBar's values and fill
	    atlas, the rested band's Show / Hide (its width follows by anchor), UPDATE_EXHAUSTION and
	    PLAYER_UPDATE_RESTING (the rest state's colour); a light check every few seconds while
	    shown stays as a safety net (the fill is painted again only when its colour changes)

	Taint: our frames and textures are our own (kept in weak tables, no field written on the
	game's frames); hooks are hooksecurefunc only (each StatusBar's SetValue, SetMinMaxValues
	and SetBarTexture, each text's SetText / Show / Hide); nothing of the game's is shown,
	hidden, moved, sized or scripted. The pass waits for the end of combat when the game loads
	in combat. The stable's pet experience bar is not dressed.
--]]

local _, F = ...
local T = F.Theme

F.AddStrings({
	OPT_SKIN_STATUSBARS = "Experience and reputation bars in ForeverUI's look",
	OPT_SKIN_STATUSBARS_TIP = "Dark rounded track with a thin rim, a rounded fill with a soft gradient (experience in purple, blue while rested, reputation in its standing's colour) and the theme's font. Which bars show and where stay the game's.",
	OPT_SKIN_STATUSBAR_TICKS = "Faint segment marks on the bars",
}, {
	OPT_SKIN_STATUSBARS = "Barras de experiência e reputação no visual do ForeverUI",
	OPT_SKIN_STATUSBARS_TIP = "Trilho escuro arredondado com filete fino, preenchimento arredondado com degradê suave (experiência em roxo, azul quando descansado, reputação na cor do nível) e a fonte do tema. Quais barras aparecem e onde continuam como no jogo.",
	OPT_SKIN_STATUSBAR_TICKS = "Marcas suaves de segmento nas barras",
})

local SLICE = T.slice.box
local WHITE = "Interface\\Buttons\\WHITE8x8"
local INSET = 2 -- the fill, the band and the marks inside the track (clear of its rim)
local TOP_LIFT, BOTTOM_DIM = 0.12, 0.3 -- the fill's gradient: toward white at the top, darker at the bottom
local MUTE = 0.78 -- the fill's colours toned down (quiet under the action bars)
local GLOSS_ALPHA = 0.1 -- the highlight line along the fill's top
local TICK_ALPHA = 0.10 -- the segment marks (white hairlines) when shown
local RESTED_ALPHA = 0.3 -- the rested band past the fill
local TRACK = {0.045, 0.048, 0.056} -- the track (opaque: it hides the game's art)
local CHECK_EVERY = 3 -- seconds: the safety net's check (everything is followed by hooks and events)
local SEGMENTS = 20 -- when the game's count cannot be read (Camelot: STATUS_BAR_NUM_SEGMENTS)
local TEXT_SIZE = 11
local BODY_FONT = T.font.Body:GetFont()

-- Fill colours by the game's atlas ("UI-HUD-ExperienceBar-Fill-<name>"): data colours like the
-- class colours, so they live here and not in the theme's tokens.
local COLOURS = {
	experience = {0.58, 0.36, 0.95}, -- purple
	rested = {0.27, 0.58, 1.00}, -- blue (the game's rested fill)
	red = {0.85, 0.28, 0.25}, -- hated, hostile
	orange = {0.92, 0.54, 0.22}, -- unfriendly
	yellow = {0.95, 0.80, 0.26}, -- neutral
	green = {0.32, 0.78, 0.36}, -- friendly and up
	blue = {0.27, 0.58, 1.00}, -- renown / paragon
	honor = {0.92, 0.42, 0.22},
	power = {0.92, 0.78, 0.42}, -- artifact / azerite power, and anything unknown
}

local StatusBars = {}
local covers = setmetatable({}, {__mode = "k"}) -- container -> our cover
local hooked = setmetatable({}, {__mode = "k"}) -- a game's StatusBar / text -> true
local tickAlpha = TICK_ALPHA


--[[ Pieces ]]--

local function Slice(texture)
	if texture.SetTextureSliceMargins then
		texture:SetTextureSliceMargins(SLICE, SLICE, SLICE, SLICE)
		if Enum.UITextureSliceMode then texture:SetTextureSliceMode(Enum.UITextureSliceMode.Stretched) end
		return true
	end
end

local function Sliced(frame, file, layer, sublevel)
	local texture = frame:CreateTexture(nil, layer, nil, sublevel)
	texture:SetTexture(T.Texture(file))
	if not Slice(texture) and file == "fill" then texture:SetTexture(WHITE) end
	return texture
end

local function Number(value)
	if type(value) ~= "number" or (F.IsSecret and F.IsSecret(value)) then return nil end
	return value
end

-- Our colour for one of the game's fill atlases, or nil.
local function ColourOf(atlas)
	local name = type(atlas) == "string" and atlas:lower():match("fill%-(.+)$")
	if not name then return end
	if name == "experience" or name == "rested" then return COLOURS[name] end
	local standing = name:match("faction%-(%a+)$")
	if standing then return COLOURS[standing] end
	if name:find("honor", 1, true) then return COLOURS.honor end
	if name:find("artifact", 1, true) or name:find("azerite", 1, true) then return COLOURS.power end
end

-- The colour of a bar: its fill's atlas, else its kind (the honor / artifact / azerite / house
-- favour bars set their atlas once, before we can read it; the experience bar's follows the
-- rest state).
local function BarColour(bar)
	local texture = bar.StatusBar:GetStatusBarTexture()
	local colour = ColourOf(texture and texture.GetAtlas and texture:GetAtlas())
	if colour then return colour end
	local kinds = _G.StatusTrackingBarInfo and _G.StatusTrackingBarInfo.BarsEnum
	local index = bar.barIndex
	if type(kinds) == "table" and index ~= nil then
		if index == kinds.Experience then
			local rested = type(_G.GetRestState) == "function" and _G.GetRestState() == 1
			return rested and COLOURS.rested or COLOURS.experience
		end
		if index == kinds.Honor then return COLOURS.honor end
	end
	return COLOURS.power
end

local function Lift(c) return math.min(c + (1 - c) * TOP_LIFT, 1) end

local function PaintFill(fill, colour)
	local r, g, b = colour[1] * MUTE, colour[2] * MUTE, colour[3] * MUTE
	local dim = 1 - BOTTOM_DIM
	if fill.SetGradient and CreateColor then
		fill:SetGradient("VERTICAL", CreateColor(r * dim, g * dim, b * dim, 1), CreateColor(Lift(r), Lift(g), Lift(b), 1))
	else
		fill:SetVertexColor(r, g, b, 1)
	end
end


--[[ The cover ]]--

-- the bar the container shows now, or nil
local function ShownBar(container)
	if type(container.bars) ~= "table" then return end
	for _, bar in pairs(container.bars) do
		if type(bar) == "table" and bar.IsShown and bar:IsShown() and type(bar.StatusBar) == "table" then return bar end
	end
end

-- Our marks where the game puts its dividers (width / segments * i), inside the clip.
local function LayoutTicks(cover)
	local container = cover.container
	local segments = type(container.GetExpectedSegments) == "function" and Number(container:GetExpectedSegments())
		or Number(_G.STATUS_BAR_NUM_SEGMENTS) or SEGMENTS
	local width = cover.clip:GetWidth()
	local used = 0
	if segments > 1 and type(width) == "number" and width > 0 then
		local step = width / segments
		for i = 1, segments - 1 do
			used = i
			local tick = cover.ticks[i]
			if not tick then
				tick = cover.clip:CreateTexture(nil, "ARTWORK", nil, 4)
				tick:SetColorTexture(1, 1, 1, 1)
				tick:SetWidth(1)
				cover.ticks[i] = tick
			end
			local x = math.floor(step * i + 0.5)
			tick:ClearAllPoints()
			tick:SetPoint("TOP", cover.clip, "TOPLEFT", x, 0)
			tick:SetPoint("BOTTOM", cover.clip, "BOTTOMLEFT", x, 0)
			tick:SetAlpha(tickAlpha)
			tick:Show()
		end
	end
	for i = used + 1, #cover.ticks do cover.ticks[i]:Hide() end
end

-- The fill: the shown bar's value as a share of the clip.
local function SizeFill(cover)
	local bar = cover.bar
	local share = 0
	if bar then
		local low, high = bar.StatusBar:GetMinMaxValues()
		local value = bar.StatusBar:GetValue()
		low, high, value = Number(low), Number(high), Number(value)
		if low and high and value and high > low then share = math.min(math.max((value - low) / (high - low), 0), 1) end
	end
	local width = cover.clip:GetWidth()
	if share <= 0 or type(width) ~= "number" or width <= 0 then
		cover.fill:Hide()
		cover.gloss:Hide()
		return
	end
	cover.fill:SetWidth(math.max(width * share, 2))
	cover.fill:Show()
	cover.gloss:SetShown(width * share > 8)
end

-- The rested band: from the clip's left to the game's band's right, while the game shows it.
local function SyncBand(cover)
	local band, bar = cover.band, cover.bar
	local source = bar and bar.ExhaustionLevelFillBar
	local width = type(source) == "table" and source.GetWidth and Number(source:GetWidth())
	if width and width > 0 and source:IsShown() then
		band:ClearAllPoints()
		band:SetPoint("TOPLEFT", cover.clip, "TOPLEFT")
		band:SetPoint("BOTTOMLEFT", cover.clip, "BOTTOMLEFT")
		band:SetPoint("RIGHT", source, "RIGHT")
		band:Show()
	else
		band:Hide()
	end
end

local function Whole(n)
	n = math.floor(n + 0.5)
	return BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n)
end

-- "value / needed" of the shown bar (from its StatusBar), or nil
local function ValueText(bar)
	local low, high = bar.StatusBar:GetMinMaxValues()
	local value = bar.StatusBar:GetValue()
	low, high, value = Number(low), Number(high), Number(value)
	if not (low and high and value and high > low) then return end
	return Whole(value - low) .. " / " .. Whole(high - low)
end

-- Our text, always shown: the game's own text (it keeps it up to date even while hidden: the
-- name and value of a reputation, the experience), else the bar's "value / needed".
local function SyncText(cover)
	local bar = cover.bar
	local source = bar and bar.OverlayFrame and bar.OverlayFrame.Text
	local text = type(source) == "table" and source.GetText and source:GetText()
	if not (type(text) == "string" and (F.IsSecret and F.IsSecret(text) or text ~= "")) then
		text = bar and ValueText(bar)
	end
	if text then
		cover.text:SetText(text) -- (SetText takes whatever the game's holds)
		cover.text:Show()
	else
		cover.text:Hide()
	end
end

local function Refresh(cover)
	cover.bar = ShownBar(cover.container)
	if cover.bar then
		local colour = BarColour(cover.bar)
		if colour ~= cover.colour then
			cover.colour = colour
			PaintFill(cover.fill, colour)
		end
	end
	SizeFill(cover)
	SyncBand(cover)
	SyncText(cover)
end

-- the hooks of one bar: its value, its fill's atlas, its text
local function HookBar(cover, bar)
	local statusBar = bar.StatusBar
	if type(statusBar) ~= "table" or hooked[statusBar] then return end
	hooked[statusBar] = true
	local function OnValue()
		if cover.bar == bar then SizeFill(cover) end
	end
	hooksecurefunc(statusBar, "SetValue", OnValue)
	hooksecurefunc(statusBar, "SetMinMaxValues", OnValue)
	if type(statusBar.SetBarTexture) == "function" then
		hooksecurefunc(statusBar, "SetBarTexture", function()
			if cover.bar == bar then Refresh(cover) end
		end)
	end
	local text = bar.OverlayFrame and bar.OverlayFrame.Text
	if type(text) == "table" and text.SetText and not hooked[text] then
		hooked[text] = true
		local function OnText()
			if cover.bar == bar then SyncText(cover) end
		end
		hooksecurefunc(text, "SetText", OnText)
		hooksecurefunc(text, "Show", OnText)
		hooksecurefunc(text, "Hide", OnText)
	end
	-- the bar shown (SetShownBar: Hide / Show) and the rested band shown or not
	local function Again() Refresh(cover) end
	if type(bar.Show) == "function" then
		hooksecurefunc(bar, "Show", Again)
		hooksecurefunc(bar, "Hide", Again)
	end
	local band = bar.ExhaustionLevelFillBar
	if type(band) == "table" and type(band.Show) == "function" then
		hooksecurefunc(band, "Show", Again)
		hooksecurefunc(band, "Hide", Again)
		if type(band.SetShown) == "function" then hooksecurefunc(band, "SetShown", Again) end
	end
	-- the game's art out of sight past our rounded corners (no code sets this alpha)
	if statusBar.Background then statusBar.Background:SetAlpha(0) end
end

local function Cover(container)
	if covers[container] or type(container) ~= "table" or type(container.CreateTexture) ~= "function" then return end
	if container.BarFrameTexture then container.BarFrameTexture:SetAlpha(0) end

	local cover = CreateFrame("Frame", nil, container)
	cover:SetAllPoints(container)
	cover:SetFrameLevel(container:GetFrameLevel() + 10) -- (over the dividers and the bars)
	cover:EnableMouse(false)
	cover.container = container
	cover.ticks = {}

	-- the track: opaque, rounded, a thin neutral rim
	local track = Sliced(cover, "fill", "BACKGROUND", 0)
	track:SetAllPoints(cover)
	track:SetVertexColor(TRACK[1], TRACK[2], TRACK[3], 1)
	local rim = Sliced(cover, "rim", "BORDER", 0)
	rim:SetAllPoints(cover)
	rim:SetVertexColor(T.RGBA("edgeHover"))

	-- the clip inside the rim: the band, the fill, its highlight, the marks
	local clip = CreateFrame("Frame", nil, cover)
	clip:SetPoint("TOPLEFT", cover, "TOPLEFT", INSET, -INSET)
	clip:SetPoint("BOTTOMRIGHT", cover, "BOTTOMRIGHT", -INSET, INSET)
	clip:SetClipsChildren(true)
	cover.clip = clip
	local band = clip:CreateTexture(nil, "ARTWORK", nil, 1)
	band:SetTexture(WHITE)
	band:SetVertexColor(COLOURS.rested[1], COLOURS.rested[2], COLOURS.rested[3], RESTED_ALPHA)
	band:Hide()
	cover.band = band
	local fill = Sliced(clip, "fill", "ARTWORK", 2)
	fill:SetPoint("TOPLEFT", clip, "TOPLEFT")
	fill:SetPoint("BOTTOMLEFT", clip, "BOTTOMLEFT")
	fill:Hide()
	cover.fill = fill
	local gloss = clip:CreateTexture(nil, "ARTWORK", nil, 3)
	gloss:SetColorTexture(1, 1, 1, GLOSS_ALPHA)
	gloss:SetHeight(1)
	gloss:SetPoint("TOPLEFT", fill, "TOPLEFT", 3, -1)
	gloss:SetPoint("TOPRIGHT", fill, "TOPRIGHT", -3, -1)
	gloss:Hide()
	cover.gloss = gloss

	-- the text, over everything of ours: on its own frame above the clip (a child frame draws over
	-- its parent's layers, so text on the cover itself went under the fill)
	local top = CreateFrame("Frame", nil, cover)
	top:SetAllPoints(cover)
	top:SetFrameLevel(clip:GetFrameLevel() + 2)
	local text = top:CreateFontString(nil, "OVERLAY")
	-- the theme's font with a full shadow and no outline (as the unit frames: an outline at this
	-- size smeared into blurry glyphs), on whole screen pixels
	text:SetFont(BODY_FONT, TEXT_SIZE, "")
	text:SetTextColor(0.9, 0.9, 0.9, 1)
	text:SetShadowColor(0, 0, 0, 1)
	text:SetShadowOffset(1, -1)
	if text.SetSnapToPixelGrid then text:SetSnapToPixelGrid(true) end
	text:SetPoint("CENTER", cover, "CENTER", 0, 0.5)
	text:SetWordWrap(false)
	text:Hide()
	cover.text = text

	covers[container] = cover
	if type(container.bars) == "table" then
		for _, bar in pairs(container.bars) do
			if type(bar) == "table" then F.Call(HookBar, cover, bar) end
		end
	end
	-- (our own frames) a new size: the marks and the fill again; while shown, a light check every
	-- few seconds in case something changed without a call we follow
	clip:SetScript("OnSizeChanged", function()
		LayoutTicks(cover)
		SizeFill(cover)
	end)
	local elapsed = 0
	cover:SetScript("OnUpdate", function(_, delta)
		elapsed = elapsed + delta
		if elapsed < CHECK_EVERY then return end
		elapsed = 0
		Refresh(cover)
	end)
	LayoutTicks(cover)
	Refresh(cover)
end

local function RefreshAll()
	for _, cover in pairs(covers) do F.Call(Refresh, cover) end
end

local function DressAll()
	local manager = _G.StatusTrackingBarManager
	local list = manager and type(manager.barContainers) == "table" and manager.barContainers
		or {_G.MainStatusTrackingBarContainer, _G.SecondaryStatusTrackingBarContainer}
	for _, container in pairs(list) do F.Call(Cover, container) end
	-- the rest state: the experience bar's colour and its rested band
	F:RegisterEvent("UPDATE_EXHAUSTION", RefreshAll)
	F:RegisterEvent("PLAYER_UPDATE_RESTING", RefreshAll)
end


--[[ Module ]]--

function StatusBars.Apply(_, db)
	tickAlpha = db.statusbarTicks and TICK_ALPHA or 0
	if InCombatLockdown() then
		F:RegisterEventOnce("PLAYER_REGEN_ENABLED", DressAll) -- (a reload in combat)
	else
		DressAll()
	end
end

-- statusbarTicks changed (live): the marks faded or shown now.
function StatusBars.Refresh(_, db)
	tickAlpha = db.statusbarTicks and TICK_ALPHA or 0
	for _, cover in pairs(covers) do
		for _, tick in ipairs(cover.ticks) do tick:SetAlpha(tickAlpha) end
	end
end

F.Skins:Register("statusbars", StatusBars)
