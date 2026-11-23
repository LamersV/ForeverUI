--[[
	ForeverUI - Bestiary: what a player's equipment adds up to, beside the game's inspect window

	The game's inspect window (Blizzard_InspectUI: clicking a player > Inspect) shows the items one
	by one (and their average level); this panel adds them up after the inspection answers
	(INSPECT_READY): armour type (the chest's), talent points per tree,
	the primary attributes, armour and resistances per school, and every other bonus the items
	give (GetItemStats). Only what the items say: no base values, talents, enchants or buffs (the
	game gives another player's real attributes to no one). Players never enter the bestiary.

	Shown while the window shows its character page and the option is on. With the window in our
	look (Blizzard/Inspect.lua) the panel sits inside it, at its right: the skin makes the window
	wider (Inspect.SetExtra) and a line parts the panel from the slots; with the game's look it is
	a drawer of its own past the side tabs. Our own frame, a child of the window (it hides and
	scales with it); nothing is written on the game's frames.
--]]

local _, F = ...
local ns = F.Bestiary
local L = ns.L
local T = F.Theme
local Skin = T.Skin
local UI = F.UI
local Kit = F.SkinKit

F.AddStrings({
	BES_GEAR_TITLE = "Equipment",
	BES_GEAR_NOTE = "The items added up: no base values, talents, enchants or buffs.",
	BES_GEAR_SUMMARY = "Summary",
	BES_GEAR_ILVL = "Average item level",
	BES_GEAR_ARMOR_TYPE = "Armor type",
	BES_GEAR_TALENTS = "Talents",
	BES_GEAR_STATS = "Attributes",
	BES_GEAR_RESIST = "Resistances",
	BES_GEAR_OTHER = "Other bonuses",
	BES_GEAR_NONE = "No other bonus.",
	BES_GEAR_LOADING = "Loading %d item(s)...",
	BES_GEAR_WAIT = "Waiting for the inspection...",
	BES_SET_GEAR = "Equipment attributes when inspecting a player",
	BES_SET_GEAR_TIP = "Beside the game's inspect window: the player's items added up (item level, attributes, armour, resistances, talent points).",
}, {
	BES_GEAR_TITLE = "Equipamento",
	BES_GEAR_NOTE = "A soma dos itens: sem os valores base, talentos, encantamentos e bônus.",
	BES_GEAR_SUMMARY = "Resumo",
	BES_GEAR_ILVL = "Nível médio de item",
	BES_GEAR_ARMOR_TYPE = "Tipo de armadura",
	BES_GEAR_TALENTS = "Talentos",
	BES_GEAR_STATS = "Atributos",
	BES_GEAR_RESIST = "Resistências",
	BES_GEAR_OTHER = "Outros bônus",
	BES_GEAR_NONE = "Nenhum outro bônus.",
	BES_GEAR_LOADING = "Carregando %d item(ns)...",
	BES_GEAR_WAIT = "Aguardando a inspeção...",
	BES_SET_GEAR = "Atributos do equipamento ao inspecionar um jogador",
	BES_SET_GEAR_TIP = "Ao lado da janela de inspeção do jogo: os itens do jogador somados (nível de item, atributos, armadura, resistências, pontos de talento).",
})

local type, ipairs, pairs, pcall, tostring = type, ipairs, pairs, pcall, tostring
local floor = math.floor
local ReadableText, ReadableNumber = F.ReadableText, F.ReadableNumber
-- (C_Item's when the client has them: the globals may be gone on this client)
local GetItemStats = C_Item and C_Item.GetItemStats or GetItemStats
local ItemInfo = C_Item and C_Item.GetItemInfo or GetItemInfo
local ItemInfoInstant = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant

local PANE_W = 240
local PAD, GAP = T.space.md, T.space.sm
local TABS_ROOM = Kit.SIDE_TAB_WIDTH + T.space.xs + T.space.sm -- the side tabs' column (and the selected one's grow)
local INNER_W = PANE_W - PAD * 2 - T.size.scrollBar - 6
local ROW = 18
local CHEST = 5

-- the equipped slots that count (not the shirt, 4, nor the tabard, 19)
local SLOTS = {1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18}
local PRIMARY = {"ITEM_MOD_STRENGTH_SHORT", "ITEM_MOD_AGILITY_SHORT", "ITEM_MOD_STAMINA_SHORT",
	"ITEM_MOD_INTELLECT_SHORT", "ITEM_MOD_SPIRIT_SHORT"}
local ARMOR = "RESISTANCE0_NAME"
-- resistance key -> the school's bit (Theme/Tokens.lua T.school, the bestiary's school names)
local RESIST = {
	{"RESISTANCE2_NAME", 4}, {"RESISTANCE3_NAME", 8}, {"RESISTANCE4_NAME", 16},
	{"RESISTANCE5_NAME", 32}, {"RESISTANCE6_NAME", 64}, {"RESISTANCE1_NAME", 2},
}
-- not added up: a weapon's damage per second is the weapon's own
local SKIP = {ITEM_MOD_DAMAGE_PER_SECOND_SHORT = true}

local pane, content, window
local waiting = false -- items the client has not loaded yet


--[[ Reading ]]--

local function Label(key)
	local text = _G[key]
	return type(text) == "string" and text or key
end

-- Points per talent tree of the inspected player (classic: name, icon, points; later clients:
-- id, name, description, icon, points), or nil when the client gives none.
local function Trees()
	if not (GetNumTalentTabs and GetTalentTabInfo) then return nil end
	local ok, count = pcall(GetNumTalentTabs, true)
	count = ok and ReadableNumber(count) or 0
	local list, any = {}, false
	for tab = 1, count do
		local okTab, a, b, c, _, e = pcall(GetTalentTabInfo, tab, true)
		if okTab then
			local name, points
			if type(a) == "number" then name, points = b, e else name, points = a, c end
			points = ReadableNumber(points) or 0
			list[#list + 1] = {name = ReadableText(name) or "?", points = points}
			if points > 0 then any = true end
		end
	end
	return any and list or nil
end

-- an item's stats (nil while the client has not loaded it)
local function ItemStats(link)
	local okInfo, name = pcall(ItemInfo, link)
	if not okInfo or name == nil then return nil end
	local ok, stats = pcall(GetItemStats, link)
	return ok and type(stats) == "table" and stats or nil
end

-- The unit's items added up: totals by stat key, items not loaded yet, armour type (the chest's
-- subclass name).
local function Collect(unit)
	local totals, missing, armorType = {}, 0, nil
	for _, slot in ipairs(SLOTS) do
		local link = ReadableText(GetInventoryItemLink(unit, slot))
		if link then
			local stats = ItemStats(link)
			if not stats then
				missing = missing + 1
			else
				for key, value in pairs(stats) do
					if type(value) == "number" and not SKIP[key] then totals[key] = (totals[key] or 0) + value end
				end
			end
			if slot == CHEST and ItemInfoInstant then
				local ok, _, _, subType, _, _, classID = pcall(ItemInfoInstant, link)
				if ok and classID == 4 then armorType = subType end -- (4: armour)
			end
		end
	end
	return totals, missing, armorType
end


--[[ The drawer ]]--

local headers, rows = {}, {}
local headerCount, rowCount = 0, 0

local function Header(text)
	headerCount = headerCount + 1
	local header = headers[headerCount]
	if not header then
		header = UI.Header(content, nil, INNER_W)
		headers[headerCount] = header
	end
	header:SetLabel(text)
	return header
end

-- a line: name at the left (a school's dot before it when bit is given), value at the right
local function Row(name, value, token, bitValue)
	rowCount = rowCount + 1
	local row = rows[rowCount]
	if not row then
		row = CreateFrame("Frame", nil, content)
		row:SetSize(INNER_W, ROW)
		row.dot = Skin.Glyph(row, "dot", 8, "ARTWORK")
		row.dot:SetPoint("LEFT", T.space.xs, 0)
		row.name = UI.Label(row, nil, "BodyMuted")
		row.value = UI.Label(row, nil, "Number")
		row.value:SetPoint("RIGHT", -T.space.xs, 0)
		row.value:SetJustifyH("RIGHT")
		rows[rowCount] = row
	end
	local color = bitValue and T.school[bitValue]
	row.dot:SetShown(color ~= nil)
	if color then row.dot:SetVertexColor(color[1], color[2], color[3], 1) end
	row.name:ClearAllPoints()
	row.name:SetPoint("LEFT", color and (T.space.xs + 8 + T.space.xs + 2) or T.space.xs, 0)
	row.name:SetPoint("RIGHT", row.value, "LEFT", -GAP, 0)
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
	row.name:SetText(name)
	row.value:SetText(value)
	row.value:SetTextColor(T.RGBA(token or "text"))
	return row
end

local function Signed(value)
	value = floor(value + 0.5)
	return value > 0 and ("+" .. value) or tostring(value)
end

local function WatchItems(on)
	if on == waiting then return end
	waiting = on
	if on then
		ns:RegisterEvent("GET_ITEM_INFO_RECEIVED", pane.fuiItemInfo)
	else
		ns:UnregisterEvent("GET_ITEM_INFO_RECEIVED", pane.fuiItemInfo)
	end
end

local function Refresh()
	if not (pane and pane:IsShown()) then return end
	for _, header in ipairs(headers) do header:Hide() end
	for _, row in ipairs(rows) do row:Hide() end
	headerCount, rowCount = 0, 0
	local unit = window and window.unit
	local stack = UI.Stack(content, 0, 0, T.space.xs)
	local function Add(piece, gap)
		piece:Show()
		stack:Add(piece, gap)
	end

	if not (unit and UnitExists(unit)) then
		pane.fuiStatus:SetText(L.BES_GEAR_WAIT)
		content:SetHeight(1)
		WatchItems(false)
		return
	end
	pane.fuiStatus:SetText(L.BES_GEAR_NOTE)
	local ok, totals, missing, armorType = pcall(Collect, unit)
	if not ok then
		geterrorhandler()(totals) -- (to the error window; the panel keeps its note)
		return
	end
	pane.fuiStatus:SetText(missing > 0 and L.BES_GEAR_LOADING:format(missing) or L.BES_GEAR_NOTE)
	WatchItems(missing > 0)

	-- summary (the average item level is the game's, under the player's name)
	Add(Header(L.BES_GEAR_SUMMARY))
	Add(Row(L.BES_GEAR_ARMOR_TYPE, ReadableText(armorType) or "—", armorType and "text" or "textDisabled"))
	local trees = Trees()
	if trees then
		local best, points = trees[1], {}
		for _, tree in ipairs(trees) do
			points[#points + 1] = tostring(tree.points)
			if tree.points > best.points then best = tree end
		end
		Add(Row(L.BES_GEAR_TALENTS, best.name .. " (" .. table.concat(points, "/") .. ")"))
	end

	-- attributes and armour
	Add(Header(L.BES_GEAR_STATS), T.space.md)
	for _, key in ipairs(PRIMARY) do
		local value = totals[key] or 0
		Add(Row(Label(key), value ~= 0 and Signed(value) or "0", value ~= 0 and "text" or "textDisabled"))
	end
	local armor = totals[ARMOR] or 0
	Add(Row(Label(ARMOR), tostring(floor(armor + 0.5)), armor > 0 and "text" or "textDisabled"))

	-- resistances, every school (a zero is a weakness): holy only when an item gives it
	Add(Header(L.BES_GEAR_RESIST), T.space.md)
	for _, spec in ipairs(RESIST) do
		local value = totals[spec[1]] or 0
		if spec[2] ~= 2 or value ~= 0 then
			Add(Row(L["BES_SCHOOL_" .. spec[2]], tostring(floor(value + 0.5)), value > 0 and "text" or "textDisabled", spec[2]))
		end
	end

	-- every other bonus, by name
	local known = {[ARMOR] = true}
	for _, key in ipairs(PRIMARY) do known[key] = true end
	for _, spec in ipairs(RESIST) do known[spec[1]] = true end
	local others = {}
	for key, value in pairs(totals) do
		if not known[key] and value ~= 0 then others[#others + 1] = {Label(key), value} end
	end
	table.sort(others, function(a, b) return a[1] < b[1] end)
	Add(Header(L.BES_GEAR_OTHER), T.space.md)
	if #others == 0 then
		Add(Row(L.BES_GEAR_NONE, "", "textMuted"))
	else
		for _, item in ipairs(others) do Add(Row(item[1], Signed(item[2]))) end
	end
	content:SetHeight(stack:Height() + GAP)
end

local function Build()
	pane = CreateFrame("Frame", nil, window)
	pane:SetWidth(PANE_W)
	pane:EnableMouse(true)
	pane:Hide()
	-- a drawer's own body (the game's look), or a line parting it from the slots (inside ours)
	local fill, rim = Skin.Window(pane)
	pane.fuiBody = {fill, rim, pane.fuiShadow}
	local divider = Skin.Line(pane, "rimSoft", true)
	divider:SetPoint("TOPLEFT", 0, -T.space.sm)
	divider:SetPoint("BOTTOMLEFT", 0, T.space.sm)
	pane.fuiDivider = divider

	local title = UI.Label(pane, L.BES_GEAR_TITLE, "Title")
	title:SetPoint("TOPLEFT", PAD, -T.space.sm)
	title:SetHeight(T.size.titleBar - T.space.sm * 2)
	local line = Skin.Line(pane, "rimSoft")
	line:SetPoint("TOPLEFT", T.space.sm, -T.size.titleBar)
	line:SetPoint("TOPRIGHT", -T.space.sm, -T.size.titleBar)

	local status = UI.Label(pane, nil, "Small")
	status:SetPoint("BOTTOMLEFT", PAD, PAD)
	status:SetPoint("BOTTOMRIGHT", -PAD, PAD)
	status:SetJustifyH("LEFT")
	status:SetWordWrap(true)
	pane.fuiStatus = status

	local area
	area, content = UI.ScrollArea(pane)
	area:SetPoint("TOPLEFT", PAD, -(T.size.titleBar + GAP))
	area:SetPoint("BOTTOMRIGHT", -(PAD + T.size.scrollBar + 6), PAD + 30)

	-- items arriving from the server: added up again (once for a burst)
	pane.fuiItemInfo = function()
		ns:Defer("gearItems", Refresh, 0.2)
	end
	pane:SetScript("OnShow", Refresh)
	pane:SetScript("OnHide", function() WatchItems(false) end)
end

-- inside the window (docked: the skin made room at its right, under the title bar) or a drawer
-- past the side tabs
local function Place(docked)
	pane:ClearAllPoints()
	if docked then
		local skin = F.Skins.modules.inspect
		pane:SetPoint("TOPLEFT", window, "TOPLEFT", skin.WIDTH, -skin.TITLE_H)
		pane:SetPoint("BOTTOMLEFT", window, "BOTTOMLEFT", skin.WIDTH, 0)
	else
		pane:SetPoint("TOPLEFT", window, "TOPRIGHT", TABS_ROOM, 0)
		pane:SetPoint("BOTTOMLEFT", window, "BOTTOMRIGHT", TABS_ROOM, 0)
	end
	for _, texture in ipairs(pane.fuiBody) do texture:SetShown(not docked) end
	pane.fuiDivider:SetShown(docked)
end

-- shown with the character page, while the option is on
local function Sync()
	local page = _G.InspectPaperDollFrame
	local on = ns.db and ns.db.playerGear and F.IsFrame(page) and page:IsVisible() and true or false
	local skin = F.Skins and F.Skins.modules and F.Skins.modules.inspect
	local docked = skin and skin.SetExtra and skin.SetExtra(on and PANE_W or 0) or false
	if on and not pane then Build() end
	if pane then
		Place(docked)
		pane:SetShown(on)
		if on then Refresh() end
	end
end
ns.SyncPlayerGear = Sync

local function Setup()
	window = _G.InspectFrame
	local page = _G.InspectPaperDollFrame
	if not (F.IsFrame(window) and F.IsFrame(page)) then return end
	page:HookScript("OnShow", function() F.Call(Sync) end)
	page:HookScript("OnHide", function() F.Call(Sync) end)
	F.Call(Sync)
end

ns:On("Loaded", function()
	Kit.WhenLoaded("Blizzard_InspectUI", function() F.Call(Setup) end)
end)

-- the inspection answered: the player shown in the window added up
ns:RegisterEvent("INSPECT_READY", function(_, guid)
	if not (pane and pane:IsShown() and window and window.unit) then return end
	local shown = ReadableText(UnitGUID(window.unit))
	-- (a secret GUID cannot be compared, not even with nil: then the window's player is assumed)
	if shown and (F.IsSecret(guid) or guid == nil or guid == shown) then Refresh() end
end)
