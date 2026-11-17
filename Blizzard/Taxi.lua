--[[
	ForeverUI - Taxi: the flight master's map in our look (see Blizzard/Core.lua for the rules)

	The window like ours: our shadow, the dark body with its gradient and thin gold rim, the title
	in our font, our close button, a soft rim around the map. The flight points as our painted
	wings (Map/Media/Pins/flight_*, the world map's): the player's faction's wing where a flight
	can go, inside a cyan ring where the player stands, a grey one where no flight goes (red
	while the mouse is on it, as the game's), a small dimmed one for a distant point the game
	shows along a route; a gold ring under the mouse. The routes in cyan.
	What everything does stays the game's.

	What this client's code is (Blizzard_UIPanels_Game, Shared/TaxiFrame.xml / .lua, loaded at
	startup; the old continents' map, FlightMapFrame is not this):
	  * TaxiFrame (BasicFrameTemplateWithInset, 590 x 608: its frame art and title bar as textures
	    of its own, InsetBg (the map: SetTaxiMap on every show), TitleText, CloseButton)
	  * TaxiRouteMap over InsetBg; TaxiButton1..n (TaxiButtonTemplate, 16 x 16, made by
	    TaxiFrame_OnShow as needed): placed, given their file (SetNormalTexture: green current,
	    white reachable / unreachable, a nub for distant) and their highlight's alpha on every
	    show; the unreachable one's file turned red by TaxiNodeOnButtonEnter and back by
	    TaxiNodeOnButtonLeave; distant ones shown and hidden along the route under the mouse
	  * TaxiRoute1..n (textures of TaxiRouteMap, made as needed, drawn by DrawLine from
	    TaxiNodeOnButtonEnter and DrawOneHopLines)

	Taint: as every skin, only looks: our textures are made on the game's frames but kept in
	Kit.parts and this file's weak table, never a field on a game frame; art is faded with
	alpha 0, faded again after each call of the game's that sets it (followed: TaxiFrame's
	OnShow through HookScript, as its XML binds TaxiFrame_OnShow by value; the globals
	TaxiNodeOnButtonEnter / Leave and DrawOneHopLines, called by name); the routes get our
	vertex colour. Geometry: the flight buttons' size (16 -> BUTTON: an easier click; the game
	only places them), the map's draw sublevel when it sat under our body. None of these frames
	is protected (TakeTaxiNode is not). The first pass waits for the end of combat.
--]]

local _, F = ...
local T = F.Theme
local Kit = F.SkinKit
local IsFrame, Fade, Sliced = Kit.IsFrame, Kit.Fade, Kit.Sliced

F.AddStrings({
	OPT_SKIN_TAXI = "Flight map in ForeverUI's look",
	OPT_SKIN_TAXI_TIP = "The flight master's map like ForeverUI's windows: dark body and gold rim, the flight points as ForeverUI's wings (your faction's where you can fly, a ring where you are), the routes in cyan.",
	TAXI_NO_ROUTE = "No route from this flight master",
}, {
	OPT_SKIN_TAXI = "Mapa de voo no visual do ForeverUI",
	OPT_SKIN_TAXI_TIP = "O mapa do mestre de voo como as janelas do ForeverUI: fundo escuro e borda dourada, os pontos de voo com as asas do ForeverUI (a da sua facção onde dá para voar, um anel onde você está), as rotas em ciano.",
	TAXI_NO_ROUTE = "Sem rota a partir deste mestre de voo",
})

local Taxi = {}
local parts = Kit.parts
local window -- TaxiFrame
local dressed = false
local icons = setmetatable({}, {__mode = "k"}) -- flight button -> {icon, ring, hover}

local PINS = F.media .. "Map\\Media\\Pins\\"
local BUTTON = 20 -- a flight button's click area (the game's: 16)
local WING, WING_DISTANT, WING_CURRENT = 22, 15, 20 -- our wing's size by kind
local RING = 30 -- the cyan ring around the current point, the gold one under the mouse
local DISTANT_ALPHA = 0.75
local MAP_RIM = 1 -- the soft rim around the map, past its edges

-- the faction's wing (the player's: the only flights a flight master offers)
local function FactionWing()
	local faction = UnitFactionGroup("player")
	if faction == "Alliance" then return PINS .. "flight_alliance" end
	if faction == "Horde" then return PINS .. "flight_horde" end
	return PINS .. "flight_neutral"
end


--[[ Window ]]--

-- every texture of the window's own (frame and title bar art) faded but the map; the map kept
-- over our body (a sublevel above our fill when it sat at or under it)
local function DressFrame()
	local map = window.InsetBg
	for _, region in ipairs({window:GetRegions()}) do
		if region ~= map and region:IsObjectType("Texture") then region:SetAlpha(0) end
	end
	local shadow = window:CreateTexture(nil, "BACKGROUND", nil, -8)
	shadow:SetTexture(T.Texture("shadow"))
	Kit.Slice(shadow, T.slice.shadow)
	shadow:SetPoint("TOPLEFT", -T.shadowSpread, T.shadowSpread)
	shadow:SetPoint("BOTTOMRIGHT", T.shadowSpread, -T.shadowSpread)
	shadow:SetVertexColor(T.RGBA("shadow", 0.9))
	local fill = Sliced(window, "fill", "BACKGROUND", -7)
	fill:SetAllPoints(window)
	local top, bottom = T.color.windowTop, T.color.window
	if fill.SetGradient and CreateColor then
		fill:SetGradient("VERTICAL", CreateColor(bottom[1], bottom[2], bottom[3], bottom[4]),
			CreateColor(top[1], top[2], top[3], top[4]))
	else
		fill:SetVertexColor(bottom[1], bottom[2], bottom[3], bottom[4])
	end
	Sliced(window, "rim", "BORDER", 1, "rim"):SetAllPoints(window)
	if IsFrame(map) then
		local layer, sublevel = map:GetDrawLayer()
		if layer == "BACKGROUND" and type(sublevel) == "number" and sublevel <= -7 then
			map:SetDrawLayer("BACKGROUND", -6)
		end
		Kit.Around(Sliced(window, "rim", "BORDER", 0, "edge"), map, MAP_RIM)
	end
	Kit.Title(window, {text = window.TitleText})
	Kit.TitleButton(window.CloseButton, Kit.TITLE_RIGHT, "close")
	parts[window] = fill
end


--[[ Flight points ]]--

-- A flight button: made BUTTON big, our wing over its (faded) file, our cyan ring for the
-- current point, our gold ring under the mouse (HIGHLIGHT) over its (faded) highlight.
local function DressButton(button)
	if icons[button] then return icons[button] end
	button:SetSize(BUTTON, BUTTON)
	local ring = button:CreateTexture(nil, "BACKGROUND")
	ring:SetTexture(T.Texture("ring"))
	ring:SetSize(RING, RING)
	ring:SetPoint("CENTER")
	ring:SetVertexColor(T.RGBA("accent"))
	ring:Hide()
	local icon = button:CreateTexture(nil, "ARTWORK")
	icon:SetPoint("CENTER")
	local hover = button:CreateTexture(nil, "HIGHLIGHT")
	hover:SetTexture(T.Texture("ring"))
	hover:SetSize(RING, RING)
	hover:SetPoint("CENTER")
	hover:SetVertexColor(T.RGBA("gold"))
	local refs = {icon = icon, ring = ring, hover = hover}
	icons[button] = refs
	return refs
end

-- our wing by the point's kind; hovered: the mouse is on it (an unreachable point turns red,
-- as the game's own file does)
local function PaintButton(button, hovered)
	local refs = DressButton(button)
	Fade(button:GetNormalTexture()) -- (set again by the game on every show, enter and leave)
	Fade(button:GetHighlightTexture()) -- (its alpha set again on every show)
	local kind = TaxiNodeGetType(button:GetID())
	local icon, size, file, alpha = refs.icon, WING, FactionWing(), 1
	icon:SetVertexColor(1, 1, 1, 1)
	if kind == "CURRENT" then
		size = WING_CURRENT
	elseif kind == "UNREACHABLE" then
		file = PINS .. "flight_unknown"
		if hovered then icon:SetVertexColor(T.RGBA("danger")) end
	elseif kind == "DISTANT" then
		size, alpha = WING_DISTANT, DISTANT_ALPHA
	end
	icon:SetTexture(file)
	icon:SetSize(size, size)
	icon:SetAlpha(alpha)
	refs.ring:SetShown(kind == "CURRENT")
	refs.hover:SetAlpha(kind == "REACHABLE" and 1 or 0) -- (the game lights only these)
end

-- the routes the game drew, in our accent
local function PaintRoutes()
	local i = 1
	local line = _G.TaxiRoute1
	while IsFrame(line) do
		line:SetDesaturated(true)
		line:SetVertexColor(T.RGBA("accent"))
		i = i + 1
		line = _G["TaxiRoute" .. i]
	end
end

local function PaintAll()
	if not (IsFrame(window) and window:IsShown()) then return end
	local count = NumTaxiNodes() or 0
	for i = 1, count do
		local button = _G["TaxiButton" .. i]
		if IsFrame(button) then F.Call(PaintButton, button, button:IsMouseOver()) end
	end
	PaintRoutes()
end

-- Every point painted when the map opens, and again a frame later: the game sets its buttons'
-- files in its OnShow, and an opening that ran before ours (or a file set after it) left the
-- game's white icon on a point until the mouse passed over it.
local function PaintOpened()
	F.Call(PaintAll)
	C_Timer.After(0, function() F.Call(PaintAll) end)
end


--[[ Setup ]]--

local function Setup()
	if dressed then return end
	window = _G.TaxiFrame
	-- not the frames we know: nothing is touched
	if not (IsFrame(window) and IsFrame(window.InsetBg) and type(_G.TaxiNodeOnButtonEnter) == "function"
		and type(TaxiNodeGetType) == "function" and type(NumTaxiNodes) == "function") then
		return
	end
	if Kit.MustWait(window) then -- (only a protected window waits out combat: Kit.MustWait)
		F:RegisterEventOnce("PLAYER_REGEN_ENABLED", function() F.Call(Setup) end)
		return
	end
	dressed = true

	F.Call(DressFrame)
	-- (after the game's own OnShow: the buttons are made, placed and given their files there)
	window:HookScript("OnShow", PaintOpened)
	F:RegisterEvent("TAXIMAP_OPENED", PaintOpened)
	hooksecurefunc("TaxiNodeOnButtonEnter", function(button)
		if IsFrame(button) then
			F.Call(PaintButton, button, true)
			-- a grey point: say why (the game's tooltip only names it)
			if TaxiNodeGetType(button:GetID()) == "UNREACHABLE" and GameTooltip:IsOwned(button) then
				GameTooltip:AddLine(F.L.TAXI_NO_ROUTE, T.RGBA("textMuted"))
				GameTooltip:Show()
			end
		end
		F.Call(PaintRoutes)
	end)
	if type(_G.TaxiNodeOnButtonLeave) == "function" then
		hooksecurefunc("TaxiNodeOnButtonLeave", function(button)
			if IsFrame(button) then F.Call(PaintButton, button, false) end
		end)
	end
	if type(_G.DrawOneHopLines) == "function" then
		hooksecurefunc("DrawOneHopLines", function() F.Call(PaintRoutes) end)
	end
	if window:IsShown() then PaintOpened() end
end

function Taxi.Apply()
	F.Call(Setup) -- (Setup waits out combat itself when it must)
end

F.Skins:Register("taxi", Taxi)
