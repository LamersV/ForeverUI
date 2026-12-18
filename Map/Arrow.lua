--[[
	ForeverMap: the character's arrow on the minimap (and, drawn by OwnMap.lua, on our own
	map), in our painted look (the option off gives the game's back).

	World map: nothing on the game's map. Its group pin (player and group) is left as the
	game made it: every setter on it (SetPinTexture, SetUseClassColor) writes into the
	pin's update data, which then runs every frame marked as ours, and in combat the map's
	protected calls were blocked. Our painted arrow and the group's discs are on our own map
	(OwnMap.lua) and minimap.
	Minimap: the game's arrow cannot be relied on to take another texture, so ours is
	drawn over the map's center and turned with the character (it points up when the
	minimap itself turns); the game's is hidden when the client allows it. It turns with the
	minimap's engine (Minimap\Core.lua: one reading of the facing a frame). Where the facing is
	not known (kept secret, or inside an instance, where the engine is stopped), ours steps aside
	for the game's, which the game turns by itself.
--]]

local _, F = ...
local ns = F.Map

local Arrow = {}
ns.Arrow = Arrow

Arrow.TEXTURE = ns.PIN_MEDIA .. "player_arrow"
local EMPTY = ns.PIN_MEDIA .. "empty"
Arrow.GAME_MAP = "Interface\\WorldMap\\WorldMapArrow"
local GAME_MINIMAP = "Interface\\Minimap\\MinimapArrow"
local MINI_SIZE = 27 -- the art fills about 72% of it
local GAME_SIZE = 24 -- the game's arrow, drawn by us over our own minimap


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

-- now: the engine's reading (a fresh one when none is given).
local function Update(now)
	local facing = 0 -- (a turning minimap keeps the arrow pointing up: nothing to read)
	if not ns.Minimap:IsRotating() then
		facing = not ns.Engine:IsPaused() and (now or ns.Engine.Read()).facing or nil
		if not facing then
			-- unknown here (kept secret, or inside an instance): the game's arrow, which always knows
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
			ns.Engine:Add("arrow", Update, holder)
			ns.Engine:Want("arrow", true)
			-- the game's "rotate minimap" turned on or off (also inside an instance, engine stopped)
			ns:RegisterEvent("CVAR_UPDATE", function(_, name)
				-- (after Minimap\Pins.lua's own handler has read it: IsRotating)
				if (name == "rotateMinimap" or name == "ROTATE_MINIMAP") and holder:IsVisible() then
					ns:Defer("miniArrowTurn", function()
						lastFacing = nil
						Update()
					end, 0)
				end
			end)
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
	ApplyMinimap()
end

ns:On("Login", function()
	ApplyMinimap()
	-- a loading screen may give the minimap its own arrow back
	ns:RegisterEvent("PLAYER_ENTERING_WORLD", function()
		if gameHidden then
			gameHidden = false
			HideGame(true)
		end
	end)
end)
