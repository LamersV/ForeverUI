--[[
	ForeverUI - StatusBars: the experience / reputation bars in our look (see Blizzard/Core.lua for the rules)

	Each of the game's two bar containers (the long bars above the action bars) is covered by a
	bar of ours, drawn over everything the game puts there: a dark rounded track with a thin
	neutral rim, a rounded fill with a soft vertical gradient and a faint highlight line along
	its top (experience purple, blue while rested, reputation in its standing's colour as the
	game picks it), the rested band as a soft blue glass past the fill and the quest XP bands in
	gold (rounded like the fill, from the bar's left under it: the fill's round end lies on
	them, theirs shows past it), faint hairline segment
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

	Quest XP (the skins page's statusbarQuestXP): on the experience bar, past the fill, a gold
	band with the XP of the quests ready to hand in and a fainter one after it with the XP of the
	other quests of the log (Hub/Quests.lua's ReadyXP), each cut at the end of the level. Again
	after each change of the log or of the XP (the next frame: the Hub reads the log first) and
	with the fill.

	Also here, with or without this look: the reputation bar's tooltip (the watched faction's
	standing, progress, what the next standing needs, this session's gain), hooked with
	HookScript on the game's reputation bars.
--]]

local _, F = ...
local T = F.Theme
local Safe = F.SkinKit.Safe -- (hooks on hot paths)
local Kit = F.SkinKit

F.AddStrings({
	OPT_SKIN_STATUSBARS = "Experience and reputation bars in ForeverUI's look",
	OPT_SKIN_STATUSBARS_TIP = "Dark rounded track with a thin rim, a rounded fill with a soft gradient (experience in purple, blue while rested, reputation in its standing's colour) and the theme's font. Which bars show and where stay the game's.",
	OPT_SKIN_STATUSBAR_TICKS = "Faint segment marks on the bars",
	OPT_SKIN_STATUSBAR_QUESTXP = "Quest XP on the experience bar",
	OPT_SKIN_STATUSBAR_QUESTXP_TIP = "Past the fill, a gold band with the XP of the quests ready to hand in, and a fainter one with the XP of the other quests in your log.",
}, {
	OPT_SKIN_STATUSBARS = "Barras de experiência e reputação no visual do ForeverUI",
	OPT_SKIN_STATUSBARS_TIP = "Trilho escuro arredondado com filete fino, preenchimento arredondado com degradê suave (experiência em roxo, azul quando descansado, reputação na cor do nível) e a fonte do tema. Quais barras aparecem e onde continuam como no jogo.",
	OPT_SKIN_STATUSBAR_TICKS = "Marcas suaves de segmento nas barras",
	OPT_SKIN_STATUSBAR_QUESTXP = "XP das missões na barra de experiência",
	OPT_SKIN_STATUSBAR_QUESTXP_TIP = "Depois do preenchimento, uma faixa dourada com a XP das missões prontas para entregar e outra mais fraca com a XP das outras missões do registro.",
})

local INSET = 2 -- the fill, the band and the marks inside the track (clear of its rim)
local TOP_LIFT, BOTTOM_DIM = 0.12, 0.3 -- the fill's gradient: toward white at the top, darker at the bottom
local MUTE = 0.78 -- the fill's colours toned down (quiet under the action bars)
local GLOSS_ALPHA = 0.1 -- the highlight line along the fill's top
local TICK_ALPHA = 0.10 -- the segment marks (white hairlines) when shown
local RESTED_ALPHA = 0.3 -- the rested band past the fill
-- the quest XP bands: ready to hand in (over the log's band where both are: about 0.6 there), the
-- rest of the log
local READY_ALPHA, LOG_ALPHA = 0.5, 0.22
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
local questXP = true -- the quest XP bands (statusbarQuestXP)


--[[ Pieces ]]--


local Sliced = Kit.Sliced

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

local function PaintFill(fill, colour)
	Kit.GradientFill(fill, colour[1] * MUTE, colour[2] * MUTE, colour[3] * MUTE, TOP_LIFT, BOTTOM_DIM)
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

-- The quest XP bands of the experience bar: past the fill's end, the ready quests' XP and then
-- the rest of the log's, as shares of the level, cut at its end. Each band runs from the bar's
-- left to its own end, rounded like the fill and under it (the ready one over the log's).
local function IsExperience(bar)
	local kinds = _G.StatusTrackingBarInfo and _G.StatusTrackingBarInfo.BarsEnum
	return bar ~= nil and type(kinds) == "table" and bar.barIndex ~= nil and bar.barIndex == kinds.Experience
end

-- a band from the clip's left to x, shown when it reaches at least a pixel past from (the fill's end)
local function PlaceBand(texture, from, x)
	if x - from < 1 then
		texture:Hide()
		return
	end
	texture:SetWidth(x)
	texture:Show()
end

local function SizeQuests(cover)
	local quests = F.Hub and F.Hub.Quests
	local width = cover.clip:GetWidth()
	local current, max = Number(UnitXP("player")), Number(UnitXPMax("player"))
	if not (questXP and quests and IsExperience(cover.bar) and current and max and max > 0
		and type(width) == "number" and width > 0) then
		cover.questReady:Hide()
		cover.questLog:Hide()
		return
	end
	local readyXP, _, logXP = quests:ReadyXP()
	local left = math.max(max - current, 0)
	local ready = math.min(readyXP or 0, left)
	local log = math.min(logXP or 0, left - ready)
	local fillEnd = width * math.min(current / max, 1)
	local readyEnd = fillEnd + width * ready / max
	PlaceBand(cover.questReady, fillEnd, readyEnd)
	PlaceBand(cover.questLog, readyEnd, readyEnd + width * log / max)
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
	F.Call(SizeQuests, cover)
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
	hooksecurefunc(statusBar, "SetValue", Safe(OnValue))
	hooksecurefunc(statusBar, "SetMinMaxValues", Safe(OnValue))
	if type(statusBar.SetBarTexture) == "function" then
		hooksecurefunc(statusBar, "SetBarTexture", function()
			if cover.bar == bar then F.Call(Refresh, cover) end
		end)
	end
	local text = bar.OverlayFrame and bar.OverlayFrame.Text
	if type(text) == "table" and text.SetText and not hooked[text] then
		hooked[text] = true
		local function OnText()
			if cover.bar == bar then SyncText(cover) end
		end
		hooksecurefunc(text, "SetText", Safe(OnText))
		hooksecurefunc(text, "Show", Safe(OnText))
		hooksecurefunc(text, "Hide", Safe(OnText))
	end
	-- the bar shown (SetShownBar: Hide / Show) and the rested band shown or not
	local function Again() Refresh(cover) end
	if type(bar.Show) == "function" then
		hooksecurefunc(bar, "Show", Safe(Again))
		hooksecurefunc(bar, "Hide", Safe(Again))
	end
	local band = bar.ExhaustionLevelFillBar
	if type(band) == "table" and type(band.Show) == "function" then
		hooksecurefunc(band, "Show", Safe(Again))
		hooksecurefunc(band, "Hide", Safe(Again))
		if type(band.SetShown) == "function" then hooksecurefunc(band, "SetShown", Safe(Again)) end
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
	track:SetVertexColor(T.RGBA("track")) -- (opaque: it hides the game's art)
	local rim = Sliced(cover, "rim", "BORDER", 0)
	rim:SetAllPoints(cover)
	rim:SetVertexColor(T.RGBA("rimSoft")) -- (every bar's rim: Theme/Bars.lua)

	-- the clip inside the rim: the band, the fill, its highlight, the marks
	local clip = CreateFrame("Frame", nil, cover)
	clip:SetPoint("TOPLEFT", cover, "TOPLEFT", INSET, -INSET)
	clip:SetPoint("BOTTOMRIGHT", cover, "BOTTOMRIGHT", -INSET, INSET)
	clip:SetClipsChildren(true)
	cover.clip = clip
	-- the bands under the fill, each from the clip's left and rounded like it (its round end then
	-- lies on them, and theirs shows past it): the rested band, the log's quest XP over it, the
	-- ready quests' XP over that
	local band = Sliced(clip, "fill", "ARTWORK", -1)
	band:SetVertexColor(COLOURS.rested[1], COLOURS.rested[2], COLOURS.rested[3], RESTED_ALPHA)
	band:Hide()
	cover.band = band
	local gold = T.color.gold
	for key, spec in pairs({questLog = {LOG_ALPHA, 0}, questReady = {READY_ALPHA, 1}}) do
		local quest = Sliced(clip, "fill", "ARTWORK", spec[2])
		quest:SetPoint("TOPLEFT", clip, "TOPLEFT")
		quest:SetPoint("BOTTOMLEFT", clip, "BOTTOMLEFT")
		quest:SetVertexColor(gold[1], gold[2], gold[3], spec[1])
		quest:Hide()
		cover[key] = quest
	end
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
	-- the theme's font with a full shadow and no outline (T.SharpText: an outline at this size
	-- smeared into blurry glyphs), on whole screen pixels
	T.SharpText(text, BODY_FONT, TEXT_SIZE)
	text:SetTextColor(0.9, 0.9, 0.9, 1)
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
	-- the quest XP bands: the next frame, once the Hub marked its sum to be read again
	local function Quests()
		for _, cover in pairs(covers) do F.Call(SizeQuests, cover) end
	end
	local function Later() F:NextFrame("statusbars-quests", Quests) end
	F:RegisterEvent("QUEST_LOG_UPDATE", Later)
	F:RegisterEvent("PLAYER_XP_UPDATE", Later)
end


--[[ The reputation bar's tooltip (with or without this look) ]]--

-- Under the mouse, the watched faction: its standing in the standing's colour, the progress
-- in it and what the next one needs, renown or a friendship's rank where it has them, the
-- paragon count, what this session gained, at war, and its description. The game's own
-- OnEnter only shows the bar's text (and the paragon reward's tooltip, left as it is). Hooked
-- with HookScript on each container's reputation bar; nothing of the game's is changed.

F.AddStrings({
	REP_TIP_PROGRESS = "%s / %s  (%d%%)",
	REP_TIP_NEXT = "%s more to %s",
	REP_TIP_MAX = "Highest standing",
	REP_TIP_SESSION = "This session: %s",
	REP_TIP_AT_WAR = "At war",
	REP_TIP_RENOWN = "Renown %d",
	REP_TIP_PARAGON = "Paragon: %s / %s",
	REP_TIP_PARAGON_REWARD = "A reward is waiting",
	REP_TIP_ACCOUNT = "Shared by your characters",
}, {
	REP_TIP_PROGRESS = "%s / %s  (%d%%)",
	REP_TIP_NEXT = "Faltam %s para %s",
	REP_TIP_MAX = "Nível mais alto",
	REP_TIP_SESSION = "Nesta sessão: %s",
	REP_TIP_AT_WAR = "Em guerra",
	REP_TIP_RENOWN = "Renome %d",
	REP_TIP_PARAGON = "Paragão: %s / %s",
	REP_TIP_PARAGON_REWARD = "Há uma recompensa esperando",
	REP_TIP_ACCOUNT = "Compartilhada pelos seus personagens",
})

local sessionStart = {} -- faction id -> its standing when first seen this session

local function Watched()
	local reputation = _G.C_Reputation
	local data = reputation and reputation.GetWatchedFactionData and reputation.GetWatchedFactionData()
	if type(data) ~= "table" or not data.factionID or data.factionID == 0 then return nil end
	return data
end

local function NoteStart()
	local data = Watched()
	if data and sessionStart[data.factionID] == nil and type(data.currentStanding) == "number" then
		sessionStart[data.factionID] = data.currentStanding
	end
end

local function Grouped(value)
	return BreakUpLargeNumbers and BreakUpLargeNumbers(value) or tostring(value)
end

-- A standing's name (the player's gender) and its colour.
local function Standing(reaction)
	local text = _G.GetText and _G.GetText("FACTION_STANDING_LABEL" .. reaction, UnitSex("player"))
	local colours = _G.FACTION_BAR_COLORS
	local colour = type(colours) == "table" and colours[reaction]
	return text or tostring(reaction), colour
end

local function Calls(api, name, ...)
	local func = api and api[name]
	if type(func) ~= "function" then return nil end
	return func(...)
end

-- a line in a theme colour (AddLine's fifth argument wraps: T.RGBA's alpha must not land there)
local function Line(text, token, wrap)
	local r, g, b = T.RGBA(token)
	GameTooltip:AddLine(text, r, g, b, wrap and true or false)
end

local function AddProgress(value, max)
	if not (max and max > 0) then return end
	local percent = math.floor(value / max * 100)
	Line(F.L.REP_TIP_PROGRESS:format(Grouped(value), Grouped(max), percent), "text")
end

local function ShowRepTooltip(bar)
	if GameTooltip:IsOwned(bar) then return end -- (the game's own: a paragon reward)
	local data = Watched()
	if not data then return end
	local id = data.factionID
	local reputation, gossip, major = _G.C_Reputation, _G.C_GossipInfo, _G.C_MajorFactions
	local L = F.L
	GameTooltip:SetOwner(bar, "ANCHOR_TOP")
	GameTooltip:SetText(data.name or "", T.RGBA("title"))
	if data.isAccountWide then Line(L.REP_TIP_ACCOUNT, "textMuted") end

	local friend = Calls(gossip, "GetFriendshipReputation", id)
	if Calls(reputation, "IsMajorFaction", id) then
		local info = Calls(major, "GetMajorFactionData", id)
		if type(info) == "table" then
			Line(L.REP_TIP_RENOWN:format(info.renownLevel or 0), "accent")
			AddProgress(info.renownReputationEarned or 0, info.renownLevelThreshold)
		end
	elseif type(friend) == "table" and (friend.friendshipFactionID or 0) > 0 then
		Line(friend.reaction or "", "success")
		if friend.nextThreshold then
			AddProgress((friend.standing or 0) - (friend.reactionThreshold or 0),
				friend.nextThreshold - (friend.reactionThreshold or 0))
		else
			Line(L.REP_TIP_MAX, "textMuted")
		end
	else
		local reaction = data.reaction or 0
		local text, colour = Standing(reaction)
		if colour then
			GameTooltip:AddLine(text, colour.r, colour.g, colour.b)
		else
			Line(text, "text")
		end
		local top = _G.MAX_REPUTATION_REACTION or 8
		local low, high = data.currentReactionThreshold or 0, data.nextReactionThreshold or 0
		local value, max = (data.currentStanding or 0) - low, high - low
		if reaction >= top then
			Line(L.REP_TIP_MAX, "textMuted")
		else
			AddProgress(value, max)
			if max > value then
				local nextText = Standing(reaction + 1)
				Line(L.REP_TIP_NEXT:format(Grouped(max - value), nextText), "textMuted")
			end
		end
	end

	if Calls(reputation, "IsFactionParagonForCurrentPlayer", id) then
		local current, threshold, _, pending = Calls(reputation, "GetFactionParagonInfo", id)
		if current and threshold and threshold > 0 then
			Line(L.REP_TIP_PARAGON:format(Grouped(current % threshold), Grouped(threshold)), "accent")
			if pending then Line(L.REP_TIP_PARAGON_REWARD, "gold") end
		end
	end

	local start = sessionStart[id]
	local gained = start and type(data.currentStanding) == "number" and data.currentStanding - start or 0
	if gained ~= 0 then
		Line(L.REP_TIP_SESSION:format((gained > 0 and "+" or "") .. Grouped(gained)), gained > 0 and "success" or "danger")
	end
	if data.atWarWith then Line(L.REP_TIP_AT_WAR, "danger") end
	if type(data.description) == "string" and data.description ~= "" then
		GameTooltip:AddLine(" ")
		Line(data.description, "textMuted", true)
	end
	GameTooltip:Show()
end

local function HideRepTooltip(bar)
	if GameTooltip:IsOwned(bar) then GameTooltip:Hide() end
end

local function HookReputationBars()
	local kinds = _G.StatusTrackingBarInfo and _G.StatusTrackingBarInfo.BarsEnum
	local index = type(kinds) == "table" and kinds.Reputation
	if not index then return end
	local manager = _G.StatusTrackingBarManager
	local list = manager and type(manager.barContainers) == "table" and manager.barContainers
		or {_G.MainStatusTrackingBarContainer, _G.SecondaryStatusTrackingBarContainer}
	for _, container in pairs(list) do
		local bar = type(container) == "table" and type(container.bars) == "table" and container.bars[index]
		if F.IsFrame(bar) and bar.HookScript then
			bar:HookScript("OnEnter", Safe(ShowRepTooltip))
			bar:HookScript("OnLeave", Safe(HideRepTooltip))
		end
	end
end

F:RegisterEventOnce("PLAYER_LOGIN", function()
	F.Call(HookReputationBars)
	NoteStart()
end)
F:RegisterEvent("UPDATE_FACTION", NoteStart)

--[[ Module ]]--

function StatusBars.Apply(_, db)
	tickAlpha = db.statusbarTicks and TICK_ALPHA or 0
	questXP = db.statusbarQuestXP and true or false
	if InCombatLockdown() then
		F:RegisterEventOnce("PLAYER_REGEN_ENABLED", DressAll) -- (a reload in combat)
	else
		DressAll()
	end
end

-- statusbarTicks changed (live): the marks faded or shown now.
function StatusBars.Refresh(_, db)
	tickAlpha = db.statusbarTicks and TICK_ALPHA or 0
	questXP = db.statusbarQuestXP and true or false
	for _, cover in pairs(covers) do
		for _, tick in ipairs(cover.ticks) do tick:SetAlpha(tickAlpha) end
		F.Call(SizeQuests, cover)
	end
end

F.Skins:Register("statusbars", StatusBars, {section = "hud",
	defaults = {
		statusbarTicks = true, -- faint segment marks on the bars (live)
		statusbarQuestXP = true, -- the quest XP bands on the experience bar (live)
	},
	options = function(P, row, Skins)
		P:Check{"statusbarTicks", F.L.OPT_SKIN_STATUSBAR_TICKS, parent = row,
			disabled = function() return not Skins.applied.statusbars end, -- (live once dressed)
			apply = function() Skins:Refresh("statusbars") end}
		P:Check{"statusbarQuestXP", F.L.OPT_SKIN_STATUSBAR_QUESTXP, tip = F.L.OPT_SKIN_STATUSBAR_QUESTXP_TIP,
			parent = row, disabled = function() return not Skins.applied.statusbars end,
			apply = function() Skins:Refresh("statusbars") end}
	end})
