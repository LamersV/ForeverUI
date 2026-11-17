--[[
	ForeverUI - Transmog: the transmogrifier's window in our look (see Blizzard/Core.lua for the rules)

	One window like ours (Blizzard/Window.lua): dark body, thin gold rim, a line under the title,
	our close button; the portrait as our medallion with our painted appearances icon
	(Media/Tabs/coll_appearances); a thin gold line between the outfits and the character (our
	body kept under the three columns, which the XML makes at frame level 1). Our panels (the
	model's backdrop, the wardrobe's card) end inside the window's edges and under its title line,
	so its rim and that line draw whole all around (the columns reach 2 px from the edges).
	  * left (outfits): the "show equipped gear" spell and each outfit's icon in our icon box (the
	    rim cyan while that outfit is the one worn), each outfit's card as our row box (gold under
	    the mouse, the viewed one cyan), our scroll bar, the buy-a-slot button in our box with our
	    plus (green, the game's green text kept), Save in our main (gold) button, the cost in our
	    dark box
	  * middle (character): the model on our backdrop (Kit.ModelBackdrop) with our zoom / rotate /
	    reset boxes; the check boxes ours; each slot in our dark square box, its rim telling the
	    slot's state (soft gold: free, gold: an appearance assigned, grey: hidden, faint: cannot
	    be transmogrified, cyan: selected); the item's icon cropped; an empty slot shows our painted
	    slot_* icon (Media/Slots) in place of the game's art; the undo-all button in our box
	  * right (wardrobe): the tabs as one row of our boxes (the chosen one cyan) in the band above
	    the content's card (the row moved there), the content on our card; the
	    search box, filter and dropdowns in our boxes; the slot title in our title font with our
	    line; the "free" / "show equipped" options as our boxes (the chosen one cyan) with our ring
	    around their round icon (our slot icon in the free one); the appearance and set cards with
	    our rim (cyan on the applied one, faint on an incomplete set, gold under the mouse; the
	    models kept); page arrows ours; the situations' box as our card, their dropdowns, check
	    box and buttons ours
	  * the outfit icon picker (OutfitPopup, new / edit an outfit): our window body with a line
	    under the name and selected icon, the name in our input box (cyan with the focus), the
	    icon type dropdown, our scroll bar, each icon of the grid and the selected one in our
	    square box (gold under the mouse, cyan on the selected icon), Okay as our main button
	    (grey while disabled), Cancel ours, the texts in our fonts
	What everything does, the models, the item icons, the eye / tick / warning / lock overlays,
	the slots' pull-out arrow, the pending and saved animations stay the game's (the floor glow
	played when an outfit is saved is drawn under the model's scene: our backdrop covers it); the
	help plate button and the undo button of the situations are not dressed.

	What this client's code is (Blizzard_Transmog, load on demand by the player interaction
	manager; its Blizzard_Transmog.xml / Blizzard_TransmogTemplates.xml / .lua):
	  * TransmogFrame (PortraitFrameTemplate, 1618 x 883: NineSlice, PortraitContainer (an atlas
	    set once in OnLoad), Bg, TopTileStreaks, TitleContainer, CloseButton; HelpPlateButton)
	  * OutfitCollection (312 wide, 21 down: Background, GradientTop / Bottom, DividerBar;
	    ShowEquippedGearSpellFrame (UIPanelSpellButtonFrameTemplate: Button (secure) with Icon,
	    Border, a highlight atlas; OverlayFX.OverlayActive shown while equipped gear is worn),
	    OutfitList (DividerTop / Bottom, ScrollBox of TransmogOutfitEntryTemplate: OutfitIcon
	    (Icon, Border, OverlayActive, HighlightTexture), OutfitButton (NormalTexture (atlas set by
	    Init), HighlightTexture, Selected (SetShown by SetSelected; alpha animated by AnimSaved),
	    SelectedPurple / Glow / GlowPurple (FX)), ScrollBar (MinimalScrollBar)),
	    PurchaseOutfitButton (tertiary atlases, Icon desaturated by Refresh), SaveOutfitButton
	    (SharedButtonTemplate: three-slice Left / Center / Right), MoneyFrame (Background atlas))
	  * CharacterPreview (658 wide: Background, Gradients.GradientLeft / Right, SavedFrame (FX),
	    ClearAllPendingButton, ModelScene (ControlFrame), ToggleOptions (three toggles: Checkbox
	    (MinimalCheckboxArtTemplate), Text), LeftSlots / RightSlots / BottomSlots filled by
	    SetupSlots (on each OnShow) from two pools: TransmogAppearanceSlotTemplate (59 x 59: Icon
	    45 (a texture, or the slot's "unassigned" atlas), Border (atlas by state, set by Update,
	    which also sets the highlight atlas), DisabledIcon, HiddenVisualIcon, ShowEquippedIcon,
	    FlyoutDropdown, PendingFrame, SavedFrame, SelectedFrame (SetShown by SetSelected),
	    WarningFrame) and TransmogIllusionSlotTemplate (42 x 42, the same pieces); their slot in
	    slotData.transmogLocation)
	  * WardrobeCollection (TabSystemOwnerTemplate, 644 wide: Background; TabHeaders
	    (TabSystemTemplate: tabs = TransmogWardrobeCollectionTabTemplate < TabSystemTopButtonTemplate,
	    SetTabSelected, SelectedHighlight); TabContent (Background, Border) with ItemsFrame
	    (ActiveSlotTitle, Divider, FilterButton (WowStyle1FilterDropdown), SearchBox
	    (TransmogSearchBoxTemplate < SearchBoxNineSliceTemplate: Background atlas, searchIcon),
	    WeaponDropdown, WeaponSheatheDropdown (WowStyle1Dropdown), DisplayTypes (two
	    DisplayTypeButtonTemplate: tertiary atlases set again by RefreshDisplayTypeButtons,
	    StateTexture shown on the chosen one, IconFrame (Icon (circle-masked), Border)),
	    SecondaryAppearanceToggle, PagedContent (its frames from a pool collection, shown by
	    DisplayViewsForCurrentPage: TransmogItemModelTemplate (Border, StateTexture shown on the
	    applied one by UpdateItemBorder, BorderHighlight)), PagingControls (PrevPageButton /
	    NextPageButton files, PageText; UpdateControls enables them)), SetsFrame and
	    CustomSetsFrame (FilterButton, SearchBox, NewCustomSetButton, PagedContent of set cards:
	    Border / Highlight atlases by UpdateSet, IncompleteOverlay, TransmogStateTexture),
	    SituationsFrame (DescriptionText, DefaultsButton, Situations (Background atlas; a pool of
	    TransmogSituationTemplate: Title, Dropdown; filled by Init on each show), EnabledToggle,
	    ApplyButton, UndoButton)); TabHeaders at TOPLEFT 32, -12 (the tabs 32 high: their
	    bottom 9 into TabContent, at TOPLEFT 0, -35 and frame level 100, over them)
	  * OutfitPopup (TransmogOutfitPopupMixin < IconSelectorPopupFrameTemplate, strata HIGH, at
	    the outfits' TOPRIGHT; shown by the outfit list's new / edit actions; OnShow runs Update):
	    BG (black 80%), BorderBox (SelectionFrameTemplate: a nine-slice panel, frame level 50;
	    EditBoxHeaderText, IconSelectionText, SelectedIconArea (SelectedIconButton,
	    SelectedIconText: SelectedIconHeader / SelectedIconDescription), IconDragArea,
	    IconSelectorEditBox (IconSelectorPopupNameLeft / Middle / Right art; its OnTextChanged
	    enables Okay), IconTypeDropdown (WowStyle1Dropdown), OkayButton / CancelButton
	    (UIPanelButtonNoTooltipTemplate)), IconSelector (ScrollBoxSelectorTemplate: ScrollBar
	    (MinimalScrollBar), ScrollBox: a grid view made on its first show, cells of
	    SelectorButtonTemplate (empty slot art, Icon (normal texture), SelectedTexture SetShown by
	    UpdateSelectedTexture, Highlight) reused while scrolling)

	Taint: as every skin, only looks: our textures are made on the game's frames but kept in
	Kit.parts; art is faded with alpha 0 (the game only sets its atlas, texture or shown state;
	the outfit card's Selected also through its vertex alpha, an animation sets its alpha);
	hooks are hooksecurefunc only (CharacterPreview's SetupSlots, each slot's Update, the
	items frame's RefreshDisplayTypeButtons, each paged content's DisplayViewsForCurrentPage,
	each paging control's UpdateControls, the situations' Init, each tab's SetTabSelected, the
	outfit list's and the icon grid's scroll box Update, the popup's Update, Okay / Cancel's
	Enable / Disable / SetEnabled), Show / Hide / SetShown of the game's state textures
	(Kit.FollowShown) and HookScript (the popup's OnShow, the name box's focus). One thing is
	moved: TabHeaders, once (nothing anchors it again); nothing is sized; the secure spell
	button only gets textures. The first pass waits for the end of combat.
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local Kit = F.SkinKit
local IsFrame, Fade, FadeRegions, Sliced, Glyph = Kit.IsFrame, Kit.Fade, Kit.FadeRegions, Kit.Sliced, Kit.Glyph

F.AddStrings({
	OPT_SKIN_TRANSMOG = "Transmogrify window in ForeverUI's look",
	OPT_SKIN_TRANSMOG_TIP = "The transmogrifier's window like ForeverUI's windows: dark body, the outfits and slots in our boxes, the model on our backdrop, our tabs, cards, buttons, search box and dropdowns. The models, item icons and the game's markers (hidden, warning) stay the game's.",
}, {
	OPT_SKIN_TRANSMOG = "Janela de transmogrificação no visual do ForeverUI",
	OPT_SKIN_TRANSMOG_TIP = "A janela do transmogrificador como as janelas do ForeverUI: fundo escuro, as roupas e os espaços nas nossas caixas, o modelo no nosso fundo, nossas abas, cartões, botões, busca e listas suspensas. Os modelos, os ícones dos itens e as marcas do jogo (oculto, aviso) continuam do jogo.",
})

local Transmog = {}
local parts = Kit.parts
local window -- TransmogFrame
local dressed = false

local TITLE_H = 21 -- the title bar (the three columns start 21 down)
local MEDAL_ICON = "coll_appearances" -- our painted icon in the medallion (Media/Tabs)
local ICON_OUTSET = 1 -- the icons' box: the rim hugs the icon
local ROW_GAP = 1 -- an outfit card's box: 1 in from its top and bottom
local SEARCH_H = 22 -- the search boxes (19 high)
local PAGE_BUTTON = 24 -- the page arrows' box (32 x 32)
local SQUARE = 26 -- the undo-all button's box (36 x 36)
local PLUS = 14 -- our plus on the buy-a-slot button (the game's is about 20)
-- the window's edges: the three columns end COLUMN_BOTTOM above the window's bottom (21 + 860 of
-- 883 high) and the wardrobe 2 in from its right; our panels (the model's backdrop, the
-- wardrobe's card) end EDGE inside the window's edges, clear of its rim (they covered its inner
-- half on the bottom and right), the card CARD_GAP right of the backdrop; the backdrop starts
-- 1 under the title line (it covered that line across the model)
local EDGE, COLUMN_BOTTOM, CARD_GAP = T.space.sm, 2, T.space.sm
-- the wardrobe's tabs (TabSystemTopButtonTemplate: TAB_TALL high, the text 0-3 over the centre):
-- our box TAB_H high, TAB_INSET in from each side, centred TAB_Y over the tab's centre. The row
-- is moved once (as Blizzard/Talents.lua's) so the boxes end TAB_GAP above the card's top (about
-- the middle of the 35 px band between the title line and the card: the game's tabs reached
-- 9 px into the content, its card covered their bottom) and the first box starts ROW_MARGIN in
-- from the card's left
local TAB_TALL, TAB_INSET, TAB_H, TAB_Y = 32, 2, 22, 2
local TAB_GAP, ROW_MARGIN = 6, 12
-- the outfit icon picker (IconSelectorPopupFrameTemplate, 525 x 495): our line POPUP_HEADER under
-- its top (between the name and selected icon and the icon list); the name box INPUT_H high,
-- INPUT_PAD past the edit box's sides
local POPUP_HEADER, INPUT_H, INPUT_PAD = 62, T.size.control, 6
-- the slots: our square box of SLOT_BOX on the 59 px buttons (the icon is 45), SMALL_BOX on the
-- 42 px illusion buttons; our painted slot icon SLOT_ICON across
local SLOT_BOX, SMALL_BOX, SLOT_ICON = 47, 30, 36
-- the display type buttons ("free" / "show equipped"): our ring of RING across (ring.tga's ring
-- is 25 of its 32 px) around their 30 px round icon; our slot icon DISPLAY_ICON across in it
local RING, DISPLAY_ICON = 32 * 32 / 25, 22

-- our painted slot icon (Media/Slots) by inventory slot id
local SLOT_ICONS = {
	[1] = "slot_head", [3] = "slot_shoulder", [15] = "slot_back", [5] = "slot_chest",
	[4] = "slot_shirt", [19] = "slot_tabard", [9] = "slot_wrist", [10] = "slot_hands",
	[6] = "slot_waist", [7] = "slot_legs", [8] = "slot_feet", [16] = "slot_mainhand",
	[17] = "slot_offhand", [18] = "slot_ranged",
}


--[[ Pieces ]]--

-- a card of ours over a frame (the wardrobe's content, the situations' box)
local function Card(frame)
	local fill = Sliced(frame, "fill", "BACKGROUND", -8, "surface")
	fill:SetAllPoints(frame)
	Sliced(frame, "rim", "BORDER", -8, "edge"):SetAllPoints(fill)
	return fill
end

local function Crop(icon)
	if IsFrame(icon) and icon.SetTexCoord then icon:SetTexCoord(Kit.CROP, 1 - Kit.CROP, Kit.CROP, 1 - Kit.CROP) end
end

-- our file for an inventory slot's "unassigned" art, or nil
local function SlotFile(slotID)
	local name = type(slotID) == "number" and SLOT_ICONS[slotID]
	return name and (F.media .. "Media\\Slots\\" .. name) or nil
end

-- the slot id of a transmog location (TransmogLocationMixin), or nil; an illusion has none of ours
local function LocationSlot(loc)
	if type(loc) ~= "table" or type(loc.GetSlotID) ~= "function" then return nil end
	if type(loc.IsIllusion) == "function" and loc:IsIllusion() then return nil end
	return loc:GetSlotID()
end

-- SharedButtonTemplate (three-slice: atlases set again on each state, alpha holds) in our box
local function DressThreeSlice(button, fillColor)
	if not IsFrame(button) or parts[button] then return end
	Fade(button.Left)
	Fade(button.Center)
	Fade(button.Right)
	Fade(button:GetHighlightTexture())
	parts[button] = Kit.ButtonBox(button, fillColor)
end

-- a toggle (MinimalCheckboxArtTemplate + a label): our check box, the label in our font (its
-- colour, set by the game on some, stays)
local function DressToggle(toggle)
	if not IsFrame(toggle) then return end
	F.Call(Kit.Check, toggle.Checkbox)
	Kit.Font(toggle.Text, "Body", nil, true)
end

-- a search box (SearchBoxNineSliceTemplate): Kit.SearchBox's box over the box's own rect (the
-- game's art filled it), the glyph where the game's icon was
local function DressSearch(box)
	if not IsFrame(box) or parts[box] then return end
	Kit.SearchBox(box, SEARCH_H, true)
	Fade(box.Background)
	local refs = parts[box]
	if type(refs) ~= "table" then return end
	refs.fill:ClearAllPoints()
	refs.fill:SetPoint("LEFT", box, "LEFT", 0, 0)
	refs.fill:SetPoint("RIGHT", box, "RIGHT", 0, 0)
	refs.fill:SetHeight(SEARCH_H)
	refs.searchGlyph:ClearAllPoints()
	refs.searchGlyph:SetPoint("LEFT", box, "LEFT", 6, 0)
end


--[[ Paging (PagingControlsHorizontalTemplate) and paged cards ]]--

local function PaintPaging(controls)
	Kit.PaintPageButton(controls.PrevPageButton)
	Kit.PaintPageButton(controls.NextPageButton)
end

local function DressPaging(controls)
	if not IsFrame(controls) or parts[controls] then return end
	parts[controls] = true
	F.Call(Kit.PageButton, controls.PrevPageButton, "left", PAGE_BUTTON)
	F.Call(Kit.PageButton, controls.NextPageButton, "right", PAGE_BUTTON)
	Kit.Font(controls.PageText, "Body", "textMuted")
	if type(controls.UpdateControls) == "function" then
		hooksecurefunc(controls, "UpdateControls", function(self) F.Call(PaintPaging, self) end)
	end
	PaintPaging(controls)
end

-- An appearance card (TransmogItemModelTemplate): the model and its black back kept, the game's
-- border, state and hover art faded, our rim (cyan on the applied appearance) and a gold rim
-- under the mouse.
local function PaintItemCard(model)
	local rim = parts[model]
	if not IsFrame(rim) then return end
	local applied = IsFrame(model.StateTexture) and model.StateTexture:IsShown()
	rim:SetVertexColor(T.RGBA(applied and "accent" or "rimSoft"))
end

local function DressItemCard(model)
	if not IsFrame(model) or parts[model] or not IsFrame(model.StateTexture) then return end
	Fade(model.Border)
	Fade(model.StateTexture) -- (its atlas set again and shown / hidden by UpdateItemBorder)
	Fade(model.BorderHighlight)
	parts[model] = Kit.Around(Sliced(model, "rim", "OVERLAY", -2, "rimSoft"), model, ICON_OUTSET)
	Kit.Around(Sliced(model, "rim", "HIGHLIGHT", 0, "rimStrong"), model, ICON_OUTSET)
	Kit.FollowShown(model.StateTexture, function() PaintItemCard(model) end)
	PaintItemCard(model)
end

-- A set card (TransmogSetModelTemplate / TransmogCustomSetModelTemplate): the same, its rim faint
-- while the set is incomplete (the game's dimming overlay kept), cyan on the applied set.
local function PaintSetCard(model)
	local rim = parts[model]
	if not IsFrame(rim) then return end
	local color = "rimSoft"
	if model.TransmogStateTexture:IsShown() then
		color = "accent"
	elseif IsFrame(model.IncompleteOverlay) and model.IncompleteOverlay:IsShown() then
		color = "edge"
	end
	rim:SetVertexColor(T.RGBA(color))
end

local function DressSetCard(model)
	if not IsFrame(model) or parts[model] or not IsFrame(model.TransmogStateTexture) then return end
	Fade(model.Border)
	Fade(model.Highlight)
	Fade(model.TransmogStateTexture)
	parts[model] = Kit.Around(Sliced(model, "rim", "OVERLAY", 2, "rimSoft"), model, ICON_OUTSET)
	Kit.Around(Sliced(model, "rim", "HIGHLIGHT", 0, "rimStrong"), model, ICON_OUTSET)
	local function Paint() PaintSetCard(model) end
	Kit.FollowShown(model.TransmogStateTexture, Paint)
	Kit.FollowShown(model.IncompleteOverlay, Paint)
	PaintSetCard(model)
end

-- A paged content (PagedNaturalSizeGridContentFrameTemplate): its page arrows, and dress(frame)
-- for each card it shows, now and after each DisplayViewsForCurrentPage (its frames come from
-- pools and are made on demand).
local function DressPaged(paged, dress)
	if not IsFrame(paged) or parts[paged] then return end
	parts[paged] = true
	F.Call(DressPaging, paged.PagingControls)
	if type(paged.GetFrames) ~= "function" then return end
	local function Each(self)
		local frames = self:GetFrames()
		if type(frames) ~= "table" then return end
		for _, frame in ipairs(frames) do F.Call(dress, frame) end
	end
	if type(paged.DisplayViewsForCurrentPage) == "function" then
		hooksecurefunc(paged, "DisplayViewsForCurrentPage", function(self) F.Call(Each, self) end)
	end
	Each(paged)
end


--[[ Left: outfits ]]--

-- an outfit's icon in our box; its rim cyan while the game shows its "active" ring (faded)
local function DressOutfitIcon(button, icon, active)
	if not (IsFrame(button) and IsFrame(icon)) or parts[button] then return end
	Fade(button.Border)
	Fade(button.GetHighlightTexture and button:GetHighlightTexture())
	Fade(button.GetPushedTexture and button:GetPushedTexture())
	Crop(icon)
	local rim = Kit.IconBox(button, icon, ICON_OUTSET)
	parts[button] = rim
	if not IsFrame(active) then return end
	Fade(active)
	local function Paint(shown) rim:SetVertexColor(T.RGBA(shown and "accent" or "rimSoft")) end
	Kit.FollowShown(active, Paint)
	Paint(active:IsShown())
end

-- An outfit's card: its art faded, our row box (gold under the mouse; the viewed outfit cyan:
-- the game's Selected followed).
local function DressOutfitRow(row)
	local card = row.OutfitButton
	if not (IsFrame(card) and IsFrame(card.Selected)) or parts[row] then return end
	parts[row] = true
	Fade(card.NormalTexture) -- (its atlas set again by Init: alpha holds)
	Fade(card.HighlightTexture)
	Fade(card.Selected, true) -- (AnimSaved animates its alpha: the vertex alpha holds)
	local fill = Sliced(card, "fill", "BACKGROUND", -8, "surface")
	fill:SetPoint("TOPLEFT", card, "TOPLEFT", 0, -ROW_GAP)
	fill:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", 0, ROW_GAP)
	local wash = Sliced(card, "fill", "BACKGROUND", -7, "accentSoft")
	wash:SetAllPoints(fill)
	wash:Hide()
	local rim = Sliced(card, "rim", "BORDER", -8, "edge")
	rim:SetAllPoints(fill)
	Kit.RowHover(card, fill)
	local function Paint(shown)
		wash:SetShown(shown)
		rim:SetVertexColor(T.RGBA(shown and "accent" or "edge"))
	end
	Kit.FollowShown(card.Selected, Paint)
	Paint(card.Selected:IsShown())
	local icon = row.OutfitIcon
	if IsFrame(icon) then F.Call(DressOutfitIcon, icon, icon.Icon, icon.OverlayActive) end
end

-- the buy-a-slot button: our box, our plus (green; grey while the game greys its icon)
local function DressPurchase(button)
	if not IsFrame(button) or parts[button] then return end
	Fade(button:GetNormalTexture())
	Fade(button:GetPushedTexture())
	Fade(button:GetDisabledTexture())
	Fade(button:GetHighlightTexture())
	parts[button] = Kit.ButtonBox(button)
	local game = button.Icon
	if not (IsFrame(game) and game:IsObjectType("Texture")) then return end
	Fade(game)
	local plus = Glyph(button, "plus", PLUS, "OVERLAY", 1, "success")
	plus:SetPoint("CENTER", game, "CENTER") -- (the game nudges its icon while pressed: ours follows)
	local function Sync()
		plus:SetVertexColor(T.RGBA(game:IsDesaturated() and "textDisabled" or "success"))
	end
	hooksecurefunc(game, "SetDesaturated", function() F.Call(Sync) end)
	Sync()
end

local function DressOutfits(collection)
	if not IsFrame(collection) then return end
	FadeRegions(collection) -- the dark background, its gradients, the divider bar
	local spell = collection.ShowEquippedGearSpellFrame
	if IsFrame(spell) and IsFrame(spell.Button) then
		local overlay = spell.OverlayFX
		F.Call(DressOutfitIcon, spell.Button, spell.Button.Icon, IsFrame(overlay) and overlay.OverlayActive)
	end
	local list = collection.OutfitList
	if IsFrame(list) then
		FadeRegions(list) -- the divider lines
		for _, point in ipairs({"TOP", "BOTTOM"}) do
			local line = Skin.Line(list, "rimSoft", false, "BORDER")
			line:SetPoint(point .. "LEFT", list, point .. "LEFT", T.space.sm, 0)
			line:SetPoint(point .. "RIGHT", list, point .. "RIGHT", -T.space.sm, 0)
		end
		F.Call(Kit.ScrollBar, list.ScrollBar)
		Kit.EachElement(list.ScrollBox, DressOutfitRow)
	end
	F.Call(DressPurchase, collection.PurchaseOutfitButton)
	F.Call(DressThreeSlice, collection.SaveOutfitButton, "primary")
	local money = collection.MoneyFrame
	if IsFrame(money) and not parts[money] then
		Fade(money.Background)
		local fill = Sliced(money, "fill", "BACKGROUND", -8, "control")
		fill:SetAllPoints(money)
		Sliced(money, "rim", "BORDER", -8, "edge"):SetAllPoints(fill)
		parts[money] = fill
	end
end


--[[ Middle: character, slots ]]--

-- the slot's state from the game's (faded) border atlas: our rim's colour
local function SlotColor(button)
	if IsFrame(button.SelectedFrame) and button.SelectedFrame:IsShown() then return "accent" end
	local atlas = IsFrame(button.Border) and button.Border:GetAtlas()
	if type(atlas) ~= "string" then return "rimSoft" end
	atlas = atlas:lower()
	if atlas:find("disabled", 1, true) then return "edge" end
	if atlas:find("hidden", 1, true) then return "textMuted" end
	if atlas:find("transmogrified", 1, true) then return "gold" end
	return "rimSoft"
end

-- after each Update and selection: our rim's colour, the item's icon cropped (an atlas, the
-- unassigned art, is left whole: our slot icon stands in for it), the highlight the game sets
-- again faded
local function PaintSlot(button)
	local refs = parts[button]
	if type(refs) ~= "table" or not refs.rim then return end
	refs.rim:SetVertexColor(T.RGBA(SlotColor(button)))
	Fade(button:GetHighlightTexture())
	local icon = button.Icon
	if IsFrame(icon) and not icon:GetAtlas() then Crop(icon) end
end

-- our file for an appearance slot's icon while the game shows its "unassigned" atlas
local function SlotIconFile(texture)
	if not texture:GetAtlas() then return nil end
	local button = texture:GetParent()
	local data = IsFrame(button) and button.slotData
	return SlotFile(LocationSlot(type(data) == "table" and data.transmogLocation))
end

-- A slot button: the game's border, highlight and selection art faded, our dark square box, our
-- rim in the slot's state (cyan when selected), a gold rim under the mouse; on an appearance slot
-- our painted slot icon in place of the game's empty-slot art (Kit.SwapIcon). The overlays
-- (hidden eye, tick, disabled, warning), the pull-out arrow and the FX stay the game's.
local function DressSlot(button, small)
	if not IsFrame(button) or parts[button] or not IsFrame(button.Icon) then return end
	Fade(button.Border) -- (its atlas set again by Update: alpha holds)
	local selected = button.SelectedFrame
	if IsFrame(selected) then Fade(selected.Border) end
	local size = small and SMALL_BOX or SLOT_BOX
	local fill = Sliced(button, "fill", "BACKGROUND", -8, "control")
	fill:SetSize(size, size)
	fill:SetPoint("CENTER")
	local rim = Sliced(button, "rim", "BORDER", -8, "rimSoft")
	rim:SetAllPoints(fill)
	Sliced(button, "rim", "HIGHLIGHT", 0, "rimStrong"):SetAllPoints(fill)
	parts[button] = {rim = rim}
	if not small then
		local ours = Kit.SwapIcon(button.Icon, false, SlotIconFile)
		if ours then
			ours:ClearAllPoints()
			ours:SetPoint("CENTER", button, "CENTER")
			ours:SetSize(SLOT_ICON, SLOT_ICON)
		end
	end
	local function Paint() F.Call(PaintSlot, button) end
	if type(button.Update) == "function" then hooksecurefunc(button, "Update", Paint) end
	Kit.FollowShown(selected, Paint)
	PaintSlot(button)
end

-- the slots SetupSlots acquired from the two pools (on each OnShow)
local function DressSlots(preview)
	local appearance, illusion = preview.CharacterAppearanceSlotFramePool, preview.CharacterIllusionSlotFramePool
	if type(appearance) == "table" and type(appearance.EnumerateActive) == "function" then
		for button in appearance:EnumerateActive() do F.Call(DressSlot, button, false) end
	end
	if type(illusion) == "table" and type(illusion.EnumerateActive) == "function" then
		for button in illusion:EnumerateActive() do F.Call(DressSlot, button, true) end
	end
end

local function DressPreview(preview)
	if not IsFrame(preview) then return end
	local gradients = preview.Gradients
	local fade = {preview.Background}
	if IsFrame(gradients) then
		fade[#fade + 1] = gradients.GradientLeft
		fade[#fade + 1] = gradients.GradientRight
	end
	local scene = preview.ModelScene
	if IsFrame(scene) then
		F.Call(Kit.ModelBackdrop, scene, fade)
		-- (our backdrop, not the scene, made shorter: under the title line, EDGE above the
		-- window's bottom; the halo and floor shadow stay where they were)
		local backdrop = parts[scene]
		if type(backdrop) == "table" and backdrop.base then
			backdrop.base:ClearAllPoints()
			backdrop.base:SetPoint("TOPLEFT", scene, "TOPLEFT", 0, -1)
			backdrop.base:SetPoint("BOTTOMRIGHT", scene, "BOTTOMRIGHT", 0, EDGE - COLUMN_BOTTOM)
		end
		F.Call(Kit.ModelControls, scene.ControlFrame)
	else
		for _, region in ipairs(fade) do Fade(region) end
	end
	local options = preview.ToggleOptions
	if IsFrame(options) then
		for _, key in ipairs({"HideIgnoredToggle", "SheatheWeaponToggle", "PreviewedWeaponToggle"}) do
			F.Call(DressToggle, options[key])
		end
	end
	local clear = preview.ClearAllPendingButton
	if IsFrame(clear) and not parts[clear] then
		Fade(clear:GetNormalTexture())
		Fade(clear:GetPushedTexture())
		Fade(clear:GetHighlightTexture())
		parts[clear] = Kit.ButtonBox(clear, nil, nil, SQUARE)
	end
	F.Call(DressSlots, preview)
	if type(preview.SetupSlots) == "function" then
		hooksecurefunc(preview, "SetupSlots", function(self) F.Call(DressSlots, self) end)
	end
end


--[[ Right: wardrobe ]]--

local function PaintTab(tab)
	Kit.PaintTabBox(parts[tab], type(tab.IsSelected) == "function" and tab:IsSelected())
end

-- one row of separate boxes (as Blizzard/Talents.lua's); the game's text stays
local function DressTab(tab)
	if not IsFrame(tab) or parts[tab] then return end
	FadeRegions(tab) -- the tab art, active art and highlight (shown / hidden by SetTabSelected)
	Fade(tab.SelectedHighlight)
	local box = Kit.TabBox(tab)
	box.fill:ClearAllPoints()
	box.fill:SetPoint("LEFT", tab, "LEFT", TAB_INSET, TAB_Y)
	box.fill:SetPoint("RIGHT", tab, "RIGHT", -TAB_INSET, TAB_Y)
	box.fill:SetHeight(TAB_H)
	parts[tab] = box
	if type(tab.SetTabSelected) == "function" then hooksecurefunc(tab, "SetTabSelected", PaintTab) end
	PaintTab(tab)
end

-- The tab row above the card (see TAB_GAP). TabHeaders' only anchor is its XML one (no code, the
-- tab system's, the wardrobe's or the frame's, sets it again; its Layout places the tabs in it
-- and sizes it), so it moves once, out of combat, the tabs and their click areas with it.
local function PlaceTabs(headers, content)
	if not (IsFrame(headers) and IsFrame(content)) then return end
	headers:ClearAllPoints()
	headers:SetPoint("TOPLEFT", content, "TOPLEFT", CARD_GAP + ROW_MARGIN - TAB_INSET,
		TAB_GAP + TAB_H / 2 - TAB_Y + TAB_TALL / 2)
end

-- our file for a display type button's icon while it shows an "unassigned" atlas: the selected
-- slot's painted icon (none for an illusion: the game's enchant art stays)
local function DisplayIconFile(texture)
	if not texture:GetAtlas() then return nil end
	local preview = window and window.CharacterPreview
	local data = IsFrame(preview) and preview.selectedSlotData
	return SlotFile(LocationSlot(type(data) == "table" and data.transmogLocation))
end

local function PaintDisplayButton(button)
	local refs = parts[button]
	if type(refs) ~= "table" then return end
	-- (SetNormalAtlas on each refresh: faded again)
	Fade(button:GetNormalTexture())
	local chosen = IsFrame(button.StateTexture) and button.StateTexture:IsShown()
	refs.wash:SetShown(chosen)
	refs.rim:SetVertexColor(T.RGBA(chosen and "accent" or "rimSoft"))
	refs.ring:SetVertexColor(T.RGBA(chosen and "accent" or "rimSoft"))
end

-- A display type button ("free" / "show equipped"): its art faded, our box (the chosen one cyan),
-- our ring around its round icon, our slot icon in the free one.
local function DressDisplayButton(button)
	if not IsFrame(button) or parts[button] then return end
	Fade(button:GetNormalTexture())
	Fade(button:GetPushedTexture())
	Fade(button:GetHighlightTexture())
	Fade(button.StateTexture) -- (its atlas set again and shown on the chosen one)
	local fill = Sliced(button, "fill", "BACKGROUND", -8, "raised")
	fill:SetAllPoints(button)
	local wash = Sliced(button, "fill", "BACKGROUND", -7, "accentSoft")
	wash:SetAllPoints(fill)
	wash:Hide()
	local rim = Sliced(button, "rim", "BORDER", -8, "rimSoft")
	rim:SetAllPoints(fill)
	Sliced(button, "rim", "HIGHLIGHT", 0, "rimStrong"):SetAllPoints(fill)
	local refs = {wash = wash, rim = rim}
	local frame = button.IconFrame
	if IsFrame(frame) then
		Fade(frame.Border) -- (its atlas set again by each refresh: alpha holds)
		local disc = frame:CreateTexture(nil, "BACKGROUND")
		disc:SetTexture(T.Texture("dot"))
		disc:SetSize(RING, RING)
		disc:SetPoint("CENTER")
		disc:SetVertexColor(T.RGBA("control"))
		local ring = frame:CreateTexture(nil, "OVERLAY")
		ring:SetTexture(T.Texture("ring"))
		ring:SetSize(RING, RING)
		ring:SetPoint("CENTER")
		refs.ring = ring
		local ours = Kit.SwapIcon(frame.Icon, false, DisplayIconFile)
		if ours then
			ours:ClearAllPoints()
			ours:SetPoint("CENTER", frame, "CENTER")
			ours:SetSize(DISPLAY_ICON, DISPLAY_ICON)
		end
	else
		refs.ring = rim -- (no icon frame: the rim takes both colours)
	end
	parts[button] = refs
	PaintDisplayButton(button)
end

local function PaintDisplayButtons(items)
	local types = items.DisplayTypes
	if not IsFrame(types) then return end
	PaintDisplayButton(types.DisplayTypeUnassignedButton)
	PaintDisplayButton(types.DisplayTypeEquippedButton)
end

local function DressItems(items)
	if not IsFrame(items) then return end
	F.Call(Kit.FilterDropdown, items.FilterButton)
	F.Call(DressSearch, items.SearchBox)
	F.Call(Kit.Dropdown, items.WeaponDropdown)
	F.Call(Kit.Dropdown, items.WeaponSheatheDropdown)
	F.Call(DressToggle, items.SecondaryAppearanceToggle)
	local title = items.ActiveSlotTitle
	if Kit.Font(title, "Title", "title", true) then
		Kit.Shadowed(title)
		Fade(items.Divider)
		local line = Skin.Line(items, "rimSoft", false, "OVERLAY")
		line:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -2)
		line:SetPoint("RIGHT", items, "RIGHT", -T.space.xl, 0)
	end
	local types = items.DisplayTypes
	if IsFrame(types) then
		F.Call(DressDisplayButton, types.DisplayTypeUnassignedButton)
		F.Call(DressDisplayButton, types.DisplayTypeEquippedButton)
		if type(items.RefreshDisplayTypeButtons) == "function" then
			hooksecurefunc(items, "RefreshDisplayTypeButtons", function(self) F.Call(PaintDisplayButtons, self) end)
		end
	end
	F.Call(DressPaged, items.PagedContent, DressItemCard)
end

local function DressSets(sets, newButton)
	if not IsFrame(sets) then return end
	F.Call(Kit.FilterDropdown, sets.FilterButton)
	F.Call(DressSearch, sets.SearchBox)
	F.Call(DressThreeSlice, newButton and sets.NewCustomSetButton)
	local paged = sets.PagedContent
	if IsFrame(paged) then Kit.Font(paged.NoEntriesText, "Body", "textMuted", true) end
	F.Call(DressPaged, paged, DressSetCard)
end

-- the situations' dropdowns (a pool filled again by Init on each show): our box, the title in our
-- font (its colour, gold or grey, stays the game's)
local function DressSituationRows(situations)
	local pool = situations.SituationFramePool
	if type(pool) ~= "table" or type(pool.EnumerateActive) ~= "function" then return end
	for row in pool:EnumerateActive() do
		if IsFrame(row) and not parts[row] then
			parts[row] = true
			F.Call(Kit.Dropdown, row.Dropdown)
			Kit.Font(row.Title, "Body", nil, true)
		end
	end
end

local function DressSituations(situations)
	if not IsFrame(situations) then return end
	Kit.Font(situations.DescriptionText, "Body", "text", true)
	F.Call(DressThreeSlice, situations.DefaultsButton)
	F.Call(DressThreeSlice, situations.ApplyButton)
	F.Call(DressToggle, situations.EnabledToggle)
	local box = situations.Situations
	if IsFrame(box) and not parts[box] then
		Fade(box.Background)
		parts[box] = Card(box)
	end
	F.Call(DressSituationRows, situations)
	if type(situations.Init) == "function" then
		hooksecurefunc(situations, "Init", function(self) F.Call(DressSituationRows, self) end)
	end
end

local function DressWardrobe(wardrobe)
	if not IsFrame(wardrobe) then return end
	Fade(wardrobe.Background)
	local headers = wardrobe.TabHeaders
	if IsFrame(headers) and type(headers.tabs) == "table" then
		for _, tab in ipairs(headers.tabs) do F.Call(DressTab, tab) end
	end
	local content = wardrobe.TabContent
	if not IsFrame(content) then return end
	F.Call(PlaceTabs, headers, content)
	Fade(content.Background)
	Fade(content.Border)
	if not parts[content] then
		-- (CARD_GAP right of the model's backdrop, EDGE inside the window's right and bottom)
		local fill = Card(content)
		fill:ClearAllPoints()
		fill:SetPoint("TOPLEFT", content, "TOPLEFT", CARD_GAP, 0)
		fill:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -EDGE, EDGE)
		parts[content] = fill
	end
	F.Call(DressItems, content.ItemsFrame)
	F.Call(DressSets, content.SetsFrame, false)
	F.Call(DressSets, content.CustomSetsFrame, true)
	F.Call(DressSituations, content.SituationsFrame)
end


--[[ The outfit icon picker (OutfitPopup) ]]--

-- an icon cell's rim: cyan on the selected icon (the game's SelectedTexture, faded, followed)
local function PaintIconCell(button)
	local rim = parts[button]
	if not IsFrame(rim) then return end
	local selected = IsFrame(button.SelectedTexture) and button.SelectedTexture:IsShown()
	rim:SetVertexColor(T.RGBA(selected and "accent" or "rimSoft"))
end

-- An icon cell (SelectorButtonTemplate, 36 x 36: the empty slot art in BACKGROUND, Icon the
-- normal texture, SelectedTexture shown by UpdateSelectedTexture, Highlight) and the selected
-- icon's button (the same pieces, no SelectedTexture): the game's art faded, the icon cropped in
-- our square box (gold rim under the mouse, cyan on the selected one). Called for every cell the
-- grid shows after each of its updates (cells are reused while scrolling): dressed once, the
-- icon cropped again.
local function DressIconCell(button)
	local icon = IsFrame(button) and button.Icon
	if not (IsFrame(icon) and icon:IsObjectType("Texture")) then return end
	Crop(icon)
	if parts[button] then
		PaintIconCell(button)
		return
	end
	for _, region in ipairs({button:GetRegions()}) do
		if region ~= icon and region:IsObjectType("Texture") and region:GetDrawLayer() == "BACKGROUND" then
			region:SetAlpha(0)
		end
	end
	Fade(button.SelectedTexture)
	Fade(button.Highlight)
	Fade(button:GetHighlightTexture())
	parts[button] = Kit.IconBox(button, icon, ICON_OUTSET)
	Kit.FollowShown(button.SelectedTexture, function() PaintIconCell(button) end)
	PaintIconCell(button)
end

-- the name box: our input box, its rim cyan while it has the focus
local function PaintNameBox(box)
	local refs = parts[box]
	if type(refs) ~= "table" or not refs.rim then return end
	local style = Skin.styles.control[box:HasFocus() and "focus" or "normal"]
	refs.fill:SetVertexColor(T.RGBA(style[1]))
	refs.rim:SetVertexColor(T.RGBA(style[2]))
end

-- The name's edit box (its IconSelectorPopupName Left / Middle / Right art, 29 high from its
-- top): that art faded, our input box INPUT_H high, centred on the edit box.
local function DressNameBox(box)
	if not IsFrame(box) or parts[box] then return end
	Fade(box.IconSelectorPopupNameLeft)
	Fade(box.IconSelectorPopupNameMiddle)
	Fade(box.IconSelectorPopupNameRight)
	local fill = Sliced(box, "fill", "BACKGROUND", -8)
	fill:SetPoint("LEFT", box, "LEFT", -INPUT_PAD, 0)
	fill:SetPoint("RIGHT", box, "RIGHT", INPUT_PAD, 0)
	fill:SetHeight(INPUT_H)
	local rim = Sliced(box, "rim", "BORDER", -8)
	rim:SetAllPoints(fill)
	parts[box] = {fill = fill, rim = rim}
	local function Repaint(self) F.Call(PaintNameBox, self) end
	box:HookScript("OnEditFocusGained", Repaint)
	box:HookScript("OnEditFocusLost", Repaint)
	PaintNameBox(box)
end

-- a panel button's box in its style's colours, the disabled ones while the game disables it
-- (Okay, while the name is empty)
local function PaintPanelButton(button)
	local refs = parts[button]
	if type(refs) ~= "table" or not refs.rim then return end
	local colors = Skin.styles[refs.style][button:IsEnabled() and "normal" or "disabled"]
	refs.fill:SetVertexColor(T.RGBA(colors[1]))
	refs.rim:SetVertexColor(T.RGBA(colors[2]))
end

-- UIPanelButtonNoTooltipTemplate (Left / Middle / Right, swapped by state: the alpha holds) in
-- our box (style: "primary" for Okay, the popup's main button, else "button"; gold rim on hover)
local function DressPanelButton(button, style)
	if not IsFrame(button) or parts[button] then return end
	Fade(button.Left)
	Fade(button.Middle)
	Fade(button.Right)
	Fade(button:GetHighlightTexture())
	local fill = Sliced(button, "fill", "BACKGROUND", -8)
	fill:SetAllPoints(button)
	local rim = Sliced(button, "rim", "BORDER", -8)
	rim:SetAllPoints(fill)
	Sliced(button, "rim", "HIGHLIGHT", 0, "rimStrong"):SetAllPoints(fill)
	parts[button] = {fill = fill, rim = rim, style = style or "button"}
	local function Repaint(self) F.Call(PaintPanelButton, self) end
	for _, method in ipairs({"Enable", "Disable", "SetEnabled"}) do hooksecurefunc(button, method, Repaint) end
	PaintPanelButton(button)
end

-- our body goes under frames made at a fixed frame level (XML), or its dark body would cover
-- them (raising the window moves both alike)
local function BodyUnder(body, frames)
	local lowest
	for _, frame in ipairs(frames) do
		if IsFrame(frame) then
			local level = frame:GetFrameLevel()
			if not lowest or level < lowest then lowest = level end
		end
	end
	if lowest and body:GetFrameLevel() >= lowest then body:SetFrameLevel(math.max(0, lowest - 1)) end
end

-- on each show and Update: the selection frame's art faded again (a nine-slice layout applied
-- again would bring it back), the selected icon cropped again
local function RefreshPopup(popup)
	local border = popup.BorderBox
	if not IsFrame(border) then return end
	FadeRegions(border)
	local area = border.SelectedIconArea
	if IsFrame(area) then DressIconCell(area.SelectedIconButton) end
end

-- The popup (TransmogOutfitPopupMixin < IconSelectorPopupFrameTemplate, strata HIGH, shown by
-- the outfit list's new / edit actions): BG (black, 80%) faded, our window body (shadow, gold
-- rim) with a line under the name and selected icon; BorderBox (SelectionFrameTemplate, a
-- nine-slice panel at frame level 50: its art faded, the Okay / Cancel buttons ours, Okay the
-- main one), the edit box, the dropdown, the texts in our fonts; the icon list
-- (ScrollBoxSelectorTemplate: a grid ScrollBox made on its first show, MinimalScrollBar) our
-- scroll bar and every cell in our box (Kit.EachElement: after each of the grid's updates).
local function DressPopup(popup)
	if not IsFrame(popup) or parts[popup] then return end
	local border, selector = popup.BorderBox, popup.IconSelector
	if not IsFrame(border) then return end
	Fade(popup.BG)
	local body = Kit.Body(popup, POPUP_HEADER)
	BodyUnder(body, {border, selector})
	F.Call(DressPanelButton, border.OkayButton, "primary")
	F.Call(DressPanelButton, border.CancelButton)
	F.Call(DressNameBox, border.IconSelectorEditBox)
	F.Call(Kit.Dropdown, border.IconTypeDropdown)
	Kit.Font(border.EditBoxHeaderText, "Body", "text")
	Kit.Font(border.IconSelectionText, "Body", "text")
	local area = border.SelectedIconArea
	if IsFrame(area) then
		local texts = area.SelectedIconText
		if IsFrame(texts) then Kit.Font(texts.SelectedIconHeader, "Body", "title") end
	end
	if IsFrame(selector) then
		F.Call(Kit.ScrollBar, selector.ScrollBar)
		Kit.EachElement(selector.ScrollBox, DressIconCell)
	end
	RefreshPopup(popup)
	popup:HookScript("OnShow", function(self) F.Call(RefreshPopup, self) end)
	if type(popup.Update) == "function" then
		hooksecurefunc(popup, "Update", function(self) F.Call(RefreshPopup, self) end)
	end
end


--[[ Window ]]--

local function DressFrame()
	local body = Kit.Body(window, TITLE_H)
	Fade(window.NineSlice)
	FadeRegions(window) -- Bg, TopTileStreaks
	F.Call(Kit.Medallion, window)
	F.Call(Kit.PaintMedallion, window, MEDAL_ICON)
	Kit.Title(window)
	Kit.TitleButton(window.CloseButton, Kit.TITLE_RIGHT, "close")
	-- (the columns are made at frame level 1)
	BodyUnder(body, {window.OutfitCollection, window.CharacterPreview, window.WardrobeCollection})
	-- a thin gold line where the game's divider bar was, just inside the outfits' right edge, as
	-- long as the model's backdrop beside it (which starts on that edge; the wardrobe's card has
	-- its own rim)
	local outfits = window.OutfitCollection
	if IsFrame(outfits) then
		local line = Skin.Line(body, "rimSoft", true, "BORDER")
		line:SetPoint("TOP", outfits, "TOPRIGHT", -1, -1)
		line:SetPoint("BOTTOM", outfits, "BOTTOMRIGHT", -1, EDGE - COLUMN_BOTTOM)
	end
end


--[[ Setup ]]--

local function Setup()
	if dressed then return end
	local frame = _G.TransmogFrame
	-- not the frames we know: nothing is touched
	if not (IsFrame(frame) and IsFrame(frame.OutfitCollection) and IsFrame(frame.CharacterPreview)
		and IsFrame(frame.WardrobeCollection) and type(frame.TitleContainer) == "table") then
		return
	end
	if Kit.MustWait(frame) then -- (only a protected window waits out combat: Kit.MustWait)
		F:RegisterEventOnce("PLAYER_REGEN_ENABLED", function() F.Call(Setup) end)
		return
	end
	dressed = true
	window = frame

	-- (each part on its own: one that fails leaves the others dressed)
	F.Call(DressFrame)
	F.Call(DressOutfits, window.OutfitCollection)
	F.Call(DressPreview, window.CharacterPreview)
	F.Call(DressWardrobe, window.WardrobeCollection)
	F.Call(DressPopup, window.OutfitPopup)
end

function Transmog.Apply()
	Kit.WhenLoaded("Blizzard_Transmog", function() F.Call(Setup) end)
end

F.Skins:Register("transmog", Transmog)
