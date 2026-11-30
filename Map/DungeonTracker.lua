--[[
	ForeverMap: the dungeon tracker. Inside a dungeon, a small panel with the run
	(DungeonRun.lua): the time, the experience from mobs, the loot's worth, the enemies killed (of
	the dungeon's, once a full run has been seen), the group's deaths and the bosses and rares,
	each by its portrait (Map\Media\Portraits, from the DungeonJournal; a number where there is
	none): a check over the defeated, the rares not found yet greyed out.

	Tied to the dungeon's map (DungeonMap.lua): the same run, so a boss marked on one is marked on
	the other; a click on a boss opens the map on its floor, the boss in view (after the fight, if
	in one); a right-click marks it defeated, or not, as the map's right-click does.

	The cross hides it until the next run (/foui map dungeon brings it back); Reset starts the run
	over. Moved in the game's Edit Mode (Layout/EditMode.lua). On and off by the option
	"dungeonTracker".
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
	TRACKER_CLICK_MAP = "Click: show it on the dungeon's map",
	TRACKER_RIGHT_DEAD = "Right-click: mark it defeated, or not",
	TRACKER_COMBAT = "The map opens after the fight.",
	TRACKER_NOT_IN = "You are not in a dungeon.",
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
	TRACKER_CLICK_MAP = "Clique: ver no mapa da masmorra",
	TRACKER_RIGHT_DEAD = "Clique direito: marcar como derrotado, ou não",
	TRACKER_COMBAT = "O mapa abre depois da luta.",
	TRACKER_NOT_IN = "Você não está numa masmorra.",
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
local ROUND = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

local panel, title, resetLink, closeButton, rule, raresLabel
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


--[[ The portraits ]]--

local function PortraitEnter(self)
	local boss, run = self.boss, Run:Get()
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	GameTooltip:SetText(BossName(boss), T.RGBA("title"))
	if self.rare then
		local state = run and run.rares[boss.n]
		local text = state == "dead" and L.TRACKER_DEAD or (state == "seen" and L.TRACKER_RARE_SEEN or L.TRACKER_RARE_UNSEEN)
		GameTooltip:AddLine(text, T.RGBA(state == "dead" and "success" or "textMuted"))
	else
		local key = Run:Here()
		if Run:IsDead(key, boss) then
			local at = Run:DeadAt(run, boss)
			GameTooltip:AddLine(at and L.TRACKER_DEAD_AT:format(Run:Clock(at)) or L.TRACKER_DEAD, T.RGBA("success"))
		else
			GameTooltip:AddLine(L.TRACKER_ALIVE, T.RGBA("textMuted"))
		end
		if boss.f then GameTooltip:AddLine(L.TRACKER_CLICK_MAP, T.RGBA("textMuted")) end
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
	local key = Run:Here()
	if button == "RightButton" then
		Run:SetDead(key, self.boss, not Run:IsDead(key, self.boss))
		if GameTooltip:IsOwned(self) then PortraitEnter(self) end
	elseif self.boss.f then
		T.Play("click")
		OpenOnBoss(self.boss)
	end
end

local function Portrait(list, index)
	local button = list[index]
	if button then return button end
	button = CreateFrame("Button", nil, panel)
	button:SetSize(PORTRAIT, PORTRAIT)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	local back = button:CreateTexture(nil, "BACKGROUND")
	back:SetAllPoints()
	back:SetTexture(ROUND)
	back:SetVertexColor(T.RGBA("control"))
	button.picture = button:CreateTexture(nil, "ARTWORK")
	button.picture:SetPoint("TOPLEFT", 1, -1)
	button.picture:SetPoint("BOTTOMRIGHT", -1, 1)
	button.number = T.Text(button, "Number", "ARTWORK")
	button.number:SetPoint("CENTER")
	button.ring = Skin.Glyph(button, "ring", PORTRAIT, "OVERLAY", 0, "rimSoft")
	button.ring:SetPoint("CENTER")
	button.check = Skin.Glyph(button, "check", 16, "OVERLAY", 2, "success")
	button.check:SetPoint("CENTER", button, "BOTTOMRIGHT", -5, 5)
	button:SetScript("OnEnter", PortraitEnter)
	button:SetScript("OnLeave", PortraitLeave)
	button:SetScript("OnClick", PortraitClick)
	list[index] = button
	return button
end

-- A portrait's picture: the boss's, else its number on the dark disc.
local function Dress(button, boss, number)
	button.boss = boss
	if boss.p then
		button.picture:SetTexture(PORTRAITS .. boss.p)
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

-- The portraits in rows of PER_ROW from y down; returns the y below them.
local function Grid(list, entries, y, rare)
	for index, boss in ipairs(entries) do
		local button = Portrait(list, index)
		button.rare = rare
		Dress(button, boss, index)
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

-- Laid out again for another dungeon: the portraits and the panel's height.
local function Layout(key, data)
	builtFor = key
	local y = -HEADER_H - 2 * STAT_H - T.space.sm
	rule:SetPoint("TOPLEFT", PAD, y)
	rule:SetPoint("TOPRIGHT", -PAD, y)
	y = y - T.space.sm
	y = Grid(bossButtons, data and data.bosses or {}, y, false)
	local rares = data and data.rares or {}
	raresLabel:SetShown(#rares > 0)
	if #rares > 0 then
		y = y - T.space.sm
		raresLabel:SetPoint("TOPLEFT", PAD, y)
		y = Grid(rareButtons, rares, y - 16, true)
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
	if builtFor ~= key then Layout(key, data) end
	title:SetText(name or run.name or "")
	stats.time.value:SetText(Run:Clock(Run:Elapsed(run)))
	stats.xp.value:SetText(BreakUpLargeNumbers and BreakUpLargeNumbers(Run:MobXP(run)) or Run:MobXP(run))
	local money, items = Run:Loot(run)
	stats.loot.value:SetText(Run:Money(money + items))
	local total = Run:TrashTotal(key)
	stats.kills.value:SetText(total and ("%d/%d  %s"):format(run.kills, total,
		T.Paint("textMuted", ("%d%%"):format(math.min(100, math.floor(run.kills / total * 100 + 0.5))))) or run.kills)
	stats.deaths.value:SetText(run.deaths)
	local dead = 0
	for index, boss in ipairs(data and data.bosses or {}) do
		local down = Run:IsDead(key, boss)
		if down then dead = dead + 1 end
		Paint(bossButtons[index], down, false)
	end
	stats.bosses.value:SetText(("%d/%d"):format(dead, data and #data.bosses or 0))
	for index, rare in ipairs(data and data.rares or {}) do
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
	title = UI.Label(panel, nil, "Title")
	title:SetPoint("TOPLEFT", PAD, -T.space.sm)
	title:SetPoint("RIGHT", resetLink, "LEFT", -T.space.xs, 0)
	title:SetJustifyH("LEFT")
	title:SetWordWrap(false)

	local cells = {
		Stat("time", L.TRACKER_TIME, L.TRACKER_TIME_TIP), Stat("xp", L.TRACKER_XP, L.TRACKER_XP_TIP),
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

ns:On("DungeonRunChanged", function() Tracker:Refresh() end)
ns:On("DungeonRunPlace", function() Tracker:Refresh() end)
