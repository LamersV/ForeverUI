--[[
	ForeverMap: our own map's breadcrumb (OwnMap.lua is the view; the files of our map are listed
	there).
--]]

local _, F = ...
local ns = F.Map
local OwnMap = ns.OwnMap
local S = ns.OwnMapState

--[[ Our breadcrumb ]]--

-- The game's breadcrumb (map.NavBar, dressed by Blizzard/WorldMap.lua) follows the game's map,
-- and ours moves by itself (Core.lua, ShownMapID): opened into a zone from ours, the game's
-- still said "World" and gave no way back. While ours is on, a breadcrumb of ours lies over the
-- game's (faded, its clicks caught by ours): the shown map and the maps above it, each a theme
-- button that opens it on our map; the shown one disabled, as the game's last crumb. In the look the
-- skin gives the game's crumbs (Blizzard/WorldMap.lua, PaintCrumb): gold names (brighter under the
-- mouse), the shown one in the selected look with a light name, the theme's chevron between them.
-- As on the game's crumbs, a crumb whose map has others beside it (the zones of the same continent,
-- the continents of the world) ends in an arrow: a menu of them, its own one marked, a click opens
-- one on our map (OpenSiblings).
local T = F.Theme
local COSMIC = Enum.UIMapType and Enum.UIMapType.Cosmic or 0
local CRUMB_H = T.size.controlSmall + 2 -- (the dressed game crumbs' boxes: 22)
local CRUMB_GAP, CRUMB_MAX = T.space.lg, 6
local CHEVRON = 10 -- (as on the dressed game crumbs)
local ARROW_W = T.size.controlSmall -- the arrow's part at a crumb's right end
local crumbBar
local crumbs, chevrons = {}, {}

local function CrumbOnState(self, state)
	local token = self.crumbCurrent and "text" or ((state == "hover" or state == "pressed") and "gold" or "title")
	self.fuiLabel:SetTextColor(T.RGBA(token))
	-- (pressed: sinks a pixel, as UI.Button; with the arrow, centred on the part left of it)
	local shift = self.crumbArrow and self.crumbArrow:IsShown() and -ARROW_W / 2 or 0
	self.fuiLabel:SetPoint("CENTER", shift, state == "pressed" and -1 or 0)
end

-- The maps beside a map, under the same parent: those the game lists in its crumbs' menus
-- (C_Map.IsMapValidForNavBarDropdown; without it, those of the same kind), by name. Read once per
-- parent (the maps do not change in a session).
local siblingsOf = {}
local function Siblings(parentID, mapType)
	if type(parentID) ~= "number" or parentID <= 0 then return nil end
	local key = parentID .. ":" .. tostring(mapType)
	local list = siblingsOf[key]
	if list then return list end
	list = {}
	local ok, children = pcall(C_Map.GetMapChildrenInfo, parentID)
	local valid = C_Map.IsMapValidForNavBarDropdown
	for _, child in ipairs(ok and type(children) == "table" and children or {}) do
		local id, name = child.mapID, child.name
		if type(id) == "number" and type(name) == "string" and name ~= "" then
			local fits
			if valid then
				local okValid, yes = pcall(valid, id)
				fits = okValid and yes == true
			else
				fits = child.mapType == mapType
			end
			if fits then list[#list + 1] = {id = id, name = name, fold = F.Fold(name)} end
		end
	end
	table.sort(list, function(a, b) return a.fold < b.fold end)
	siblingsOf[key] = list
	return list
end

-- The maps a crumb's arrow lists (its own among them), or nil when it has none beside it.
local function MenuOf(id)
	local info = C_Map.GetMapInfo(id)
	if not info then return nil end
	local list = Siblings(info.parentMapID, info.mapType)
	if not list or #list < 2 then return nil end
	for _, item in ipairs(list) do
		if item.id == id then return list, info.parentMapID end
	end
	return nil
end

local function OpenSiblings(arrow)
	local id = arrow:GetParent().crumbMap
	local list, parentID = MenuOf(id)
	if not (list and MenuUtil and MenuUtil.CreateContextMenu) then return end
	local parent = C_Map.GetMapInfo(parentID)
	MenuUtil.CreateContextMenu(arrow, function(_, root)
		if parent and parent.name then root:CreateTitle(parent.name) end
		for _, item in ipairs(list) do
			root:CreateRadio(item.name, function() return item.id == id end, function()
				OwnMap:ShowMap(item.id)
				return MenuResponse and MenuResponse.Close -- (as the game's crumb menus: closed once chosen)
			end)
		end
	end)
end

local function Crumb(index)
	local button = crumbs[index]
	if button then return button end
	button = F.UI.Button(crumbBar, {height = CRUMB_H, onClick = function(self)
		if self.crumbMap then OwnMap:ShowMap(self.crumbMap) end
	end})
	button.fuiLabelColor = "title"
	button.fuiOnState = CrumbOnState
	-- the arrow at its right end, behind a soft divider (as the skin dresses the game's crumbs' arrows)
	local arrow = F.UI.IconButton(button, {icon = "chevron", size = ARROW_W, iconSize = T.size.glyphTiny,
		onClick = OpenSiblings})
	arrow:SetPoint("RIGHT", button, "RIGHT", -1, 0)
	local divider = T.Skin.Line(arrow, "rimSoft", true, "OVERLAY")
	divider:SetPoint("LEFT", arrow, "LEFT", 0, 0)
	divider:SetHeight(T.size.glyph)
	arrow:Hide()
	button.crumbArrow = arrow
	crumbs[index] = button
	if index > 1 then
		local chevron = T.Skin.Glyph(crumbBar, "chevron", CHEVRON, "OVERLAY", nil, "textMuted")
		F.SkinKit.PointChevron(chevron, "right")
		chevrons[index] = chevron
	end
	return button
end

local function UpdateCrumbs()
	local map = S.map
	local nav = map and map.NavBar
	if not nav then return end
	if not OwnMap:IsActive() then
		if crumbBar then crumbBar:Hide() end
		nav:SetAlpha(1)
		return
	end
	if not crumbBar then
		-- (on the window, not on the faded bar: a child would fade with it)
		crumbBar = CreateFrame("Frame", nil, map)
		crumbBar:SetAllPoints(nav)
		crumbBar:EnableMouse(true) -- (the game's crumbs, faded under it, take no click)
	end
	crumbBar:SetFrameStrata(nav:GetFrameStrata())
	crumbBar:SetFrameLevel(nav:GetFrameLevel() + 60)
	nav:SetAlpha(0)
	-- the shown map and the maps above it (the cosmic one is not shown, as by the game's)
	local chain, id = {}, OwnMap:MapID()
	while type(id) == "number" and id > 0 and #chain < CRUMB_MAX do
		local info = C_Map.GetMapInfo(id)
		if not info or info.mapType == COSMIC then break end
		table.insert(chain, 1, {id = id, name = info.name})
		id = info.parentMapID
	end
	local x = 0
	for index, item in ipairs(chain) do
		local button = Crumb(index)
		button.crumbMap = item.id
		button:SetText(item.name or "")
		-- (its arrow when its map has others beside it: the crumb that much wider)
		local menu = MenuOf(item.id) ~= nil
		button.crumbArrow:SetShown(menu)
		if menu then button:SetWidth(button:GetWidth() + ARROW_W) end
		button:ClearAllPoints()
		if index > 1 then
			chevrons[index]:ClearAllPoints()
			chevrons[index]:SetPoint("CENTER", crumbBar, "LEFT", x + CRUMB_GAP / 2, 0)
			chevrons[index]:Show()
			x = x + CRUMB_GAP
		end
		button:SetPoint("LEFT", crumbBar, "LEFT", x, 0)
		x = x + button:GetWidth()
		-- (the shown map: selected look, nothing to open; a crumb may be the shown one in one chain and
		-- a map above it in the next)
		local current = index == #chain
		button.crumbCurrent = current
		T.Skin.SetStyle(button, current and "selected" or "button")
		button:SetEnabled(not current)
		F.UI.Refresh(button)
		button:Show()
	end
	for index = #chain + 1, #crumbs do
		crumbs[index]:Hide()
		if chevrons[index] then chevrons[index]:Hide() end
	end
	crumbBar:Show()
end

ns:On("ShownMapChanged", function() F.Call(UpdateCrumbs) end)
