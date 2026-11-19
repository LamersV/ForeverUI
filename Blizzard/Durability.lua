--[[
	ForeverUI - Durability: the game's "armour wearing out" figure in our look (see
	Blizzard/Core.lua for the rules)

	The little armour figure near the minimap when something equipped is wearing out or broken:
	on a light card (the window's dark gradient at 40%, a soft gold rim) and in the theme's colours. The
	game draws the pieces still whole in white at half opacity, so the worn one hardly stands
	out: here they are a dim grey, a worn piece in the theme's warning amber and a broken one in
	its danger red. When it shows, where it sits (Edit Mode), its size and its tooltip stay the
	game's.

	The frame (Blizzard_DurabilityFrame, DurabilityFrame.xml / .lua, read from this client's
	files; Camelot overrides nothing of it): DurabilityFrame, a right managed frame (60 x 75,
	its width set again by SetAlerts: 58, +20 with a shield / off hand / ranged weapon, +14 with
	a weapon), with one BACKGROUND texture per piece from Interface\Durability\UI-Durability-Icons:
	DurabilityHead, Shoulders, Chest, Wrists, Hands, Waist, Legs, Feet, Weapon, Shield,
	OffWeapon, Ranged. DurabilityFrameMixin:SetAlerts (on UPDATE_INVENTORY_ALERTS and
	PLAYER_ENTERING_WORLD) reads GetInventoryAlertStatus(index) for each of
	INVENTORY_ALERT_STATUS_SLOTS (1 worn, 2 broken, else whole), sets each texture's vertex colour
	(INVENTORY_ALERT_COLORS, or white at 0.5), shows / hides the pieces and sets the width.

	Taint: only looks. Our card is made on the game's frame but kept in a local; the game's
	textures only get a vertex colour, after its own (hooksecurefunc on SetAlerts); nothing is
	shown, hidden, moved, sized or scripted.
--]]

local _, F = ...
local T = F.Theme

F.AddStrings({
	OPT_SKIN_DURABILITY = "Durability figure in ForeverUI's look",
	OPT_SKIN_DURABILITY_TIP = "The armour figure near the minimap when equipment is wearing out: on our card, whole pieces in a dim grey, worn ones in amber and broken ones in red, so the piece to repair stands out.",
}, {
	OPT_SKIN_DURABILITY = "Boneco de durabilidade no visual do ForeverUI",
	OPT_SKIN_DURABILITY_TIP = "O boneco de armadura perto do minimapa quando o equipamento está gastando: no nosso cartão, peças inteiras em cinza discreto, gastas em âmbar e quebradas em vermelho, para a peça a reparar saltar aos olhos.",
})

local PAD = 5 -- the card past the frame's edges
-- the card's opacity: light, the world shows through (the window's 0.96 was a solid block
-- beside the minimap)
local CARD_ALPHA = 0.4
-- a piece still whole: dim, so the worn ones stand out (the game's: white at 0.5)
local WHOLE = {0.62, 0.64, 0.70, 0.40}
-- GetInventoryAlertStatus -> the theme's token
local STATUS = {[1] = "warning", [2] = "danger"}

local Durability = {}
local installed = false

-- after the game's SetAlerts: our colours over its own
local function Paint()
	local slots = _G.INVENTORY_ALERT_STATUS_SLOTS
	if type(slots) ~= "table" then return end
	for index, value in pairs(slots) do
		local status = GetInventoryAlertStatus(index)
		local token = STATUS[status]
		local textures = {_G["Durability" .. tostring(value.slot)]}
		-- (the off hand is drawn as a shield or a second weapon: the game picks which shows)
		if value.slot == "Shield" then textures[2] = _G.DurabilityOffWeapon end
		for _, texture in ipairs(textures) do
			if F.SkinKit.IsFrame(texture) and texture:IsObjectType("Texture") then
				if token then
					texture:SetVertexColor(T.RGBA(token))
				else
					texture:SetVertexColor(WHOLE[1], WHOLE[2], WHOLE[3], WHOLE[4])
				end
			end
		end
	end
end

-- The card: the window's dark gradient (lighter at the top) and a soft gold rim, under the
-- pieces (the same layer, a lower sublevel). It follows the frame's width as SetAlerts sets it.
local function Card(frame)
	local Kit = F.SkinKit
	local fill = Kit.Sliced(frame, "fill", "BACKGROUND", -8)
	fill:SetPoint("TOPLEFT", frame, "TOPLEFT", -PAD, PAD)
	fill:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", PAD, -PAD)
	local top, bottom = T.color.windowTop, T.color.window
	if fill.SetGradient and CreateColor then
		fill:SetGradient("VERTICAL", CreateColor(bottom[1], bottom[2], bottom[3], CARD_ALPHA),
			CreateColor(top[1], top[2], top[3], CARD_ALPHA))
	else
		fill:SetVertexColor(bottom[1], bottom[2], bottom[3], CARD_ALPHA)
	end
	Kit.Sliced(frame, "rim", "BORDER", -8, "rimSoft"):SetAllPoints(fill)
end

local function Install()
	local frame = _G.DurabilityFrame
	if installed or not F.SkinKit.IsFrame(frame) then return end
	installed = true
	Card(frame)
	if type(frame.SetAlerts) == "function" then
		hooksecurefunc(frame, "SetAlerts", function() F.Call(Paint) end)
	end
	Paint()
end

function Durability.Apply()
	F.SkinKit.WhenLoaded("Blizzard_DurabilityFrame", Install)
end

F.Skins:Register("durability", Durability, {section = "hud"})
