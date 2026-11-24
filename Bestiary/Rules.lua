--[[
	ForeverUI - Bestiary: the fixed rules (data written by hand, from the classic spells)

	  * Rules.dispelMagic the classes that remove a Magic buff from an enemy (the overview's
	                      "removed by")
--]]

local _, F = ...
local ns = F.Bestiary
local L = ns.L

local Rules = {}
ns.Rules = Rules

local ipairs = ipairs

-- the classes that remove a Magic buff from an enemy (WARLOCK: through the felhunter)
Rules.dispelMagic = {"PRIEST", "SHAMAN", "WARLOCK"}


--[[ Lookups ]]--

-- A list of names joined ("Morto-vivo e Demônio", "Humanoide, Fera e Bicho").
function Rules.Join(names)
	if #names <= 1 then return names[1] or "" end
	return L.BES_AND:format(table.concat(names, ", ", 1, #names - 1), names[#names])
end

-- The names of the classes that remove a Magic buff, and whether the player's is one of them.
function Rules.MagicRemovers()
	local _, mine = UnitClass("player")
	local names, yours = {}, false
	for _, class in ipairs(Rules.dispelMagic) do
		local name = LOCALIZED_CLASS_NAMES_MALE and LOCALIZED_CLASS_NAMES_MALE[class] or class
		if class == "WARLOCK" then name = L.BES_DISPEL_FELHUNTER:format(name) end
		names[#names + 1] = name
		if class == mine then yours = true end
	end
	return Rules.Join(names), yours
end
