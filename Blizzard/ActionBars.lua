--[[
	ForeverUI - ActionBars: the game's action buttons in our look (see Blizzard/Core.lua for the rules)

	The buttons are secure and used in combat, so this file only changes how they look: the
	icon cut where the game's frame art ends, that art at alpha 0, our rounded dark box and thin rim
	on the icon's edge, the checked/hover glows tinted, and the key, count and macro-name texts in
	the theme's number font. Everything else (pushed state, cooldown swipes, flash, autocast,
	spell alert glow, equipped-item border, range and usability colours) is the game's.

	The box behind the icon is see-through: its opacity is the "buttonAlpha" option of the
	skins page (default 40%, live: Refresh repaints every box), so an empty slot is a quiet
	dark glass instead of a black square. The gold rim is not: it stays clearly visible (RIM_ALPHA),
	an empty slot's a little fainter: the button's own update decides, see below.

	What the game does with these buttons (Blizzard_ActionBar, Shared/ActionButton.lua,
	Mainline/ActionButtonTemplate.xml and Camelot/ActionButtonOverrides.lua, read from this
	client's files; on Mainline/ActionButtonOverrides.lua, "AllowLoadGameType mainline", see the
	note at the end of this list):
	  * every button of every bar (main, the six extra bars, pet, stance) is created in its
	    bar's OnLoad (Shared/ActionBar.lua), before login; enabling a bar later only shows it,
	    so one pass at login reaches them all
	  * the frame art is the NormalTexture ("UI-HUD-ActionBar-IconFrame", OVERLAY) and the
	    SlotArt / SlotBackground textures (BACKGROUND, both shown by the template); UpdateButtonArt
	    is the empty Shared/ActionButton.lua base or the Mainline override that swaps the atlas and
	    shows / hides the slot textures; neither sets their alpha, so alpha 0 holds, and
	    UpdateButtonArt is followed (hooksecurefunc on each button) to set it again anyway
	  * the icon's rounded IconMask is left as it is; our own mask is added next to it (the
	    game never removes masks from the icon), so the icon shows inside both
	  * the CheckedTexture's alpha is set by the game (0.5 / 1 for attack and pet actions):
	    only its colour is changed here; the HighlightTexture is never touched by the game
	  * the key text's colour is set with SetVertexColor (grey in range, red out of range) by
	    ActionButton_UpdateRangeIndicator (a global, also used by the pet bar): its text colour
	    goes to white, so the vertex colour alone decides, and after that function our muted
	    grey replaces the game's grey when the action is in range (red is left alone)
	  * no code of the game sets the fonts of HotKey / Count / Name
	  * an empty slot is one whose icon the game hides: ActionBarActionButtonMixin:Update
	    (Shared/ActionButton.lua) shows the icon when the action has a texture and hides it
	    otherwise, PetActionButtonMixin:UpdateButtonState (Shared/PetActionBar.lua) the same for
	    the pet bar; both are followed (hooksecurefunc on each button) and only read
	    icon:IsShown() to pick our rim's colour (stance buttons are never empty while shown);
	    Update also gives an empty slot's key ACTIONBAR_HOTKEY_FONT_COLOR, so after it the key
	    gets our muted grey again unless it carries the range function's RED_FONT_COLOR
	  * note: files marked "AllowLoadGameType mainline" seem to load on this client too
	    (Blizzard_MainMenuBarBagButtons' Camelot file overrides mixins only its "mainline" files
	    define, and some TOC entries add "ExcludeLoadGameType camelot" to keep one out), so the
	    Mainline UpdateButtonArt above may well run here; either way the alpha holds

	The other buttons and the bars' art (same files, plus Blizzard_Flyout and
	Blizzard_OverrideActionBar, read from this client):
	  * PossessButton1..2 (PossessActionBar, SmallActionButtonTemplate: only SetTexture and
	    SetVertexColor on the icon), OverrideActionBarButton1..6 (the vehicle / override bar,
	    ActionBarButtonTemplate) and ExtraActionButton1 (its "style" art only gets SetTexture;
	    Camelot has no extra bar, the button is dressed in case) get the same dress
	  * the flyout arrow of a button holding a flyout (FlyoutButtonMixin: Arrow, shown by
	    UpdateArrowShown, turned by UpdateArrowRotation with texture coordinates, its atlas
	    swapped by UpdateArrowTexture; none sets its alpha) is at alpha 0 and our chevron sits on
	    its centre: both functions are followed (hooksecurefunc on each button) to show / hide and
	    turn ours. BorderShadow (shown while the popup is open) is at alpha 0
	  * SpellFlyout (the popup of forms, portals, pets...): its buttons come from a pool in
	    :Toggle (SpellFlyoutPopupButtonTemplate, SmallActionButtonTemplate's look): :Toggle is
	    followed (hooksecurefunc on SpellFlyout) to dress the new ones. Its Background pieces
	    (Start / End / Vertical / HorizontalMiddle) only get points, rotation (coordinates),
	    SetShown and SetVertexColor (SetBorderColor): alpha 0 holds; our panel is in their place
	  * main bar (MainActionBar): BorderArt (only Hide / SetScale by code), the end caps'
	    Texture (SetAtlas by faction) and the dividers (frames of its Horizontal / Vertical
	    DividersPool, acquired again by UpdateDividers, which is followed) at alpha 0; the page
	    arrows (UpButton / DownButton: atlases from the XML, never set again) at alpha 0 inside
	    our small boxes with our chevron; the page number (ActionBarPageNumber.Text, only
	    SetText) in the number font
	  * OverrideActionBar: the frame pieces of its skin (_BG, end caps, border, dividers, the
	    micro / button / exit backgrounds) only get SetTexture (SetSkin): alpha 0, our panel in
	    their place; the pitch, leave, health, power and xp art stay the game's
	  * Blizzard/TotemBar.lua dresses the shaman totem bar with the helpers below
	    (F.ActionButtons)

	Taint: our textures are made on the buttons but kept in our own weak table (no field is
	written on a button); hooks are hooksecurefunc only (the global range function and each
	button's UpdateButtonArt and Update / UpdateButtonState); nothing of the game's is shown,
	hidden, moved, sized, scripted or given attributes. The pass waits for the end of combat
	when the game loads in combat. Hub/ActionBars.lua's mana-cost text (its own font string on
	the button) is not touched.
--]]

local _, F = ...
local T = F.Theme

local SLICE = T.slice.box
local OUTSET = 2 -- the small boxes' reach past their frame (arrows, panels)
-- An action button's visible icon is the game's: its frame art covers the icon's outer few
-- pixels, and the cooldown swipe is drawn that far inside the icon (ActionButtonTemplate.xml:
-- 3 px of a 45 px icon). With the frame art at alpha 0 the whole icon showed and the buttons
-- looked bigger than their cooldown. Our own mask (added to the icon, the game's rounded mask
-- kept) cuts the icon at the cooldown's edge, and our box (fill and rim) is that same rect.
-- The cut also takes off the dark border painted in the icon art, so the icon is not cropped.
local ICON_INSET = 3 -- when the cooldown's inset cannot be read
-- The small buttons (totem, stance, pet, possess: icons under SMALL_ICON px) looked too small
-- and too far apart with the full cut: their box reaches SMALL_GROW px past the cooldown's edge
-- on each side (the cooldown then ends just inside our rim).
local SMALL_ICON, SMALL_GROW = 40, 2
local CROP = 0.08 -- of the icon's width, on each side (the totem bar's list icons)
local NUMBER_FONT = T.font.Number:GetFont()
local IsSecret = F.IsSecret or function() return false end
-- the rim of an action button: the gold rim at RIM_ALPHA (clearly visible whatever the box's
-- buttonAlpha), an empty slot's at EMPTY_RIM_ALPHA
local RIM_ALPHA, EMPTY_RIM_ALPHA = 0.85, 0.5
local TINT_ALPHA, TINT_EMPTY_ALPHA = 0.9, 0.55 -- a tinted rim (the totem elements), filled / empty

-- name prefix, number of buttons (Shared/ActionBar.lua names them; a missing one is skipped)
local BARS = {
	{"ActionButton", 12},
	{"MultiBarBottomLeftButton", 12},
	{"MultiBarBottomRightButton", 12},
	{"MultiBarRightButton", 12},
	{"MultiBarLeftButton", 12},
	{"MultiBar5Button", 12},
	{"MultiBar6Button", 12},
	{"MultiBar7Button", 12},
	{"PetActionButton", 10},
	{"StanceButton", 10},
	{"PossessButton", 2},
	{"OverrideActionBarButton", 6},
	{"ExtraActionButton", 1},
}

-- the vehicle / override bar's frame pieces (OverrideActionBar.lua's textureList, less the
-- pitch, leave and unit bars art); looked up on the bar, then on its pitch and leave frames
local OVERRIDE_ART = {
	"_BG", "EndCapL", "EndCapR", "_Border", "Divider1", "Divider2", "Divider3", "ExitBG",
	"MicroBGL", "MicroBGR", "_MicroBGMid", "ButtonBGL", "ButtonBGR", "_ButtonBGMid",
}

local ActionBars = {}
local dressed = setmetatable({}, {__mode = "k"}) -- button -> {fill, rim, hotkey, chevron, tint}
local fills = setmetatable({}, {__mode = "k"}) -- every box fill painted with buttonAlpha -> true
local panels = setmetatable({}, {__mode = "k"}) -- frame -> true (our panel made)
local fillAlpha = F.Skins.defaults.buttonAlpha -- the box's opacity (the skins page's buttonAlpha)
local passes = {} -- other files' dress passes (Blizzard/TotemBar.lua), run with ours


--[[ Pieces ]]--

local function IsFrame(frame)
	return type(frame) == "table" and type(frame.GetObjectType) == "function"
		and not (frame.IsForbidden and frame:IsForbidden())
end

-- A theme texture on a frame, nine-sliced, outset (default OUTSET) past the edges of around
-- (default: the frame itself) (as Theme/Skin.lua's boxes, without writing fields on the frame).
local function SlicedTexture(button, file, layer, sublevel, outset, around)
	outset = outset or OUTSET
	around = around or button
	local texture = button:CreateTexture(nil, layer, nil, sublevel)
	texture:SetTexture(T.Texture(file))
	if texture.SetTextureSliceMargins then
		texture:SetTextureSliceMargins(SLICE, SLICE, SLICE, SLICE)
		if Enum.UITextureSliceMode then
			texture:SetTextureSliceMode(Enum.UITextureSliceMode.Stretched)
		end
	elseif file == "fill" then
		texture:SetColorTexture(1, 1, 1, 1) -- (no nine-slice on this client: square corners)
	end
	texture:SetPoint("TOPLEFT", around, "TOPLEFT", -outset, outset)
	texture:SetPoint("BOTTOMRIGHT", around, "BOTTOMRIGHT", outset, -outset)
	-- (our own texture: kept out of a layout frame's size, as SpellFlyout's ResizeLayoutFrame
	-- counts its regions, SharedXML/LayoutFrame.lua)
	texture.ignoreInLayout = true
	return texture
end

-- Our box on a small button that is not an action button: the glass fill (buttonAlpha), the
-- soft rim and the gold rim the game shows on mouse-over (HIGHLIGHT layer).
local function Box(frame, outset)
	local fill = SlicedTexture(frame, "fill", "BACKGROUND", -8, outset)
	fill:SetVertexColor(T.RGBA("control", fillAlpha))
	fills[fill] = true
	local rim = SlicedTexture(frame, "rim", "BORDER", -8, outset)
	rim:SetVertexColor(T.RGBA("rimSoft"))
	local hover = SlicedTexture(frame, "rim", "HIGHLIGHT", 7, outset)
	hover:SetVertexColor(T.RGBA("rimStrong"))
	return fill, rim
end

-- Our panel behind a bar or a popup (in the place of the game's art), once per frame.
local function Panel(frame, outset)
	if panels[frame] then return end
	panels[frame] = true
	SlicedTexture(frame, "fill", "BACKGROUND", -8, outset or 0):SetVertexColor(T.RGBA("window", 0.9))
	SlicedTexture(frame, "rim", "BORDER", -8, outset or 0):SetVertexColor(T.RGBA("rimSoft"))
end

local function Fade(texture)
	if type(texture) == "table" and type(texture.SetAlpha) == "function" then texture:SetAlpha(0) end
end

-- Our chevron (the art points down), turned to point "up", "down", "left" or "right"
-- (texture corners UL, LL, UR, LR, as Blizzard/SpellBook.lua).
local function PointChevron(icon, direction)
	if direction == "up" then
		icon:SetTexCoord(0, 1, 1, 0)
	elseif direction == "right" then
		icon:SetTexCoord(1, 0, 0, 0, 1, 1, 0, 1)
	elseif direction == "left" then
		icon:SetTexCoord(0, 1, 1, 1, 0, 0, 1, 0)
	else
		icon:SetTexCoord(0, 1, 0, 1)
	end
end

local function Chevron(frame, size, direction, layer, sublevel, token)
	local icon = frame:CreateTexture(nil, layer or "OVERLAY", nil, sublevel)
	icon:SetTexture(T.Texture("chevron"))
	icon:SetSize(size, size)
	icon:SetVertexColor(T.RGBA(token or "textMuted"))
	PointChevron(icon, direction)
	return icon
end

-- A small arrow button (page up / down, the totem bar's flyout openers): the game's textures
-- at alpha 0, our box, our chevron, a lighter chevron on mouse-over.
local function ArrowButton(button, direction, outset)
	if not IsFrame(button) or panels[button] then return end
	panels[button] = true
	Fade(button:GetNormalTexture())
	Fade(button:GetPushedTexture())
	Fade(button.GetDisabledTexture and button:GetDisabledTexture())
	Fade(button:GetHighlightTexture())
	Box(button, outset or 0)
	Chevron(button, 10, direction, "OVERLAY", 0):SetPoint("CENTER")
	Chevron(button, 10, direction, "HIGHLIGHT", 1, "gold"):SetPoint("CENTER")
end

-- The textures of the game's dividers from one of a bar's pools at alpha 0.
local function FadePool(pool)
	if type(pool) ~= "table" or type(pool.EnumerateActive) ~= "function" then return end
	for divider in pool:EnumerateActive() do
		if type(divider) == "table" and divider.GetRegions then
			for _, region in ipairs({divider:GetRegions()}) do region:SetAlpha(0) end
		end
	end
end

-- The game's frame art to alpha 0 (shown or hidden as the game decides).
local function HideArt(button)
	local normal = button:GetNormalTexture()
	if normal then normal:SetAlpha(0) end
	local slotArt, slotBackground = button.SlotArt, button.SlotBackground
	if slotArt then slotArt:SetAlpha(0) end
	if slotBackground then slotBackground:SetAlpha(0) end
	Fade(button.BorderShadow) -- (the flyout's open shadow)
	Fade(button.style) -- (the extra button's art)
end

-- The glows in theme colours: checked in the accent (the state), hover in gold. Only the
-- colour: the game sets the checked texture's alpha itself.
local function TintGlows(button)
	local checked = button.GetCheckedTexture and button:GetCheckedTexture()
	if checked then
		checked:SetDesaturated(true)
		checked:SetVertexColor(T.RGBA("accent"))
	end
	local highlight = button:GetHighlightTexture()
	if highlight then
		highlight:SetDesaturated(true)
		highlight:SetVertexColor(T.RGBA("gold"))
	end
end

-- A text in the number font, at the game's size, outlined (it sits on the icon).
local function NumberFont(text, token)
	if not text or not text.GetFont then return end
	local _, size = text:GetFont()
	if type(size) ~= "number" or size <= 0 then return end
	text:SetFont(NUMBER_FONT, size, "OUTLINE")
	text:SetTextColor(T.RGBA(token))
	return text
end


--[[ Buttons ]]--

-- after the game's UpdateButtonArt(self)
local function AfterArt(button)
	if dressed[button] then HideArt(button) end
end

-- Our rim: the soft gold around an action, fainter around an empty slot (its icon hidden);
-- a button given a tint (the totem bar's elements) has its rim in that colour.
local function PaintRim(button)
	local refs = dressed[button]
	if not refs then return end
	local icon = button.icon
	local empty = not (icon and icon:IsShown())
	local tint = refs.tint
	if tint then
		refs.rim:SetVertexColor(tint[1], tint[2], tint[3], empty and TINT_EMPTY_ALPHA or TINT_ALPHA)
	else
		refs.rim:SetVertexColor(T.RGBA("rimSoft", empty and EMPTY_RIM_ALPHA or RIM_ALPHA))
	end
end

-- after FlyoutButtonMixin:UpdateArrowShown() / :UpdateArrowRotation(): our chevron shows
-- with the game's arrow and points where it points (0 up, 90 right, 180 down, 270 left).
local ROTATION_DIRECTION = {[0] = "up", [90] = "right", [180] = "down", [270] = "left"}
local function AfterArrow(button)
	local refs = dressed[button]
	local chevron = refs and refs.chevron
	if not chevron then return end
	local arrow = button.Arrow
	chevron:SetShown(arrow:IsShown())
	if type(button.GetArrowRotation) == "function" then
		local rotation = button:GetArrowRotation()
		if type(rotation) == "number" then
			PointChevron(chevron, ROTATION_DIRECTION[rotation % 360] or "up")
		end
	end
end

-- true when the key text carries the game's out-of-range red (RED_FONT_COLOR, set only by
-- ActionButton_UpdateRangeIndicator); an unreadable colour counts as red (left alone)
local function IsOutOfRange(hotkey)
	local r, g, b = hotkey:GetVertexColor()
	if type(r) ~= "number" or IsSecret(r) or IsSecret(g) or IsSecret(b) then return true end
	local red = _G.RED_FONT_COLOR
	if red and red.GetRGB then
		local rr, rg, rb = red:GetRGB()
		return math.abs(r - rr) < 0.02 and math.abs(g - rg) < 0.02 and math.abs(b - rb) < 0.02
	end
	return r > 0.9 and g < 0.3 and b < 0.3
end

-- after the game's Update(self) / UpdateButtonState(self): the action may have come or gone
-- (the rim), and Update gives an empty slot's key the game's light colour
-- (ACTIONBAR_HOTKEY_FONT_COLOR), which only the range function would turn back: our muted
-- grey again, unless the key carries the game's out-of-range red.
local function AfterUpdate(button)
	PaintRim(button)
	local refs = dressed[button]
	local hotkey = refs and refs.hotkey
	if hotkey and not IsOutOfRange(hotkey) then hotkey:SetVertexColor(T.RGBA("textMuted")) end
end

-- after ActionButton_UpdateRangeIndicator(self, checksRange, inRange): the muted grey when in
-- range (or not range-checked); out of range the game's red stays.
local function AfterRange(button, checksRange, inRange)
	local refs = dressed[button]
	if not refs or not refs.hotkey then return end
	if IsSecret(checksRange) or IsSecret(inRange) then return end
	if checksRange and not inRange then return end
	refs.hotkey:SetVertexColor(T.RGBA("textMuted"))
end

-- How far inside the icon the game draws the cooldown swipe (its TOPLEFT point on the icon, or
-- half the difference of their widths), which is where the game's frame art ends.
local function IconInset(button, icon)
	local cooldown = button.cooldown
	if type(cooldown) == "table" and type(cooldown.GetNumPoints) == "function" then
		for i = 1, cooldown:GetNumPoints() do
			local point, relativeTo, _, x = cooldown:GetPoint(i)
			if point == "TOPLEFT" and relativeTo == icon and type(x) == "number" and x > 0 and x < 8 then
				return x
			end
		end
		local iconWidth, width = icon:GetWidth(), cooldown:GetWidth()
		if type(iconWidth) == "number" and type(width) == "number" and width > 0 and iconWidth > width
			and iconWidth - width < 16 then
			return (iconWidth - width) / 2
		end
	end
	return ICON_INSET
end

local function Dress(button)
	if dressed[button] or type(button) ~= "table" or type(button.IsObjectType) ~= "function" then return end
	if (button.IsForbidden and button:IsForbidden()) or not button:IsObjectType("Button") then return end
	local icon = button.icon
	if type(icon) ~= "table" or type(icon.SetTexCoord) ~= "function" then return end

	-- our box: the fill under the icon (BACKGROUND, below its sublevel 0), the rim on its edge
	-- (OVERLAY, below the texts). Placed by the ICON, not the button: on the totem, pet, stance
	-- and possess buttons the icon is inset in a larger button. Both are the visible icon's
	-- rect: the icon less the cooldown's inset (see ICON_INSET).
	local inset = IconInset(button, icon)
	local width = icon:GetWidth()
	if not (type(width) == "number" and width > 0) then width = button:GetWidth() end
	if type(width) == "number" and width > 0 and width < SMALL_ICON then
		inset = math.max(0, inset - SMALL_GROW)
	end
	local fill = SlicedTexture(button, "fill", "BACKGROUND", -8, -inset, icon)
	fill:SetVertexColor(T.RGBA("control", fillAlpha))
	fills[fill] = true
	local rim = SlicedTexture(button, "rim", "OVERLAY", -8, -inset, icon)

	-- our mask on the icon (the game's IconMask stays: the icon shows where both let it)
	if type(button.CreateMaskTexture) == "function" and type(icon.AddMaskTexture) == "function" then
		local mask = button:CreateMaskTexture()
		mask:SetTexture(T.Texture("fill"), "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
		mask:SetPoint("TOPLEFT", icon, "TOPLEFT", inset, -inset)
		mask:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", -inset, inset)
		icon:AddMaskTexture(mask)
	else
		icon:SetTexCoord(CROP, 1 - CROP, CROP, 1 - CROP) -- (no masks: the old crop)
	end
	HideArt(button)
	TintGlows(button)

	-- texts: the key in white text and muted vertex colour (see the header), the rest in text
	local hotkey = NumberFont(button.HotKey, "text")
	if hotkey then
		hotkey:SetTextColor(1, 1, 1)
		hotkey:SetVertexColor(T.RGBA("textMuted"))
	end
	NumberFont(button.Count, "text")
	NumberFont(button.Name, "text")

	local refs = {fill = fill, rim = rim, hotkey = hotkey}
	dressed[button] = refs
	PaintRim(button)

	-- the flyout arrow (buttons holding a flyout): our chevron on its centre
	local arrow = button.Arrow
	if type(arrow) == "table" and type(arrow.GetObjectType) == "function" and type(button.UpdateArrowShown) == "function" then
		arrow:SetAlpha(0)
		refs.chevron = Chevron(button, 12, "up", "OVERLAY", 3, "gold")
		refs.chevron:SetPoint("CENTER", arrow, "CENTER")
		AfterArrow(button)
		hooksecurefunc(button, "UpdateArrowShown", AfterArrow)
		if type(button.UpdateArrowRotation) == "function" then
			hooksecurefunc(button, "UpdateArrowRotation", AfterArrow)
		end
	end

	if type(button.UpdateButtonArt) == "function" then
		hooksecurefunc(button, "UpdateButtonArt", AfterArt)
	end
	-- the action bars' buttons update with Update, the pet bar's with UpdateButtonState
	if type(button.Update) == "function" then
		hooksecurefunc(button, "Update", AfterUpdate)
	elseif type(button.UpdateButtonState) == "function" then
		hooksecurefunc(button, "UpdateButtonState", AfterUpdate)
	end
	return refs
end


--[[ Bars ]]--

-- after MainActionBar:UpdateDividers()
local function AfterDividers(bar)
	FadePool(bar.HorizontalDividersPool)
	FadePool(bar.VerticalDividersPool)
end

local function DressMainBar()
	local bar = _G.MainActionBar or _G.MainMenuBar
	if not IsFrame(bar) then return end
	Fade(bar.BorderArt)
	local caps = bar.EndCaps
	if type(caps) == "table" then
		Fade(caps.LeftEndCap and caps.LeftEndCap.Texture)
		Fade(caps.RightEndCap and caps.RightEndCap.Texture)
	end
	AfterDividers(bar)
	if type(bar.UpdateDividers) == "function" then hooksecurefunc(bar, "UpdateDividers", AfterDividers) end

	local page = bar.ActionBarPageNumber
	if type(page) == "table" then
		NumberFont(page.Text, "text")
		ArrowButton(page.UpButton, "up")
		ArrowButton(page.DownButton, "down")
	end
end

-- the vehicle / override bar: its frame pieces at alpha 0, our panel in their place
local function DressOverrideBar()
	local bar = _G.OverrideActionBar
	if not IsFrame(bar) then return end
	for _, key in ipairs(OVERRIDE_ART) do
		Fade(bar[key] or (type(bar.pitchFrame) == "table" and bar.pitchFrame[key])
			or (type(bar.leaveFrame) == "table" and bar.leaveFrame[key]))
	end
	Panel(bar)
end

-- after SpellFlyout:Toggle(...): the pool's new buttons dressed, the game's background faded
-- under our panel.
local function AfterSpellFlyout(flyout)
	local background = flyout.Background
	if type(background) == "table" then
		Fade(background.Start)
		Fade(background.End)
		Fade(background.VerticalMiddle)
		Fade(background.HorizontalMiddle)
	end
	Panel(flyout)
	if type(flyout.buttons) == "table" then
		for _, button in ipairs(flyout.buttons) do
			if not dressed[button] then F.Call(Dress, button) end
		end
	end
end

local function DressAll()
	for _, bar in ipairs(BARS) do
		local prefix, count = bar[1], bar[2]
		for i = 1, count do
			local button = _G[prefix .. i]
			if button and not dressed[button] then F.Call(Dress, button) end
		end
	end
	F.Call(DressMainBar)
	F.Call(DressOverrideBar)
	local flyout = _G.SpellFlyout
	if IsFrame(flyout) and type(flyout.Toggle) == "function" then
		F.Call(AfterSpellFlyout, flyout)
		hooksecurefunc(flyout, "Toggle", AfterSpellFlyout)
	end
	for _, pass in ipairs(passes) do F.Call(pass) end
end


--[[ For the other bars' files (Blizzard/TotemBar.lua) ]]--

F.ActionButtons = {
	-- dress one action button (once); returns its refs or nil
	Dress = function(button)
		if not dressed[button] then F.Call(Dress, button) end
		return dressed[button]
	end,
	-- a colour for the button's rim (r, g, b), or nil for the gold again
	SetTint = function(button, r, g, b)
		local refs = dressed[button]
		if not refs then return end
		refs.tint = r and {r, g, b} or nil
		PaintRim(button)
	end,
	AfterUpdate = AfterUpdate,
	Box = Box, -- (frame, outset): glass fill, soft rim, gold rim on mouse-over
	Panel = Panel, -- (frame, outset): our panel behind a popup
	Chevron = Chevron, -- (frame, size, direction, layer, sublevel, token)
	PointChevron = PointChevron,
	ArrowButton = ArrowButton, -- (button, direction, outset)
	Fade = Fade,
	NumberFont = NumberFont,
	CROP = CROP,
	-- a function run with the first pass (after combat when the game loads in combat)
	AddPass = function(pass) passes[#passes + 1] = pass end,
}


--[[ Module ]]--

function ActionBars.Apply(_, db)
	fillAlpha = tonumber(db.buttonAlpha) or fillAlpha
	if type(_G.ActionButton_UpdateRangeIndicator) == "function" then
		hooksecurefunc("ActionButton_UpdateRangeIndicator", AfterRange)
	end
	if InCombatLockdown() then
		F:RegisterEventOnce("PLAYER_REGEN_ENABLED", DressAll) -- (a reload in combat)
	else
		DressAll()
	end
end

-- buttonAlpha changed (live): every box repainted now.
function ActionBars.Refresh(_, db)
	fillAlpha = tonumber(db.buttonAlpha) or fillAlpha
	for fill in pairs(fills) do
		fill:SetVertexColor(T.RGBA("control", fillAlpha))
	end
end

F.Skins:Register("actionbars", ActionBars)
