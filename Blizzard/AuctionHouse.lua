--[[
	ForeverUI - AuctionHouse: the auction house window in our look (see Blizzard/Core.lua for the rules)

	One window like ours (Blizzard/Window.lua): dark body, thin gold rim, a line under the title,
	our close button; the auctioneer's portrait as a medallion in the top left corner
	(Kit.Medallion); the three tabs (Buy, Sell, Auctions) as side bookmarks with our icons
	(Kit.SideTabs, the name in a tooltip).
	  * every pane (categories, results, the item's header, the buy and sell panes, the lists of
	    the Auctions tab) on our dark card, our scroll bars
	  * the search bar: the search box in our box (Kit.SearchBox), the filter, search and
	    favourites buttons in our boxes
	  * the categories as our rows: a category on a raised box, its sub-categories indented, the
	    selected one cyan, our row hover
	  * each result row in our row box: our hover (the game's own highlight followed: it lights
	    rows that do not take clicks too), the selected one cyan; the column headers in our boxes,
	    the sort arrow our chevron; the small item icons cropped, without the game's ring
	  * the item's header (buy, sell, Auctions): our box, the item in our box with its quality
	    colour (square: the game's round mask taken off), its name in our font
	  * the inputs (quantity, gold / silver / copper, bid) in our input boxes, the duration in our
	    dropdown, every button in our button box, the buyout check box ours
	  * the Auctions tab's own two tabs (Auctions, Bids) in our boxes, the selected one cyan
	  * the purchase dialog on our box; the money box at the bottom dark
	What everything does stays the game's; the game's small icons on its buttons (refresh,
	favourite star, clear filters) stay.

	What this client's code is (Blizzard_AuctionHouseUI, load on demand; Camelot loads the
	Mainline family: Shared/*, Mainline/*):
	  * AuctionHouseFrame (PortraitFrameTemplate, 800 x 538: NineSlice, PortraitContainer
	    (SetPortraitToUnit "npc" on show), Bg, TopTileStreaks, TitleContainer (SetTitle by tab),
	    CloseButton); MoneyFrameInset (InsetFrameTemplate) and MoneyFrameBorder
	    (ThinGoldEdgeTemplate, a frame-art texture); BuyTab / SellTab / AuctionsTab
	    (AuctionHouseFrameDisplayModeTabTemplate < PanelTabButtonTemplate, under the window by XML
	    anchors; OnShow resizes them through PanelTemplates_TabResize); the selected tab comes
	    from SetDisplayMode (PanelTemplates_SetTab: followed on the frame)
	  * the panes inherit AuctionHouseBackgroundTemplate: Background (an atlas) and NineSlice (an
	    inset, set in OnLoad, 19 under the top on a list: its headers above it). CategoriesList
	    (ScrollBox of AuctionCategoryButtonTemplate: NormalTexture (its alpha set on each setup),
	    Lines, HighlightTexture (shown on enter), SelectedTexture (shown when selected), Text;
	    each filled by the global AuctionHouseFilterButton_SetUp: followed)
	  * the item lists (AuctionHouseItemListTemplate: HeaderContainer (header buttons from a pool,
	    AuctionHouseTableHeaderStringTemplate < ColumnDisplayButtonShortTemplate: Left / Middle /
	    Right, highlight, Arrow (SetTexCoord / SetShown)), ScrollBox of
	    AuctionHouseItemListLineTemplate (NormalTexture: a stripe atlas, or held at alpha 0 by the
	    game; HighlightTexture (OVERLAY, shown and hidden by OnLineEnter / Leave); SelectedHighlight
	    (shown with an alpha by the list)); cells from the table builder's pools: the item one has
	    Icon and IconBorder (its alpha set on the Auctions list); RefreshFrame (RefreshButton:
	    SquareIconButtonTemplate, TotalQuantity); the headers are laid out in RefreshScrollFrame
	    (followed on each list)
	  * SearchBar: FavoritesSearchButton (SquareIconButtonTemplate), SearchBox (SearchBoxTemplate),
	    FilterButton (WowStyle1FilterDropdownTemplate), SearchButton (UIPanelButtonTemplate)
	  * ItemBuyFrame (BackButton, ItemDisplay, ItemList, BidFrame (BidAmount:
	    MoneyInputFrameTemplate, the name BidAmount shared by two frames; BidButton), BuyoutFrame),
	    CommoditiesBuyFrame (BackButton, BuyDisplay (ItemDisplay, QuantityInput, BuyButton),
	    ItemList); the item displays: AuctionHouseItemDisplayTemplate (a round item button:
	    CircleMask, IconBorder through SetItemButtonQuality) or the sell frame's interactable one
	    (GiantItemButtonTemplate: EmptyBackground, IconMask), an unnamed header art texture
	  * ItemSellFrame / CommoditiesSellFrame (AuctionHouseSellFrameTemplate: the Create Auction tab
	    art (three textures) and label, ItemDisplay, QuantityInput (InputBox: LargeInputBoxTemplate;
	    MaxButton), PriceInput / SecondaryPriceInput (MoneyInputFrame: LargeMoneyInputFrameTemplate:
	    GoldBox / SilverBox / CopperBox), Duration.Dropdown (WowStyle1DropdownTemplate), PostButton,
	    BuyoutModeCheckButton (UICheckButtonTemplate)); ItemSellList, CommoditiesSellList
	  * AuctionsFrame: AuctionsTab / BidsTab (PanelTopTabButtonTemplate; SetTab: followed),
	    SummaryList (ScrollBox of AuctionHouseAuctionsSummaryLineTemplate: Icon, IconBorder,
	    SelectedHighlight (SetShown), a HighlightTexture), ItemDisplay, AllAuctionsList, BidsList,
	    ItemList, CommoditiesList, CancelAuctionButton, BidFrame, BuyoutFrame
	  * BuyDialog (Border: DialogBorderDarkTemplate; BuyNowButton, CancelButton, OkayButton)

	Taint: as every skin, only looks: our textures are made on the game's frames but kept in
	Kit.parts and this file's weak tables; art is faded with alpha 0 (held by a hook on SetAlpha
	where the game sets it: the rows' SelectedHighlight, the item cells' IconBorder; set again
	after each category setup for the category's NormalTexture); the icons' masks are taken off and
	the sort arrow given our chevron (the game only sets their coordinates and shown state). Hooks
	are hooksecurefunc only: AuctionHouseFilterButton_SetUp, the frame's SetDisplayMode, the
	Auctions frame's SetTab, each item list's RefreshScrollFrame, each scroll box's Update (Kit),
	the shown state of the rows' highlights. Geometry: only the side tabs' (plain buttons, Kit.
	SideTabs), the sort arrows' size and the bid frames' coins and button (MakeRoomForCoins). The first pass waits for the end of combat.
--]]

local _, F = ...
local T = F.Theme
local Kit = F.SkinKit
local IsFrame, Fade, FadeRegions, Sliced = Kit.IsFrame, Kit.Fade, Kit.FadeRegions, Kit.Sliced

F.AddStrings({
	OPT_SKIN_AUCTION = "Auction house window in ForeverUI's look",
	OPT_SKIN_AUCTION_TIP = "The auction house window (buy, sell, your auctions and bids) like ForeverUI's windows: dark body, the tabs as side bookmarks, each pane on our card, the categories and results in our rows, our inputs, buttons and scroll bars.",
}, {
	OPT_SKIN_AUCTION = "Casa de leilões no visual do ForeverUI",
	OPT_SKIN_AUCTION_TIP = "A janela da casa de leilões (comprar, vender, seus leilões e lances) como as janelas do ForeverUI: fundo escuro, as abas como marcadores laterais, cada painel no nosso cartão, as categorias e resultados nas nossas linhas, nossas caixas de entrada, botões e barras de rolagem.",
})

local Auction = {}
local parts = Kit.parts
local window -- AuctionHouseFrame
local dressed = false
local paintTabs -- Kit.SideTabs' painter
local lists = setmetatable({}, {__mode = "k"}) -- the item lists dressed

local TITLE_H = 22 -- the title bar (the search bar starts 29 down)
local ROW_GAP = 1 -- a row's box: 1 in from its top and bottom (2 px between two boxes)
local SQUARE = 24 -- our box on the square icon buttons (32 x 32)
local ARROW = 10 -- our chevron as a header's sort arrow
-- the Auctions tab's own tabs: our box TAB_PAD above and below the tab's text (the game moves the
-- text between the selected and the other state: the box goes with it), TAB_IN in from the sides
local TAB_PAD, TAB_IN = 6, 4
-- the large inputs (LargeInputBoxTemplate, 33 high, the text 5 px over the bottom inset): our box
-- INPUT_H high, INPUT_LIFT up, so it lines up with the 22-high buttons beside it (Max: +2)
local INPUT_H, INPUT_LIFT = 22, 2
local CHECK_MARK = 12 -- our check mark in the buyout check box
-- a category's box in from the button's left edge, by the game's kind of row
local INDENT = {category = 0, subCategory = 10, subSubCategory = 20}
-- the tabs' icons in their order (Buy, Sell, Auctions; temp/prompts/icons/54-auction-icons.md)
local TAB_ICONS = {"auction_buy", "auction_sell", "auction_auctions"}


--[[ Pieces ]]--

-- Our card on frame over region's rect (default the frame's).
local function Card(frame, region, fillColor, rimColor)
	local fill = Sliced(frame, "fill", "BACKGROUND", -8, fillColor or "surface")
	fill:SetAllPoints(region or frame)
	local rim = Sliced(frame, "rim", "BORDER", -8, rimColor or "edge")
	rim:SetAllPoints(fill)
	return fill, rim
end

-- A pane of AuctionHouseBackgroundTemplate: its art faded, our card where its nine-slice was
-- (a list's starts under its headers, as the game's).
local function Panel(frame, fillColor, rimColor)
	if not IsFrame(frame) or parts[frame] then return end
	Fade(frame.Background)
	local slice = frame.NineSlice
	Fade(slice)
	parts[frame] = Card(frame, IsFrame(slice) and slice or frame, fillColor, rimColor)
end

local Follow = Kit.FollowShown -- fn(shown) after each change of a texture's shown state

-- A square icon button (refresh, favourites): its state art faded, our square box (its icon,
-- the game's, stays).
local function DressSquare(button)
	if not IsFrame(button) or parts[button] then return end
	Fade(button:GetNormalTexture())
	Fade(button:GetPushedTexture())
	Fade(button:GetDisabledTexture())
	Fade(button:GetHighlightTexture())
	parts[button] = Kit.ButtonBox(button, nil, nil, SQUARE)
end

-- A MoneyInputFrameTemplate (BidAmount) or LargeMoneyInputFrameTemplate: each coin's box ours.
local function DressMoneyInput(frame)
	if not IsFrame(frame) then return end
	for _, key in ipairs({"gold", "silver", "copper"}) do F.Call(Kit.InputBox, frame[key]) end
	for _, key in ipairs({"GoldBox", "SilverBox", "CopperBox"}) do
		F.Call(Kit.InputBox, frame[key], INPUT_H, INPUT_LIFT)
	end
end

-- A check box: our box (Kit.Check), its check mark (a file art, yellow, twice the box) our check in
-- the accent, centred.
local function DressCheck(button)
	if not IsFrame(button) or parts[button] then return end
	Kit.Check(button)
	for _, mark in ipairs({button:GetCheckedTexture(), button:GetDisabledCheckedTexture()}) do
		if IsFrame(mark) then
			mark:SetTexture(T.Texture("check"))
			mark:ClearAllPoints()
			mark:SetPoint("CENTER")
			mark:SetSize(CHECK_MARK, CHECK_MARK)
			mark:SetVertexColor(T.RGBA("accent"))
		end
	end
end

-- An item display (the buy, sell and Auctions headers): its art faded, our box, the item square
-- in our box with its quality colour (Kit.ItemButton follows SetItemButtonQuality), the name in
-- our font (its colour stays the game's: the quality).
local function DressItemDisplay(display)
	if not IsFrame(display) or parts[display] then return end
	FadeRegions(display) -- the background and the header frame art
	Fade(display.NineSlice)
	parts[display] = Card(display, IsFrame(display.NineSlice) and display.NineSlice or display, "control", "rimSoft")
	local button = display.ItemButton
	if IsFrame(button) then
		local icon = button.Icon
		for _, key in ipairs({"CircleMask", "IconMask"}) do
			local mask = button[key]
			if IsFrame(icon) and IsFrame(mask) and icon.RemoveMaskTexture then icon:RemoveMaskTexture(mask) end
		end
		Fade(button.EmptyBackground) -- (an empty slot: our box stays, empty)
		Kit.ItemButton(button, 2)
		Fade(button:GetHighlightTexture()) -- (a round ring: our box's gold rim lights instead)
	end
	Kit.Font(display.Name, "Heading", nil, true)
end

-- The bid frame (AuctionHouseBidFrameTemplate): BidAmount (MoneyInputFrameTemplate, 176 wide)
-- at its LEFT, BidButton at BidAmount's RIGHT. The template's three coin boxes take 186 (70 +
-- 10 + 48 + 10 + 48): the copper box ran 10 under the button (the game's thin art hid it, our
-- box did not). The coins moved BID_SHIFT left and the button BID_SHIFT right of BidAmount's
-- edge, so the button stays where it was and the copper box ends 6 before it. Anchors only,
-- set once out of combat (plain frames the game anchors in its XML and never again).
local BID_SHIFT = 16
local roomMade = setmetatable({}, {__mode = "k"}) -- (once per frame: a second shift would add up)

local function MakeRoomForCoins(frame)
	local amount, button = frame.BidAmount, frame.BidButton
	if roomMade[frame] or InCombatLockdown() or not (IsFrame(amount) and IsFrame(button))
		or amount:IsProtected() or button:IsProtected() then return end
	roomMade[frame] = true
	local point, relative, relativePoint, x, y = amount:GetPoint(1)
	if not point then return end
	amount:SetPoint(point, relative, relativePoint, (x or 0) - BID_SHIFT, y or 0)
	button:ClearAllPoints()
	button:SetPoint("LEFT", amount, "RIGHT", BID_SHIFT, 0)
end

local function DressBidFrame(frame)
	if not IsFrame(frame) then return end
	DressMoneyInput(frame.BidAmount)
	Kit.PanelButton(frame.BidButton)
	F.Call(MakeRoomForCoins, frame)
end

local function DressBuyoutFrame(frame)
	if IsFrame(frame) then Kit.PanelButton(frame.BuyoutButton) end
end


--[[ Rows ]]--

-- A list row (a result line, a summary line): its art faded, our row box, the selected one cyan
-- (the game's SelectedHighlight held at alpha 0 and followed), our hover: on the HIGHLIGHT layer
-- when the highlight is the button's own, else following the game's (shown by OnLineEnter /
-- Leave, also on rows that take no clicks).
local function DressLine(line)
	if parts[line] then return end
	if not line:IsObjectType("Button") then
		parts[line] = true
		return
	end
	local normal = line:GetNormalTexture()
	Fade(normal) -- (the stripe: its atlas swapped, the alpha holds)
	local fill = Sliced(line, "fill", "BACKGROUND", -8, "surface")
	fill:SetPoint("TOPLEFT", line, "TOPLEFT", 0, -ROW_GAP)
	fill:SetPoint("BOTTOMRIGHT", line, "BOTTOMRIGHT", 0, ROW_GAP)
	local rim = Sliced(line, "rim", "BORDER", -8, "edge")
	rim:SetAllPoints(fill)
	local wash = Sliced(line, "fill", "BACKGROUND", -7, "accentSoft")
	wash:SetAllPoints(fill)
	wash:Hide()
	local selected = line.SelectedHighlight
	if IsFrame(selected) then
		Kit.Hold(selected) -- (the list sets its alpha with each pass)
		Follow(selected, function(shown)
			wash:SetShown(shown)
			rim:SetVertexColor(T.RGBA(shown and "accent" or "edge"))
		end)
		wash:SetShown(selected:IsShown())
		rim:SetVertexColor(T.RGBA(selected:IsShown() and "accent" or "edge"))
	end
	local highlight = line.HighlightTexture
	if IsFrame(highlight) and highlight ~= line:GetHighlightTexture() then
		Fade(highlight)
		local hoverWash = Sliced(line, "fill", "BACKGROUND", -6, "goldSoft")
		hoverWash:SetAllPoints(fill)
		local hoverRim = Sliced(line, "rim", "BORDER", -6, "rimStrong")
		hoverRim:SetAllPoints(fill)
		local function Hover(shown)
			hoverWash:SetShown(shown)
			hoverRim:SetShown(shown)
		end
		Follow(highlight, Hover)
		Hover(highlight:IsShown())
	else
		Fade(line:GetHighlightTexture())
		Kit.RowHover(line, fill)
	end
	-- a summary line's own icon
	if IsFrame(line.Icon) and IsFrame(line.IconBorder) then
		line.Icon:SetTexCoord(Kit.CROP, 1 - Kit.CROP, Kit.CROP, 1 - Kit.CROP)
		Fade(line.IconBorder)
	end
	parts[line] = fill
end

-- The cells of a row (from the table builder's pools, made again as the columns change): the
-- item's small icon cropped, its ring held at alpha 0 (the Auctions list sets it).
local function DressCells(line)
	if not line.GetChildren then return end
	for _, cell in ipairs({line:GetChildren()}) do
		if not parts[cell] and IsFrame(cell.Icon) and IsFrame(cell.IconBorder) then
			parts[cell] = true
			cell.Icon:SetTexCoord(Kit.CROP, 1 - Kit.CROP, Kit.CROP, 1 - Kit.CROP)
			Kit.Hold(cell.IconBorder)
		end
	end
end

local function EachLine(line)
	DressLine(line)
	DressCells(line)
end

-- A column header: its art faded, our box, the sort arrow our chevron (the game flips it with
-- SetTexCoord and shows it on the sorted column).
local function DressHeader(header)
	if parts[header] then return end
	Fade(header.Left)
	Fade(header.Middle)
	Fade(header.Right)
	Fade(header:GetHighlightTexture())
	parts[header] = Kit.ButtonBox(header, "surface", "edge")
	local arrow = header.Arrow
	if IsFrame(arrow) and arrow:IsObjectType("Texture") then
		arrow:SetTexture(T.Texture("chevron"))
		arrow:SetSize(ARROW, ARROW)
		arrow:SetVertexColor(T.RGBA("text"))
	end
	Kit.Font(header.Text or header:GetFontString(), "Small", nil, true)
end

local function DressHeaders(list)
	local container = list.HeaderContainer
	if not IsFrame(container) then return end
	for _, header in ipairs({container:GetChildren()}) do
		if IsFrame(header) and header:IsObjectType("Button") then F.Call(DressHeader, header) end
	end
end

-- An item list (AuctionHouseItemListTemplate kin): its card, scroll bar, refresh button, rows
-- (now and after each Update) and headers (after each RefreshScrollFrame, which lays them out).
local function DressList(list)
	if not IsFrame(list) or lists[list] then return end
	lists[list] = true
	Panel(list)
	F.Call(Kit.ScrollBar, list.ScrollBar)
	local refresh = list.RefreshFrame
	if IsFrame(refresh) then
		F.Call(DressSquare, refresh.RefreshButton)
		Kit.Font(refresh.TotalQuantity, "Small", nil, true)
	end
	Kit.Font(list.ResultsText, "Body", "textMuted", true)
	Kit.EachElement(list.ScrollBox, EachLine)
	if type(list.RefreshScrollFrame) == "function" then
		hooksecurefunc(list, "RefreshScrollFrame", function() F.Call(DressHeaders, list) end)
	end
	DressHeaders(list)
end


--[[ Categories ]]--

local function DressCategory(button)
	if parts[button] then return end
	Fade(button.Lines)
	Fade(button.HighlightTexture)
	Fade(button.SelectedTexture) -- (its shown state read in PaintCategory)
	local fill = Sliced(button, "fill", "BACKGROUND", -8, "surface")
	local wash = Sliced(button, "fill", "BACKGROUND", -7, "accentSoft")
	wash:SetAllPoints(fill)
	wash:Hide()
	local rim = Sliced(button, "rim", "BORDER", -8, "edge")
	rim:SetAllPoints(fill)
	Kit.RowHover(button, fill)
	parts[button] = {fill = fill, wash = wash, rim = rim}
end

-- After each AuctionHouseFilterButton_SetUp: the stripe art faded again (the setup sets its
-- alpha), the box indented by the row's kind, raised for a category, cyan when selected.
local function PaintCategory(button, info)
	local refs = parts[button]
	if type(refs) ~= "table" then return end
	Fade(button.NormalTexture)
	local kind = type(info) == "table" and info.type or "category"
	refs.fill:ClearAllPoints()
	refs.fill:SetPoint("TOPLEFT", button, "TOPLEFT", INDENT[kind] or 0, -ROW_GAP)
	refs.fill:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 0, ROW_GAP)
	refs.fill:SetVertexColor(T.RGBA(kind == "category" and "raised" or "surface"))
	local selected = IsFrame(button.SelectedTexture) and button.SelectedTexture:IsShown() and true or false
	refs.wash:SetShown(selected)
	refs.rim:SetVertexColor(T.RGBA(selected and "accent" or (kind == "category" and "rimSoft" or "edge")))
end

local function AfterCategorySetUp(button, info)
	if not IsFrame(button) then return end
	DressCategory(button)
	PaintCategory(button, info)
end


--[[ Panes ]]--

local function DressSearchBar(bar)
	if not IsFrame(bar) then return end
	F.Call(DressSquare, bar.FavoritesSearchButton)
	F.Call(Kit.SearchBox, bar.SearchBox, 22, true)
	F.Call(Kit.FilterDropdown, bar.FilterButton)
	F.Call(Kit.PanelButton, bar.SearchButton)
end

local function DressCategories(list)
	if not IsFrame(list) then return end
	Panel(list)
	F.Call(Kit.ScrollBar, list.ScrollBar)
	if type(_G.AuctionHouseFilterButton_SetUp) == "function" then
		hooksecurefunc("AuctionHouseFilterButton_SetUp", function(button, info)
			F.Call(AfterCategorySetUp, button, info)
		end)
	end
end

-- A quantity input (AuctionHouseAlignedQuantityInputFrameTemplate): its box and Max button.
local function DressQuantity(frame)
	if not IsFrame(frame) then return end
	F.Call(Kit.InputBox, frame.InputBox, INPUT_H, INPUT_LIFT)
	F.Call(Kit.PanelButton, frame.MaxButton)
end

local function DressSellFrame(frame)
	if not IsFrame(frame) then return end
	Panel(frame)
	Fade(frame.CreateAuctionTabLeft)
	Fade(frame.CreateAuctionTabMiddle)
	Fade(frame.CreateAuctionTabRight)
	Kit.Font(frame.CreateAuctionLabel, "Small", "title", true)
	F.Call(DressItemDisplay, frame.ItemDisplay)
	DressQuantity(frame.QuantityInput)
	for _, key in ipairs({"PriceInput", "SecondaryPriceInput"}) do
		local input = frame[key]
		if IsFrame(input) then DressMoneyInput(input.MoneyInputFrame) end
	end
	if IsFrame(frame.Duration) then F.Call(Kit.Dropdown, frame.Duration.Dropdown) end
	F.Call(Kit.PanelButton, frame.PostButton)
	F.Call(DressCheck, frame.BuyoutModeCheckButton)
end

local function DressBuyFrames()
	local item = window.ItemBuyFrame
	if IsFrame(item) then
		F.Call(Kit.PanelButton, item.BackButton)
		F.Call(DressItemDisplay, item.ItemDisplay)
		F.Call(DressList, item.ItemList)
		F.Call(DressBidFrame, item.BidFrame)
		F.Call(DressBuyoutFrame, item.BuyoutFrame)
	end
	local commodities = window.CommoditiesBuyFrame
	if IsFrame(commodities) then
		F.Call(Kit.PanelButton, commodities.BackButton)
		local display = commodities.BuyDisplay
		if IsFrame(display) then
			Panel(display)
			F.Call(DressItemDisplay, display.ItemDisplay)
			DressQuantity(display.QuantityInput)
			F.Call(Kit.PanelButton, display.BuyButton)
		end
		F.Call(DressList, commodities.ItemList)
	end
end

-- the Auctions frame's own tabs (Auctions, Bids): the selected one cyan
local topTabs = {}
local function PaintTopTabs(frame)
	local selected = frame.selectedTab -- (PanelTemplates_SetTab's, read only)
	for _, tab in ipairs(topTabs) do
		local refs = parts[tab]
		if type(refs) == "table" then
			local on = selected == tab:GetID()
			refs.fill:SetVertexColor(T.RGBA(on and "hover" or "raised"))
			refs.rim:SetVertexColor(T.RGBA(on and "accent" or "rimSoft"))
		end
	end
end

local function DressTopTab(tab)
	if not IsFrame(tab) or parts[tab] then return end
	FadeRegions(tab) -- the tab art (shown and hidden with the selection), its highlight
	local fill = Sliced(tab, "fill", "BACKGROUND", -8, "raised")
	local text = tab.Text or tab:GetFontString()
	if IsFrame(text) then
		-- (centred on the text, which the game moves up and down with the state: the box goes
		-- with it; as wide as the tab, again when the game resizes it)
		fill:SetPoint("TOP", text, "TOP", 0, TAB_PAD)
		fill:SetPoint("BOTTOM", text, "BOTTOM", 0, -TAB_PAD)
		local function Width() fill:SetWidth(math.max(1, (tab:GetWidth() or 0) - 2 * TAB_IN)) end
		Width()
		tab:HookScript("OnSizeChanged", Width)
	else
		fill:SetPoint("LEFT", tab, "LEFT", TAB_IN, 0)
		fill:SetPoint("RIGHT", tab, "RIGHT", -TAB_IN, 0)
		fill:SetHeight(2 * TAB_PAD + 12)
	end
	local rim = Sliced(tab, "rim", "BORDER", -8, "rimSoft")
	rim:SetAllPoints(fill)
	Sliced(tab, "rim", "HIGHLIGHT", 0, "rimStrong"):SetAllPoints(fill)
	parts[tab] = {fill = fill, rim = rim}
	topTabs[#topTabs + 1] = tab
end

local function DressAuctionsFrame(frame)
	if not IsFrame(frame) then return end
	F.Call(DressTopTab, frame.AuctionsTab)
	F.Call(DressTopTab, frame.BidsTab)
	if type(frame.SetTab) == "function" then
		hooksecurefunc(frame, "SetTab", function() F.Call(PaintTopTabs, frame) end)
	end
	PaintTopTabs(frame)
	local summary = frame.SummaryList
	if IsFrame(summary) then
		Panel(summary)
		F.Call(Kit.ScrollBar, summary.ScrollBar)
		Kit.EachElement(summary.ScrollBox, EachLine)
	end
	F.Call(DressItemDisplay, frame.ItemDisplay)
	for _, key in ipairs({"AllAuctionsList", "BidsList", "ItemList", "CommoditiesList"}) do
		F.Call(DressList, frame[key])
	end
	F.Call(Kit.PanelButton, frame.CancelAuctionButton)
	F.Call(DressBidFrame, frame.BidFrame)
	F.Call(DressBuyoutFrame, frame.BuyoutFrame)
end

local function DressDialog(dialog)
	if not IsFrame(dialog) or parts[dialog] then return end
	Fade(dialog.Border)
	parts[dialog] = Card(dialog, dialog, "window", "rim")
	for _, key in ipairs({"BuyNowButton", "CancelButton", "OkayButton"}) do F.Call(Kit.PanelButton, dialog[key]) end
end


--[[ Window ]]--

local function DressFrame()
	Kit.Body(window, TITLE_H)
	Fade(window.NineSlice)
	FadeRegions(window) -- Bg, TopTileStreaks
	F.Call(Kit.Medallion, window)
	Kit.Title(window)
	Kit.TitleButton(window.CloseButton, Kit.TITLE_RIGHT, "close")
	F.Call(Kit.MoneyBox, window.MoneyFrameInset, window.MoneyFrameBorder)
end

local function AfterDisplayMode()
	if paintTabs then paintTabs(window.selectedTab) end -- (PanelTemplates_SetTab's, read only)
end


--[[ Setup ]]--

local function Setup()
	if dressed then return end
	window = _G.AuctionHouseFrame
	-- not the frames we know: nothing is touched
	if not (IsFrame(window) and IsFrame(window.BuyTab) and IsFrame(window.CategoriesList)
		and type(window.SetDisplayMode) == "function") then
		return
	end
	if Kit.MustWait(window) then -- (only a protected window waits out combat: Kit.MustWait)
		F:RegisterEventOnce("PLAYER_REGEN_ENABLED", function() F.Call(Setup) end)
		return
	end
	dressed = true

	-- (each part on its own: one that fails leaves the others dressed)
	F.Call(DressFrame)
	paintTabs = F.Call(Kit.SideTabs, window, {window.BuyTab, window.SellTab, window.AuctionsTab}, TAB_ICONS)
	F.Call(DressSearchBar, window.SearchBar)
	F.Call(DressCategories, window.CategoriesList)
	if IsFrame(window.BrowseResultsFrame) then F.Call(DressList, window.BrowseResultsFrame.ItemList) end
	F.Call(DressBuyFrames)
	F.Call(DressSellFrame, window.ItemSellFrame)
	F.Call(DressSellFrame, window.CommoditiesSellFrame)
	F.Call(DressList, window.ItemSellList)
	F.Call(DressList, window.CommoditiesSellList)
	F.Call(DressAuctionsFrame, window.AuctionsFrame)
	F.Call(DressDialog, window.BuyDialog)
	hooksecurefunc(window, "SetDisplayMode", function() F.Call(AfterDisplayMode) end)
	F.Call(AfterDisplayMode)
end

function Auction.Apply()
	Kit.WhenLoaded("Blizzard_AuctionHouseUI", function() F.Call(Setup) end)
end

F.Skins:Register("auction", Auction)
