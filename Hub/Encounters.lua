--[[
	Encounters: the enemy players you fought (of the other faction), each with how many times you
	killed them, they killed you, and the fights.

	No combat log reaches addons in this client, so a fight is told from what it gives:
	  * the units in sight (target, focus, mouseover, nameplates): an enemy player (a player of
	    the other faction) is noted with what can be read of it (name, realm, class, race, level,
	    guild), for the session;
	  * in a fight of yours (PLAYER_REGEN_DISABLED to _ENABLED), an enemy player who targets you,
	    or who is your target and in combat, takes part in it (looked at on the target's and the
	    nameplates' changes and once a second): when the fight ends, each one's fights go up;
	  * PARTY_KILL with a player for its target: your killing blow is a kill; a group member's
	    counts apart (the group's kills);
	  * your death (PLAYER_DEAD, the game's recap a moment later, as Hub/DeathLog.lua reads it):
	    the killing blow's source, when it is an enemy player (by its GUID when the recap gives
	    one, else by its name among the enemies noted this session), killed you.
	Where the game restricts who a unit is (the GUIDs secret), nothing is kept.

	Saved per character (ForeverUIDB.hub.pvp[character key][enemy GUID] = {name, realm, class,
	classText, race, level, guild, kills, deaths, group, fights, first, last, zone}), at most
	MAX_ENEMIES (the longest unseen go first); off with the option qol.pvpEncounters. Shown as the
	PvP view of the character window's History page (Blizzard/CharacterPages.lua; the dungeon
	runs of Map/DungeonTracker.lua are the other view): a row per enemy, the latest first, this
	character's or every one's.
--]]

local _, F = ...
local ns = F.Hub
local L = F.L -- (F.AddStrings writes there; the Hub's own table is ns.L)
local T = F.Theme
local UI = F.UI
local Kit = F.SkinKit

local Encounters = ns:NewModule("Encounters")

F.AddStrings({
	PVP_VIEW = "PvP",
	PVP_HINT = "The enemy players you fought: how many times you killed them and they killed you. Hover a row for the rest.",
	PVP_ME = "This character",
	PVP_ALL = "All characters",
	PVP_SUMMARY = "%d enemies  ·  you killed %d  ·  you died %d",
	PVP_WHO = "Enemy",
	PVP_KILLS = "Killed",
	PVP_DEATHS = "Died",
	PVP_FIGHTS = "Fights",
	PVP_LAST = "Last",
	PVP_EMPTY = "No enemy yet. An enemy player comes here when you fight: your target or targeting you in a fight, when you kill them or they kill you.",
	PVP_LEVEL = "Level %s",
	PVP_TIP_KILLS = "You killed them: %d",
	PVP_TIP_GROUP = "Your group killed them: %d",
	PVP_TIP_DEATHS = "They killed you: %d",
	PVP_TIP_FIGHTS = "Fights: %d",
	PVP_TIP_FIRST = "First: %s",
	PVP_TIP_LAST = "Last: %s",
	PVP_TIP_REALM = "Realm: %s",
	PVP_MIN_AGO = "%d min ago",
	PVP_HOURS_AGO = "%dh ago",
	PVP_OPEN = "Open the PvP encounters",
	MENU_PVP = "PvP encounters",
	SEC_PVP = "PvP encounters",
	OPT_PVP = "Keep the PvP encounters",
	OPT_PVP_TIP = "The enemy players you fight, with how many times you killed them and they killed you (History tab of the character window).",
	CMD_PVP = "the enemy players you fought",
}, {
	PVP_VIEW = "JxJ",
	PVP_HINT = "Os jogadores inimigos com quem você lutou: quantas vezes você matou e morreu para cada um. Passe o mouse numa linha para ver o resto.",
	PVP_ME = "Este personagem",
	PVP_ALL = "Todos os personagens",
	PVP_SUMMARY = "%d inimigos  ·  você matou %d  ·  você morreu %d",
	PVP_WHO = "Inimigo",
	PVP_KILLS = "Matei",
	PVP_DEATHS = "Morri",
	PVP_FIGHTS = "Lutas",
	PVP_LAST = "Último",
	PVP_EMPTY = "Nenhum inimigo ainda. Um jogador inimigo entra aqui quando vocês lutam: no seu alvo ou mirando você numa luta, quando você o mata ou ele mata você.",
	PVP_LEVEL = "Nível %s",
	PVP_TIP_KILLS = "Você matou: %d",
	PVP_TIP_GROUP = "Seu grupo matou: %d",
	PVP_TIP_DEATHS = "Matou você: %d",
	PVP_TIP_FIGHTS = "Lutas: %d",
	PVP_TIP_FIRST = "Primeira vez: %s",
	PVP_TIP_LAST = "Última vez: %s",
	PVP_TIP_REALM = "Reino: %s",
	PVP_MIN_AGO = "há %d min",
	PVP_HOURS_AGO = "há %dh",
	PVP_OPEN = "Abrir os encontros JxJ",
	MENU_PVP = "Encontros JxJ",
	SEC_PVP = "Encontros JxJ",
	OPT_PVP = "Guardar os encontros JxJ",
	OPT_PVP_TIP = "Os jogadores inimigos com quem você luta, com quantas vezes você matou e morreu para cada um (aba Histórico da janela do personagem).",
	CMD_PVP = "os jogadores inimigos com quem você lutou",
})

local MAX_ENEMIES = 1000
local SEEN_MAX = 600 -- enemies noted this session (the oldest go first)
local SCAN_EVERY = 1 -- seconds between looks at the nameplates in a fight
local RECAP_WAIT = 0.3 -- the recap is written as the death is handled (Hub/DeathLog.lua)
local NAMEPLATES = 40
local ROW = 36
local HEAD = 18
-- the races of each faction (a kill of a player not seen: one of your own is no enemy)
local FACTIONS = {
	Human = "Alliance", Dwarf = "Alliance", NightElf = "Alliance", Gnome = "Alliance", Draenei = "Alliance",
	Worgen = "Alliance", Orc = "Horde", Scourge = "Horde", Tauren = "Horde", Troll = "Horde", BloodElf = "Horde",
	Goblin = "Horde",
}

local settings, mine -- ns.db, this character's enemies
local myGUID, myFaction
local seen, seenCount = {}, 0 -- guid -> what was read of the enemy (this session)
local fight -- guid -> true: the enemies of the fight going on
local ticker
local view -- Kit.CharacterPage (the History page's PvP view)
local everyone = false -- every character's enemies


--[[ Noting enemies ]]--

local function Readable(value, fallback)
	return F.Readable(value, fallback)
end

-- The unit's GUID when it is an enemy player (a player of the other faction), else nil.
local function EnemyOf(unit)
	if not Readable(UnitExists(unit), false) or not Readable(UnitIsPlayer(unit), false) then return end
	local guid = F.ReadableText(UnitGUID(unit))
	if not guid or guid == myGUID then return end
	local faction = F.ReadableText(UnitFactionGroup(unit))
	if not faction or faction == myFaction or faction == "Neutral" then return end
	return guid
end

local function Trim()
	if seenCount <= SEEN_MAX then return end
	local list = {}
	for guid, info in pairs(seen) do list[#list + 1] = {guid, info.at or 0} end
	table.sort(list, function(a, b) return a[2] < b[2] end)
	for i = 1, #list - SEEN_MAX do seen[list[i][1]] = nil end
	seenCount = SEEN_MAX
end

local function Note(unit, guid)
	local info = seen[guid]
	if not info then
		info = {}
		seen[guid] = info
		seenCount = seenCount + 1
		Trim()
	end
	local name, realm = UnitName(unit)
	info.name = F.ReadableText(name) or info.name
	realm = F.ReadableText(realm)
	if realm and realm ~= "" then info.realm = realm end
	local classText, class = UnitClass(unit)
	info.class, info.classText = F.ReadableText(class) or info.class, F.ReadableText(classText) or info.classText
	info.race = F.ReadableText((UnitRace(unit))) or info.race
	local level = F.ReadableNumber(UnitLevel(unit))
	info.level = level and level > 0 and level or info.level
	info.guild = F.ReadableText((GetGuildInfo(unit))) or info.guild
	info.at = GetTime()
	return info
end

-- What the GUID says of a player not seen (a kill of one never in sight): nil for one of yours.
local function NoteByGUID(guid)
	if seen[guid] then return seen[guid] end
	if not GetPlayerInfoByGUID then return {} end
	local ok, classText, class, race, raceFile, _, name, realm = pcall(GetPlayerInfoByGUID, guid)
	if not ok then return {} end
	raceFile = F.ReadableText(raceFile)
	if raceFile and FACTIONS[raceFile] == myFaction then return nil end
	local info = {name = F.ReadableText(name), class = F.ReadableText(class), classText = F.ReadableText(classText),
		race = F.ReadableText(race), at = GetTime()}
	realm = F.ReadableText(realm)
	if realm and realm ~= "" then info.realm = realm end
	seen[guid] = info
	seenCount = seenCount + 1
	Trim()
	return info
end

-- This character's line of an enemy, with what was read of it last.
local function Entry(guid)
	if not mine then return end
	local entry = mine[guid]
	local now = time()
	if not entry then
		entry = {kills = 0, deaths = 0, group = 0, fights = 0, first = now}
		mine[guid] = entry
		local count = 0
		for _ in pairs(mine) do count = count + 1 end
		if count > MAX_ENEMIES then
			local oldest, at
			for key, each in pairs(mine) do
				if type(each) == "table" and key ~= guid and (not at or (each.last or 0) < at) then oldest, at = key, each.last or 0 end
			end
			if oldest then mine[oldest] = nil end
		end
	end
	local info = seen[guid]
	if info then
		for _, key in ipairs({"name", "realm", "class", "classText", "race", "level", "guild"}) do
			if info[key] ~= nil then entry[key] = info[key] end
		end
	end
	entry.last = now
	entry.zone = F.ReadableText(GetRealZoneText()) or entry.zone
	entry.firstZone = entry.firstZone or entry.zone
	return entry
end

local function Changed()
	if view then view:Refresh() end
end

-- A unit in sight: noted when an enemy; in a fight of yours, part of it when it targets you
-- or is your target and fighting.
local function Look(unit)
	local guid = EnemyOf(unit)
	if not guid then return end
	Note(unit, guid)
	if not fight or fight[guid] then return end
	local targetsMe = Readable(UnitIsUnit(unit .. "target", "player"), false)
	local mineAndFighting = Readable(UnitIsUnit(unit, "target"), false) and Readable(UnitAffectingCombat(unit), false)
	if targetsMe or mineAndFighting then fight[guid] = true end
end

local function Scan()
	Look("target")
	Look("focus")
	for i = 1, NAMEPLATES do
		local unit = "nameplate" .. i
		if Readable(UnitExists(unit), false) then Look(unit) end
	end
end

local function StartFight()
	if not settings.qol.pvpEncounters then return end
	fight = {}
	Scan()
	if ticker then ticker:Cancel() end
	ticker = C_Timer.NewTicker(SCAN_EVERY, function() F.Call(Scan) end)
end

local function EndFight()
	if ticker then
		ticker:Cancel()
		ticker = nil
	end
	if not fight then return end
	local any = false
	for guid in pairs(fight) do
		local entry = Entry(guid)
		if entry then
			entry.fights = (entry.fights or 0) + 1
			any = true
		end
	end
	fight = nil
	if any then Changed() end
end

local function OnPartyKill(_, attacker, target)
	if not (settings.qol.pvpEncounters and mine) then return end
	attacker, target = F.ReadableText(attacker), F.ReadableText(target)
	if not (target and target:find("^Player%-")) or target == myGUID then return end
	if not seen[target] and not NoteByGUID(target) then return end
	local entry = Entry(target)
	if not entry then return end
	if attacker == myGUID then
		entry.kills = (entry.kills or 0) + 1
	else
		entry.group = (entry.group or 0) + 1
	end
	if fight then
		fight[target] = true
	else
		entry.fights = (entry.fights or 0) + 1
	end
	Changed()
end

-- The enemy who dealt the killing blow of your newest death (the game's recap lists it first).
local function Killer()
	if not (C_DeathRecap and C_DeathRecap.GetRecapEvents) then return end
	local ok, events = pcall(C_DeathRecap.GetRecapEvents)
	local blow = ok and type(events) == "table" and events[1]
	if type(blow) ~= "table" then return end
	local guid = F.ReadableText(blow.sourceGUID)
	if guid and guid:find("^Player%-") then
		if seen[guid] or NoteByGUID(guid) then return guid end
		return
	end
	local name = F.ReadableText(blow.sourceName)
	if not name then return end
	local first = name:match("^([^%s%-]+)")
	local found, at
	for each, info in pairs(seen) do
		local same = info.name == name or info.name == first
			or (info.realm and (info.name .. "-" .. info.realm) == name)
		if same and (not at or (info.at or 0) > at) then found, at = each, info.at or 0 end
	end
	return found
end

local function OnDead()
	if not (settings.qol.pvpEncounters and mine) then return end
	C_Timer.After(RECAP_WAIT, function()
		local guid = F.Call(Killer)
		if not guid then return end
		local entry = Entry(guid)
		if not entry then return end
		entry.deaths = (entry.deaths or 0) + 1
		if fight then
			fight[guid] = true
		else
			entry.fights = (entry.fights or 0) + 1
		end
		Changed()
	end)
end


--[[ The view: the History page's PvP view (Blizzard/CharacterPages.lua) ]]--

-- left to right: key, width (0: the rest), keep (1: the last dropped), the rest's least width
local COLUMNS = UI.Columns({{"who", 0, 1, 120}, {"kills", 56, 2}, {"deaths", 56, 3}, {"fights", 56, 5}, {"last", 76, 4}})
local NUMBERS = {kills = true, deaths = true, fights = true}

local function Ago(stamp)
	if type(stamp) ~= "number" then return "?" end
	local minutes = math.floor((time() - stamp) / 60)
	if minutes < 60 then return L.PVP_MIN_AGO:format(math.max(minutes, 1)) end
	if minutes < 1440 then return L.PVP_HOURS_AGO:format(math.floor(minutes / 60)) end
	return date("%d/%m", stamp)
end

local function When(stamp, zone)
	local text = type(stamp) == "number" and date("%d/%m/%Y %H:%M", stamp) or "?"
	return zone and (text .. "  ·  " .. zone) or text
end

local function NameOf(entry)
	local name = entry.name or "?"
	if entry.realm then name = name .. "-" .. entry.realm end
	local color = entry.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[entry.class]
	return color and color:WrapTextInColorCode(name) or name
end

local function Line(entry)
	local parts = {L.PVP_LEVEL:format(entry.level or "??")}
	if entry.race then parts[#parts + 1] = entry.race end
	if entry.classText then parts[#parts + 1] = entry.classText end
	local text = table.concat(parts, " ")
	if entry.guild then text = text .. "  ·  <" .. entry.guild .. ">" end
	return text
end

-- The rows: this character's enemies, or every character's added up by enemy.
local function Rows()
	local rows, byGUID = {}, {}
	local function Add(guid, entry)
		local row = byGUID[guid]
		if not row then
			row = {guid = guid, kills = 0, deaths = 0, group = 0, fights = 0}
			byGUID[guid] = row
			rows[#rows + 1] = row
		end
		for _, key in ipairs({"kills", "deaths", "group", "fights"}) do row[key] = row[key] + (entry[key] or 0) end
		if not row.first or (entry.first or 0) < row.first then row.first, row.firstZone = entry.first, entry.firstZone end
		if not row.last or (entry.last or 0) > row.last then
			row.last, row.zone = entry.last, entry.zone
			for _, key in ipairs({"name", "realm", "class", "classText", "race", "level", "guild"}) do row[key] = entry[key] end
		end
	end
	if everyone then
		for _, enemies in pairs(settings.pvp) do
			if type(enemies) == "table" then
				for guid, entry in pairs(enemies) do
					if type(entry) == "table" then Add(guid, entry) end
				end
			end
		end
	elseif mine then
		for guid, entry in pairs(mine) do
			if type(entry) == "table" then Add(guid, entry) end
		end
	end
	table.sort(rows, function(a, b) return (a.last or 0) > (b.last or 0) end)
	return rows
end

local function ShowTip(row)
	local entry = row.fuiData
	if not entry then return end
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	GameTooltip:AddLine(NameOf(entry))
	GameTooltip:AddLine(Line(entry), 1, 1, 1)
	if entry.realm then GameTooltip:AddLine(L.PVP_TIP_REALM:format(entry.realm), 1, 1, 1) end
	GameTooltip:AddLine(" ")
	local good, bad = {T.RGBA("success")}, {T.RGBA("danger")}
	GameTooltip:AddLine(L.PVP_TIP_KILLS:format(entry.kills), good[1], good[2], good[3])
	if entry.group > 0 then GameTooltip:AddLine(L.PVP_TIP_GROUP:format(entry.group), 1, 1, 1) end
	GameTooltip:AddLine(L.PVP_TIP_DEATHS:format(entry.deaths), bad[1], bad[2], bad[3])
	GameTooltip:AddLine(L.PVP_TIP_FIGHTS:format(entry.fights), 1, 1, 1)
	local r, g, b = T.RGBA("textMuted")
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine(L.PVP_TIP_FIRST:format(When(entry.first, entry.firstZone)), r, g, b)
	GameTooltip:AddLine(L.PVP_TIP_LAST:format(When(entry.last, entry.zone)), r, g, b)
	GameTooltip:Show()
end

local function BuildRow(row)
	local who = CreateFrame("Frame", nil, row)
	who:SetHeight(ROW)
	who.top = UI.Label(who, nil, "Body")
	who.bottom = UI.Label(who, nil, "Small")
	for _, label in ipairs({who.top, who.bottom}) do
		label:SetJustifyH("LEFT")
		label:SetWordWrap(false)
	end
	who.top:SetPoint("TOPLEFT", 0, -4)
	who.top:SetPoint("TOPRIGHT", 0, -4)
	who.bottom:SetPoint("TOPLEFT", who.top, "BOTTOMLEFT", 0, -2)
	who.bottom:SetPoint("TOPRIGHT", who.top, "BOTTOMRIGHT", 0, -2)
	who.bottom:SetTextColor(T.RGBA("textMuted"))
	row.who = who
	for _, key in ipairs({"kills", "deaths", "fights", "last"}) do
		local label = UI.Label(row, nil, NUMBERS[key] and "Number" or "Small")
		label:SetJustifyH("RIGHT")
		label:SetWordWrap(false)
		row[key] = label
	end
	row:HookScript("OnEnter", ShowTip)
	row:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

local function UpdateRow(row, entry)
	COLUMNS:Place(row)
	row.who.top:SetText(NameOf(entry))
	row.who.bottom:SetText(Line(entry))
	row.kills:SetText(entry.kills > 0 and T.Paint("success", entry.kills) or 0)
	row.deaths:SetText(entry.deaths > 0 and T.Paint("danger", entry.deaths) or 0)
	row.fights:SetText(entry.fights)
	row.last:SetText(Ago(entry.last))
end

local function Refresh(frame)
	local rows = Rows()
	frame.list:SetData(rows)
	local kills, deaths = 0, 0
	for _, row in ipairs(rows) do kills, deaths = kills + row.kills, deaths + row.deaths end
	frame.summary:SetText(L.PVP_SUMMARY:format(#rows, kills, deaths))
	frame.who:SetText(everyone and L.PVP_ALL or L.PVP_ME)
end

local function Resize(frame, width)
	if COLUMNS:Fit(frame.list:RowWidth(width)) then
		COLUMNS:Place(frame.head)
		frame.list:Refresh()
	end
end

local function Build(frame)
	frame.who = UI.Button(frame, {text = L.PVP_ME, width = 180, style = "ghost", onClick = function()
		everyone = not everyone
		if view then view:Refresh() end
	end})
	frame.who:SetPoint("TOPLEFT")
	-- (its right end on the button's middle line: the frame's top right, half the button down)
	frame.summary = UI.Label(frame, nil, "Small")
	frame.summary:SetPoint("LEFT", frame.who, "RIGHT", T.space.md, 0)
	frame.summary:SetPoint("RIGHT", frame, "TOPRIGHT", 0, -frame.who:GetHeight() / 2)
	frame.summary:SetJustifyH("LEFT")
	frame.summary:SetWordWrap(false)
	-- the columns' names over the rows (which sit 4 in and leave the scroll bar's room)
	local y = -(frame.who:GetHeight() + T.space.sm)
	local head = CreateFrame("Frame", nil, frame)
	head:SetHeight(HEAD)
	head:SetPoint("TOPLEFT", frame, "TOPLEFT", 4, y)
	head:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -(4 + T.size.scrollBar + 6), y)
	for key, text in pairs({who = L.PVP_WHO, kills = L.PVP_KILLS, deaths = L.PVP_DEATHS, fights = L.PVP_FIGHTS, last = L.PVP_LAST}) do
		local label = UI.Label(head, text, "Small")
		label:SetTextColor(T.RGBA("textMuted"))
		label:SetJustifyH(key == "who" and "LEFT" or "RIGHT")
		label:SetWordWrap(false)
		head[key] = label
	end
	frame.head = head
	frame.list = UI.List(frame, {rowHeight = ROW, empty = L.PVP_EMPTY, build = BuildRow, update = UpdateRow})
	frame.list:SetPoint("TOPLEFT", head, "BOTTOMLEFT", -4, 0)
	frame.list:SetPoint("BOTTOMRIGHT")
end

-- The minimap button's menu, the options, /foui pvp: the character window on this view.
function Encounters:Open()
	if view then view:Open() end
end


--[[ Module ]]--

function Encounters:OnInitialize()
	settings = ns.db
end

function Encounters:OnLogin()
	mine = F:CharData(settings.pvp)
	myGUID = F.ReadableText(UnitGUID("player"))
	myFaction = F.ReadableText(UnitFactionGroup("player"))
	ns:RegisterEvent("PLAYER_REGEN_DISABLED", StartFight)
	ns:RegisterEvent("PLAYER_REGEN_ENABLED", EndFight)
	ns:RegisterEvent("PARTY_KILL", OnPartyKill)
	ns:RegisterEvent("PLAYER_DEAD", OnDead)
	ns:RegisterEvent("PLAYER_TARGET_CHANGED", function() Look("target") end)
	ns:RegisterEvent("PLAYER_FOCUS_CHANGED", function() Look("focus") end)
	ns:RegisterEvent("UPDATE_MOUSEOVER_UNIT", function() Look("mouseover") end)
	ns:RegisterEvent("NAME_PLATE_UNIT_ADDED", function(_, unit) if unit then Look(unit) end end)
	view = Kit.CharacterPage({key = "history", viewOrder = 2, view = L.PVP_VIEW, icon = "char_pvp",
		title = L.SEC_PVP, hint = L.PVP_HINT, order = 30, build = Build, refresh = Refresh, resize = Resize})
	ns:RegisterCommand("pvp", function() view:Toggle() end, L.CMD_PVP)
	ns:RegisterCommand("jxj", function() view:Toggle() end, L.CMD_PVP)
end
