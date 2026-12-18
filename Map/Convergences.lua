--[[
	ForeverMap: elemental convergences and ley lines (Data\Convergences.lua).

	Only a Skyborne draws power from them, so they are shown to Skyborne characters
	(or to every character, by option): the Horde's elemental convergences, the
	Alliance's ley lines. Shown on the zone's own map and, like the other pins, on
	the minimap.
--]]

local _, F = ...
local ns = F.Map
local L = ns.L

F.AddStrings({
	-- pins
	CONVERGENCE_ELEMENTAL = "Elemental Convergence",
	CONVERGENCE_LEYLINE = "Ley Line",
}, {
	CONVERGENCE_ELEMENTAL = "Convergência elemental",
	CONVERGENCE_LEYLINE = "Linha de Ley",
})

local ZONE = ns.MAP_ZONE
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

local MERGE_YARDS = 40 -- MapUtils' distance for "the same place"

-- Distance in yards between two points of a map (no rectangle: the same spot or not).
local function Distance(rect, x1, y1, x2, y2)
	if not rect then
		return math.max(math.abs(x1 - x2), math.abs(y1 - y2)) < 0.002 and 0 or math.huge
	end
	local dx, dy = (x1 - x2) * rect[4], (y1 - y2) * rect[3]
	return math.sqrt(dx * dx + dy * dy)
end

local function Decode(coord)
	return floor(coord / 10000) / 10000, (coord % 10000) / 10000
end

-- The points of a map and variant, merged once as MapUtils does: each Wowhead point
-- replaces the own points within 40 yards, and is left out next to an earlier Wowhead one.
local merged = {}

local function Points(mapID, variant)
	local key = mapID * 10 + (variant == "e" and 1 or 2)
	local list = merged[key]
	if list then return list end
	list = {}
	local data = ns.convergences[mapID]
	if data then
		for _, coord in ipairs(data[variant] or {}) do
			local x, y = Decode(coord)
			list[#list + 1] = {x = x, y = y}
		end
		local rect = ns.MapRect(mapID)
		for _, coord in ipairs(data["w" .. variant] or {}) do
			local x, y = Decode(coord)
			local duplicate = false
			for i = #list, 1, -1 do
				local other = list[i]
				if Distance(rect, other.x, other.y, x, y) <= MERGE_YARDS then
					if other.wowhead then
						duplicate = true
					else
						table.remove(list, i)
					end
				end
			end
			if not duplicate then
				list[#list + 1] = {x = x, y = y, wowhead = true}
			end
		end
	end
	merged[key] = list
	return list
end

function Convergences:Collect(mapID, info, add)
	if info.mapType < ZONE then return end
	local variant = VARIANT[UnitFactionGroup("player")]
	-- no faction (as MapUtils): both kinds
	for _, kind in ipairs(variant and {variant} or {"e", "l"}) do
		for _, point in ipairs(Points(mapID, kind)) do
			add({x = point.x, y = point.y, icon = ICONS[kind], variant = kind, level = 1})
		end
	end
end

function Convergences:Tooltip(_, list)
	local entry = list[1]
	ns.TipLine(entry.variant == "e" and L.CONVERGENCE_ELEMENTAL or L.CONVERGENCE_LEYLINE, "text")
end

ns.Pins:Register(Convergences)
-- (by the character's side: its own kind of points)
ns.Pins:Remember(Convergences, function() return UnitFactionGroup("player") or "-" end)
