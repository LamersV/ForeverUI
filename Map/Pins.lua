--[[
	ForeverMap: pins on the world map.

	Our own buttons on the map canvas, kept at a fixed size on screen. Nothing is
	registered into Blizzard's map (no data provider, no pin pools): the map is
	only hooked, so its code keeps running untainted.

	Providers add entries for the shown map:
	  provider:IsEnabled()
	  provider:Collect(mapID, mapInfo, add, [context])   add(entry); context.neighbor: a zone beside
	                                          yours, for the minimap's places near the border
	                                          (Minimap/Pins.lua): leave out what is one place only
	                                          (the corpse) or reads the game's quest data
	  provider:Tooltip(pin, entries)          entries of this pin (a cluster has several)
	  provider:OnClick(pin, button, entry)    optional; return true when handled
	  provider:IsTracked(entry, [context])    optional; true: selected like the waypoint (context: a
	                                          table wiped once per pass, for state read once)
	  provider.worldOnly                      not on the minimap
	  provider.miniOnly                       only on the minimap
	Entry: x, y (on the shown map), icon, [scale] (times the pin's size), [clusterKey] (clusters
	  only with entries of the same key; default: its provider), [coords] (l, r, t, b of the icon's image),
	  [iconSelected] (under the mouse or the waypoint, in place of the ring),
	  [desaturate], [cluster], [level],
	  [tint] (a theme colour token for a pale icon), [anchor] (the icon's point on the spot: "BOTTOM"
	  for a pin whose point is at its bottom; default its centre),
	  [wmap, wx, wy] waypoint target (defaults to the shown map and x, y).

	A provider of data that changes only with itself or an option (the data files, what was
	learned in play) keeps its entries by map (Pins:Remember) and lets them go when its data
	changes (Pins:MarkDirty(provider); an option: Pins:MarkDirty(), every provider's).

	Work happens only while the map is open: a refresh when the map changes,
	a layout (positions, clusters) when it is zoomed or resized. On our own map only the
	places in view (and half a view around) get a pin, placed again as the view moves out of
	that part (Pins:SetView, Pins:Pan): zoomed in on a continent most places are out of view.

	The pins sit on the game's map canvas, or on our own map's (OwnMap.lua) while it is on.
--]]

local _, F = ...
local ns = F.Map

F.AddStrings({
	-- pins
	PIN_HINT = "Click: waypoint  ·  Right-click: back",
	PINS_DUMP_OPEN = "open the world map with the cursor over the icon, then type /foui map pins (Enter opens the chat with the map open).",
	PINS_DUMP_NONE = "no game icon under the cursor.",
}, {
	PIN_HINT = "Clique: marcar destino  ·  Clique direito: voltar",
	PINS_DUMP_OPEN = "abra o mapa-múndi com o cursor sobre o ícone e digite /foui map pinos (Enter abre o chat com o mapa aberto).",
	PINS_DUMP_NONE = "nenhum ícone do jogo sob o cursor.",
})

local Pins = {}
ns.Pins = Pins

local SIZE = 26
local floor, abs, sqrt = math.floor, math.abs, math.sqrt

local providers = {}
local entries = {}
local pins = {}
local shownCount = 0
local canvas, baseLevel
local currentMap, dirty = nil, true

-- cluster groups, reused between layouts (zooming lays out every frame)
local groups, groupCount, groupByKey = {}, 0, {}

function Pins:Register(provider)
	providers[#providers + 1] = provider
	provider.index = #providers
end

-- The minimap shows the same providers.
function Pins:GetProviders()
	return providers
end


--[[ Icons ]]--

local atlases = {}

function ns.HasAtlas(name)
	if type(name) ~= "string" then return false end -- (a file ID: an item's icon)
	local known = atlases[name]
	if known == nil then
		known = C_Texture.GetAtlasInfo(name) ~= nil
		atlases[name] = known
	end
	return known
end

-- First atlas of the list that exists in this client, else the file.
function ns.PickIcon(file, ...)
	for i = 1, select("#", ...) do
		local atlas = select(i, ...)
		if ns.HasAtlas(atlas) then
			return atlas
		end
	end
	return file
end

local function SetIcon(texture, icon)
	if ns.HasAtlas(icon) then
		texture:SetAtlas(icon)
	else
		texture:SetTexture(icon)
		texture:SetTexCoord(0, 1, 0, 1)
	end
end
ns.SetIcon = SetIcon

-- The selection ring around a mark (entry.ring): the mark keeps its size inside it. Our painted
-- ring, in the accent: a selection is a state (gold is structure, cyan is state: docs/DESIGN.md).
ns.RING = ns.PIN_MEDIA .. "selection_ring"
ns.RING_SIZE = 1.5 -- times the mark

-- Shows or hides the selection ring of a frame (a pin), made on first use. size: its side.
function ns.ShowRing(frame, shown, size)
	local ring = ns.Own(frame).ring
	if not shown then
		if ring then ring:Hide() end
		return
	end
	if not ring then
		ring = ns.NoSnap(frame:CreateTexture(nil, "ARTWORK", nil, -1))
		ring:SetTexture(ns.RING)
		ring:SetDesaturated(true) -- (the art is gold: grey first, then the accent)
		ring:SetVertexColor(F.Theme.RGBA("accent"))
		ring:SetPoint("CENTER")
		ns.Own(frame).ring = ring
	end
	ring:SetSize(size, size)
	ring:Show()
end

-- The icon a pin shows now: the selected look while under the mouse or holding the
-- waypoint, when its entry has one. Shared with the minimap's pins.
-- [iconSelected]: another icon while selected; [ring]: the selection ring while selected.
-- pin.ringAny (the world map's pins): the ring for every entry selected without an iconSelected.
function ns.PinArt(pin, entry)
	local selected = pin.hover or pin.tracked
	local icon = selected and entry.iconSelected or entry.icon
	if pin.icon ~= icon or pin.coords ~= entry.coords then
		pin.icon, pin.coords = icon, entry.coords
		SetIcon(pin.Icon, icon)
		if entry.coords then
			pin.Icon:SetTexCoord(unpack(entry.coords))
		end
	end
	local ring = entry.ring or (pin.ringAny and not entry.iconSelected)
	ns.ShowRing(pin, selected and ring, pin:GetWidth() * ns.RING_SIZE)
end


--[[ Pin frames ]]--

-- Two map spots this close (in the map's 0-1 units) are the same place: the waypoint and the entry
-- it was set from.
local NEAR = 0.002

local function Target(entry)
	return entry.wmap or currentMap, entry.wx or entry.x, entry.wy or entry.y
end

local function OnEnter(pin)
	local list = pin.list
	if not list then return end
	pin.hover = true
	ns.PinArt(pin, list[1])
	GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
	local provider = list[1].provider
	provider:Tooltip(pin, list)
	GameTooltip:AddLine(" ")
	-- (right-click works on our own map only: on the game's, our code does not change its map)
	local own = ns.OwnMap and ns.OwnMap:IsActive()
	local hint = (own or provider.hintAnyMap) and (provider.hint or ns.L.PIN_HINT) or ns.L.MINI_PIN_HINT
	ns.TipLine(hint, "textMuted")
	GameTooltip:Show()
	pin.tipEntry, pin.tipCount = list[1], #list
end

local function OnLeave(pin)
	pin.hover = nil
	if pin.list then ns.PinArt(pin, pin.list[1]) end
	if GameTooltip:IsOwned(pin) then
		GameTooltip:Hide()
	end
end

local function OnClick(pin, button)
	local entry = pin.list and pin.list[1]
	if not entry then return end
	if entry.provider.OnClick and entry.provider:OnClick(pin, button, entry) then
		if GameTooltip:IsOwned(pin) then OnEnter(pin) end -- (what the click changed, as the selected quest)
		return
	end
	if button == "RightButton" then
		ns.ShowParentMap() -- (on our own map; the game's goes up by a right-click beside the icon)
		return
	end
	-- the place's name (provider:Name, else the entry's), shown by the marker in the world
	local name = entry.provider.Name and entry.provider:Name(entry) or entry.name
	local mapID, x, y = Target(entry)
	-- (set from a pin: its own ring marks the destination, not our map pin)
	ns:ToggleWaypoint(mapID, x, y, type(name) == "string" and name or nil, not entry.provider.yieldToEntries)
end

-- Under the mouse and holding the waypoint (or selected: Quests' IsTracked), a pin shows its entry's
-- selected icon, else our painted ring (ringAny: ns.PinArt), one look of selection for every pin.
local function CreatePin()
	local pin = CreateFrame("Button", nil, canvas)
	pin:SetSize(SIZE, SIZE)
	pin:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	pin.ringAny = true
	pin.Icon = pin:CreateTexture(nil, "ARTWORK")
	pin.Icon:SetAllPoints()
	-- how many places the pin holds: the theme's icon numbers
	pin.Count = F.Theme.IconText(pin:CreateFontString(nil, "OVERLAY"), F.Theme.ICON_TEXT_MIN)
	pin.Count:SetPoint("BOTTOMRIGHT", 4, -2)
	pin:SetScript("OnEnter", OnEnter)
	pin:SetScript("OnLeave", OnLeave)
	pin:SetScript("OnClick", OnClick)
	return pin
end

local function BaseLevel()
	local manager = WorldMapFrame.GetPinFrameLevelsManager and WorldMapFrame:GetPinFrameLevelsManager()
	if manager then
		local ok, level = pcall(manager.GetValidFrameLevel, manager, "PIN_FRAME_LEVEL_FLIGHT_POINT")
		if ok and type(level) == "number" then
			return level
		end
	end
	return canvas:GetFrameLevel() + 100
end


--[[ Layout ]]--

-- Entries of one kind closer than a pin share it: the group whose middle is within a pin of
-- the entry, among those started in its cell and the 8 around it (a grid alone split two
-- entries a pixel apart on each side of a cell line). base: the kind; cx, cy: the cell.
local function NearGroup(base, cx, cy, px, py, cell, width, height)
	for dx = -1, 1 do
		for dy = -1, 1 do
			local group = groupByKey[base + (cx + dx) * 1e5 + (cy + dy)]
			if group and abs(group.x * width - px) < cell and abs(group.y * height - py) < cell then
				return group
			end
		end
	end
end

local function AddGroup(base, entry, cell, width, height)
	local px, py = entry.x * width, entry.y * height
	local cx, cy = floor(px / cell), floor(py / cell)
	local group = NearGroup(base, cx, cy, px, py, cell, width, height)
	local key = base + cx * 1e5 + cy
	if not group and groupByKey[key] then
		group = groupByKey[key] -- (its cell is taken by a group whose middle drifted away)
	end
	if not group then
		groupCount = groupCount + 1
		group = groups[groupCount]
		if not group then
			group = {list = {}}
			groups[groupCount] = group
		end
		group.x, group.y, group.n, group.base = 0, 0, 0, base
		wipe(group.list)
		groupByKey[key] = group
	end
	group.n = group.n + 1
	group.x = group.x + (entry.x - group.x) / group.n
	group.y = group.y + (entry.y - group.y) / group.n
	group.list[group.n] = entry
end

-- Groups closer than a pin once all are made: of one kind, merged (a group's middle drifts
-- as it grows, and could end on another of its kind); of different kinds (a quest giver on a
-- quest of the log), pushed apart until side by side, so none hides another. Their places on
-- screen (px, py, canvas units) are where their pins go.
local function MergeGroups(a, b)
	local n = a.n + b.n
	a.x = (a.x * a.n + b.x * b.n) / n
	a.y = (a.y * a.n + b.y * b.n) / n
	for k = 1, b.n do
		a.list[a.n + k] = b.list[k]
	end
	a.n = n
end

local SETTLE_ROUNDS = 8

-- The groups by screen cell (one pin wide), so each one is only compared with those in its cell
-- and the 8 around it: two closer than a pin are never further apart than that. (Zooming lays
-- out every frame, and a continent holds a couple of hundred groups: comparing every pair was
-- tens of thousands of tests per pass.) The lists are reused between layouts.
local grid, gridLists = {}, {}

local function BuildGrid(cell, onScreen, width, height)
	wipe(grid)
	local used = 0
	for i = 1, groupCount do
		local group = groups[i]
		group.index = i
		local x, y
		if onScreen then
			x, y = group.px, group.py
		else
			x, y = group.x * width, group.y * height
		end
		local key = floor(x / cell) * 1e5 + floor(y / cell)
		local list = grid[key]
		if not list then
			used = used + 1
			list = gridLists[used]
			if not list then
				list = {}
				gridLists[used] = list
			end
			list.n = 0
			grid[key] = list
		end
		list.n = list.n + 1
		list[list.n] = group
	end
end

-- Merges each group with the later ones of its kind closer than a pin; true when any merged.
-- A merged group is marked and moved past the live ones at the end (it stays in the pool).
local function MergePass(cell, width, height)
	BuildGrid(cell, false, width, height)
	local merged = false
	for i = 1, groupCount do
		local a = groups[i]
		if not a.dead then
			local cx, cy = floor(a.x * width / cell), floor(a.y * height / cell)
			for dx = -1, 1 do
				for dy = -1, 1 do
					local list = grid[(cx + dx) * 1e5 + (cy + dy)]
					if list then
						for k = 1, list.n do
							local b = list[k]
							-- (b, later than a, has not moved this pass: its cell is still right)
							if b.index > i and not b.dead and a.base == b.base
								and abs((a.x - b.x) * width) < cell and abs((a.y - b.y) * height) < cell then
								MergeGroups(a, b)
								b.dead = true
								merged = true
							end
						end
					end
				end
			end
		end
	end
	if merged then
		local live = 0
		for i = 1, groupCount do
			local group = groups[i]
			if not group.dead then
				live = live + 1
				groups[i], groups[live] = groups[live], group
			end
		end
		for i = live + 1, groupCount do groups[i].dead = nil end
		groupCount = live
	end
	return merged
end

-- One round of pushing apart the groups closer than a pin; true when any moved. (A pair that
-- comes within reach during the round is met in the next one.)
local function PushRound(cell)
	BuildGrid(cell, true)
	local moved = false
	for i = 1, groupCount do
		local a = groups[i]
		local cx, cy = floor(a.px / cell), floor(a.py / cell)
		for gx = -1, 1 do
			for gy = -1, 1 do
				local list = grid[(cx + gx) * 1e5 + (cy + gy)]
				if list then
					for k = 1, list.n do
						local b = list[k]
						if b.index > i then
							local dx, dy = b.px - a.px, b.py - a.py
							if abs(dx) < cell and abs(dy) < cell then
								local distance = sqrt(dx * dx + dy * dy)
								if distance < cell then
									if distance < cell * 0.01 then -- the same spot: side by side
										dx, dy, distance = 1, 0, 1
									end
									local push = (cell - distance) / 2 / distance
									a.px, a.py = a.px - dx * push, a.py - dy * push
									b.px, b.py = b.px + dx * push, b.py + dy * push
									moved = true
								end
							end
						end
					end
				end
			end
		end
	end
	return moved
end

local function Settle(cell, width, height)
	while MergePass(cell, width, height) do end
	for i = 1, groupCount do
		local group = groups[i]
		group.px, group.py = group.x * width, group.y * height
	end
	for _ = 1, SETTLE_ROUNDS do
		if not PushRound(cell) then break end
	end
end

local function GetPin(index)
	local pin = pins[index]
	if not pin then
		pin = CreatePin()
		pins[index] = pin
	end
	return pin
end

-- A pin shows a place (its entries, where they go): its look only when it shows other entries than
-- before (the art, the gray, the count, the level, the opacity), its size and place each time.
-- True when it now shows another entry (its selection is looked at again then).
local function ShowPin(index, list, x, y, count, width, height, scale, alpha)
	local pin = GetPin(index)
	local entry = list[1]
	pin.list = list
	local changed = pin.shownEntry ~= entry or pin.shownCount ~= count
	if changed then
		pin.shownEntry, pin.shownCount = entry, count
		pin.tracked = nil -- (another entry: Pins:UpdateWaypoint tells)
		ns.PinArt(pin, entry)
		pin.Icon:SetDesaturated(entry.desaturate and true or false)
		local r, g, b = 1, 1, 1
		if entry.tint then r, g, b = F.Theme.RGBA(entry.tint) end
		pin.Icon:SetVertexColor(r, g, b, entry.desaturate and 0.75 or 1)
		pin.Count:SetText(count > 1 and count or "")
		pin:SetFrameLevel(baseLevel + (entry.level or 0))
	end
	if pin.shownAlpha ~= alpha then
		pin.shownAlpha = alpha
		pin:SetAlpha(alpha)
	end
	scale = scale * (entry.scale or 1)
	if pin.shownScale ~= scale then
		pin.shownScale = scale
		pin:SetScale(scale)
	end
	pin:ClearAllPoints()
	pin:SetPoint(entry.anchor or "CENTER", canvas, "TOPLEFT", x * width / scale, -y * height / scale)
	pin:Show()
	-- (each layout step of a zoom: the tooltip again only when the pin shows something else)
	if GameTooltip:IsOwned(pin) and (pin.tipEntry ~= entry or pin.tipCount ~= #list) then
		OnEnter(pin)
	end
	return changed
end

-- The places laid out (Pins:Layout): an entry alone or a cluster, where its pin goes (0-1 on the
-- canvas). Only those in view get a pin (Place): zoomed in on a continent, most of them are out of
-- it, and each pin shown is placed again at every frame of a gliding zoom. Reused between layouts.
local slots, slotCount = {}, 0

local function AddSlot(list, x, y, n)
	slotCount = slotCount + 1
	local slot = slots[slotCount]
	if not slot then
		slot = {single = {}}
		slots[slotCount] = slot
	end
	slot.list, slot.x, slot.y, slot.n = list, x, y, n
	return slot
end

-- What is in view on the canvas (0-1: left, top, right, bottom), told by our own map (Pins:SetView);
-- nil: everything (the game's canvas, which pans by itself, without telling).
local viewRect
-- The part of the canvas whose pins are shown: the view and half a view around it, so a drag or the
-- view following you places them again only once it leaves that part (Pins:Pan).
local covered = {}

function Pins:SetView(rect)
	viewRect = rect
	covered.l = nil
end

local function InView(l, t, r, b)
	return covered.l and l >= covered.l and t >= covered.t and r <= covered.r and b <= covered.b
end

-- The pins on the places in view, for the canvas' scale now. Laid out (Layout) or not (a gliding
-- zoom, a drag: the places stay, only their pins change).
local function Place()
	local canvasScale = canvas:GetScale()
	local width, height = canvas:GetSize()
	if not canvasScale or canvasScale <= 0 or width <= 0 or height <= 0 then return end
	local scale = ns.db.pinScale / canvasScale
	local alpha = ns.db.pinAlpha or 1
	local l, t, r, b = -math.huge, -math.huge, math.huge, math.huge
	local vl, vt, vr, vb
	if viewRect then vl, vt, vr, vb = viewRect() end
	if vl then
		-- (half a view more each side, and a pin: one at the edge shows whole)
		local padX = (vr - vl) / 2 + SIZE * 2 * scale / width
		local padY = (vb - vt) / 2 + SIZE * 2 * scale / height
		l, t, r, b = vl - padX, vt - padY, vr + padX, vb + padY
		covered.l, covered.t, covered.r, covered.b = l, t, r, b
	else
		covered.l = nil
	end
	local index, changed = 0, false
	for i = 1, slotCount do
		local slot = slots[i]
		local x, y = slot.x, slot.y
		if x >= l and x <= r and y >= t and y <= b then
			index = index + 1
			if ShowPin(index, slot.list, x, y, slot.n, width, height, scale, alpha) then changed = true end
		end
	end
	for i = index + 1, shownCount do
		local pin = pins[i]
		pin:Hide()
		pin.list, pin.shownEntry = nil, nil
	end
	shownCount = index
	return changed
end

function Pins:Layout()
	if not canvas or not WorldMapFrame:IsShown() then return end
	local canvasScale = canvas:GetScale()
	local width, height = canvas:GetSize()
	if not canvasScale or canvasScale <= 0 or width <= 0 or height <= 0 then return end
	-- clusters: entries closer than one pin on screen share a pin
	local cell = SIZE * ns.db.pinScale / canvasScale

	groupCount = 0
	slotCount = 0
	wipe(groupByKey)
	for i = 1, #entries do
		local entry = entries[i]
		if entry.cluster then
			AddGroup((entry.clusterKey or entry.provider.index) * 1e10, entry, cell, width, height)
		else
			local slot = AddSlot(nil, entry.x, entry.y, 1)
			slot.single[1] = entry
			slot.list = slot.single
		end
	end
	Settle(cell, width, height)
	for i = 1, groupCount do
		local group = groups[i]
		AddSlot(group.list, group.px / width, group.py / height, group.n)
	end
	for i = slotCount + 1, #slots do
		slots[i].list = nil -- (let the old entries go)
	end
	Place()
	self:UpdateWaypoint()
end

-- The pins kept at their size on screen for the canvas' new scale, each place where it was laid
-- out: what our map does at each frame of a gliding zoom (no clusters made again: Pins:Layout once
-- the zoom settles). The places coming into view get their pin.
function Pins:Rescale()
	if not canvas or not WorldMapFrame:IsShown() then return end
	if Place() then self:UpdateWaypoint() end
end

-- Our map moved at the same scale (a drag, the view following you): the pins only when the view
-- left the part placed last time.
function Pins:Pan()
	if not (canvas and viewRect and slotCount > 0 and WorldMapFrame:IsShown()) then return end
	local l, t, r, b = viewRect()
	if not l or InView(l, t, r, b) then return end
	if Place() then self:UpdateWaypoint() end
end

-- Marks the pin holding the current waypoint: its selected icon, else a ring. Only the one nearest
-- to it (within NEAR): its neighbours stay as they are, even a few yards away.
local trackContext = {} -- (what IsTracked reads once per call: see LogQuests:IsTracked, OwnMapPins.lua)
function Pins:UpdateWaypoint()
	local wmap, wx, wy = ns:GetWaypoint()
	wipe(trackContext)
	local best, bestDistance
	if wmap then
		for i = 1, shownCount do
			local pin = pins[i]
			for _, entry in ipairs(pin.list) do
				local map, x, y = Target(entry)
				if map == wmap and x and y then
					local distance = math.max(math.abs(x - wx), math.abs(y - wy))
					if distance < NEAR and (not bestDistance or distance < bestDistance) then
						best, bestDistance = pin, distance
					end
				end
			end
		end
	end
	for i = 1, shownCount do
		local pin = pins[i]
		local tracked = pin == best
		if not tracked then
			for _, entry in ipairs(pin.list) do
				local provider = entry.provider
				if provider.IsTracked and provider:IsTracked(entry, trackContext) then
					tracked = true
					break
				end
			end
		end
		pin.tracked = tracked
		ns.PinArt(pin, pin.list[1])
	end
end


--[[ Refresh ]]--

-- A provider with yieldToEntries (the waypoint's): its entry goes away where another entry is at the
-- same place. The destination is then that entry's ring alone, never a second mark over it.
local function DropYielding()
	local count, kept = #entries, 0
	for i = 1, count do
		local entry = entries[i]
		local keep = true
		if entry.provider.yieldToEntries and entry.x and entry.y then
			for j = 1, count do
				local other = entries[j]
				if not other.provider.yieldToEntries and other.x and other.y
					and math.abs(other.x - entry.x) < NEAR and math.abs(other.y - entry.y) < NEAR then
					keep = false
					break
				end
			end
		end
		if keep then
			kept = kept + 1
			entries[kept] = entry
		end
	end
	for i = count, kept + 1, -1 do
		entries[i] = nil
	end
end

local function Add(entry)
	entries[#entries + 1] = entry
end

local function CollectFrom(provider, info)
	local first = #entries + 1
	provider:Collect(currentMap, info, Add)
	for i = first, #entries do
		entries[i].provider = provider
	end
end

function Pins:Refresh()
	if not canvas then return end
	if not WorldMapFrame:IsShown() then
		dirty = true
		return
	end
	dirty = false
	currentMap = ns.ShownMapID()
	wipe(entries)
	local info = currentMap and C_Map.GetMapInfo(currentMap)
	if info then
		for _, provider in ipairs(providers) do
			if not provider.miniOnly and provider:IsEnabled() then
				CollectFrom(provider, info)
			end
		end
		DropYielding()
	end
	self:Layout()
end

-- Only one provider's entries collected again, the others' kept as they were (the waypoint's when it
-- moves: OwnMapPins.lua). Only for a provider whose entries yield to the others' (yieldToEntries):
-- another one's could have hidden an entry that yields, which only a whole refresh brings back.
function Pins:RefreshProvider(provider)
	if not canvas then return end
	if not provider.yieldToEntries or dirty or not WorldMapFrame:IsShown() or ns.ShownMapID() ~= currentMap then
		return self:Refresh()
	end
	local count, kept = #entries, 0
	for i = 1, count do
		local entry = entries[i]
		if entry.provider ~= provider then
			kept = kept + 1
			entries[kept] = entry
		end
	end
	for i = count, kept + 1, -1 do
		entries[i] = nil
	end
	local info = currentMap and C_Map.GetMapInfo(currentMap)
	if info and not provider.miniOnly and provider:IsEnabled() then
		CollectFrom(provider, info)
	end
	DropYielding()
	self:Layout()
end


--[[ Entries kept by map ]]--

-- A provider whose entries change only with its own data or an option (the data files, what was
-- learned in play) builds a map's entries once and gives the same tables again at the next refresh,
-- here and on the minimap (Minimap/Pins.lua): Pins:Remember(provider, [variant]) wraps its Collect.
-- They are kept until its data changes (Pins:MarkDirty(provider)) or an option does (Pins:MarkDirty()
-- with no provider: every provider's are let go). variant(provider, mapID, info, context): what else
-- tells its entries apart on one map (the character's side, the minimap's tracking...), or nil: not
-- kept, collected each time. The wrapped Collect may return false: this map's entries are live (the
-- game's own list), not kept. Those who read the entries never change them (only the same provider
-- and the same target are set again: Pins:Refresh, AddCandidate in Minimap/Pins.lua).
local KEEP_MAPS = 16 -- maps kept per provider, then all let go (a continent holds thousands of gathering places)
local remembered = {} -- provider -> {byKey = {key -> its entries}, count}

local function Forget(provider)
	local kept = remembered[provider]
	if kept then
		wipe(kept.byKey)
		kept.count = 0
	end
end

function Pins:Remember(provider, variant)
	local collect = provider.Collect
	local kept = {byKey = {}, count = 0}
	remembered[provider] = kept
	provider.Collect = function(self, mapID, info, add, context)
		local key = mapID
		if variant then
			local part = variant(self, mapID, info, context)
			if part == nil then return collect(self, mapID, info, add, context) end
			key = mapID .. ":" .. tostring(part)
		end
		local list = kept.byKey[key]
		if not list then
			list = {}
			local live = collect(self, mapID, info, function(entry) list[#list + 1] = entry end, context)
			if live ~= false then
				if kept.count >= KEEP_MAPS then
					wipe(kept.byKey)
					kept.count = 0
				end
				kept.byKey[key] = list
				kept.count = kept.count + 1
			end
		end
		for i = 1, #list do
			add(list[i])
		end
	end
end

-- Something a provider shows changed (quest log, level, settings). provider: only its own data (its
-- entries kept by map are let go: Pins:Remember); none: an option, every provider's.
function Pins:MarkDirty(provider)
	if provider then
		Forget(provider)
	else
		for each in pairs(remembered) do
			Forget(each)
		end
	end
	dirty = true
	ns:Fire("PinsDirty")
	if WorldMapFrame and WorldMapFrame:IsShown() then
		ns:Defer("pins", function() Pins:Refresh() end, 0.2)
	end
end


-- The frame the pins sit on: the game's canvas, or our own map's (OwnMap.lua). level: the
-- pins' base frame level (default: the game's for flight points).
function Pins:SetHost(frame, level)
	if frame == canvas then return end
	canvas = frame
	baseLevel = level or BaseLevel()
	for _, pin in ipairs(pins) do
		pin:SetParent(frame)
		pin.shownEntry, pin.shownScale = nil, nil -- (its level and scale set again on the new canvas)
	end
	self:Refresh()
end


-- /foui map pinos: the game's pins under the cursor on the world map (to tell where an icon
-- comes from): template, art and what the pin knows about itself.
local function PinArtOf(pin)
	for _, region in ipairs({pin:GetRegions()}) do
		if region:GetObjectType() == "Texture" and region:IsShown() then
			local atlas = region.GetAtlas and region:GetAtlas()
			if ns.issecret(atlas) then return "(secret)" end
			if atlas and atlas ~= "" then return "atlas " .. tostring(atlas) end
			local texture = region:GetTexture()
			if ns.issecret(texture) then return "(secret)" end
			if texture then return "texture " .. tostring(texture) end
		end
	end
	return "-"
end

local function DumpLine(pin, template)
	local info = pin.poiInfo or pin.vignetteInfo or pin.questInfo
	local name = info and (info.name or info.title) or pin.name or pin.questID
	local extra = ""
	if pin.poiInfo then
		extra = (" atlas=%s index=%s"):format(tostring(pin.poiInfo.atlasName), tostring(pin.poiInfo.textureIndex))
	end
	ns:Print(("%s  |cff999999%s%s|r  %s"):format(tostring(template or pin.pinTemplate or pin:GetDebugName()),
		PinArtOf(pin), extra, name and tostring(name) or ""))
end

-- The game's shown pins on the world map, {pin, template} each: from its pin pools
-- (this client has no EnumerateAllPins).
local function ShownPins()
	local list = {}
	local pools = WorldMapFrame.pinPools
	if type(pools) == "table" then
		for template, pool in pairs(pools) do
			if type(pool) == "table" and pool.EnumerateActive then
				for pin in pool:EnumerateActive() do
					if pin:IsVisible() then list[#list + 1] = {pin = pin, template = template} end
				end
			end
		end
	elseif WorldMapFrame.EnumerateAllPins then
		for pin in WorldMapFrame:EnumerateAllPins() do
			if pin:IsVisible() then list[#list + 1] = {pin = pin, template = pin.pinTemplate} end
		end
	end
	-- our own pins (on our map the game's are hidden): "ForeverUI" and the entry's name
	for i = 1, shownCount do
		local pin = pins[i]
		local entry = pin and pin.list and pin.list[1]
		if entry and pin:IsVisible() then
			list[#list + 1] = {pin = pin, template = "ForeverUI " .. tostring(entry.name or entry.questID or "")}
		end
	end
	-- other addons' frames our own map took onto itself (OwnMap.lua): named "addon: <its name>"
	local foreign = ns.OwnMap and ns.OwnMap.ForeignFrames and ns.OwnMap:ForeignFrames()
	if type(foreign) == "table" then
		for frame in pairs(foreign) do
			if frame:IsVisible() then
				list[#list + 1] = {pin = frame, template = "addon: " .. tostring(frame:GetName() or frame:GetDebugName())}
			end
		end
	end
	return list
end

-- all: every pin of the shown map but the quests', wherever the cursor is.
function Pins:DumpUnderCursor(all)
	if not WorldMapFrame:IsShown() then
		ns:Print(ns.L.PINS_DUMP_OPEN)
		return
	end
	local shown = ShownPins()
	if all then
		local count = 0
		for _, item in ipairs(shown) do
			if item.template ~= "QuestPinTemplate" and count < 40 then
				count = count + 1
				DumpLine(item.pin, item.template)
			end
		end
		if count == 0 then ns:Print(ns.L.PINS_DUMP_NONE) end
		return
	end
	local cx, cy = GetCursorPosition()
	local found = {}
	for _, item in ipairs(shown) do
		local pin = item.pin
		local x, y = pin:GetCenter()
		local scale = pin:GetEffectiveScale()
		if x then
			local distance = math.max(math.abs(x * scale - cx), math.abs(y * scale - cy))
			if distance < 40 then
				found[#found + 1] = {distance = distance, pin = pin, template = item.template}
			end
		end
	end
	table.sort(found, function(a, b) return a.distance < b.distance end)
	if #found == 0 then
		ns:Print(ns.L.PINS_DUMP_NONE)
		return
	end
	for i = 1, math.min(#found, 6) do
		DumpLine(found[i].pin, found[i].template)
	end
end

ns:On("Login", function()
	canvas = WorldMapFrame:GetCanvas()
	baseLevel = BaseLevel()
	-- (our own map tells its own changes, after building the new map)
	hooksecurefunc(WorldMapFrame, "OnMapChanged", function()
		if not (ns.OwnMap and ns.OwnMap:IsActive()) then Pins:Refresh() end
	end)
	ns:On("ShownMapChanged", function() Pins:Refresh() end)
	-- (the game's canvas: nothing of ours on it while our own map is on)
	local function GameLayout()
		if not (ns.OwnMap and ns.OwnMap:IsActive()) then Pins:Layout() end
	end
	if WorldMapFrame.OnCanvasScaleChanged then
		hooksecurefunc(WorldMapFrame, "OnCanvasScaleChanged", GameLayout)
	end
	if WorldMapFrame.OnCanvasSizeChanged then
		hooksecurefunc(WorldMapFrame, "OnCanvasSizeChanged", GameLayout)
	end
	WorldMapFrame:HookScript("OnShow", function()
		if dirty or ns.ShownMapID() ~= currentMap then
			Pins:Refresh()
		end
	end)
end)

ns:On("WaypointChanged", function()
	if WorldMapFrame:IsShown() then
		Pins:UpdateWaypoint()
	end
end)
