--[[
	Gold ledger: where the gold came from and went, by day and by source, for each character.

	Every change of the money (PLAYER_MONEY) is put under what was happening: a vendor, the
	mailbox, the auction house, a trainer or the flight master open; looting; a quest handed in;
	a trade; else "other". Nothing is called on the game's windows: the ledger only listens, so
	it is right whichever window (ours, the game's, another addon's) did the work.

	Saved per character (gold.ledger[character key][YYYY-MM-DD] = {source = {gained, spent}}),
	the last KEEP_DAYS days. Shown as a page of the character window (Blizzard/CharacterPages.lua);
	/foui ledger and Options > Tooltips open it there.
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

-- A page of the character window (Blizzard/CharacterPages.lua, our side tab under the window's
-- own): the range (today, 7 or 30 days) and whose gold (this character or all of them), and a
-- row per source with what came in, went out and the balance, then the totals.

local RANGES = {{1, "LEDGER_TODAY"}, {7, "LEDGER_WEEK"}, {30, "LEDGER_MONTH"}}
local ICON = "char_ledger" -- Media/Tabs (an open account book and a coin: temp/prompts/icons/69-ledger-tab.md)
local COLUMN, NET_COLUMN = 84, 96 -- in, out / balance (the window may be its narrow 398)

local page -- Kit.CharacterPage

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
	return page ~= nil and page:IsOpen()
end

function Ledger:Refresh()
	if page then page:Refresh() end
end

local function Refresh(frame)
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
	frame.list:SetData(rows)
	for _, spec in ipairs(RANGES) do
		if spec[1] == range then frame.range:SetText(L[spec[2]]) end
	end
	frame.who:SetText(everyone and L.LEDGER_ALL or L.LEDGER_ME)
end

local function Build(frame, content)
	frame.range = UI.Button(content, {text = L.LEDGER_TODAY, width = 110, onClick = function()
		for i, spec in ipairs(RANGES) do
			if spec[1] == range then
				range = RANGES[i % #RANGES + 1][1]
				break
			end
		end
		Ledger:Refresh()
	end})
	frame.range:SetPoint("TOPLEFT")
	frame.who = UI.Button(content, {text = L.LEDGER_ME, width = 160, style = "ghost", onClick = function()
		everyone = not everyone
		Ledger:Refresh()
	end})
	frame.who:SetPoint("LEFT", frame.range, "RIGHT", T.space.sm, 0)

	frame.list = UI.List(content, {rowHeight = ROW, empty = L.LEDGER_EMPTY, build = BuildRow, update = UpdateRow})
	frame.list:SetPoint("TOPLEFT", frame.range, "BOTTOMLEFT", 0, -(T.space.sm + ROW))
	frame.list:SetPoint("BOTTOMRIGHT")
	-- the columns' names over the list's rows, which sit 4 in and leave the scroll bar's room
	-- (Widgets/List.lua's UI.ScrollBox)
	local head = CreateFrame("Frame", nil, content)
	head:SetHeight(ROW)
	head:SetPoint("BOTTOMLEFT", frame.list, "TOPLEFT", 4, 0)
	head:SetPoint("BOTTOMRIGHT", frame.list, "TOPRIGHT", -(4 + T.size.scrollBar + 6), 0)
	BuildRow(head)
	for key, text in pairs({["in"] = L.LEDGER_IN, out = L.LEDGER_OUT, net = L.LEDGER_NET}) do
		head[key]:SetFontObject(T.font.Small)
		head[key]:SetText(text)
		head[key]:SetTextColor(T.RGBA("textMuted"))
	end
end

-- /foui ledger and the options' button: the character window on this tab.
function Ledger:Open()
	if page then page:Open() end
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
	page = Kit.CharacterPage({key = "ledger", order = 10, icon = ICON, title = L.LEDGER, hint = L.LEDGER_HINT,
		build = Build, refresh = Refresh})
end
