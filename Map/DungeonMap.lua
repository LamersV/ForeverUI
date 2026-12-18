--[[
	ForeverMap: the map of the dungeon you are in, when you open the map inside it.

	WoW Forever's client has no map of any dungeon (its UiMap tables: none of that type), and inside
	one the position is not given (UnitPosition: nil, tested in Uldaman on 22/11/2026): no addon can
	show where you are in there (the game's minimap does, in its corner). So, with the map opened
	inside a dungeon, over the map's view, two views of it, floor by floor, with the wheel zoom and
	drag of our map:
	  * the drawn map (Data\DungeonMaps.lua): the game's art of the classic dungeons, the
	    DungeonJournal's of WoW Forever's own (copied into Media\Dungeons), with the bosses on it,
	    numbered (a right-click on one marks it defeated, or not), and, from MapUtils, the
	    entrances, the ways to the other floors (a click shows the floor), the quests given or
	    turned in there (done ones dimmed) and, while a quest is in the log, its items and
	    objectives (also on the zones' maps outside: WorldObjects below);
	  * the "3D" map (Data\DungeonReal.lua): the dungeon from above as the game's minimap draws it
	    (its rooms' pictures laid out, tools\game\dungeon_real.py), where the game's files allow it.
	The list of bosses (a click opens the boss on the drawn map) checks the defeated ones: the
	run's (DungeonRun.lua), the same the dungeon tracker shows; the list starts with the run in a
	line or two (time, bosses, enemies, loot) and the floor's name says how many enemies were killed
	on it (where each died is not known: the kills are kept by sub-zone). The drawn map's floor
	follows the sub-zone you are in once known: the floor left
	open when the map is closed is kept for that sub-zone (the floors' names are English, the
	sub-zones the client's). Until 22/11 the game's minimap was borrowed into a box here: the user
	wanted it left in its place.
	On and off by the option "dungeonMap"; "Mapa do mundo" puts it away until the map opens again.
--]]

local _, F = ...
local ns = F.Map
local L = ns.L

F.AddStrings({
	-- settings
	DUNGEON_WORLD_MAP = "World map",
	DUNGEON_BACK = "Dungeon map",
	DUNGEON_REAL = "3D map",
	DUNGEON_DRAWN = "Drawn map",
	DUNGEON_IN = "In: %s",
	DUNGEON_FLOOR_N = "Floor %d",
	DUNGEON_PART_N = "Part %d",
	DUNGEON_REAL_NONE = "No 3D map of this dungeon: the game keeps its files locked.",
	DUNGEON_MAP_FAILED = "This map's pictures did not load. If the addon was just updated, restart the game (a /reload does not see new files).",
	DUNGEON_BOSSES = "Bosses",
	DUNGEON_DEAD = "Defeated",
	DUNGEON_ALIVE = "Not defeated yet",
	DUNGEON_PIN_HINT = "Right-click: mark as defeated, or not",
	DUNGEON_NO_ART = "No map of this dungeon yet: the game's files do not let us draw it. The minimap shows where you are.",
	DUNGEON_CREDIT = "Map art: %s",
	DUNGEON_LINK = "Way to: %s",
	DUNGEON_LINK_HINT = "Click: show that floor",
	DUNGEON_QUEST_START = "Quest given here",
	DUNGEON_QUEST_END = "Quest turned in here",
	DUNGEON_QUEST_DONE = "Done",
	DUNGEON_OBJECT_QUEST = "Quest: %s",
	DUNGEON_OBJECT_PATROL = "Carried by a patrolling enemy",
}, {
	DUNGEON_WORLD_MAP = "Mapa do mundo",
	DUNGEON_BACK = "Mapa da masmorra",
	DUNGEON_REAL = "Mapa 3D",
	DUNGEON_DRAWN = "Mapa desenhado",
	DUNGEON_IN = "Em: %s",
	DUNGEON_FLOOR_N = "Andar %d",
	DUNGEON_PART_N = "Parte %d",
	DUNGEON_REAL_NONE = "Esta masmorra não tem mapa 3D: o jogo guarda os arquivos dela trancados.",
	DUNGEON_MAP_FAILED = "As imagens deste mapa não carregaram. Se o addon acabou de ser atualizado, reinicie o jogo (o /reload não enxerga arquivos novos).",
	DUNGEON_BOSSES = "Chefes",
	DUNGEON_DEAD = "Derrotado",
	DUNGEON_ALIVE = "Ainda não derrotado",
	DUNGEON_PIN_HINT = "Clique direito: marcar como derrotado, ou não",
	DUNGEON_NO_ART = "Ainda não há mapa desta masmorra: os arquivos do jogo não permitem montá-lo. O minimapa mostra onde você está.",
	DUNGEON_CREDIT = "Arte do mapa: %s",
	DUNGEON_LINK = "Passagem para: %s",
	DUNGEON_LINK_HINT = "Clique: mostrar esse andar",
	DUNGEON_QUEST_START = "Missão dada aqui",
	DUNGEON_QUEST_END = "Missão entregue aqui",
	DUNGEON_QUEST_DONE = "Feita",
	DUNGEON_OBJECT_QUEST = "Missão: %s",
	DUNGEON_OBJECT_PATROL = "Com um inimigo que patrulha",
})

local T = F.Theme
local Skin = T.Skin
local UI = F.UI
local Kit = F.SkinKit

local DungeonMap = {}
ns.DungeonMap = DungeonMap

local ART_W, ART_H = 1002, 668 -- the dungeon maps' picture (4 x 3 tiles of 256 px, cut)
local TILE = 256
local MAX_ZOOM = 4
local STEP = ns.ZOOM_STEP or 1.35
local DRAG_PIXELS = ns.DRAG_PIXELS or 4
local PIN_SIZE = 26
local CHECK_SIZE = 14
local MARGIN = 10
local RIGHT_GAP = 48 -- the header's buttons clear of our map's zoom buttons, down its right edge
local HEADER_H = 46
local LIST_W, ROW_H = 210, 17
-- Over everything on the map's view: our map, its coordinates line (Coords.lua: +500), and other
-- addons' buttons in its corner (Mastercraft's "Nodes", +2000: it covered our title, 22/11; it
-- shows nothing inside an instance anyway).
local LEVEL = 2500

local DRAWN_PATH = ns.MEDIA .. "Dungeons\\"
local REAL_PATH = ns.MEDIA .. "DungeonsReal\\"
local SKULL = ns.MEDIA .. "Markers\\skull" -- a boss: our painted skull (the markers', Markers.lua)
local NO_MAP_ICON = ns.MEDIA .. "icon" -- the map's own painted icon (our map's button: MapZoom.lua)
local ENTRANCE_ICON = ns.PIN_MEDIA .. "dungeon"
local LINK_ICON = ns.PIN_MEDIA .. "dungeon_path"
local QUEST_ICON = ns.PIN_MEDIA .. "quest_available"
local TURNIN_ICON = ns.PIN_MEDIA .. "quest_turnin"
local MARK_SIZE = 20
local ROW_CHECK = 12 -- a defeated boss's check on its row of the list
local LIST_PAD = T.space.sm -- inside the list's card

local min, max, abs = math.min, math.max, math.abs
local issecret = ns.issecret or function() return false end
local PORTUGUESE = GetLocale() == "ptBR"

local map, scroll
local view, stage, canvas, pinLayer, artTexture
local tiles, pins, marks, rows = {}, {}, {}, {} -- marks: the entrances, the ways and the quests
local title, where, summary, floorLabel, floorKills, prevButton, nextButton, worldButton, modeButton, backButton, credit
local missing -- the card shown where there is no map to show
local list, listSection -- the bosses' card and its folding section (UI.Section)
local entry, real, entryKey, chosen -- the dungeon's drawn map and its 3D one
local floorIndex, realIndex = 1, 1 -- the floor shown of each
local zoom, wantX, wantY = 1, 0.5, 0.5
local drag
local dismissed -- "Mapa do mundo": put away until the map opens again

local function BossName(boss)
	return PORTUGUESE and boss.pt or boss.n
end


--[[ The dungeon you are in ]]--

-- Its key in DungeonMaps (its map ID, or a name for one with no known ID), its data, its name.
local function Current()
	return ns.DungeonRun:Current()
end

local function HasDrawn()
	return entry and #entry.floors > 0 or false
end

local function HasReal()
	return real and #real > 0 or false
end

-- The 3D view shown: chosen (a card says so when the dungeon has none), or the only one there is.
local function IsReal()
	if not HasDrawn() then return HasReal() end
	return ns.db.dungeonMapReal and true or false
end


--[[ Defeated bosses: the run's (DungeonRun.lua) ]]--

local function RunKey(key)
	return tostring(key)
end

local function IsDead(boss)
	return ns.DungeonRun:IsDead(entryKey, boss)
end

local function SetDead(key, boss, dead)
	ns.DungeonRun:SetDead(key, boss, dead)
end


--[[ Geometry: the art in the stage, as our map's (OwnMap.lua) ]]--

local function Fit()
	local vw, vh = stage:GetSize()
	if not (vw and vw > 0 and vh and vh > 0) then return end
	return min(vw / ART_W, vh / ART_H)
end

local function Place()
	local fit = Fit()
	if not fit then return end
	local scale = fit * zoom
	local vw, vh = stage:GetSize()
	local halfX = min(0.5, vw / (ART_W * scale) / 2)
	local halfY = min(0.5, vh / (ART_H * scale) / 2)
	wantX = max(halfX, min(1 - halfX, wantX))
	wantY = max(halfY, min(1 - halfY, wantY))
	canvas:SetScale(scale)
	canvas:ClearAllPoints()
	-- (offsets in the canvas' own units)
	canvas:SetPoint("TOPLEFT", stage, "TOPLEFT", vw / 2 / scale - wantX * ART_W, -(vh / 2 / scale - wantY * ART_H))
	-- the pins keep their size on screen: placed on the stage
	local left, top = vw / 2 - wantX * ART_W * scale, vh / 2 - wantY * ART_H * scale
	for _, set in ipairs({pins, marks}) do
		for _, pin in ipairs(set) do
			if pin:IsShown() then
				pin:ClearAllPoints()
				pin:SetPoint("CENTER", stage, "TOPLEFT", left + pin.x * ART_W * scale, -(top + pin.y * ART_H * scale))
			end
		end
	end
end

-- The cursor on the art (0-1).
local function CursorOnArt()
	local x, y = GetCursorPosition()
	local scale = canvas:GetEffectiveScale()
	local left, top = canvas:GetLeft(), canvas:GetTop()
	if not (left and top) then return end
	return (x / scale - left) / ART_W, (top - y / scale) / ART_H
end

local function Zoom(direction)
	local new = max(1, min(MAX_ZOOM, zoom * (direction > 0 and STEP or 1 / STEP)))
	if new == zoom then return end
	local cx, cy = CursorOnArt()
	if cx then
		-- the point under the cursor stays under it
		wantX = cx - (cx - wantX) * zoom / new
		wantY = cy - (cy - wantY) * zoom / new
	end
	zoom = new
	Place()
end

-- Shows a point of the art in the middle, at least at a zoom.
local function Focus(x, y, atLeast)
	zoom = max(zoom, atLeast or 1)
	wantX, wantY = x, y
	Place()
end


--[[ Pins and the list of bosses ]]--

local UpdateList

local function PinEnter(self)
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetText(self.number .. ". " .. BossName(self.boss), T.RGBA("title"))
	local dead = IsDead(self.boss)
	GameTooltip:AddLine(dead and L.DUNGEON_DEAD or L.DUNGEON_ALIVE, T.RGBA(dead and "success" or "textMuted"))
	GameTooltip:AddLine(L.DUNGEON_PIN_HINT, T.RGBA("textMuted"))
	GameTooltip:Show()
end

local function PaintPin(pin)
	local dead = IsDead(pin.boss)
	pin.icon:SetDesaturated(dead)
	pin.icon:SetAlpha(dead and 0.55 or 1)
	pin.check:SetShown(dead)
end

local function PinClick(self, button)
	if button ~= "RightButton" or not self.boss then return end
	SetDead(entryKey, self.boss, not IsDead(self.boss))
	if GameTooltip:IsOwned(self) then PinEnter(self) end
end

local function Pin(index)
	local pin = pins[index]
	if pin then return pin end
	pin = CreateFrame("Button", nil, pinLayer)
	pin:SetSize(PIN_SIZE, PIN_SIZE)
	pin:SetFrameLevel(pinLayer:GetFrameLevel() + 3) -- (over the marks)
	pin:RegisterForClicks("RightButtonUp")
	Skin.Glyph(pin, "dot", PIN_SIZE, "BACKGROUND", 0, "control"):SetPoint("CENTER") -- (the tracker's dark disc)
	pin.icon = pin:CreateTexture(nil, "ARTWORK")
	pin.icon:SetPoint("CENTER")
	pin.icon:SetSize(PIN_SIZE - 8, PIN_SIZE - 8)
	pin.icon:SetTexture(SKULL)
	pin.label = T.Text(pin, "Number", "OVERLAY")
	pin.label:SetPoint("CENTER", pin, "BOTTOMLEFT", 3, 3)
	pin.label:SetShadowOffset(1, -1)
	pin.check = Skin.Glyph(pin, "check", CHECK_SIZE, "OVERLAY", 2, "success") -- (defeated: the tracker's mark)
	pin.check:SetPoint("CENTER", pin, "BOTTOMRIGHT", -3, 3)
	pin:SetScript("OnEnter", PinEnter)
	pin:SetScript("OnLeave", GameTooltip_Hide)
	pin:SetScript("OnClick", PinClick)
	pins[index] = pin
	return pin
end

-- The marks: an entrance, a way to another floor (a click shows it), the quests given or turned in
-- at a spot (MapUtils' places).

local ShowFloor

local function FloorName(index)
	local f = entry.floors[index]
	return f and f.name or L.DUNGEON_FLOOR_N:format(index)
end

local function QuestTitle(quest)
	local title = ns.Quests:Title(quest.q)
	return title ~= tostring(quest.q) and title or quest.n
end

--[[ The quests' items and objectives (MapUtils' places): in the dungeon (entry.objects) and in
the zones outside (ns.DungeonWorldPins, pins of the world map and the minimap). Shown as MapUtils
does: an objective while one of its quests is in the log and not yet complete; an item while one
of its quests is in the log, or always when it starts one (or no quest of it is known), dimmed
once one is turned in. ]]

-- an item whose icon is not known yet: our painted question mark (the markers', Markers.lua), whole;
-- the items' icons are the game's, their frame cut off
local QUESTION = ns.MEDIA .. "Markers\\question"
local ICON_COORDS = {0.08, 0.92, 0.08, 0.92}
local WHOLE = {0, 1, 0, 1}
local GetItemIconByID = C_Item.GetItemIconByID or GetItemIcon

local function InLog(questID)
	return C_QuestLog.GetLogIndexForQuestID(questID) ~= nil
end

local function ObjectShown(object)
	if not object.q then return object.icon == nil end
	if object.item and object.start then return true end
	for _, questID in ipairs(object.q) do
		if InLog(questID) and not (object.icon and C_QuestLog.IsComplete(questID)) then return true end
	end
	return false
end

local function ObjectDone(object)
	for _, questID in ipairs(object.item and object.q or {}) do
		if ns.Quests:IsDone(questID) then return true end
	end
	return false
end

local function ObjectIcon(object)
	return object.icon or GetItemIconByID(object.item) or QUESTION
end

local function ItemName(itemID)
	return C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemID) or GetItemInfo(itemID)
end

-- An item or an objective in the tooltip (its owner set): one alone, an item as the game shows it;
-- several, a line each.
local function ObjectTooltip(object, alone)
	if object.item and alone then
		GameTooltip:SetItemByID(object.item)
	else
		local name = object.item and (ItemName(object.item) or ("#" .. object.item)) or object.n
		if not name and object.q then name = ns.Quests:Title(object.q[1]) end
		GameTooltip:AddLine(("|T%s:14:14|t %s"):format(ObjectIcon(object), name or "?"), T.RGBA("title"))
	end
	local seen = {}
	for _, questID in ipairs(object.q or {}) do
		local title = ns.Quests:Title(questID)
		if not seen[title] and title ~= tostring(questID) then
			seen[title] = true
			local done = ns.Quests:IsDone(questID)
			GameTooltip:AddLine(L.DUNGEON_OBJECT_QUEST:format(title) .. (done and " (" .. L.DUNGEON_QUEST_DONE .. ")" or ""),
				T.RGBA(done and "textMuted" or "title"))
		end
	end
	if object.patrol then GameTooltip:AddLine(L.DUNGEON_OBJECT_PATROL, T.RGBA("textMuted")) end
	if object.hint then GameTooltip:AddLine(object.hint, T.RGBA("textMuted")) end
end

local function MarkEnter(self)
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	if self.kind == "object" then
		ObjectTooltip(self.object, true)
	elseif self.kind == "entrance" then
		GameTooltip:SetText(L.DUNGEON_ENTRANCE, T.RGBA("title"))
	elseif self.kind == "link" then
		GameTooltip:SetText(L.DUNGEON_LINK:format(FloorName(self.to)), T.RGBA("title"))
		GameTooltip:AddLine(L.DUNGEON_LINK_HINT, T.RGBA("textMuted"))
	else
		for _, quest in ipairs(self.quests) do
			local done = ns.Quests:IsDone(quest.q)
			GameTooltip:AddLine(QuestTitle(quest), T.RGBA(done and "textMuted" or "title"))
			GameTooltip:AddLine(done and L.DUNGEON_QUEST_DONE or (quest.start and L.DUNGEON_QUEST_START or L.DUNGEON_QUEST_END),
				T.RGBA(done and "success" or "textMuted"))
		end
	end
	GameTooltip:Show()
end

local function MarkClick(self)
	if self.kind == "link" then ShowFloor(self.to, true) end
end

local function Mark(index)
	local mark = marks[index]
	if mark then return mark end
	mark = CreateFrame("Button", nil, pinLayer)
	mark:SetFrameLevel(pinLayer:GetFrameLevel() + 1)
	mark:RegisterForClicks("LeftButtonUp")
	mark.icon = mark:CreateTexture(nil, "ARTWORK")
	mark.icon:SetAllPoints()
	mark.label = T.Text(mark, "Number", "OVERLAY")
	mark.label:SetPoint("CENTER", mark, "BOTTOMRIGHT", -2, 3)
	mark.label:SetShadowOffset(1, -1)
	mark:SetScript("OnEnter", MarkEnter)
	mark:SetScript("OnLeave", GameTooltip_Hide)
	mark:SetScript("OnClick", MarkClick)
	marks[index] = mark
	return mark
end

local function UpdateMarks(drawn)
	local shown = 0
	local function Add(kind, x, y, icon, size)
		shown = shown + 1
		local mark = Mark(shown)
		mark.kind, mark.x, mark.y = kind, x, y
		mark:SetSize(size, size)
		mark.icon:SetTexture(icon)
		mark.icon:SetTexCoord(0, 1, 0, 1)
		mark.icon:SetDesaturated(false)
		mark.icon:SetAlpha(1)
		mark.label:SetText("")
		mark:Show()
		return mark
	end
	for _, door in ipairs(drawn and entry.entrances or {}) do
		if door.f == floorIndex then Add("entrance", door.x, door.y, ENTRANCE_ICON, PIN_SIZE) end
	end
	for _, link in ipairs(drawn and entry.links or {}) do
		if link.f == floorIndex then
			local mark = Add("link", link.x, link.y, LINK_ICON, MARK_SIZE)
			mark.to = link.to
			mark.label:SetText(link.to)
		end
	end
	-- the quests of a spot in one mark (given and turned in at the same NPC)
	local spots = {}
	for _, quest in ipairs(drawn and entry.quests or {}) do
		if quest.f == floorIndex then
			local key = quest.x .. ":" .. quest.y
			local mark = spots[key]
			if not mark then
				mark = Add("quest", quest.x, quest.y, TURNIN_ICON, MARK_SIZE)
				mark.quests = {}
				spots[key] = mark
			end
			mark.quests[#mark.quests + 1] = quest
			if quest.start then mark.icon:SetTexture(QUEST_ICON) end
		end
	end
	for _, mark in pairs(spots) do
		local done = true
		for _, quest in ipairs(mark.quests) do
			if not ns.Quests:IsDone(quest.q) then done = false end
		end
		mark.icon:SetDesaturated(done)
		mark.icon:SetAlpha(done and 0.5 or 1)
	end
	-- the quests' items and objectives (only while their quests are in the log)
	for _, object in ipairs(drawn and entry.objects or {}) do
		if object.f == floorIndex and ObjectShown(object) then
			local icon = ObjectIcon(object)
			local mark = Add("object", object.x, object.y, icon, MARK_SIZE)
			mark.object = object
			mark.icon:SetTexCoord(unpack(icon == QUESTION and WHOLE or ICON_COORDS))
			local done = ObjectDone(object)
			mark.icon:SetDesaturated(done)
			mark.icon:SetAlpha(done and 0.5 or 1)
		end
	end
	for index = shown + 1, #marks do
		marks[index]:Hide()
	end
end

-- The bosses of the drawn floor shown (none on the 3D map: their places are the drawing's).
local function UpdatePins()
	local shown = 0
	local drawn = HasDrawn() and not IsReal()
	for number, boss in ipairs(drawn and entry.bosses or {}) do
		if boss.f == floorIndex then
			shown = shown + 1
			local pin = Pin(shown)
			pin.boss, pin.number, pin.x, pin.y = boss, number, boss.x, boss.y
			pin.label:SetText(number)
			PaintPin(pin)
			pin:Show()
		end
	end
	for index = shown + 1, #pins do
		pins[index]:Hide()
	end
	UpdateMarks(drawn)
end

local function RowClick(self)
	local boss = self.boss
	if not (boss and boss.f and HasDrawn()) then return end
	if IsReal() then -- (the boss's place is on the drawn map)
		ns.db.dungeonMapReal = false
		ShowFloor(boss.f, true)
		modeButton:SetText(L.DUNGEON_REAL)
	elseif boss.f ~= floorIndex then
		ShowFloor(boss.f, true)
	end
	Focus(boss.x, boss.y, 2)
end

-- A boss's row (in the section's content: folded with it), the system's row hover.
local function Row(index)
	local row = rows[index]
	if row then return row end
	row = CreateFrame("Button", nil, listSection.Content)
	row:SetHeight(ROW_H)
	row.check = Skin.Glyph(row, "check", ROW_CHECK, "OVERLAY", 0, "success") -- (defeated: the tracker's mark)
	row.check:SetPoint("LEFT", T.space.xs, 0)
	row.text = T.Text(row, "SmallText")
	row.text:SetPoint("LEFT", T.space.xs, 0)
	row.text:SetPoint("RIGHT", -T.space.xs, 0)
	row.text:SetJustifyH("LEFT")
	Skin.RowHover(row, row)
	row:SetScript("OnClick", RowClick)
	rows[index] = row
	return row
end

-- The list: its section's header (the bosses, folded or not), the run's summary under its rule
-- (shown folded too), then the rows.
UpdateList = function()
	local bosses = entry and entry.bosses or {}
	local open = ns.db.dungeonList ~= false
	local said = summary:GetText() ~= nil and summary:GetText() ~= ""
	list:SetShown(#bosses > 0 or said)
	listSection.Header.Text:SetText(L.DUNGEON_BOSSES .. " (" .. #bosses .. ")")
	local top = said and math.ceil(summary:GetStringHeight()) + T.space.xs or 0 -- (the summary's room)
	local floors = HasDrawn() and #entry.floors or 0
	for index, boss in ipairs(bosses) do
		local row = Row(index)
		row:ClearAllPoints()
		row:SetPoint("TOPLEFT", listSection.Content, "TOPLEFT", 0, -top - (index - 1) * ROW_H)
		row:SetPoint("RIGHT", listSection.Content, "RIGHT")
		row.boss = boss
		local dead = IsDead(boss)
		local text = index .. ". " .. BossName(boss)
		if floors > 1 and boss.f then text = text .. "  (" .. boss.f .. ")" end
		row.check:SetShown(dead)
		row.text:SetPoint("LEFT", T.space.xs + (dead and ROW_CHECK + T.space.xs or 0), 0)
		row.text:SetText(text)
		local here = not IsReal() and boss.f == floorIndex
		row.text:SetTextColor(T.RGBA(dead and "textDisabled" or (here and "text" or "textMuted")))
		row:Show()
	end
	for index = #bosses + 1, #rows do
		rows[index]:Hide()
	end
	listSection.contentHeight = top + #bosses * ROW_H
	listSection.Content:SetHeight(listSection.contentHeight)
	listSection:SetCollapsed(not open)
	-- (folded, the summary still shows under the rule)
	list:SetHeight(LIST_PAD * 2 + listSection:GetHeight() + (open and 0 or top))
end


--[[ Floors ]]--

local function Learned()
	local key = RunKey(entryKey)
	ns.db.dungeonFloors[key] = ns.db.dungeonFloors[key] or {}
	return ns.db.dungeonFloors[key]
end

local function SubZone()
	local sub = GetSubZoneText()
	if not sub or issecret(sub) or sub == "" then return end
	return sub
end

-- The drawn floor of a sub-zone, once known (or named as it, on an English client).
local function FloorOf(sub)
	if not (sub and HasDrawn()) then return end
	local floor = Learned()[sub]
	if floor and entry.floors[floor] then return floor end
	for index, f in ipairs(entry.floors) do
		if f.name == sub then return index end
	end
end

-- ...of the sub-zone you are in.
local function FloorHere()
	return FloorOf(SubZone())
end

-- The enemies the run killed on a drawn floor (by the sub-zones known to be on it).
local function FloorKills(index)
	local run = ns.DungeonRun:Get()
	if not run or IsReal() then return 0 end
	return ns.DungeonRun:FloorKills(run, FloorOf)[index] or 0
end

local function FloorText(index)
	local floors = IsReal() and real or entry.floors
	local f = floors[index]
	local name = f.name or (IsReal() and #floors > 1 and L.DUNGEON_PART_N or L.DUNGEON_FLOOR_N):format(index)
	return #floors > 1 and (name .. "  " .. T.Paint("textMuted", index .. "/" .. #floors)) or name
end

-- The floor's name, and under it the enemies the run killed there (a line of its own: the name
-- and the floor buttons fill the header's middle).
local function SetFloorText(index)
	floorLabel:SetText(index and FloorText(index) or "")
	local kills = index and FloorKills(index) or 0
	floorKills:SetText(kills > 0 and L.RUN_FLOOR_KILLS:format(kills) or "")
end

-- No map in the view: a card that says why, with the way to the drawn map when there is one.
local function ShowMissing(text)
	for i = 1, 12 do
		tiles[i]:Hide()
	end
	artTexture:Hide()
	SetFloorText(nil)
	prevButton:Hide()
	nextButton:Hide()
	credit:Hide()
	missing.text:SetText(text)
	missing.button:SetShown(IsReal() and HasDrawn())
	missing:SetHeight(missing.text:GetStringHeight() + (missing.button:IsShown() and 104 or 70))
	missing:Show()
	UpdatePins()
	UpdateList()
end

-- Shows a floor of the view shown (the drawn or the 3D map); manual: chosen by the user.
ShowFloor = function(index, manual)
	local realView = IsReal()
	local floors = realView and real or entry.floors
	index = max(1, min(#floors, index or 1))
	local changed
	if realView then
		changed, realIndex = index ~= realIndex, index
	else
		if manual then chosen = true end
		changed, floorIndex = index ~= floorIndex, index
	end
	local f = floors[index]
	-- (a picture the game cannot open answers false, and would be drawn green: the card instead.
	-- Pictures added since the game started are not seen before it starts again.)
	local failed = false
	missing:Hide()
	if f.tiles then
		artTexture:Hide()
		for i = 1, 12 do
			local file = f.tiles[i]
			-- (the 3D map's pictures are ours, by name; the game's art, by file ID)
			if type(file) == "string" then file = REAL_PATH .. file end
			if tiles[i]:SetTexture(file, nil, nil, "TRILINEAR") == false then failed = true end
			tiles[i]:Show()
		end
	else
		for i = 1, 12 do
			tiles[i]:Hide()
		end
		if artTexture:SetTexture(DRAWN_PATH .. f.art, nil, nil, "TRILINEAR") == false then failed = true end
		artTexture:SetTexCoord(0, f.right or 1, 0, f.bottom or 1)
		artTexture:Show()
	end
	if failed then
		ShowMissing(L.DUNGEON_MAP_FAILED)
		return
	end
	SetFloorText(index)
	prevButton:SetShown(#floors > 1)
	nextButton:SetShown(#floors > 1)
	prevButton:SetEnabled(index > 1)
	nextButton:SetEnabled(index < #floors)
	UI.Refresh(prevButton)
	UI.Refresh(nextButton)
	local by = not realView and (f.credit or entry.credit)
	credit:SetText(by and L.DUNGEON_CREDIT:format(by) or "")
	credit:SetShown(by and true or false)
	if changed then zoom, wantX, wantY = 1, 0.5, 0.5 end
	UpdatePins()
	UpdateList()
	Place()
end

-- The view shown again from scratch (another dungeon, or the drawn and 3D maps switched).
local function ShowView()
	modeButton:SetShown(HasDrawn())
	modeButton:SetText(IsReal() and L.DUNGEON_DRAWN or L.DUNGEON_REAL)
	if not (HasDrawn() or HasReal()) then
		ShowMissing(L.DUNGEON_NO_ART)
		return
	end
	if IsReal() and not HasReal() then
		ShowMissing(L.DUNGEON_REAL_NONE)
		return
	end
	zoom, wantX, wantY = 1, 0.5, 0.5
	if IsReal() then
		ShowFloor(realIndex)
	else
		ShowFloor(FloorHere() or floorIndex)
	end
end

local function UpdateWhere()
	local sub = SubZone()
	where:SetText(sub and L.DUNGEON_IN:format(sub) or "")
end

-- The run, at the top of the bosses' list: the time, the bosses, the enemies, the loot.
local function UpdateSummary()
	if not summary then return end
	local Run = ns.DungeonRun
	local run = Run:Get()
	if not run then
		if summary:GetText() ~= "" then
			summary:SetText("")
			UpdateList()
		end
		return
	end
	local dead, total = Run:BossCount(run, entry) -- (the tracker's and the history's count)
	local parts = {Run:Clock(Run:Elapsed(run))}
	if total > 0 then parts[#parts + 1] = L.RUN_SUMMARY_BOSSES:format(dead, total) end
	local trash = Run:TrashTotal(entryKey)
	parts[#parts + 1] = trash and L.RUN_SUMMARY_KILLS_OF:format(run.kills, trash) or L.RUN_SUMMARY_KILLS:format(run.kills)
	local money, items = Run:Loot(run)
	if money + items > 0 then parts[#parts + 1] = Run:Money(money + items) end
	local text = table.concat(parts, "  ·  ")
	local lines = summary:GetStringHeight()
	summary:SetText(text)
	if summary:GetStringHeight() ~= lines then UpdateList() end
end


--[[ Frames ]]--

local function OnMouseDown(_, button)
	if button ~= "LeftButton" then return end
	local x, y = GetCursorPosition()
	drag = {x = x, y = y, wx = wantX, wy = wantY}
end

local function OnMouseUp(_, button)
	if button == "LeftButton" then
		drag = nil
	elseif button == "RightButton" then
		DungeonMap:Dismiss()
	end
end

local tick = 0

local function OnUpdate(_, elapsed)
	-- the run's time, once a second
	tick = tick - elapsed
	if tick <= 0 then
		tick = 1
		UpdateSummary()
	end
	if not drag then return end
	if not IsMouseButtonDown("LeftButton") then
		drag = nil
		return
	end
	local x, y = GetCursorPosition()
	local dx, dy = x - drag.x, y - drag.y
	if not drag.moved and abs(dx) + abs(dy) < DRAG_PIXELS then return end
	drag.moved = true
	local scale = canvas:GetEffectiveScale()
	wantX = drag.wx - dx / scale / ART_W
	wantY = drag.wy + dy / scale / ART_H
	Place()
	-- (the clamped middle: a drag past the edge does not pile up)
	drag.wx, drag.wy = wantX + dx / scale / ART_W, wantY - dy / scale / ART_H
end

local function Create()
	if view then return end
	view = CreateFrame("Frame", nil, scroll)
	view:SetAllPoints(scroll)
	view:SetFrameLevel(scroll:GetFrameLevel() + LEVEL)
	view:EnableMouse(true)
	view:SetClipsChildren(true)
	local background = view:CreateTexture(nil, "BACKGROUND", nil, -8)
	background:SetAllPoints()
	background:SetColorTexture(T.RGBA("window", 1)) -- (opaque: our map under it)

	-- the map: the stage cuts it, the canvas is the picture at its scale
	stage = CreateFrame("Frame", nil, view)
	stage:SetAllPoints()
	stage:SetClipsChildren(true)
	stage:EnableMouse(true)
	stage:EnableMouseWheel(true)
	stage:SetScript("OnMouseDown", OnMouseDown)
	stage:SetScript("OnMouseUp", OnMouseUp)
	stage:SetScript("OnMouseWheel", function(_, delta) Zoom(delta) end)
	stage:SetScript("OnUpdate", OnUpdate)
	canvas = CreateFrame("Frame", nil, stage)
	canvas:SetSize(ART_W, ART_H)
	canvas:SetClipsChildren(true)
	for i = 1, 12 do
		local tile = canvas:CreateTexture(nil, "BACKGROUND")
		tile:SetSize(TILE, TILE)
		tile:SetPoint("TOPLEFT", canvas, "TOPLEFT", ((i - 1) % 4) * TILE, -math.floor((i - 1) / 4) * TILE)
		tiles[i] = tile
	end
	artTexture = canvas:CreateTexture(nil, "BACKGROUND")
	artTexture:SetAllPoints()
	pinLayer = CreateFrame("Frame", nil, stage)
	pinLayer:SetAllPoints()
	pinLayer:SetFrameLevel(stage:GetFrameLevel() + 10)

	-- the top: the dungeon and where in it, the floors, the buttons
	local top = CreateFrame("Frame", nil, view)
	top:SetPoint("TOPLEFT")
	top:SetPoint("TOPRIGHT")
	top:SetHeight(HEADER_H)
	top:SetFrameLevel(view:GetFrameLevel() + 30)
	local shade = top:CreateTexture(nil, "BACKGROUND")
	shade:SetAllPoints()
	shade:SetColorTexture(T.RGBA("overlay"))
	title = T.Text(top, "Title")
	title:SetPoint("TOPLEFT", MARGIN, -7)
	where = T.Text(top, "Small")
	where:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -3)
	floorLabel = T.Text(top, "Heading")
	floorLabel:SetPoint("CENTER", top, "CENTER", 0, 0)
	floorKills = T.Text(top, "Small")
	floorKills:SetPoint("TOP", floorLabel, "BOTTOM", 0, -2)
	-- the floors' steppers: our chevron (Kit.PointChevron: the art points down)
	prevButton = UI.IconButton(top, {icon = "chevron", style = "button", onClick = function()
		ShowFloor((IsReal() and realIndex or floorIndex) - 1, true)
	end})
	Kit.PointChevron(prevButton.fuiIcon, "left")
	prevButton:SetPoint("RIGHT", floorLabel, "LEFT", -10, 0)
	nextButton = UI.IconButton(top, {icon = "chevron", style = "button", onClick = function()
		ShowFloor((IsReal() and realIndex or floorIndex) + 1, true)
	end})
	Kit.PointChevron(nextButton.fuiIcon, "right")
	nextButton:SetPoint("LEFT", floorLabel, "RIGHT", 10, 0)
	worldButton = UI.Button(top, {text = L.DUNGEON_WORLD_MAP, onClick = function() DungeonMap:Dismiss() end})
	worldButton:SetPoint("RIGHT", top, "RIGHT", -RIGHT_GAP, 0)
	modeButton = UI.Button(top, {text = L.DUNGEON_REAL, onClick = function()
		ns.db.dungeonMapReal = not IsReal()
		ShowView()
	end})
	modeButton:SetPoint("RIGHT", worldButton, "LEFT", -6, 0)

	-- the bosses' list, top left
	list = CreateFrame("Frame", nil, view)
	list:SetWidth(LIST_W)
	list:SetPoint("TOPLEFT", view, "TOPLEFT", MARGIN, -HEADER_H - MARGIN)
	list:SetFrameLevel(view:GetFrameLevel() + 20)
	Skin.Box(list, "card")
	list.fuiFill:SetVertexColor(T.RGBA("window", 0.85))
	-- the bosses folded or not (the section's header), their rows in its content
	listSection = UI.Section(list, {title = L.DUNGEON_BOSSES, onToggle = function(section)
		ns.db.dungeonList = not section.collapsed
		UpdateList()
	end})
	listSection:SetPoint("TOPLEFT", list, "TOPLEFT", LIST_PAD, -LIST_PAD)
	listSection:SetPoint("TOPRIGHT", list, "TOPRIGHT", -LIST_PAD, -LIST_PAD)
	-- the run in a line or two under the rule: the time, the bosses, the enemies, the loot
	-- (DungeonRun.lua); the list's own, not the section's: shown folded too
	summary = T.Text(list, "Small")
	summary:SetPoint("TOPLEFT", listSection.Rule, "BOTTOMLEFT", 0, -T.space.xs)
	summary:SetWidth(LIST_W - LIST_PAD * 2)
	summary:SetJustifyH("LEFT")
	summary:SetWordWrap(true)
	summary:SetTextColor(T.RGBA("text"))
	summary:SetText("")

	-- no map to show: a card in the middle
	missing = CreateFrame("Frame", nil, view)
	missing:SetSize(440, 150)
	missing:SetPoint("CENTER", view, "CENTER", 0, -HEADER_H / 2)
	missing:SetFrameLevel(view:GetFrameLevel() + 25)
	Skin.Box(missing, "card")
	local icon = missing:CreateTexture(nil, "ARTWORK")
	icon:SetSize(36, 36)
	icon:SetPoint("TOP", 0, -14)
	icon:SetTexture(NO_MAP_ICON) -- (painted: its own margin, not cut as the game's icons)
	missing.text = T.Text(missing, "Body")
	missing.text:SetPoint("TOP", icon, "BOTTOM", 0, -10)
	missing.text:SetWidth(400)
	missing.text:SetWordWrap(true)
	missing.button = UI.Button(missing, {text = L.DUNGEON_DRAWN, onClick = function()
		ns.db.dungeonMapReal = false
		ShowView()
	end})
	missing.button:SetPoint("BOTTOM", 0, 14)
	missing:Hide()
	credit = T.Text(view, "Small")
	credit:SetPoint("BOTTOMLEFT", view, "BOTTOMLEFT", MARGIN, MARGIN)

	view:SetScript("OnSizeChanged", Place)
	view:SetScript("OnHide", function()
		drag = nil
		-- the drawn floor left open, when chosen, is the sub-zone's (FloorHere)
		local sub = HasDrawn() and chosen and SubZone()
		if sub then Learned()[sub] = floorIndex end
		chosen = nil
	end)
	view:Hide()

	-- put away: the way back, at the map's top right
	backButton = UI.Button(scroll, {text = L.DUNGEON_BACK, onClick = function()
		dismissed = false
		DungeonMap:Refresh()
	end})
	backButton:SetPoint("TOPRIGHT", scroll, "TOPRIGHT", -RIGHT_GAP, -MARGIN)
	backButton:SetFrameLevel(scroll:GetFrameLevel() + LEVEL)
	backButton:Hide()
end


--[[ Shown ]]--

local function Open(key, data, name)
	Create()
	local another = key ~= entryKey
	if another then -- another dungeon: whole, on the floor you are on
		entryKey, entry, real = key, data, ns.DungeonReal and ns.DungeonReal[key]
		floorIndex, realIndex, chosen = 1, 1, nil
	end
	title:SetText(name or "")
	UpdateWhere()
	UpdateSummary()
	backButton:Hide()
	local shown = view:IsShown()
	view:Show()
	if another or not shown then
		ShowView()
	end
end

function DungeonMap:IsShown()
	return view and view:IsShown() or false
end

-- The map opened, or the place changed with it open.
function DungeonMap:Refresh()
	if not (map and map:IsShown()) then return end
	local key, data, name
	-- (OpenMap, when loaded, has the map and its own dungeon maps)
	if ns.db.dungeonMap and not ns.MapZoom:IsBlocked() then key, data, name = Current() end
	if not key then
		if view then
			view:Hide()
			backButton:Hide()
		end
		return
	end
	if dismissed then
		Create()
		view:Hide()
		backButton:Show()
		return
	end
	Open(key, data, name)
end

-- A boss shown on its floor of the drawn map (the tracker's click), the map open.
function DungeonMap:ShowBoss(boss)
	if self:IsShown() and boss then RowClick({boss = boss}) end
end

function DungeonMap:Dismiss()
	dismissed = true
	self:Refresh()
end

function DungeonMap:Apply()
	self:Refresh()
end


--[[ Events ]]--

local function Setup()
	map = WorldMapFrame
	scroll = map and map.ScrollContainer
	if not scroll then return end
	map:HookScript("OnShow", function() F.Call(DungeonMap.Refresh, DungeonMap) end)
	map:HookScript("OnHide", function() dismissed = false end)
end

local function PlaceChanged()
	if not DungeonMap:IsShown() then return end
	UpdateWhere()
	-- another sub-zone with a known floor: there (on the drawn map)
	if not IsReal() and not drag then
		local floor = FloorHere()
		if floor and floor ~= floorIndex then ShowFloor(floor) end
	end
end

ns:On("Login", function()
	if WorldMapFrame then
		Setup()
	elseif EventUtil and EventUtil.ContinueOnAddOnLoaded then
		EventUtil.ContinueOnAddOnLoaded("Blizzard_WorldMap", Setup)
	end
end)

ns:RegisterEvent("ZONE_CHANGED", PlaceChanged)
ns:RegisterEvent("ZONE_CHANGED_INDOORS", PlaceChanged)
for _, event in ipairs({"ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD"}) do
	ns:RegisterEvent(event, function() F.Call(DungeonMap.Refresh, DungeonMap) end)
end

--[[ The zones' pins of the dungeons' quests: their items and objectives outside (as in the
dungeon), on the world map and the minimap, with the dungeons' entrances (option "dungeons"). ]]

local WorldObjects = {}

function WorldObjects:IsEnabled()
	return ns.db.dungeons and ns.DungeonWorldPins ~= nil
end

function WorldObjects:Collect(mapID, _, add, context)
	if context and context.neighbor then return end -- (reads the quest log)
	for _, object in ipairs(ns.DungeonWorldPins[mapID] or {}) do
		if ObjectShown(object) then
			local icon = ObjectIcon(object)
			add({x = object.x, y = object.y, icon = icon, coords = icon ~= QUESTION and ICON_COORDS or nil, scale = 0.8,
				desaturate = ObjectDone(object) or nil, object = object, level = 1})
		end
	end
end

function WorldObjects:Tooltip(_, list)
	for _, entry in ipairs(list) do
		ObjectTooltip(entry.object, #list == 1)
	end
end

ns.Pins:Register(WorldObjects)

-- What the zones' pins show now, in one string (pins laid again only when it changes).
local worldState
local function WorldState()
	local parts = {}
	for mapID, list in pairs(ns.DungeonWorldPins or {}) do
		for index, object in ipairs(list) do
			if ObjectShown(object) then
				parts[#parts + 1] = mapID .. ":" .. index .. (ObjectDone(object) and "d" or "")
			end
		end
	end
	table.sort(parts)
	return table.concat(parts, ",")
end

-- A quest taken, dropped, advanced or turned in: the items and objectives shown, and the quests'
-- marks dimmed (a moment after: Quests.lua learns a turn-in on the same event).
local function QuestsChanged()
	ns:Defer("dungeonMapQuests", function()
		if DungeonMap:IsShown() then UpdatePins() end
		local state = WorldState()
		if state ~= worldState then
			worldState = state
			ns.Pins:MarkDirty(WorldObjects) -- (its own pins only: the others kept by map stay)
		end
	end, 0.5)
end
for _, event in ipairs({"QUEST_TURNED_IN", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_LOG_UPDATE"}) do
	ns:RegisterEvent(event, QuestsChanged)
end

-- The run changed (a boss down, an enemy killed, a boss marked by hand): what the map shows of it.
ns:On("DungeonRunChanged", function()
	if not DungeonMap:IsShown() then return end
	UpdatePins()
	UpdateList()
	UpdateSummary()
	if HasDrawn() and not IsReal() and not missing:IsShown() then SetFloorText(floorIndex) end
end)
