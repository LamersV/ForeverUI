--[[
	ForeverMap: the destinations beside the flight master's map (docs/PLANO-JANELAS.md 4,
	docs/interfaces/voo.html).

	A drawer of ours at the right of the game's flight map (TaxiFrame), as high as it: where you are,
	then every place a flight can take you now, the favourites first, then by zone: the name, how
	long the flight takes (Map/FlightTimer.lua's estimate: the character's own last flight of the
	route, else its hops added up) and its price (red beyond the money). Search by name or zone
	(no accents, any case). The star keeps a place among the favourites (for the account).
	Under the mouse, the route lights up on the map as when the mouse is on its point (the game's
	TaxiNodeOnButtonEnter on that point's button; the skin and the flight timer follow it too); a
	click flies there (TakeTaxiNode, not protected).

	The flight map's slots (NumTaxiNodes, TaxiNodeGetType, TaxiNodeName, TaxiNodeCost) are read
	each time it opens (TaxiFrame's OnShow); the drawer is a child of TaxiFrame, so it shows, hides
	and scales with it. Nothing is written on the game's frames. Option: Map > Information > "The
	destinations beside the flight map" (flightList), the favourites in ns.db.flightFavorites.
--]]

local _, F = ...
local ns = F.Map
local T = F.Theme
local Skin = T.Skin
local UI = F.UI
local L = F.L

local ipairs = ipairs
local sort, wipe = table.sort, wipe

F.AddStrings({
	FLT_TITLE = "Destinations",
	FLT_HERE = "You are at %s",
	FLT_SEARCH = "Place or zone",
	FLT_FAVORITES = "Favourites",
	FLT_STAR_TIP = "Click: keep among the favourites (or take it out).",
	FLT_FLY_TIP = "Click: fly there.",
	FLT_UNKNOWN_TIME = "time unknown",
	FLT_NONE = "No flight from here yet: talk to the flight masters on the way to learn their points.",
	FLT_NO_MATCH = "No place matches.",
	FLT_COUNT = "%d places",
	OPT_FLIGHT_LIST = "The destinations beside the flight map",
	OPT_FLIGHT_LIST_TIP = "At the flight master, a list at the right of the map: every place you can fly to now, with the time and the price, search, favourites; a click flies there.",
}, {
	FLT_TITLE = "Destinos",
	FLT_HERE = "Você está em %s",
	FLT_SEARCH = "Lugar ou zona",
	FLT_FAVORITES = "Favoritos",
	FLT_STAR_TIP = "Clique: guarda nos favoritos (ou tira).",
	FLT_FLY_TIP = "Clique: voa para lá.",
	FLT_UNKNOWN_TIME = "tempo desconhecido",
	FLT_NONE = "Nenhum voo daqui ainda: fale com os mestres de voo pelo caminho para aprender os pontos.",
	FLT_NO_MATCH = "Nenhum lugar com essa busca.",
	FLT_COUNT = "%d lugares",
	OPT_FLIGHT_LIST = "Os destinos ao lado do mapa de voo",
	OPT_FLIGHT_LIST_TIP = "No mestre de voo, uma lista à direita do mapa: todo lugar para onde dá para voar agora, com o tempo e o preço, busca, favoritos; um clique voa para lá.",
})

local FlightList = {}
ns.FlightList = FlightList

local PANE_W = 300
local PAD, GAP, SMALL = T.space.md, T.space.sm, T.space.xs
local ROW = 34
local STAR = 16

local pane, list, here, search, count
local R = {view = {}, all = {}}


--[[ The destinations ]]--

-- "Stormwind, Elwynn" -> "Stormwind", "Elwynn"
local function Split(name)
	local place, zone = name:match("^(.-),%s*(.+)$")
	if place and place ~= "" then return place, zone end
	return name, nil
end

-- every reachable slot of the open flight map: {slot, name, place, zone, cost, seconds, own, fold}
local function Read()
	local all = R.all
	wipe(all)
	R.here = nil
	if not (NumTaxiNodes and TaxiNodeGetType and TaxiNodeName) then return end
	local timer = ns.FlightTimer
	local ids = timer and timer.NodeIDs and timer.NodeIDs() or nil
	for slot = 1, NumTaxiNodes() or 0 do
		local kind = TaxiNodeGetType(slot)
		local name = F.ReadableText(TaxiNodeName(slot))
		if name and kind == "CURRENT" then
			R.here = name
		elseif name and kind == "REACHABLE" then
			local place, zone = Split(name)
			local entry = {slot = slot, name = name, place = place, zone = zone or "",
				cost = F.ReadableNumber(TaxiNodeCost and TaxiNodeCost(slot)) or 0}
			if timer and timer.Estimate then
				local ok, seconds, _, _, own = pcall(timer.Estimate, timer, slot, ids)
				if ok then entry.seconds, entry.own = seconds, own end
			end
			entry.fold = F.Fold(name)
			all[#all + 1] = entry
		end
	end
end

local function ByZone(a, b)
	if a.zone ~= b.zone then return a.zone < b.zone end
	return a.place < b.place
end

local function Fill()
	if not (pane and pane:IsShown()) then return end
	local view, query = R.view, R.query
	wipe(view)
	local favorites, others = {}, {}
	local stars = ns.db.flightFavorites
	for _, entry in ipairs(R.all) do
		if not query or query == "" or entry.fold:find(query, 1, true) then
			if stars[entry.name] then favorites[#favorites + 1] = entry else others[#others + 1] = entry end
		end
	end
	sort(favorites, ByZone)
	sort(others, ByZone)
	if #favorites > 0 then
		view[#view + 1] = {header = true, text = L.FLT_FAVORITES}
		for _, entry in ipairs(favorites) do view[#view + 1] = entry end
	end
	local zone
	for _, entry in ipairs(others) do
		if entry.zone ~= zone then
			zone = entry.zone
			view[#view + 1] = {header = true, text = zone ~= "" and zone or "?"}
		end
		view[#view + 1] = entry
	end
	list:SetData(view)
	list.fuiEmpty:SetText(#R.all == 0 and L.FLT_NONE or L.FLT_NO_MATCH)
	here:SetText(R.here and L.FLT_HERE:format(T.Paint("text", R.here)) or "")
	count:SetText(#R.all > 0 and L.FLT_COUNT:format(#R.all) or "")
end


--[[ The rows ]]--

local function TimeText(entry)
	local timer = ns.FlightTimer
	if entry.seconds and timer and timer.Clock then
		local clock = timer.Clock(entry.seconds)
		return entry.own and T.Paint("accent", clock) or clock
	end
	return T.Paint("textMuted", L.FLT_UNKNOWN_TIME)
end

-- the route on the map, as the mouse on its point would draw it (the game's own function, on the
-- game's own button: the skin and the flight timer follow it as they always do)
local function MapButton(entry)
	local button = entry and _G["TaxiButton" .. entry.slot]
	return F.IsFrame(button) and button or nil
end

local function ShowRoute(entry)
	local button = MapButton(entry)
	if button and type(TaxiNodeOnButtonEnter) == "function" then F.Call(TaxiNodeOnButtonEnter, button) end
end

local function HideRoute(entry)
	local button = MapButton(entry)
	GameTooltip:Hide()
	if button and type(TaxiNodeOnButtonLeave) == "function" then F.Call(TaxiNodeOnButtonLeave, button) end
	if type(DrawOneHopLines) == "function" then F.Call(DrawOneHopLines) end
end

local function BuildRow(row)
	row.star = CreateFrame("Button", nil, row)
	row.star:SetSize(STAR, STAR)
	row.star:SetPoint("LEFT", SMALL, 0)
	row.star.glyph = Skin.Glyph(row.star, "star", STAR - 2, "OVERLAY", nil, "textMuted")
	row.star.glyph:SetPoint("CENTER")
	row.star:SetScript("OnClick", function(self)
		local entry = self:GetParent().fuiData
		if not entry or entry.header then return end
		T.Play("click")
		local stars = ns.db.flightFavorites
		stars[entry.name] = (not stars[entry.name]) or nil
		Fill()
	end)
	UI.AttachTooltip(row.star, L.FLT_STAR_TIP)
	row.cost = UI.Label(row, nil, "Body")
	row.cost:SetPoint("TOPRIGHT", -GAP, -4)
	row.cost:SetJustifyH("RIGHT")
	row.time = UI.Label(row, nil, "Number")
	row.time:SetPoint("BOTTOMRIGHT", -GAP, 4)
	row.time:SetJustifyH("RIGHT")
	row.name = UI.Label(row, nil, "Body")
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
	row.zone = UI.Label(row, nil, "SmallText")
	row.zone:SetJustifyH("LEFT")
	row.zone:SetWordWrap(false)
	row:HookScript("OnEnter", function(self)
		local entry = self.fuiData
		if entry and not entry.header then ShowRoute(entry) end
	end)
	row:HookScript("OnLeave", function(self)
		local entry = self.fuiData
		if entry and not entry.header then HideRoute(entry) end
	end)
end

local function UpdateRow(row, item)
	row.name:ClearAllPoints()
	if item.header then
		row.star:Hide()
		row.cost:SetText("")
		row.time:SetText("")
		row.zone:Hide()
		row.name:SetPoint("LEFT", GAP, 0)
		row.name:SetPoint("RIGHT", -GAP, 0)
		row.name:SetText(item.text)
		row.name:SetTextColor(T.RGBA("title"))
		return
	end
	row.star:Show()
	local starred = ns.db.flightFavorites[item.name] == true
	row.star.glyph:SetVertexColor(T.RGBA(starred and "gold" or "textMuted"))
	row.star.glyph:SetAlpha(starred and 1 or 0.5)
	row.name:SetPoint("TOPLEFT", row.star, "TOPRIGHT", GAP, 2)
	row.name:SetPoint("RIGHT", row.cost, "LEFT", -GAP, 0)
	row.name:SetText(item.place)
	row.name:SetTextColor(T.RGBA("text"))
	row.zone:Show()
	row.zone:ClearAllPoints()
	row.zone:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2)
	row.zone:SetPoint("RIGHT", row.time, "LEFT", -GAP, 0)
	row.zone:SetText(item.zone)
	local coins = F.SkinKit.Coins(item.cost)
	row.cost:SetText(item.cost > (F.ReadableNumber(GetMoney()) or 0) and T.Paint("danger", coins) or coins)
	row.time:SetText(TimeText(item))
end

local function ClickRow(_, item)
	if not item or item.header then return end
	if TakeTaxiNode then
		HideRoute(item)
		TakeTaxiNode(item.slot)
	end
end


--[[ The drawer ]]--

local function Build(window)
	pane = CreateFrame("Frame", nil, window)
	pane:SetWidth(PANE_W)
	pane:SetPoint("TOPLEFT", window, "TOPRIGHT", GAP, 0)
	pane:SetPoint("BOTTOMLEFT", window, "BOTTOMRIGHT", GAP, 0)
	pane:EnableMouse(true)
	Skin.Window(pane)

	local title = UI.Label(pane, L.FLT_TITLE, "Title")
	title:SetPoint("TOPLEFT", PAD, -T.space.sm)
	title:SetHeight(T.size.titleBar - T.space.sm * 2)
	count = UI.Label(pane, nil, "Small")
	count:SetPoint("RIGHT", pane, "TOPRIGHT", -PAD, -T.size.titleBar / 2)
	local line = Skin.Line(pane, "rimSoft")
	line:SetPoint("TOPLEFT", T.space.sm, -T.size.titleBar)
	line:SetPoint("TOPRIGHT", -T.space.sm, -T.size.titleBar)

	here = UI.Label(pane, nil, "Small")
	here:SetPoint("TOPLEFT", PAD, -(T.size.titleBar + GAP))
	here:SetPoint("RIGHT", -PAD, 0)
	here:SetJustifyH("LEFT")
	here:SetWordWrap(false)
	search = UI.SearchBox(pane, {placeholder = L.FLT_SEARCH,
		onChange = function(text)
			R.query = F.Fold(text)
			Fill()
		end})
	search:SetPoint("TOPLEFT", here, "BOTTOMLEFT", 0, -GAP)
	search:SetPoint("RIGHT", -PAD, 0)
	list = UI.List(pane, {rowHeight = ROW, spacing = 2, empty = L.FLT_NONE,
		build = BuildRow, update = UpdateRow, onClick = ClickRow})
	list:SetPoint("TOPLEFT", search, "BOTTOMLEFT", 0, -GAP)
	list:SetPoint("BOTTOMRIGHT", -PAD, PAD)
	pane:Hide()
end

local function OnMapShow(window)
	if not ns.db.flightList then
		if pane then pane:Hide() end
		return
	end
	if not pane then Build(window) end
	R.query = nil
	search:SetValue("", true)
	Read()
	pane:Show()
	Fill()
end

-- the option changed (Map/Settings.lua)
function FlightList:Apply()
	local window = _G.TaxiFrame
	if not (F.IsFrame(window) and window:IsShown()) then return end
	if ns.db.flightList then OnMapShow(window) elseif pane then pane:Hide() end
end

ns:On("Loaded", function()
	local window = _G.TaxiFrame
	if not F.IsFrame(window) then return end
	window:HookScript("OnShow", function(self) F.Call(OnMapShow, self) end)
end)
