--[[
	Glow: the game's soft targeting settings while the glow is on.

	The game picks the interaction target only with its soft targeting on, and gives it a
	nameplate (the light rides it) only within its own distances. While the glow is on those
	settings are held (Hub/CVars.lua, CVars:Hold): the player's values come back when it is
	switched off and at every logout, so turning ForeverUI off leaves nothing behind.
--]]

local _, F = ...
local ns = F.Hub
local G = ns.Glow.shared
local state = G.state

local db
G.OnData(function(data) db = data end)

local OWNER = "glow" -- (its holds in CVars:Hold)
local LINE_RANGE = 60 -- yards searched while the fishing line is out (the bobber falls far)

local GetCVar = C_CVar and C_CVar.GetCVar or GetCVar

-- The settings the glow holds (the list of /foui glow status).
G.MANAGED = {
	"SoftTargetInteract", "SoftTargetNameplateInteract", "SoftTargetInteractRange", "SoftTargetInteractArc",
	"SoftTargetInteractOnlyInRange", "SoftTargetInteractRangeIsHard", "SoftTargetIconInteract", "SoftTargetIconGameObject",
	"nameplateGameObjectMaxDistance",
}

local function ReadCVar(name)
	local ok, value = pcall(GetCVar, name)
	if ok then return value end
end

-- Only settings this client knows (the list changes between versions: CVars:Hold skips the others).
local function Hold(name, value)
	ns.CVars:Hold(OWNER, name, value)
end

local function Range()
	return state.line and LINE_RANGE or db.range
end

-- The nameplate and icon the game gives the interaction target. In exclusive mode they
-- open only for an object that glows. The icon setting for world objects must be on for
-- the game to make their nameplate at all; the target's icon keeps the player's own choice.
local function SetGate(open)
	open = open or not db.exclusive
	if open == state.gate or InCombatLockdown() then return end
	state.gate = open
	Hold("SoftTargetNameplateInteract", open and 1 or 0)
	if open then Hold("SoftTargetIconGameObject", 1) end
	Hold("SoftTargetIconInteract", open and (ns.CVars:PlayerValue("SoftTargetIconInteract") or 1) or 0)
end

local function ApplyCVars()
	if InCombatLockdown() then
		state.pending = "apply"
		return
	end
	Hold("SoftTargetInteract", 3) -- the interaction target, always
	Hold("SoftTargetInteractRange", Range())
	Hold("SoftTargetInteractArc", db.arc)
	Hold("SoftTargetInteractOnlyInRange", 0) -- also objects a few steps away
	Hold("SoftTargetInteractRangeIsHard", 0)
	-- the light rides the nameplate: the game must show it as far as it picks objects
	local distance = tonumber((ns.CVars:PlayerValue("nameplateGameObjectMaxDistance"))) or 0
	Hold("nameplateGameObjectMaxDistance", math.max(distance, LINE_RANGE))
	state.gate = nil
	G.Evaluate()
end

-- The player's values back (the glow switched off).
local function RestoreCVars()
	if InCombatLockdown() then
		state.pending = "restore"
		return
	end
	ns.CVars:Release(OWNER)
	state.gate = nil
end

local function ApplyRange()
	if not state.active then return end
	if InCombatLockdown() then
		state.pending = state.pending or "apply"
	else
		Hold("SoftTargetInteractRange", Range())
	end
end

G.ReadCVar, G.Range, G.SetGate, G.ApplyCVars, G.RestoreCVars, G.ApplyRange = ReadCVar, Range, SetGate, ApplyCVars,
	RestoreCVars, ApplyRange

-- What an older version kept (ns.db.glow.savedCVars, the player's values, given back at its
-- last logout when cvarsReturned is set): handed to CVars:Hold's data, which gives them back
-- at login where the client still has the glow's values.
function G.AdoptSaved()
	local saved = db.savedCVars
	if type(saved) == "table" and not db.cvarsReturned then
		for name, value in pairs(saved) do
			if value ~= false then ns.CVars:Leftover(name, value) end
		end
	end
	db.savedCVars, db.cvarsReturned = nil, nil
end
