--[[
	ForeverUI - HudBars: the bag buttons and the micro menu in our look (see Blizzard/Core.lua for the rules)

	Two skins in one file, each with its own option: "bagbar" (the backpack, the four bag
	slots, the reagent bag slot and the key ring next to the micro menu) and "micromenu" (the
	small menu buttons: character, spellbook, talents, quests, guild, group finder...). Both
	get the action buttons' look: our rounded dark box (its opacity is the skins page's
	buttonAlpha, shared with the action buttons), the thin soft gold rim, a gold rim under the
	mouse (a texture in the HIGHLIGHT layer: the game shows it on mouse-over, no script).
	What the buttons do, where they sit, their tooltips, flashes and notifications stay the
	game's.

	Bag buttons (Blizzard_MainMenuBarBagButtons, read from this client's files:
	Shared/MainMenuBarBagButtons.lua, Mainline/MainMenuBarBagButtonTemplates.xml,
	Camelot/MainMenuBarBagButtons.lua / .xml, Shared/BagsBar.lua). The TOC marks the Shared lua
	and the Mainline templates "AllowLoadGameType mainline" and the Camelot files override
	mixins only they define, so those load here):
	  * BagsBar holds MainMenuBarBackpackButton, BagSlotCluster (CharacterBag0Slot..3,
	    CharacterReagentBag0Slot) and KeyRingButton (shown only when C_ActionBar.ShouldShowKeyring);
	    all are made from the XML, before login. BagsBar.BorderArt ("UI-HUD-ActionBar-Frame") is
	    never set by code: alpha 0 holds. Its dividers are frames from BagsBar's
	    Horizontal/VerticalDividersPool (NineSliceCodeTemplate, "ui-hud-actionbar-frame-divider"),
	    released and acquired again by BagsBar:UpdateDividers on every Layout; it is followed
	    (hooksecurefunc on BagsBar) to set their pieces' alpha to 0 again
	  * each button's frame art is drawn by its UpdateTextures (Camelot override): the Normal and
	    Pushed textures get the frame atlas, the Highlight texture the same atlas in ADD at alpha
	    0.4, SlotHighlightTexture (shown while that bag is open) the same atlas again; the icon
	    gets SetTexture (bag icon) or SetAtlas (the key ring). UpdateTextures runs on every item
	    change (SetItemButtonTexture / SetItemButtonQuality call it), so it is followed
	    (hooksecurefunc on each button) and after it: Normal / Pushed / Highlight to alpha 0,
	    SlotHighlightTexture becomes our rim in the accent (an "open" ring on the icon's edge),
	    the icon cropped unless it is an atlas (a crop would cut the atlas' own coordinates)
	  * Count (and the backpack's FreeSlots) are never given a font by code

	Micro menu buttons (Blizzard_MicroMenu: Mainline/MainMenuBarMicroButtons.xml / .lua,
	Camelot/MainMenuBarMicroButtonsOverrides.lua, Camelot/MicroMenuContainerOverrides.lua,
	Camelot/MainMenuBarMicroMenu.xml):
	  * each button (MainMenuBarMicroButton template) draws its icon with the Normal / Pushed /
	    Disabled / Highlight atlases ("UI-HUD-MicroMenu-<name>-Up", ...: the icon with its own
	    shadow; SetPushed / SetNormal and the latency OnUpdate of the main menu button set them
	    again) and its tile with two textures of its own: Background ("...-ButtonBG-Up") and
	    PushedBackground ("...-ButtonBG-Down"), only shown / hidden by SetPushed / SetNormal,
	    never given an alpha: both go to alpha 0 and our box takes the tile's place (inside
	    the button by MICRO_INSET_X / _Y: the tile's size as it shows on this client; the
	    button's own rect is wider, its neighbours overlap it by 5). The icon atlases,
	    the portrait, the guild emblem, FlashBorder / FlashContent (the pulse), the notification
	    overlay and the performance bar are left as they are
	  * SetPushed / SetNormal (the button's panel open or not) are followed (hooksecurefunc on
	    each button) to paint our rim in the accent while pushed
	  * the strip behind them is MicroMenu's BorderArt / BackgroundArt (Camelot XML): never set
	    by code, alpha 0 holds. The buttons are listed in Camelot's GenerateButtonInfos; the
	    others made by the XML (achievements, player spells) are dressed too when they exist

	Taint: our textures are made on the buttons but kept in our own weak tables (no field is
	written on the game's frames); hooks are hooksecurefunc only; the game's textures only get
	alpha, colour, a texture, slice margins and coordinates (SlotHighlightTexture and the
	icons); nothing of the game's is shown, hidden, moved, sized or scripted. None of these
	buttons is protected, but the pass still waits for the end of combat when the game loads
	in combat.
--]]

local _, F = ...
local T = F.Theme

F.AddStrings({
	OPT_SKIN_BAGBAR = "Bag buttons in ForeverUI's look",
	OPT_SKIN_BAGBAR_TIP = "The backpack and bag slots next to the menu: rounded dark box, thin rim, gold under the mouse and a blue ring while a bag is open.",
	OPT_SKIN_MICROMENU = "Menu buttons in ForeverUI's look",
	OPT_SKIN_MICROMENU_TIP = "The small menu buttons (character, spellbook, quests...): our box and rim instead of the game's tiles. The icons, flashes and alerts stay the game's.",
}, {
	OPT_SKIN_BAGBAR = "Botões das bolsas no visual do ForeverUI",
	OPT_SKIN_BAGBAR_TIP = "A mochila e os espaços de bolsa ao lado do menu: caixa escura arredondada, filete fino, dourado com o mouse em cima e um anel azul com a bolsa aberta.",
	OPT_SKIN_MICROMENU = "Botões de menu no visual do ForeverUI",
	OPT_SKIN_MICROMENU_TIP = "Os botões pequenos do menu (personagem, grimório, missões...): a nossa caixa e filete no lugar dos quadros do jogo. Os ícones, piscadas e alertas continuam os do jogo.",
})

local SLICE = T.slice.box
local OUTSET = 1 -- the bag buttons' box reaches this far past the icon (BagsBar's bagPadding
	-- is 2: a wider box would cover its neighbour's rim)
-- a micro button is 32x40 and its neighbours overlap it by 5 (the template's childXPadding);
-- the game's tile shows about 22x32 in the middle (measured on a screenshot of this client):
-- our box sits there, this far inside the button
local MICRO_INSET_X, MICRO_INSET_Y = 5, 4
-- Our painted icon per micro button (Media/Micro/<name>.tga, temp/prompts/icons/46-micro-menu-icons.md):
-- the game's icon atlases (Normal / Pushed / Disabled / Highlight) held at alpha 0 (the game
-- sets their alpha itself: OnEnter / OnLeave, SetPushed / SetNormal), ours MICRO_ICON_INSET in
-- from our box, 1 px down while pushed, grey while disabled. The character portrait stays.
local MICRO_ICON_INSET, MICRO_ICON_SIZE = 1, 20 -- (the size until the button has its width)
local MICRO_ICONS = {
	ProfessionMicroButton = "micro_professions",
	SpellbookMicroButton = "micro_spellbook",
	TalentMicroButton = "micro_talents",
	PlayerSpellsMicroButton = "micro_talents",
	AchievementMicroButton = "micro_achievements",
	LegacyMicroButton = "micro_legacy",
	QuestLogMicroButton = "micro_questlog",
	HousingMicroButton = "micro_housing",
	GuildMicroButton = "micro_guild",
	LFDMicroButton = "micro_groupfinder",
	CollectionsMicroButton = "micro_collections",
	EJMicroButton = "micro_journal",
	HelpMicroButton = "micro_help",
	StoreMicroButton = "micro_store",
	MainMenuMicroButton = "micro_menu",
}

local function HoldHidden(texture, alpha)
	if alpha ~= 0 then texture:SetAlpha(0) end
end
local CROP = 0.08 -- of the icon's width, on each side
local NUMBER_FONT = T.font.Number:GetFont()

local BAG_BUTTONS = {
	"MainMenuBarBackpackButton", "CharacterBag0Slot", "CharacterBag1Slot", "CharacterBag2Slot",
	"CharacterBag3Slot", "CharacterReagentBag0Slot", "KeyRingButton",
}

local MICRO_BUTTONS = {
	"CharacterMicroButton", "ProfessionMicroButton", "PlayerSpellsMicroButton", "SpellbookMicroButton",
	"TalentMicroButton", "AchievementMicroButton", "LegacyMicroButton", "QuestLogMicroButton",
	"HousingMicroButton", "GuildMicroButton", "LFDMicroButton", "CollectionsMicroButton", "EJMicroButton",
	"HelpMicroButton", "StoreMicroButton", "MainMenuMicroButton",
}

local BagSkin, MicroSkin = {}, {}
local bagButtons = setmetatable({}, {__mode = "k"}) -- button -> {fill, rim}
local microButtons = setmetatable({}, {__mode = "k"}) -- button -> {fill, rim}
local fillAlpha = F.Skins.defaults.buttonAlpha


--[[ Pieces ]]--

local function Slice(texture)
	if texture.SetTextureSliceMargins then
		texture:SetTextureSliceMargins(SLICE, SLICE, SLICE, SLICE)
		if Enum.UITextureSliceMode then
			texture:SetTextureSliceMode(Enum.UITextureSliceMode.Stretched)
		end
		return true
	end
end

-- A theme texture on button, nine-sliced, over its rect grown by dx, dy px (shrunk if negative).
local function SlicedTexture(button, file, layer, sublevel, dx, dy)
	local texture = button:CreateTexture(nil, layer, nil, sublevel)
	texture:SetTexture(T.Texture(file))
	if not Slice(texture) and file == "fill" then
		texture:SetColorTexture(1, 1, 1, 1) -- (no nine-slice on this client: square corners)
	end
	texture:SetPoint("TOPLEFT", button, "TOPLEFT", -dx, dy)
	texture:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", dx, -dy)
	return texture
end

-- Our box on a button: the fill, the rim at rest and the gold rim the game shows on mouse-over.
local function Box(button, dx, dy)
	local fill = SlicedTexture(button, "fill", "BACKGROUND", -8, dx, dy)
	fill:SetVertexColor(T.RGBA("control", fillAlpha))
	local rim = SlicedTexture(button, "rim", "BORDER", -8, dx, dy)
	rim:SetVertexColor(T.RGBA("rimSoft"))
	local hover = SlicedTexture(button, "rim", "HIGHLIGHT", 7, dx, dy)
	hover:SetVertexColor(T.RGBA("rimStrong"))
	return {fill = fill, rim = rim}
end

-- A text in the number font, at the game's size, outlined (it sits on the icon).
local function NumberFont(text)
	if type(text) ~= "table" or not text.GetFont then return end
	local _, size = text:GetFont()
	if type(size) ~= "number" or size <= 0 then return end
	text:SetFont(NUMBER_FONT, size, "OUTLINE")
	text:SetTextColor(T.RGBA("text"))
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


--[[ Bag buttons ]]--

-- after button:UpdateTextures() (see the header)
local function AfterBagTextures(button)
	if not bagButtons[button] then return end
	local normal, pushed = button:GetNormalTexture(), button:GetPushedTexture()
	local highlight = button:GetHighlightTexture()
	if normal then normal:SetAlpha(0) end
	if pushed then pushed:SetAlpha(0) end
	if highlight then highlight:SetAlpha(0) end

	local open = button.SlotHighlightTexture
	if type(open) == "table" and open.SetTexture then
		open:SetTexture(T.Texture("rim"))
		open:SetTexCoord(0, 1, 0, 1)
		Slice(open)
		open:SetBlendMode("BLEND")
		open:SetVertexColor(T.RGBA("accent"))
	end

	local icon = button.icon
	if type(icon) == "table" and icon.SetTexCoord and not (icon.GetAtlas and icon:GetAtlas()) then
		icon:SetTexCoord(CROP, 1 - CROP, CROP, 1 - CROP)
	end
end

local function DressBagButton(button)
	if bagButtons[button] or type(button) ~= "table" or type(button.IsObjectType) ~= "function" then return end
	if (button.IsForbidden and button:IsForbidden()) or not button:IsObjectType("Button") then return end
	bagButtons[button] = Box(button, OUTSET, OUTSET)
	AfterBagTextures(button)
	NumberFont(button.Count)
	NumberFont(button.FreeSlots)
	if type(button.UpdateTextures) == "function" then
		hooksecurefunc(button, "UpdateTextures", AfterBagTextures)
	end
end

-- after BagsBar:UpdateDividers()
local function AfterBagDividers(bar)
	FadePool(bar.HorizontalDividersPool)
	FadePool(bar.VerticalDividersPool)
end

local function DressBags()
	local bar = _G.BagsBar
	if type(bar) == "table" and type(bar.GetObjectType) == "function" then
		if bar.BorderArt then bar.BorderArt:SetAlpha(0) end
		AfterBagDividers(bar)
		if type(bar.UpdateDividers) == "function" then
			hooksecurefunc(bar, "UpdateDividers", AfterBagDividers)
		end
	end
	for _, name in ipairs(BAG_BUTTONS) do
		local button = _G[name]
		if button then F.Call(DressBagButton, button) end
	end
end


--[[ Micro menu buttons ]]--

-- Our rim in the accent while the button is pushed (its panel open), else the soft gold.
local function PaintMicroRim(button, pushed)
	local refs = microButtons[button]
	if refs then refs.rim:SetVertexColor(T.RGBA(pushed and "accent" or "rimSoft")) end
end

-- Our icon: 1 px down while pushed, grey while the button is disabled.
local function PaintMicroIcon(button, pushed)
	local refs = microButtons[button]
	local icon = refs and refs.icon
	if not icon then return end
	local y = pushed and -1 or 0
	-- a square as wide as our box less the inset (the tile is taller than wide), centred on it
	local width = (button:GetWidth() or 0) - 2 * MICRO_INSET_X - 2 * MICRO_ICON_INSET
	if width <= 0 then width = MICRO_ICON_SIZE end
	icon:ClearAllPoints()
	icon:SetSize(width, width)
	icon:SetPoint("CENTER", refs.fill, "CENTER", 0, y)
	local enabled = not button.IsEnabled or button:IsEnabled()
	icon:SetDesaturated(not enabled)
	icon:SetVertexColor(1, 1, 1, enabled and 1 or 0.6)
end

-- after button:SetPushed() / button:SetNormal()
local function AfterPushed(button) PaintMicroRim(button, true) PaintMicroIcon(button, true) end
local function AfterNormal(button) PaintMicroRim(button, false) PaintMicroIcon(button, false) end

-- The game's icon out of sight (its atlases are set again on each state: the alpha holds) and
-- ours on the box.
local function DressMicroIcon(button, refs)
	local path = MICRO_ICONS[button:GetName() or ""]
	if not path then return end
	for _, method in ipairs({"GetNormalTexture", "GetPushedTexture", "GetDisabledTexture", "GetHighlightTexture"}) do
		local texture = button[method] and button[method](button)
		if texture then
			texture:SetAlpha(0)
			hooksecurefunc(texture, "SetAlpha", HoldHidden)
		end
	end
	local icon = button:CreateTexture(nil, "ARTWORK", nil, 7)
	icon:SetTexture(F.media .. "Media\\Micro\\" .. path)
	refs.icon = icon
	PaintMicroIcon(button, button.GetButtonState and button:GetButtonState() == "PUSHED")
	for _, method in ipairs({"Enable", "Disable", "SetEnabled"}) do
		if type(button[method]) == "function" then
			hooksecurefunc(button, method, function(self)
				F.Call(PaintMicroIcon, self, self.GetButtonState and self:GetButtonState() == "PUSHED")
			end)
		end
	end
end

local function DressMicroButton(button)
	if microButtons[button] or type(button) ~= "table" or type(button.IsObjectType) ~= "function" then return end
	if (button.IsForbidden and button:IsForbidden()) or not button:IsObjectType("Button") then return end

	microButtons[button] = Box(button, -MICRO_INSET_X, -MICRO_INSET_Y)
	F.Call(DressMicroIcon, button, microButtons[button])

	if button.Background then button.Background:SetAlpha(0) end
	if button.PushedBackground then button.PushedBackground:SetAlpha(0) end

	PaintMicroRim(button, button.GetButtonState and button:GetButtonState() == "PUSHED")
	if type(button.SetPushed) == "function" then hooksecurefunc(button, "SetPushed", AfterPushed) end
	if type(button.SetNormal) == "function" then hooksecurefunc(button, "SetNormal", AfterNormal) end
end

local function DressMicroMenu()
	local menu = _G.MicroMenu
	if type(menu) == "table" then
		if menu.BorderArt then menu.BorderArt:SetAlpha(0) end
		if menu.BackgroundArt then menu.BackgroundArt:SetAlpha(0) end
	end
	for _, name in ipairs(MICRO_BUTTONS) do
		local button = _G[name]
		if button then F.Call(DressMicroButton, button) end
	end
end


--[[ Modules ]]--

-- When the game loads in combat, the pass waits for its end.
local function Run(func)
	if InCombatLockdown() then
		F:RegisterEventOnce("PLAYER_REGEN_ENABLED", func)
	else
		func()
	end
end

-- buttonAlpha changed (live): every box of that skin repainted now.
local function Repaint(boxes, db)
	fillAlpha = tonumber(db.buttonAlpha) or fillAlpha
	for _, refs in pairs(boxes) do refs.fill:SetVertexColor(T.RGBA("control", fillAlpha)) end
end

function BagSkin.Apply(_, db)
	fillAlpha = tonumber(db.buttonAlpha) or fillAlpha
	Run(DressBags)
end

function BagSkin.Refresh(_, db) Repaint(bagButtons, db) end

function MicroSkin.Apply(_, db)
	fillAlpha = tonumber(db.buttonAlpha) or fillAlpha
	Run(DressMicroMenu)
end

function MicroSkin.Refresh(_, db) Repaint(microButtons, db) end

F.Skins:Register("bagbar", BagSkin)
F.Skins:Register("micromenu", MicroSkin)
