--[[
	ForeverUI - the game's own interface in ForeverUI's look (phase 4)

	Each file in Blizzard/ dresses one part of the game's interface: tooltips, the world
	map's frame, menus. The chat (Hub/ChatSkin.lua, Hub/ChatBar.lua) and the minimap (Map/)
	keep their own files and options; this one holds what the new skins share:

		F.Skins:DB()            F.saved.skins with its defaults (after login)
		F.Skins:On(key)         true when that skin is turned on
		F.Skins:Register(key, module, spec)   module.Apply(db) runs at login when the skin is on;
		                        module.Refresh(db), if any, after a "live" option changes
		                        (only once Apply has run: a skin turned off is not refreshed).
		                        spec declares the skin's row on the options page (one file per
		                        skin: nothing to add here):
		    spec.section        "tooltips", "windows" (default) or "hud": where its row sits,
		                        in the order the files load
		    spec.default        on or off by default (true)
		    spec.live           turned on and off at once (its Refresh does it), no reload
		    spec.defaults       its own saved values and their defaults ({guildScale = 1.15})
		    spec.options(P, row, Skins)   its own rows under its check (parent = row)
		                        The row's text and tip are L.OPT_SKIN_<KEY> and L.OPT_SKIN_<KEY>_TIP.

	Rules every skin follows (the game's frames are used in combat and by its own code):
		- only looks: textures, colours, fonts; never SetScript, never fields or tables of
		  the game's frames, never anything protected; hooksecurefunc to follow redraws
		- turning a skin off takes effect after a reload (a frame already dressed is not
		  undressed), so those options say so
		- a skin stands down when an addon that remakes the same frames is enabled (CONFLICTS,
		  as FlareUI does for bags and nameplates): two addons dressing one frame fight at every
		  redraw; the chat says which one was left to which addon
--]]

local _, F = ...
local S = F.Settings
local L = F.L

F.AddStrings({
	SEC_SKIN_HUD = "Action bars and HUD",
	OPT_SKIN_BUTTON_ALPHA = "Opacity of the buttons' background",
	OPT_SKIN_BUTTON_ALPHA_TIP = "The dark box behind the action buttons, the bags and the menu buttons. Lower lets the game show through empty slots.",
	SKIN_CONFLICT = "look of %s left to %s (it remakes the same frames).",
}, {
	SEC_SKIN_HUD = "Barras de ação e HUD",
	OPT_SKIN_BUTTON_ALPHA = "Opacidade do fundo dos botões",
	OPT_SKIN_BUTTON_ALPHA_TIP = "A caixa escura atrás dos botões de ação, das bolsas e dos botões de menu. Mais baixo deixa o jogo aparecer nos espaços vazios.",
	SKIN_CONFLICT = "visual de %s deixado para o %s (ele refaz os mesmos frames).",
})

-- Addons that remake the frames a skin dresses (by the skin's key). Only addons known to replace
-- or restyle those very frames; one that merely adds to them is not listed.
local CONFLICTS = {
	actionbars = {"Bartender4", "Dominos", "ElvUI", "FlareUI"},
	bagbar = {"Bartender4", "Dominos", "ElvUI", "FlareUI"},
	micromenu = {"Bartender4", "Dominos", "ElvUI", "FlareUI"},
	auras = {"ElvUI", "FlareUI"},
	castbars = {"Quartz", "ElvUI"},
	gamemenu = {"ElvUI"},
	popups = {"ElvUI"},
	groupframes = {"Grid2", "VuhDo", "Cell", "ElvUI", "FlareUI"},
	nameplates = {"Plater", "Kui_Nameplates", "TidyPlates_ThreatPlates", "NeatPlates", "ElvUI"},
	tooltips = {"TipTac", "TinyTooltip", "ElvUI", "FlareUI"},
	tracker = {"ElvUI", "FlareUI"},
	worldmap = {"Leatrix_Maps", "ElvUI"},
}

-- The enabled addon that remakes this skin's frames, or nil.
local function Conflict(key)
	local list = CONFLICTS[key]
	if not (list and C_AddOns and C_AddOns.IsAddOnLoaded) then return end
	for _, addon in ipairs(list) do
		if C_AddOns.IsAddOnLoaded(addon) then return addon end
	end
end

local Skins = {modules = {}, applied = {}}
F.Skins = Skins

-- The values every skin shares; each skin's own on / off and options come with its Register.
Skins.defaults = {
	buttonAlpha = 0.4, -- opacity of the dark box behind the action, bag and menu buttons (live)
}

local SECTIONS = {"tooltips", "windows", "hud"}
local SECTION_TITLE = {tooltips = "SEC_SKIN_TOOLTIPS", windows = "SEC_SKIN_WINDOWS", hud = "SEC_SKIN_HUD"}
Skins.order = {tooltips = {}, windows = {}, hud = {}} -- section -> the skins' keys, in load order

function Skins:DB()
	F.saved.skins = F.MergeDefaults(type(F.saved.skins) == "table" and F.saved.skins or {}, self.defaults)
	return F.saved.skins
end

function Skins:On(key)
	return self:DB()[key] and true or false
end

function Skins:Register(key, module, spec)
	spec = spec or {}
	self.modules[key] = module
	module.fuiSpec = spec
	self.defaults[key] = spec.default ~= false
	for name, value in pairs(spec.defaults or {}) do self.defaults[name] = value end
	local list = self.order[spec.section or "windows"]
	list[#list + 1] = key
end

function Skins:Refresh(key)
	local module = self.modules[key]
	if module and module.Refresh and self.applied[key] then F.Call(module.Refresh, module, self:DB()) end
end

-- At login, after every part (the Blizzard/ files load before Hub, Map and Groups, but the
-- frames they dress exist by then).
F:RegisterEventOnce("PLAYER_LOGIN", function()
	local db = Skins:DB()
	for key, module in pairs(Skins.modules) do
		if db[key] and module.Apply then
			local other = Conflict(key)
			if other then
				F:Print(L.SKIN_CONFLICT:format(key, other))
			else
				Skins.applied[key] = true
				F.Call(module.Apply, module, db)
			end
		end
	end
end)


--[[ Options: Interface > The game's look ]]--

-- The buttons' opacity acts only on a skin dressed since login and still on.
local BUTTON_SKINS = {"actionbars", "bagbar", "bagcompact", "micromenu", "vehicleleave"}
local function ButtonAlphaOff()
	local db = Skins:DB()
	for _, key in ipairs(BUTTON_SKINS) do
		if Skins.applied[key] and db[key] then return false end
	end
	return true
end

-- One skin's row (and its own rows under it).
local function SkinRow(P, key)
	local spec = Skins.modules[key].fuiSpec
	local name = "OPT_SKIN_" .. key:upper()
	local row
	if spec.live then
		-- live both ways: the module dresses its frames the first time it is turned on
		row = P:Check{key, L[name], tip = L[name .. "_TIP"], apply = function()
			Skins.applied[key] = true
			Skins:Refresh(key)
		end}
	else
		row = P:Check{key, L[name], tip = L[name .. "_TIP"], reload = true}
	end
	if spec.options then spec.options(P, row, Skins) end
end

S:AddPage({key = "skins", title = L.PAGE_SKINS, icon = "Interface\\Icons\\INV_Misc_Gem_Variety_02", group = "interface",
	order = 65, domain = "skins", desc = L.SKINS_DESC,
	db = function() return Skins:DB() end, defaults = Skins.defaults},
	function(P)
		for _, section in ipairs(SECTIONS) do
			P:Section(L[SECTION_TITLE[section]])
			for _, key in ipairs(Skins.order[section]) do SkinRow(P, key) end
		end
		P:Slider{"buttonAlpha", L.OPT_SKIN_BUTTON_ALPHA, 0.1, 1, 0.05, percent = true, live = true,
			tip = L.OPT_SKIN_BUTTON_ALPHA_TIP, disabled = ButtonAlphaOff,
			apply = function() F.SkinKit.PaintGlass() end} -- (every HUD button's glass, Blizzard/Window.lua)

		P:Section(L.SEC_SKIN_ELSEWHERE)
		P:Note(L.SKINS_ELSEWHERE)
	end)
