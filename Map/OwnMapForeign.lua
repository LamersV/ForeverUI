--[[
	ForeverMap: other addons' frames on our own map (OwnMap.lua is the view; the files of our map
	are listed there). How and why: below.
--]]

local _, F = ...
local ns = F.Map
local L = ns.L

F.AddStrings({
	-- settings
	OWN_MAP_FOREIGN_AWAY = "Other addons' markers show only on %s, the map the game opened",
}, {
	OWN_MAP_FOREIGN_AWAY = "Marcadores de outros addons só aparecem em %s, o mapa em que o jogo abriu",
})

local OwnMap = ns.OwnMap
local S = ns.OwnMapState

local CARD = ns.CARD -- the see-through cards (Core.lua)
local abs = math.abs
local issecret = ns.issecret

--[[ Other addons' frames on the game's canvas (the Dungeon Journal's markers...) ]]--

-- An addon may put its own frames on the game's canvas and anchor them itself, a point on
-- the canvas' top left at (width * x, -height * y) (the Dungeon Journal does, every 0.05 s:
-- WorldMapFrame:SetPinPosition fails on a frame that is not a game pin). With the game's
-- canvas hidden they would vanish. So each such frame (a child of that canvas that is not a
-- pin of the game's map system: IsMapPin) is hooked once, and each time its owner
-- anchors it there while ours is on, it is moved onto ours, in the same call (no frame drawn
-- in between): the same spot on the game's map (when ours shows another map, only a map inside
-- ours, through the maps' rectangles: OnOurMap; else it stays unseen on the hidden canvas, and a
-- line on our map says where they are: UpdateForeignHint), at the size it has on the game's map,
-- kept on screen as ours zooms. New frames are looked for when the canvas' number of children
-- changes (FindForeign). Once ours is off, it is given back its scale and the game's canvas (its
-- owner anchors it again). Its click, tooltip and look stay its owner's.
local foreign = setmetatable({}, {__mode = "k"}) -- frame -> its own scale
local hooked = setmetatable({}, {__mode = "k"})
local adopting = false
local childCount = 0

-- A pin of the game's map system (MapCanvasPinMixin: the game's pools' pins, and other addons' made
-- the same way): the game places and draws it on its own canvas, never ours to move. Told by the
-- mixin's method, which a pin keeps for good, not by owningMap alone: the game clears owningMap when
-- a pin goes back to its pool (OnPinReleased, Blizzard_MapCanvas.lua), and a pin seen then was taken
-- for another addon's frame and moved onto our map each time the game used it again (18/11: the
-- game's own quest button beside each of our badges, at the game's rounded spot).
local function IsMapPin(frame)
	return frame.owningMap ~= nil or frame.SetOwningMap ~= nil
end

local function OnOurMap(x, y)
	local gameID, mapID = S.map:GetMapID(), OwnMap:MapID()
	if gameID == mapID then return x, y end
	-- Only the game's map or a map inside ours (a zone on the continent we show): the maps' own
	-- rectangles (ns.ChildRect, as our pins and the player's arrow use), not the world positions,
	-- whose continent rectangles do not match this client's art (a Dungeon Journal pin landed out
	-- in the sea). Never from a larger map into ours: with the game on the world map and ours on a
	-- zone, the world's pins (other addons' quests and places) landed all over the zone.
	if type(gameID) ~= "number" or type(mapID) ~= "number" then return end
	return ns.OnAncestor(gameID, mapID, x, y)
end

-- A Dungeon Journal map marker (Systems/MapMarkers.lua: dungeonIcon and dungeonGlow, both the
-- game's "Dungeon" atlas, a small grey house on this client, set once when the marker is made;
-- the addon only shows or hides them after): our painted dungeon icon, as our own dungeon pins,
-- and no glow copy behind it; its quest turn-in marker, our complete-quest badge. Looks only,
-- once per marker.
local DUNGEON_ICON = ns.PIN_MEDIA .. "dungeon"
local TURN_IN_ICON, TURN_IN_SIZE = ns.PIN_MEDIA .. "quest_poi_complete", 26
local dressed = setmetatable({}, {__mode = "k"})

local function DressForeign(frame)
	if dressed[frame] then return end
	dressed[frame] = true
	local icon, glow = frame.dungeonIcon, frame.dungeonGlow
	if type(icon) == "table" and icon.SetTexture and icon.IsObjectType and icon:IsObjectType("Texture") then
		icon:SetTexture(DUNGEON_ICON)
		icon:SetTexCoord(0, 1, 0, 1)
		icon:SetSize(22, 22)
	end
	if type(glow) == "table" and glow.SetAlpha then glow:SetAlpha(0) end
	-- its quest turn-in marker (turnInButton: the game's quest POI ring, its inner glow on hover
	-- and the turn-in "?" atlas, or the addon's own picture; set once when made): our painted
	-- complete-quest badge, as our own quest POIs, the ring and glow out of sight
	local turnIn = frame.turnInButton
	if type(turnIn) == "table" and type(turnIn.icon) == "table" and turnIn.icon.SetTexture then
		for _, key in ipairs({"ring", "lit"}) do
			local region = turnIn[key]
			if type(region) == "table" and region.SetAlpha then region:SetAlpha(0) end
		end
		turnIn.icon:SetTexture(TURN_IN_ICON)
		turnIn.icon:SetTexCoord(0, 1, 0, 1)
		turnIn.icon:SetSize(TURN_IN_SIZE, TURN_IN_SIZE)
	end
end

-- (its owner anchors it again every 0.05 s: the parent and scale set again only when they changed,
-- each a new layout of the frame and its children)
local function Move(frame, point, scale, x, y)
	local canvas = S.canvas
	local parent = frame:GetParent()
	if parent ~= canvas then
		local level = frame:GetFrameLevel()
		-- (one child less on the game's canvas, not one more frame of its own: FindForeign)
		if parent == S.gameCanvas then childCount = childCount - 1 end
		frame:SetParent(canvas)
		frame:SetFrameLevel(level) -- (its owner's: the Dungeon Journal's are over everything)
	end
	if abs(frame:GetScale() - scale) > 1e-4 then frame:SetScale(scale) end
	frame:ClearAllPoints()
	frame:SetPoint(point, canvas, "TOPLEFT", x, y)
end

local function Adopt(frame, point, relative, relativePoint, x, y)
	local canvas, gameCanvas = S.canvas, S.gameCanvas
	-- (a pin's shape: its center on a point of the map; the game's own layers, anchored by
	-- their corners, and protected frames are never moved)
	if adopting or not (OwnMap:IsActive() and OwnMap:MapID() and canvas) or relative ~= gameCanvas or point ~= "CENTER"
		or relativePoint ~= "TOPLEFT" then return end
	if type(x) ~= "number" or type(y) ~= "number" or issecret(x) or issecret(y) then return end
	if frame:IsProtected() or IsMapPin(frame) then return end
	-- MapUtils' pins (its quests, quest givers, dungeons, piers, markers: MapUtils:SetCanvasPinScale
	-- marks each one with canvasMapID / rescaleFactor before placing it) stay on the game's
	-- canvas: our map draws the same things itself (Data\ from MapUtils, the quest log's quests),
	-- and with the game's canvas hidden MapUtils draws a pin for every quest, a second badge
	-- beside ours
	if frame.canvasMapID ~= nil or frame.rescaleFactor ~= nil then return end
	local gw, gh = gameCanvas:GetSize()
	if not (gw and gw > 0 and gh and gh > 0) then return end
	local px, py = OnOurMap(x / gw, -y / gh)
	if not px then
		-- (not on our map now: one taken before goes back to the game's hidden canvas, at its own
		-- scale, anchored where its owner just put it; else it stayed where it was last moved)
		local own = foreign[frame]
		if own and frame:GetParent() == canvas then
			adopting = true
			if pcall(frame.SetParent, frame, gameCanvas) then childCount = childCount + 1 end
			pcall(frame.SetScale, frame, own)
			adopting = false
		end
		return
	end
	local own = foreign[frame]
	if not own then
		own = frame:GetScale()
		foreign[frame] = own
		F.Call(DressForeign, frame)
	end
	local ours = canvas:GetEffectiveScale()
	local scale = ours > 0 and own * gameCanvas:GetEffectiveScale() / ours or own
	local w, h = S.Size()
	adopting = true -- (our own SetPoint below comes back through the hook)
	pcall(Move, frame, point, scale, w * px / scale, -h * py / scale) -- (offsets in its own units)
	adopting = false
end

-- Hooks the frames not seen yet, and moves those already anchored on the game's canvas. The count
-- kept follows the frames we move off and back onto the game's canvas (Move, Adopt) and is taken
-- again after the look: it changes only when frames come or go by their owners' doing (else a
-- frame born as another was moved here would leave it where it was: never seen).
local function FindForeign()
	local gameCanvas = S.gameCanvas
	if gameCanvas:GetNumChildren() == childCount then return end
	for _, child in ipairs({gameCanvas:GetChildren()}) do
		if not hooked[child] and not IsMapPin(child) and not child:IsProtected() then
			hooked[child] = true
			hooksecurefunc(child, "SetPoint", function(frame, ...)
				if OwnMap:IsActive() then F.Call(Adopt, frame, ...) end
			end)
			if child:GetNumPoints() == 1 then F.Call(Adopt, child, child:GetPoint(1)) end
		end
	end
	childCount = gameCanvas:GetNumChildren()
end

-- the other addons' frames moved onto our map (frame -> its own scale), for /foui map pinos
function OwnMap:ForeignFrames()
	return foreign
end

-- Other addons draw their markers for the game's map only, and ours never changes the game's (it
-- would bring back the blocked actions in a fight): browsed to another map, a marker the game's map
-- holds is not on ours. Then a line at the bottom says where they are. A marker: a shown frame left
-- on the game's canvas, anchored by its center as Adopt takes them (not MapUtils', drawn by us).
local FOREIGN_EVERY = 0.5
local foreignBox, foreignHint, foreignWait = nil, nil, 0 -- the line's card and its text

local function Unseen(frame)
	local gameCanvas = S.gameCanvas
	if frame:GetParent() ~= gameCanvas or not frame:IsShown() or IsMapPin(frame) or frame.canvasMapID ~= nil
		or frame.rescaleFactor ~= nil or frame:GetNumPoints() ~= 1 then return false end
	local point, relative, relativePoint = frame:GetPoint(1)
	return point == "CENTER" and relative == gameCanvas and relativePoint == "TOPLEFT"
end

-- The line's card above the lines at the map's bottom (the zone's levels over the coordinates:
-- ZoneLevels:Top), never under them; placed again when they move (MapLinesChanged).
local function PlaceForeignHint()
	if not foreignBox then return end
	local lines = ns.ZoneLevels and ns.ZoneLevels.Top and ns.ZoneLevels:Top() or 0
	foreignBox:ClearAllPoints()
	foreignBox:SetPoint("BOTTOM", S.view, "BOTTOM", 0, lines + CARD.gap)
end

ns:On("MapLinesChanged", function()
	if foreignBox and foreignBox:IsShown() then PlaceForeignHint() end
end)

local function UpdateForeignHint()
	if not foreignBox then return end
	local gameID = S.map:GetMapID()
	local away = false
	if type(gameID) == "number" and gameID ~= OwnMap:MapID() then
		for frame in pairs(hooked) do
			if Unseen(frame) then
				away = true
				break
			end
		end
	end
	if away then
		local info = C_Map.GetMapInfo(gameID)
		foreignHint:SetFormattedText(L.OWN_MAP_FOREIGN_AWAY, info and info.name or "?")
		foreignBox:SetWidth(foreignHint:GetStringWidth() + 2 * CARD.padX)
		PlaceForeignHint()
	end
	foreignBox:SetShown(away)
end

local function ReleaseForeign()
	for frame, own in pairs(foreign) do
		if frame:GetParent() == S.canvas then frame:SetParent(S.gameCanvas) end
		frame:SetScale(own)
	end
	wipe(foreign)
	childCount = 0
end

-- The line's card, on our map's top layer (OwnMap.lua, Create): above the lines at the bottom (the
-- zone's levels over the coordinates: PlaceForeignHint).
function S.CreateForeignHint(top)
	foreignBox = CreateFrame("Frame", nil, top)
	foreignBox:SetHeight(CARD.height)
	ns.MapCard(foreignBox)
	foreignBox:Hide()
	foreignHint = F.Theme.Text(foreignBox, "SmallText", "OVERLAY")
	foreignHint:SetPoint("CENTER")
end

-- Each frame of our map: the line looked at again every FOREIGN_EVERY seconds.
function S.ForeignTick(elapsed)
	foreignWait = foreignWait - elapsed
	if foreignWait <= 0 then
		foreignWait = FOREIGN_EVERY
		UpdateForeignHint()
	end
end

S.FindForeign, S.ReleaseForeign = FindForeign, ReleaseForeign
