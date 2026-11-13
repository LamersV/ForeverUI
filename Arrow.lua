--[[
	ForeverMap: the character's arrow on the world map and on the minimap, in our
	painted look. The game still draws and turns both; it is only told which
	texture to use (its own again when the option is turned off).
--]]

local _, ns = ...

local Arrow = {}
ns.Arrow = Arrow

Arrow.TEXTURE = ns.PIN_MEDIA .. "player_arrow"
local GAME_MAP = "Interface\\WorldMap\\WorldMapArrow"
local GAME_MINIMAP = "Interface\\Minimap\\MinimapArrow"

local function Texture(game)
	return ns.db.playerArrow and Arrow.TEXTURE or game
end

-- The game's group pin draws the player on the world map; it may be made again with
-- the map, so this runs when the map opens or changes.
local function ApplyWorldMap()
	if not (WorldMapFrame and WorldMapFrame.EnumeratePinsByTemplate) then return end
	for pin in WorldMapFrame:EnumeratePinsByTemplate("GroupMembersPinTemplate") do
		if pin.SetPinTexture then
			pcall(pin.SetPinTexture, pin, "player", Texture(GAME_MAP))
		end
	end
end

local miniChanged = false -- the game's minimap arrow is left alone until we change it
local function ApplyMinimap()
	if not Minimap.SetPlayerTexture then return end
	if ns.db.playerArrow or miniChanged then
		pcall(Minimap.SetPlayerTexture, Minimap, Texture(GAME_MINIMAP))
		miniChanged = ns.db.playerArrow
	end
end

function Arrow:Apply()
	ApplyWorldMap()
	ApplyMinimap()
end

ns:On("Login", function()
	ApplyMinimap()
	if WorldMapFrame then
		WorldMapFrame:HookScript("OnShow", ApplyWorldMap)
		hooksecurefunc(WorldMapFrame, "OnMapChanged", ApplyWorldMap)
	end
	-- a loading screen may give the minimap its own arrow back
	ns:RegisterEvent("PLAYER_ENTERING_WORLD", ApplyMinimap)
end)
