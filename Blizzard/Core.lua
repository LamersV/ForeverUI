--[[
	ForeverUI - the game's own interface in ForeverUI's look (phase 4)

	Each file in Blizzard/ dresses one part of the game's interface: tooltips, the world
	map's frame, menus. The chat (Hub/ChatSkin.lua, Hub/ChatBar.lua) and the minimap (Map/)
	keep their own files and options; this one holds what the new skins share:

		F.Skins:DB()            F.saved.skins with its defaults (after login)
		F.Skins:On(key)         true when that skin is turned on
		F.Skins:Register(key, module)   module.Apply(db) runs at login when the skin is on;
		                        module.Refresh(db), if any, after a "live" option changes
		                        (only once Apply has run: a skin turned off is not refreshed)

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

Skins.defaults = {
	tooltips = true, -- GameTooltip and its relatives in our box and fonts
	tooltipQuality = true, -- an item tooltip's rim in the item's quality colour
	tooltipClass = true, -- a player's name in the class colour
	worldmap = true, -- the world map's frame in our window look
	menus = true, -- the game's menus (dropdowns, right-click menus) in our look
	actionbars = true, -- the action buttons' frame, icon crop and texts in our look
	buttonAlpha = 0.4, -- opacity of the dark box behind the action, bag and menu buttons (live)
	statusbars = true, -- the experience / reputation bars in our look (Blizzard/StatusBars.lua)
	statusbarTicks = true, -- faint segment marks on those bars (live)
	castbars = true, -- the player's cast bar and the weapon swing bars in our look (Blizzard/CastBars.lua)
	auras = true, -- the player's buffs, debuffs and weapon enchants in our look (Blizzard/Auras.lua)
	tracker = true, -- the quest / objective tracker in our look (Blizzard/ObjectiveTracker.lua)
	durability = true, -- the armour figure of worn / broken equipment in our look (Blizzard/Durability.lua)
	nameplates = true, -- the nameplates over units in our look (Blizzard/Nameplates.lua)
	bagbar = true, -- the bag buttons next to the micro menu in our look (Blizzard/HudBars.lua)
	bagcompact = true, -- only the backpack, with our icon, gauge and key ring (Blizzard/BagBar.lua, live)
	micromenu = true, -- the micro menu buttons in our look (Blizzard/HudBars.lua)
	vehicleleave = true, -- the taxi / vehicle leave button in our look (Blizzard/VehicleLeave.lua)
	spellbook = true, -- the spellbook window in our look (Blizzard/SpellBook.lua)
	character = true, -- the character window and its tabs in our look (Blizzard/Character.lua)
	loot = true, -- the loot window in our look (Blizzard/Loot.lua)
	talents = true, -- the talents window in our look (Blizzard/Talents.lua)
	professions = true, -- the professions window in our look (Blizzard/Professions.lua)
	groupfinder = true, -- the game's group finder window in our look (Blizzard/GroupFinder.lua)
	guild = true, -- the guild & communities window in our look (Blizzard/Guild.lua)
	guildScale = 1.15, -- its size (the game's window, everything in it, scaled)
	social = true, -- the social window (friends, recent allies, requests, raid) in our look (Blizzard/Social.lua)
	collections = true, -- the collections window in our look (Blizzard/Collections.lua)
	legacy = true, -- the legacy window (progress track, tree, challenges) in our look (Blizzard/Legacy.lua)
	mail = true, -- the mailbox window (inbox, send, open mail) in our look (Blizzard/Mail.lua)
	merchant = true, -- the vendor window (buy, buy back, repair) in our look (Blizzard/Merchant.lua)
	inspect = true, -- the inspect window (another player's equipment) in our look (Blizzard/Inspect.lua)
	trainer = true, -- the class, profession and pet trainers' window in our look (Blizzard/Trainer.lua)
	taxi = true, -- the flight master's map with our wings (Blizzard/Taxi.lua)
	auction = true, -- the auction house window in our look (Blizzard/AuctionHouse.lua)
	dressup = true, -- the dressing room in our look (Blizzard/DressUp.lua)
	transmog = true, -- the transmogrifier's window in our look (Blizzard/Transmog.lua)
	calendar = true, -- the calendar window in our look (Blizzard/Calendar.lua)
	dialogue = true, -- our window in place of the game's quest and gossip windows (Blizzard/Dialogue/)
	dialogueInstance = true, -- the game's own windows inside dungeons and raids (live)
	dialogueMotion = true, -- a short fade when a page opens (live)
	dialogueCompactCoins = true, -- currency rewards as icon + amount, no name (live)
	dialogueForeverIcon = true, -- the "new to Forever" tag on quests (live)
	dialogueBook = true, -- our window for books, letters and plaques (Blizzard/Dialogue/Book.lua)
	damagemeter = true, -- the game's damage meter in our look (Blizzard/DamageMeter.lua)
	damageMeterAlpha = 0.6, -- its background's and rim's opacity (live)
	groupframes = true, -- the party and raid frames in our look (Blizzard/GroupFrames.lua)
	timerbars = true, -- the timer bars (breath, fatigue; tracked buff bars) in our look (Blizzard/TimerBars.lua)
	cursor = true, -- the world's mouse cursors (vendor, repair, herbs...) in our icons (Blizzard/Cursor.lua)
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

S:AddPage({key = "skins", title = L.PAGE_SKINS, icon = "Interface\\Icons\\INV_Misc_Gem_Variety_02", group = "interface",
	order = 65, domain = "skins", desc = L.SKINS_DESC,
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
		if Skins.modules.spellbook then
			P:Check{"spellbook", L.OPT_SKIN_SPELLBOOK, tip = L.OPT_SKIN_SPELLBOOK_TIP, reload = true}
		end
		if Skins.modules.character then
			P:Check{"character", L.OPT_SKIN_CHARACTER, tip = L.OPT_SKIN_CHARACTER_TIP, reload = true}
		end
		if Skins.modules.loot then
			P:Check{"loot", L.OPT_SKIN_LOOT, tip = L.OPT_SKIN_LOOT_TIP, reload = true}
		end
		if Skins.modules.talents then
			P:Check{"talents", L.OPT_SKIN_TALENTS, tip = L.OPT_SKIN_TALENTS_TIP, reload = true}
		end
		if Skins.modules.professions then
			P:Check{"professions", L.OPT_SKIN_PROFESSIONS, tip = L.OPT_SKIN_PROFESSIONS_TIP, reload = true}
		end
		if Skins.modules.groupfinder then
			P:Check{"groupfinder", L.OPT_SKIN_GROUPFINDER, tip = L.OPT_SKIN_GROUPFINDER_TIP, reload = true}
		end
		if Skins.modules.guild then
			local guild = P:Check{"guild", L.OPT_SKIN_GUILD, tip = L.OPT_SKIN_GUILD_TIP, reload = true}
			P:Slider{"guildScale", L.OPT_SKIN_GUILD_SCALE, 0.8, 1.5, 0.05, percent = true, live = true,
				parent = guild, tip = L.OPT_SKIN_GUILD_SCALE_TIP,
				disabled = function() return not Skins.applied.guild end,
				apply = function() Skins:Refresh("guild") end}
		end
		if Skins.modules.social then
			P:Check{"social", L.OPT_SKIN_SOCIAL, tip = L.OPT_SKIN_SOCIAL_TIP, reload = true}
		end
		if Skins.modules.collections then
			P:Check{"collections", L.OPT_SKIN_COLLECTIONS, tip = L.OPT_SKIN_COLLECTIONS_TIP, reload = true}
		end
		if Skins.modules.legacy then
			P:Check{"legacy", L.OPT_SKIN_LEGACY, tip = L.OPT_SKIN_LEGACY_TIP, reload = true}
		end
		if Skins.modules.mail then
			P:Check{"mail", L.OPT_SKIN_MAIL, tip = L.OPT_SKIN_MAIL_TIP, reload = true}
		end
		if Skins.modules.merchant then
			P:Check{"merchant", L.OPT_SKIN_MERCHANT, tip = L.OPT_SKIN_MERCHANT_TIP, reload = true}
		end
		if Skins.modules.inspect then
			P:Check{"inspect", L.OPT_SKIN_INSPECT, tip = L.OPT_SKIN_INSPECT_TIP, reload = true}
		end
		if Skins.modules.trainer then
			P:Check{"trainer", L.OPT_SKIN_TRAINER, tip = L.OPT_SKIN_TRAINER_TIP, reload = true}
		end
		if Skins.modules.taxi then
			P:Check{"taxi", L.OPT_SKIN_TAXI, tip = L.OPT_SKIN_TAXI_TIP, reload = true}
		end
		if Skins.modules.auction then
			P:Check{"auction", L.OPT_SKIN_AUCTION, tip = L.OPT_SKIN_AUCTION_TIP, reload = true}
		end
		if Skins.modules.dressup then
			P:Check{"dressup", L.OPT_SKIN_DRESSUP, tip = L.OPT_SKIN_DRESSUP_TIP, reload = true}
		end
		if Skins.modules.transmog then
			P:Check{"transmog", L.OPT_SKIN_TRANSMOG, tip = L.OPT_SKIN_TRANSMOG_TIP, reload = true}
		end
		if Skins.modules.calendar then
			P:Check{"calendar", L.OPT_SKIN_CALENDAR, tip = L.OPT_SKIN_CALENDAR_TIP, reload = true}
		end
		if Skins.modules.dialogue then
			local dialogue = P:Check{"dialogue", L.OPT_SKIN_DIALOGUE, tip = L.OPT_SKIN_DIALOGUE_TIP, reload = true}
			P:Check{"dialogueInstance", L.OPT_DIALOGUE_INSTANCE, parent = dialogue,
				apply = function() Skins:Refresh("dialogue") end}
			P:Check{"dialogueMotion", L.OPT_DIALOGUE_MOTION, parent = dialogue}
			P:Check{"dialogueCompactCoins", L.OPT_DIALOGUE_COINS, tip = L.OPT_DIALOGUE_COINS_TIP, parent = dialogue}
			P:Check{"dialogueForeverIcon", L.OPT_DIALOGUE_FOREVER, parent = dialogue}
			P:Check{"dialogueBook", L.OPT_DIALOGUE_BOOK, parent = dialogue, reload = true}
		end

		P:Section(L.SEC_SKIN_HUD)
		P:Check{"actionbars", L.OPT_SKIN_ACTIONBARS, tip = L.OPT_SKIN_ACTIONBARS_TIP, reload = true}
		-- (each file brings its own strings: a row only when its file is loaded)
		if Skins.modules.statusbars then
			local statusbars = P:Check{"statusbars", L.OPT_SKIN_STATUSBARS, tip = L.OPT_SKIN_STATUSBARS_TIP, reload = true}
			P:Check{"statusbarTicks", L.OPT_SKIN_STATUSBAR_TICKS, parent = statusbars,
				disabled = function() return not Skins.applied.statusbars end, -- (live once dressed)
				apply = function() Skins:Refresh("statusbars") end}
		end
		if Skins.modules.castbars then
			P:Check{"castbars", L.OPT_SKIN_CASTBARS, tip = L.OPT_SKIN_CASTBARS_TIP, reload = true}
		end
		if Skins.modules.auras then
			P:Check{"auras", L.OPT_SKIN_AURAS, tip = L.OPT_SKIN_AURAS_TIP, reload = true}
		end
		if Skins.modules.tracker then
			P:Check{"tracker", L.OPT_SKIN_TRACKER, tip = L.OPT_SKIN_TRACKER_TIP, reload = true}
		end
		if Skins.modules.durability then
			P:Check{"durability", L.OPT_SKIN_DURABILITY, tip = L.OPT_SKIN_DURABILITY_TIP, reload = true}
		end
		if Skins.modules.nameplates then
			P:Check{"nameplates", L.OPT_SKIN_NAMEPLATES, tip = L.OPT_SKIN_NAMEPLATES_TIP, reload = true}
		end
		if Skins.modules.bagbar then
			P:Check{"bagbar", L.OPT_SKIN_BAGBAR, tip = L.OPT_SKIN_BAGBAR_TIP, reload = true}
		end
		if Skins.modules.bagcompact then
			-- live both ways: the module dresses the backpack the first time it is turned on
			P:Check{"bagcompact", L.OPT_SKIN_BAGCOMPACT, tip = L.OPT_SKIN_BAGCOMPACT_TIP, apply = function()
				Skins.applied.bagcompact = true
				Skins:Refresh("bagcompact")
			end}
		end
		if Skins.modules.micromenu then
			P:Check{"micromenu", L.OPT_SKIN_MICROMENU, tip = L.OPT_SKIN_MICROMENU_TIP, reload = true}
		end
		if Skins.modules.vehicleleave then
			P:Check{"vehicleleave", L.OPT_SKIN_VEHICLELEAVE, tip = L.OPT_SKIN_VEHICLELEAVE_TIP, reload = true}
		end
		if Skins.modules.damagemeter then
			local damagemeter = P:Check{"damagemeter", L.OPT_SKIN_DAMAGEMETER, tip = L.OPT_SKIN_DAMAGEMETER_TIP, reload = true}
			P:Slider{"damageMeterAlpha", L.OPT_SKIN_DAMAGEMETER_ALPHA, 0, 1, 0.05, percent = true, live = true,
				parent = damagemeter, tip = L.OPT_SKIN_DAMAGEMETER_ALPHA_TIP,
				disabled = function() return not Skins.applied.damagemeter end,
				apply = function() Skins:Refresh("damagemeter") end}
		end
		if Skins.modules.groupframes then
			P:Check{"groupframes", L.OPT_SKIN_GROUPFRAMES, tip = L.OPT_SKIN_GROUPFRAMES_TIP, reload = true}
		end
		if Skins.modules.timerbars then
			P:Check{"timerbars", L.OPT_SKIN_TIMERBARS, tip = L.OPT_SKIN_TIMERBARS_TIP, reload = true}
		end
		if Skins.modules.cursor then
			P:Check{"cursor", L.OPT_SKIN_CURSOR, tip = L.OPT_SKIN_CURSOR_TIP, reload = true}
		end
		P:Slider{"buttonAlpha", L.OPT_SKIN_BUTTON_ALPHA, 0.1, 1, 0.05, percent = true, live = true,
			tip = L.OPT_SKIN_BUTTON_ALPHA_TIP, disabled = ButtonAlphaOff, apply = function()
				Skins:Refresh("actionbars")
				Skins:Refresh("bagbar")
				Skins:Refresh("bagcompact")
				Skins:Refresh("micromenu")
				Skins:Refresh("vehicleleave")
			end}

		P:Section(L.SEC_SKIN_ELSEWHERE)
		P:Note(L.SKINS_ELSEWHERE)
	end)
