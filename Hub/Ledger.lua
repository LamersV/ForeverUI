--[[
	Gold ledger: where the gold came from and went, by day and by source, for each character.

	Every change of the money (PLAYER_MONEY) is put under what was happening: a vendor, the
	mailbox, the auction house, a trainer or the flight master open; looting; a quest handed in;
	a trade; else "other". Nothing is called on the game's windows: the ledger only listens, so
	it is right whichever window (ours, the game's, another addon's) did the work.

	Saved per character (gold.ledger[character key][YYYY-MM-DD] = {source = {gained, spent}}),
	the last KEEP_DAYS days. Shown as a tab of the character window (below); /foui ledger and
	Options > Tooltips open it there.
--]]

local _, F = ...
local ns = F.Hub
local L = F.L -- (F.AddStrings writes there; the Hub's own table is ns.L)
local T = F.Theme
local UI = F.UI
local Kit = F.SkinKit

local Ledger = ns:NewModule("Ledger")

F.AddStrings({
	LEDGER = "Gold ledger",
	LEDGER_OPEN = "Open the gold ledger",
	LEDGER_HINT = "Where your gold came from and where it went, by source.",
	CMD_LEDGER = "the gold ledger: where your gold came from and went",
	LEDGER_TODAY = "Today",
	LEDGER_WEEK = "7 days",
	LEDGER_MONTH = "30 days",
	LEDGER_ME = "This character",
	LEDGER_ALL = "All characters",
	LEDGER_EMPTY = "No gold moved in this period.",
	LEDGER_IN = "In",
	LEDGER_OUT = "Out",
	LEDGER_NET = "Net",
	LEDGER_TOTAL = "Total",
	LEDGER_SRC_vendor = "Vendors",
	LEDGER_SRC_repair = "Repairs",
	LEDGER_SRC_mail = "Mail",
	LEDGER_SRC_auction = "Auction house",
	LEDGER_SRC_loot = "Loot",
	LEDGER_SRC_quest = "Quests",
	LEDGER_SRC_trainer = "Trainers",
	LEDGER_SRC_flight = "Flights",
	LEDGER_SRC_trade = "Trades",
	LEDGER_SRC_guild = "Guild bank",
	LEDGER_SRC_other = "Other",
}, {
	LEDGER = "Livro-caixa",
	LEDGER_OPEN = "Abrir o livro-caixa",
	LEDGER_HINT = "De onde veio e para onde foi o seu ouro, por origem.",
	CMD_LEDGER = "o livro-caixa: de onde veio e para onde foi o seu ouro",
	LEDGER_TODAY = "Hoje",
	LEDGER_WEEK = "7 dias",
	LEDGER_MONTH = "30 dias",
	LEDGER_ME = "Este personagem",
	LEDGER_ALL = "Todos os personagens",
	LEDGER_EMPTY = "Nenhum ouro mudou de mãos neste período.",
	LEDGER_IN = "Entrou",
	LEDGER_OUT = "Saiu",
	LEDGER_NET = "Saldo",
	LEDGER_TOTAL = "Total",
	LEDGER_SRC_vendor = "Vendedores",
	LEDGER_SRC_repair = "Consertos",
	LEDGER_SRC_mail = "Correio",
	LEDGER_SRC_auction = "Casa de leilões",
	LEDGER_SRC_loot = "Saque",
	LEDGER_SRC_quest = "Missões",
	LEDGER_SRC_trainer = "Treinadores",
	LEDGER_SRC_flight = "Voos",
	LEDGER_SRC_trade = "Trocas",
	LEDGER_SRC_guild = "Banco da guilda",
	LEDGER_SRC_other = "Outros",
})

local KEEP_DAYS = 60
local RECENT = 1.5 -- seconds a loot or quest event still explains a change of the money
local DAY = 86400
local SOURCES = {"vendor", "repair", "mail", "auction", "loot", "quest", "trainer", "flight", "trade", "guild", "other"}
local ROW = 26

local settings, mine -- ns.db.gold, this character's days
local lastMoney
local open = {} -- window kind -> true while it is open
local recent = {} -- source -> GetTime() of its last event (loot, quest, repair)
local range, everyone = 1, false -- days shown, all characters


--[[ Recording ]]--

local OPENS = {
	MERCHANT_SHOW = "vendor", MERCHANT_CLOSED = "vendor", MAIL_SHOW = "mail", MAIL_CLOSED = "mail",
	AUCTION_HOUSE_SHOW = "auction", AUCTION_HOUSE_CLOSED = "auction", TRAINER_SHOW = "trainer",
	TRAINER_CLOSED = "trainer", TAXIMAP_OPENED = "flight", TAXIMAP_CLOSED = "flight", TRADE_SHOW = "trade",
	TRADE_CLOSED = "trade", GUILDBANKFRAME_OPENED = "guild", GUILDBANKFRAME_CLOSED = "guild",
}
local CLOSING = {MERCHANT_CLOSED = true, MAIL_CLOSED = true, AUCTION_HOUSE_CLOSED = true, TRAINER_CLOSED = true,
	TAXIMAP_CLOSED = true, TRADE_CLOSED = true, GUILDBANKFRAME_CLOSED = true}

local function Recent(source)
	return recent[source] and GetTime() - recent[source] <= RECENT
end

-- What explains a change of the money right now.
local function Source(delta)
	if Recent("repair") and delta < 0 then return "repair" end
	if Recent("quest") then return "quest" end
	if delta > 0 and Recent("loot") then return "loot" end
	for _, source in ipairs({"auction", "mail", "trade", "guild", "trainer", "flight", "vendor"}) do
		if open[source] then return source end
	end
	if Recent("loot") then return "loot" end
	return "other"
end

local function DayKey(stamp)
	return date("%Y-%m-%d", stamp)
end

local function Prune(days)
	local oldest = DayKey(time() - KEEP_DAYS * DAY)
	for day in pairs(days) do
		if day < oldest then days[day] = nil end
	end
end

local function OnMoney()
	local money = GetMoney()
	local delta = money - (lastMoney or money)
	lastMoney = money
	if delta == 0 or not mine then return end
	local today = DayKey(time())
	local day = mine[today]
	if not day then
		day = {}
		mine[today] = day
		Prune(mine)
	end
	local source = Source(delta)
	local entry = day[source] or {0, 0}
	day[source] = entry
	if delta > 0 then entry[1] = entry[1] + delta else entry[2] = entry[2] - delta end
	Ledger:Refresh()
end

local function OnWindow(event)
	open[OPENS[event]] = not CLOSING[event] or nil
end


--[[ The page: a tab of the character window ]]--

-- A side tab of ours under the character window's own (Kit.SideTabBox, our painted icon, the
-- same pitch: 2 under the last one shown) opens a page of ours over the window's panes: the
-- title, the range (today, 7 or 30 days) and whose gold (this character or all of them), and a
-- row per source with what came in, went out and the balance, then the totals. A click on one of
-- the window's own tabs, a key that opens one of its pages (ShowSubFrame) or closing the window
-- closes the page. Opening it shows the window's character page under it (ShowPage). While it
-- shows, the game's tabs are painted unselected and the medallion is
-- ours (Blizzard/Character.lua, Kit.CharacterCover).
--
-- Taint: the tab and the page are frames of ours (children of the window, so they go with it);
-- on the window, hooksecurefunc only (OnModeTabClicked, ShowSubFrame, UpdateTabLayout) and
-- HookScript (OnShow, OnHide). The window is opened as the bags' currency button opens it
-- (ToggleCharacter): never in a fight's protected moment, it is not a protected window.

local RANGES = {{1, "LEDGER_TODAY"}, {7, "LEDGER_WEEK"}, {30, "LEDGER_MONTH"}}
local ICON = "char_ledger" -- Media/Tabs (an open account book and a coin: temp/prompts/icons/69-ledger-tab.md)
local EDGE = T.space.xs -- the tab's box from its left (as Blizzard/Character.lua's: our body past the window's edge)
local TITLE_H = 25 -- the window's title bar (Blizzard/Character.lua)
local PAD = T.space.md
local COLUMN, NET_COLUMN = 84, 96 -- in, out / balance (the window may be its narrow 398)
local PAGE_LEVEL = 600 -- (HIGH strata: see BuildPage)

local character, tab, page
local medalWas -- the medallion's strata and level before the page lifted it

-- Money: to the silver from a gold up (the columns stay narrow), sign aside.
local function Money(value)
	value = math.abs(value)
	if value >= 10000 then value = value - value % 100 end
	return GetMoneyString(value, true)
end

local function Net(value)
	if value == 0 then return Money(0) end
	return T.Paint(value > 0 and "success" or "danger", (value > 0 and "+" or "-")) .. Money(value)
end

-- {source = {gained, spent}} over the range, for this character or all of them
local function Sum()
	local totals = {}
	local first = DayKey(time() - (range - 1) * DAY)
	local function Add(days)
		for day, sources in pairs(days) do
			if day >= first and type(sources) == "table" then
				for source, entry in pairs(sources) do
					local total = totals[source] or {0, 0}
					totals[source] = total
					total[1], total[2] = total[1] + (entry[1] or 0), total[2] + (entry[2] or 0)
				end
			end
		end
	end
	if everyone then
		for _, days in pairs(settings.ledger) do
			if type(days) == "table" then Add(days) end
		end
	elseif mine then
		Add(mine)
	end
	return totals
end

local function Column(row, width)
	local label = UI.Label(row, nil, "Number")
	label:SetWidth(width)
	label:SetJustifyH("RIGHT")
	label:SetWordWrap(false)
	return label
end

local function BuildRow(row)
	row.net = Column(row, NET_COLUMN)
	row.net:SetPoint("RIGHT", -T.space.sm, 0)
	row.out = Column(row, COLUMN)
	row.out:SetPoint("RIGHT", row.net, "LEFT", -T.space.sm, 0)
	row["in"] = Column(row, COLUMN)
	row["in"]:SetPoint("RIGHT", row.out, "LEFT", -T.space.sm, 0)
	row.name = UI.Label(row, nil, "Body")
	row.name:SetPoint("LEFT", T.space.sm, 0)
	row.name:SetPoint("RIGHT", row["in"], "LEFT", -T.space.sm, 0)
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
end

local function UpdateRow(row, data)
	row.name:SetText(data.name)
	row.name:SetTextColor(T.RGBA(data.total and "title" or "text"))
	row["in"]:SetText(data.gained > 0 and Money(data.gained) or "")
	row.out:SetText(data.spent > 0 and Money(data.spent) or "")
	row.net:SetText(Net(data.gained - data.spent))
end

function Ledger:IsOpen()
	return page ~= nil and page:IsShown()
end

function Ledger:Refresh()
	if not self:IsOpen() then return end
	local totals = Sum()
	local rows, gained, spent = {}, 0, 0
	for _, source in ipairs(SOURCES) do
		local entry = totals[source]
		if entry and (entry[1] > 0 or entry[2] > 0) then
			rows[#rows + 1] = {name = L["LEDGER_SRC_" .. source], gained = entry[1], spent = entry[2]}
			gained, spent = gained + entry[1], spent + entry[2]
		end
	end
	if #rows > 0 then rows[#rows + 1] = {name = L.LEDGER_TOTAL, gained = gained, spent = spent, total = true} end
	page.list:SetData(rows)
	for _, spec in ipairs(RANGES) do
		if spec[1] == range then page.range:SetText(L[spec[2]]) end
	end
	page.who:SetText(everyone and L.LEDGER_ALL or L.LEDGER_ME)
end

local function Repaint()
	if tab then Kit.PaintTabBox(tab.box, Ledger:IsOpen()) end
	local cover = Kit.CharacterCover
	if cover and cover.Repaint then F.Call(cover.Repaint) end
end

-- The medallion (Blizzard/Character.lua's frame, ours) over the page's top left corner while it
-- shows, back where it was after.
local function LiftMedallion(up)
	local cover = Kit.CharacterCover
	local holder = cover and cover.medallion
	if not F.IsFrame(holder) then return end
	if up and not medalWas then
		medalWas = {holder:GetFrameStrata(), holder:GetFrameLevel()}
		holder:SetFrameStrata("HIGH")
		holder:SetFrameLevel(PAGE_LEVEL + 50)
	elseif not up and medalWas then
		holder:SetFrameStrata(medalWas[1])
		holder:SetFrameLevel(medalWas[2])
		medalWas = nil
	end
end

local function ClosePage()
	if not Ledger:IsOpen() then return end
	page:Hide()
	LiftMedallion(false)
	Repaint()
end

local function BuildPage()
	page = CreateFrame("Frame", nil, character)
	page:SetPoint("TOPLEFT", character, "TOPLEFT", 0, -TITLE_H)
	page:SetPoint("BOTTOMRIGHT")
	-- over everything in the panes, whose levels the game's XML sets outright: the 3D model (50),
	-- the item slots (100), the collapse button (510), and the level line (PaperDollLevelInfo)
	-- and the detail panes (CharacterFrameSidePaneTemplate) in the HIGH strata (520). The
	-- medallion is lifted over the page while it shows (ShowPage).
	page:SetFrameStrata("HIGH")
	page:SetFrameLevel(PAGE_LEVEL)
	page:EnableMouse(true)
	page:Hide()
	local back = page:CreateTexture(nil, "BACKGROUND")
	back:SetAllPoints()
	local r, g, b = T.RGBA("window")
	back:SetColorTexture(r, g, b, 1) -- (opaque: the window's token is a touch see-through)

	-- (right of the medallion, which hangs over the page's top left corner)
	local title = UI.Label(page, L.LEDGER, "Heading")
	title:SetPoint("TOPLEFT", Kit.MEDALLION + T.space.sm, -PAD)
	local hint = UI.Label(page, L.LEDGER_HINT, "Small")
	hint:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -T.space.xs)
	hint:SetPoint("RIGHT", -PAD, 0)
	hint:SetJustifyH("LEFT")

	page.range = UI.Button(page, {text = L.LEDGER_TODAY, width = 110, onClick = function()
		for i, spec in ipairs(RANGES) do
			if spec[1] == range then
				range = RANGES[i % #RANGES + 1][1]
				break
			end
		end
		Ledger:Refresh()
	end})
	page.range:SetPoint("TOP", hint, "BOTTOM", 0, -T.space.lg)
	page.range:SetPoint("LEFT", PAD, 0)
	page.who = UI.Button(page, {text = L.LEDGER_ME, width = 160, style = "ghost", onClick = function()
		everyone = not everyone
		Ledger:Refresh()
	end})
	page.who:SetPoint("LEFT", page.range, "RIGHT", T.space.sm, 0)

	page.list = UI.List(page, {rowHeight = ROW, empty = L.LEDGER_EMPTY, build = BuildRow, update = UpdateRow})
	page.list:SetPoint("TOPLEFT", page.range, "BOTTOMLEFT", 0, -(T.space.sm + ROW))
	page.list:SetPoint("BOTTOMRIGHT", -PAD, PAD)
	-- the columns' names over the list's rows, which sit 4 in and leave the scroll bar's room
	-- (Widgets/List.lua's UI.ScrollBox)
	local head = CreateFrame("Frame", nil, page)
	head:SetHeight(ROW)
	head:SetPoint("BOTTOMLEFT", page.list, "TOPLEFT", 4, 0)
	head:SetPoint("BOTTOMRIGHT", page.list, "TOPRIGHT", -(4 + T.size.scrollBar + 6), 0)
	BuildRow(head)
	for key, text in pairs({["in"] = L.LEDGER_IN, out = L.LEDGER_OUT, net = L.LEDGER_NET}) do
		head[key]:SetFontObject(T.font.Small)
		head[key]:SetText(text)
		head[key]:SetTextColor(T.RGBA("textMuted"))
	end
end

-- The last of the window's side tabs shown (UpdateTabLayout chains them 2 apart).
local function LastTab()
	local last
	for _, gameTab in ipairs(character.ModeTabs.Tabs or {}) do
		if gameTab:IsShown() then last = gameTab end
	end
	return last
end

local function PlaceTab()
	local last = LastTab()
	tab:ClearAllPoints()
	if last then
		tab:SetWidth(last:GetWidth())
		tab:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -2)
	else
		tab:SetPoint("TOPLEFT", character.ModeTabs, "TOPLEFT")
	end
end

local function BuildTab()
	tab = CreateFrame("Button", nil, character)
	local last = LastTab() -- (as wide as the game's: the same box)
	tab:SetSize(last and last:GetWidth() or Kit.SIDE_TAB_WIDTH + EDGE, Kit.SIDE_TAB_HEIGHT)
	tab:SetFrameLevel(character.ModeTabs:GetFrameLevel() + 1)
	tab.box = Kit.SideTabBox(tab, EDGE, true)
	Kit.SetTabIcon(tab.box, ICON)
	tab:SetScript("OnClick", function()
		if Ledger:IsOpen() then return end
		T.Play("tab")
		Ledger:ShowPage()
	end)
	tab:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		GameTooltip:SetText(L.LEDGER)
		GameTooltip:Show()
	end)
	tab:SetScript("OnLeave", function() GameTooltip:Hide() end)
	PlaceTab()
end

-- Built once the character window is there (Camelot's, with its side tabs): else no tab.
local function Attach()
	if tab then return true end
	character = _G.CharacterFrame
	if not (F.IsFrame(character) and F.IsFrame(character.ModeTabs) and type(character.ModeTabs.Tabs) == "table") then
		return false
	end
	BuildTab()
	BuildPage()
	local cover = Kit.CharacterCover
	if cover then
		cover.open = function() return Ledger:IsOpen() end
		cover.icon = "Media/Tabs/" .. ICON
	end
	for _, method in ipairs({"OnModeTabClicked", "ShowSubFrame"}) do
		if type(character[method]) == "function" then hooksecurefunc(character, method, ClosePage) end
	end
	if type(character.UpdateTabLayout) == "function" then
		hooksecurefunc(character, "UpdateTabLayout", function() F.Call(PlaceTab) end)
	end
	character:HookScript("OnShow", function() F.Call(PlaceTab) end)
	character:HookScript("OnHide", ClosePage)
	return true
end

function Ledger:ShowPage()
	if not Attach() then return end
	-- under the page, the window's own character page: the others' lists and detail panes are
	-- in the HIGH strata at levels of their own (statistics, reputation) and showed through; the
	-- character page's highest is the level line (520), under the page. (ToggleCharacter, as the
	-- bags' currency button: its ShowSubFrame closes nothing yet, the page is not open.)
	local paperDoll = _G.PaperDollFrame
	if F.IsFrame(paperDoll) and not paperDoll:IsShown() and ToggleCharacter then
		pcall(ToggleCharacter, "PaperDollFrame", true)
	end
	LiftMedallion(true)
	page:Show()
	Repaint()
	self:Refresh()
end

-- /foui ledger and the options' button: the character window on this tab.
function Ledger:Open()
	if not Attach() then return end
	if not character:IsShown() and ToggleCharacter then pcall(ToggleCharacter, "PaperDollFrame") end
	if character:IsShown() then self:ShowPage() end
end


--[[ Module ]]--

function Ledger:OnInitialize()
	settings = ns.db.gold
end

function Ledger:OnLogin()
	mine = F:CharData(settings.ledger)
	if mine then Prune(mine) end
	lastMoney = GetMoney()
	ns:RegisterEvent("PLAYER_MONEY", OnMoney)
	for event in pairs(OPENS) do ns:RegisterEvent(event, OnWindow) end
	local function Mark(source) return function() recent[source] = GetTime() end end
	ns:RegisterEvent("LOOT_OPENED", Mark("loot"))
	ns:RegisterEvent("LOOT_CLOSED", Mark("loot"))
	ns:RegisterEvent("CHAT_MSG_MONEY", Mark("loot"))
	ns:RegisterEvent("QUEST_TURNED_IN", Mark("quest"))
	ns:RegisterEvent("QUEST_COMPLETE", Mark("quest"))
	-- (a repair: the button's RepairAllItems, followed, comes before the money changes)
	if RepairAllItems then hooksecurefunc("RepairAllItems", Mark("repair")) end
	ns:RegisterEvent("UPDATE_INVENTORY_DURABILITY", function() if open.vendor then recent.repair = GetTime() end end)
	ns:RegisterCommand("ledger", function() Ledger:Open() end, L.CMD_LEDGER)
	F.Call(Attach) -- (the tab under the character window's own)
end
