--[[
	ForeverUI - Vendor: the window (docs/interfaces/vendedor.html)

	640 x 560, resizable (UI.Window with our medallion). The title bar says the merchant's name and
	how many items it sells, "Game window" at its right. The pages are bookmarks on the right edge,
	as the other windows' side tabs: Buy (Buy.lua) and Buyback (Buyback.lua). It always opens on
	Buy. The foot, under both pages: the player's money, Sell junk (the count; Hub/Bags/Merchant.lua
	sells), Repair (the cost) and Guild (when the guild may pay), these two only at a merchant that
	repairs.

	Built the first time it opens. While it is open (and only then) it listens to the merchant's
	events; nothing here writes on a game frame.
--]]

local _, F = ...
local ns = F.Vendor
local L = ns.L
local T = F.Theme
local UI = F.UI
local Kit = F.SkinKit
local Stock = ns.Stock

local ipairs, pairs = ipairs, pairs
local max, min = math.max, math.min

local NAME = "ForeverUIVendorFrame"
local WIDTH, HEIGHT, MIN_W, MIN_H = 640, 560, 540, 440
local PAD, GAP = T.space.md, T.space.sm
local FOOT_H = T.size.control

-- the pages as bookmarks: key, string, our painted icon (the vendor skin's)
local TABS = {
	{"buy", "VND_TAB_BUY", "Media\\Tabs\\merchant_buy"},
	{"buyback", "VND_TAB_BUYBACK", "Media\\Tabs\\merchant_buyback"},
}

local frame
local pages = {}
local builders = {}
local foot = {}
ns.pages = pages

-- Buy.lua and Buyback.lua give their page's builder: build(page) once, when the window is made.
function ns.Page(key, build)
	builders[key] = build
end


--[[ Title ]]--

local function UpdateTitle()
	local text = Stock.name or L.VND_TITLE
	local count = #Stock.list
	if count > 0 then text = text .. "  " .. T.Paint("textMuted", L.VND_COUNT:format(count)) end
	frame:SetTitle(text)
end

local function BuildHeader()
	local game = UI.Link(frame.titleBar, {text = L.VND_GAME_WINDOW, onClick = function() ns.OpenGameWindow() end})
	game:SetPoint("RIGHT", frame.fuiClose, "LEFT", -PAD, 0)
	UI.AttachTooltip(game, {L.VND_GAME_WINDOW, L.VND_GAME_WINDOW_TIP}, "ANCHOR_BOTTOM")
	frame.fuiTitle:SetPoint("RIGHT", game, "LEFT", -PAD, 0)
	frame.fuiTitle:SetWordWrap(false)
end


--[[ Pages and side tabs ]]--

function ns.ShowTab(key)
	if not frame then return end
	if not pages[key] then key = "buy" end
	ns.tab = key
	for name, page in pairs(pages) do
		if name ~= key then page:Hide() end
	end
	pages[key]:Show()
	for _, tab in ipairs(frame.Tabs) do Kit.PaintTabBox(tab.box, tab.key == key) end
end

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
			if ns.tab == self.key and pages[self.key]:IsShown() then return end
			T.Play("tab")
			ns.ShowTab(self.key)
		end)
		frame.Tabs[#frame.Tabs + 1] = tab
		above = tab
	end
end


--[[ The foot: money, junk, repair ]]--

-- the repair buttons hidden or shown: each button right of the one left of it closes up
local function AnchorFoot()
	foot.repair:ClearAllPoints()
	if foot.guild:IsShown() then
		foot.repair:SetPoint("RIGHT", foot.guild, "LEFT", -GAP, 0)
	else
		foot.repair:SetPoint("RIGHT")
	end
	foot.junk:ClearAllPoints()
	if foot.repair:IsShown() then
		foot.junk:SetPoint("RIGHT", foot.repair, "LEFT", -GAP, 0)
	else
		foot.junk:SetPoint("RIGHT")
	end
end

local function PaintFoot()
	if not frame then return end
	foot.money:SetText(L.VND_MONEY:format(ns.Coins(ns.Money())))
	local count = ns.Junk()
	foot.junk:SetText(count > 0 and L.VND_JUNK_N:format(count) or L.VND_JUNK)
	foot.junk:SetEnabled(count > 0)
	local cost, guild = ns.RepairCost()
	local repairs = CanMerchantRepair and CanMerchantRepair() and true or false
	foot.repair:SetShown(repairs)
	foot.guild:SetShown(repairs and guild)
	local coins = ns.Coins(cost)
	foot.repair:SetText(coins ~= "" and (L.VND_REPAIR .. "  " .. coins) or L.VND_REPAIR)
	foot.repair:SetEnabled(cost > 0 and cost <= ns.Money())
	AnchorFoot()
end
ns.PaintFoot = PaintFoot

local function JunkTip(self)
	local count, value = ns.Junk()
	UI.ShowTooltip(self, L.VND_JUNK, count > 0 and L.VND_JUNK_TIP:format(ns.Coins(value)) or L.VND_JUNK_NONE, "ANCHOR_TOP")
end

local function RepairTip(self)
	local cost = ns.RepairCost()
	UI.ShowTooltip(self, L.VND_REPAIR, cost > 0 and L.VND_REPAIR_TIP or L.VND_REPAIR_NONE, "ANCHOR_TOP")
end

local function BuildFoot(content)
	local bar = CreateFrame("Frame", nil, content)
	bar:SetPoint("BOTTOMLEFT")
	bar:SetPoint("BOTTOMRIGHT")
	bar:SetHeight(FOOT_H)
	foot.bar = bar
	foot.guild = UI.Button(bar, {text = L.VND_REPAIR_GUILD, tooltip = {L.VND_REPAIR_GUILD, L.VND_REPAIR_GUILD_TIP},
		onClick = function() ns.Repair(true) end})
	foot.guild:SetPoint("RIGHT")
	foot.repair = UI.Button(bar, {text = L.VND_REPAIR, onClick = function() ns.Repair(false) end})
	foot.repair:SetPoint("RIGHT", foot.guild, "LEFT", -GAP, 0)
	foot.repair:SetMotionScriptsWhileDisabled(true)
	foot.repair:HookScript("OnEnter", RepairTip)
	foot.repair:HookScript("OnLeave", UI.HideTooltip)
	foot.junk = UI.Button(bar, {text = L.VND_JUNK, onClick = function() ns.SellJunk() end})
	foot.junk:SetPoint("RIGHT", foot.repair, "LEFT", -GAP, 0)
	foot.junk:SetMotionScriptsWhileDisabled(true)
	foot.junk:HookScript("OnEnter", JunkTip)
	foot.junk:HookScript("OnLeave", UI.HideTooltip)
	foot.money = UI.Label(bar, nil, "Body")
	foot.money:SetPoint("LEFT")
	foot.money:SetPoint("RIGHT", foot.junk, "LEFT", -GAP, 0)
	foot.money:SetJustifyH("LEFT")
	foot.money:SetWordWrap(false)
end


--[[ Events, only while open ]]--

local function OnChange()
	ns.ReadSoon()
end

local function OnMoney()
	ns:Fire("Money")
end

local function Listen(on)
	if frame.listening == on then return end
	frame.listening = on
	local fn = on and ns.RegisterEvent or ns.UnregisterEvent
	fn(ns, "MERCHANT_UPDATE", OnChange)
	fn(ns, "MERCHANT_FILTER_ITEM_UPDATE", OnChange)
	fn(ns, "BAG_UPDATE_DELAYED", OnChange)
	-- (an item not loaded yet: Core.lua listens for it alone; a currency's amount only repaints
	-- the prices and the most that can be bought)
	fn(ns, "CURRENCY_DISPLAY_UPDATE", OnMoney)
	fn(ns, "PLAYER_MONEY", OnMoney)
	fn(ns, "UPDATE_INVENTORY_DURABILITY", OnMoney)
end

ns:On("Stock", function()
	ns.KeepConcealed()
	if not (frame and frame:IsShown()) then return end
	F.Call(UpdateTitle)
	F.Call(PaintFoot)
end)

ns:On("Money", function()
	if frame and frame:IsShown() then F.Call(PaintFoot) end
end)


--[[ The window ]]--

function ns.ApplyScale()
	if frame then frame:SetScale(max(0.7, min(tonumber(ns.db.scale) or 1, 1.5))) end
end

local function Build()
	if frame then return end
	frame = UI.Window({name = NAME, store = ns.db.positions, medallion = ns.icon, title = L.VND_TITLE,
		width = WIDTH, height = HEIGHT, resizable = true, minWidth = MIN_W, minHeight = MIN_H,
		point = {"LEFT", 60, 40},
		onClose = function()
			Listen(false)
			ns.Closed()
		end})
	BuildHeader()
	BuildTabs()
	BuildFoot(frame.content)
	for _, spec in ipairs(TABS) do
		local page = CreateFrame("Frame", nil, frame.content)
		page:SetPoint("TOPLEFT")
		page:SetPoint("BOTTOMRIGHT", foot.bar, "TOPRIGHT", 0, GAP)
		page:Hide()
		pages[spec[1]] = page
	end
	for _, spec in ipairs(TABS) do
		if builders[spec[1]] then builders[spec[1]](pages[spec[1]]) end
	end
	ns.ApplyScale()

	frame:HookScript("OnShow", function()
		Listen(true)
		F.Call(Stock.Read, Stock)
	end)
end

function ns:Open(tab)
	if not ns.AtMerchant() then
		F:Print(L.VND_NOT_AT_MERCHANT)
		return
	end
	Build()
	ns:Fire("Opening")
	if frame:IsShown() then
		F.Call(Stock.Read, Stock)
	else
		frame:Show()
	end
	ns.ShowTab(tab or "buy")
end

function ns:Close()
	if frame then frame:Hide() end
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
