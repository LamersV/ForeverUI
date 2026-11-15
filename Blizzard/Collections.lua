--[[
	ForeverUI - Collections: the game's collections window in our look (see Blizzard/Core.lua for the rules)

	One window like ours (Blizzard/Window.lua): dark body, thin gold rim, a line under the title,
	our close button; the portrait as a medallion in the top left corner (our dark disc and gold
	ring around the game's round portrait, as Blizzard/GroupFinder.lua's eye; for the mounts,
	pets, toys, heirlooms and appearances tabs our painted coll_* icon in the ring, the game's
	portrait faded; any other tab keeps the game's picture); the side tabs as one column of
	bookmarks on our body's right edge (Kit.SideTabBox; the selected one cyan; our painted
	icons). Each tab's content:
	  * mounts and pets: the list's rows in our boxes (cyan when selected, a red tint when the
	    game marks one unusable, gold rim under the mouse), their icons in our box (pets: the
	    rim in the quality colour), our scroll bar, the insets and the model panel as our cards,
	    the count, search box, filter and the Mount / Summon buttons in our boxes
	  * toys and heirlooms: the icons in our box, our cards, search, filter, class dropdown and
	    page buttons
	  * appearances: the "Items" / "Sets" top tabs as our boxes (Kit.TabBox), the model cards
	    with our rim (soft gold; red when unusable, neutral when not collected; gold on hover;
	    the models kept), the slot buttons with our small gold ring (cyan when selected) and
	    our painted slot_* icon (Media/Slots) in place of the game's slot art (the weapons'
	    enchant buttons keep theirs), the search box, filter, class and weapon dropdowns and
	    page buttons in our boxes
	What everything does, the models, icons and texts stay the game's; the sets tab's list,
	the mount equipment slot, the fanfare scenes and the help plate button are not dressed.

	What this client's code is (Blizzard_Collections, load on demand; Camelot loads its Shared
	and Mainline files plus Camelot overrides; pets come from Classic/):
	  * CollectionsJournal (PortraitFrameTemplate, 703 x 606, strata HIGH): NineSlice, Bg,
	    TopTileStreaks, PortraitContainer (frame level 400, 1 x 1 at the TOPLEFT; its portrait
	    texture 62 x 62 at -5, 7, masked round by CircleMask 2 in: a 58 px disc; each page sets
	    it with SetPortraitToAsset, never its alpha; nothing moves the container),
	    TitleContainer.TitleText (SetTitle on every tab change), CloseButton
	  * TabContainer (Camelot/Blizzard_CollectionsTabs.xml: 55 wide, TOPLEFT on the window's
	    TOPRIGHT): Tabs = MountsTab, PetsTab, ToysTab, HeirloomsTab, WardrobeTab
	    (LargeSideTabButtonTemplate: Background, Icon (set once by SetupTabs), SelectedTexture,
	    TabGlow, HighlightTexture). CollectionsJournal_SetTab_Internal calls each tab's
	    SetChecked (followed: the bookmarks and the medallion's icon);
	    CollectionsJournal_CheckAndDisplayTabs (every OnShow) shows the
	    valid ones and chains them 2 apart from 60 down: points only, never their size
	  * MountJournal (Mainline): LeftInset / BottomLeftInset / RightInset (InsetFrameTemplate:
	    Bg, NineSlice), searchBox (SearchBoxTemplate), FilterDropdown (WowStyle1FilterDropdown),
	    MountCount (CollectionsCountTemplate), MountDisplay (YesMountsTex / NoMountsTex shown
	    and hidden, ShadowOverlay, InfoButton.Icon, ModelScene.TogglePlayer), a ScrollBox of
	    MountListButtonTemplate rows (background (vertex red when unusable), icon 42 left of the
	    row, iconBorder, selectedTexture, a highlight atlas, DragButton over the icon) filled by
	    the global MountJournal_InitMountButton (followed), ScrollBar (MinimalScrollBar),
	    MountButton (MagicButtonTemplate < UIPanelButtonTemplate: Left / Middle / Right)
	  * PetJournal (Classic): the same pieces (CompanionListButtonTemplate rows: dragButton,
	    iconBorder in the quality colour; PetJournal_InitPetButton, followed), PetCard
	    (PetBackground, ShadowOverlay, PetInfo.icon), SummonButton
	  * ToyBox: iconsFrame (CollectionsBackgroundTemplate < InsetFrameTemplate: BackgroundTile,
	    shadows and the four BGCorner flourishes, all its own textures) holding spellButton1..18
	    (ToySpellButtonTemplate < CollectionsSpellButtonTemplate: a secure CheckButton;
	    iconTexture / iconTextureUncollected, slotFrameCollected / slotFrameUncollected (shown and
	    hidden; IconFadeIn animates the collected frame's alpha), name), searchBox,
	    FilterDropdown, ProgressTracker (a count), PagingFrame (CollectionsPagingFrameTemplate:
	    PrevPageButton / NextPageButton file textures, PageText; its Update enables them:
	    followed)
	  * HeirloomsJournal: iconsFrame, SearchBox, FilterDropdown, ClassDropdown
	    (WowStyle1DropdownTemplate: Background, Arrow atlases set again on each state),
	    PagingFrame; its buttons (HeirloomSpellButtonTemplate) made on demand: dressed after
	    its UpdateButton (followed), out of combat
	  * WardrobeCollectionFrame: ItemsTab / SetsTab (PanelTopTabButtonTemplate: the tab art
	    shown and hidden by PanelTemplates_UpdateTabs, followed; the selected one disabled),
	    SearchBox, FilterButton, ClassDropdown, ItemsCollectionFrame (CollectionsBackgroundTemplate;
	    PagingFrame, WeaponDropdown, SlotsFrame.Buttons made by CreateSlotButtons in OnLoad:
	    WardrobeSlotButtonTemplate / WardrobeSmallSlotButtonTemplate, each with its slot in
	    button.slot ("HEADSLOT" ...; Camelot's OverrideDefaults lists head .. wrist, hands ..
	    feet, mainhand, secondaryhand, ranged) and transmogLocation (the small ones: the second
	    shoulder, an appearance, and the weapons' enchants, illusions), NormalTexture (the
	    slot's round atlas transmog-nav-slot-*: faded and held at alpha 0 where we paint ours),
	    Highlight, SelectedTexture SetShown by SetActiveCategory (followed); never disabled;
	    Models (WardrobeItemsModelTemplate, DressUpModel: a black BACKGROUND, Border atlas set
	    by UpdateItems (followed), a HIGHLIGHT atlas)), SetsCollectionFrame (LeftInset,
	    RightInset, ListContainer.ScrollBar)

	Taint: as every skin, only looks: our textures are made on the game's frames but kept in
	Blizzard/Window.lua's weak table; art is faded with alpha 0 (the game only sets its
	texture, atlas, colour or shown state; the portrait's alpha goes back to 1 on a tab without
	our icon; the slot buttons' art held at 0 by a hook on its SetAlpha); hooks are
	hooksecurefunc only (each side tab's
	SetChecked, MountJournal_InitMountButton, PetJournal_InitPetButton, PanelTemplates_UpdateTabs,
	the SearchBoxTemplate globals, each paging frame's Update, the items frame's
	SetActiveCategory and UpdateItems, HeirloomsJournal.UpdateButton, each scroll box's
	Update); no script or field of the game's is set. Geometry: the side tabs' height
	(Kit.SideTabBox) and the portrait container's scale and place (a plain frame the game never
	moves), once, out of combat; the secure toy and heirloom buttons only get textures and
	fonts. The first pass waits for the end of combat.
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local Kit = F.SkinKit
local IsFrame, Fade, FadeRegions, Sliced, Glyph = Kit.IsFrame, Kit.Fade, Kit.FadeRegions, Kit.Sliced, Kit.Glyph

F.AddStrings({
	OPT_SKIN_COLLECTIONS = "Collections window in ForeverUI's look",
	OPT_SKIN_COLLECTIONS_TIP = "The game's collections window (mounts, pets, toys, heirlooms, appearances) like ForeverUI's windows: dark body, side tabs as bookmarks, the lists, icons, appearance cards, search boxes, filters and page buttons in our boxes. The models and icons stay the game's.",
}, {
	OPT_SKIN_COLLECTIONS = "Janela de coleções no visual do ForeverUI",
	OPT_SKIN_COLLECTIONS_TIP = "A janela de coleções do jogo (montarias, mascotes, brinquedos, heranças, aparências) como as janelas do ForeverUI: fundo escuro, abas laterais como marcadores, as listas, os ícones, os cartões de aparência, as caixas de busca, os filtros e os botões de página nas nossas caixas. Os modelos e os ícones continuam do jogo.",
})

local Collections = {}
local parts = Kit.parts
local window -- CollectionsJournal
local dressed = false

local TITLE_H = 22 -- the title bar (the pages start 60 down)
local ICON_OUTSET = 1 -- the icons' box: the rim hugs the icon
local ROW_GAP = 1 -- a list row's box: 1 in from its top and bottom (the rows touch)
local SEARCH_H = 22 -- the search boxes (20 high)
local PAGE_BUTTON = 24 -- the page buttons' box (as Blizzard/SpellBook.lua's)
-- the top tabs ("Items" / "Sets", 32 high, their text 4-8 under the centre): our box TAB_H
-- high, TAB_INSET in from each side, centred TAB_Y from the tab's centre
local TAB_INSET, TAB_H, TAB_Y = 2, 20, -6
-- the slot buttons' ring (ring.tga's ring is 25 of its 32 px): around the 31 / 25 px buttons
local SLOT_RING, SMALL_RING = 30, 22
-- our painted slot icon: about 80% of the button, centred in the ring
local SLOT_ICON = 0.8
-- the portrait as a medallion (as GroupFinder.lua's eye): its 58 px disc scaled down by
-- PORTRAIT_SCALE, centred MEDAL_X / MEDAL_Y from the window's corner, in our disc and ring of
-- MEDALLION px (dot.tga's disc is 26 of its 32 px); PORTRAIT_CX / CY: the disc's centre from
-- the container's TOPLEFT (unscaled)
local PORTRAIT_SCALE, MEDAL_X, MEDAL_Y, MEDALLION = 0.66, 27, -25, 44
local PORTRAIT_CX, PORTRAIT_CY = 26, -22
-- our painted icon in the medallion: about 70% of the ring's opening (ring.tga's opening is 22
-- of its 32 px, its ring 25), centred
local MEDAL_ICON = MEDALLION * 22 / 25 * 0.7


--[[ Boxes ]]--

-- a card of ours over a frame (insets, the icons' and models' backgrounds)
local function Card(frame)
	local fill = Sliced(frame, "fill", "BACKGROUND", -8, "surface")
	fill:SetAllPoints(frame)
	Sliced(frame, "rim", "BORDER", -8, "edge"):SetAllPoints(fill)
end

-- InsetFrameTemplate: its marble and frame faded, our card
local function DressInset(inset)
	if not IsFrame(inset) or parts[inset] then return end
	parts[inset] = true
	Fade(inset.Bg)
	Fade(inset.NineSlice)
	Card(inset)
end

-- CollectionsBackgroundTemplate: its tile, shadows and corner flourishes (all its own
-- textures) and the inset's frame faded, our card
local function DressBackground(frame)
	if not IsFrame(frame) or parts[frame] then return end
	parts[frame] = true
	FadeRegions(frame)
	Fade(frame.NineSlice)
	Card(frame)
end

-- our button box (raised fill, soft gold rim, gold rim on hover) over a button's own rect
local function ButtonBox(button)
	local fill = Sliced(button, "fill", "BACKGROUND", -8, "raised")
	fill:SetAllPoints(button)
	Sliced(button, "rim", "BORDER", -8, "rimSoft"):SetAllPoints(fill)
	Sliced(button, "rim", "HIGHLIGHT", 0, "rimStrong"):SetAllPoints(fill)
	return fill
end

-- UIPanelButtonTemplate (MagicButtonTemplate): its three pieces faded (given files only), our box
local function DressPanelButton(button)
	if not IsFrame(button) or parts[button] then return end
	Fade(button.Left)
	Fade(button.Middle)
	Fade(button.Right)
	Fade(button:GetHighlightTexture())
	parts[button] = ButtonBox(button)
end

-- WowStyle1FilterDropdown: its background atlas faded (set again on each state), our box
local function DressFilter(button)
	if not IsFrame(button) or parts[button] then return end
	Fade(button.Background)
	parts[button] = ButtonBox(button)
end

-- WowStyle1DropdownTemplate: its text holder and arrow faded (atlases set again on each
-- state), our control box over the button and our chevron where the arrow was
local function DressDropdown(button)
	if not IsFrame(button) or parts[button] then return end
	Fade(button.Background)
	Fade(button.Arrow)
	local fill = Sliced(button, "fill", "BACKGROUND", -8, "control")
	fill:SetAllPoints(button)
	Sliced(button, "rim", "BORDER", -8, "edge"):SetAllPoints(fill)
	Sliced(button, "rim", "HIGHLIGHT", 0, "edgeHover"):SetAllPoints(fill)
	for _, layer in ipairs({"OVERLAY", "HIGHLIGHT"}) do
		local glyph = Glyph(button, "chevron", 10, layer, 1, layer == "OVERLAY" and "textMuted" or "text")
		glyph:SetPoint("RIGHT", fill, "RIGHT", -7, 0)
	end
	parts[button] = fill
end

-- CollectionsCountTemplate (the mounts' / pets' / toys' total): its art faded, our control box
local function DressCount(count)
	if not IsFrame(count) or parts[count] then return end
	FadeRegions(count)
	Fade(count.NineSlice)
	local fill = Sliced(count, "fill", "BACKGROUND", -8, "control")
	fill:SetAllPoints(count)
	Sliced(count, "rim", "BORDER", -8, "edge"):SetAllPoints(fill)
	parts[count] = fill
	Kit.Font(count.Label, "Small", nil, true)
	Kit.Font(count.Count, "Small", nil, true)
end


--[[ Search boxes (as Blizzard/Professions.lua's) ]]--

local function PaintSearch(box)
	local part = parts[box]
	if type(part) ~= "table" or not part.glyph then return end
	local focused = box:HasFocus()
	local style = Skin.styles.control[focused and "focus" or "normal"]
	part.fill:SetVertexColor(T.RGBA(style[1]))
	part.rim:SetVertexColor(T.RGBA(style[2]))
	part.glyph:SetVertexColor(T.RGBA((focused or box:GetText() ~= "") and "text" or "textMuted"))
end

local searchHooked = false
local function HookSearch()
	if searchHooked then return end
	searchHooked = true
	for _, name in ipairs({"SearchBoxTemplate_OnEditFocusGained", "SearchBoxTemplate_OnEditFocusLost",
		"SearchBoxTemplate_OnTextChanged"}) do
		if type(_G[name]) == "function" then
			hooksecurefunc(name, function(box)
				if box ~= nil and type(parts[box]) == "table" then F.Call(PaintSearch, box) end
			end)
		end
	end
end

local function DressSearch(box)
	if not IsFrame(box) or parts[box] then return end
	Fade(box.Left)
	Fade(box.Right)
	Fade(box.Middle)
	Fade(box.searchIcon) -- (the game sets its vertex colour, never its alpha)
	local fill = Sliced(box, "fill", "BACKGROUND", -8)
	fill:SetPoint("LEFT", box, "LEFT", -5, 0) -- (where the game's art was: LEFT -5 to RIGHT 0)
	fill:SetPoint("RIGHT", box, "RIGHT", 0, 0)
	fill:SetHeight(SEARCH_H)
	local rim = Sliced(box, "rim", "BORDER", -8)
	rim:SetAllPoints(fill)
	local glyph = Glyph(box, "search", 10)
	glyph:SetPoint("LEFT", box, "LEFT", 2, 0) -- (the text starts 16 in)
	if IsFrame(box.Instructions) then
		box.Instructions:SetFontObject(T.font.Small)
		box.Instructions:SetTextColor(T.RGBA("textMuted"))
	end
	parts[box] = {fill = fill, rim = rim, glyph = glyph}
	PaintSearch(box)
	HookSearch()
end


--[[ Paging (CollectionsPagingFrameTemplate; as Blizzard/SpellBook.lua's) ]]--

local function PaintPaging(paging)
	for _, button in ipairs({paging.PrevPageButton, paging.NextPageButton}) do
		local part = parts[button]
		if type(part) == "table" and part.glyph then
			local enabled = button:IsEnabled()
			local style = Skin.styles.button[enabled and "normal" or "disabled"]
			part.fill:SetVertexColor(T.RGBA(style[1]))
			part.rim:SetVertexColor(T.RGBA(style[2]))
			part.glyph:SetVertexColor(T.RGBA(enabled and "text" or "textDisabled"))
		end
	end
end

local function DressPageButton(button, direction)
	if not IsFrame(button) or parts[button] then return end
	FadeRegions(button) -- normal, pushed, disabled and highlight art
	local fill = Sliced(button, "fill", "BACKGROUND", -8)
	fill:SetSize(PAGE_BUTTON, PAGE_BUTTON)
	fill:SetPoint("CENTER", button, "CENTER", 0, 0)
	local rim = Sliced(button, "rim", "BORDER", -8)
	rim:SetAllPoints(fill)
	Sliced(button, "rim", "HIGHLIGHT", 0, "rimStrong"):SetAllPoints(fill)
	local glyph = Glyph(button, "chevron", 10)
	glyph:SetPoint("CENTER", fill)
	Kit.PointChevron(glyph, direction)
	parts[button] = {fill = fill, rim = rim, glyph = glyph}
end

local function DressPaging(paging)
	if not IsFrame(paging) or parts[paging] then return end
	parts[paging] = true
	DressPageButton(paging.PrevPageButton, "left")
	DressPageButton(paging.NextPageButton, "right")
	local text = paging.PageText
	if IsFrame(text) and text:IsObjectType("FontString") then
		text:SetFontObject(T.font.Body)
		text:SetTextColor(T.RGBA("textMuted"))
	end
	if type(paging.Update) == "function" then
		hooksecurefunc(paging, "Update", function(self) F.Call(PaintPaging, self) end)
	end
	PaintPaging(paging)
end


--[[ Window ]]--

-- The portrait container (a plain frame, never moved by the game) scaled down and moved so
-- its round portrait sits in the corner, a dark disc under it and our gold ring over its
-- edge (frames of ours one level under / five over it; the ring frame takes no mouse); our
-- painted icon on the ring's frame, under the ring (PaintPortrait).
local function DressPortrait()
	local container = window.PortraitContainer
	if not IsFrame(container) or parts[container] then return end
	if container.IsProtected and container:IsProtected() then return end
	local level = container:GetFrameLevel()
	local under = CreateFrame("Frame", nil, window)
	under:SetFrameLevel(math.max(0, level - 1))
	under:SetAllPoints(container)
	local disc = under:CreateTexture(nil, "BACKGROUND")
	disc:SetTexture(T.Texture("dot"))
	disc:SetSize(MEDALLION * 32 / 26, MEDALLION * 32 / 26)
	disc:SetPoint("CENTER", window, "TOPLEFT", MEDAL_X, MEDAL_Y)
	disc:SetVertexColor(T.RGBA("window"))
	local over = CreateFrame("Frame", nil, window)
	over:SetFrameLevel(level + 5)
	over:SetAllPoints(container)
	over:EnableMouse(false)
	local ring = over:CreateTexture(nil, "OVERLAY")
	ring:SetTexture(T.Texture("ring"))
	ring:SetSize(MEDALLION * 32 / 25, MEDALLION * 32 / 25)
	ring:SetPoint("CENTER", disc, "CENTER")
	ring:SetVertexColor(T.RGBA("rim"))
	local icon = over:CreateTexture(nil, "ARTWORK")
	icon:SetSize(MEDAL_ICON, MEDAL_ICON)
	icon:SetPoint("CENTER", disc, "CENTER")
	icon:SetTexCoord(0, 1, 0, 1)
	icon:Hide()
	parts[container] = {under = under, icon = icon}
	container:SetScale(PORTRAIT_SCALE)
	container:ClearAllPoints()
	container:SetPoint("TOPLEFT", window, "TOPLEFT",
		MEDAL_X / PORTRAIT_SCALE - PORTRAIT_CX, MEDAL_Y / PORTRAIT_SCALE - PORTRAIT_CY)
end

local function DressWindow()
	Kit.Body(window, TITLE_H)
	Fade(window.NineSlice) -- (the portrait ring is part of it)
	Fade(window.Bg)
	Fade(window.TopTileStreaks)
	Kit.Title(window)
	Kit.TitleButton(window.CloseButton, Kit.TITLE_RIGHT, "close")
	F.Call(DressPortrait)
end


--[[ Side tabs ]]--

-- Our painted icon per tab, by the tab's id (TABS_DATA's index: mounts, pets, toys, heirlooms,
-- appearances; Kit.SetTabIcon); a tab not listed (warband scenes, 6) keeps a copy of the game's.
local TAB_ICONS = {"coll_mounts", "coll_pets", "coll_toys", "coll_heirlooms", "coll_appearances"}

-- The medallion follows the selected tab (the one whose SelectedTexture shows): its painted
-- icon over the game's portrait (faded); a tab with none, the game's portrait (alpha 1, as
-- before: this file never set it).
local function PaintPortrait()
	local container = window.PortraitContainer
	local refs = IsFrame(container) and parts[container]
	local portrait = IsFrame(container) and container.portrait
	if type(refs) ~= "table" or not refs.icon or not IsFrame(portrait) then return end
	local name
	for _, tab in ipairs(window.TabContainer.Tabs) do
		if IsFrame(tab) and IsFrame(tab.SelectedTexture) and tab.SelectedTexture:IsShown() then
			name = TAB_ICONS[tab:GetID()]
			break
		end
	end
	if name then
		refs.icon:SetTexture(F.media .. "Media\\Tabs\\" .. name)
		refs.icon:Show()
		portrait:SetAlpha(0)
	else
		refs.icon:Hide()
		portrait:SetAlpha(1)
	end
end

local function PaintTab(tab)
	local box = parts[tab]
	if type(box) ~= "table" or not box.side then return end
	Kit.CopyIcon(box.icon, tab.Icon)
	Kit.PaintTabBox(box, tab.SelectedTexture:IsShown())
	F.Call(PaintPortrait)
end

local function DressTab(tab)
	if not (IsFrame(tab) and IsFrame(tab.Icon) and IsFrame(tab.SelectedTexture)) or parts[tab] then return end
	Fade(tab.Background)
	Fade(tab.SelectedTexture) -- (SetShown by SetChecked: our rim follows it)
	Fade(tab.TabGlow, true) -- (its alpha may be animated)
	Fade(tab.HighlightTexture)
	Fade(tab.Icon)
	-- (the column starts at the window's right edge, where our body's rim is)
	parts[tab] = Kit.SideTabBox(tab, 0, true)
	local name = TAB_ICONS[tab:GetID()]
	if name then Kit.SetTabIcon(parts[tab], name) end
	if type(tab.SetChecked) == "function" then hooksecurefunc(tab, "SetChecked", PaintTab) end
	PaintTab(tab)
end

local function DressTabs()
	for _, tab in ipairs(window.TabContainer.Tabs) do F.Call(DressTab, tab) end
end


--[[ Mount and pet lists ]]--

local function PaintListRow(row)
	local box = parts[row]
	if type(box) ~= "table" or not box.wash then return end
	local selected = row.selectedTexture:IsShown() and true or false
	box.wash:SetShown(selected)
	box.rim:SetVertexColor(T.RGBA(selected and "accent" or "edge"))
	-- the game tints its (faded) background red for a mount or pet it can never use
	local r, g = row.background:GetVertexColor()
	local red = type(r) == "number" and type(g) == "number" and r > 0.9 and g < 0.1
	box.fill:SetVertexColor(T.RGBA(red and "danger" or "surface", red and 0.16 or nil))
	-- the icon's rim in the colour of the game's (faded) border, shown for a pet's quality
	local border = row.iconBorder
	if IsFrame(border) and border:IsShown() then
		Kit.PaintQualityRim(box.iconRim, border:GetVertexColor())
	else
		box.iconRim:SetVertexColor(T.RGBA("rimSoft"))
	end
	-- (the game sets its font object again on each init)
	Kit.Font(row.name, "Body", nil, true)
end

-- A row's box (fill, a cyan wash when selected, rim, gold rim under the mouse), its icon (42
-- left of the row) cropped in our box, the drag button's highlight as our gold rim.
local function DressListRow(row)
	if parts[row] then PaintListRow(row) return end
	local icon = row.icon
	if not (IsFrame(row.selectedTexture) and IsFrame(row.background) and IsFrame(icon)) then return end
	Fade(row.background)
	Fade(row.selectedTexture)
	Fade(row.GetHighlightTexture and row:GetHighlightTexture())
	Fade(row.iconBorder)
	local fill = Sliced(row, "fill", "BACKGROUND", -8, "surface")
	fill:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -ROW_GAP)
	fill:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, ROW_GAP)
	local wash = Sliced(row, "fill", "BACKGROUND", -7, "accentSoft")
	wash:SetAllPoints(fill)
	wash:Hide()
	local rim = Sliced(row, "rim", "BORDER", -8, "edge")
	rim:SetAllPoints(fill)
	Sliced(row, "rim", "HIGHLIGHT", 0, "rimStrong"):SetAllPoints(fill)
	icon:SetTexCoord(Kit.CROP, 1 - Kit.CROP, Kit.CROP, 1 - Kit.CROP)
	local iconRim = Kit.IconBox(row, icon, ICON_OUTSET)
	local drag = row.DragButton or row.dragButton
	if IsFrame(drag) then
		Fade(drag:GetHighlightTexture())
		Kit.Around(Sliced(drag, "rim", "HIGHLIGHT", 0, "rimStrong"), icon, ICON_OUTSET)
	end
	parts[row] = {fill = fill, wash = wash, rim = rim, iconRim = iconRim}
	PaintListRow(row)
end

-- the init functions the list views call (through the global, at call time) for each row
local function FollowInit(name)
	if type(_G[name]) ~= "function" then return end
	hooksecurefunc(name, function(row)
		if row ~= nil and type(parts[row]) == "table" then F.Call(PaintListRow, row) end
	end)
end

-- the model panel: its picture and shadow faded (our inset's card shows), the icon in our box
local function DressDisplay(display, picture, icon)
	if not IsFrame(display) or parts[display] then return end
	parts[display] = true
	for _, region in ipairs(picture) do Fade(region) end
	FadeRegions(display.ShadowOverlay)
	if IsFrame(icon) and icon:IsObjectType("Texture") then
		icon:SetTexCoord(Kit.CROP, 1 - Kit.CROP, Kit.CROP, 1 - Kit.CROP)
		Kit.IconBox(icon:GetParent(), icon, ICON_OUTSET)
	end
end

local function DressMounts(journal)
	if not IsFrame(journal) then return end
	F.Call(DressInset, journal.LeftInset)
	F.Call(DressInset, journal.RightInset)
	F.Call(DressInset, journal.BottomLeftInset)
	F.Call(DressSearch, journal.searchBox)
	F.Call(DressFilter, journal.FilterDropdown)
	F.Call(DressCount, journal.MountCount)
	F.Call(DressPanelButton, journal.MountButton)
	local display = journal.MountDisplay
	if IsFrame(display) then
		local info = display.InfoButton
		F.Call(DressDisplay, display, {display.YesMountsTex, display.NoMountsTex}, IsFrame(info) and info.Icon)
		local scene = display.ModelScene
		if IsFrame(scene) then F.Call(Kit.Check, scene.TogglePlayer) end
	end
	F.Call(Kit.ScrollBar, journal.ScrollBar)
	Kit.EachElement(journal.ScrollBox, DressListRow)
	FollowInit("MountJournal_InitMountButton")
end

local function DressPets(journal)
	if not IsFrame(journal) then return end
	F.Call(DressInset, journal.LeftInset)
	F.Call(DressInset, journal.RightInset)
	F.Call(DressSearch, journal.searchBox)
	F.Call(DressFilter, journal.FilterDropdown)
	F.Call(DressCount, journal.PetCount)
	F.Call(DressPanelButton, journal.SummonButton)
	local card = journal.PetCard
	if IsFrame(card) then
		local info = card.PetInfo
		F.Call(DressDisplay, card, {card.PetBackground}, IsFrame(info) and info.icon)
	end
	F.Call(Kit.ScrollBar, journal.ScrollBar)
	Kit.EachElement(journal.ScrollBox, DressListRow)
	FollowInit("PetJournal_InitPetButton")
end


--[[ Toys and heirlooms (CollectionsSpellButtonTemplate: secure; textures and fonts only) ]]--

local function DressSpellButton(button)
	local icon = IsFrame(button) and button.iconTexture
	if not IsFrame(icon) or parts[button] then return end
	-- (shown and hidden by the game; the collected frame's alpha is animated: vertex alpha too)
	Fade(button.slotFrameCollected, true)
	Fade(button.slotFrameUncollected, true)
	Fade(button.slotFrameUncollectedInnerGlow, true)
	Fade(button.GetPushedTexture and button:GetPushedTexture())
	Fade(button.GetHighlightTexture and button:GetHighlightTexture()) -- (our box lights gold)
	Fade(button.GetCheckedTexture and button:GetCheckedTexture())
	parts[button] = Kit.IconBox(button, icon, ICON_OUTSET)
	Kit.Font(button.name, "Body", nil, true) -- (its colour is the game's: collected or not)
end

local function DressToys(toys)
	if not IsFrame(toys) then return end
	local icons = toys.iconsFrame
	F.Call(DressBackground, icons)
	if IsFrame(icons) then
		for i = 1, 18 do F.Call(DressSpellButton, icons["spellButton" .. i]) end
	end
	F.Call(DressSearch, toys.searchBox)
	F.Call(DressFilter, toys.FilterDropdown)
	F.Call(DressCount, toys.ProgressTracker)
	F.Call(DressPaging, toys.PagingFrame)
end

local function DressHeirloomButton(button)
	-- (a secure button made on demand: dressed out of combat, the next update tries again)
	if InCombatLockdown() or not IsFrame(button) or parts[button] then return end
	DressSpellButton(button)
end

local function DressHeirlooms(heirlooms)
	if not IsFrame(heirlooms) then return end
	F.Call(DressBackground, heirlooms.iconsFrame)
	F.Call(DressSearch, heirlooms.SearchBox)
	F.Call(DressFilter, heirlooms.FilterDropdown)
	F.Call(DressDropdown, heirlooms.ClassDropdown)
	F.Call(DressPaging, heirlooms.PagingFrame)
	if type(heirlooms.heirloomEntryFrames) == "table" then
		for _, button in ipairs(heirlooms.heirloomEntryFrames) do F.Call(DressHeirloomButton, button) end
	end
	if type(heirlooms.UpdateButton) == "function" then
		hooksecurefunc(heirlooms, "UpdateButton", function(_, button) F.Call(DressHeirloomButton, button) end)
	end
end


--[[ Appearances ]]--

local function PaintTopTabs(frame)
	for _, tab in ipairs({frame.ItemsTab, frame.SetsTab}) do
		local box = parts[tab]
		if type(box) == "table" and box.rim then
			Kit.PaintTabBox(box, frame.selectedTab == tab:GetID())
		end
	end
end

-- a top tab as our box (as Blizzard/Talents.lua's): as wide as the tab less TAB_INSET on each
-- side; the game's text (gold, white when selected) stays
local function DressTopTab(tab)
	if not IsFrame(tab) or parts[tab] then return end
	FadeRegions(tab) -- the tab art, active art and highlight (shown / hidden by the game)
	local box = Kit.TabBox(tab)
	box.fill:ClearAllPoints()
	box.fill:SetPoint("LEFT", tab, "LEFT", TAB_INSET, TAB_Y)
	box.fill:SetPoint("RIGHT", tab, "RIGHT", -TAB_INSET, TAB_Y)
	box.fill:SetHeight(TAB_H)
	parts[tab] = box
end

local function DressTopTabs(frame)
	F.Call(DressTopTab, frame.ItemsTab)
	F.Call(DressTopTab, frame.SetsTab)
	PaintTopTabs(frame)
	if type(_G.PanelTemplates_UpdateTabs) == "function" then
		hooksecurefunc("PanelTemplates_UpdateTabs", function(owner)
			if owner == frame then F.Call(PaintTopTabs, frame) end
		end)
	end
end

-- Our painted icon per slot (Media/Slots), by the button's slot name (button.slot, set by
-- CreateSlotButtons: string.upper(slotString) .. "SLOT"; else its transmogLocation's
-- GetSlotName), or by the inventory slot id (its transmogLocation's GetSlotID)
local SLOT_ICONS = {
	HEADSLOT = "slot_head", SHOULDERSLOT = "slot_shoulder", BACKSLOT = "slot_back",
	CHESTSLOT = "slot_chest", SHIRTSLOT = "slot_shirt", TABARDSLOT = "slot_tabard",
	WRISTSLOT = "slot_wrist", HANDSSLOT = "slot_hands", WAISTSLOT = "slot_waist",
	LEGSSLOT = "slot_legs", FEETSLOT = "slot_feet", MAINHANDSLOT = "slot_mainhand",
	SECONDARYHANDSLOT = "slot_offhand", RANGEDSLOT = "slot_ranged",
}
local SLOT_ID_ICONS = {
	[1] = "slot_head", [3] = "slot_shoulder", [15] = "slot_back", [5] = "slot_chest",
	[4] = "slot_shirt", [19] = "slot_tabard", [9] = "slot_wrist", [10] = "slot_hands",
	[6] = "slot_waist", [7] = "slot_legs", [8] = "slot_feet", [16] = "slot_mainhand",
	[17] = "slot_offhand", [18] = "slot_ranged",
}

-- the slot's icon name, or nil: a small button only for an appearance (the second shoulder),
-- never an illusion (the weapons' enchant buttons keep the game's art)
local function SlotIcon(button)
	local loc = button.transmogLocation
	if type(loc) ~= "table" then loc = nil end
	if button.isSmallButton then
		if not (loc and type(loc.IsAppearance) == "function" and loc:IsAppearance()) then return end
	end
	local name = type(button.slot) == "string" and button.slot
	if not name and loc and type(loc.GetSlotName) == "function" then name = loc:GetSlotName() end
	if type(name) == "string" and SLOT_ICONS[name] then return SLOT_ICONS[name] end
	if loc and type(loc.GetSlotID) == "function" then
		local id = loc:GetSlotID()
		if type(id) == "number" then return SLOT_ID_ICONS[id] end
	end
end

-- the game's slot art: back to alpha 0 when the game sets another
local function HoldHidden(texture, alpha)
	if alpha ~= 0 then texture:SetAlpha(0) end
end

local function PaintSlots(items)
	local slots = items.SlotsFrame
	if not (IsFrame(slots) and type(slots.Buttons) == "table") then return end
	for _, button in ipairs(slots.Buttons) do
		local refs = parts[button]
		if type(refs) == "table" and refs.ring and IsFrame(button.SelectedTexture) then
			refs.ring:SetVertexColor(T.RGBA(button.SelectedTexture:IsShown() and "accent" or "rimSoft"))
		end
		if type(refs) == "table" and refs.icon then
			-- (the game never disables them: kept for a client that does)
			local enabled = not button.IsEnabled or button:IsEnabled()
			refs.icon:SetDesaturated(not enabled)
			refs.icon:SetVertexColor(1, 1, 1, enabled and 1 or 0.5)
		end
	end
end

-- A slot button: the game's selection ring and highlight faded, our small ring around it
-- (soft gold, cyan when selected; bright gold under the mouse); a slot we know: its round art
-- (NormalTexture) faded and held, our painted icon (SLOT_ICONS) whole in the ring, SLOT_ICON
-- of the button, centred; any other (the enchant buttons) keeps the game's art.
local function DressSlot(button)
	if not IsFrame(button) or parts[button] then return end
	Fade(button.SelectedTexture) -- (SetShown by SetActiveCategory: our ring follows it)
	Fade(button.Highlight)
	local size = (button.isSmallButton and SMALL_RING or SLOT_RING) * 32 / 25
	local ring = button:CreateTexture(nil, "OVERLAY", nil, 2)
	ring:SetTexture(T.Texture("ring"))
	ring:SetSize(size, size)
	ring:SetPoint("CENTER")
	local hover = button:CreateTexture(nil, "HIGHLIGHT", nil, 1)
	hover:SetTexture(T.Texture("ring"))
	hover:SetSize(size, size)
	hover:SetPoint("CENTER")
	hover:SetVertexColor(T.RGBA("rimStrong"))
	local refs = {ring = ring}
	parts[button] = refs
	local name = SlotIcon(button)
	local art = button.NormalTexture or (button.GetNormalTexture and button:GetNormalTexture())
	if not (name and IsFrame(art) and art.SetAlpha) then return end
	art:SetAlpha(0)
	hooksecurefunc(art, "SetAlpha", HoldHidden)
	local width = button:GetWidth()
	if type(width) ~= "number" or width <= 0 then width = button.isSmallButton and 25 or 31 end
	local icon = button:CreateTexture(nil, "OVERLAY", nil, 1)
	icon:SetTexture(F.media .. "Media\\Slots\\" .. name)
	icon:SetTexCoord(0, 1, 0, 1)
	icon:SetSize(width * SLOT_ICON, width * SLOT_ICON)
	icon:SetPoint("CENTER")
	refs.icon = icon
end

-- the card's rim in the state the game's (faded) border shows
local function PaintModels(items)
	if type(items.Models) ~= "table" then return end
	for _, model in ipairs(items.Models) do
		local rim = parts[model]
		local border = model.Border
		if rim and IsFrame(border) then
			local atlas = border.GetAtlas and border:GetAtlas()
			atlas = type(atlas) == "string" and atlas or ""
			if atlas:find("unusable", 1, true) then
				rim:SetVertexColor(T.RGBA("danger", 0.6))
			elseif atlas:find("uncollected", 1, true) then
				rim:SetVertexColor(T.RGBA("edge"))
			else
				rim:SetVertexColor(T.RGBA("rimSoft"))
			end
		end
	end
end

-- A model card: the model and its black back kept, the game's border and hover art faded,
-- our rim around it and a gold rim under the mouse.
local function DressModel(model)
	if not IsFrame(model) or parts[model] then return end
	for _, region in ipairs({model:GetRegions()}) do
		if region:IsObjectType("Texture") and region:GetDrawLayer() == "HIGHLIGHT" then region:SetAlpha(0) end
	end
	Fade(model.Border) -- (its atlas set again by UpdateItems: alpha holds)
	local rim = Kit.Around(Sliced(model, "rim", "OVERLAY", -2, "rimSoft"), model, ICON_OUTSET)
	Kit.Around(Sliced(model, "rim", "HIGHLIGHT", 0, "rimStrong"), model, ICON_OUTSET)
	parts[model] = rim
end

local function DressItems(items)
	if not IsFrame(items) then return end
	F.Call(DressBackground, items)
	F.Call(DressPaging, items.PagingFrame)
	F.Call(DressDropdown, items.WeaponDropdown)
	local slots = items.SlotsFrame
	if IsFrame(slots) and type(slots.Buttons) == "table" then
		for _, button in ipairs(slots.Buttons) do F.Call(DressSlot, button) end
	end
	PaintSlots(items)
	if type(items.SetActiveCategory) == "function" then
		hooksecurefunc(items, "SetActiveCategory", function(self) F.Call(PaintSlots, self) end)
	end
	if type(items.Models) == "table" then
		for _, model in ipairs(items.Models) do F.Call(DressModel, model) end
	end
	PaintModels(items)
	if type(items.UpdateItems) == "function" then
		hooksecurefunc(items, "UpdateItems", function(self) F.Call(PaintModels, self) end)
	end
end

local function DressSets(sets)
	if not IsFrame(sets) then return end
	F.Call(DressInset, sets.LeftInset)
	F.Call(DressBackground, sets.RightInset)
	local list = sets.ListContainer
	if IsFrame(list) then F.Call(Kit.ScrollBar, list.ScrollBar) end
end

local function DressWardrobe(wardrobe)
	if not IsFrame(wardrobe) then return end
	F.Call(DressTopTabs, wardrobe)
	F.Call(DressSearch, wardrobe.SearchBox)
	F.Call(DressFilter, wardrobe.FilterButton)
	F.Call(DressDropdown, wardrobe.ClassDropdown)
	F.Call(DressItems, wardrobe.ItemsCollectionFrame)
	F.Call(DressSets, wardrobe.SetsCollectionFrame)
end


--[[ Setup ]]--

local function Setup()
	if dressed then return end
	local frame = _G.CollectionsJournal
	local container = IsFrame(frame) and frame.TabContainer
	-- not the frame we know (Camelot's side tabs on a portrait frame): nothing is touched
	if not (IsFrame(container) and type(container.Tabs) == "table" and type(frame.TitleContainer) == "table") then
		return
	end
	if InCombatLockdown() then
		F:RegisterEventOnce("PLAYER_REGEN_ENABLED", function() F.Call(Setup) end)
		return
	end
	dressed = true
	window = frame

	-- (each part on its own: one that fails leaves the others dressed)
	F.Call(DressWindow)
	F.Call(DressTabs)
	F.Call(DressMounts, _G.MountJournal)
	F.Call(DressPets, _G.PetJournal)
	F.Call(DressToys, _G.ToyBox)
	F.Call(DressHeirlooms, _G.HeirloomsJournal)
	F.Call(DressWardrobe, _G.WardrobeCollectionFrame)
end

-- The appearances' class menu (tag MENU_WARDROBE_CLASS: one radio per class, its data the
-- class info): our painted class icon between the radio and the name. Through Menu.ModifyMenu,
-- the menu system's own way for addons to add to a menu (an initializer per entry, run when
-- the entry is built; the icon is attached through the entry's compositor and goes with it).
-- Only this menu: it sets a collection filter, nothing protected.
local function ClassEntryIcon(button, description)
	local data = description and description.GetData and description:GetData()
	if type(data) == "table" then Kit.MenuEntryIcon(button, F.ClassIcon(data.classFile), 16) end
end

local function ClassMenuIcons(_, root)
	if type(root) ~= "table" or type(root.EnumerateElementDescriptions) ~= "function" then return end
	for _, description in root:EnumerateElementDescriptions() do
		description:AddInitializer(function(button, desc) F.Call(ClassEntryIcon, button, desc) end)
	end
end

local menuHooked = false
local function HookClassMenu()
	if menuHooked or not (Menu and type(Menu.ModifyMenu) == "function") then return end
	menuHooked = true
	Menu.ModifyMenu("MENU_WARDROBE_CLASS", ClassMenuIcons)
end

function Collections.Apply()
	Kit.WhenLoaded("Blizzard_Collections", function() Kit.OutOfCombat(Setup) end)
	F.Call(HookClassMenu)
end

F.Skins:Register("collections", Collections)
