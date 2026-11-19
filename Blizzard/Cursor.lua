--[[
	ForeverUI - Cursor: the game's mouse cursors over the world in our painted icons (see
	Blizzard/Core.lua for the rules)

	Over an NPC or an object in the world the game swaps the arrow for what a click would do
	(coins at a vendor, an anvil at a repairer, a flower on a herb...). Those cursors get our
	painted icons instead (Media/Cursor/*.tga, made by tools/make_cursor_icons.py from the map's
	icons), the greyed one too (out of reach). Cursors without an icon of ours (talk, interact,
	quests, skinning...) and everything over the interface stay the game's.

	How (this client's API documentation, Blizzard_APIDocumentationGenerated):
	  * no function returns the world cursor the game picked: CURSOR_CHANGED only tells what the
	    cursor holds (Enum.UICursorType: item, spell, money...). SetUnitCursorTexture(texture,
	    unit) puts on a texture the cursor the game gives that unit: the file read back
	    (Interface\Cursor\<name>, a file ID or a path) says which one. Objects (herbs, ore,
	    mailboxes) are read through "mouseover" when the client allows it, else through the soft
	    interact target ("softinteract", the object the game would use) when the world tooltip
	    names the same object
	  * SetCursor(path) shows our file (not protected, no combat restriction); ResetCursor gives
	    the cursor back to the game. Ours is only ever set while the mouse is over the world
	    (WorldFrame), and dropped as soon as anything else changes the cursor (CURSOR_CHANGED
	    not raised by us: the game, or a window setting its own cursor)
	  * re-read on CURSOR_CHANGED, UPDATE_MOUSEOVER_UNIT and WORLD_CURSOR_TOOLTIP_UPDATE (also
	    one frame later: the game may set its cursor after the event), and every 0.1 s while
	    ours shows (leaving a unit for the ground raises no event)

	Taint: nothing of the game's is touched; a probe texture of our own reads the cursors.
--]]

local _, F = ...

F.AddStrings({
	OPT_SKIN_CURSOR = "World cursors in ForeverUI's icons",
	OPT_SKIN_CURSOR_TIP = "Over a vendor, a repairer, a mailbox, a trainer, an innkeeper, a flight master, a stable master, herbs, ore, a chest, a fishing bobber or an enemy, the cursor shows our painted icon instead of the game's. The other cursors stay the game's.",
}, {
	OPT_SKIN_CURSOR = "Cursores do mundo nos ícones do ForeverUI",
	OPT_SKIN_CURSOR_TIP = "Sobre um vendedor, um ferreiro, uma caixa de correio, um instrutor, um estalajadeiro, um mestre de voo, um mestre de estábulo, ervas, minério, um baú, uma boia de pesca ou um inimigo, o cursor mostra o nosso ícone pintado no lugar do do jogo. Os outros cursores continuam os do jogo.",
})

local FOLDER = F.media .. "Media\\Cursor\\"
local GAME = "Interface\\Cursor\\"
local WATCH = 0.1 -- seconds between checks while our cursor shows

-- The game's cursor files (Interface\Cursor\<name>, "Unable<name>" greyed) -> our icon.
local ICONS = {
	Buy = "buy", Repair = "repair", RepairNPC = "repair", Mail = "mail", Trainer = "trainer",
	Innkeeper = "innkeeper", Stablemaster = "stablemaster", Taxi = "taxi", GatherHerbs = "herb",
	Mine = "ore", LootAll = "chest", Pickup = "chest", Fishing = "fish", Attack = "attack",
}
-- Their file IDs in this client (read from its files), when GetFileIDFromPath is missing:
-- name = {normal, unable}
local FILE_IDS = {
	Buy = {131014, 131042}, Repair = {131033, 131060}, RepairNPC = {131034, 131061},
	Mail = {131024, 131051}, Trainer = {131040, 131067}, Innkeeper = {131019, 131046},
	Stablemaster = {527420, 527421}, Taxi = {131039, 131066}, GatherHerbs = {131018, 131045},
	Mine = {131025, 131052}, LootAll = {131023, 131050}, Pickup = {131027, 131054},
	Fishing = {303902, 303903}, Attack = {131013, 131041},
}

local Skin = {}
local files = {} -- file ID or lowercase path -> our file path
local probe, watcher
local current -- our file path while it shows
local setting = false -- our own SetCursor / ResetCursor is running
local elapsed, recheck = 0, false

local IsSecret = F.IsSecret

-- func(...) or nil when it errors or answers with a secret value.
local function Ask(func, ...)
	if not func then return nil end
	local ok, value = pcall(func, ...)
	if ok and not IsSecret(value) then return value end
end

local function BuildFiles()
	for name, icon in pairs(ICONS) do
		local path = FOLDER .. icon
		for i, prefix in ipairs({"", "Unable"}) do
			local file = i == 1 and path or path .. "_off"
			local game = GAME .. prefix .. name
			files[game:lower()] = file
			local id = Ask(GetFileIDFromPath, game) or FILE_IDS[name][i]
			files[id] = file
		end
	end
end

-- Our file for the cursor the game gives unit, or nil.
local function UnitIcon(unit)
	if not Ask(SetUnitCursorTexture, probe, unit, nil, true) then return nil end
	local texture = Ask(probe.GetTexture, probe)
	if type(texture) == "string" then
		texture = texture:gsub("/", "\\"):gsub("%.[Bb][Ll][Pp]$", ""):lower()
	end
	return texture ~= nil and files[texture] or nil
end

local function OverWorld()
	if GetMouseFoci then
		local focus = GetMouseFoci()[1]
		return focus == nil or focus == WorldFrame
	end
	local focus = GetMouseFocus and GetMouseFocus()
	return focus == nil or focus == WorldFrame
end

-- The name the world tooltip gives the thing under the mouse.
local function WorldName()
	local data = C_TooltipInfo and Ask(C_TooltipInfo.GetWorldCursor)
	local line = type(data) == "table" and type(data.lines) == "table" and data.lines[1]
	local name = line and line.leftText
	if type(name) == "string" and not IsSecret(name) then return name end
end

-- Our file for what is under the mouse, or nil (the game's cursor stays).
local function Wanted()
	if not OverWorld() or Ask(GetCursorInfo) then return nil end -- (nothing held on the cursor)
	local icon = UnitIcon("mouseover")
	if icon or Ask(UnitExists, "mouseover") then return icon end
	-- an object: the soft interact target when it is the one under the mouse
	if not Ask(UnitExists, "softinteract") then return nil end
	local name = WorldName()
	if name and name == Ask(UnitName, "softinteract") then return UnitIcon("softinteract") end
end

-- When we last set or reset the cursor: CURSOR_CHANGED may come inside the call (setting) or
-- a frame later; that echo of ours is not someone else's change (taken as one, ours was set
-- again every frame over a vendor).
local ownSetAt = -math.huge
local OWN_ECHO = 0.05 -- seconds (a few frames)

local function Reset()
	setting = true
	ownSetAt = GetTime()
	pcall(ResetCursor)
	setting = false
	current = nil
end

-- reassert: set ours again even when it is the one shown (the game may have drawn over it).
-- foreign: someone else just changed the cursor; over a window that is the window's own cursor,
-- left alone (ours is gone already).
local function Update(reassert, foreign)
	local want = Wanted()
	if want then
		if want == current and not reassert then return end
		setting = true
		ownSetAt = GetTime()
		local ok = Ask(SetCursor, want)
		setting = false
		if ok then
			current = want
			watcher:Show()
		elseif current then
			Reset()
		end
	elseif current then
		if foreign and not OverWorld() then
			current = nil
		else
			Reset()
		end
	end
end

local function Soon()
	recheck = true
	watcher:Show()
end

local function OnCursorChanged()
	if setting or GetTime() - ownSetAt < OWN_ECHO then return end
	Update(true, true)
	Soon()
end

local function OnHover()
	Update(false, false)
	Soon()
end

local function OnTick(self, delta)
	if recheck then
		recheck = false
		Update(true, false)
	else
		elapsed = elapsed + delta
		if elapsed < WATCH then return end
		Update(false, false)
	end
	elapsed = 0
	if not current and not recheck then self:Hide() end
end


--[[ Module ]]--

function Skin.Apply()
	if not (SetCursor and ResetCursor and SetUnitCursorTexture) then return end
	probe = UIParent:CreateTexture(nil, "BACKGROUND")
	probe:Hide()
	BuildFiles()
	watcher = CreateFrame("Frame")
	watcher:Hide()
	watcher:SetScript("OnUpdate", OnTick)
	F:RegisterEvent("CURSOR_CHANGED", OnCursorChanged)
	F:RegisterEvent("UPDATE_MOUSEOVER_UNIT", OnHover)
	F:RegisterEvent("WORLD_CURSOR_TOOLTIP_UPDATE", OnHover)
	F:RegisterEvent("PLAYER_SOFT_INTERACT_CHANGED", OnHover)
end

F.Skins:Register("cursor", Skin, {section = "hud"})
