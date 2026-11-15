--[[
	ForeverUI - StatusBars: the experience / reputation bars in our look (see Blizzard/Core.lua for the rules)

	The game's status tracking bars (the long bars above the action bars) get our box: a dark
	rounded fill with the thin soft gold rim, the game's frame, background and segment art
	faded, a flat fill in our colours (experience purple, blue while rested, reputation in its
	standing's colour as the game picks it), the rested band as a soft blue glass past the fill,
	and the text in the theme's font. Which bars show, where, how wide, the animations (gain
	flare, level-up flash, fades) and the tooltips stay the game's.

	What the game does with these bars (Blizzard_StatusTrackingBar, read from this client's
	files: Shared/StatusTrackingBar.lua, Shared/StatusTrackingManager.lua,
	Mainline/StatusTrackingManagerOverrides.lua, Mainline/StatusTrackingBar.xml,
	Mainline/StatusTrackingBarTemplate.xml, Shared/ExpBar.lua, Mainline/ExpBarOverrides.lua,
	Mainline/ExpBar.xml, Shared/ReputationBar.lua, Mainline/ReputationBarOverrides.lua,
	Camelot/StatusTrackingBarConstants.lua; and Blizzard_FrameXMLBase/GradualAnimatedStatusBar):
	  * StatusTrackingBarManager holds two containers, MainStatusTrackingBarContainer and
	    SecondaryStatusTrackingBarContainer (StatusTrackingBarManager.barContainers); each
	    container makes ALL its bars in its OnLoad (InitializeBars: reputation, honor,
	    artifact, experience, azerite, house favour; container.bars, keyed by the bar's index)
	    and only shows / hides them later, so one pass at login reaches every bar
	  * a container's frame art is its BarFrameTexture ("UI-HUD-ExperienceBar-Frame",
	    OVERLAY); no code touches it after the XML, so alpha 0 holds
	  * the segment marks are frames from the container's HorizontalDividersPool
	    (StatusBarDividerTemplate, texture BarDividerTexture, 3 x 10, LEFT at container width /
	    segments * i, i = 1 .. segments - 1), released and acquired again by
	    container:UpdateDividers(numSegments) on every layout change (CheckForLayoutChange); it
	    is followed (hooksecurefunc on each container) to fade them again and lay out ours
	  * each bar is a frame with a StatusBar child (GradualAnimatedStatusBarTemplate), whose
	    Background texture ("UI-HUD-ExperienceBar-Background") is never touched by code: alpha 0
	    holds. The fill is the StatusBar's own texture, set by statusBar:SetBarTexture(atlas,
	    defer) -> SetStatusBarTexture(atlas) (the experience bar on every rest-state change,
	    the reputation bar on every update, deferred to the next level and applied later by
	    ApplyPendingTextures, which calls SetBarTexture again without defer). SetBarTexture is
	    followed (hooksecurefunc on each StatusBar): after a real change our fill takes our
	    colour for that atlas (an atlas we do not know: the atlas itself, untinted), and the
	    game's fill texture goes to alpha 0 again. Its value comes from SetMinMaxValues /
	    SetValue (GradualAnimatedStatusBar: every step of the gain animation too), both
	    followed (hooksecurefunc on each StatusBar) to size our fill
	  * the experience bar's rested band is ExhaustionLevelFillBar (ARTWORK -1 on the bar,
	    11 px tall at the bottom of the 14 px bar): shown / hidden and sized by
	    ExhaustionTick:UpdateTickPosition only. It goes to alpha 0 and a band of ours (on the
	    bar, full height, from the bar's left edge to the band's right edge) follows it:
	    UpdateTickPosition is followed (hooksecurefunc on the tick) to show ours when the
	    game's is shown; so are the tick's OnEvent (HookScript: a restricted / trial account at
	    its cap hides the game's band there and stops listening, without UpdateTickPosition)
	    and SetBarTexture, and ours stays hidden at such a cap. The tick's pip (its Normal / Highlight textures) goes to alpha 0; the
	    tick still shows the rested tooltip under the mouse
	  * the text is bar.OverlayFrame.Text (TextStatusBarText): the game only sets its text and
	    shows / hides it (xpBarText, mouse over); its font is never set by code
	  * the honor / artifact / azerite / house favour bars come from files marked
	    "AllowLoadGameType mainline": they get the same box and a flat fill too (honor orange,
	    the others gold: their atlas is "...-Fill-Honor" / "...-Fill-ArtifactPower"). They set
	    their atlas once, in OnLoad, before our hook: when the texture cannot tell its atlas,
	    the first paint takes it from the bar's kind (bar.barIndex, read only)

	Where our pieces sit: the box (fill BACKGROUND -8 on the bar frame, rim OVERLAY 7 on the
	StatusBar, under the text, which is on the OverlayFrame, MEDIUM strata) reaches OUTSET px
	past the bar, inside the container. Inside it a clipping frame of ours (at the StatusBar's
	level), INSET_X / INSET_Y px in from the bar's edges so nothing crosses the box's rounded
	ends or its rim, holds the rested band (ARTWORK 1), our flat fill (ARTWORK 2, its width
	from the StatusBar's value) and our segment marks (OVERLAY: the game's at alpha 0, ours
	at the same places, cut by the clip at the top and bottom).

	Taint: our textures are made on the bars but kept in our own weak tables (no field is
	written on a bar, a StatusBar or a container); hooks are hooksecurefunc only (each
	container's UpdateDividers, each StatusBar's SetBarTexture, SetMinMaxValues and SetValue,
	the experience tick's UpdateTickPosition) and one HookScript (the experience tick's OnEvent); nothing of the game's is shown, hidden, moved, sized or scripted, and
	only our own band is shown / hidden. The pass waits for the end of combat when the game
	loads in combat. The pet experience bar of the stable (PetExpBar) is not dressed.
--]]

local _, F = ...
local T = F.Theme

F.AddStrings({
	OPT_SKIN_STATUSBARS = "Experience and reputation bars in ForeverUI's look",
	OPT_SKIN_STATUSBARS_TIP = "Dark rounded box with a thin rim, a clean fill (experience in purple, blue while rested, reputation in its standing's colour) and the theme's font. Which bars show and where stay the game's.",
	OPT_SKIN_STATUSBAR_TICKS = "Faint segment marks on the bars",
}, {
	OPT_SKIN_STATUSBARS = "Barras de experiência e reputação no visual do ForeverUI",
	OPT_SKIN_STATUSBARS_TIP = "Caixa escura arredondada com filete fino, preenchimento limpo (experiência em roxo, azul quando descansado, reputação na cor do nível) e a fonte do tema. Quais barras aparecem e onde continuam como no jogo.",
	OPT_SKIN_STATUSBAR_TICKS = "Marcas suaves de segmento nas barras",
})

local SLICE = T.slice.box
local OUTSET = 2 -- our box reaches this far past the bar (the container leaves 1-2 px around it)
-- the clip of the fill, the band and the marks, in from the bar's edges: the box (bar + 2 px,
-- 14 px tall) squeezes its 8 px corners to a radius of ~5 px, so a full-height fill crossed
-- the rounded ends; 3 + 2 px in from the ends and 1 + 2 px in from the top / bottom clears
-- the corner's curve and the 1.5 px rim
local INSET_X, INSET_Y = 3, 1
local TICK_WIDTH = 3 -- the game's divider (StatusBarDividerTemplate)
local TICK_ATLAS = "ui-hud-experiencebar-divider"
local BAR_TEXTURE = "Interface\\Buttons\\WHITE8x8" -- the flat fill (as UI.ProgressBar)
local TICK_ALPHA = 0.3 -- the segment marks when shown
local RESTED_ALPHA = 0.35 -- the rested band past the fill
local BODY_FONT = T.font.Body:GetFont()

-- Fill colours by the game's atlas ("UI-HUD-ExperienceBar-Fill-<name>"): data colours like the
-- class colours, so they live here and not in the theme's tokens.
local COLOURS = {
	experience = {0.60, 0.36, 0.92}, -- purple
	rested = {0.25, 0.56, 0.98}, -- blue (the game's rested fill)
	red = {0.82, 0.27, 0.24}, -- hated, hostile
	orange = {0.90, 0.52, 0.20}, -- unfriendly
	yellow = {0.93, 0.78, 0.24}, -- neutral
	green = {0.33, 0.74, 0.36}, -- friendly and up
	blue = {0.25, 0.56, 0.98}, -- renown / paragon (the game's blue reputation fill)
	honor = {0.90, 0.40, 0.22},
	power = {0.90, 0.76, 0.42}, -- artifact / azerite power
}

local StatusBars = {}
local containers = setmetatable({}, {__mode = "k"}) -- container -> number of segments (dressed)
local bars = setmetatable({}, {__mode = "k"}) -- bar -> {box, rim, clip, fill, ticks}
local fills = setmetatable({}, {__mode = "k"}) -- the game's StatusBar -> our fill texture
local bands = setmetatable({}, {__mode = "k"}) -- experience tick -> {band, fillBar}
local ticks = setmetatable({}, {__mode = "k"}) -- the experience bar's StatusBar -> its tick
local tickAlpha = TICK_ALPHA


--[[ Pieces ]]--

local function Slice(texture)
	if texture.SetTextureSliceMargins then
		texture:SetTextureSliceMargins(SLICE, SLICE, SLICE, SLICE)
		if Enum.UITextureSliceMode then
			texture:SetTextureSliceMode(Enum.UITextureSliceMode.Stretched)
		end
		return true
	end
end

-- A theme texture made on owner, nine-sliced, OUTSET past anchor's edges.
local function SlicedTexture(owner, anchor, file, layer, sublevel)
	local texture = owner:CreateTexture(nil, layer, nil, sublevel)
	texture:SetTexture(T.Texture(file))
	if not Slice(texture) and file == "fill" then
		texture:SetColorTexture(1, 1, 1, 1) -- (no nine-slice on this client: square corners)
	end
	texture:SetPoint("TOPLEFT", anchor, "TOPLEFT", -OUTSET, OUTSET)
	texture:SetPoint("BOTTOMRIGHT", anchor, "BOTTOMRIGHT", OUTSET, -OUTSET)
	return texture
end

-- Our colour for one of the game's fill atlases, or nil when we do not know it.
local function ColourOf(atlas)
	if type(atlas) ~= "string" then return end
	local name = atlas:lower():match("fill%-(.+)$")
	if not name then return end
	if name == "experience" or name == "rested" then return COLOURS[name] end
	local standing = name:match("faction%-(%a+)$")
	if standing then return COLOURS[standing] end
	if name:find("honor", 1, true) then return COLOURS.honor end
	if name:find("artifact", 1, true) or name:find("azerite", 1, true) then return COLOURS.power end
end

-- The atlas a bar's code gives its fill, by the bar's kind, when the texture cannot tell: the
-- honor, artifact, azerite and house favour bars set theirs once in OnLoad, before our hook
-- (Mainline/HonorBar.lua, ArtifactBar.lua, AzeriteBar.lua, HouseFavorBar.lua); the experience
-- bar's follows the rest state (ExhaustionTickMixin:UpdateExhaustionColor); the reputation bar
-- sets its own on every update, so it needs none.
local function KnownAtlas(bar)
	local info = _G.StatusTrackingBarInfo
	local kinds = info and info.BarsEnum
	local index = bar.barIndex
	if type(kinds) ~= "table" or index == nil then return end
	if index == kinds.Honor then return "UI-HUD-ExperienceBar-Fill-Honor" end
	if index == kinds.Artifact or index == kinds.Azerite or index == kinds.HouseFavor then
		return "UI-HUD-ExperienceBar-Fill-ArtifactPower"
	end
	if index == kinds.Experience and type(_G.GetRestState) == "function" then
		local state = _G.GetRestState()
		if state == 1 then return "UI-HUD-ExperienceBar-Fill-Rested" end
		if state == 2 then return "UI-HUD-ExperienceBar-Fill-Experience" end
	end
end

-- The game's fill out of sight (our fill stands for it).
local function HideGameFill(statusBar)
	local texture = statusBar:GetStatusBarTexture()
	if texture then texture:SetAlpha(0) end
end

-- Our fill: the flat texture in our colour, or the game's atlas untinted when unknown.
local function PaintFill(statusBar, atlas)
	local fill = fills[statusBar]
	if not fill then return end
	local colour = ColourOf(atlas)
	if colour then
		fill:SetTexture(BAR_TEXTURE)
		fill:SetVertexColor(colour[1], colour[2], colour[3], 1)
	elseif type(atlas) == "string" then
		fill:SetAtlas(atlas)
		fill:SetVertexColor(1, 1, 1, 1)
	else -- (nothing to tell the kind by: our gold)
		fill:SetTexture(BAR_TEXTURE)
		fill:SetVertexColor(COLOURS.power[1], COLOURS.power[2], COLOURS.power[3], 1)
	end
	HideGameFill(statusBar)
end

-- Our fill as wide as the game's would be (the clip cuts it at both ends).
local function SizeFill(statusBar)
	local fill = fills[statusBar]
	if not fill then return end
	local low, high = statusBar:GetMinMaxValues()
	local value, width = statusBar:GetValue(), statusBar:GetWidth()
	local share = 0
	if type(low) == "number" and type(high) == "number" and type(value) == "number" and high > low then
		share = math.min(math.max((value - low) / (high - low), 0), 1)
	end
	if share <= 0 or type(width) ~= "number" or width <= 0 then
		fill:Hide()
	else
		fill:SetWidth(width * share)
		fill:Show()
	end
end

-- The game's segment marks out of sight (ours are drawn in each bar's clip); how many.
local function FadeDividers(container)
	local pool = container.HorizontalDividersPool
	if type(pool) ~= "table" or type(pool.EnumerateActive) ~= "function" then return 0 end
	local count = 0
	for divider in pool:EnumerateActive() do
		local texture = type(divider) == "table" and divider.BarDividerTexture
		if texture then texture:SetAlpha(0) end
		count = count + 1
	end
	return count
end

-- Our marks on one bar where the game puts its own (container width / segments * i), in the
-- bar's clip: only between the ends, never past the rounded box.
local function LayoutTicks(container, refs)
	local segments = containers[container] or 0
	local width = container:GetWidth()
	local step = (segments > 1 and type(width) == "number" and width > 0) and width / segments or 0
	local used = 0
	if step > 0 then
		for i = 1, segments - 1 do
			used = i
			local tick = refs.ticks[i]
			if not tick then
				tick = refs.clip:CreateTexture(nil, "OVERLAY")
				if C_Texture.GetAtlasInfo(TICK_ATLAS) then
					tick:SetAtlas(TICK_ATLAS, false)
				else
					tick:SetColorTexture(1, 1, 1, 0.5)
				end
				refs.ticks[i] = tick
			end
			tick:ClearAllPoints()
			tick:SetPoint("TOPLEFT", container, "TOPLEFT", step * i, 0)
			tick:SetPoint("BOTTOMRIGHT", container, "BOTTOMLEFT", step * i + TICK_WIDTH, 0)
			tick:SetAlpha(tickAlpha)
			tick:Show()
		end
	end
	for i = used + 1, #refs.ticks do refs.ticks[i]:Hide() end
end

local function LayoutContainerTicks(container)
	if type(container.bars) ~= "table" then return end
	for _, bar in pairs(container.bars) do
		local refs = bars[bar]
		if refs then LayoutTicks(container, refs) end
	end
end


--[[ Hooks ]]--

-- true at a restricted (trial) account's level cap: the tick's OnEvent then hides the game's
-- band itself and stops listening (ExhaustionTickMixin:OnEvent, Shared/ExpBar.lua)
local function Restricted()
	local IsRestricted, RestrictedData = _G.IsRestrictedAccount, _G.GetRestrictedAccountData
	if type(IsRestricted) ~= "function" or type(RestrictedData) ~= "function" or not IsRestricted() then return false end
	local level = RestrictedData()
	return type(level) == "number" and UnitLevel("player") >= level
end

-- Our band shown only while the game's is, never at a restricted account's cap; runs after
-- tick:UpdateTickPosition() and after the tick's OnEvent.
local function SyncBand(tick)
	local refs = bands[tick]
	if refs then refs.band:SetShown(refs.fillBar:IsShown() and not Restricted()) end
end

-- after statusBar:SetBarTexture(atlas, deferUntilNextLevel); a deferred one comes back later
-- through ApplyPendingTextures (without defer)
local function AfterBarTexture(statusBar, atlas, defer)
	local tick = ticks[statusBar]
	if tick then SyncBand(tick) end
	if defer then return end
	PaintFill(statusBar, atlas)
end

-- after container:UpdateDividers(numSegments)
local function AfterDividers(container, numSegments)
	if not containers[container] then return end
	FadeDividers(container)
	containers[container] = type(numSegments) == "number" and numSegments or 0
	LayoutContainerTicks(container)
end


--[[ Bars ]]--

-- The experience bar's rested band (see the header).
local function DressRested(bar, statusBar, clip)
	local fillBar, tick = bar.ExhaustionLevelFillBar, bar.ExhaustionTick
	if type(fillBar) ~= "table" or type(tick) ~= "table" or type(tick.UpdateTickPosition) ~= "function" then return end
	local band = clip:CreateTexture(nil, "ARTWORK", nil, 1) -- (under our fill; cut by the clip)
	band:SetTexture(BAR_TEXTURE)
	local c = COLOURS.rested
	band:SetVertexColor(c[1], c[2], c[3], RESTED_ALPHA)
	band:SetPoint("TOPLEFT", statusBar, "TOPLEFT")
	band:SetPoint("BOTTOMRIGHT", fillBar, "BOTTOMRIGHT")
	fillBar:SetAlpha(0)
	local normal, highlight = tick.GetNormalTexture and tick:GetNormalTexture(), tick.GetHighlightTexture and tick:GetHighlightTexture()
	if normal then normal:SetAlpha(0) end
	if highlight then highlight:SetAlpha(0) end
	bands[tick] = {band = band, fillBar = fillBar}
	ticks[statusBar] = tick
	SyncBand(tick)
	hooksecurefunc(tick, "UpdateTickPosition", SyncBand)
	tick:HookScript("OnEvent", SyncBand) -- (the restricted-account path skips UpdateTickPosition)
end

-- The bar's text in the theme's font, at the game's size, outlined (it sits on the fill).
local function ThemeFont(text)
	if type(text) ~= "table" or not text.GetFont then return end
	local _, size = text:GetFont()
	if type(size) ~= "number" or size <= 0 then return end
	text:SetFont(BODY_FONT, size, "OUTLINE")
	text:SetTextColor(T.RGBA("text"))
end

local function DressBar(bar)
	if bars[bar] or type(bar) ~= "table" or type(bar.CreateTexture) ~= "function" then return end
	local statusBar = bar.StatusBar
	if type(statusBar) ~= "table" or type(statusBar.SetStatusBarTexture) ~= "function" then return end

	local box = SlicedTexture(bar, statusBar, "fill", "BACKGROUND", -8)
	box:SetVertexColor(T.RGBA("control"))
	local rim = SlicedTexture(statusBar, statusBar, "rim", "OVERLAY", 7)
	rim:SetVertexColor(T.RGBA("rimSoft"))
	if statusBar.Background then statusBar.Background:SetAlpha(0) end

	-- the clip (ours) inside the box, and our fill in it from the bar's left edge
	local clip = CreateFrame("Frame", nil, bar)
	clip:SetPoint("TOPLEFT", statusBar, "TOPLEFT", INSET_X, -INSET_Y)
	clip:SetPoint("BOTTOMRIGHT", statusBar, "BOTTOMRIGHT", -INSET_X, INSET_Y)
	clip:SetFrameLevel(statusBar:GetFrameLevel())
	clip:SetClipsChildren(true)
	local fill = clip:CreateTexture(nil, "ARTWORK", nil, 2)
	fill:SetTexture(BAR_TEXTURE)
	fill:SetPoint("TOPLEFT", statusBar, "TOPLEFT")
	fill:SetPoint("BOTTOMLEFT", statusBar, "BOTTOMLEFT")
	fill:Hide()
	fills[statusBar] = fill
	bars[bar] = {box = box, rim = rim, clip = clip, fill = fill, ticks = {}}
	clip:SetScript("OnSizeChanged", function() SizeFill(statusBar) end) -- (our own frame)

	-- the fill now (when the game has set its atlas already) and after every change
	local texture = statusBar:GetStatusBarTexture()
	local atlas = texture and texture.GetAtlas and texture:GetAtlas() or KnownAtlas(bar)
	PaintFill(statusBar, atlas)
	SizeFill(statusBar)
	if type(statusBar.SetBarTexture) == "function" then
		hooksecurefunc(statusBar, "SetBarTexture", AfterBarTexture)
	end
	hooksecurefunc(statusBar, "SetMinMaxValues", SizeFill)
	hooksecurefunc(statusBar, "SetValue", SizeFill)

	DressRested(bar, statusBar, clip)
	ThemeFont(bar.OverlayFrame and bar.OverlayFrame.Text)
end

local function DressContainer(container)
	if containers[container] or type(container) ~= "table" or type(container.CreateTexture) ~= "function" then return end
	if container.BarFrameTexture then container.BarFrameTexture:SetAlpha(0) end
	local active = FadeDividers(container)
	containers[container] = active > 0 and active + 1 or 0
	if type(container.UpdateDividers) == "function" then
		hooksecurefunc(container, "UpdateDividers", AfterDividers)
	end
	if type(container.bars) == "table" then
		for _, bar in pairs(container.bars) do F.Call(DressBar, bar) end
	end
	LayoutContainerTicks(container)
end

local function DressAll()
	local manager = _G.StatusTrackingBarManager
	local list = manager and type(manager.barContainers) == "table" and manager.barContainers
		or {_G.MainStatusTrackingBarContainer, _G.SecondaryStatusTrackingBarContainer}
	for _, container in pairs(list) do F.Call(DressContainer, container) end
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
	for _, refs in pairs(bars) do
		for _, tick in ipairs(refs.ticks) do tick:SetAlpha(tickAlpha) end
	end
end

F.Skins:Register("statusbars", StatusBars)
