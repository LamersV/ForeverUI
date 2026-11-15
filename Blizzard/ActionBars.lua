--[[
	ForeverUI - ActionBars: the game's action buttons in our look (see Blizzard/Core.lua for the rules)

	The buttons are secure and used in combat, so this file only changes how they look: the
	icon cropped a little, the game's frame art at alpha 0, our rounded dark box and thin rim
	around the icon, the checked/hover glows tinted, and the key, count and macro-name texts in
	the theme's number font. Everything else (pushed state, cooldown swipes, flash, autocast,
	spell alert glow, equipped-item border, range and usability colours) is the game's.

	What the game does with these buttons (Blizzard_ActionBar, Shared/ActionButton.lua,
	Mainline/ActionButtonTemplate.xml and Camelot/ActionButtonOverrides.lua, read from this
	client's files; Mainline/ActionButtonOverrides.lua is "AllowLoadGameType mainline" and does not
	load here):
	  * every button of every bar (main, the six extra bars, pet, stance) is created in its
	    bar's OnLoad (Shared/ActionBar.lua), before login; enabling a bar later only shows it,
	    so one pass at login reaches them all
	  * the frame art is the NormalTexture ("UI-HUD-ActionBar-IconFrame", OVERLAY) and the
	    SlotArt / SlotBackground textures (BACKGROUND, both shown by the template); on this client
	    UpdateButtonArt is the empty Shared/ActionButton.lua base (the Mainline override that swaps
	    the atlas and shows / hides the slot textures is not loaded) and nothing sets their alpha,
	    so alpha 0 holds; UpdateButtonArt is still followed (hooksecurefunc on each button) to set
	    it again should a later build fill it in
	  * the icon's texture coordinates are never set for these buttons (only SetTexture), so the
	    crop holds; its rounded IconMask is left as it is
	  * the CheckedTexture's alpha is set by the game (0.5 / 1 for attack and pet actions):
	    only its colour is changed here; the HighlightTexture is never touched by the game
	  * the key text's colour is set with SetVertexColor (grey in range, red out of range) by
	    ActionButton_UpdateRangeIndicator (a global, also used by the pet bar): its text colour
	    goes to white, so the vertex colour alone decides, and after that function our muted
	    grey replaces the game's grey when the action is in range (red is left alone)
	  * no code of the game sets the fonts of HotKey / Count / Name

	Taint: our textures are made on the buttons but kept in our own weak table (no field is
	written on a button); hooks are hooksecurefunc only (the global range function and each
	button's UpdateButtonArt); nothing of the game's is shown, hidden, moved, sized, scripted
	or given attributes. The pass waits for the end of combat when the game loads in combat.
	Hub/ActionBars.lua's mana-cost text (its own font string on the button) is not touched.
--]]

local _, F = ...
local T = F.Theme

local SLICE = T.slice.box
local OUTSET = 2 -- our box reaches this far past the icon (the art's corner radius is 6: the icon's corners stay inside)
local CROP = 0.08 -- of the icon's width, on each side
local NUMBER_FONT = T.font.Number:GetFont()
local IsSecret = F.IsSecret or function() return false end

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
	fill:SetVertexColor(T.RGBA("control"))
	local rim = SlicedTexture(button, "rim", "BORDER", -8)
	rim:SetVertexColor(T.RGBA("rimSoft"))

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

	if type(button.UpdateButtonArt) == "function" then
		hooksecurefunc(button, "UpdateButtonArt", AfterArt)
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

function ActionBars.Apply()
	if type(_G.ActionButton_UpdateRangeIndicator) == "function" then
		hooksecurefunc("ActionButton_UpdateRangeIndicator", AfterRange)
	end
	if InCombatLockdown() then
		F:RegisterEventOnce("PLAYER_REGEN_ENABLED", DressAll) -- (a reload in combat)
	else
		DressAll()
	end
end

F.Skins:Register("actionbars", ActionBars)
