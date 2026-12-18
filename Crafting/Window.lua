--[[
	ForeverUI - Crafting: the window (docs/interfaces/profissoes.html)

	900 x 560, resizable (UI.Window with our medallion: the open profession's painted icon). The
	title is the profession's name, "Game window" at its right, the skill bar under it (skill /
	maximum; at the maximum its tip says to train). The side tabs on the right edge, as the game's
	window has them: Professions, then each of the character's professions with recipes (our
	painted prof_* icons; a click opens its recipes), then Level up, a little apart:

	  * Professions: the overview (Overview.lua), in place of the game's book page: every
	    profession on a card with its skill and its spells; a click opens its recipes here.
	  * Recipes: on the left the search (name, product and reagents, without accents), three
	    quick filters (can make, gives points, on the shopping list) and the recipes by category
	    (a click on a category folds it; a search shows them all), each in its difficulty colour
	    with how many the bags allow in brackets, a gold dot when it is on the shopping list and
	    the chance of a skill point as three bars (3 always, 2 usually, 1 seldom, none), so it
	    does not rest on the colour alone.
	    On the right the selected recipe: the product (icon with the quality's rim, name in the
	    quality's colour, its tip), how sure the skill point is, what it needs nearby and its
	    cooldown, the reagents with "bags / needed" (green: in the bags; yellow: the bank has the
	    rest; red: missing) and what the bank holds, "Add to the shopping list", the quantity
	    (- / + / Max), Craft and Craft all, and the progress of the crafts ("Crafting 3 / 10").
	  * Level up: the Hub's leveling guide (Hub/Professions/Guide.lua) inside the window, in
	    place of its panel beside the game's: what to craft next, those you can make first,
	    then by cost per point. A click opens the recipe; Shift / Ctrl add to the shopping list.

	Built the first time it opens. Nothing here writes on a game frame.
--]]

local _, F = ...
local ns = F.Crafting
local L = ns.L
local T = F.Theme
local Skin = T.Skin
local UI = F.UI
local Kit = F.SkinKit
local Book, Run = ns.Book, ns.Run

local ipairs, pairs, type = ipairs, pairs, type
local floor, max, min = math.floor, math.max, math.min
local sort, wipe = table.sort, wipe

local NAME = "ForeverUICraftingFrame"
local WIDTH, HEIGHT, MIN_W, MIN_H = 900, 560, 780, 470
local PAD, GAP, SMALL = T.space.md, T.space.sm, T.space.xs
local ICON = T.size.icon
local CROP = Skin.CROP
local TOP_H = 40 -- the skill bar
local BAR_H = 16 -- the skill bar's fill
local BAR_INSET = 2 -- a bar's track around its fill (UI.ProgressBar's)
local LIST_W = 340 -- the recipes' column
local ROW = 20
local INDENT = 14 -- a recipe under its category
local DOT = 6 -- the shopping list's mark
local ITEM = 40 -- the product's icon
local REAGENT_ROW, REAGENT_ICON = 30, 24
local QTY_W = 44 -- the quantity's box (UI.Quantity)
local PROGRESS_H = 14 -- the crafts' progress bar's fill

-- the pages as bookmarks: key, string, our painted icon (provisional: temp/prompts/icons/78-*);
-- the recipes have one bookmark per profession between these two (FillTabs)
local TABS = {
	{"overview", "CRF_TAB_OVERVIEW", "Media\\Tabs\\prof_overview"},
	{"level", "CRF_TAB_LEVEL", "Media\\Tabs\\spell_training"},
}
local PAGES = {"overview", "recipes", "level"}
local PIP_W, PIP_GAP = 3, 1 -- the chance of a skill point: three bars, each this wide
local PIP_H = {4, 7, 10}
local PIPS_W = 3 * PIP_W + 2 * PIP_GAP

local frame
local pages = {}
local H = {tabs = {}} -- the professions' side tabs, the skill bar
local R = {view = {}, headers = {}, groups = {}, keys = {}} -- the recipes
local D = {reagents = {}} -- the selected recipe

local FillList, UpdateDetail, ShowTab

-- (the Level up page is Level.lua's: ns.BuildLevel, ns.FillLevel)
local function FillLevel() if ns.FillLevel then ns.FillLevel() end end


--[[ Small pieces ]]--

local function Crop(texture)
	texture:SetTexCoord(CROP, 1 - CROP, CROP, 1 - CROP)
end

-- r, g, b of a difficulty (the game's orange, yellow, green and grey: Hub/Professions/Data.lua)
local function DiffColor(diff)
	local prof = ns.Prof()
	local color = prof and prof.COLORS and prof.COLORS[diff]
	if color then return color[1], color[2], color[3] end
	local r, g, b = T.RGBA("text")
	return r, g, b
end

local function GivesPoints(diff)
	local prof = ns.Prof()
	return prof ~= nil and diff ~= nil and (diff == prof.ORANGE or diff == prof.YELLOW or diff == prof.GREEN)
end

-- the difficulty's words (Core.lua's strings)
local DIFF_TEXT = {[0] = "CRF_DIFF_0", [1] = "CRF_DIFF_1", [2] = "CRF_DIFF_2", [3] = "CRF_DIFF_3"}

-- The chance of a skill point as bars, not only a colour: 3 (always), 2 (usually), 1 (seldom),
-- 0 (no more points), the lit ones in the difficulty's colour.
local function Pips(parent)
	local pips = CreateFrame("Frame", nil, parent)
	pips:SetSize(PIPS_W, PIP_H[3])
	for i = 1, 3 do
		local bar = pips:CreateTexture(nil, "ARTWORK")
		bar:SetTexture("Interface\\Buttons\\WHITE8x8")
		bar:SetSize(PIP_W, PIP_H[i])
		bar:SetPoint("BOTTOMLEFT", (i - 1) * (PIP_W + PIP_GAP), 0)
		pips[i] = bar
	end
	return pips
end

local function PaintPips(pips, diff)
	local lit = (type(diff) == "number" and diff >= 0 and diff <= 3) and 3 - diff or 0
	local r, g, b = DiffColor(diff)
	for i = 1, 3 do
		if i <= lit then
			pips[i]:SetVertexColor(r, g, b, 1)
		else
			local mr, mg, mb = T.RGBA("textMuted")
			pips[i]:SetVertexColor(mr, mg, mb, 0.35)
		end
	end
end

local GetItemInfo = C_Item and C_Item.GetItemInfo or GetItemInfo

-- r, g, b of an item's quality (T.QualityRGB), or nil while it is not known
local function QualityColor(itemID)
	if not itemID then return nil end
	local quality = C_Item and C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(itemID)
	if type(quality) ~= "number" and GetItemInfo then quality = select(3, GetItemInfo(itemID)) end
	if type(quality) ~= "number" or F.IsSecret(quality) or quality < 0 then return nil end
	return T.QualityRGB(quality)
end

-- An item's name, or nil while the game has not loaded it yet ("item 8152" for now): then it is
-- asked for, and the pages that show names are drawn again once it comes (GET_ITEM_INFO_RECEIVED,
-- listened to only while a name is awaited; see the end of this file).
local awaited, names = {}, CreateFrame("Frame")
local function ItemName(itemID)
	local prof = ns.Prof()
	local name = prof and prof:ItemName(itemID)
	if not name and type(itemID) == "number" and not awaited[itemID] then
		awaited[itemID] = true
		names:RegisterEvent("GET_ITEM_INFO_RECEIVED")
		if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, itemID) end
	end
	return name
end

local function ItemIcon(itemID)
	local prof = ns.Prof()
	return prof and prof:ItemIcon(itemID)
end

local function Selected()
	return R.selected and Book.byID[R.selected] or nil
end

-- a link into the chat box (Shift-click)
local function LinkToChat(link)
	if link and ChatEdit_InsertLink then ChatEdit_InsertLink(link) end
end


--[[ Top: the professions and the skill bar ]]--

local function ProfessionTip(tab)
	local info = tab.info
	if not info then return end
	UI.ShowTooltip(tab, info.name, L.CRF_TAB_TIP:format(info.rank, info.max), "ANCHOR_RIGHT")
end

-- a profession's bookmark: its recipes here (another profession is opened first)
local function OpenTab(tab)
	local info = tab.info
	if not info then return end
	if info.line == Book.line and ns.OwnOpen() then
		if ns.db.tab == "recipes" then return end
		T.Play("tab")
		ShowTab("recipes")
		return
	end
	T.Play("tab")
	ns.db.tab = "recipes"
	ns.OpenProfession(info.line)
end

-- (a bookmark of the page's column without a place in it: FillTabs places it; its tooltip is
-- the profession's, read when shown)
local function ProfessionTab(i)
	local tab = H.tabs[i]
	if tab then return tab end
	tab = Kit.OwnSideTab(frame, {onClick = OpenTab})
	tab:SetScript("OnEnter", ProfessionTip)
	tab:SetScript("OnLeave", UI.HideTooltip)
	H.tabs[i] = tab
	return tab
end

-- the selected bookmark in cyan: the page's, or the open profession's on the recipes
local function PaintTabs()
	local key = ns.db.tab
	if frame.Tabs then frame.Tabs:Paint(key) end
	local open = key == "recipes" and ns.OwnOpen() and Book.line
	for _, tab in ipairs(H.tabs) do
		if tab:IsShown() and tab.info then Kit.PaintTabBox(tab.box, tab.info.line == open) end
	end
end

-- the side column: Professions, each profession, Level up a little apart
local function FillTabs()
	if not (frame and frame.Tabs) then return end
	local list = ns.Professions()
	local above = frame.Tabs.byKey.overview
	for i, info in ipairs(list) do
		local tab = ProfessionTab(i)
		tab.info = info
		if not (info.icon and Kit.SetTabIcon(tab.box, info.icon)) then
			tab.box.icon:SetTexture(info.texture)
			Crop(tab.box.icon)
		end
		tab:ClearAllPoints()
		tab:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -Kit.SIDE_TAB_GAP)
		tab:Show()
		above = tab
	end
	for i = #list + 1, #H.tabs do H.tabs[i]:Hide() end
	local level = frame.Tabs.byKey.level
	level:ClearAllPoints()
	level:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -(Kit.SIDE_TAB_GAP + GAP))
	PaintTabs()
end

local function UpdateTop()
	if not frame then return end
	PaintTabs()
	if ns.db.tab == "overview" then
		frame:SetTitle(L.CRF_TITLE)
		frame:SetMedallion(ns.icon)
		return
	end
	frame:SetTitle(Book.name or L.CRF_TITLE)
	frame:SetMedallion(ns.ICONS[Book.line] or ns.icon)
	local skill, top = Book.skill or 0, Book.max or 0
	H.bar:SetValue(top > 0 and min(skill / top, 1) or 0)
	H.bar:SetText(L.CRF_SKILL:format(Book.name or "", skill, top))
	H.full = top > 0 and skill >= top
	H.bar:SetColor(H.full and "warning" or "accent")
end

local function BuildTop()
	-- (the title bar's "Game window" is UI.Window's titleLink)
	local strip = CreateFrame("Frame", nil, frame.content)
	strip:SetPoint("TOPLEFT")
	strip:SetPoint("TOPRIGHT")
	strip:SetHeight(TOP_H)
	H.strip = strip

	-- (the track is the bar's own frame, BAR_INSET around the fill)
	local bar = UI.ProgressBar(strip, {height = BAR_H + 2 * BAR_INSET, text = true})
	bar:SetPoint("LEFT", GAP - BAR_INSET, 0)
	bar:SetPoint("RIGHT")
	bar:EnableMouse(true)
	bar:SetScript("OnEnter", function(self)
		UI.ShowTooltip(self, Book.name or L.CRF_TITLE, H.full and T.Paint("warning", L.CRF_TRAIN) or nil, "ANCHOR_BOTTOM")
	end)
	bar:SetScript("OnLeave", UI.HideTooltip)
	H.bar = bar
end


--[[ Recipes: the list ]]--

local function Match(e, query)
	if ns.db.make and (e.count or 0) < 1 then return false end
	if ns.db.skill and not GivesPoints(e.diff) then return false end
	if ns.db.list and not ns.OnList(e.id) then return false end
	if query and query ~= "" and not ns.SearchText(e):find(query, 1, true) then return false end
	return true
end

local function SortRecipes(a, b)
	local da, db = a.diff or 9, b.diff or 9
	if da ~= db then return da < db end
	return a.name < b.name
end

local function SortKeys(a, b)
	local ca, cb = ns.Category(a), ns.Category(b)
	local oa, ob = ca and ca.order or 999, cb and cb.order or 999
	if oa ~= ob then return oa < ob end
	return (ca and ca.name or "") < (cb and cb.name or "")
end

-- the view: a header per category, then its recipes (none under a folded one; a search shows all)
FillList = function()
	if not (frame and pages.recipes:IsShown()) then return end
	local view, groups, keys, query = R.view, R.groups, R.keys, R.query
	local searching = query ~= nil and query ~= ""
	wipe(view)
	wipe(keys)
	for _, group in pairs(groups) do wipe(group) end
	for _, e in ipairs(Book.list) do
		if Match(e, query) then
			local key = e.cat or 0
			local group = groups[key]
			if not group then
				group = {}
				groups[key] = group
			end
			if #group == 0 then keys[#keys + 1] = key end
			group[#group + 1] = e
		end
	end
	sort(keys, SortKeys)
	local collapsed = ns.db.collapsed
	for _, key in ipairs(keys) do
		local group = groups[key]
		local header = R.headers[key]
		if not header then
			header = {header = true, cat = key}
			R.headers[key] = header
		end
		local cat = ns.Category(key)
		-- (UI.List draws it: the name, the count at the right, +/- and a click that folds it)
		header.text = cat and cat.name ~= "" and cat.name or L.CRF_OTHER
		header.right = #group
		header.folded = not searching and collapsed[key] == true
		view[#view + 1] = header
		if not header.folded then
			sort(group, SortRecipes)
			for _, e in ipairs(group) do view[#view + 1] = e end
		end
	end
	R.list:SetData(view)
	R.list:SetEmptyText(Book.ready and L.CRF_NO_MATCH or L.CRF_LOADING)
end

local function RecipeTip(row)
	local e = row.fuiData
	if not e or e.header then return end
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	local link = ns.Link(e)
	if link then GameTooltip:SetHyperlink(link) else GameTooltip:SetText(e.name, DiffColor(e.diff)) end
	local diffKey = DIFF_TEXT[e.diff]
	if diffKey then GameTooltip:AddLine(L[diffKey], DiffColor(e.diff)) end
	local onList = ns.OnList(e.id)
	local mr, mg, mb = T.RGBA("textMuted")
	if onList then GameTooltip:AddLine(L.CRF_ON_LIST:format(onList), T.RGBA("gold")) end
	GameTooltip:AddLine(L.CRF_ROW_TIP, mr, mg, mb, true)
	GameTooltip:Show()
end

-- (a category's header is UI.List's own: the recipe's cells are on body, hidden under a header)
local function BuildRow(row, body)
	row.icon = body:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(ICON, ICON)
	row.icon:SetPoint("LEFT", INDENT, 0)
	Crop(row.icon)
	row.pips = Pips(body)
	row.pips:SetPoint("RIGHT", -GAP, 0)
	row.mark = Skin.Glyph(body, "dot", DOT, "OVERLAY", nil, "gold")
	row.mark:SetPoint("RIGHT", row.pips, "LEFT", -GAP, 0)
	row.text = UI.Label(body, nil, "Body")
	row.text:SetPoint("LEFT", row.icon, "RIGHT", GAP - 2, 0)
	row.text:SetPoint("RIGHT", row.pips, "LEFT", -(GAP + DOT + GAP), 0)
	row.text:SetJustifyH("LEFT")
	row.text:SetWordWrap(false)
	row:HookScript("OnEnter", RecipeTip)
	row:HookScript("OnLeave", UI.HideTooltip)
end

local function UpdateRow(row, item)
	row.icon:SetTexture(item.icon)
	PaintPips(row.pips, item.diff)
	local text = item.name
	if (item.count or 0) > 0 then text = text .. " " .. T.Paint("textMuted", "(" .. item.count .. ")") end
	row.text:SetText(text)
	row.text:SetTextColor(DiffColor(item.diff))
	row.mark:SetShown(ns.OnList(item.id) ~= nil)
end

local function IsSelected(item)
	return R.selected ~= nil and R.selected == item.id
end

local function SelectRecipe(id)
	R.selected = id
	if D.qty then D.qty:SetValue(1, true) end
	if Book.line and id then ns.db.last[Book.line] = id end
	if R.list then R.list:Refresh() end
	UpdateDetail()
end

local function ClickRow(_, item)
	if not item then return end
	if item.header then
		T.Play("click")
		ns.db.collapsed[item.cat] = (not item.folded) or nil
		FillList()
		return
	end
	if IsModifiedClick and IsModifiedClick("CHATLINK") or IsShiftKeyDown() then
		LinkToChat(ns.Link(item))
		return
	end
	if R.selected == item.id then return end
	T.Play("click")
	SelectRecipe(item.id)
end

-- the remembered recipe of the profession, else the first one listed
local function Reselect()
	local e = Selected()
	if e then return end
	local last = Book.line and ns.db.last[Book.line]
	if last and Book.byID[last] then
		R.selected = last
		return
	end
	R.selected = nil
	for _, item in ipairs(R.view) do
		if not item.header then
			R.selected = item.id
			return
		end
	end
end


--[[ Recipes: the selected one ]]--

local function ProductTip(self)
	local e = Selected()
	if not e then return end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	local link = ns.Link(e)
	if link then GameTooltip:SetHyperlink(link) else GameTooltip:SetText(e.name) end
	GameTooltip:Show()
end

local function ReagentTip(row)
	local itemID, need = row.itemID, row.need
	if not itemID then return end
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	if GameTooltip.SetItemByID then GameTooltip:SetItemByID(itemID) else GameTooltip:SetText(ItemName(itemID) or "") end
	local all, bags = ns.Count(itemID)
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine(L.CRF_HAVE_TIP:format(bags, all - bags, need), T.RGBA("text"))
	GameTooltip:Show()
end

local function ReagentRow(i)
	local row = D.reagents[i]
	if row then return row end
	row = CreateFrame("Button", nil, D.body)
	row:SetHeight(REAGENT_ROW)
	if i == 1 then
		row:SetPoint("TOPLEFT", D.head, "BOTTOMLEFT", 0, -SMALL)
	else
		row:SetPoint("TOPLEFT", D.reagents[i - 1], "BOTTOMLEFT")
	end
	row:SetPoint("RIGHT", D.body, "RIGHT", -PAD, 0)
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(REAGENT_ICON, REAGENT_ICON)
	row.icon:SetPoint("LEFT", 2, 0)
	Crop(row.icon)
	row.rim = Skin.IconBox(row, row.icon)
	row.count = UI.Label(row, nil, "Number")
	row.count:SetPoint("RIGHT")
	row.bank = UI.Label(row, nil, "Small")
	row.bank:SetPoint("RIGHT", row.count, "LEFT", -GAP, 0)
	row.bank:SetTextColor(T.RGBA("textMuted"))
	row.name = UI.Label(row, nil, "SmallText")
	row.name:SetPoint("LEFT", row.icon, "RIGHT", GAP, 0)
	row.name:SetPoint("RIGHT", row.bank, "LEFT", -GAP, 0)
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
	row:SetScript("OnEnter", ReagentTip)
	row:SetScript("OnLeave", UI.HideTooltip)
	row:SetScript("OnClick", function(self)
		if not self.itemID or not HandleModifiedItemClick then return end
		local link = select(2, GetItemInfo(self.itemID))
		if link then HandleModifiedItemClick(link) end
	end)
	D.reagents[i] = row
	return row
end

local function FillReagents(e)
	local reagents = e.reagents or {}
	local shown = 0
	for i = 1, #reagents, 2 do
		shown = shown + 1
		local itemID, need = reagents[i], reagents[i + 1]
		local row = ReagentRow(shown)
		row.itemID, row.need = itemID, need
		row.icon:SetTexture(ItemIcon(itemID))
		row.name:SetText(ItemName(itemID) or ("item " .. itemID))
		local r, g, b = QualityColor(itemID)
		if r then row.name:SetTextColor(r, g, b) else row.name:SetTextColor(T.RGBA("text")) end
		Kit.PaintQualityRim(row.rim, r, g, b)
		local all, bags = ns.Count(itemID)
		row.count:SetText(("%d/%d"):format(bags, need))
		row.count:SetTextColor(T.RGBA(bags >= need and "success" or (all >= need and "warning" or "danger")))
		local bank = all - bags
		row.bank:SetText(bank > 0 and L.CRF_IN_BANK:format(bank) or "")
		row:Show()
	end
	for i = shown + 1, #D.reagents do
		D.reagents[i]:Hide()
		D.reagents[i].itemID = nil
	end
end

-- the most the quantity takes: as many as the bags allow (at least 1)
local function MostCrafts()
	local e = Selected()
	return e and max(e.count or 0, 1) or 1
end

local function UpdateButtons()
	local e = Selected()
	if not e then return end
	local running = Run.state == "run"
	local can = (e.count or 0) >= 1 and not ns.Cooldown(e.id) and not running
	D.craft:SetText(e.verb or L.CRF_CRAFT)
	D.craft:SetEnabled(can)
	D.all:SetShown(not e.enchant)
	D.all:SetText(L.CRF_CRAFT_ALL:format(e.count or 0))
	D.all:SetEnabled(can and (e.count or 0) > 1)
	D.qty:SetShown(not e.enchant)
	D.qty:SetValue(D.qty:GetValue(), true) -- (kept within what the bags allow now)
end

local PROGRESS_TOKENS = {run = "accent", done = "success", stopped = "warning", moved = "warning"}

local function UpdateProgress()
	if not frame then return end
	local e = Selected()
	local state = Run.state
	D.note:SetShown(state == nil and e ~= nil and e.enchant)
	if not state then
		D.progress:Hide()
		return
	end
	local text
	if state == "run" then
		text = L.CRF_PROGRESS:format(min(Run.done + 1, Run.total), Run.total)
	elseif state == "done" then
		text = L.CRF_DONE:format(Run.done)
	elseif state == "moved" then
		text = L.CRF_MOVED:format(Run.done, Run.total)
	else
		text = L.CRF_STOPPED:format(Run.done, Run.total)
	end
	if Run.id ~= R.selected and Run.name then text = Run.name .. "  ·  " .. text end
	D.progress:SetText(text)
	D.progress:SetValue(Run.total > 0 and Run.done / Run.total or 0)
	D.progress:SetColor(PROGRESS_TOKENS[state] or "accent")
	D.progress:Show()
end

UpdateDetail = function()
	if not (frame and pages.recipes:IsShown()) then return end
	local e = Selected()
	D.body:SetShown(e ~= nil)
	D.empty:SetShown(e == nil)
	if not e then return end

	-- the product
	D.item.icon:SetTexture(e.product and ItemIcon(e.product) or e.icon)
	local r, g, b = QualityColor(e.product)
	Kit.PaintQualityRim(D.item.rim, r, g, b)
	D.name:SetText(e.name)
	if r then D.name:SetTextColor(r, g, b) else D.name:SetTextColor(T.RGBA("text")) end
	local parts = {}
	local diffKey = DIFF_TEXT[e.diff]
	D.pips:SetShown(diffKey ~= nil)
	D.sub:SetPoint("TOPLEFT", D.name, "BOTTOMLEFT", diffKey and PIPS_W + GAP or 0, -SMALL)
	if diffKey then PaintPips(D.pips, e.diff) end
	if diffKey then
		local dr, dg, db = DiffColor(e.diff)
		local text = L[diffKey]
		local prof = ns.Prof()
		if prof and e.diff == prof.ORANGE and (e.ups or 1) > 1 then text = text .. " (" .. L.CRF_SKILL_UPS:format(e.ups) .. ")" end
		parts[#parts + 1] = ("|cff%02x%02x%02x%s|r"):format(floor(dr * 255 + 0.5), floor(dg * 255 + 0.5), floor(db * 255 + 0.5), text)
	end
	local qmin, qmax = ns.Quantity(e)
	if (qmax or 1) > 1 then
		parts[#parts + 1] = L.CRF_MAKES:format(qmin == qmax and qmin or (qmin .. "-" .. qmax))
	end
	D.sub:SetText(table.concat(parts, "  ·  "))

	-- what it needs nearby, its cooldown
	local extra = {}
	local reqs = ns.Requirements(e.id)
	if #reqs > 0 then
		local names = {}
		for _, req in ipairs(reqs) do names[#names + 1] = T.Paint(req.met and "success" or "danger", req.name) end
		extra[#extra + 1] = L.CRF_REQUIRES:format(table.concat(names, ", "))
	end
	local cooldown = ns.Cooldown(e.id)
	if cooldown and SecondsToTime then
		extra[#extra + 1] = T.Paint("warning", L.CRF_COOLDOWN:format(SecondsToTime(cooldown)))
	end
	D.extra:SetText(table.concat(extra, "    "))

	FillReagents(e)
	UpdateButtons()
	UpdateProgress()
end

local function Craft(all)
	local e = Selected()
	if not e then return end
	ns.Craft(e, all and (e.count or 0) or D.qty:GetValue())
end

local function BuildDetail(page, left)
	local card = CreateFrame("Frame", nil, page)
	card:SetPoint("TOPLEFT", left, "TOPRIGHT", GAP, 0)
	card:SetPoint("BOTTOMRIGHT")
	Skin.Box(card, "card")
	D.card = card
	D.empty = UI.Label(card, L.CRF_PICK, "Small")
	D.empty:SetPoint("CENTER")
	local body = CreateFrame("Frame", nil, card)
	body:SetAllPoints()
	D.body = body

	-- the product
	local item = CreateFrame("Button", nil, body)
	item:SetSize(ITEM, ITEM)
	item:SetPoint("TOPLEFT", PAD, -PAD)
	item.icon = item:CreateTexture(nil, "ARTWORK")
	item.icon:SetAllPoints()
	Crop(item.icon)
	item.rim = Skin.IconBox(item, item.icon)
	item:SetScript("OnEnter", ProductTip)
	item:SetScript("OnLeave", UI.HideTooltip)
	item:SetScript("OnClick", function()
		local e = Selected()
		local link = e and ns.Link(e)
		if link and HandleModifiedItemClick then HandleModifiedItemClick(link) end
	end)
	D.item = item
	D.name = UI.Label(body, nil, "Heading")
	D.name:SetPoint("TOPLEFT", item, "TOPRIGHT", GAP, -1)
	D.name:SetPoint("RIGHT", -PAD, 0)
	D.name:SetJustifyH("LEFT")
	D.name:SetWordWrap(false)
	D.pips = Pips(body)
	D.pips:SetPoint("TOPLEFT", D.name, "BOTTOMLEFT", 0, -SMALL - 1)
	D.sub = UI.Label(body, nil, "Small")
	D.sub:SetPoint("TOPLEFT", D.name, "BOTTOMLEFT", 0, -SMALL)
	D.sub:SetPoint("RIGHT", -PAD, 0)
	D.sub:SetJustifyH("LEFT")
	D.sub:SetWordWrap(false)
	D.extra = UI.Label(body, nil, "Small")
	D.extra:SetPoint("TOPLEFT", item, "BOTTOMLEFT", 0, -GAP)
	D.extra:SetPoint("RIGHT", -PAD, 0)
	D.extra:SetJustifyH("LEFT")
	D.extra:SetWordWrap(true)
	local line = Skin.Line(body, "line")
	line:SetPoint("TOPLEFT", D.extra, "BOTTOMLEFT", 0, -GAP)
	line:SetPoint("RIGHT", -PAD, 0)

	-- the reagents, "Add to the shopping list" at their right
	D.head = UI.Label(body, L.CRF_REAGENTS, "SmallTitle")
	D.head:SetPoint("TOPLEFT", line, "BOTTOMLEFT", 0, -GAP)
	D.addList = UI.Link(body, {text = L.CRF_ADD_LIST, onClick = function()
		local e = Selected()
		if e then ns.AddToList(e.id, D.qty:GetValue()) end
	end})
	D.addList:SetPoint("RIGHT", -PAD + 4, 0)
	D.addList:SetPoint("TOP", D.head, "TOP", 0, 2)
	UI.AttachTooltip(D.addList, {L.CRF_ADD_LIST, L.CRF_ADD_LIST_TIP}, "ANCHOR_TOP")

	-- the foot: quantity (UI.Quantity: - [n] + Max, at most what the bags allow) and the buttons;
	-- the progress (or the enchant's note) above them
	D.qty = UI.Quantity(body, {width = QTY_W, digits = 3, max = MostCrafts, maxText = L.WIN_MAX, maxTip = L.CRF_MAX_TIP})
	D.qty:SetPoint("BOTTOMLEFT", PAD, PAD)
	D.craft = UI.Button(body, {text = L.CRF_CRAFT, style = "primary", width = 110, onClick = function() Craft(false) end})
	D.craft:SetPoint("BOTTOMRIGHT", -PAD, PAD)
	D.all = UI.Button(body, {text = L.CRF_CRAFT_ALL:format(0), onClick = function() Craft(true) end})
	D.all:SetPoint("RIGHT", D.craft, "LEFT", -GAP, 0)

	-- (the track is the bar's own frame, BAR_INSET around the fill: it hides with the bar)
	local above = PAD + T.size.control + GAP
	local progress = UI.ProgressBar(body, {height = PROGRESS_H + 2 * BAR_INSET, text = true, font = "Small"})
	progress:SetPoint("BOTTOMLEFT", PAD, above)
	progress:SetPoint("BOTTOMRIGHT", -PAD, above)
	progress.text:SetTextColor(T.RGBA("text"))
	progress:Hide()
	D.progress = progress
	D.note = UI.Label(body, L.CRF_ENCHANT_NOTE, "Small")
	D.note:SetPoint("BOTTOMLEFT", PAD, PAD + T.size.control + GAP)
	D.note:Hide()
end

local function BuildRecipes(page)
	local left = CreateFrame("Frame", nil, page)
	left:SetPoint("TOPLEFT")
	left:SetPoint("BOTTOMLEFT")
	left:SetWidth(LIST_W)
	R.search = UI.SearchBox(left, {width = LIST_W, placeholder = L.CRF_SEARCH,
		onChange = function(text)
			R.query = F.Fold(text)
			FillList()
		end})
	R.search:SetPoint("TOPLEFT")
	local x = 0
	for _, key in ipairs({"make", "skill", "list"}) do
		local name = "CRF_F_" .. key:upper()
		local check = UI.Check(left, {label = L[name], tooltip = {L[name], L[name .. "_TIP"]},
			get = function() return ns.db[key] end,
			onChange = function(value)
				ns.db[key] = value
				FillList()
			end})
		check:SetPoint("TOPLEFT", R.search, "BOTTOMLEFT", x, -GAP)
		x = x + check:GetWidth() + PAD
	end
	R.list = UI.List(left, {rowHeight = ROW, spacing = 0, empty = L.CRF_LOADING, headers = true,
		build = BuildRow, update = UpdateRow, onClick = ClickRow, selected = IsSelected})
	R.list:SetPoint("TOPLEFT", R.search, "BOTTOMLEFT", 0, -(GAP + T.size.check + GAP))
	R.list:SetPoint("BOTTOMRIGHT")
	BuildDetail(page, left)
	page:SetScript("OnShow", function()
		F.Call(FillList)
		Reselect()
		R.list:Refresh()
		F.Call(UpdateDetail)
	end)
end


--[[ For the Level up page (Level.lua) ]]--

ns.W = {
	DiffColor = DiffColor,
	ItemName = ItemName,
	Crop = Crop,
	Pips = Pips,
	PaintPips = PaintPips,
	ShowTab = function(key) ShowTab(key) end,
	-- the page is shown (the window open on it)
	LevelShown = function() return frame ~= nil and frame:IsShown() and pages.level ~= nil and pages.level:IsShown() end,
	-- the skill at its maximum (train)
	Full = function() return H.full end,
	-- a recipe opened on the Recipes page
	Open = function(id)
		SelectRecipe(id)
		ShowTab("recipes")
	end,
}


--[[ Pages and side tabs ]]--

-- a page asked while another profession opens: shown when its recipes are read (the "Book"
-- message), or a moment later; the page it was asked from stays meanwhile
local wanted

local function ShowWanted(late)
	if not (wanted and frame and frame:IsShown()) or ns.Awaited() and not late then return end
	local key = wanted
	wanted = nil
	ShowTab(key)
end

ShowTab = function(key, clicked)
	if not pages[key] then key = "recipes" end
	if key ~= "overview" and not ns.OwnOpen() then
		-- no profession open: a click opens the last one (its page comes with it, Core.lua's Take)
		if clicked then
			ns.db.tab = key
			if ns.OpenProfession(ns.LastLine()) then return end
		end
		key = "overview"
	end
	-- (the game's window, closing and opening again with the profession, asks for the overview
	-- in between: that does not drop the page waited for; a click does)
	if clicked or key ~= "overview" or not ns.Awaited() then wanted = nil end
	if key ~= "overview" and ns.Awaited() then
		wanted = key
		C_Timer.After(1.1, function() F.Call(ShowWanted, true) end)
		local current
		for name, page in pairs(pages) do
			if page:IsShown() then current = name end
		end
		if current then
			ns.db.tab = current
			return
		end
		key = "overview"
	end
	ns.db.tab = key
	local over = key == "overview"
	H.strip:SetShown(not over)
	H.body:SetShown(not over)
	for name, page in pairs(pages) do page:SetShown(name == key) end
	F.Call(UpdateTop)
end

-- Kit.OwnSideTabs: Professions on top, Level up under it (FillTabs puts the professions'
-- bookmarks between the two and moves Level up under the last one)
local function BuildTabs()
	local specs = {}
	for i, spec in ipairs(TABS) do specs[i] = {spec[1], L[spec[2]], spec[3]} end
	frame.Tabs = Kit.OwnSideTabs(frame, specs, function(key) ShowTab(key, true) end)
end


--[[ The window ]]--

function ns.ApplyScale()
	if frame then frame:ApplyScale() end
end

local function Build()
	if frame then return end
	frame = UI.Window({name = NAME, store = ns.db.positions, medallion = ns.icon, title = L.CRF_TITLE,
		width = WIDTH, height = HEIGHT, resizable = true, minWidth = MIN_W, minHeight = MIN_H,
		scale = function() return ns.db.scale end,
		titleLink = {text = L.WIN_GAME_WINDOW, tip = L.CRF_GAME_WINDOW_TIP, onClick = function() ns.OpenGameWindow() end},
		onClose = function() ns.Closed() end})
	BuildTop()
	BuildTabs()

	local body = CreateFrame("Frame", nil, frame.content)
	body:SetPoint("TOPLEFT", H.strip, "BOTTOMLEFT", 0, -GAP)
	body:SetPoint("BOTTOMRIGHT")
	H.body = body
	for _, key in ipairs(PAGES) do
		local page = CreateFrame("Frame", nil, key == "overview" and frame.content or body)
		page:SetAllPoints()
		page:Hide()
		pages[key] = page
	end
	BuildRecipes(pages.recipes)
	ns.BuildLevel(pages.level)
	ns.BuildOverview(pages.overview)

	frame:HookScript("OnShow", function()
		ns.SetOpen(true)
		F.Call(FillTabs)
		F.Call(UpdateTop)
		ShowTab(ns.db.tab)
	end)
end

local function Shown()
	return frame ~= nil and frame:IsShown()
end

-- a new reading of the recipes (a burst of list updates, another profession, a craft's skill up)
ns:On("Book", function()
	if not Shown() then return end
	F.Call(ShowWanted)
	F.Call(UpdateTop)
	F.Call(FillList)
	Reselect()
	if R.list then R.list:Refresh() end
	F.Call(UpdateDetail)
	F.Call(FillLevel)
end)

-- the bags changed: the counts, the reagents, the guide's suggestions
ns:On("Bags", function()
	if not Shown() then return end
	F.Call(FillList)
	F.Call(UpdateDetail)
	F.Call(FillLevel)
end)

ns:On("Skills", function()
	if Shown() then F.Call(FillTabs) end
end)

ns:On("Progress", function()
	if not Shown() then return end
	F.Call(UpdateProgress)
	F.Call(UpdateButtons)
end)

-- a name awaited came (or the game gave up on it): the recipe and Level up drawn again, once per burst
names:SetScript("OnEvent", function(_, _, itemID)
	if not awaited[itemID] then return end
	awaited[itemID] = nil
	if next(awaited) == nil then names:UnregisterEvent("GET_ITEM_INFO_RECEIVED") end
	ns:Defer("itemNames", function()
		if not Shown() then return end
		F.Call(UpdateDetail)
		F.Call(FillLevel)
	end, 0.1)
end)

-- the Hub's shopping list and its reading of the recipes (the guide's suggestions)
ns:On("Loaded", function()
	local prof = ns.Prof()
	if not (prof and prof.On) then return end
	prof:On("ListChanged", function()
		if not Shown() then return end
		if ns.db.list then F.Call(FillList) elseif R.list then R.list:Refresh() end
	end)
	prof:On("RecipesChanged", function()
		if Shown() then F.Call(FillLevel) end
	end)
end)

-- the window on a page (tab: overview, recipes or level; the overview when no profession is open)
function ns:Open(tab)
	Build()
	if tab then ns.db.tab = tab end
	if not ns.OwnOpen() then ns.db.tab = "overview" end
	if frame:IsShown() then ShowTab(ns.db.tab) else frame:Show() end
end

-- a profession of ours opened (Core.lua's Take): its recipes, or the page last used with one
function ns:OpenRecipes()
	ns:Open(ns.db.tab == "overview" and "recipes" or nil)
end

function ns:Close()
	if frame then frame:Hide() end
end

function ns:Toggle()
	if Shown() then ns:Close() else ns:Open() end
end

ns.IsShown = Shown

function ns:ResetWindow()
	if frame then
		frame:ResetPosition()
	elseif ns.db then
		ns.db.positions[NAME] = nil
	end
end
