--[[
	ForeverUI - Merchant: the vendor window in our look (see Blizzard/Core.lua for the rules)

	One window like ours (Blizzard/Window.lua): dark body, thin gold rim, a line under the title,
	our close button; the vendor's portrait as a medallion in the top left corner (Kit.Medallion;
	on the buyback tab, where the game puts its own buyback picture, our painted merchant_buyback
	icon); the two tabs (Merchant, Buyback) as side bookmarks with our icons (Kit.SideTabs).
	  * each item (10 on a page, 12 on the buyback tab) in a dark row box, the item in our box
	    with the rim in its quality colour (Kit.ItemButton), our row hover anywhere on the row; a
	    red wash on an item the game marks as one the character cannot use or buy (it tints the
	    icon red), an empty place a dimmer box
	  * the page arrows in square boxes with our chevrons, the page number muted, a thin line over
	    the bottom band where the game's band art was (merchant tab only, as that art)
	  * the repair, repair-one, guild repair and sell-junk buttons in our button boxes with our
	    painted icons (greyed while the game greys its own)
	  * the last item sold (buyback) in a row box like the others; the money and currency boxes
	    dark; the filter dropdown in our box
	Roomier than the game's (WIDTH x HEIGHT): wider rows (a name on one line), more air between
	them, the buyback item on the right of the bottom band, the page arrows at the window's edges.
	What everything does stays the game's.

	What this client's code is (Blizzard_UIPanels_Game, Mainline/MerchantFrame.xml / .lua, loaded
	at startup):
	  * MerchantFrame (ButtonFrameTemplate, 336 x 444: NineSlice, PortraitContainer.portrait
	    (SetPortraitToUnit "npc" on the merchant tab, SetPortraitToAsset of the buyback icon on
	    the other), Bg, TopTileStreaks, TitleContainer.TitleText (SetTitle), CloseButton, Inset).
	    Its own textures: MerchantFramePortrait (never set), BuybackBG (a white 0.2 wash shown on
	    the buyback tab), MerchantFrameBottomLeftBorder (the bottom band, shown on the merchant
	    tab); MerchantPageText
	  * MerchantItem1..12 (MerchantItemTemplate, 153 x 44, two columns 12 apart, rows 8 apart (15
	    on the buyback tab): SlotTexture, $parentNameFrame, Name (coloured by quality,
	    MerchantFrameItem_UpdateQuality), ItemButton (IconQuestTexture; SetItemButtonQuality
	    through its mixin), $parentMoneyFrame, $parentAltCurrencyFrame). The game tints the slot
	    and name art (SetItemButtonSlotVertexColor / NameFrameVertexColor: vertex colours only)
	    and the icon (SetItemButtonTextureVertexColor: red for an item the character cannot use
	    or buy, grey when sold out)
	  * MerchantPrevPageButton / NextPageButton (file art, a PREV / NEXT FontString and a
	    background texture each; enabled and shown by MerchantFrame_UpdateMerchantInfo)
	  * MerchantRepairAllButton, MerchantRepairItemButton, MerchantGuildBankRepairButton,
	    MerchantSellAllJunkButton (36 x 36: UI-EmptySlot in BACKGROUND, Icon (an atlas,
	    SetDesaturated with each Enable / Disable), pushed / highlight art; placed and shown by
	    MerchantFrame_UpdateRepairButtons; the repair-one button's highlight locked in repair mode)
	  * MerchantBuyBackItem (115 x 37: SlotTexture, $parentNameFrame (hidden), Name, ItemButton
	    with UndoFrame.Arrow (kept), MoneyFrame)
	  * MerchantMoneyInset / MerchantExtraCurrencyInset (InsetFrameTemplate), MerchantMoneyBg /
	    MerchantExtraCurrencyBg (ThinGoldEdgeTemplate), MerchantMoneyFrame, MerchantToken1..6
	    (made when a vendor takes currencies: left as they are)
	  * MerchantFrameTab1 / 2 (PanelTabButtonTemplate, under the window): each click runs
	    PanelTemplates_SetTab and the global MerchantFrame_Update (followed: it runs on every
	    page, tab and refresh and calls UpdateMerchantInfo or UpdateBuybackInfo)
	  * FilterDropdown (WowStyle1DropdownTemplate)

	Taint: as every skin, only looks: our textures are made on the game's frames but kept in
	Kit.parts and this file's weak table; art is faded with alpha 0 (the game only sets its
	texture, vertex colour or shown state); hooks are hooksecurefunc only (the global
	MerchantFrame_Update, the tool buttons' Icon:SetDesaturated; Kit's SetItemButtonQuality and
	PanelTemplates_TabResize). Geometry (plain frames, none protected): the window's size (never
	set by the game), the portrait's, the tabs', the rows' width and anchors, their names' width,
	the page arrows' and page text's anchors and the buyback item's (all from the XML only), the
	item buttons' click area (hit rect insets, Kit.CoverRect: the whole row answers); the
	odd rows' TOPLEFT is set again by the game on every update (-8 or -15 under the row above):
	ours again after it (Layout.Rows). The first pass waits for the end of combat.
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local Kit = F.SkinKit
local IsFrame, Fade, FadeRegions, Sliced = Kit.IsFrame, Kit.Fade, Kit.FadeRegions, Kit.Sliced

F.AddStrings({
	OPT_SKIN_MERCHANT = "Vendor window in ForeverUI's look",
	OPT_SKIN_MERCHANT_TIP = "The vendor window (buy, buy back, repair) like ForeverUI's windows: dark body, each item in our box with its quality colour, our buttons and icons, the tabs as side bookmarks.",
}, {
	OPT_SKIN_MERCHANT = "Janela do vendedor no visual do ForeverUI",
	OPT_SKIN_MERCHANT_TIP = "A janela do vendedor (comprar, recomprar, consertar) como as janelas do ForeverUI: fundo escuro, cada item na nossa caixa com a cor da qualidade, nossos botões e ícones, as abas como marcadores laterais.",
})

local Merchant = {}
local parts = Kit.parts
local window -- MerchantFrame
local dressed = false
local paintTabs -- Kit.SideTabs' painter
local bandLine -- our line over the bottom band
local tools = setmetatable({}, {__mode = "k"}) -- a tool button's Icon -> our painted icon

local TITLE_H = 22 -- the title bar (the filter starts 30 down, the first item 69)
local ITEMS = 12 -- MerchantItem1..12 (BUYBACK_ITEMS_PER_PAGE)
local WIDTH, HEIGHT = 420, 480 -- the window (the game's: 336 x 444)
-- the rows (the game's: 153 x 44, columns 12 apart, rows 8): ROW_W wide, the first LIST_LEFT /
-- LIST_TOP from the window's corner, columns COL_GAP apart, rows ROW_GAP (each row's box is
-- BOX_OUT past it on every side: 8 / 6 px between two boxes)
local ROW_W, LIST_LEFT, LIST_TOP, COL_GAP, ROW_GAP = 184, 17, -69, 18, 16
local BOX_OUT = 5
local NAME_LEFT = 46 -- a row's name from its left edge (the XML's: right of the slot art, 5 in)
local EMPTY = 0.4 -- an empty place's box: its fill's and rim's alpha, times their colours'
local SQUARE = 24 -- our box on the page arrows (32 x 32)
-- the bottom band, from the window's bottom: the money boxes 4 to 27, the tool buttons 33 to 69
-- (placed by the game), the buyback item BUYBACK_Y up at the right (its box 30 to 77), our line
-- LINE_Y up, the page arrows' centres PAGE_Y up and PAGE_X in from the sides (their boxes 86 to
-- 110; the last row's box ends 122 up)
local LINE_Y, PAGE_Y, PAGE_X = 81, 98, 26
local BUYBACK_W, BUYBACK_NAME_W, BUYBACK_RIGHT, BUYBACK_Y = 125, 80, -17, 35
local TOOL_ICON = 26 -- our painted icon on a 36 x 36 tool button
-- the tabs' icons by id (MerchantFrameTab1 the vendor's goods, 2 the buyback), and the medallion's
-- on the buyback tab
local TAB_ICONS = {"merchant_buy", "merchant_buyback"}
local TOOL_ICONS = {
	MerchantRepairAllButton = "merchant_repair",
	MerchantRepairItemButton = "merchant_repair_one",
	MerchantGuildBankRepairButton = "merchant_repair_guild",
	MerchantSellAllJunkButton = "merchant_junk",
}


--[[ Pieces ]]--

-- An inset of the template (Bg, NineSlice) faded.
local function FadeInset(inset)
	if not IsFrame(inset) then return end
	FadeRegions(inset)
	Fade(inset.NineSlice)
end

-- A money box (ThinGoldEdgeTemplate): its edge faded, our dark box over its rect (its inset
-- faded); both shown and hidden with the game's frames.
local function DressMoneyBox(inset, edge)
	FadeInset(inset)
	if not IsFrame(edge) or parts[edge] then return end
	FadeRegions(edge)
	local fill = Sliced(edge, "fill", "BACKGROUND", -8, "control")
	fill:SetAllPoints(edge)
	Sliced(edge, "rim", "BORDER", -8, "edge"):SetAllPoints(fill)
	parts[edge] = fill
end


--[[ Items ]]--

-- An item's row (MerchantItemN, MerchantBuyBackItem): the slot and name art faded, our row box
-- BOX_OUT past it (a red wash for an item the game tints red, PaintRow), our row hover with the
-- mouse anywhere on the row (the item button's click area grown over the row box: PaintRow), the
-- item in our box, the name in our font (its colour stays the game's: the item's quality).
local function DressRow(row)
	local button = IsFrame(row) and row.ItemButton
	if not IsFrame(button) or parts[row] then return end
	local name = row:GetName()
	Fade(row.SlotTexture)
	Fade(name and _G[name .. "NameFrame"])
	local fill = Sliced(row, "fill", "BACKGROUND", -8, "surface")
	fill:SetPoint("TOPLEFT", row, "TOPLEFT", -BOX_OUT, BOX_OUT)
	fill:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", BOX_OUT, -BOX_OUT)
	local wash = Sliced(row, "fill", "BACKGROUND", -7)
	wash:SetVertexColor(T.RGBA("danger", 0.14))
	wash:SetAllPoints(fill)
	wash:Hide()
	local rim = Sliced(row, "rim", "BORDER", -8, "edge")
	rim:SetAllPoints(fill)
	Kit.RowHover(button, fill)
	Kit.ItemButton(button, 1)
	Kit.Font(row.Name, "Small", nil, true)
	parts[row] = {fill = fill, rim = rim, wash = wash, button = button}
end

-- an icon the game tinted red (SetItemButtonTextureVertexColor 0.9 / 0.5, 0, 0): the character
-- cannot use or buy the item
local function TintedRed(button)
	local icon = button.icon or button.Icon
	if not (IsFrame(icon) and icon.GetVertexColor) then return false end
	local r, g, b = icon:GetVertexColor()
	if type(r) ~= "number" or F.IsSecret(r) or F.IsSecret(g) or F.IsSecret(b) then return false end
	return r > 0.4 and g < 0.1 and b < 0.1
end

-- (a texture's alpha and its vertex colour's alpha are one value: the dimming goes through the
-- colour, or a rim at the token's 0.10 would turn solid white)
local function PaintRow(row)
	local refs = parts[row]
	if type(refs) ~= "table" then return end
	local filled = refs.button:IsShown()
	local fill, edge = T.color.surface, T.color.edge
	local dim = filled and 1 or EMPTY
	refs.fill:SetVertexColor(fill[1], fill[2], fill[3], fill[4] * dim)
	refs.rim:SetVertexColor(edge[1], edge[2], edge[3], edge[4] * dim)
	refs.wash:SetShown(filled and TintedRed(refs.button))
	-- (the whole row takes the mouse: hover, tooltip, buy and drag; again on each update, the
	-- rows move between the tabs and the game scales the buyback item)
	if filled then Kit.CoverRect(refs.button, row, BOX_OUT) end
end

local function EachRow(fn)
	for i = 1, ITEMS do
		local row = _G["MerchantItem" .. i]
		if IsFrame(row) then fn(row) end
	end
end


--[[ Bottom: pages, tools, buyback ]]--

-- A page arrow: our square box and chevron (greyed while disabled), its PREV / NEXT text muted.
local function DressPage(button, direction)
	if not IsFrame(button) or parts[button] then return end
	FadeRegions(button) -- the round background behind the arrow
	Kit.PageButton(button, direction, SQUARE)
	for _, region in ipairs({button:GetRegions()}) do
		if region:IsObjectType("FontString") then Kit.Font(region, "Small", "textMuted") end
	end
end

-- our icon greyed and dimmed with the game's (SetDesaturated with each Enable / Disable)
local function SyncTool(icon)
	local ours = tools[icon]
	if not ours then return end
	local grey = icon:IsDesaturated() and true or false
	ours:SetDesaturated(grey)
	ours:SetAlpha(grey and 0.5 or 1)
end

local function OnToolDesaturated(icon)
	F.Call(SyncTool, icon)
end

-- A tool button (repair, repair one, guild repair, sell junk): its slot, pushed and highlight
-- art faded, our button box over it (its gold rim also lit by LockHighlight in repair mode), our
-- painted icon over the game's (faded).
local function DressTool(button, icon)
	if not IsFrame(button) or parts[button] then return end
	for _, region in ipairs({button:GetRegions()}) do
		if region:IsObjectType("Texture") and region:GetDrawLayer() == "BACKGROUND" then region:SetAlpha(0) end
	end
	Fade(button:GetPushedTexture())
	Fade(button:GetHighlightTexture())
	local fill = Kit.ButtonBox(button)
	parts[button] = fill
	local ours = button:CreateTexture(nil, "ARTWORK")
	ours:SetTexture(F.media .. "Media\\Tabs\\" .. icon)
	ours:SetSize(TOOL_ICON, TOOL_ICON)
	ours:SetPoint("CENTER", fill)
	local game = button.Icon
	if IsFrame(game) and game:IsObjectType("Texture") then
		Fade(game)
		tools[game] = ours
		hooksecurefunc(game, "SetDesaturated", OnToolDesaturated)
		SyncTool(game)
	end
end


--[[ Layout: a roomier window ]]--

local Layout = {}

-- the odd rows under the row above (the game sets their TOPLEFT again on every update)
function Layout.Rows()
	for i = 3, ITEMS, 2 do
		local row, above = _G["MerchantItem" .. i], _G["MerchantItem" .. (i - 2)]
		if IsFrame(row) and IsFrame(above) then row:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -ROW_GAP) end
	end
end

function Layout.Apply()
	window:SetSize(WIDTH, HEIGHT)
	for i = 1, ITEMS do
		local row = _G["MerchantItem" .. i]
		if IsFrame(row) then
			row:SetWidth(ROW_W)
			if IsFrame(row.Name) then row.Name:SetWidth(ROW_W - NAME_LEFT - BOX_OUT) end
			if i == 1 then
				row:ClearAllPoints()
				row:SetPoint("TOPLEFT", window, "TOPLEFT", LIST_LEFT, LIST_TOP)
			elseif i % 2 == 0 then
				local left = _G["MerchantItem" .. (i - 1)]
				if IsFrame(left) then
					row:ClearAllPoints()
					row:SetPoint("TOPLEFT", left, "TOPRIGHT", COL_GAP, 0)
				end
			end
		end
	end
	Layout.Rows()
	local prevButton, nextButton = _G.MerchantPrevPageButton, _G.MerchantNextPageButton
	if IsFrame(prevButton) then
		prevButton:ClearAllPoints()
		prevButton:SetPoint("CENTER", window, "BOTTOMLEFT", PAGE_X, PAGE_Y)
	end
	if IsFrame(nextButton) then
		nextButton:ClearAllPoints()
		nextButton:SetPoint("CENTER", window, "BOTTOMRIGHT", -PAGE_X, PAGE_Y)
	end
	local page = _G.MerchantPageText
	if IsFrame(page) then
		page:ClearAllPoints()
		page:SetPoint("CENTER", window, "BOTTOM", 0, PAGE_Y)
	end
	local buyback = _G.MerchantBuyBackItem
	if IsFrame(buyback) then
		buyback:SetWidth(BUYBACK_W)
		if IsFrame(buyback.Name) then buyback.Name:SetWidth(BUYBACK_NAME_W) end
		buyback:ClearAllPoints()
		buyback:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", BUYBACK_RIGHT, BUYBACK_Y)
	end
end


--[[ Window ]]--

local function DressFrame()
	local body = Kit.Body(window, TITLE_H)
	Fade(window.NineSlice)
	FadeRegions(window) -- Bg, TopTileStreaks, MerchantFramePortrait, BuybackBG, the bottom band
	FadeInset(window.Inset)
	F.Call(Kit.Medallion, window)
	Kit.Title(window)
	Kit.TitleButton(window.CloseButton, Kit.TITLE_RIGHT, "close")
	bandLine = Skin.Line(body, "rimSoft", false, "BORDER")
	bandLine:SetPoint("BOTTOMLEFT", body, "BOTTOMLEFT", T.space.sm, LINE_Y)
	bandLine:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", -T.space.sm, LINE_Y)
end

-- after every MerchantFrame_Update: the tabs, the medallion, the rows, the arrows, the band line
local function AfterUpdate()
	F.Call(Layout.Rows)
	local selected = window.selectedTab -- (PanelTemplates_SetTab's, read only)
	if paintTabs then paintTabs(selected) end
	F.Call(Kit.PaintMedallion, window, selected == 2 and TAB_ICONS[2] or nil)
	EachRow(PaintRow)
	PaintRow(_G.MerchantBuyBackItem)
	Kit.PaintPageButton(_G.MerchantPrevPageButton)
	Kit.PaintPageButton(_G.MerchantNextPageButton)
	if bandLine then bandLine:SetShown(selected ~= 2) end
end


--[[ Setup ]]--

local function Setup()
	if dressed then return end
	window = _G.MerchantFrame
	-- not the frames we know: nothing is touched
	if not (IsFrame(window) and IsFrame(_G.MerchantItem1) and IsFrame(_G.MerchantBuyBackItem)
		and type(_G.MerchantFrame_Update) == "function") then
		return
	end
	if InCombatLockdown() then
		F:RegisterEventOnce("PLAYER_REGEN_ENABLED", function() F.Call(Setup) end)
		return
	end
	dressed = true

	-- (each part on its own: one that fails leaves the others dressed)
	F.Call(DressFrame)
	F.Call(Layout.Apply)
	paintTabs = F.Call(Kit.SideTabs, window, "MerchantFrameTab", TAB_ICONS)
	EachRow(function(row) F.Call(DressRow, row) end)
	F.Call(DressRow, _G.MerchantBuyBackItem)
	F.Call(DressPage, _G.MerchantPrevPageButton, "left")
	F.Call(DressPage, _G.MerchantNextPageButton, "right")
	Kit.Font(_G.MerchantPageText, "Small", "textMuted")
	for name, icon in pairs(TOOL_ICONS) do F.Call(DressTool, _G[name], icon) end
	F.Call(DressMoneyBox, _G.MerchantMoneyInset, _G.MerchantMoneyBg)
	F.Call(DressMoneyBox, _G.MerchantExtraCurrencyInset, _G.MerchantExtraCurrencyBg)
	F.Call(Kit.Dropdown, window.FilterDropdown)
	F.Call(AfterUpdate)
	hooksecurefunc("MerchantFrame_Update", function() F.Call(AfterUpdate) end)
end

function Merchant.Apply()
	Kit.OutOfCombat(Setup)
end

F.Skins:Register("merchant", Merchant)
