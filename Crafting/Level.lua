--[[
	ForeverUI - Crafting: the "Level up" page of the window (docs/interfaces/profissoes.html)

	The Hub's leveling guide (Hub/Professions/Guide.lua, Guide:Suggestions) inside our window, in
	place of its panel beside the game's: the known recipes that still give points, those the
	bags and bank allow first, then by cost per expected point (the guide's estimate: each
	material at a price seen, else its sell price). A row: the recipe in its difficulty colour,
	how many can be made (or the first reagent missing) and, at its right, what one craft costs
	and the cost per expected point at the prices seen (a vendor's, the auction house's: "?"
	when none, "≥" when a material has none); its tooltip lists each material's price. The
	chance of a point as three bars before the name, as on the Recipes page. A click opens the
	recipe on the Recipes page; Shift / Ctrl add 1 / 5 to the shopping list.

	Filled when the page shows, on a new reading of the recipes, the bags and the Hub's scan.
	Window.lua builds it (ns.BuildLevel) and shares its helpers (ns.W).
--]]

local _, F = ...
local ns = F.Crafting
local L = ns.L
local T = F.Theme
local UI = F.UI
local Book = ns.Book

local ipairs, wipe = ipairs, wipe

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
	ns.AddCostLines(GameTooltip, item)
	local mr, mg, mb = T.RGBA("textMuted")
	GameTooltip:AddLine(L.CRF_LEVEL_HINT, mr, mg, mb, true)
	GameTooltip:Show()
end

local function BuildLevelRow(row)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(LEVEL_ICON, LEVEL_ICON)
	row.icon:SetPoint("LEFT", SMALL, 0)
	W.Crop(row.icon)
	-- at the right: one craft's cost on the name's line, the cost per point on the info's
	row.cost = UI.Label(row, nil, "SmallText")
	row.cost:SetPoint("TOPRIGHT", -GAP, -SMALL)
	row.cost:SetJustifyH("RIGHT")
	row.point = UI.Label(row, nil, "Small")
	row.point:SetPoint("BOTTOMRIGHT", -GAP, SMALL)
	row.point:SetJustifyH("RIGHT")
	row.name = UI.Label(row, nil, "Body")
	row.pips = W.Pips(row)
	row.pips:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", GAP, -3)
	row.name:SetPoint("TOPLEFT", row.pips, "TOPRIGHT", GAP, 2)
	row.name:SetPoint("RIGHT", row.cost, "LEFT", -GAP, 0)
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
	row.info = UI.Label(row, nil, "SmallText")
	row.info:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", GAP, 1)
	row.info:SetPoint("RIGHT", row.point, "LEFT", -GAP, 0)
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
	local craft, point = ns.CostTexts(item)
	row.cost:SetText(craft)
	row.point:SetText(point ~= "" and L.PROF_PRICE_PER_POINT:format(point) or "")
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
	V.list:SetEmptyText(suggestions and L.CRF_LEVEL_NONE or L.CRF_LEVEL_NO_HUB)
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
