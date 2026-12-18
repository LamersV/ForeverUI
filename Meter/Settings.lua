--[[
	ForeverUI - Meter: the options page (Interface > Damage meter), declared for the options
	window (Settings/Registry.lua explains the rows). Saved in ForeverUIDB.meter; everything
	applies at once (the game's switch out of combat).
--]]

local _, F = ...
local ns = F.Meter
local L = ns.L
local S = F.Settings

-- (a spell icon of the game, as other pages use: our painted ones are for our own interface)
local ICON = "Interface\\Icons\\Ability_Warrior_BattleShout"

local function Modes()
	local options = {}
	for _, category in ipairs(ns.CATEGORIES) do
		for _, kind in ipairs(category[2]) do
			options[#options + 1] = {kind, ns.modeNames[kind]}
		end
	end
	return options
end

local function Look() ns:Fire("Look") end

S:AddPage({key = "meter", title = L.MTR_PAGE, icon = ICON, group = "interface", order = 75, domain = "meter",
	desc = L.MTR_SET_DESC, db = function() return ns.db end, defaults = ns.defaults},
	function(P)
		local on = P:Check{"enabled", L.MTR_SET_ENABLED, tip = L.MTR_SET_ENABLED_TIP, apply = function() ns:Apply() end}
		P:Check{"hideGame", L.MTR_SET_HIDE_GAME, tip = L.MTR_SET_HIDE_GAME_TIP, parent = on,
			apply = function() ns.ApplyGame() end}
		P:Choice{"mode", L.MTR_SET_MODE, Modes, parent = on, width = 240,
			apply = function() ns:Fire("Changed", true) end}
		P:Choice{"session", L.MTR_SET_SESSION, {{"current", L.MTR_S_CURRENT_LONG}, {"overall", L.MTR_S_OVERALL_LONG}},
			parent = on, apply = function()
				ns.sessionID = nil
				ns:Fire("Changed", true)
			end}
		P:Button{L.MTR_RESET, parent = on, onClick = function() ns.AskReset() end}

		P:Section(L.MTR_SET_SEC_LOOK)
		P:Choice{"visibility", L.MTR_SET_VISIBILITY, {{"always", L.MTR_V_ALWAYS}, {"group", L.MTR_V_GROUP},
			{"combat", L.MTR_V_COMBAT}}, parent = on, apply = function() ns:Fire("Visibility") end}
		P:Slider{"barHeight", L.MTR_SET_BAR, 14, 28, 1, live = true, parent = on, apply = Look}
		P:Slider{"alpha", L.MTR_SET_ALPHA, 0, 1, 0.05, percent = true, live = true, parent = on,
			tip = L.MTR_SET_ALPHA_TIP, apply = Look}
		P:Check{"classIcons", L.MTR_SET_ICONS, half = true, parent = on, apply = Look}
		P:Check{"locked", L.MTR_SET_LOCKED, half = true, tip = L.MTR_SET_LOCKED_TIP, parent = on, apply = Look}
		P:Button{L.MTR_SET_RESET_POS, parent = on, onClick = function() ns:Fire("ResetPosition") end}
		P:Note{L.MTR_SET_NOTE}
	end)
