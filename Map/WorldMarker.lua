--[[
	ForeverMap: the destination in the world (our /way, a click on a pin of the map or the minimap).

	The waypoint is the game's own (Waypoint.lua: the C_Map user waypoint, super tracked). For what
	it tracks the game keeps a frame over the 3D world (C_Navigation.GetFrame(): the client moves it
	every frame, and clamps it to the screen's edge when the place is out of sight). Its own marker
	on that frame (SuperTrackedFrame, Blizzard_QuestNavigation) is said not to show in WoW Forever
	(the target's state Invalid: alpha 0; not checked by us, /foui map destino shows what the game
	says). Ours follows the frame, in the look of the maps'
	destination (our cyan ring), with the place's name and how far it is:
	  * far: the ring, the name and the distance;
	  * near (NEAR yards): a ripple goes out of the ring, the distance in the accent;
	  * arrived (ARRIVE yards, or the game's NAVIGATION_DESTINATION_REACHED): a check and "Arrived"
	    for HOLD seconds, then it fades away; it comes back once you are LEAVE yards off;
	  * out of sight (the frame clamped, or off the screen): at the screen's edge toward the place,
	    with an arrow, the distance only.
	It takes no mouse (clicks reach the world). While ours shows, the game's marker is set aside:
	moved under a hidden frame of ours (no field written on it, no Show or Hide called on it), and
	given back to UIParent after. Only in the open world: inside an instance the minimap's engine
	is stopped (Minimap\Core.lua) and nothing shows. Moved by that engine (one reading of the
	position a frame) only while a destination is shown.
	Option "worldMarker" (Map page). /foui map destino: what the game says about its frame.
--]]

local _, F = ...
local ns = F.Map
local T = F.Theme
local Skin = T.Skin

F.AddStrings({
	OPT_WORLD_MARKER = "Destination in the world",
	OPT_WORLD_MARKER_TIP = "The waypoint (/way, or a click on a pin of the map or the minimap) marked in the 3D world: a ring with the place's name and how far it is, and an arrow at the screen's edge while it is out of sight. Not inside dungeons.",
	WMARK_DISTANCE = "%d yd",
	WMARK_ARRIVED = "Arrived",
}, {
	OPT_WORLD_MARKER = "Destino no mundo",
	OPT_WORLD_MARKER_TIP = "O destino (/way, ou um clique num pino do mapa ou do minimapa) marcado no mundo 3D: um anel com o nome do lugar e a distância, e uma seta na borda da tela enquanto ele está fora da vista. Não aparece dentro de masmorras.",
	WMARK_DISTANCE = "%d m",
	WMARK_ARRIVED = "Chegou",
})

local WorldMarker = {}
ns.WorldMarker = WorldMarker

local RING = T.space.xxl -- the ring's side (about the game's own marker)
local DOT = T.size.glyphSmall
local CHECK = T.size.glyph
local ARROW = T.size.iconButton
local EDGE_INSET = T.space.xxl * 2 -- out of sight: from the screen's edge to the ring (room for the arrow and the text)
local NEAR, ARRIVE, LEAVE = 40, 8, 25 -- yards
local HOLD = 3 -- seconds "Arrived" stays before it fades
local EDGE_ARROW = ns.PIN_MEDIA .. "edge_arrow" -- (tools\make_tool_icons.py; the painted one: temp/prompts/icons/84-edge-arrow.md)

local sqrt, abs, max, min, floor = math.sqrt, math.abs, math.max, math.min, math.floor
local atan2 = math.atan2 or math.atan
local issecret = ns.issecret

local marker, ring, halo, dot, check, nameText, distText, arrow, ripple, fade
local navFrame -- the game's frame for what it tracks (never written to: only read and anchored to)
local state -- nil (far or near), "arrived" (the check, fading), "gone" (faded: back past LEAVE yards)
local near = false
local clamped, anchored -- out of sight (nil: not known yet), and what ours is placed on
local shownDistance
local gameParked = false
local gameStrata -- the game's marker's strata when set aside (SuperTrackedFrame.xml: BACKGROUND)
local parking = CreateFrame("Frame") -- where the game's marker waits while ours shows
parking:Hide()


--[[ The game's side ]]--

local function NavFrame()
	if not (C_Navigation and C_Navigation.GetFrame) then return end
	local ok, frame = pcall(C_Navigation.GetFrame)
	if ok and type(frame) == "table" and frame.GetCenter then return frame end
end

local function Ask(func)
	if not func then return nil end
	local ok, value = pcall(func)
	if not ok or issecret(value) then return nil end
	return value
end

-- The game's marker set aside (park) or given back. Never a protected frame in combat (it is not one).
local function ParkGame(park)
	local game = _G.SuperTrackedFrame
	if park == gameParked or type(game) ~= "table" or not game.SetParent then return end
	if InCombatLockdown() and game.IsProtected and game:IsProtected() then return end
	gameParked = park
	if park then gameStrata = game:GetFrameStrata() end
	game:SetParent(park and parking or UIParent)
	-- (a new parent gives its own strata: the game's own, BACKGROUND, put back)
	if not park and gameStrata then game:SetFrameStrata(gameStrata) end
end

-- A frame's center in UIParent's units (ours lives there).
local function CenterOf(frame)
	local x, y = frame:GetCenter()
	if type(x) ~= "number" or type(y) ~= "number" or issecret(x) or issecret(y) then return end
	local k = frame.GetEffectiveScale and frame:GetEffectiveScale() / UIParent:GetEffectiveScale() or 1
	return x * k, y * k
end


--[[ The marker ]]--

local function Build()
	if marker then return end
	marker = CreateFrame("Frame", nil, UIParent)
	marker:SetFrameStrata("BACKGROUND") -- (under every window, as the game's)
	marker:SetSize(RING, RING)
	marker:EnableMouse(false)
	marker:Hide()

	-- our destination's ring, as on the maps: the painted ring greyed, then the accent
	ring = ns.NoSnap(marker:CreateTexture(nil, "ARTWORK"))
	ring:SetTexture(ns.RING)
	ring:SetDesaturated(true)
	ring:SetVertexColor(T.RGBA("accent"))
	ring:SetAllPoints()
	dot = Skin.Glyph(marker, "dot", DOT, "OVERLAY", 0, "accent")
	dot:SetPoint("CENTER")
	check = Skin.Glyph(marker, "check", CHECK, "OVERLAY", 1, "success")
	check:SetPoint("CENTER")
	check:Hide()

	-- near: a ring going out of it, again and again (no looping call: OnFinished plays it again)
	halo = ns.NoSnap(marker:CreateTexture(nil, "ARTWORK", nil, -1))
	halo:SetTexture(ns.RING)
	halo:SetDesaturated(true)
	halo:SetVertexColor(T.RGBA("accent"))
	halo:SetAllPoints()
	halo:SetAlpha(0)
	ripple = halo:CreateAnimationGroup()
	local grow = ripple:CreateAnimation("Scale")
	grow:SetScaleFrom(1, 1)
	grow:SetScaleTo(1.8, 1.8)
	grow:SetDuration(1.2)
	local out = ripple:CreateAnimation("Alpha")
	out:SetFromAlpha(0.8)
	out:SetToAlpha(0)
	out:SetDuration(1.2)
	ripple:SetScript("OnFinished", function(self)
		if near and state == nil and marker:IsShown() then self:Play() end
	end)

	nameText = T.Text(marker, "Heading")
	nameText:SetPoint("TOP", marker, "BOTTOM", 0, -T.space.xs)
	distText = T.Text(marker, "Number")
	distText:SetPoint("TOP", nameText, "BOTTOM", 0, -T.space.xs / 2)

	-- out of sight: an arrow beside the ring toward the place (the art points up)
	arrow = ns.NoSnap(marker:CreateTexture(nil, "OVERLAY"))
	arrow:SetTexture(EDGE_ARROW)
	arrow:SetDesaturated(true)
	arrow:SetVertexColor(T.RGBA("accent"))
	arrow:SetSize(ARROW, ARROW)
	arrow:Hide()

	-- arrived: held, then faded out
	fade = marker:CreateAnimationGroup()
	local alpha = fade:CreateAnimation("Alpha")
	alpha:SetFromAlpha(1)
	alpha:SetToAlpha(0)
	alpha:SetStartDelay(HOLD)
	alpha:SetDuration(1)
	fade:SetScript("OnFinished", function()
		marker:Hide()
		state = "gone"
	end)
end

local function SetNear(on)
	if on == near then return end
	near = on
	distText:SetTextColor(T.RGBA(on and "accent" or "text"))
	if on and state == nil then
		ripple:Play()
	else
		ripple:Stop()
		halo:SetAlpha(0)
	end
end

-- Back to the plain look (far): no check, no fade, the name again.
local function Reset()
	state = nil
	clamped, anchored = nil, nil -- (placed again: the arrow and the name as they should be)
	fade:Stop()
	marker:SetAlpha(1)
	check:Hide()
	dot:Show()
	nameText:SetText(ns:WaypointName() or "")
	shownDistance = nil
	distText:SetTextColor(T.RGBA(near and "accent" or "text"))
end

local function Hide()
	if not marker then return end
	if marker:IsShown() then marker:Hide() end
	SetNear(false) -- (the ripple stopped, the distance's colour back)
	clamped, anchored = nil, nil
	if state == "arrived" then Reset() end
end

-- Kept where it is on the screen (the game's frame gone while "Arrived" fades).
local function Freeze()
	local x, y = marker:GetCenter()
	if not x then return end
	marker:ClearAllPoints()
	marker:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x, y)
	anchored = "frozen"
end

local function Arrive()
	if state == "arrived" or not marker:IsShown() then return end
	state = "arrived"
	SetNear(false)
	arrow:Hide()
	dot:Hide()
	check:Show()
	nameText:SetText(ns:WaypointName() or "")
	nameText:Show()
	distText:SetText(F.L.WMARK_ARRIVED)
	distText:SetTextColor(T.RGBA("success"))
	fade:Play()
end

-- On the screen's edge toward the place (dx, dy from the screen's center), the arrow pointing on.
local function PlaceAtEdge(dx, dy)
	local half = UIParent:GetWidth() / 2 - EDGE_INSET
	local tall = UIParent:GetHeight() / 2 - EDGE_INSET
	if dx == 0 and dy == 0 then dy = -1 end
	local k = min(max(1, half) / max(abs(dx), 0.001), max(1, tall) / max(abs(dy), 0.001))
	marker:ClearAllPoints()
	marker:SetPoint("CENTER", UIParent, "CENTER", dx * k, dy * k)
	local length = sqrt(dx * dx + dy * dy)
	local reach = (RING + ARROW) / 2
	arrow:ClearAllPoints()
	arrow:SetPoint("CENTER", marker, "CENTER", dx / length * reach, dy / length * reach)
	arrow:SetRotation(atan2(-dx, dy))
end

-- A step of the minimap's engine (Minimap\Core.lua) while a destination is shown.
local function Step(now)
	if now.paused or not navFrame then
		Hide()
		return
	end
	local world = ns:WaypointWorld()
	if not (now.x and world and world[3] == now.instance) then
		Hide()
		return
	end
	local dx, dy = world[1] - now.x, world[2] - now.y
	local distance = sqrt(dx * dx + dy * dy)
	if state then
		-- arrived: left alone (fading, then gone) until you walk away from the place
		if distance <= LEAVE then return end
		Reset()
	end
	if distance <= ARRIVE and marker:IsShown() then
		Arrive()
		return
	end
	if C_Navigation.HasValidScreenPosition and Ask(C_Navigation.HasValidScreenPosition) == false then
		Hide()
		return
	end

	-- out of sight: the game clamped its frame to the screen's edge, or left it off the screen
	local nx, ny = CenterOf(navFrame)
	if not nx then
		Hide()
		return
	end
	local width, height = UIParent:GetWidth(), UIParent:GetHeight()
	local out = Ask(C_Navigation.WasClampedToScreen) == true or nx < 0 or ny < 0 or nx > width or ny > height
	if out then
		PlaceAtEdge(nx - width / 2, ny - height / 2)
		anchored = "edge"
	elseif anchored ~= "frame" then
		marker:ClearAllPoints()
		marker:SetPoint("CENTER", navFrame, "CENTER")
		anchored = "frame"
	end
	if out ~= clamped then
		clamped = out
		arrow:SetShown(out)
		nameText:SetShown(not out)
	end
	if not marker:IsShown() then
		marker:SetAlpha(1)
		marker:Show()
	end

	SetNear(distance <= NEAR)
	local shown = floor(distance + 0.5)
	if shown ~= shownDistance then
		shownDistance = shown
		distText:SetText(F.L.WMARK_DISTANCE:format(shown))
	end
end


--[[ When it shows ]]--

local function TrackingWaypoint()
	return C_SuperTrack and C_SuperTrack.IsSuperTrackingUserWaypoint and C_SuperTrack.IsSuperTrackingUserWaypoint()
		and true or false
end

local function Refresh()
	local on = ns.db.worldMarker and not ns.Engine:IsPaused() and TrackingWaypoint() and ns:GetWaypoint() ~= nil
	local frame = on and NavFrame() or nil
	if frame ~= navFrame then anchored = nil end -- (a new frame of the game's: anchored to it again)
	navFrame = frame
	on = on and navFrame ~= nil
	if on then
		Build()
		if not marker:IsShown() then
			nameText:SetText(ns:WaypointName() or "")
		end
	elseif marker and state == "arrived" and marker:IsShown() then
		Freeze() -- (the game cleared its tracking on arrival: "Arrived" fades where it is)
	else
		Hide()
		state = nil
	end
	ParkGame(on)
	ns.Engine:Want("worldMarker", on)
end

function WorldMarker:Apply()
	Refresh()
end

ns.Engine:Add("worldMarker", Step)

ns:RegisterEvent("NAVIGATION_FRAME_CREATED", Refresh)
ns:RegisterEvent("NAVIGATION_FRAME_DESTROYED", Refresh)
ns:RegisterEvent("SUPER_TRACKING_CHANGED", Refresh)
-- (after the engine's own handlers, Minimap\Core.lua: it knows whether this is an instance)
ns:RegisterEvent("PLAYER_ENTERING_WORLD", Refresh)
ns:RegisterEvent("ZONE_CHANGED_NEW_AREA", Refresh)
ns:RegisterEvent("NAVIGATION_DESTINATION_REACHED", function()
	if marker and marker:IsShown() and not clamped then Arrive() end
end)
ns:On("WaypointChanged", function()
	if marker and state then Reset() end
	if marker then
		nameText:SetText(ns:WaypointName() or "")
		shownDistance = nil
	end
	Refresh()
end)
ns:On("Login", Refresh)


--[[ /foui map destino: what the game says (for a report) ]]--

local function Say(value)
	if value == nil then return "nil" end
	if issecret(value) then return "secret" end
	if type(value) == "number" then return ("%.1f"):format(value) end
	return tostring(value)
end

function WorldMarker:Report()
	local nav = C_Navigation
	local frame = NavFrame()
	local x, y
	if frame then x, y = CenterOf(frame) end
	local game = _G.SuperTrackedFrame
	local lines = {
		("C_Navigation: %s · frame: %s (center %s, %s) · state: %s · on screen: %s · clamped: %s · distance: %s"):format(
			nav and "yes" or "no", frame and "yes" or "no", Say(x), Say(y),
			Say(nav and Ask(nav.GetTargetState)), Say(nav and Ask(nav.HasValidScreenPosition)),
			Say(nav and Ask(nav.WasClampedToScreen)), Say(nav and Ask(nav.GetDistance))),
		("waypoint: %s · tracked: %s · option: %s · instance: %s · game's marker: %s%s · ours: %s (%s)"):format(
			Say(ns:GetWaypoint()), Say(TrackingWaypoint()), Say(ns.db.worldMarker), Say(ns.Engine:IsPaused()),
			game and "yes" or "no", gameParked and ", set aside" or "",
			marker and marker:IsShown() and "shown" or "hidden", state or (near and "near") or (clamped and "edge") or "far"),
	}
	for _, line in ipairs(lines) do ns:Print(line) end
end
