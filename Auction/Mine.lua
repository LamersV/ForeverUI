--[[
	ForeverUI - Auction: the My auctions page (docs/interfaces/leilao.html)

	Two tabs: your auctions (item, quantity, buyout, current bid, time left or "Sold"; a click
	picks one, "Cancel auction" asks first with the cost the game charges) and your bids (item,
	your bid, buyout, time left, winning or outbid). The server is asked when the page opens and
	on "Refresh" (both clicks); the lists are read once per burst of its answers.
--]]

local _, F = ...
local ns = F.Auction
local L = ns.L
local T = F.Theme
local UI = F.UI

local ipairs, pcall, type = ipairs, pcall, type
local sort, wipe = table.sort, wipe
local ReadableNumber, ReadableText, Readable = F.ReadableNumber, F.ReadableText, F.Readable

F.AddStrings({
	AHX_MINE_AUCTIONS = "Auctions",
	AHX_MINE_BIDS = "Bids",
	AHX_REFRESH = "Refresh",
	AHX_COL_BUYOUT = "Buyout",
	AHX_COL_BID = "Bid",
	AHX_COL_YOUR_BID = "Your bid",
	AHX_COL_STATE = "State",
	AHX_SOLD = "Sold",
	AHX_WINNING = "winning",
	AHX_OUTBID = "outbid",
	AHX_NO_AUCTIONS = "You have no auctions.",
	AHX_NO_BIDS = "You have no bids.",
	AHX_PICK_AUCTION = "Pick an auction to cancel it.",
	AHX_CANT_CANCEL = "This auction cannot be cancelled.",
}, {
	AHX_MINE_AUCTIONS = "Leilões",
	AHX_MINE_BIDS = "Lances",
	AHX_REFRESH = "Atualizar",
	AHX_COL_BUYOUT = "Arremate",
	AHX_COL_BID = "Lance",
	AHX_COL_YOUR_BID = "Seu lance",
	AHX_COL_STATE = "Situação",
	AHX_SOLD = "Vendido",
	AHX_WINNING = "ganhando",
	AHX_OUTBID = "superado",
	AHX_NO_AUCTIONS = "Você não tem leilões.",
	AHX_NO_BIDS = "Você não tem lances.",
	AHX_PICK_AUCTION = "Escolha um leilão para cancelar.",
	AHX_CANT_CANCEL = "Este leilão não pode ser cancelado.",
})

local PAD, GAP, SMALL = T.space.md, T.space.sm, T.space.xs
local FOOT_H = T.size.control
local ROW = ns.ROW

local AUCTION_COLS = UI.Columns({{"name", 0, 1, 160}, {"qty", 56, 2}, {"buyout", 120, 3}, {"bid", 120, 5}, {"time", 96, 4}})
local AUCTION_KEYS = {name = {L.AHX_COL_NAME}, qty = {L.AHX_COL_QTY, true}, buyout = {L.AHX_COL_BUYOUT},
	bid = {L.AHX_COL_BID}, time = {L.AHX_COL_TIME}}
local BID_COLS = UI.Columns({{"name", 0, 1, 160}, {"bid", 120, 2}, {"buyout", 120, 4}, {"time", 96, 3}, {"state", 80, 5}})
local BID_KEYS = {name = {L.AHX_COL_NAME}, bid = {L.AHX_COL_YOUR_BID}, buyout = {L.AHX_COL_BUYOUT},
	time = {L.AHX_COL_TIME}, state = {L.AHX_COL_STATE}}
local RIGHT = {qty = true, buyout = true, bid = true, time = true, state = true}

local page
local M = {kind = "auctions", auctions = {}, bids = {}}
local A = {state = {sort = "time", desc = false}} -- your auctions
local B = {state = {sort = "time", desc = false}} -- your bids

-- an auction's item: name, icon, quality (by its link, else its key)
local function Describe(row, link, itemKey)
	local info = ns.KeyInfo(itemKey)
	row.link = link
	row.key = itemKey
	row.name = (link and link:match("%[(.-)%]")) or (info and info.name)
	row.icon = info and info.icon or (type(itemKey) == "table" and C_Item.GetItemIconByID(itemKey.itemID))
	row.quality = info and info.quality
	return row
end

local function Sorter(state)
	return function(a, b)
		local va, vb = a[state.sort], b[state.sort]
		if state.sort == "time" then va, vb = a.order, b.order end
		if state.sort == "name" then va, vb = a.name or "", b.name or "" end
		va, vb = va or 0, vb or 0
		if va ~= vb then
			if state.desc then return va > vb end
			return va < vb
		end
		return (a.name or "") < (b.name or "")
	end
end

local function FillAuctions()
	local rows = M.auctions
	wipe(rows)
	local ok, list = pcall(C_AuctionHouse.GetOwnedAuctions)
	local sold = Enum.AuctionStatus and Enum.AuctionStatus.Sold
	if ok and type(list) == "table" then
		for _, a in ipairs(list) do
			local id = ReadableNumber(a.auctionID)
			if id then
				local isSold = sold ~= nil and Readable(a.status) == sold
				local row = Describe({id = id, qty = ReadableNumber(a.quantity) or 1, buyout = ReadableNumber(a.buyoutAmount),
					bid = ReadableNumber(a.bidAmount), sold = isSold,
					time = isSold and T.Paint("success", L.AHX_SOLD) or ns.TimeLeft(a.timeLeft, a.timeLeftSeconds),
					order = isSold and -1 or ns.TimeOrder(a.timeLeft, a.timeLeftSeconds)}, ReadableText(a.itemLink), a.itemKey)
				rows[#rows + 1] = row
			end
		end
	end
	sort(rows, Sorter(A.state))
	if A.selected then
		local kept
		for _, row in ipairs(rows) do if row.id == A.selected.id then kept = row end end
		A.selected = kept
	end
	A.list:SetData(rows)
end

local function FillBids()
	local rows = M.bids
	wipe(rows)
	local me = ReadableText(UnitGUID("player"))
	local ok, list = pcall(C_AuctionHouse.GetBids)
	if ok and type(list) == "table" then
		for _, b in ipairs(list) do
			local id = ReadableNumber(b.auctionID)
			if id then
				local bidder = ReadableText(b.bidder)
				local winning = me ~= nil and bidder == me
				rows[#rows + 1] = Describe({id = id, bid = ReadableNumber(b.bidAmount) or ReadableNumber(b.minBid),
					buyout = ReadableNumber(b.buyoutAmount), time = ns.TimeLeft(b.timeLeft), order = ns.TimeOrder(b.timeLeft),
					winning = winning, state = winning and 1 or 0}, ReadableText(b.itemLink), b.itemKey)
			end
		end
	end
	sort(rows, Sorter(B.state))
	B.list:SetData(rows)
end

local function UpdateFoot()
	local r = A.selected
	local foot = M.foot
	foot.cancel:SetShown(M.kind == "auctions")
	if M.kind ~= "auctions" then
		foot.note:SetText("")
		return
	end
	local can = r and not r.sold and (not C_AuctionHouse.CanCancelAuction or C_AuctionHouse.CanCancelAuction(r.id))
	foot.cancel:SetEnabled(can and true or false)
	foot.note:SetText(not r and L.AHX_PICK_AUCTION or (not can and L.AHX_CANT_CANCEL or ""))
end

local function BuildRow(row, keys)
	row.name = ns.ItemCell(row)
	for _, key in ipairs(keys) do
		local label = ns.NumberCell(row, key)
		if key == "time" or key == "state" then label:SetFontObject(T.font.Small) end
	end
	ns.Selection(row)
	row:HookScript("OnEnter", function(self)
		local data = self.fuiData
		if data then ns.ItemTip(self, data.link, data.key) end
	end)
	row:HookScript("OnLeave", UI.HideTooltip)
end

local function UpdateAuctionRow(row, data)
	AUCTION_COLS:Place(row)
	ns.PaintItemCell(row.name, data.icon, data.name, data.quality)
	row.qty:SetText(data.qty)
	row.buyout:SetText(ns.Money(data.buyout))
	row.bid:SetText(ns.Money(data.bid))
	row.time:SetText(data.time)
	row.sel:SetShown(A.selected == data)
end

local function UpdateBidRow(row, data)
	BID_COLS:Place(row)
	ns.PaintItemCell(row.name, data.icon, data.name, data.quality)
	row.bid:SetText(ns.Money(data.bid))
	row.buyout:SetText(ns.Money(data.buyout))
	row.time:SetText(data.time)
	row.state:SetText(data.winning and T.Paint("success", L.AHX_WINNING) or T.Paint("warning", L.AHX_OUTBID))
	row.sel:Hide()
end

local function ClickAuction(_, data)
	if not data then return end
	T.Play("click")
	A.selected = A.selected ~= data and data or nil
	A.list:Refresh()
	UpdateFoot()
end

local function ShowKind(kind)
	M.kind = kind
	A.view:SetShown(kind == "auctions")
	B.view:SetShown(kind == "bids")
	F.Call(A.headers.Fit)
	F.Call(B.headers.Fit)
	UpdateFoot()
end

local function Ask()
	if ns.QueryMine() then ns.Status(L.AHX_SEARCHING) else ns.Status(L.AHX_BUSY, "warning") end
end

local function MakeView(keys, cols, colKeys, state, data, update, onClick, empty)
	local view = CreateFrame("Frame", nil, page)
	view:SetPoint("TOPLEFT", 0, -(T.size.tab + GAP))
	view:SetPoint("BOTTOMRIGHT", 0, FOOT_H + GAP)
	local list = UI.List(view, {rowHeight = ROW, spacing = 0, empty = empty,
		build = function(row) BuildRow(row, keys) end, update = update, onClick = onClick})
	list:SetPoint("TOPLEFT", 0, -(ns.HEAD_H + 2))
	list:SetPoint("BOTTOMRIGHT")
	local headers = ns.Headers(view, list, cols, colKeys, state, function()
		sort(data, Sorter(state))
		list:SetData(data)
	end, RIGHT)
	return view, list, headers
end

local function Build(frame)
	page = frame
	M.tabs = UI.Tabs(page, {tabs = {{"auctions", L.AHX_MINE_AUCTIONS}, {"bids", L.AHX_MINE_BIDS}}, selected = "auctions",
		onSelect = function(key) ShowKind(key) end})
	M.tabs:SetPoint("TOPLEFT")
	local refresh = UI.Link(page, {text = L.AHX_REFRESH, onClick = Ask})
	refresh:SetPoint("TOPRIGHT", 0, -SMALL)

	A.view, A.list, A.headers = MakeView({"qty", "buyout", "bid", "time"}, AUCTION_COLS, AUCTION_KEYS, A.state,
		M.auctions, UpdateAuctionRow, ClickAuction, L.AHX_NO_AUCTIONS)
	B.view, B.list, B.headers = MakeView({"bid", "buyout", "time", "state"}, BID_COLS, BID_KEYS, B.state,
		M.bids, UpdateBidRow, nil, L.AHX_NO_BIDS)

	local foot = CreateFrame("Frame", nil, page)
	foot:SetPoint("BOTTOMLEFT")
	foot:SetPoint("BOTTOMRIGHT")
	foot:SetHeight(FOOT_H)
	foot.cancel = UI.Button(foot, {text = L.AHX_CANCEL, width = 140, onClick = function()
		local r = A.selected
		if r then ns.CancelAuction(r.id, ns.QualityHex(r.quality) .. (r.name or "") .. "|r") end
	end})
	foot.cancel:SetPoint("RIGHT")
	foot.note = UI.Label(foot, nil, "Small")
	foot.note:SetPoint("RIGHT", foot.cancel, "LEFT", -PAD, 0)
	M.foot = foot
	ShowKind("auctions")
end

local function Show()
	A.headers.Paint()
	B.headers.Paint()
	ShowKind(M.kind)
	FillAuctions()
	FillBids()
	Ask()
end

ns.Pages.mine = {build = Build, show = Show}


--[[ The server's answers (while the window is open) ]]--

local function Soon(key, func)
	ns:Defer(key, function()
		if page and page:IsShown() then F.Call(func) end
	end, 0.05)
end

ns:On("OWNED_AUCTIONS_UPDATED", function()
	Soon("owned", function()
		FillAuctions()
		UpdateFoot()
		ns.Status(nil)
	end)
end)
ns:On("BIDS_UPDATED", function() Soon("bids", FillBids) end)
ns:On("Canceled", function()
	A.selected = nil
	if page and page:IsShown() and ns.Ready(true) then ns.QueryMine() end
end)
ns:On("ITEM_KEY_ITEM_INFO_RECEIVED", function()
	Soon("mine-names", function()
		FillAuctions()
		FillBids()
	end)
end)
