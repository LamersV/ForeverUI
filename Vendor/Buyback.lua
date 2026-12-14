--[[
	ForeverUI - Vendor: the Buyback page (docs/interfaces/vendedor.html)

	What was sold to merchants this session (the game keeps the last 12), the latest first: the
	icon in our box with the count, the name in its quality colour, the price on the right (red
	beyond the money). A click buys it back (an item still refundable: the game asks first);
	Shift-click links it, Ctrl-click tries it on. The tooltip is the game's (SetBuybackItem).
--]]

local _, F = ...
local ns = F.Vendor
local L = ns.L
local T = F.Theme
local Skin = T.Skin
local UI = F.UI
local Stock = ns.Stock

local GAP, SMALL = T.space.sm, T.space.xs
local ROW = 40
local ICON = 32

local page, list, hint


local function QualityRGB(quality)
	if quality and C_Item and C_Item.GetItemQualityColor then
		local r, g, b = C_Item.GetItemQualityColor(quality)
		if r then return r, g, b end
	end
	return T.RGBA("text")
end

local function Fill()
	if not (page and page:IsShown()) then return end
	list:SetData(Stock.buyback)
end

local function Tip(row, entry)
	if not entry then return end
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	GameTooltip:SetBuybackItem(entry.index)
	GameTooltip:AddLine(L.VND_BUYBACK_TIP, T.RGBA("textMuted"))
	GameTooltip:Show()
end

local function BuildRow(row)
	row.iconBox = CreateFrame("Frame", nil, row)
	row.iconBox:SetSize(ICON, ICON)
	row.iconBox:SetPoint("LEFT", SMALL, 0)
	row.icon = row.iconBox:CreateTexture(nil, "ARTWORK")
	row.icon:SetAllPoints()
	row.icon:SetTexCoord(Skin.CROP, 1 - Skin.CROP, Skin.CROP, 1 - Skin.CROP)
	row.rim = Skin.IconBox(row.iconBox, row.icon, 1)
	row.count = UI.Label(row.iconBox, nil, "Number", "OVERLAY")
	row.count:SetPoint("BOTTOMRIGHT", -1, 2)
	row.price = UI.Label(row, nil, "Body")
	row.price:SetPoint("RIGHT", -GAP, 0)
	row.price:SetJustifyH("RIGHT")
	row.name = UI.Label(row, nil, "Body")
	row.name:SetPoint("LEFT", row.iconBox, "RIGHT", GAP, 0)
	row.name:SetPoint("RIGHT", row.price, "LEFT", -GAP, 0)
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
	row:HookScript("OnEnter", function(self) F.Call(Tip, self, self.fuiData) end)
	row:HookScript("OnLeave", UI.HideTooltip)
end

local function UpdateRow(row, entry)
	row.icon:SetTexture(entry.icon or 134400)
	if entry.usable then row.icon:SetVertexColor(1, 1, 1) else row.icon:SetVertexColor(0.9, 0.25, 0.25) end
	F.SkinKit.PaintQualityRim(row.rim, QualityRGB(entry.quality))
	row.count:SetText(entry.count > 1 and entry.count or "")
	row.name:SetText(entry.name)
	row.name:SetTextColor(QualityRGB(entry.quality))
	local coins = ns.Coins(entry.price)
	row.price:SetText(entry.price > ns.Money() and T.Paint("danger", coins) or coins)
end

local function ClickRow(_, entry)
	if not entry then return end
	if HandleModifiedItemClick and entry.link and IsModifiedClick() and HandleModifiedItemClick(entry.link) then return end
	ns.Buyback(entry)
end

local function Build(p)
	page = p
	hint = UI.Label(page, L.VND_BUYBACK_HINT, "Small")
	hint:SetPoint("TOPLEFT")
	hint:SetPoint("TOPRIGHT")
	hint:SetJustifyH("LEFT")
	list = UI.List(page, {rowHeight = ROW, spacing = 2, empty = L.VND_BUYBACK_EMPTY,
		build = BuildRow, update = UpdateRow, onClick = ClickRow})
	list:SetPoint("TOPLEFT", hint, "BOTTOMLEFT", 0, -GAP)
	list:SetPoint("BOTTOMRIGHT")
	page:SetScript("OnShow", function() F.Call(Fill) end)
end

ns.Page("buyback", Build)

ns:On("Stock", function() F.Call(Fill) end)

ns:On("Money", function()
	if page and page:IsShown() then list:Refresh() end
end)
