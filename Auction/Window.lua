--[[
	ForeverUI - Auction: the window (docs/interfaces/leilao.html)

	900 x 560, resizable (UI.Window with our medallion). The title bar: the title, a status line
	(searching, waiting for the server, bought, posted...: the last word of the auction house),
	your money and "Game window" at its right. The pages are bookmarks on the right edge, as the
	other windows' side tabs: Buy (Buy.lua), Sell (Sell.lua), My auctions (Mine.lua). Each page
	file adds itself to ns.Pages ({build(page), show(page), hide(page)}); the window builds them
	the first time it opens.

	Open, the auction events are listened to (ns.Listen); closed, the auctioneer closes too
	(ns.WindowClosed) unless the game's window took over.
--]]

local _, F = ...
local ns = F.Auction
local L = ns.L
local T = F.Theme
local Skin = T.Skin
local UI = F.UI
local Kit = F.SkinKit

local ipairs, pairs = ipairs, pairs
local ceil, max, min = math.ceil, math.max, math.min

local NAME = "ForeverUIAuctionFrame"
local WIDTH, HEIGHT, MIN_W, MIN_H = 900, 560, 760, 460
local PAD, GAP = T.space.md, T.space.sm
local STATUS_W = 300 -- the status line's room in the title bar

-- the pages as bookmarks: key, string, our painted icon
local TABS = {
	{"buy", "AHX_TAB_BUY", "Media\\Tabs\\auction_buy"},
	{"sell", "AHX_TAB_SELL", "Media\\Tabs\\auction_sell"},
	{"mine", "AHX_TAB_MINE", "Media\\Tabs\\auction_auctions"},
}

ns.Pages = ns.Pages or {}
ns.HEAD_H = 20 -- a list's column headers
ns.ROW = 22 -- a result's row

local frame
local pages = {}


--[[ Title bar ]]--

local function UpdateMoney()
	if not frame then return end
	frame.Money:SetText(ns.Money(GetMoney()))
	frame.MoneyBox:SetWidth(ceil(frame.Money:GetUnboundedStringWidth()) + 2 * GAP)
end

local function SetStatus(text, token)
	if not frame then return end
	frame.Status:SetText(text or "")
	frame.Status:SetTextColor(T.RGBA(token or "textMuted"))
end

local function BuildHeader()
	local game = UI.Link(frame.titleBar, {text = L.AHX_GAME_WINDOW, onClick = function() ns.OpenGameWindow() end})
	game:SetPoint("RIGHT", frame.fuiClose, "LEFT", -PAD, 0)
	UI.AttachTooltip(game, {L.AHX_GAME_WINDOW, L.AHX_GAME_WINDOW_TIP}, "ANCHOR_BOTTOM")

	-- your money, in a small box
	local chip = CreateFrame("Frame", nil, frame.titleBar)
	chip:SetHeight(T.size.controlSmall)
	Skin.Panel(chip, {fill = "control", rim = "edge"})
	chip.text = UI.Label(chip, nil, "Number")
	chip.text:SetPoint("RIGHT", -GAP, 0)
	chip:SetPoint("RIGHT", game, "LEFT", -PAD, 0)
	frame.Money = chip.text
	frame.MoneyBox = chip

	local status = UI.Label(frame.titleBar, nil, "Small")
	status:SetPoint("RIGHT", chip, "LEFT", -PAD, 0)
	status:SetWidth(STATUS_W)
	status:SetJustifyH("RIGHT")
	status:SetWordWrap(false)
	frame.Status = status
	frame.fuiTitle:SetPoint("RIGHT", status, "LEFT", -GAP, 0)
	frame.fuiTitle:SetWordWrap(false)
end


--[[ Pieces the pages share ]]--

-- An item in a row: its icon and its name in the quality's colour. cell.icon, cell.text.
function ns.ItemCell(row)
	local cell = CreateFrame("Frame", nil, row)
	cell:SetHeight(ns.ROW)
	cell.icon = cell:CreateTexture(nil, "ARTWORK")
	cell.icon:SetSize(T.size.icon, T.size.icon)
	cell.icon:SetPoint("LEFT")
	cell.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	cell.text = UI.Label(cell, nil, "Body")
	cell.text:SetPoint("LEFT", cell.icon, "RIGHT", GAP - 2, 0)
	cell.text:SetPoint("RIGHT")
	cell.text:SetWordWrap(false)
	return cell
end

function ns.PaintItemCell(cell, icon, name, quality, extra)
	cell.icon:SetTexture(icon or 134400) -- (the question mark while the item is unknown)
	cell.text:SetText(ns.QualityHex(quality) .. (name or "...") .. "|r" .. (extra or ""))
end

-- a number or money column: right aligned, the narrow numbers' font
function ns.NumberCell(row, key)
	local label = UI.Label(row, nil, "Number")
	label:SetJustifyH("RIGHT")
	label:SetWordWrap(false)
	row[key] = label
	return label
end

-- the selected row's cyan fill (shown by the page)
function ns.Selection(row)
	row.sel = Skin.Sliced(row, "fill", "BACKGROUND", -5, "accentSoft")
	row.sel:SetAllPoints()
	row.sel:Hide()
end

-- Sortable headers over a UI.List's rows, as the guild's: cols (UI.Columns), keys:
-- {key = {label, highFirst}}, state {sort, desc}; onSort() after a click. head:Fit() lays the
-- columns out again when the list's width changed; right: the keys whose label sits at the
-- right (numbers).
function ns.Headers(parent, list, cols, keys, state, onSort, right)
	local head = CreateFrame("Frame", nil, parent)
	head:SetPoint("BOTTOMLEFT", list, "TOPLEFT", 4, 2)
	head:SetPoint("BOTTOMRIGHT", list, "TOPRIGHT", -(4 + T.size.scrollBar + 6), 2)
	head:SetHeight(ns.HEAD_H)
	local buttons = {}
	local arrow = Skin.Glyph(head, "chevron", 10, "OVERLAY", nil, "title")
	function head.Paint()
		for key, button in pairs(buttons) do
			button.label:SetTextColor(T.RGBA(key == state.sort and "title" or "textMuted"))
		end
		local button = buttons[state.sort]
		arrow:ClearAllPoints()
		if button and button:IsShown() then
			if right and right[state.sort] then
				arrow:SetPoint("RIGHT", button.label, "LEFT", -2, 0)
			else
				arrow:SetPoint("LEFT", button.label, "RIGHT", 2, 0)
			end
			if state.desc then arrow:SetTexCoord(0, 1, 0, 1) else arrow:SetTexCoord(0, 1, 1, 0) end
			arrow:Show()
		else
			arrow:Hide()
		end
	end
	for key, spec in pairs(keys) do
		local button = CreateFrame("Button", nil, head)
		button:SetHeight(ns.HEAD_H)
		button.label = UI.Label(button, spec[1], "Small")
		if right and right[key] then button.label:SetPoint("RIGHT") else button.label:SetPoint("LEFT") end
		button:SetScript("OnClick", function()
			if state.sort == key then
				state.desc = not state.desc
			else
				state.sort, state.desc = key, spec[2] and true or false
			end
			T.Play("click")
			head.Paint()
			onSort()
		end)
		button:SetScript("OnEnter", function(self) self.label:SetTextColor(T.RGBA("text")) end)
		button:SetScript("OnLeave", function() head.Paint() end)
		head[key] = button
		buttons[key] = button
	end
	function head.Fit()
		if cols:Fit(list:RowWidth()) then
			cols:Place(head)
			list:Refresh()
			head.Paint()
		end
	end
	list:HookScript("OnSizeChanged", function() F.Call(head.Fit) end)
	return head
end

-- a list's own box art hidden (a list inside a card of ours)
function ns.Bare(list)
	if list.fuiFill then list.fuiFill:Hide() end
	if list.fuiRim then list.fuiRim:Hide() end
end


--[[ Pages and side tabs ]]--

local function ShowTab(key)
	if not pages[key] then key = "buy" end
	ns.db.tab = key
	for name, page in pairs(pages) do page:SetShown(name == key) end
	for _, tab in ipairs(frame.Tabs) do Kit.PaintTabBox(tab.box, tab.key == key) end
end
ns.ShowTab = function(key) if frame then ShowTab(key) end end

local function BuildTabs()
	frame.Tabs = {}
	local above
	for _, spec in ipairs(TABS) do
		local tab = CreateFrame("Button", nil, frame)
		tab:SetSize(Kit.SIDE_TAB_WIDTH, Kit.SIDE_TAB_HEIGHT)
		if above then
			tab:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -Kit.SIDE_TAB_GAP)
		else
			tab:SetPoint("TOPLEFT", frame, "TOPRIGHT", 0, Kit.SIDE_TAB_TOP)
		end
		tab.key = spec[1]
		tab.box = Kit.SideTabBox(tab, 0, true)
		tab.box.icon:SetTexture(F.media .. spec[3], nil, nil, "TRILINEAR")
		UI.AttachTooltip(tab, L[spec[2]], "ANCHOR_RIGHT")
		tab:SetScript("OnClick", function(self)
			if ns.db.tab == self.key and pages[self.key]:IsShown() then return end
			T.Play("tab")
			ShowTab(self.key)
		end)
		frame.Tabs[#frame.Tabs + 1] = tab
		above = tab
	end
end


--[[ The window ]]--

function ns.ApplyScale()
	if frame then frame:SetScale(max(0.7, min(tonumber(ns.db.scale) or 1, 1.5))) end
end

local function Build()
	if frame then return end
	frame = UI.Window({name = NAME, store = ns.db.positions, medallion = ns.icon, title = L.AHX_TITLE,
		width = WIDTH, height = HEIGHT, resizable = true, minWidth = MIN_W, minHeight = MIN_H,
		onClose = function()
			ns.Listen(false)
			ns.WindowClosed()
		end})
	BuildHeader()
	BuildTabs()

	for _, spec in ipairs(TABS) do
		local key = spec[1]
		local page = CreateFrame("Frame", nil, frame.content)
		page:SetAllPoints()
		page:Hide()
		pages[key] = page
		local def = ns.Pages[key]
		if def then
			F.Call(def.build, page)
			if def.show then page:SetScript("OnShow", function(self) F.Call(def.show, self) end) end
			if def.hide then page:SetScript("OnHide", function(self) F.Call(def.hide, self) end) end
		end
	end
	ns.ApplyScale()

	frame:HookScript("OnShow", function()
		ns.Listen(true)
		SetStatus(nil)
		UpdateMoney()
		ShowTab(ns.db.tab)
	end)
end

ns:On("Status", SetStatus)
ns:On("PLAYER_MONEY", UpdateMoney)

-- a bag item right-clicked while ours is open: the Sell page takes it
ns:On("BagItem", function()
	if frame and frame:IsShown() and ns.db.tab ~= "sell" then ShowTab("sell") end
end)

function ns:Open()
	if not ns.IsAtAuctioneer() then
		F:Print(L.AHX_NOT_OPEN)
		return
	end
	Build()
	if frame:IsShown() then
		ShowTab(ns.db.tab)
	else
		frame:Show()
	end
end

function ns:Close()
	if frame then frame:Hide() end
end

function ns:Toggle()
	if frame and frame:IsShown() then ns:Close() else ns:Open() end
end

function ns.IsShown()
	return frame ~= nil and frame:IsShown()
end

function ns:ResetWindow()
	if frame then
		frame:ResetPosition()
	elseif ns.db then
		ns.db.positions[NAME] = nil
	end
end
