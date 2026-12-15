--[[
	ForeverUI - Crafting: the "Level up" page of the window (docs/interfaces/profissoes.html)

	The Hub's leveling guide (Hub/Professions/Guide.lua, Guide:Suggestions) inside our window, in
	place of its panel beside the game's: the known recipes that still give points, those the
	bags and bank allow first, then by cost per expected point (the materials at a vendor's price
	or their sell price). A row: the recipe in its difficulty colour, how many can be made (or
	the first reagent missing) and the cost per point; the chance of a point as three bars before
	the name, as on the Recipes page. A click opens the recipe on the Recipes
	page; Shift / Ctrl add 1 / 5 to the shopping list.

	Filled when the page shows, on a new reading of the recipes, the bags and the Hub's scan.
	Window.lua builds it (ns.BuildLevel) and shares its helpers (ns.W).
--]]

local _, F = ...
local ns = F.Crafting
local L = ns.L
local T = F.Theme
local UI = F.UI
local Book = ns.Book

local ipairs, wipe, ceil = ipairs, wipe, math.ceil

local GAP, SMALL = T.space.sm, T.space.xs
local LEVEL_ROW, LEVEL_ICON = 36, 28

local V = {items = {}}
local W -- Window.lua's helpers (ns.W), read when the page is built


--[[ Level up ]]--

local function LevelTip(row)
	local item = row.fuiData
	if not item then return end
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	local e = Book.byID[item.id]
	local link = e and ns.Link(e)
	if link then GameTooltip:SetHyperlink(link) else GameTooltip:SetText(item.name) end
	GameTooltip:AddLine(" ")
	if (item.perPoint or 0) > 0 and GetMoneyString then
		local r, g, b = T.RGBA("title")
		local vr, vg, vb = T.RGBA("text")
		GameTooltip:AddDoubleLine(L.CRF_LEVEL_COST, GetMoneyString(ceil(item.perPoint), true), r, g, b, vr, vg, vb)
	end
	local mr, mg, mb = T.RGBA("textMuted")
	GameTooltip:AddLine(L.CRF_LEVEL_HINT, mr, mg, mb, true)
	GameTooltip:Show()
end

local function BuildLevelRow(row)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(LEVEL_ICON, LEVEL_ICON)
	row.icon:SetPoint("LEFT", SMALL, 0)
	W.Crop(row.icon)
	row.cost = UI.Label(row, nil, "Small")
	row.cost:SetPoint("RIGHT", -GAP, 0)
	row.cost:SetTextColor(T.RGBA("textMuted"))
	row.name = UI.Label(row, nil, "Body")
	row.pips = W.Pips(row)
	row.pips:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", GAP, -3)
	row.name:SetPoint("TOPLEFT", row.pips, "TOPRIGHT", GAP, 2)
	row.name:SetPoint("RIGHT", row.cost, "LEFT", -GAP, 0)
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
	row.info = UI.Label(row, nil, "SmallText")
	row.info:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", GAP, 1)
	row.info:SetPoint("RIGHT", row.cost, "LEFT", -GAP, 0)
	row.info:SetJustifyH("LEFT")
	row.info:SetWordWrap(false)
	row:HookScript("OnEnter", LevelTip)
	row:HookScript("OnLeave", UI.HideTooltip)
end

local function UpdateLevelRow(row, item)
	row.icon:SetTexture(item.icon)
	row.name:SetText(item.name)
	row.name:SetTextColor(W.DiffColor(item.difficulty))
	W.PaintPips(row.pips, item.difficulty)
	if (item.crafts or 0) > 0 then
		local text = L.CRF_LEVEL_CAN:format(item.crafts)
		if (item.bags or 0) < item.crafts then text = text .. " " .. T.Paint("textMuted", L.CRF_LEVEL_BANK) end
		row.info:SetText(text)
	elseif item.missing then
		row.info:SetText(T.Paint("danger", L.CRF_LEVEL_MISSING:format(item.missingCount or 0,
			W.ItemName(item.missing) or ("item " .. item.missing))))
	else
		row.info:SetText("")
	end
	row.cost:SetText((item.perPoint or 0) > 0 and GetMoneyString and GetMoneyString(ceil(item.perPoint), true) or "")
end

local function ClickLevel(_, item)
	if not item then return end
	if IsShiftKeyDown() or IsControlKeyDown() then
		ns.AddToList(item.id, IsControlKeyDown() and 5 or 1)
		return
	end
	T.Play("click")
	W.Open(item.id)
end

function ns.FillLevel()
	if not (W and W.LevelShown()) then return end
	V.head:SetText(L.CRF_LEVEL_HEAD:format(Book.name or ""))
	local status = ("%d / %d"):format(Book.skill or 0, Book.max or 0)
	if W.Full() then status = status .. "  " .. T.Paint("warning", L.CRF_TRAIN) end
	V.status:SetText(status)
	local suggestions = ns.Suggestions()
	local items = V.items
	wipe(items)
	-- (a copy: the guide's own table is filled again on its next reading)
	for i, entry in ipairs(suggestions or {}) do items[i] = entry end
	V.list.fuiEmpty:SetText(suggestions and L.CRF_LEVEL_NONE or L.CRF_LEVEL_NO_HUB)
	V.list:SetData(items)
end

function ns.BuildLevel(page)
	W = ns.W
	V.head = UI.Label(page, nil, "Heading")
	V.head:SetPoint("TOPLEFT", SMALL, -SMALL)
	V.status = UI.Label(page, nil, "Small")
	V.status:SetPoint("TOPLEFT", V.head, "BOTTOMLEFT", 0, -SMALL)
	V.hint = UI.Label(page, L.CRF_LEVEL_HINT, "Small")
	V.hint:SetPoint("BOTTOMLEFT", SMALL, 0)
	V.hint:SetPoint("BOTTOMRIGHT", -SMALL, 0)
	V.hint:SetJustifyH("LEFT")
	V.hint:SetWordWrap(true)
	V.list = UI.List(page, {rowHeight = LEVEL_ROW, spacing = 0, empty = L.CRF_LEVEL_NONE,
		build = BuildLevelRow, update = UpdateLevelRow, onClick = ClickLevel})
	V.list:SetPoint("TOPLEFT", V.status, "BOTTOMLEFT", -SMALL, -GAP)
	V.list:SetPoint("RIGHT")
	V.list:SetPoint("BOTTOM", V.hint, "TOP", 0, GAP)
	page:SetScript("OnShow", function() F.Call(ns.FillLevel) end)
end
