--[[
	ForeverMap: the herbs and ore you gathered, on the world map and the minimap.

	Learned from your own play, never from a database: each time a character of the account
	gathers a herb (Herb Gathering) or a vein (Mining), the place is kept, by the player's own
	position when the cast ends (you stand by the node). Places of one kind close together
	(NEAR of the map) are one node: how many times it was gathered, when last, and the names
	seen there (a vein can be copper one day and tin the next).

	How a gather is told: UNIT_SPELLCAST_SENT gives the spell and the name of what it is cast on;
	UNIT_SPELLCAST_SUCCEEDED of that cast keeps the place. The spell is known by its name and its
	icon (the client's own for Herb Gathering 2366 and Mining 2575), so the ranks and this
	client's own IDs need no list. Never inside an instance (no position there).

	Fishing schools are not learned: nothing the client gives tells a cast into a school from one
	into open water.

	A page of the character window lists them by zone (below; /foui map gather opens it).

	Saved per account in ForeverUIDB.map.gatherNodes: [zone map ID] = list of
	{x, y, kind ("herb" / "ore"), names = {[name] = times}, count, last}. At most MAX_PER_MAP in a
	zone (the oldest go first). Shown only for what this character can gather (the option
	gatherOnlyMine; the profession tracking spells, as the glow's check), with our painted marker
	icons, smaller than the other pins and grouped among themselves (one provider).
--]]

local _, F = ...
local ns = F.Map
local Pins = ns.Pins

local Gathering = {}
ns.Gathering = Gathering

F.AddStrings({
	GATHER_HERB = "Herb",
	GATHER_ORE = "Ore",
	GATHER_TIMES = "Gathered %d times, last %s",
	GATHER_TIMES_ONE = "Gathered once, %s",
	GATHER_APPROX = "Where you stood: near the node.",
	GATHER_CLEARED = "gathering places forgotten.",
	GATHER_REPORT = "%d gathering places kept (%d herbs, %d ore) in %d zones.",
	OPT_GATHER = "Herbs and ore you gathered",
	OPT_GATHER_TIP = "Each place a character of yours gathered a herb or mined a vein, on the world map and the minimap. Learned as you play.",
	OPT_GATHER_MINE = "Only what this character can gather",
	OPT_GATHER_MINE_TIP = "Herbs with Herbalism, ore with Mining. Off: everything every character gathered.",
	GATHER_CLEAR = "Forget the gathering places",
	GATHER_CLEAR_ASK = "Forget every gathering place of every character?",
	SEC_GATHER = "Gathering",
	GATHER_DESC = "Learned from your own gathering: no database. Schools of fish are not learned (the game does not tell them apart).",
	GATHER_OPEN = "Open the Gathering tab",
	MENU_GATHER = "Gathering",
	GATHER_HINT = "Each place you gathered a herb or mined a vein, by zone. Click a zone to open the map on it. Schools of fish are not learned.",
	GATHER_ZONE = "Zone",
	GATHER_HERBS = "Herbs",
	GATHER_ORES = "Ore",
	GATHER_LAST = "Last",
	GATHER_FORGET = "Forget all",
	GATHER_EMPTY = "Nothing gathered yet. Gather a herb or mine a vein and the place is kept here.",
	GATHER_CLICK_MAP = "Click: open the map on this zone",
}, {
	GATHER_HERB = "Erva",
	GATHER_ORE = "Minério",
	GATHER_TIMES = "Colhido %d vezes, a última %s",
	GATHER_TIMES_ONE = "Colhido uma vez, %s",
	GATHER_APPROX = "Onde você estava: perto do nó.",
	GATHER_CLEARED = "lugares de coleta esquecidos.",
	GATHER_REPORT = "%d lugares de coleta guardados (%d ervas, %d minérios) em %d zonas.",
	OPT_GATHER = "Ervas e minérios que você colheu",
	OPT_GATHER_TIP = "Cada lugar onde um personagem seu colheu uma erva ou minerou um veio, no mapa-múndi e no minimapa. Aprendido enquanto você joga.",
	OPT_GATHER_MINE = "Só o que este personagem sabe colher",
	OPT_GATHER_MINE_TIP = "Ervas com Herborismo, minérios com Mineração. Desligado: tudo o que todos os personagens colheram.",
	GATHER_CLEAR = "Esquecer os lugares de coleta",
	GATHER_CLEAR_ASK = "Esquecer todos os lugares de coleta de todos os personagens?",
	SEC_GATHER = "Coleta",
	GATHER_DESC = "Aprendido com a sua própria coleta: nenhum banco de dados. Cardumes não entram (o jogo não diferencia um lance num cardume de um em água aberta).",
	GATHER_OPEN = "Abrir a aba Coleta",
	MENU_GATHER = "Coleta",
	GATHER_HINT = "Cada lugar onde você colheu uma erva ou minerou um veio, por zona. Clique numa zona para abrir o mapa nela. Cardumes não entram.",
	GATHER_ZONE = "Zona",
	GATHER_HERBS = "Ervas",
	GATHER_ORES = "Minérios",
	GATHER_LAST = "Última",
	GATHER_FORGET = "Esquecer tudo",
	GATHER_EMPTY = "Nada colhido ainda. Colha uma erva ou minere um veio e o lugar fica guardado aqui.",
	GATHER_CLICK_MAP = "Clique: abrir o mapa nesta zona",
})

local L = ns.L

local NEAR = 0.006 -- of the zone map: about 15-25 yards in a classic zone
local MAX_PER_MAP = 1500
local SENT_WAIT = 10 -- seconds a sent cast waits for its success
local ICONS = {herb = ns.MEDIA .. "Markers\\herb", ore = ns.MEDIA .. "Markers\\ore"}
local SPELLS = {herb = 2366, ore = 2575} -- Herb Gathering, Mining (their names and icons)
local TRACKING = {herb = 2383, ore = 2580} -- Find Herbs, Find Minerals (the profession is known)
local SCALE = 0.75

local nodes -- ns.db.gatherNodes
local Provider = {} -- the pins' provider (below): its entries kept by map, let go when a place is learned
local kinds -- spell name or icon -> kind (read once the client answers)
local sent -- {kind, name, castGUID, at}


--[[ Telling a gather ]]--

local function SpellName(id)
	if C_Spell and C_Spell.GetSpellName then return F.ReadableText(C_Spell.GetSpellName(id)) end
	return F.ReadableText(GetSpellInfo and GetSpellInfo(id))
end

local function SpellIcon(id)
	if C_Spell and C_Spell.GetSpellTexture then return F.Readable(C_Spell.GetSpellTexture(id)) end
	return F.Readable(GetSpellTexture and GetSpellTexture(id))
end

local function Kinds()
	if kinds then return kinds end
	local found = {}
	for kind, id in pairs(SPELLS) do
		local name, icon = SpellName(id), SpellIcon(id)
		if name then found[name] = kind end
		if icon then found[icon] = kind end
	end
	if next(found) then kinds = found end
	return found
end

-- The kind a spell gathers ("herb", "ore"), or nil.
local function KindOf(spellID)
	spellID = F.ReadableNumber(spellID)
	if not spellID then return nil end
	local known = Kinds()
	local name, icon = SpellName(spellID), SpellIcon(spellID)
	return (name and known[name]) or (icon and known[icon]) or nil
end

local function OnSent(_, unit, target, castGUID, spellID)
	if unit ~= "player" then return end
	local kind = KindOf(spellID)
	if not kind then return end
	sent = {kind = kind, name = F.ReadableText(target), cast = F.ReadableText(castGUID), at = GetTime()}
end


--[[ Keeping a place ]]--

local function Remember(kind, name)
	if F.Readable(IsInInstance(), true) then return end
	local zone = ns.Minimap.ZoneMap()
	local mapID = zone and zone.mapID
	local x, y
	if mapID then x, y = ns.PlayerPosition(mapID) end
	if not (x and y) then return end
	local list = nodes[mapID]
	if not list then
		list = {}
		nodes[mapID] = list
	end
	local now = time()
	local node
	for _, each in ipairs(list) do
		if each.kind == kind and math.abs(each.x - x) < NEAR and math.abs(each.y - y) < NEAR then
			node = each
			break
		end
	end
	if node then
		-- (the place drifts toward the average of the visits: each one stood somewhere else by it)
		local weight = math.min(node.count or 1, 9)
		node.x = math.floor((node.x * weight + x) / (weight + 1) * 10000 + 0.5) / 10000
		node.y = math.floor((node.y * weight + y) / (weight + 1) * 10000 + 0.5) / 10000
		node.count = (node.count or 1) + 1
	else
		node = {x = math.floor(x * 10000 + 0.5) / 10000, y = math.floor(y * 10000 + 0.5) / 10000, kind = kind,
			names = {}, count = 1}
		list[#list + 1] = node
		if #list > MAX_PER_MAP then
			local oldest, at = 1, math.huge
			for i, each in ipairs(list) do
				if (each.last or 0) < at then oldest, at = i, each.last or 0 end
			end
			table.remove(list, oldest)
		end
	end
	node.last = now
	if name then node.names[name] = (node.names[name] or 0) + 1 end
	Pins:MarkDirty(Provider)
end

local function OnSucceeded(_, unit, castGUID)
	if unit ~= "player" or not sent then return end
	local cast = sent
	sent = nil
	if GetTime() - cast.at > SENT_WAIT then return end
	castGUID = F.ReadableText(castGUID)
	if cast.cast and castGUID and cast.cast ~= castGUID then return end
	Remember(cast.kind, cast.name)
end


--[[ Pins ]]--

local trainedAt, trained = 0, {}

-- Whether this character gathers a kind (its tracking spell known); cached a few seconds.
local function Gathers(kind)
	local now = GetTime()
	if now - trainedAt > 5 then
		trainedAt = now
		local known = IsPlayerSpell or (C_SpellBook and C_SpellBook.IsSpellKnown)
		for each, id in pairs(TRACKING) do
			local ok, has = false, nil
			if known then ok, has = pcall(known, id) end
			trained[each] = not ok or F.Readable(has, true) == true
		end
	end
	return trained[kind] ~= false
end

function Provider:IsEnabled()
	return ns.db.gather and nodes ~= nil
end

-- (nil: a kind this character does not gather, with the option on)
local function NodeEntry(node, x, y, sourceMap)
	if ns.db.gatherOnlyMine and not Gathers(node.kind) then return end
	return {node = node, x = x, y = y, wmap = sourceMap, wx = node.x, wy = node.y, icon = ICONS[node.kind],
		scale = SCALE, cluster = true, level = 0} -- (grouped among themselves: their provider)
end

-- The zone's own places; on a continent, every zone's kept with a place on it (learned: any map).
function Provider:Collect(mapID, info, add)
	ns.CollectMapData(nodes, mapID, info, add, NodeEntry, true)
end

local function Ago(stamp)
	local minutes = math.floor((time() - (stamp or 0)) / 60)
	if minutes < 60 then return L.RARE_MINUTES:format(math.max(minutes, 1)) end
	if minutes >= 1440 then return date("%d/%m", stamp) end
	return L.RARE_HOURS:format(math.floor(minutes / 60), minutes % 60)
end

function Provider:Tooltip(_, list)
	for i, entry in ipairs(list) do
		local node = entry.node
		if i > 1 then GameTooltip:AddLine(" ") end
		local names = {}
		for name in pairs(node.names or {}) do names[#names + 1] = name end
		table.sort(names, function(a, b) return (node.names[a] or 0) > (node.names[b] or 0) end)
		ns.TipLine(#names > 0 and table.concat(names, ", ") or (node.kind == "herb" and L.GATHER_HERB or L.GATHER_ORE), "title")
		local count = node.count or 1
		local text = count == 1 and L.GATHER_TIMES_ONE:format(Ago(node.last)) or L.GATHER_TIMES:format(count, Ago(node.last))
		ns.TipLine(text, "text")
	end
	ns.TipLine(L.GATHER_APPROX, "textMuted", true)
end

Pins:Register(Provider)
-- (kept by map, Pins:Remember: with "only mine" by the kinds this character gathers)
Pins:Remember(Provider, function()
	if not ns.db.gatherOnlyMine then return "all" end
	return (Gathers("herb") and "h" or "") .. (Gathers("ore") and "o" or "")
end)


--[[ The page: a tab of the character window ]]--

-- (Blizzard/CharacterPages.lua, our side tab under the window's own; /foui map gather opens
-- it): the two options, how many places are kept and a link to forget them, and a row per zone
-- (the latest gathered first): its name and the names gathered most there, how many herb and
-- ore places, when last. A click opens the map on the zone; the tooltip lists every name.

local PAGE_ICON = "char_gathering" -- Media/Tabs (temp/prompts/icons/72-character-pages.md)
local ROW = 36
local HEAD = 18
local TOP_NAMES = 3 -- in a row: the names gathered most
-- left to right: key, width (0: the rest), keep (1: the last dropped), the rest's least width
local COLUMNS = F.UI.Columns({{"zone", 0, 1, 110}, {"herbs", 72, 2}, {"ore", 72, 3}, {"last", 76, 4}})
local KEYS = {"zone", "herbs", "ore", "last"}

local page -- Kit.CharacterPage

local function Icon(kind)
	return ("|T%s:14:14|t"):format(ICONS[kind])
end

-- A row per zone: {mapID, name, herbs, ore, last, names = {{name, times}...}}, the latest first.
local function Zones()
	local rows = {}
	local total, herbs, ore = 0, 0, 0
	for mapID, list in pairs(nodes or {}) do
		local row = {mapID = mapID, name = ns.MapName(mapID) or ("#" .. tostring(mapID)), herbs = 0, ore = 0, last = 0}
		local names = {}
		for _, node in ipairs(list) do
			if node.kind == "herb" then row.herbs = row.herbs + 1 else row.ore = row.ore + 1 end
			row.last = math.max(row.last, node.last or 0)
			for name, times in pairs(node.names or {}) do names[name] = (names[name] or 0) + times end
		end
		row.names = {}
		for name, times in pairs(names) do row.names[#row.names + 1] = {name, times} end
		table.sort(row.names, function(a, b) return a[2] > b[2] end)
		if #list > 0 then
			rows[#rows + 1] = row
			total, herbs, ore = total + #list, herbs + row.herbs, ore + row.ore
		end
	end
	table.sort(rows, function(a, b) return a.last > b.last end)
	return rows, total, herbs, ore
end

local function ZoneTip(row)
	local data = row.fuiData
	if not data then return end
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	GameTooltip:AddLine(data.name)
	GameTooltip:AddLine(("%s %d  ·  %s %d"):format(Icon("herb"), data.herbs, Icon("ore"), data.ore), 1, 1, 1)
	for _, each in ipairs(data.names) do GameTooltip:AddDoubleLine(each[1], each[2], 1, 1, 1, 1, 1, 1) end
	local r, g, b = F.Theme.RGBA("textMuted")
	GameTooltip:AddLine(L.GATHER_CLICK_MAP, r, g, b, true)
	GameTooltip:Show()
end

local function BuildRow(row)
	local zone = CreateFrame("Frame", nil, row)
	zone:SetHeight(ROW)
	zone.top = F.UI.Label(zone, nil, "Body")
	zone.bottom = F.UI.Label(zone, nil, "Small")
	for _, label in ipairs({zone.top, zone.bottom}) do
		label:SetJustifyH("LEFT")
		label:SetWordWrap(false)
	end
	zone.top:SetPoint("TOPLEFT", 0, -4)
	zone.top:SetPoint("TOPRIGHT", 0, -4)
	zone.bottom:SetPoint("TOPLEFT", zone.top, "BOTTOMLEFT", 0, -2)
	zone.bottom:SetPoint("TOPRIGHT", zone.top, "BOTTOMRIGHT", 0, -2)
	zone.bottom:SetTextColor(F.Theme.RGBA("textMuted"))
	row.zone = zone
	for _, key in ipairs({"herbs", "ore", "last"}) do
		local label = F.UI.Label(row, nil, key == "last" and "Small" or "Number")
		label:SetJustifyH("RIGHT")
		label:SetWordWrap(false)
		row[key] = label
	end
	row:HookScript("OnEnter", ZoneTip)
	row:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

local function UpdateRow(row, data)
	COLUMNS:Place(row)
	row.zone.top:SetText(data.name)
	local names = {}
	for i = 1, math.min(TOP_NAMES, #data.names) do names[i] = data.names[i][1] end
	row.zone.bottom:SetText(table.concat(names, ", ") .. (#data.names > TOP_NAMES and "  ..." or ""))
	row.herbs:SetText(data.herbs > 0 and data.herbs or "-")
	row.ore:SetText(data.ore > 0 and data.ore or "-")
	row.last:SetText(Ago(data.last))
end

-- (our map on the zone, by the map's own way: Core.lua, OpenMapAt; in a fight, after it)
local function OpenZone(_, data)
	if not data then return end
	F.Theme.Play("click")
	ns.OpenMapAt(data.mapID)
end

local function Refresh(frame)
	local rows, total, herbs, ore = Zones()
	frame.list:SetData(rows)
	frame.summary:SetText(L.GATHER_REPORT:format(total, herbs, ore, #rows))
	frame.forget:SetShown(total > 0)
end

local function Resize(frame, width)
	if COLUMNS:Fit(frame.list:RowWidth(width)) then
		COLUMNS:Place(frame.head)
		frame.list:Refresh()
	end
end

local function Build(frame, content)
	local UI, T = F.UI, F.Theme
	frame.show = UI.Check(content, {label = L.OPT_GATHER, tooltip = {L.OPT_GATHER, L.OPT_GATHER_TIP},
		get = function() return ns.db.gather end, onChange = function(on)
			ns.db.gather = on
			Pins:MarkDirty(Provider)
		end})
	frame.show:SetPoint("TOPLEFT")
	frame.mine = UI.Check(content, {label = L.OPT_GATHER_MINE, tooltip = {L.OPT_GATHER_MINE, L.OPT_GATHER_MINE_TIP},
		get = function() return ns.db.gatherOnlyMine end, onChange = function(on)
			ns.db.gatherOnlyMine = on
			Pins:MarkDirty(Provider)
		end})
	frame.mine:SetPoint("TOPLEFT", frame.show, "BOTTOMLEFT", 0, -T.space.xs)
	frame.forget = UI.Link(content, {text = L.GATHER_FORGET, onClick = function()
		UI.Confirm({text = L.GATHER_CLEAR_ASK, onAccept = function() Gathering:Clear() end})
	end})
	-- (under the two boxes: the summary on the left, the link on the right, one line)
	local y = -(frame.show:GetHeight() + T.space.xs + frame.mine:GetHeight() + T.space.sm)
	frame.forget:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, y)
	frame.summary = UI.Label(content, nil, "Small")
	frame.summary:SetPoint("TOPLEFT", content, "TOPLEFT", 0, y - 2)
	frame.summary:SetPoint("TOPRIGHT", frame.forget, "TOPLEFT", -T.space.sm, -2)
	frame.summary:SetJustifyH("LEFT")
	frame.summary:SetWordWrap(false)

	local head = CreateFrame("Frame", nil, content)
	head:SetHeight(HEAD)
	-- (the columns' names over the rows, which sit 4 in and leave the scroll bar's room)
	y = y - frame.forget:GetHeight() - T.space.sm
	head:SetPoint("TOPLEFT", content, "TOPLEFT", 4, y)
	head:SetPoint("TOPRIGHT", content, "TOPRIGHT", -(4 + T.size.scrollBar + 6), y)
	for _, key in ipairs(KEYS) do
		local label = UI.Label(head, nil, "Small")
		label:SetTextColor(T.RGBA("textMuted"))
		label:SetJustifyH(key == "zone" and "LEFT" or "RIGHT")
		label:SetWordWrap(false)
		head[key] = label
	end
	head.zone:SetText(L.GATHER_ZONE)
	head.herbs:SetText(Icon("herb") .. " " .. L.GATHER_HERBS)
	head.ore:SetText(Icon("ore") .. " " .. L.GATHER_ORES)
	head.last:SetText(L.GATHER_LAST)
	frame.head = head
	frame.list = UI.List(content, {rowHeight = ROW, empty = L.GATHER_EMPTY, build = BuildRow, update = UpdateRow,
		onClick = OpenZone})
	frame.list:SetPoint("TOPLEFT", head, "BOTTOMLEFT", -4, 0)
	frame.list:SetPoint("BOTTOMRIGHT")
end

function Gathering:Clear()
	if nodes then wipe(nodes) end
	Pins:MarkDirty(Provider)
	ns:Print(L.GATHER_CLEARED)
	if page then page:Refresh() end
end

-- The character window on this page: the minimap button's menu, the map's options.
function Gathering:Open()
	if page then page:Open() end
end

-- /foui map gather: the page; /foui map gather clear: forget them all (asked first).
function Gathering:Report(args)
	args = (args or ""):lower()
	if args:match("^limpar") or args:match("^clear") then
		F.UI.Confirm({text = L.GATHER_CLEAR_ASK, onAccept = function() Gathering:Clear() end})
		return
	end
	if page then page:Open() end
end


--[[ Start ]]--

ns:On("Loaded", function()
	nodes = ns.db.gatherNodes
end)

ns:On("Login", function()
	page = F.SkinKit.CharacterPage({key = "gathering", order = 40, icon = PAGE_ICON, title = L.SEC_GATHER,
		hint = L.GATHER_HINT, build = Build, refresh = Refresh, resize = Resize})
	ns:RegisterUnitEvent("UNIT_SPELLCAST_SENT", OnSent, "player")
	ns:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", OnSucceeded, "player")
	-- (a cast that did not end in a gather: forgotten, so a later success of another spell is not taken)
	for _, event in ipairs({"UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED"}) do
		ns:RegisterUnitEvent(event, function(_, unit, castGUID)
			castGUID = F.ReadableText(castGUID)
			if unit == "player" and sent and (not sent.cast or not castGUID or sent.cast == castGUID) then sent = nil end
		end, "player")
	end
end)
