--[[
	ForeverMap: the dungeon tracker. Inside a dungeon, a small panel with the run
	(DungeonRun.lua): the time, the experience from mobs, the loot's worth, the enemies killed (of
	the dungeon's, once a full run has been seen), the group's deaths and the bosses and rares,
	each by its portrait (Map\Media\Portraits, from the DungeonJournal; a number where there is
	none): a check over the defeated, the rares not found yet greyed out. The bosses as the
	DungeonJournal's tracker has them (DungeonRun.lua's slots, the data's panel): the journal's order,
	a group as one portrait (the Ring of Law's fighters: the one seen, a "?" before; the altar's
	trolls), the optional ones only once down, the other faction's and the hidden rares left out. The
	count is the history's: the bosses with an encounter.

	Tied to the dungeon's map (DungeonMap.lua): the same run, so a boss marked on one is marked on
	the other; a click on a boss opens the map on its floor, the boss in view (after the fight, if
	in one); a right-click marks it defeated, or not, as the map's right-click does.

	The cross hides it until the next run (/foui map dungeon brings it back); Reset starts the run
	over. Moved in the game's Edit Mode (Layout/EditMode.lua). On and off by the option
	"dungeonTracker".

	History (DungeonRun.lua's): the time's tooltip gives the dungeon's best run; the History link
	opens the runs, the first view of the character window's History page (its side tab; the PvP
	encounters of Hub/Encounters.lua are the other view) (this dungeon's or all,
	a row each: when, who, time, bosses, enemies, deaths, XP per hour, loot); /foui map history
	opens it too, and the dungeon entrances' pins say the best and the last run (AddRunLines).
--]]

local _, F = ...
local ns = F.Map
local T = F.Theme
local Skin = T.Skin
local UI = F.UI
local L = F.L -- (F.AddStrings writes there; the map's own table is ns.L)

local Tracker = {}
ns.DungeonTracker = Tracker

F.AddStrings({
	TRACKER_TITLE = "Dungeon tracker",
	TRACKER_TIME = "Time",
	TRACKER_TIME_TIP = "From the group's first kill to the last boss.",
	TRACKER_XP = "Mob XP",
	TRACKER_XP_TIP = "Experience from killing, the quests' left out.",
	TRACKER_LOOT = "Loot value",
	TRACKER_LOOT_TIP = "Money looted: %s\nItems looted, at the vendor's price: %s",
	TRACKER_KILLS = "Enemies",
	TRACKER_KILLS_TIP = "Enemies the group killed (critters and bosses left out). How many the dungeon has is learned from your first run with every boss down.",
	TRACKER_DEATHS = "Deaths",
	TRACKER_DEATHS_TIP = "The group's deaths in this run.",
	TRACKER_BOSSES = "Bosses",
	TRACKER_RARES = "Rares",
	TRACKER_RESET = "Reset",
	TRACKER_RESET_TIP = "Start this dungeon's run over: the time, the kills and the bosses back to nothing.",
	TRACKER_RESET_ASK = "Start the run of %s over?",
	TRACKER_CLOSE = "Hide until the next run (|cffffd200/foui map dungeon|r shows it again)",
	TRACKER_DEAD_AT = "Defeated at %s",
	TRACKER_DEAD = "Defeated",
	TRACKER_ALIVE = "Not defeated yet",
	TRACKER_RARE_UNSEEN = "Not found in this run",
	TRACKER_RARE_SEEN = "Found, not killed",
	TRACKER_GROUP_ONE = "One of them fights, at random: %s",
	TRACKER_GROUP_ALL = "All of them: %s",
	TRACKER_CLICK_MAP = "Click: show it on the dungeon's map",
	TRACKER_RIGHT_DEAD = "Right-click: mark it defeated, or not",
	TRACKER_COMBAT = "The map opens after the fight.",
	TRACKER_NOT_IN = "You are not in a dungeon.",
	TRACKER_BEST = "Best: %s (%s, level %d)",
	TRACKER_RUNS = "Runs: %d",
	TRACKER_HISTORY = "History",
	TRACKER_HISTORY_TIP = "Your runs of this dungeon (and of the others): time, bosses, enemies, deaths, XP per hour and loot.",
	HISTORY_TITLE = "Dungeon runs",
	HISTORY_PAGE = "History",
	HISTORY_TAB_HINT = "Your dungeon runs and the enemy players you fought.",
	HISTORY_DUNGEONS = "Dungeons",
	HISTORY_THIS = "This dungeon",
	HISTORY_ALL = "All dungeons",
	HISTORY_EMPTY = "No run kept yet. A run enters the history when you leave the dungeon, defeat its last boss or reset it.",
	HISTORY_OPEN = "Open the dungeon runs",
	MENU_RUNS = "Dungeon runs",
	HISTORY_HINT = "Every dungeon run that ended: time, bosses, enemies, deaths, XP per hour and loot. Hover a run for all of it.",
	HISTORY_UNDONE = "(not finished)",
	HISTORY_WHEN = "When",
	HISTORY_WHO = "Who",
	HISTORY_TIME = "Time",
	HISTORY_BOSSES = "Bosses",
	HISTORY_KILLS = "Enemies",
	HISTORY_DEATHS = "Deaths",
	HISTORY_XPH = "XP/h",
	HISTORY_LOOT = "Loot",
	HISTORY_PIN = "Your runs: %d  ·  best %s  ·  last %s",
	HISTORY_PIN_NOBEST = "Your runs: %d  ·  last %s",
	HISTORY_PIN_WING = "  %s: best %s",
	OPT_DUNGEON_TRACKER = "Dungeon tracker",
	OPT_DUNGEON_TRACKER_TIP = "Inside a dungeon, a panel with the run: the time, the experience from mobs, the loot's worth, the enemies killed, the deaths, and the bosses and rares (a click opens the boss on the dungeon's map). Moved in Edit Mode.",
}, {
	TRACKER_TITLE = "Painel da masmorra",
	TRACKER_TIME = "Tempo",
	TRACKER_TIME_TIP = "Da primeira morte do grupo até o último chefe.",
	TRACKER_XP = "XP de mobs",
	TRACKER_XP_TIP = "Experiência por matar, sem a das missões.",
	TRACKER_LOOT = "Valor do saque",
	TRACKER_LOOT_TIP = "Dinheiro saqueado: %s\nItens saqueados, pelo preço do vendedor: %s",
	TRACKER_KILLS = "Inimigos",
	TRACKER_KILLS_TIP = "Inimigos que o grupo matou (bichinhos e chefes não contam). Quantos a masmorra tem é aprendido na sua primeira run com todos os chefes derrotados.",
	TRACKER_DEATHS = "Mortes",
	TRACKER_DEATHS_TIP = "As mortes do grupo nesta run.",
	TRACKER_BOSSES = "Chefes",
	TRACKER_RARES = "Raros",
	TRACKER_RESET = "Zerar",
	TRACKER_RESET_TIP = "Começa a run desta masmorra de novo: tempo, mortes e chefes zerados.",
	TRACKER_RESET_ASK = "Começar a run de %s de novo?",
	TRACKER_CLOSE = "Esconder até a próxima run (|cffffd200/foui map masmorra|r mostra de novo)",
	TRACKER_DEAD_AT = "Derrotado aos %s",
	TRACKER_DEAD = "Derrotado",
	TRACKER_ALIVE = "Ainda não derrotado",
	TRACKER_RARE_UNSEEN = "Não encontrado nesta run",
	TRACKER_RARE_SEEN = "Encontrado, não morto",
	TRACKER_GROUP_ONE = "Um deles luta, ao acaso: %s",
	TRACKER_GROUP_ALL = "Todos eles: %s",
	TRACKER_CLICK_MAP = "Clique: ver no mapa da masmorra",
	TRACKER_RIGHT_DEAD = "Clique direito: marcar como derrotado, ou não",
	TRACKER_COMBAT = "O mapa abre depois da luta.",
	TRACKER_NOT_IN = "Você não está numa masmorra.",
	TRACKER_BEST = "Melhor: %s (%s, nível %d)",
	TRACKER_RUNS = "Runs: %d",
	TRACKER_HISTORY = "Histórico",
	TRACKER_HISTORY_TIP = "Suas runs desta masmorra (e das outras): tempo, chefes, inimigos, mortes, XP por hora e saque.",
	HISTORY_TITLE = "Runs de masmorra",
	HISTORY_PAGE = "Histórico",
	HISTORY_TAB_HINT = "Suas runs de masmorra e os jogadores inimigos com quem você lutou.",
	HISTORY_DUNGEONS = "Masmorras",
	HISTORY_THIS = "Esta masmorra",
	HISTORY_ALL = "Todas as masmorras",
	HISTORY_EMPTY = "Nenhuma run guardada ainda. Uma run entra no histórico quando você sai da masmorra, derrota o último chefe ou zera a run.",
	HISTORY_OPEN = "Abrir as runs de masmorra",
	MENU_RUNS = "Runs de masmorra",
	HISTORY_HINT = "Cada run de masmorra que terminou: tempo, chefes, inimigos, mortes, XP por hora e saque. Passe o mouse numa run para ver tudo.",
	HISTORY_UNDONE = "(não terminou)",
	HISTORY_WHEN = "Quando",
	HISTORY_WHO = "Quem",
	HISTORY_TIME = "Tempo",
	HISTORY_BOSSES = "Chefes",
	HISTORY_KILLS = "Inimigos",
	HISTORY_DEATHS = "Mortes",
	HISTORY_XPH = "XP/h",
	HISTORY_LOOT = "Saque",
	HISTORY_PIN = "Suas runs: %d  ·  melhor %s  ·  última %s",
	HISTORY_PIN_NOBEST = "Suas runs: %d  ·  última %s",
	HISTORY_PIN_WING = "  %s: melhor %s",
	OPT_DUNGEON_TRACKER = "Painel da masmorra",
	OPT_DUNGEON_TRACKER_TIP = "Dentro da masmorra, um painel com a run: tempo, experiência de mobs, valor do saque, inimigos mortos, mortes, e os chefes e raros (um clique abre o chefe no mapa da masmorra). Mova no Modo de Edição.",
})

local Run = ns.DungeonRun

local POSITION = "ForeverUIDungeonTracker"
local DEFAULT_POINT = {"TOPRIGHT", -220, -240}
local PORTRAIT = 40
local PER_ROW = 5
local GAP = T.space.sm
local PAD = T.space.md
local WIDTH = PAD * 2 + PER_ROW * PORTRAIT + (PER_ROW - 1) * GAP
local HEADER_H = 28
local STAT_H = 34
local TICK = 1 -- seconds between redraws of the time
local PORTRAITS = ns.MEDIA .. "Portraits\\"
local LABEL_ROOM = T.space.lg -- the Rares label's line, over their portraits

local panel, title, resetLink, historyLink, closeButton, rule, raresLabel
local stats = {}
local bossButtons, rareButtons = {}, {}
local builtFor -- the dungeon key the portraits were laid out for

local function BossName(boss)
	return GetLocale() == "ptBR" and boss.pt or boss.n
end


--[[ The figures ]]--

local function Stat(key, label, tip)
	local cell = CreateFrame("Frame", nil, panel)
	cell:SetSize((WIDTH - PAD * 2) / 3, STAT_H)
	cell.label = UI.Label(cell, label, "Small")
	cell.label:SetPoint("TOPLEFT")
	cell.value = UI.Label(cell, "", "Number")
	cell.value:SetPoint("TOPLEFT", cell.label, "BOTTOMLEFT", 0, -2)
	cell.value:SetTextColor(T.RGBA("text"))
	cell:EnableMouse(true)
	cell:SetScript("OnEnter", function(self)
		local text = type(tip) == "function" and tip() or tip
		UI.ShowTooltip(self, label, text)
	end)
	cell:SetScript("OnLeave", UI.HideTooltip)
	stats[key] = cell
	return cell
end

local function LootTip()
	local money, items = Run:Loot(Run:Get())
	return L.TRACKER_LOOT_TIP:format(Run:Money(money), Run:Money(items))
end

-- the time's tooltip: what it counts, then this dungeon's best run and how many were kept
local function TimeTip()
	local key, _, name = Run:Here()
	local best, _, count = Run:Summary(key, name)
	local text = L.TRACKER_TIME_TIP
	if count > 0 then text = text .. "\n\n" .. L.TRACKER_RUNS:format(count) end
	if best then text = text .. "\n" .. L.TRACKER_BEST:format(Run:Clock(best.time), best.who or "?", best.level or 0) end
	return text
end


--[[ The portraits ]]--

-- Where a slot is on the dungeon's map: its own place, else its fighter's, else a member's.
local function MapBoss(slot, run)
	if slot.boss and slot.boss.f then return slot.boss end
	local face = Run:SlotFace(run, slot)
	if face and face.f then return face end
	for _, boss in ipairs(slot.members or {}) do
		if boss.f then return boss end
	end
end

local function MemberNames(slot)
	local names = {}
	for _, boss in ipairs(slot.members) do names[#names + 1] = BossName(boss) end
	return table.concat(names, ", ")
end

local function PortraitEnter(self)
	local run = Run:Get()
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	if self.rare then
		local boss = self.boss
		GameTooltip:SetText(BossName(boss), T.RGBA("title"))
		local state = run and run.rares[boss.n]
		local text = state == "dead" and L.TRACKER_DEAD or (state == "seen" and L.TRACKER_RARE_SEEN or L.TRACKER_RARE_UNSEEN)
		GameTooltip:AddLine(text, T.RGBA(state == "dead" and "success" or "textMuted"))
	else
		local slot = self.slot
		GameTooltip:SetText(BossName(slot), T.RGBA("title"))
		if slot.members and #slot.members > 0 then
			local face = slot.one and Run:SlotFace(run, slot)
			if face then GameTooltip:AddLine(BossName(face), T.RGBA("text")) end
			GameTooltip:AddLine((slot.one and L.TRACKER_GROUP_ONE or L.TRACKER_GROUP_ALL):format(MemberNames(slot)),
				T.RGBA("textMuted"), true)
		end
		if Run:SlotDead(run, slot) then
			local at = Run:DeadAt(run, slot)
			GameTooltip:AddLine(at and L.TRACKER_DEAD_AT:format(Run:Clock(at)) or L.TRACKER_DEAD, T.RGBA("success"))
		else
			GameTooltip:AddLine(L.TRACKER_ALIVE, T.RGBA("textMuted"))
		end
		if MapBoss(slot, run) then GameTooltip:AddLine(L.TRACKER_CLICK_MAP, T.RGBA("textMuted")) end
		GameTooltip:AddLine(L.TRACKER_RIGHT_DEAD, T.RGBA("textMuted"))
	end
	GameTooltip:Show()
	self.ring:SetVertexColor(T.RGBA("rimStrong"))
end

local function PortraitLeave(self)
	GameTooltip:Hide()
	self.ring:SetVertexColor(T.RGBA("rimSoft"))
end

-- The dungeon's map, open on the boss (after the fight, when in one: the game's map may not be
-- opened by an addon then).
local function OpenOnBoss(boss)
	local function open()
		if not (WorldMapFrame and WorldMapFrame:IsShown()) and OpenWorldMap then OpenWorldMap() end
		C_Timer.After(0, function() ns.DungeonMap:ShowBoss(boss) end)
	end
	if InCombatLockdown() then F:Print(L.TRACKER_COMBAT) end
	F:RunOutOfCombat("DungeonTrackerMap", open)
end

local function PortraitClick(self, button)
	if self.rare then return end
	local key, run, slot = Run:Here(), Run:Get(), self.slot
	if button == "RightButton" then
		Run:SetDead(key, slot, not Run:SlotDead(run, slot))
		if GameTooltip:IsOwned(self) then PortraitEnter(self) end
	else
		local boss = MapBoss(slot, run)
		if not boss then return end
		T.Play("click")
		OpenOnBoss(boss)
	end
end

local function Portrait(list, index)
	local button = list[index]
	if button then return button end
	button = CreateFrame("Button", nil, panel)
	button:SetSize(PORTRAIT, PORTRAIT)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	Skin.Glyph(button, "dot", PORTRAIT, "BACKGROUND", 0, "control"):SetPoint("CENTER") -- (the dark disc)
	button.picture = button:CreateTexture(nil, "ARTWORK")
	button.picture:SetPoint("TOPLEFT", 1, -1)
	button.picture:SetPoint("BOTTOMRIGHT", -1, 1)
	button.number = T.Text(button, "Number", "ARTWORK")
	button.number:SetPoint("CENTER")
	button.ring = Skin.Glyph(button, "ring", PORTRAIT, "OVERLAY", 0, "rimSoft")
	button.ring:SetPoint("CENTER")
	button.check = Skin.Glyph(button, "check", T.size.icon, "OVERLAY", 2, "success")
	button.check:SetPoint("CENTER", button, "BOTTOMRIGHT", -5, 5)
	button:SetScript("OnEnter", PortraitEnter)
	button:SetScript("OnLeave", PortraitLeave)
	button:SetScript("OnClick", PortraitClick)
	list[index] = button
	return button
end

-- A portrait's picture: the boss's (face), else its number (a "?" for a fighter not seen yet) on the
-- dark disc.
local function Dress(button, face, number)
	if face and face.p then
		button.picture:SetTexture(PORTRAITS .. face.p)
		button.picture:Show()
		button.number:SetText("")
	else
		button.picture:Hide()
		button.number:SetText(number)
	end
end

-- dead: greyed with a check; faint: not found yet (a rare)
local function Paint(button, dead, faint)
	button.picture:SetDesaturated(dead or faint)
	button.picture:SetAlpha(faint and 0.3 or (dead and 0.5 or 1))
	button.number:SetTextColor(T.RGBA((dead or faint) and "textDisabled" or "text"))
	button.check:SetShown(dead)
end

-- The portraits in rows of PER_ROW from y down (a boss's slot, a rare dressed here); returns the y
-- below them.
local function Grid(list, entries, y, rare)
	for index, entry in ipairs(entries) do
		local button = Portrait(list, index)
		button.rare = rare
		if rare then
			button.boss = entry
			Dress(button, entry, index)
		else
			button.slot = entry
		end
		button:ClearAllPoints()
		local column, row = (index - 1) % PER_ROW, math.floor((index - 1) / PER_ROW)
		button:SetPoint("TOPLEFT", panel, "TOPLEFT", PAD + column * (PORTRAIT + GAP), y - row * (PORTRAIT + GAP))
		button:Show()
	end
	for index = #entries + 1, #list do
		list[index]:Hide()
	end
	if #entries == 0 then return y end
	return y - math.ceil(#entries / PER_ROW) * (PORTRAIT + GAP) + GAP
end

-- Laid out again for another dungeon (or a boss shown only once down, down): the portraits and the
-- panel's height.
local function Layout(slots, rares)
	local y = -HEADER_H - 2 * STAT_H - T.space.sm
	rule:SetPoint("TOPLEFT", PAD, y)
	rule:SetPoint("TOPRIGHT", -PAD, y)
	y = y - T.space.sm
	y = Grid(bossButtons, slots, y, false)
	raresLabel:SetShown(#rares > 0)
	if #rares > 0 then
		y = y - T.space.sm
		raresLabel:SetPoint("TOPLEFT", PAD, y)
		y = Grid(rareButtons, rares, y - LABEL_ROOM, true)
	else
		Grid(rareButtons, {}, y, true)
	end
	panel:SetHeight(-y + PAD)
end


--[[ The panel ]]--

local function Redraw()
	local run = Run:Get()
	if not (panel and run) then return end
	local key, data, name = Run:Here()
	local slots, rares = Run:Visible(run, data), Run:Rares(data)
	local layout = tostring(key) .. ":" .. #slots
	if builtFor ~= layout then
		builtFor = layout
		Layout(slots, rares)
	end
	title:SetText(name or run.name or "")
	stats.time.value:SetText(Run:Clock(Run:Elapsed(run)))
	stats.xp.value:SetText(BreakUpLargeNumbers and BreakUpLargeNumbers(Run:MobXP(run)) or Run:MobXP(run))
	local money, items = Run:Loot(run)
	stats.loot.value:SetText(Run:Money(money + items))
	local total = Run:TrashTotal(key)
	stats.kills.value:SetText(total and ("%d/%d  %s"):format(run.kills, total,
		T.Paint("textMuted", ("%d%%"):format(math.min(100, math.floor(run.kills / total * 100 + 0.5))))) or run.kills)
	stats.deaths.value:SetText(run.deaths)
	for index, slot in ipairs(slots) do
		local button = bossButtons[index]
		Dress(button, Run:SlotFace(run, slot), slot.one and "?" or index)
		Paint(button, Run:SlotDead(run, slot), false)
	end
	stats.bosses.value:SetText(("%d/%d"):format(Run:BossCount(run, data)))
	for index, rare in ipairs(rares) do
		local state = run.rares[rare.n]
		Paint(rareButtons[index], state == "dead", state == nil)
	end
end

local function Build()
	if panel then return end
	panel = CreateFrame("Frame", POSITION, UIParent)
	panel:SetSize(WIDTH, 200)
	panel:SetFrameStrata("MEDIUM")
	panel:SetClampedToScreen(true)
	panel:SetMovable(true)
	if not F.ApplyPoint(ns.db.dungeonTrackerPositions, POSITION, panel) then
		panel:SetPoint(DEFAULT_POINT[1], UIParent, DEFAULT_POINT[1], DEFAULT_POINT[2], DEFAULT_POINT[3])
	end
	Skin.Box(panel, "card")
	Skin.Shadow(panel)

	closeButton = UI.IconButton(panel, {icon = "close", size = T.size.controlSmall, tooltip = L.TRACKER_CLOSE,
		onClick = function() Run:SetHidden(true) end})
	closeButton:SetPoint("TOPRIGHT", -T.space.xs, -T.space.xs)
	resetLink = UI.Link(panel, {text = L.TRACKER_RESET, onClick = function()
		local run = Run:Get()
		UI.Confirm({text = L.TRACKER_RESET_ASK:format(run and run.name or "?"), onAccept = function() Run:Reset() end})
	end})
	UI.AttachTooltip(resetLink, {L.TRACKER_RESET, L.TRACKER_RESET_TIP})
	resetLink:SetPoint("RIGHT", closeButton, "LEFT", -T.space.xs, 0)
	historyLink = UI.Link(panel, {text = L.TRACKER_HISTORY, onClick = function() Tracker:OpenHistory(true) end})
	UI.AttachTooltip(historyLink, {L.TRACKER_HISTORY, L.TRACKER_HISTORY_TIP})
	historyLink:SetPoint("RIGHT", resetLink, "LEFT", 0, 0)
	title = UI.Label(panel, nil, "Heading") -- (the HUD panels' header, as the flight banner's: FlightTimer.lua)
	title:SetPoint("TOPLEFT", PAD, -T.space.sm)
	title:SetPoint("RIGHT", historyLink, "LEFT", -T.space.xs, 0)
	title:SetJustifyH("LEFT")
	title:SetWordWrap(false)

	local cells = {
		Stat("time", L.TRACKER_TIME, TimeTip), Stat("xp", L.TRACKER_XP, L.TRACKER_XP_TIP),
		Stat("loot", L.TRACKER_LOOT, LootTip), Stat("kills", L.TRACKER_KILLS, L.TRACKER_KILLS_TIP),
		Stat("deaths", L.TRACKER_DEATHS, L.TRACKER_DEATHS_TIP), Stat("bosses", L.TRACKER_BOSSES),
	}
	for index, cell in ipairs(cells) do
		local column, row = (index - 1) % 3, math.floor((index - 1) / 3)
		cell:SetPoint("TOPLEFT", PAD + column * (WIDTH - PAD * 2) / 3, -HEADER_H - row * STAT_H)
	end
	rule = Skin.Line(panel, "rimSoft")
	raresLabel = UI.Label(panel, L.TRACKER_RARES, "Heading")

	-- the time, once a second while it runs
	local wait = 0
	panel:SetScript("OnUpdate", function(_, elapsed)
		wait = wait - elapsed
		if wait > 0 then return end
		wait = TICK
		local run = Run:Get()
		if run and run.start and not run.finish then stats.time.value:SetText(Run:Clock(Run:Elapsed(run))) end
	end)
	panel:Hide()
	if F.HUD then
		F.HUD:Register(panel, {key = POSITION, label = L.TRACKER_TITLE,
			options = {page = "worldmap", paths = {"dungeonTracker", "dungeonMap"}},
			save = function(self) F.SavePoint(ns.db.dungeonTrackerPositions, POSITION, self) end,
			reset = function()
				ns.db.dungeonTrackerPositions[POSITION] = nil
				panel:ClearAllPoints()
				panel:SetPoint(DEFAULT_POINT[1], UIParent, DEFAULT_POINT[1], DEFAULT_POINT[2], DEFAULT_POINT[3])
			end,
			shown = function() return ns.db.dungeonTracker and Run:Get() ~= nil end})
	end
end

function Tracker:Refresh()
	local run = Run:Get()
	local wanted = ns.db.dungeonTracker and run and not run.hidden
	if not wanted then
		if panel then panel:Hide() end
		return
	end
	Build()
	Redraw()
	panel:Show()
end

--[[ History: a page of the character window ]]--

-- (Blizzard/CharacterPages.lua, our side tab under the window's own): the runs of a dungeon or
-- of all, a row each: when, who, time, bosses, enemies, deaths, XP per hour, loot, the columns
-- that fit the window's width (UI.Columns: 631, or 398 with its right pane collapsed); the
-- row's tooltip has the whole run. "This dungeon": the one asked (/foui map history <name>),
-- the one you are in, else the last run's.

local HISTORY_ROW = 24
local HISTORY_ICON = "char_dungeons" -- Media/Tabs (temp/prompts/icons/72-character-pages.md)
-- left to right: key, width (0: the rest), keep (1: the last dropped), the rest's least width
local HISTORY_COLUMNS = UI.Columns({{"when", 0, 1, 96}, {"who", 110, 5}, {"time", 52, 2}, {"bosses", 48, 3},
	{"kills", 56, 7}, {"deaths", 48, 6}, {"xph", 64, 8}, {"loot", 84, 4}})
local HISTORY_KEYS = {"when", "who", "time", "bosses", "kills", "deaths", "xph", "loot"}
local NUMBERS = {time = true, bosses = true, kills = true, deaths = true, xph = true, loot = true}
local historyPage -- Kit.CharacterPage
local historyAll = false -- every dungeon (else the one asked, you are in or ran last)
local historyKey, historyName -- the dungeon shown when not all

local function Ago(stamp)
	return type(stamp) == "number" and date("%d/%m %H:%M", stamp) or "?"
end

local function Who(entry)
	local color = entry.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[entry.class]
	local name = entry.who or "?"
	return color and color:WrapTextInColorCode(name) or name
end

-- The dungeon shown when not all: the one asked, the one you are in, else the last run's.
local function PickDungeon()
	if historyKey or historyName then return true end
	local key, _, name = Run:Here()
	if key then
		historyKey, historyName = key, name
		return true
	end
	local last = ns.db.dungeonHistory[1]
	if type(last) == "table" then
		historyKey, historyName = last.key, last.name
		return true
	end
	return false
end

local function HistoryTip(row)
	local entry = row.fuiData
	if not entry then return end
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	GameTooltip:SetText(entry.name or "?", T.RGBA("title"))
	local r, g, b = T.RGBA("textMuted")
	local tr, tg, tb = T.RGBA("text")
	GameTooltip:AddLine(Ago(entry.id or entry.at), tr, tg, tb)
	local function Line(label, value) GameTooltip:AddDoubleLine(label, value, r, g, b, tr, tg, tb) end
	Line(L.HISTORY_WHO, Who(entry) .. " " .. (entry.level or "?"))
	Line(L.HISTORY_TIME, Run:Clock(entry.time) .. (entry.done and "" or T.Paint("textMuted", "  " .. L.HISTORY_UNDONE)))
	Line(L.HISTORY_BOSSES, ("%d/%d"):format(entry.bosses or 0, entry.of or 0))
	Line(L.HISTORY_KILLS, entry.kills or 0)
	Line(L.HISTORY_DEATHS, entry.deaths or 0)
	local xph = Run:XPPerHour(entry)
	Line(L.HISTORY_XPH, xph > 0 and (BreakUpLargeNumbers and BreakUpLargeNumbers(xph) or xph) or "-")
	Line(L.HISTORY_LOOT, Run:Money(entry.loot))
	GameTooltip:Show()
end

local function BuildHistoryRow(row)
	for _, key in ipairs(HISTORY_KEYS) do
		local label = UI.Label(row, nil, NUMBERS[key] and "Number" or "Small")
		label:SetJustifyH(NUMBERS[key] and "RIGHT" or "LEFT")
		label:SetWordWrap(false)
		row[key] = label
	end
end

local function UpdateHistoryRow(row, entry)
	HISTORY_COLUMNS:Place(row)
	-- (all: the dungeon first, the column may be narrow; the tooltip has the hour)
	row.when:SetText(historyAll and (T.Paint("title", entry.name or "?") .. "  " .. date("%d/%m", entry.id or entry.at or 0))
		or Ago(entry.id or entry.at))
	row.who:SetText(Who(entry) .. T.Paint("textMuted", " " .. (entry.level or "?")))
	row.time:SetText(entry.done and Run:Clock(entry.time) or T.Paint("textMuted", Run:Clock(entry.time)))
	row.bosses:SetText(("%d/%d"):format(entry.bosses or 0, entry.of or 0))
	row.kills:SetText(entry.kills or 0)
	row.deaths:SetText((entry.deaths or 0) > 0 and T.Paint("danger", entry.deaths) or 0)
	local xph = Run:XPPerHour(entry)
	row.xph:SetText(xph > 0 and (BreakUpLargeNumbers and BreakUpLargeNumbers(xph) or xph) or "-")
	row.loot:SetText(Run:Money(entry.loot))
end

local function RefreshHistory(frame)
	if not historyAll and not PickDungeon() then historyAll = true end
	local runs = historyAll and Run:History() or Run:History(historyKey, historyName)
	frame.list:SetData(runs)
	frame.scope:SetText(historyAll and L.HISTORY_ALL or (historyName or L.HISTORY_THIS))
	local best = not historyAll and Run:Summary(historyKey, historyName)
	frame.best:SetText(best and L.TRACKER_BEST:format(Run:Clock(best.time), best.who or "?", best.level or 0) or "")
end

local function ResizeHistory(frame, width)
	if HISTORY_COLUMNS:Fit(frame.list:RowWidth(width)) then
		HISTORY_COLUMNS:Place(frame.head)
		frame.list:Refresh()
	end
end

local function BuildHistory(frame, content)
	frame.scope = UI.Button(content, {text = L.HISTORY_THIS, width = 180, onClick = function()
		historyAll = not historyAll
		if historyPage then historyPage:Refresh() end
	end})
	frame.scope:SetPoint("TOPLEFT")
	frame.best = UI.Label(content, nil, "Small")
	-- (its right end on the button's middle line: the content's top right, half the button down)
	frame.best:SetPoint("LEFT", frame.scope, "RIGHT", T.space.md, 0)
	frame.best:SetPoint("RIGHT", content, "TOPRIGHT", 0, -frame.scope:GetHeight() / 2)
	frame.best:SetJustifyH("LEFT")
	frame.best:SetWordWrap(false)
	frame.list = UI.List(content, {rowHeight = HISTORY_ROW, empty = L.HISTORY_EMPTY,
		build = function(row)
			BuildHistoryRow(row)
			row:HookScript("OnEnter", HistoryTip)
			row:HookScript("OnLeave", function() GameTooltip:Hide() end)
		end, update = UpdateHistoryRow})
	frame.list:SetPoint("TOPLEFT", frame.scope, "BOTTOMLEFT", 0, -(T.space.sm + HISTORY_ROW))
	frame.list:SetPoint("BOTTOMRIGHT")
	-- the columns' names over the rows (the list's rows sit 4 in and leave the scroll bar's room)
	local head = CreateFrame("Frame", nil, content)
	head:SetHeight(HISTORY_ROW)
	head:SetPoint("BOTTOMLEFT", frame.list, "TOPLEFT", 4, 0)
	head:SetPoint("BOTTOMRIGHT", frame.list, "TOPRIGHT", -(4 + T.size.scrollBar + 6), 0)
	BuildHistoryRow(head)
	for key, text in pairs({when = L.HISTORY_WHEN, who = L.HISTORY_WHO, time = L.HISTORY_TIME, bosses = L.HISTORY_BOSSES,
		kills = L.HISTORY_KILLS, deaths = L.HISTORY_DEATHS, xph = L.HISTORY_XPH, loot = L.HISTORY_LOOT}) do
		head[key]:SetFontObject(T.font.Small)
		head[key]:SetText(text)
		head[key]:SetTextColor(T.RGBA("textMuted"))
	end
	frame.head = head
end

-- The history page: of the dungeon you are in (here = true, or a name: /foui map history
-- <name>), else of the last dungeon asked, else every one.
function Tracker:OpenHistory(which)
	local key, _, name = Run:Here()
	if type(which) == "string" then
		historyKey, historyName, historyAll = nil, which, false
	elseif key then
		historyKey, historyName, historyAll = key, name, false
	end
	if historyPage then
		historyPage:Open()
		historyPage:Refresh()
	end
end

-- The pin of a dungeon's entrance: your runs of it (by any of its names) and the best of each
-- wing (children: its wings' English names, as Scarlet Monastery's).
function Tracker:AddRunLines(tooltip, names, children)
	local best, last, count
	for _, name in ipairs(names) do
		if type(name) == "string" and name ~= "" then
			best, last, count = Run:Summary(nil, name)
			if count > 0 then break end
		end
	end
	if count and count > 0 then
		local r, g, b = T.RGBA("accent")
		if best then
			tooltip:AddLine(L.HISTORY_PIN:format(count, Run:Clock(best.time), Ago(last.id or last.at)), r, g, b)
		else
			tooltip:AddLine(L.HISTORY_PIN_NOBEST:format(count, Ago(last.id or last.at)), r, g, b)
		end
	end
	for _, child in ipairs(children or {}) do
		local wing = ns.Name(child)
		local wingBest = Run:Summary(nil, wing) or Run:Summary(nil, child)
		if wingBest then
			local r, g, b = T.RGBA("accent")
			tooltip:AddLine(L.HISTORY_PIN_WING:format(wing, Run:Clock(wingBest.time)), r, g, b)
		end
	end
end

ns:On("DungeonHistoryChanged", function() if historyPage then historyPage:Refresh() end end)

ns:On("Login", function()
	-- (the History page's first view: its tab, title and order; Hub/Encounters.lua's PvP is the second)
	historyPage = F.SkinKit.CharacterPage({key = "history", order = 30, icon = HISTORY_ICON, title = L.HISTORY_PAGE,
		tabHint = L.HISTORY_TAB_HINT, view = L.HISTORY_DUNGEONS, viewOrder = 1, hint = L.HISTORY_HINT,
		build = BuildHistory, refresh = RefreshHistory, resize = ResizeHistory})
end)

-- /foui map dungeon: back after its cross.
function Tracker:Show()
	if not Run:Get() then
		F:Print(L.TRACKER_NOT_IN)
		return
	end
	if not ns.db.dungeonTracker then ns.db.dungeonTracker = true end
	Run:SetHidden(false)
	self:Refresh()
end

-- (redrawn once a frame: a kill, its experience and its loot come together)
local function Refresh() Tracker:Refresh() end
ns:On("DungeonRunChanged", function() ns:Defer("trackerRedraw", Refresh, 0) end)
ns:On("DungeonRunPlace", Refresh)
