--[[
	ForeverUI - VehicleLeave: the game's "leave" button in our look (see Blizzard/Core.lua for the rules)

	The button shown while flying on a taxi or riding a vehicle (the red arrow on a wooden
	square) gets the action buttons' look: our rounded dark box (its opacity is the skins page's
	buttonAlpha), the thin soft gold rim, a gold rim under the mouse (a texture in the HIGHLIGHT
	layer: the game shows it on mouse-over and while it locks the highlight) and our painted
	arrow (Hub/Media/leave) in place of the game's. What it does, when it shows, where it sits
	(Edit Mode) and its tooltip stay the game's.

	The button (Blizzard_ActionBar, Shared/VehicleLeaveButton.xml / .lua, read from this client's
	files; Camelot overrides nothing of it): MainMenuBarVehicleLeaveButton, a 32x32 Button made by
	the XML before login (parent MainActionBar, EditModeVehicleLeaveButtonSystemTemplate):
	  * NormalTexture "Interface\Vehicles\UI-Vehicles-Button-Exit-Up" and PushedTexture
	    "...-Exit-Down", both cropped by TexCoords 0.140625..0.859375; no code sets them again.
	    They get our arrow (full coordinates: the painting has its own margin), the pushed one
	    a little darker. No DisabledTexture: while disabled the Normal one shows
	  * HighlightTexture (key Highlight) "Interface\Buttons\ButtonHilight-Square" in ADD. Code
	    sets it again: :Update (on UPDATE_BONUS_ACTIONBAR, UNIT_ENTERED/EXITED_VEHICLE,
	    VEHICLE_UPDATE... combat included) sets ButtonHilight-Square and UnlockHighlight;
	    :OnClicked on a taxi sets "Interface\Buttons\CheckButtonHilight", Disable and
	    LockHighlight (the landing request received). Both are followed (hooksecurefunc on the
	    button) to put the game's highlight back at alpha 0: our gold rim stays, shown on hover
	    and while the game locks the highlight

	Taint: our textures are made on the button but kept in our own weak table (no field is
	written on the game's frame); hooks are hooksecurefunc only; the game's textures only get a
	texture, coordinates, colour and alpha; nothing of the game's is shown, hidden, moved, sized
	or scripted. The first pass waits for the end of combat when the game loads in combat; the
	later ones only touch the highlight texture the game itself sets in combat.
--]]

local _, F = ...
local T = F.Theme

F.AddStrings({
	OPT_SKIN_VEHICLELEAVE = "Leave button in ForeverUI's look",
	OPT_SKIN_VEHICLELEAVE_TIP = "The button to leave a flight or a vehicle: our box, rim and arrow instead of the game's wooden square. When it shows and what it does stay the game's.",
}, {
	OPT_SKIN_VEHICLELEAVE = "Botão de sair no visual do ForeverUI",
	OPT_SKIN_VEHICLELEAVE_TIP = "O botão de sair do voo ou do veículo: a nossa caixa, filete e seta no lugar do quadro de madeira do jogo. Quando ele aparece e o que faz continuam do jogo.",
})

local ICON = F.media .. "Hub\\Media\\leave"
local SLICE = T.slice.box
local PUSHED_SHADE = 0.75 -- the arrow while the button is held down

local Skin = {}
local buttons = setmetatable({}, {__mode = "k"}) -- button -> {fill, rim}
local fillAlpha = F.Skins.defaults.buttonAlpha


--[[ Pieces ]]--

-- A theme texture on button, nine-sliced, over its rect.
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
	texture:SetAllPoints(button)
	return texture
end

-- One of the game's state textures showing our arrow, uncropped.
local function Arrow(texture, shade)
	if not texture then return end
	texture:SetTexture(ICON)
	texture:SetTexCoord(0, 1, 0, 1)
	texture:SetVertexColor(shade, shade, shade, 1)
end


--[[ The button ]]--

-- after button:Update() / button:OnClicked() (they set the game's highlight again)
local function AfterHighlight(button)
	if not buttons[button] then return end
	local highlight = button:GetHighlightTexture()
	if highlight then highlight:SetAlpha(0) end
end

local function Dress()
	local button = _G.MainMenuBarVehicleLeaveButton
	if buttons[button] or type(button) ~= "table" or type(button.IsObjectType) ~= "function" then return end
	if (button.IsForbidden and button:IsForbidden()) or not button:IsObjectType("Button") then return end

	local fill = SlicedTexture(button, "fill", "BACKGROUND", -8)
	fill:SetVertexColor(T.RGBA("control", fillAlpha))
	local rim = SlicedTexture(button, "rim", "BORDER", -8)
	rim:SetVertexColor(T.RGBA("rimSoft"))
	local hover = SlicedTexture(button, "rim", "HIGHLIGHT", 7)
	hover:SetVertexColor(T.RGBA("rimStrong"))
	buttons[button] = {fill = fill, rim = rim}

	Arrow(button:GetNormalTexture(), 1)
	Arrow(button:GetPushedTexture(), PUSHED_SHADE)
	AfterHighlight(button)
	if type(button.Update) == "function" then hooksecurefunc(button, "Update", AfterHighlight) end
	if type(button.OnClicked) == "function" then hooksecurefunc(button, "OnClicked", AfterHighlight) end
end


--[[ Module ]]--

function Skin.Apply(_, db)
	fillAlpha = tonumber(db.buttonAlpha) or fillAlpha
	if InCombatLockdown() then
		F:RegisterEventOnce("PLAYER_REGEN_ENABLED", function() F.Call(Dress) end)
	else
		Dress()
	end
end

-- buttonAlpha changed (live)
function Skin.Refresh(_, db)
	fillAlpha = tonumber(db.buttonAlpha) or fillAlpha
	for _, refs in pairs(buttons) do refs.fill:SetVertexColor(T.RGBA("control", fillAlpha)) end
end

F.Skins:Register("vehicleleave", Skin)
