--[[
	ForeverUI - ActionBars: the game's action buttons in our look (see Blizzard/Core.lua for the rules)

	The buttons are secure and used in combat, so this file only changes how they look: the
	icon cropped a little, the game's frame art at alpha 0, our rounded dark box and thin rim
	around the icon, the checked/hover glows tinted, and the key, count and macro-name texts in
	the theme's number font. Everything else (pushed state, cooldown swipes, flash, autocast,
	spell alert glow, equipped-item border, range and usability colours) is the game's.

	The box behind the icon is see-through: its opacity is the "buttonAlpha" option of the
	skins page (default 40%, live: Refresh repaints every box), so an empty slot is a quiet
	dark glass instead of a black square. An empty slot's rim is also fainter (the gold rim at
	about half its alpha): the button's own update decides, see below.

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
	  * the icon's texture coordinates are never set for these buttons (only SetTexture), so the
	    crop holds; its rounded IconMask is left as it is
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
local OUTSET = 2 -- our box reaches this far past the icon (the art's corner radius is 6: the icon's corners stay inside)
local CROP = 0.08 -- of the icon's width, on each side
local NUMBER_FONT = T.font.Number:GetFont()
local IsSecret = F.IsSecret or function() return false end
local EMPTY_RIM_ALPHA = 0.16 -- an empty slot's rim: the gold rim (rimSoft, 35%) at about half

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
}

local ActionBars = {}
local dressed = setmetatable({}, {__mode = "k"}) -- button -> {fill, rim, hotkey}
local fillAlpha = F.Skins.defaults.buttonAlpha -- the box's opacity (the skins page's buttonAlpha)


--[[ Pieces ]]--

-- A theme texture on the button, nine-sliced, OUTSET past its edges (as Theme/Skin.lua's
-- boxes, without writing fields on the button).
local function SlicedTexture(button, file, layer, sublevel)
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
	texture:SetPoint("TOPLEFT", button, "TOPLEFT", -OUTSET, OUTSET)
	texture:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", OUTSET, -OUTSET)
	return texture
end

-- The game's frame art to alpha 0 (shown or hidden as the game decides).
local function HideArt(button)
	local normal = button:GetNormalTexture()
	if normal then normal:SetAlpha(0) end
	local slotArt, slotBackground = button.SlotArt, button.SlotBackground
	if slotArt then slotArt:SetAlpha(0) end
	if slotBackground then slotBackground:SetAlpha(0) end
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

-- Our rim: the soft gold around an action, fainter around an empty slot (its icon hidden).
local function PaintRim(button)
	local refs = dressed[button]
	if not refs then return end
	local icon = button.icon
	local empty = not (icon and icon:IsShown())
	refs.rim:SetVertexColor(T.RGBA("rimSoft", empty and EMPTY_RIM_ALPHA or nil))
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

local function Dress(button)
	if dressed[button] or type(button) ~= "table" or type(button.IsObjectType) ~= "function" then return end
	if (button.IsForbidden and button:IsForbidden()) or not button:IsObjectType("Button") then return end
	local icon = button.icon
	if type(icon) ~= "table" or type(icon.SetTexCoord) ~= "function" then return end

	-- our box: the fill under the icon (BACKGROUND, below its sublevel 0), the rim around it
	local fill = SlicedTexture(button, "fill", "BACKGROUND", -8)
	fill:SetVertexColor(T.RGBA("control", fillAlpha))
	local rim = SlicedTexture(button, "rim", "BORDER", -8)

	icon:SetTexCoord(CROP, 1 - CROP, CROP, 1 - CROP)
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

	dressed[button] = {fill = fill, rim = rim, hotkey = hotkey}
	PaintRim(button)

	if type(button.UpdateButtonArt) == "function" then
		hooksecurefunc(button, "UpdateButtonArt", AfterArt)
	end
	-- the action bars' buttons update with Update, the pet bar's with UpdateButtonState
	if type(button.Update) == "function" then
		hooksecurefunc(button, "Update", AfterUpdate)
	elseif type(button.UpdateButtonState) == "function" then
		hooksecurefunc(button, "UpdateButtonState", AfterUpdate)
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
end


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
	for _, refs in pairs(dressed) do
		refs.fill:SetVertexColor(T.RGBA("control", fillAlpha))
	end
end

F.Skins:Register("actionbars", ActionBars)
