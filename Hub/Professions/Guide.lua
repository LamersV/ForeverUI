--[[
	Professions - leveling guide and the profession window

	A panel beside the profession window suggests what to craft next to gain
	skill: known recipes that still give points (orange, yellow, green), the ones
	that can be made with what the character has first (bags + bank), then by
	cost per expected point. The order's cost is an estimate: each material at a
	price seen (paid at a vendor, else the lowest in the auction house searches:
	Data.lua's SeenPrice), else at its sell price. What is shown (the row, its
	tooltip, ForeverUI's Level up page) is the cost at the prices seen only: a
	material never seen is a "?" and the sum a minimum ("≥").

	Also adds an "add to shopping list" button next to the craft buttons.
	Only our own frames are created on Blizzard's window; nothing of it is replaced.
	While ForeverUI's own professions window (Crafting/) is open, the panel and the button
	stay hidden: its "Level up" page shows the same suggestions (Guide:Suggestions).
--]]

local _, F = ...
local ns = F.Hub
local L = ns.L
local Prof = ns.Professions
local T = F.Theme
local Skin = T.Skin
local UI = F.UI

local Guide = ns:NewModule("ProfessionGuide")

F.AddStrings({
	PROF_PRICE_CRAFT = "Cost per craft",
	PROF_PRICE_POINT = "Cost per point",
	PROF_PRICE_PER_POINT = "%s / point",
	PROF_PRICE_ITEM = "%d x %s",
	-- professions
	PROF_ADD_LIST = "Add to list",
	PROF_ADD_LIST_TIP = "Adds the selected recipe to the shopping list, as many times as the number next to \"Create\".",
	PROF_GUIDE_TITLE = "Leveling %s",
	PROF_GUIDE_TRAIN = "maximum: learn the next rank at the trainer",
	PROF_GUIDE_NONE = "no recipe gives points",
	PROF_GUIDE_CAN = "you can make %d",
	PROF_GUIDE_BANK = "(part in the bank)",
	PROF_GUIDE_MISSING = "missing %d %s",
	PROF_GUIDE_HINT = "Click: open · Shift: +1 to the list · Ctrl: +5",
	PROF_GUIDE_ROW_HINT = "Orange: always a point · yellow: often · green: rarely. Click: open the recipe · Shift-click: +1 to the shopping list · Ctrl-click: +5",
}, {
	PROF_PRICE_CRAFT = "Custo por fabricação",
	PROF_PRICE_POINT = "Custo por ponto",
	PROF_PRICE_PER_POINT = "%s / ponto",
	PROF_PRICE_ITEM = "%d x %s",
	PROF_ADD_LIST = "Adicionar à lista",
	PROF_ADD_LIST_TIP = "Põe a receita selecionada na lista de compras, tantas vezes quanto o número ao lado de \"Criar\".",
	PROF_GUIDE_TITLE = "Subir %s",
	PROF_GUIDE_TRAIN = "no máximo: aprenda o próximo nível no instrutor",
	PROF_GUIDE_NONE = "nenhuma receita dá pontos",
	PROF_GUIDE_CAN = "dá para fazer %d",
	PROF_GUIDE_BANK = "(parte no banco)",
	PROF_GUIDE_MISSING = "faltam %d %s",
	PROF_GUIDE_HINT = "Clique: abrir · Shift: +1 na lista · Ctrl: +5",
	PROF_GUIDE_ROW_HINT = "Laranja: ponto garantido · amarela: muitas vezes · verde: raramente. Clique: abrir a receita · Shift+clique: +1 na lista de compras · Ctrl+clique: +5",
})

local ROWS, ROW_HEIGHT, WIDTH = 6, 34, 260
local PAD, ROW_PAD = T.space.md, T.space.sm
-- our medallion (UI.Medallion: the professions icon) in the top left corner, the title and the
-- status (two lines at most) right of it
local MEDAL = UI.MedallionSize()
local TOP = MEDAL + T.space.md -- y of the first row: under the medallion, the status and the line
local HINT = 42 -- room for the hint under the rows (two lines when the language needs them)
local COLLAPSED = TOP -- height with only the title and the status (and the medallion)
-- expected skill points of one craft, by difficulty
local CHANCE = {[Prof.ORANGE] = 1, [Prof.YELLOW] = 0.6, [Prof.GREEN] = 0.2}

local settings
local panel, addButton
local selectedRecipe
local candidates = {}


--[[ Suggestions ]]--

-- How many crafts the bags and bank allow, how many the bags alone, and the
-- first material missing.
local function Possible(recipe)
	local reagents = recipe.r
	local crafts, inBags, missing, missingCount = math.huge, math.huge, nil, 0
	for i = 1, #reagents, 2 do
		local have, bags = Prof:Count(reagents[i])
		local amount = reagents[i + 1]
		crafts = math.min(crafts, math.floor(have / amount))
		inBags = math.min(inBags, math.floor(bags / amount))
		if have < amount and not missing then
			missing, missingCount = reagents[i], amount - have
		end
	end
	if crafts == math.huge then crafts, inBags = 0, 0 end
	return crafts, inBags, missing, missingCount
end

-- the prices seen in this reading (Prof:SeenPrice reads the auction's saved string each time)
local seen = {} -- itemID -> price or false

local function Seen(itemID)
	local price = seen[itemID]
	if price == nil then
		price = Prof:SeenPrice(itemID) or false
		seen[itemID] = price
	end
	return price or nil
end

-- One craft's materials: the estimate the order uses (a price seen, else the sell price), the
-- sum of the prices seen and how many materials have none.
local function Cost(recipe)
	local reagents, estimate = recipe.r, 0
	for i = 1, #reagents, 2 do
		local itemID = reagents[i]
		estimate = estimate + (Seen(itemID) or Prof:GetValue(itemID)) * reagents[i + 1]
	end
	local total, unseen = Prof:SeenCost(reagents, 1, Seen)
	return estimate, total, unseen
end

local function Compare(a, b)
	if (a.crafts > 0) ~= (b.crafts > 0) then
		return a.crafts > 0
	end
	if a.perPoint ~= b.perPoint then
		return a.perPoint < b.perPoint
	end
	return a.name < b.name
end

local function Collect()
	wipe(candidates)
	wipe(seen)
	for recipeID, info in pairs(Prof.live) do
		local chance = CHANCE[info.relativeDifficulty]
		local recipe = Prof:GetRecipe(recipeID)
		if chance and recipe and #recipe.r > 0 then
			if info.relativeDifficulty == Prof.ORANGE and (info.numSkillUps or 0) > 1 then
				chance = info.numSkillUps
			end
			local crafts, inBags, missing, missingCount = Possible(recipe)
			local estimate, cost, unseen = Cost(recipe)
			candidates[#candidates + 1] = {
				id = recipeID, name = info.name or recipe.n or "?", icon = info.icon or recipe.i,
				difficulty = info.relativeDifficulty, crafts = crafts, bags = inBags,
				missing = missing, missingCount = missingCount, perPoint = estimate / chance,
				cost = cost, unseen = unseen, chance = chance,
			}
		end
	end
	table.sort(candidates, Compare)
end

-- The suggestions, best first (Crafting/Level.lua shows them in ForeverUI's professions
-- window): {id, name, icon, difficulty, crafts, bags, missing, missingCount, perPoint (the
-- order's estimate), cost (one craft at the prices seen), unseen (its materials without one),
-- chance (expected points per craft)}. The table is filled again on each call.
function Guide:Suggestions()
	Collect()
	return candidates
end

-- A suggestion's costs as texts: one craft, per expected point ("?" / "≥" as PriceText).
function Guide:CostTexts(entry)
	local craft = Prof:PriceText(entry.cost, entry.unseen)
	local point = Prof:PriceText((entry.cost or 0) / math.max(entry.chance or 1, 0.01), entry.unseen)
	return craft, point
end

-- A suggestion's costs on a tooltip: one craft, per expected point, then each material with
-- its price seen ("?" when none) and where it comes from.
function Guide:AddCostLines(tooltip, entry)
	local recipe = entry and Prof:GetRecipe(entry.id)
	if not recipe then return end
	local craft, point = self:CostTexts(entry)
	local r, g, b = T.RGBA("title")
	local tr, tg, tb = T.RGBA("text")
	local mr, mg, mb = T.RGBA("textMuted")
	if craft ~= "" then
		tooltip:AddDoubleLine(L.PROF_PRICE_CRAFT, craft, r, g, b, tr, tg, tb)
		tooltip:AddDoubleLine(L.PROF_PRICE_POINT, point, r, g, b, tr, tg, tb)
	end
	local reagents = recipe.r
	for i = 1, #reagents, 2 do
		local itemID, amount = reagents[i], reagents[i + 1]
		local price, days, source = Prof:SeenPrice(itemID)
		local text = L.PROF_PRICE_UNSEEN
		if price then
			local when = Prof:SeenText(days, source)
			text = Prof:PriceText(price * amount, 0) .. (when ~= "" and T.Paint("textMuted", " (" .. when .. ")") or "")
		end
		tooltip:AddDoubleLine(L.PROF_PRICE_ITEM:format(amount, Prof:ItemName(itemID) or ("item " .. itemID)), text,
			mr, mg, mb, tr, tg, tb)
	end
	if (entry.unseen or 0) > 0 then tooltip:AddLine(L.PROF_PRICE_NOTE, mr, mg, mb, true) end
end


--[[ Panel ]]--

local function SelectRecipe(recipeID)
	if C_TradeSkillUI.OpenRecipe and pcall(C_TradeSkillUI.OpenRecipe, recipeID) then return end
	local list = ProfessionsFrame and ProfessionsFrame.CraftingPage and ProfessionsFrame.CraftingPage.RecipeList
	local info = C_TradeSkillUI.GetRecipeInfo(recipeID)
	if list and list.SelectRecipe and info then
		pcall(list.SelectRecipe, list, info, true)
	end
end

local function RowClick(row)
	local entry = row.entry
	if not entry then return end
	if IsShiftKeyDown() or IsControlKeyDown() then
		if ns.Shopping then
			ns.Shopping:Add(entry.id, IsControlKeyDown() and 5 or 1)
		end
	else
		SelectRecipe(entry.id)
	end
end

local function RowEnter(row)
	local entry = row.entry
	if not entry then return end
	Skin.SetState(row, "hover")
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	if C_TradeSkillUI.GetRecipeItemLink then
		local link = C_TradeSkillUI.GetRecipeItemLink(entry.id)
		if link then
			GameTooltip:SetHyperlink(link)
		end
	end
	if GameTooltip:NumLines() == 0 then
		GameTooltip:SetText(entry.name)
	end
	GameTooltip:AddLine(" ")
	Guide:AddCostLines(GameTooltip, entry)
	local r, g, b = T.RGBA("textMuted")
	GameTooltip:AddLine(L.PROF_GUIDE_ROW_HINT, r, g, b, true)
	GameTooltip:Show()
end

local function RowLeave(row)
	Skin.SetState(row, "normal")
	GameTooltip_Hide()
end

local function CreateRow(i)
	local row = CreateFrame("Button", nil, panel)
	row:SetHeight(ROW_HEIGHT)
	row:SetPoint("TOPLEFT", ROW_PAD, -(TOP + (i - 1) * ROW_HEIGHT))
	row:SetPoint("RIGHT", -ROW_PAD, 0)
	Skin.Box(row, "row") -- gold under the mouse, like every clickable row
	row.Icon = row:CreateTexture(nil, "ARTWORK")
	row.Icon:SetSize(ROW_HEIGHT - 8, ROW_HEIGHT - 8)
	row.Icon:SetPoint("LEFT", T.space.xs, 0)
	row.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	-- the cost per expected point at the prices seen, right of the name
	row.Cost = T.Text(row, "Small")
	row.Cost:SetPoint("TOPRIGHT", -T.space.xs, -2)
	row.Cost:SetJustifyH("RIGHT")
	row.Name = T.Text(row, "Body")
	row.Name:SetPoint("TOPLEFT", row.Icon, "TOPRIGHT", T.space.sm, -1)
	row.Name:SetPoint("RIGHT", row.Cost, "LEFT", -T.space.xs, 0)
	row.Name:SetJustifyH("LEFT")
	row.Name:SetWordWrap(false)
	row.Info = T.Text(row, "SmallText")
	row.Info:SetPoint("BOTTOMLEFT", row.Icon, "BOTTOMRIGHT", T.space.sm, 1)
	row.Info:SetPoint("RIGHT", -T.space.xs, 0)
	row.Info:SetJustifyH("LEFT")
	row:SetScript("OnClick", RowClick)
	row:SetScript("OnEnter", RowEnter)
	row:SetScript("OnLeave", RowLeave)
	return row
end

local function CreatePanel()
	panel = CreateFrame("Frame", "ForeverHubProfessionGuide", ProfessionsFrame)
	panel:SetWidth(WIDTH)
	-- the anchor is set at each refresh (see PlacePanel)
	Skin.Window(panel)
	panel:EnableMouse(true)
	UI.Medallion(panel, "Media/Micro/micro_professions")

	panel.Title = T.Text(panel, "Heading")
	panel.Title:SetPoint("TOPLEFT", MEDAL + T.space.sm, -PAD)
	panel.Title:SetPoint("RIGHT", -(PAD + 24), 0)
	panel.Title:SetJustifyH("LEFT")
	panel.Status = T.Text(panel, "SmallText")
	panel.Status:SetPoint("TOPLEFT", panel.Title, "BOTTOMLEFT", 0, -T.space.xs)
	panel.Status:SetPoint("RIGHT", -PAD, 0)
	panel.Status:SetJustifyH("LEFT")
	panel.Status:SetMaxLines(2)

	local collapse = UI.IconButton(panel, {icon = "minus", size = 20, iconSize = 12, onClick = function()
		settings.guideCollapsed = not settings.guideCollapsed
		Guide:Refresh()
	end})
	collapse:SetPoint("TOPRIGHT", -(PAD - 4), -(PAD - 4))
	panel.Collapse = collapse

	-- gold line between the title and the suggestions (hidden while collapsed)
	panel.Line = Skin.Line(panel, "rimSoft")
	panel.Line:SetPoint("TOPLEFT", ROW_PAD, -(TOP - T.space.xs))
	panel.Line:SetPoint("TOPRIGHT", -ROW_PAD, -(TOP - T.space.xs))

	panel.Rows = {}
	for i = 1, ROWS do
		panel.Rows[i] = CreateRow(i)
	end
	panel.Hint = T.Text(panel, "Small")
	panel.Hint:SetPoint("BOTTOMLEFT", PAD, PAD)
	panel.Hint:SetPoint("RIGHT", -PAD, 0)
	panel.Hint:SetJustifyH("LEFT")
	panel.Hint:SetWordWrap(true)
	panel.Hint:SetText(L.PROF_GUIDE_HINT)
end

local function MissingText(entry)
	local name = Prof:ItemName(entry.missing) or ("item " .. entry.missing)
	return L.PROF_GUIDE_MISSING:format(entry.missingCount, name)
end

-- Beside the window, past anything that sticks out of its right edge (the
-- profession tabs, for instance).
-- Done when the window opens (placed = false), not at every refresh.
local placed = false

-- Right edge of the frames that start near the window's right border, two levels deep.
local function OuterEdge(frame, right, edge, depth)
	for _, child in ipairs({frame:GetChildren()}) do
		if child ~= panel and child:IsShown() then
			local left, childRight = child:GetLeft(), child:GetRight()
			if left and childRight and left > right - 60 and childRight > edge then
				edge = childRight
			end
			if depth < 2 then
				edge = OuterEdge(child, right, edge, depth + 1)
			end
		end
	end
	return edge
end

local function PlacePanel()
	if placed then return end
	local right = ProfessionsFrame:GetRight()
	if not right then return end
	placed = true
	local edge = OuterEdge(ProfessionsFrame, right, right, 1)
	panel:ClearAllPoints()
	panel:SetPoint("TOPLEFT", ProfessionsFrame, "TOPRIGHT", edge - right + 4, -24)
end

-- ForeverUI's professions window (Crafting/) open: the game's is parked under it, and the
-- suggestions and the list button are in ours
local function OursOpen()
	local crafting = F.Crafting
	return crafting and crafting.IsShown and crafting.IsShown() or false
end

function Guide:Refresh()
	local craftingPage = ProfessionsFrame and ProfessionsFrame.CraftingPage
	local onGame = craftingPage and craftingPage:IsVisible() and not OursOpen() and Prof:IsOwnProfessionOpen()
	local show = settings.guide and onGame
	if addButton then
		addButton:SetShown(settings.shopping and onGame and true or false)
	end
	if not show then
		if panel then panel:Hide() end
		return
	end
	if not panel then CreatePanel() end
	PlacePanel()

	local line, name, skill, max = Prof:GetOpenProfession()
	panel.Title:SetText(L.PROF_GUIDE_TITLE:format(name or ""))
	local collapsed = settings.guideCollapsed
	panel.Collapse:SetIcon(collapsed and "plus" or "minus")

	local status = ("%d/%d"):format(skill or 0, max or 0)
	if line and skill and max and max > 0 and skill >= max then
		status = status .. "  " .. T.Paint("warning", L.PROF_GUIDE_TRAIN)
	end

	Collect()
	if #candidates == 0 and not (skill and max and max > 0 and skill >= max) then
		status = status .. "  " .. T.Paint("textMuted", L.PROF_GUIDE_NONE)
	end
	panel.Status:SetText(status)

	local shown = collapsed and 0 or math.min(ROWS, #candidates)
	for i, row in ipairs(panel.Rows) do
		local entry = i <= shown and candidates[i]
		row.entry = entry or nil
		if entry then
			local color = Prof.COLORS[entry.difficulty]
			row.Icon:SetTexture(entry.icon)
			row.Name:SetText(entry.name)
			row.Name:SetTextColor(color[1], color[2], color[3])
			local _, point = Guide:CostTexts(entry)
			row.Cost:SetText(point ~= "" and L.PROF_PRICE_PER_POINT:format(point) or "")
			if entry.crafts > 0 then
				local text = L.PROF_GUIDE_CAN:format(entry.crafts)
				if entry.bags < entry.crafts then
					text = text .. " " .. T.Paint("textMuted", L.PROF_GUIDE_BANK)
				end
				row.Info:SetText(text)
			else
				row.Info:SetText(T.Paint("danger", MissingText(entry)))
			end
			row:Show()
		else
			row:Hide()
		end
	end
	panel.Hint:SetShown(shown > 0)
	panel.Line:SetShown(shown > 0)
	panel:SetHeight(shown > 0 and (TOP + shown * ROW_HEIGHT + HINT) or COLLAPSED)
	panel:Show()
end

function Guide:Update()
	Prof:Schedule("guide", 0.1, function() Guide:Refresh() end)
end


--[[ Add to the shopping list ]]--

local function SelectedRecipe()
	local form = ProfessionsFrame.CraftingPage.SchematicForm
	if form then
		local ok, info = pcall(form.GetRecipeInfo, form)
		if ok and type(info) == "table" and info.recipeID then
			return info.recipeID
		end
		if form.currentRecipeInfo and form.currentRecipeInfo.recipeID then
			return form.currentRecipeInfo.recipeID
		end
	end
	return selectedRecipe
end

local function Quantity()
	local box = ProfessionsFrame.CraftingPage.CreateMultipleInputBox
	local ok, value = pcall(function() return box:GetValue() end)
	value = ok and tonumber(value)
	return value and value > 0 and math.floor(value) or 1
end

local function CreateAddButton()
	local page = ProfessionsFrame.CraftingPage
	addButton = F.UI.Button(page, {text = L.PROF_ADD_LIST, width = 130, onClick = function()
		local recipeID = SelectedRecipe()
		if not recipeID then return end
		if not Prof:GetRecipe(recipeID) then
			Prof:Scan()
		end
		ns.Shopping:Add(recipeID, Quantity())
	end})
	-- inside the recipe details, bottom left (the line of "Track recipe")
	local form = page.SchematicForm
	if form then
		addButton:SetPoint("BOTTOMLEFT", form, "BOTTOMLEFT", 14, 14)
	else
		addButton:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", -320, 40)
	end
	F.UI.AttachTooltip(addButton, {L.PROF_ADD_LIST, L.PROF_ADD_LIST_TIP}, "ANCHOR_TOP")
	addButton:Hide()
end


--[[ Module ]]--

local function Setup()
	if not ProfessionsFrame or Guide.ready then return end
	Guide.ready = true
	local page = ProfessionsFrame.CraftingPage
	if page then
		CreateAddButton()
		page:HookScript("OnShow", function() Guide:Update() end)
		page:HookScript("OnHide", function() Guide:Update() end)
	end
	ProfessionsFrame:HookScript("OnShow", function()
		placed = false
		Guide:Update()
	end)
	if EventRegistry and EventRegistry.RegisterCallback then
		pcall(EventRegistry.RegisterCallback, EventRegistry, "ProfessionsRecipeListMixin.Event.OnRecipeSelected", function(_, info)
			selectedRecipe = type(info) == "table" and info.recipeID or nil
		end, Guide)
	end
	Guide:Update()
end

function Guide:OnInitialize()
	settings = ns.db.professions
end

function Guide:OnLogin()
	if C_AddOns.IsAddOnLoaded("Blizzard_Professions") then
		Setup()
	else
		ns:RegisterEvent("ADDON_LOADED", function(_, name)
			if name == "Blizzard_Professions" then
				Setup()
			end
		end)
	end
	Prof:On("RecipesChanged", function() Guide:Update() end)
	Prof:On("Closed", function() if panel then panel:Hide() end end)
	ns:RegisterEvent("BAG_UPDATE_DELAYED", function()
		if panel and panel:IsShown() then Guide:Update() end
	end)
end
