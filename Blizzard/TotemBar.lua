--[[
	ForeverUI - TotemBar: the shaman's totem bar in our look (see Blizzard/Core.lua for the rules)

	Part of the "actionbars" skin (Blizzard/ActionBars.lua runs this pass with its own and
	lends its helpers, F.ActionButtons): the totem buttons get the action buttons' dress (our
	rounded box, cropped icon, rim, number font), their rim in the colour of their element
	(earth, fire, water, air) in place of the game's coloured frames; an empty slot shows our
	ring in that colour; the little arrows that open and close the totem lists are our boxes
	with our chevron, and the lists our panel with our boxes.

	The bar (Blizzard_ActionBar, Shared/MultiCastActionBarFrame.xml / .lua and
	Camelot/MultiCastActionBarOverrides.lua, loaded on camelot; read from this client's files),
	all made by the XML before login except the list's buttons:
	  * MultiCastActionBarFrame holds MultiCastSummonSpellButton / MultiCastRecallSpellButton
	    (MultiCastSpellButton: ActionButtonTemplate + a gold frame, the OVERLAY texture
	    "<name>Highlight", never set again), MultiCastSlotButton1..4 (the element's empty-slot
	    art: "background" and "overlayTex", both given coordinates only by
	    MultiCastSlotButton_Update) and MultiCastActionButton1..12 on three pages
	    (ActionBarButtonTemplate + "overlayTex", the element's frame, given coordinates only by
	    MultiCastActionButton_Update). None of these alphas is set by code: alpha 0 holds
	  * MultiCastActionButton_Update(button, id, index, slot) and MultiCastSlotButton_Update
	    (button, slot) are followed (hooksecurefunc on the globals) to tint the rim and the
	    ring with the element of slot (0: hidden); the action button's own update is called by
	    them as ActionBarActionButtonDerivedMixin.Update(self), so our AfterUpdate runs here too
	  * MultiCastFlyoutFrame (the list): "top" and "middle" (BACKGROUND) only get coordinates in
	    MultiCastFlyoutFrame_ToggleFlyout: alpha 0, our panel. Its buttons (MultiCastFlyoutButtonN,
	    MultiCastFlyoutButtonTemplate, plain Buttons) are made by that function; each time it
	    sets their icon (SetTexture + SetTexCoord 0..1; the first, "no totem", gets the
	    UI-TotemBar empty-slot art). It is followed: new buttons get our box, spell icons are
	    cropped again, the "no totem" icon goes to alpha 0 under our cross (and back to 1 when
	    the button holds a spell again)
	  * MultiCastFlyoutFrameOpenButton (shown above the button under the mouse, its parent
	    changed by the game), MultiCastFlyoutFrameCloseButton and the summon button's hidden
	    flyoutButton: their Normal / Highlight textures only get coordinates: alpha 0, our box
	    and chevron (up to open, down to close)

	Taint: our textures are made on the game's frames but kept in our own weak tables (no
	field is written on them); hooks are hooksecurefunc only; the game's textures only get
	alpha, colour and coordinates; nothing of the game's is shown, hidden, moved, sized,
	scripted or given attributes. The first pass waits for the end of combat when the game
	loads in combat; the hooks then only paint.
--]]

local _, F = ...
local T = F.Theme
local AB = F.ActionButtons
if not AB then return end -- (Blizzard/ActionBars.lua not loaded)
local Safe = F.SkinKit.Safe -- (hooks on hot paths: the totem buttons' updates)

local NUM_SLOTS, NUM_ACTIONS = 4, 12

-- the elements' colours, by totem slot (the game's FIRE/EARTH/WATER/AIR_TOTEM_SLOT)
local ELEMENT = {
	[_G.FIRE_TOTEM_SLOT or 1] = {0.95, 0.42, 0.22},
	[_G.EARTH_TOTEM_SLOT or 2] = {0.70, 0.56, 0.30},
	[_G.WATER_TOTEM_SLOT or 3] = {0.30, 0.62, 0.95},
	[_G.AIR_TOTEM_SLOT or 4] = {0.72, 0.62, 0.95},
}

local rings = setmetatable({}, {__mode = "k"}) -- slot button -> our ring
local flyoutParts = setmetatable({}, {__mode = "k"}) -- list button -> our cross

-- the element of an action id (the game's _ComputeMultiCastSlot)
local function SlotOfAction(id)
	return type(id) == "number" and id > 0 and ((id - 1) % NUM_SLOTS + 1) or 0
end


--[[ Buttons ]]--

-- after MultiCastActionButton_Update(button, id, index, slot)
local function AfterActionUpdate(button, _, _, slot)
	local color = ELEMENT[slot]
	if color then
		AB.SetTint(button, color[1], color[2], color[3])
	else
		AB.SetTint(button)
	end
	AB.AfterUpdate(button)
end

-- after MultiCastSlotButton_Update(button, slot)
local function AfterSlotUpdate(button, slot)
	local ring = rings[button]
	local color = ELEMENT[slot]
	if ring and color then ring:SetVertexColor(color[1], color[2], color[3], 0.55) end
end

local function DressSlot(button)
	if rings[button] then return end
	AB.Fade(button.background)
	AB.Fade(button.overlayTex)
	local highlight = button:GetHighlightTexture()
	if highlight then
		highlight:SetDesaturated(true)
		highlight:SetVertexColor(T.RGBA("gold"))
	end
	local ring = button:CreateTexture(nil, "ARTWORK")
	ring:SetTexture(T.Texture("ring"))
	ring:SetSize(16, 16)
	ring:SetPoint("CENTER")
	rings[button] = ring
	AfterSlotUpdate(button, button:GetID())
end

local function DressActionButton(button)
	if not AB.Dress(button) then return end
	AB.Fade(button.overlayTex)
	if button:IsShown() then AfterActionUpdate(button, nil, nil, SlotOfAction(button:GetID())) end
end

local function DressSpellButton(button)
	if not AB.Dress(button) then return end
	AB.Fade(_G[button:GetName() .. "Highlight"]) -- (the gold frame)
	local hotkey = _G[button:GetName() .. "HotKey"] -- (the XML's own, if not the template's)
	if hotkey and hotkey ~= button.HotKey then AB.NumberFont(hotkey, "textMuted") end
end


--[[ The list ]]--

-- after MultiCastFlyoutFrame_ToggleFlyout(frame, type, parent)
local function AfterToggle(frame)
	if type(frame) ~= "table" or type(frame.buttons) ~= "table" then return end
	for _, button in ipairs(frame.buttons) do
		local cross = flyoutParts[button]
		if not cross then
			AB.Box(button, 1)
			AB.Fade(button:GetHighlightTexture())
			cross = button:CreateTexture(nil, "ARTWORK")
			cross:SetTexture(T.Texture("close"))
			cross:SetSize(12, 12)
			cross:SetPoint("CENTER")
			cross:SetVertexColor(T.RGBA("textMuted"))
			flyoutParts[button] = cross
		end
		local icon = button.icon
		local none = button.spellId == 0 -- ("no totem": the game's empty-slot art)
		if icon then
			icon:SetAlpha(none and 0 or 1)
			if not none then icon:SetTexCoord(AB.CROP, 1 - AB.CROP, AB.CROP, 1 - AB.CROP) end
		end
		cross:SetShown(none)
	end
end

local function DressFlyout()
	local frame = _G.MultiCastFlyoutFrame
	if type(frame) ~= "table" or type(frame.GetObjectType) ~= "function" then return end
	AB.Fade(frame.top)
	AB.Fade(frame.middle)
	AB.Panel(frame)
	AfterToggle(frame)
	AB.ArrowButton(_G.MultiCastFlyoutFrameCloseButton, "down")
	AB.ArrowButton(_G.MultiCastFlyoutFrameOpenButton, "up")
	local summon = _G.MultiCastSummonSpellButton
	if type(summon) == "table" then AB.ArrowButton(summon.flyoutButton, "up") end
	if type(_G.MultiCastFlyoutFrame_ToggleFlyout) == "function" then
		hooksecurefunc("MultiCastFlyoutFrame_ToggleFlyout", Safe(AfterToggle))
	end
end


--[[ Pass ]]--

AB.AddPass(function()
	if type(_G.MultiCastActionBarFrame) ~= "table" then return end -- (not a shaman client)
	for i = 1, NUM_SLOTS do
		local button = _G["MultiCastSlotButton" .. i]
		if button then F.Call(DressSlot, button) end
	end
	for i = 1, NUM_ACTIONS do
		local button = _G["MultiCastActionButton" .. i]
		if button then F.Call(DressActionButton, button) end
	end
	for _, name in ipairs({"MultiCastSummonSpellButton", "MultiCastRecallSpellButton"}) do
		if _G[name] then F.Call(DressSpellButton, _G[name]) end
	end
	F.Call(DressFlyout)
	if type(_G.MultiCastActionButton_Update) == "function" then
		hooksecurefunc("MultiCastActionButton_Update", Safe(AfterActionUpdate))
	end
	if type(_G.MultiCastSlotButton_Update) == "function" then
		hooksecurefunc("MultiCastSlotButton_Update", Safe(AfterSlotUpdate))
	end
end)
