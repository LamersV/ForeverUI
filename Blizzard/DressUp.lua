--[[
	ForeverUI - DressUp: the dressing room in our look (see Blizzard/Core.lua for the rules)

	One window like ours (Blizzard/Window.lua): dark body, thin gold rim, a line under the title,
	our close button (and our expand / condense box when the game shows it); the player's portrait
	as a medallion in the top left corner (Kit.Medallion).
	  * the model on our backdrop (Kit.ModelBackdrop: a dark gradient, a soft cyan halo behind the
	    figure, a shadow on the floor) in place of the race picture; its zoom / rotate / reset
	    buttons in our boxes with our glyphs (Kit.ModelControls)
	  * the outfit dropdown and its Save button, the Link, Reset and Close buttons in our boxes;
	    the appearance list button a square box of ours with a chevron pointing where the list
	    goes (right: open it, left: close it)
	  * the appearance list (CustomSetDetailsPanel) and the set list (SetSelectionPanel) beside
	    the window on our card, their icons cropped; the set rows in our row boxes (hover, the
	    selected one cyan), our scroll bar
	  * the small dressing room beside the auction house (SideDressUpFrame) on our body, its
	    model on our backdrop, its buttons ours
	What everything does stays the game's; the purple "hidden" eye and the item borders of the
	appearance list stay the game's.

	What this client's code is (Blizzard_UIPanels_Game, Mainline/DressUpFrames.xml / .lua; the
	Camelot override DressUpFramesOverrides.lua turns the class backgrounds off: the race picture
	is used):
	  * DressUpFrame (ButtonFrameTemplateMinimizable, 450 x 545: NineSlice, PortraitContainer, Bg,
	    TopTileStreaks, TitleContainer, CloseButton, Inset; MaximizeMinimizeFrame (Maximize /
	    MinimizeButton: atlas states)); ModelBackground (a texture of the window, hidden by
	    SetDressUpBackground); ModelScene (BGTopLeft / TopRight / BottomLeft / BottomRight: their
	    file and shown state set by SetDressUpBackground; ControlFrame); CustomSetDropdown
	    (WardrobeCustomSetDropdownTemplate < WowStyle1DropdownTemplate, SaveButton:
	    UIPanelButtonTemplate); ToggleCustomSetDetailsButton (atlas states); DressUpFrameCancelButton,
	    ResetButton, LinkButton (UIPanelButtonTemplate)
	  * CustomSetDetailsPanel: BlackBackground, ClassBackground (its alpha set on show), an
	    unnamed frame atlas; slots from slotPool (DressUpCustomSetSlotFrameTemplate: Icon (alpha
	    and desaturation set by SetDetails), IconBorder (an atlas by quality), HiddenIcon, Name),
	    filled by Refresh (followed on the panel)
	  * SetSelectionPanel (DressUpFrameTransmogSetTemplate: BlackBackground, Border, SetName,
	    ScrollBox of DressUpFrameTransmogSetButtonTemplate (BackgroundTexture, Icon, SelectedTexture,
	    HighlightTexture, IconBorder, ItemSlot, ItemName), ScrollBar)
	  * SideDressUpFrame (187 x 389: two file textures, BGTopLeft / BGBottomLeft; ModelScene with
	    its ControlFrame; ResetButton; $parentCloseButton (UIPanelCloseButton) with a corner art)

	Taint: as every skin, only looks: our textures are made on the game's frames but kept in
	Kit.parts; art is faded with alpha 0 (held by a hook on SetAlpha for the class background);
	hooks are hooksecurefunc only (the details panel's Refresh, the set rows' SelectedTexture
	shown state, each scroll box's Update) and HookScript (the details panel's OnShow / OnHide,
	for the list button's chevron). Nothing is moved or sized. The first pass waits for the end
	of combat.
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local Kit = F.SkinKit
local IsFrame, Fade, FadeRegions, Sliced, Glyph = Kit.IsFrame, Kit.Fade, Kit.FadeRegions, Kit.Sliced, Kit.Glyph

F.AddStrings({
	OPT_SKIN_DRESSUP = "Dressing room in ForeverUI's look",
	OPT_SKIN_DRESSUP_TIP = "The dressing room (and the small one beside the auction house) like ForeverUI's windows: dark body, the model on our backdrop, our buttons, dropdown and lists.",
}, {
	OPT_SKIN_DRESSUP = "Provador no visual do ForeverUI",
	OPT_SKIN_DRESSUP_TIP = "O provador (e o pequeno ao lado da casa de leilões) como as janelas do ForeverUI: fundo escuro, o modelo no nosso fundo, nossos botões, lista suspensa e listas.",
})

local DressUp = {}
local parts = Kit.parts
local window -- DressUpFrame
local dressed = false

local TITLE_H = 22 -- the title bar (the dropdown starts 28 down)
local LIST_BUTTON = 22 -- our square box on the appearance list button (27 x 25)
local CHEVRON = 10
-- the expand / condense box: right of it to the button's right edge (the button sits just left of
-- the close button, whose box is Kit.TITLE_RIGHT in), and its glyphs (1-pixel segments on 12 x 12)
local MAXMIN_RIGHT = 2
local EXPAND = {{2, 2, 8, 1}, {2, 9, 8, 1}, {2, 2, 1, 8}, {9, 2, 1, 8}}
local CONDENSE = {{2, 2, 8, 1}}
local SCENE_BACKGROUNDS = {"BGTopLeft", "BGTopRight", "BGBottomLeft", "BGBottomRight"}


--[[ Pieces ]]--

-- Our card on frame over region's rect.
local function Card(frame, region)
	local fill = Sliced(frame, "fill", "BACKGROUND", -8, "surface")
	fill:SetAllPoints(region or frame)
	Sliced(frame, "rim", "BORDER", -8, "edge"):SetAllPoints(fill)
	return fill
end

local function Crop(icon)
	if IsFrame(icon) and icon.SetTexCoord then icon:SetTexCoord(Kit.CROP, 1 - Kit.CROP, Kit.CROP, 1 - Kit.CROP) end
end

-- A model scene: the game's picture faded, our backdrop, our control buttons.
local function DressScene(scene)
	if not IsFrame(scene) then return end
	local fade = {}
	for _, key in ipairs(SCENE_BACKGROUNDS) do fade[#fade + 1] = scene[key] end
	F.Call(Kit.ModelBackdrop, scene, fade)
	F.Call(Kit.ModelControls, scene.ControlFrame)
end


--[[ The appearance list and the set list ]]--

-- the list button's chevron: where the list goes
local function PaintListButton()
	local button = window.ToggleCustomSetDetailsButton
	local chevrons = IsFrame(button) and parts[button]
	if type(chevrons) ~= "table" then return end
	local panel = window.CustomSetDetailsPanel
	local open = IsFrame(panel) and panel:IsShown()
	for _, chevron in ipairs(chevrons) do Kit.PointChevron(chevron, open and "left" or "right") end
end

local function DressListButton(button)
	if not IsFrame(button) or parts[button] then return end
	Fade(button:GetNormalTexture())
	Fade(button:GetPushedTexture())
	Fade(button:GetHighlightTexture())
	local fill = Kit.ButtonBox(button, nil, nil, LIST_BUTTON)
	local chevrons = {}
	for _, layer in ipairs({"OVERLAY", "HIGHLIGHT"}) do
		local chevron = Glyph(button, "chevron", CHEVRON, layer, 1, layer == "OVERLAY" and "textMuted" or "text")
		chevron:SetPoint("CENTER", fill)
		chevrons[#chevrons + 1] = chevron
	end
	parts[button] = chevrons
end

-- the slots the panel shows (from its pool, filled again by each Refresh): icons cropped
local function DressSlots(panel)
	local pool = panel.slotPool
	if type(pool) ~= "table" or type(pool.EnumerateActive) ~= "function" then return end
	for slot in pool:EnumerateActive() do
		if IsFrame(slot) and not parts[slot] then
			parts[slot] = true
			Crop(slot.Icon)
		end
	end
end

local function DressDetailsPanel(panel)
	if not IsFrame(panel) or parts[panel] then return end
	FadeRegions(panel) -- the black background, the frame art
	Kit.Hold(panel.ClassBackground) -- (its alpha set on each show)
	parts[panel] = Card(panel, IsFrame(panel.BlackBackground) and panel.BlackBackground or panel)
	if type(panel.Refresh) == "function" then
		hooksecurefunc(panel, "Refresh", function() F.Call(DressSlots, panel) end)
	end
	panel:HookScript("OnShow", function() F.Call(PaintListButton) end)
	panel:HookScript("OnHide", function() F.Call(PaintListButton) end)
	F.Call(DressSlots, panel)
end

-- A set row: its art faded, our row box, our hover, the selected one cyan (the game's
-- SelectedTexture followed).
local function DressSetRow(row)
	if parts[row] or not row:IsObjectType("Button") then return end
	Fade(row.BackgroundTexture)
	Fade(row.HighlightTexture)
	Fade(row.SelectedTexture)
	local fill = Sliced(row, "fill", "BACKGROUND", -8, "surface")
	fill:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -1)
	fill:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, 1)
	local rim = Sliced(row, "rim", "BORDER", -8, "edge")
	rim:SetAllPoints(fill)
	local wash = Sliced(row, "fill", "BACKGROUND", -7, "accentSoft")
	wash:SetAllPoints(fill)
	wash:Hide()
	Kit.RowHover(row, fill)
	local function Paint(shown)
		wash:SetShown(shown)
		rim:SetVertexColor(T.RGBA(shown and "accent" or "edge"))
	end
	if IsFrame(row.SelectedTexture) then
		Kit.FollowShown(row.SelectedTexture, Paint)
		Paint(row.SelectedTexture:IsShown())
	end
	Crop(row.Icon)
	parts[row] = fill
end

local function DressSetPanel(panel)
	if not IsFrame(panel) or parts[panel] then return end
	Fade(panel.BlackBackground)
	Fade(panel.Border)
	parts[panel] = Card(panel, IsFrame(panel.BlackBackground) and panel.BlackBackground or panel)
	F.Call(Kit.ScrollBar, panel.ScrollBar)
	Kit.EachElement(panel.ScrollBox, function(row) F.Call(DressSetRow, row) end)
end


--[[ Window ]]--

local function DressMaxMin(frame)
	if not IsFrame(frame) then return end
	F.Call(Kit.TitleButton, frame.MaximizeButton, MAXMIN_RIGHT, EXPAND)
	F.Call(Kit.TitleButton, frame.MinimizeButton, MAXMIN_RIGHT, CONDENSE)
end

local function DressFrame()
	Kit.Body(window, TITLE_H)
	Fade(window.NineSlice)
	FadeRegions(window) -- Bg, TopTileStreaks, ModelBackground
	Kit.FadeInset(window.Inset)
	F.Call(Kit.Medallion, window)
	Kit.Title(window)
	Kit.TitleButton(window.CloseButton, Kit.TITLE_RIGHT, "close")
	F.Call(DressMaxMin, window.MaximizeMinimizeFrame)
	DressScene(window.ModelScene)
	local dropdown = window.CustomSetDropdown
	if IsFrame(dropdown) then
		F.Call(Kit.Dropdown, dropdown)
		F.Call(Kit.PanelButton, dropdown.SaveButton)
	end
	for _, button in ipairs({_G.DressUpFrameCancelButton, window.ResetButton, window.LinkButton}) do
		F.Call(Kit.PanelButton, button)
	end
	F.Call(DressListButton, window.ToggleCustomSetDetailsButton)
	F.Call(DressDetailsPanel, window.CustomSetDetailsPanel)
	F.Call(DressSetPanel, window.SetSelectionPanel)
	PaintListButton()
end

-- The small dressing room beside the auction house: its art faded (frame textures and the close
-- button's corner), our body, its model, buttons.
local function DressSide(side)
	if not IsFrame(side) or parts[side] then return end
	FadeRegions(side)
	local body = CreateFrame("Frame", nil, side)
	body:SetAllPoints(side)
	body:SetFrameLevel(side:GetFrameLevel())
	Skin.Window(body)
	parts[side] = body
	DressScene(side.ModelScene)
	F.Call(Kit.PanelButton, side.ResetButton)
	local close = _G.SideDressUpFrameCloseButton
	if IsFrame(close) then Kit.TitleButton(close, Kit.TITLE_RIGHT, "close") end
end


--[[ Setup ]]--

local function Setup()
	if dressed then return end
	window = _G.DressUpFrame
	-- not the frames we know: nothing is touched
	if not (IsFrame(window) and IsFrame(window.ModelScene) and IsFrame(window.CustomSetDetailsPanel)) then return end
	if Kit.MustWait(window) then -- (only a protected window waits out combat: Kit.MustWait)
		F:RegisterEventOnce("PLAYER_REGEN_ENABLED", function() F.Call(Setup) end)
		return
	end
	dressed = true

	-- (each part on its own: one that fails leaves the others dressed)
	F.Call(DressFrame)
	F.Call(DressSide, _G.SideDressUpFrame)
end

function DressUp.Apply()
	F.Call(Setup) -- (Setup waits out combat itself when it must)
end

F.Skins:Register("dressup", DressUp)
