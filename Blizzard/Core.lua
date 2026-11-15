--[[
	ForeverUI - the game's own interface in ForeverUI's look (phase 4)

	Each file in Blizzard/ dresses one part of the game's interface: tooltips, the world
	map's frame, menus. The chat (Hub/ChatSkin.lua, Hub/ChatBar.lua) and the minimap (Map/)
	keep their own files and options; this one holds what the new skins share:

		F.Skins:DB()            F.saved.skins with its defaults (after login)
		F.Skins:On(key)         true when that skin is turned on
		F.Skins:Register(key, module)   module.Apply(db) runs at login when the skin is on;
		                        module.Refresh(db), if any, after a "live" option changes

	Rules every skin follows (the game's frames are used in combat and by its own code):
		- only looks: textures, colours, fonts; never SetScript, never fields or tables of
		  the game's frames, never anything protected; hooksecurefunc to follow redraws
		- turning a skin off takes effect after a reload (a frame already dressed is not
		  undressed), so those options say so
--]]

local _, F = ...
local S = F.Settings
local L = F.L

local Skins = {modules = {}}
F.Skins = Skins

Skins.defaults = {
	tooltips = true, -- GameTooltip and its relatives in our box and fonts
	tooltipQuality = true, -- an item tooltip's rim in the item's quality colour
	tooltipClass = true, -- a player's name in the class colour
	worldmap = true, -- the world map's frame in our window look
	menus = true, -- the game's menus (dropdowns, right-click menus) in our look
	actionbars = true, -- the action buttons' frame, icon crop and texts in our look
}

function Skins:DB()
	F.saved.skins = F.MergeDefaults(type(F.saved.skins) == "table" and F.saved.skins or {}, self.defaults)
	return F.saved.skins
end

function Skins:On(key)
	return self:DB()[key] and true or false
end

function Skins:Register(key, module)
	self.modules[key] = module
end

function Skins:Refresh(key)
	local module = self.modules[key]
	if module and module.Refresh then F.Call(module.Refresh, module, self:DB()) end
end

-- At login, after every part (the Blizzard/ files load before Hub, Map and Groups, but the
-- frames they dress exist by then).
F:RegisterEventOnce("PLAYER_LOGIN", function()
	local db = Skins:DB()
	for key, module in pairs(Skins.modules) do
		if db[key] and module.Apply then F.Call(module.Apply, module, db) end
	end
end)


--[[ Options: Interface > The game's look ]]--

S:AddPage({key = "skins", title = L.PAGE_SKINS, icon = "Interface\\Icons\\INV_Misc_Gem_Variety_02", group = "interface",
	order = 65, domain = "core", desc = L.SKINS_DESC,
	db = function() return Skins:DB() end, defaults = Skins.defaults},
	function(P)
		P:Section(L.SEC_SKIN_TOOLTIPS)
		local tooltips = P:Check{"tooltips", L.OPT_SKIN_TOOLTIPS, tip = L.OPT_SKIN_TOOLTIPS_TIP, reload = true}
		P:Check{"tooltipQuality", L.OPT_SKIN_TOOLTIP_QUALITY, parent = tooltips,
			apply = function() Skins:Refresh("tooltips") end}
		P:Check{"tooltipClass", L.OPT_SKIN_TOOLTIP_CLASS, parent = tooltips,
			apply = function() Skins:Refresh("tooltips") end}

		P:Section(L.SEC_SKIN_WINDOWS)
		P:Check{"worldmap", L.OPT_SKIN_WORLDMAP, tip = L.OPT_SKIN_WORLDMAP_TIP, reload = true}
		P:Check{"menus", L.OPT_SKIN_MENUS, tip = L.OPT_SKIN_MENUS_TIP, reload = true}
		P:Check{"actionbars", L.OPT_SKIN_ACTIONBARS, tip = L.OPT_SKIN_ACTIONBARS_TIP, reload = true}

		P:Section(L.SEC_SKIN_ELSEWHERE)
		P:Note(L.SKINS_ELSEWHERE)
	end)
