--[[
	ForeverMap: the character's arrow on the world map and on the minimap, in our
	painted look (the option off gives the game's back).

	World map: the game's group pin is told which texture to use for the player.
	Minimap: the game's arrow cannot be relied on to take another texture, so ours is
	drawn over the map's center and turned with the character (it points up when the
	minimap itself turns); the game's is hidden when the client allows it. Where the
	game keeps the facing secret (some instances), ours steps aside for the game's.
--]]

local _, ns = ...

local Arrow = {}
ns.Arrow = Arrow

Arrow.TEXTURE = ns.PIN_MEDIA .. "player_arrow"
local EMPTY = ns.PIN_MEDIA .. "empty"
local GAME_MAP = "Interface\\WorldMap\\WorldMapArrow"
local GAME_MINIMAP = "Interface\\Minimap\\MinimapArrow"
local MINI_SIZE = 30 -- the art fills about 72% of it
local GAME_SIZE = 24 -- the game's arrow, drawn by us over our own minimap

local issecret = ns.issecret


--[[ World map ]]--

local function ApplyWorldMap()
	if not (WorldMapFrame and WorldMapFrame.EnumeratePinsByTemplate) then return end
	local texture = ns.db.playerArrow and Arrow.TEXTURE or GAME_MAP
	for pin in WorldMapFrame:EnumeratePinsByTemplate("GroupMembersPinTemplate") do
		if pin.SetPinTexture then
			pcall(pin.SetPinTexture, pin, "player", texture)
		end
	end
end


--[[ Minimap ]]--

local holder, arrow
local gameHidden = false
local rotate = false
local lastFacing

-- The game's own arrow: hidden while ours shows.
local function HideGame(hide)
	if hide == gameHidden or not Minimap.SetPlayerTexture then return end
	if pcall(Minimap.SetPlayerTexture, Minimap, hide and EMPTY or GAME_MINIMAP) then
		gameHidden = hide
	end
end

local function Update()
	local facing = 0
	if not rotate then
		facing = GetPlayerFacing and GetPlayerFacing()
		if type(facing) ~= "number" or issecret(facing) then
			-- unknown here: the game's arrow, which always knows
			arrow:Hide()
			HideGame(false)
			lastFacing = nil
			return
		end
	end
	if not arrow:IsShown() then
		arrow:Show()
		HideGame(true)
	end
	if facing ~= lastFacing then
		lastFacing = facing
		arrow:SetRotation(facing)
	end
end

-- Ours shows with the painted arrow option, or (in the game's look) while our own minimap
-- (OwnMinimap.lua) covers the game's.
local function ApplyMinimap()
	local own = ns.OwnMinimap and ns.OwnMinimap:IsCovering()
	if ns.db.playerArrow or own then
		if not holder then
			holder = CreateFrame("Frame", nil, Minimap)
			holder:SetAllPoints()
			-- above the pins (+4), below the corner buttons (+6)
			holder:SetFrameLevel(Minimap:GetFrameLevel() + 5)
			arrow = holder:CreateTexture(nil, "OVERLAY")
			arrow:SetPoint("CENTER")
			arrow:Hide()
			holder:SetScript("OnUpdate", Update)
		end
		arrow:SetTexture(ns.db.playerArrow and Arrow.TEXTURE or GAME_MINIMAP)
		arrow:SetSize(ns.db.playerArrow and MINI_SIZE or GAME_SIZE, ns.db.playerArrow and MINI_SIZE or GAME_SIZE)
		lastFacing = nil
		holder:Show()
		Update()
	elseif holder then
		holder:Hide()
		arrow:Hide()
		HideGame(false)
	end
end

Arrow.ApplyMinimap = ApplyMinimap

function Arrow:Apply()
	ApplyWorldMap()
	ApplyMinimap()
end

ns:On("Login", function()
	rotate = GetCVar("rotateMinimap") == "1"
	ApplyMinimap()
	if WorldMapFrame then
		WorldMapFrame:HookScript("OnShow", ApplyWorldMap)
		hooksecurefunc(WorldMapFrame, "OnMapChanged", ApplyWorldMap)
	end
	ns:RegisterEvent("CVAR_UPDATE", function(_, name)
		if name == "rotateMinimap" or name == "ROTATE_MINIMAP" then
			rotate = GetCVar("rotateMinimap") == "1"
			lastFacing = nil
		end
	end)
	-- a loading screen may give the minimap its own arrow back
	ns:RegisterEvent("PLAYER_ENTERING_WORLD", function()
		if gameHidden then
			gameHidden = false
			HideGame(true)
		end
	end)
end)
