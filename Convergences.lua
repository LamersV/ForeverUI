--[[
	ForeverMap: elemental convergences and ley lines (Data\Convergences.lua).

	Only a Skyborne draws power from them, so they are shown to Skyborne characters
	(or to every character, by option): the Horde's elemental convergences, the
	Alliance's ley lines. Shown on the zone's own map and, like the other pins, on
	the minimap.
--]]

local _, ns = ...
local L = ns.L

local ZONE = Enum.UIMapType and Enum.UIMapType.Zone or 3
local floor = math.floor

local VARIANT = {Horde = "e", Alliance = "l"}
local ICONS = {
	e = ns.PIN_MEDIA .. "convergence_elemental",
	l = ns.PIN_MEDIA .. "convergence_leyline",
}

local function IsSkyborne()
	return select(2, UnitRace("player")) == "Skyborne"
end

local Convergences = {}

function Convergences:IsEnabled()
	return ns.db.convergences and ns.convergences ~= nil and (ns.db.convergencesAll or IsSkyborne())
end

function Convergences:Collect(mapID, info, add)
	if info.mapType < ZONE then return end
	local variant = VARIANT[UnitFactionGroup("player")]
	local data = variant and ns.convergences[mapID]
	local list = data and data[variant]
	if not list then return end
	for _, coord in ipairs(list) do
		add({x = floor(coord / 1000) / 1000, y = (coord % 1000) / 1000, icon = ICONS[variant], variant = variant, level = 1})
	end
end

function Convergences:Tooltip(_, list)
	local entry = list[1]
	GameTooltip:AddLine(entry.variant == "e" and L.CONVERGENCE_ELEMENTAL or L.CONVERGENCE_LEYLINE, 1, 1, 1)
end

ns.Pins:Register(Convergences)
