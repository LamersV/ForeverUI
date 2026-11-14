--[[
	ForeverMap: the character's arrow on the world map and on the minimap, in our
	painted look (the option off gives the game's back).

	World map: the game's group pin is told which texture to use for the player, and
	our smooth class-colored disc for the group members (Core.lua's PARTY_ICON).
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
Arrow.GAME_MAP = "Interface\\WorldMap\\WorldMapArrow"
local GAME_MINIMAP = "Interface\\Minimap\\MinimapArrow"
local MINI_SIZE = 27 -- the art fills about 72% of it
local GAME_SIZE = 24 -- the game's arrow, drawn by us over our own minimap

local issecret = ns.issecret


--[[ World map ]]--

local GROUP_UNITS = {"party", "raid"}

-- The player's arrow, and our smooth class-colored disc for the group members.
local function ApplyPin(pin)
	if not pin.SetPinTexture then return end
	pcall(pin.SetPinTexture, pin, "player", ns.db.playerArrow and Arrow.TEXTURE or Arrow.GAME_MAP)
	for _, unit in ipairs(GROUP_UNITS) do
		pcall(pin.SetPinTexture, pin, unit, ns.PARTY_ICON)
		if pin.SetUseClassColor then
			pcall(pin.SetUseClassColor, pin, unit, true)
		end
	end
end

local function ApplyWorldMap()
	if not (WorldMapFrame and WorldMapFrame.EnumeratePinsByTemplate) then return end
	for pin in WorldMapFrame:EnumeratePinsByTemplate("GroupMembersPinTemplate") do
		ApplyPin(pin)
		-- the game sets its own textures again when the group or the map changes
		if not pin.foreverMapHooked and type(pin.UpdateAppearanceData) == "function" then
			pin.foreverMapHooked = true
			hooksecurefunc(pin, "UpdateAppearanceData", ApplyPin)
		end
	end
end


--[[ Minimap ]]--

local holder, arrow
local gameHidden = false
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
	if not ns.Minimap:IsRotating() then -- (a turning minimap keeps the arrow pointing up)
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
	ApplyMinimap()
	if WorldMapFrame then
		WorldMapFrame:HookScript("OnShow", ApplyWorldMap)
		hooksecurefunc(WorldMapFrame, "OnMapChanged", ApplyWorldMap)
	end
	-- a loading screen may give the minimap its own arrow back
	ns:RegisterEvent("PLAYER_ENTERING_WORLD", function()
		if gameHidden then
			gameHidden = false
			HideGame(true)
		end
	end)
end)
