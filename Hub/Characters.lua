--[[
	Characters: every character of the account in one window, and the profession cooldowns of
	all of them.

	Each character keeps a line about itself while it plays (ns.db.alts[character key]):
	  name, realm, class, level, faction, money, xp / xpMax, rested (the rested XP) and resting
	  (in an inn or a city), zone and sub-zone, at (when it was written: the logout's is the last),
	  played (the total time played, when /played was asked), durability (the lowest item, %),
	  ilvl (the equipped average), profs ({name, icon, skill, max} from GetProfessions) and cds.
	Written on the events that change each part, a moment later (one pass for a burst), and at
	logout. The rested XP of a character logged out goes on growing as the game's does (5% of the
	level every 8 hours resting, a quarter of that elsewhere, up to 150%): the window shows that
	estimate.

	Cooldowns (cds = {[key] = {name, icon, ready = epoch, told}}): any cooldown of TEN hours or
	more this character starts is a profession's (transmutes, Mooncloth, the salt shaker; the
	class spells' are an hour at most). A spell's: read after each spell cast out of combat
	(C_Spell.GetSpellCooldown: secret in a fight); an item's: the bags' item cooldowns read after
	the cast. At login every one of this character is read again. When one becomes ready, on any
	character, a line in the chat once (the option qol.cooldownAlerts), at login for those that
	got ready meanwhile, else checked every minute while some are waiting.

	A page of the character window, with its side tab (Blizzard/CharacterPages.lua; also
	/foui chars, the minimap button's menu, Options > Character): a row per character, this one
	first, then by level: name and level (with the XP), rested, gold, where (and how long ago),
	professions, item level and durability, cooldowns, the columns that fit the window's width;
	the row's tooltip has all of it and the rest (played, every profession and cooldown, the
	equipment saved by the bags). Characters from before this version show what the other parts
	kept (the directory, the bags' money).
	Forgetting a character (Options > Profiles) takes its line too (it is keyed by the GUID).
--]]

local _, F = ...
local ns = F.Hub
local L = F.L -- (F.AddStrings writes there; the Hub's own table is ns.L)
local T = F.Theme
local UI = F.UI
local Kit = F.SkinKit

local Chars = ns:NewModule("Characters")

F.AddStrings({
	CHARS_TITLE = "Characters",
	CHARS_OPEN = "Open the Characters tab",
	CHARS_HINT = "Every character of the account. Hover a row for the rest.",
	CHARS_FORGET_TIP = "To forget a character: Options > Profiles.",
	CHARS_RESTED_TIP = "Rested: %d%% (%s)",
	CHARS_GOLD_TIP = "Gold: %s",
	CHARS_WHERE_TIP = "Where: %s  ·  %s",
	CHARS_DURABILITY_SHORT = "Dur. %d%%",
	CMD_CHARS = "every character of the account: level, rested, gold, where, professions, cooldowns",
	MENU_CHARS = "Characters",
	CHARS_NAME = "Character",
	CHARS_RESTED = "Rested",
	CHARS_GOLD = "Gold",
	CHARS_WHERE = "Where",
	CHARS_PROFS = "Professions",
	CHARS_GEAR = "Gear",
	CHARS_CDS = "Cooldowns",
	CHARS_LEVEL = "Level %d  ·  %d%%",
	CHARS_LEVEL_ONLY = "Level %d",
	CHARS_RESTING = "resting",
	CHARS_NOT_RESTING = "out",
	CHARS_NOW = "now",
	CHARS_AGO = "%s ago",
	CHARS_ILVL = "iLvl %d",
	CHARS_DURABILITY = "Durability %d%%",
	CHARS_READY = "ready",
	CHARS_MORE = "+%d more",
	CHARS_TOTAL = "Total: %s in %d characters",
	CHARS_LIST_EMPTY = "No character known yet.",
	CHARS_PLAYED = "Played: %s",
	CHARS_REALM = "Realm: %s",
	CHARS_EQUIPMENT = "Equipment",
	CHARS_NO_DATA = "Not seen since this page came: log in with it once.",
	CD_READY = "%s is ready (%s).",
	CD_READY_MANY = "Cooldowns ready: %s.",
	OPT_CD_ALERTS = "Tell when a profession cooldown is ready",
	OPT_CD_ALERTS_TIP = "A chat line when a cooldown of ten hours or more (transmutes, Mooncloth, the salt shaker) is ready, on any of your characters.",
	SEC_CHARS = "Characters",
}, {
	CHARS_TITLE = "Personagens",
	CHARS_OPEN = "Abrir a aba Personagens",
	CHARS_HINT = "Todos os personagens da conta. Passe o mouse numa linha para ver o resto.",
	CHARS_FORGET_TIP = "Para esquecer um personagem: Opções > Perfis.",
	CHARS_RESTED_TIP = "Descanso: %d%% (%s)",
	CHARS_GOLD_TIP = "Ouro: %s",
	CHARS_WHERE_TIP = "Onde: %s  ·  %s",
	CHARS_DURABILITY_SHORT = "Dur. %d%%",
	CMD_CHARS = "todos os personagens da conta: nível, descanso, ouro, onde, profissões, recargas",
	MENU_CHARS = "Personagens",
	CHARS_NAME = "Personagem",
	CHARS_RESTED = "Descanso",
	CHARS_GOLD = "Ouro",
	CHARS_WHERE = "Onde",
	CHARS_PROFS = "Profissões",
	CHARS_GEAR = "Equipamento",
	CHARS_CDS = "Recargas",
	CHARS_LEVEL = "Nível %d  ·  %d%%",
	CHARS_LEVEL_ONLY = "Nível %d",
	CHARS_RESTING = "descansando",
	CHARS_NOT_RESTING = "fora",
	CHARS_NOW = "agora",
	CHARS_AGO = "há %s",
	CHARS_ILVL = "iLvl %d",
	CHARS_DURABILITY = "Durabilidade %d%%",
	CHARS_READY = "pronta",
	CHARS_MORE = "+%d",
	CHARS_TOTAL = "Total: %s em %d personagens",
	CHARS_LIST_EMPTY = "Nenhum personagem conhecido ainda.",
	CHARS_PLAYED = "Tempo jogado: %s",
	CHARS_REALM = "Reino: %s",
	CHARS_EQUIPMENT = "Equipamento",
	CHARS_NO_DATA = "Não entrou desde que esta página existe: entre com ele uma vez.",
	CD_READY = "%s está pronta (%s).",
	CD_READY_MANY = "Recargas prontas: %s.",
	OPT_CD_ALERTS = "Avisar quando uma recarga de profissão fica pronta",
	OPT_CD_ALERTS_TIP = "Uma linha no chat quando uma recarga de dez horas ou mais (transmutar, Tecido Lunar, o saleiro) fica pronta, em qualquer personagem seu.",
	SEC_CHARS = "Personagens",
})

local LONG = 10 * 3600 -- a cooldown this long is a profession's
local KEEP_READY = 14 * 86400 -- a cooldown ready this long ago (never used again) is dropped
local CHECK_EVERY = 60 -- seconds between checks while a cooldown waits
local REST_STEP, REST_EVERY, REST_CAP = 0.05, 8 * 3600, 1.5 -- the game's rested gain and its cap
local OUT_RATE = 0.25 -- ...away from an inn or a city
local ROW = 40
local SLOTS = {1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18}

local settings, mine -- ns.db, this character's line


--[[ Small texts ]]--

-- "3d 4h", "5h 12min", "9min"
local function Span(seconds)
	seconds = math.max(0, math.floor(seconds or 0))
	local days, hours, minutes = math.floor(seconds / 86400), math.floor(seconds % 86400 / 3600), math.floor(seconds % 3600 / 60)
	if days > 0 then return ("%dd %dh"):format(days, hours) end
	if hours > 0 then return ("%dh %dmin"):format(hours, minutes) end
	return ("%dmin"):format(math.max(minutes, 1))
end

local function Money(copper)
	return GetMoneyString(math.max(0, math.floor(copper or 0)), true)
end

local function ClassColored(name, class)
	local color = class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
	return color and color:WrapTextInColorCode(name) or name
end


--[[ This character's line ]]--

local function Readable(value)
	return F.ReadableNumber(value)
end

local function RecordBasics()
	if not mine then return end
	mine.name = F.me.name or mine.name
	mine.realm = F.me.realm or GetRealmName()
	mine.class = F.me.class or mine.class
	mine.level = F.me.level or Readable(UnitLevel("player")) or mine.level
	mine.faction = F.ReadableText(UnitFactionGroup("player")) or mine.faction
	mine.money = Readable(GetMoney()) or mine.money
	mine.xp, mine.xpMax = Readable(UnitXP("player")), Readable(UnitXPMax("player"))
	mine.rested = Readable(GetXPExhaustion()) or 0
	mine.resting = F.Readable(IsResting(), false) and true or nil
	mine.zone = F.ReadableText(GetRealZoneText()) or mine.zone
	mine.sub = F.ReadableText(GetSubZoneText())
	mine.at = time()
end

local function RecordGear()
	if not mine then return end
	local lowest
	for slot = 1, 18 do
		local current, maximum = GetInventoryItemDurability(slot)
		current, maximum = Readable(current), Readable(maximum)
		if current and maximum and maximum > 0 then
			local share = current / maximum * 100
			if not lowest or share < lowest then lowest = share end
		end
	end
	mine.durability = lowest and math.floor(lowest + 0.5) or nil
	if GetAverageItemLevel then
		local _, equipped = GetAverageItemLevel()
		equipped = Readable(equipped)
		mine.ilvl = equipped and equipped > 0 and math.floor(equipped + 0.5) or mine.ilvl
	end
end

local function RecordProfs()
	if not (mine and GetProfessions and GetProfessionInfo) then return end
	local list = {}
	-- (the main two first, then the others; a slot the character does not have is nil)
	local slots = {GetProfessions()}
	for i = 1, select("#", GetProfessions()) do
		local slot = slots[i]
		if slot then
			local ok, name, icon, skill, max = pcall(GetProfessionInfo, slot)
			name = ok and F.ReadableText(name)
			if name then list[#list + 1] = {name = name, icon = F.Readable(icon), skill = Readable(skill), max = Readable(max)} end
		end
	end
	mine.profs = list
end

local function Changed()
	Chars:Refresh()
end

local function RecordAll()
	RecordBasics()
	RecordGear()
	RecordProfs()
	Changed()
end

local function Later(key, func)
	ns:Defer("chars-" .. key, function()
		func()
		Changed()
	end)
end


--[[ Cooldowns ]]--

-- When a spell's long cooldown ends (an epoch), or nil (none, a short one, unknown).
local function SpellReady(id)
	local start, duration
	local info = C_Spell and C_Spell.GetSpellCooldown and C_Spell.GetSpellCooldown(id)
	if type(info) == "table" then start, duration = Readable(info.startTime), Readable(info.duration) end
	if start and duration and start > 0 and duration >= LONG then
		return time() + (start + duration - GetTime())
	end
end

local function SpellName(id)
	if C_Spell and C_Spell.GetSpellName then return F.ReadableText(C_Spell.GetSpellName(id)) end
	return F.ReadableText(GetSpellInfo and GetSpellInfo(id))
end

local function SpellIcon(id)
	if C_Spell and C_Spell.GetSpellTexture then return F.Readable(C_Spell.GetSpellTexture(id)) end
	return F.Readable(GetSpellTexture and GetSpellTexture(id))
end

local function SetCooldown(key, name, icon, ready)
	if not (mine and ready) then return end
	mine.cds = mine.cds or {}
	local entry = mine.cds[key] or {}
	mine.cds[key] = entry
	if not entry.ready or math.abs(entry.ready - ready) > 60 then entry.told = nil end
	entry.name, entry.icon, entry.ready = name or entry.name or "?", icon or entry.icon, math.floor(ready)
end

-- The bags' item cooldowns of ten hours or more.
local function ScanItems()
	local GetCooldown, GetInfo = C_Container.GetContainerItemCooldown, C_Container.GetContainerItemInfo
	local found = {}
	for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 do
		for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
			local start, duration = GetCooldown(bag, slot)
			start, duration = Readable(start), Readable(duration)
			if start and duration and start > 0 and duration >= LONG then
				local info = GetInfo(bag, slot)
				local id = info and Readable(info.itemID)
				if id and not found[id] then
					found[id] = true
					local link = F.ReadableText(info.hyperlink)
					local name = link and link:match("%[(.-)%]")
					SetCooldown("i" .. id, name, F.Readable(info.iconFileID), time() + (start + duration - GetTime()))
				end
			end
		end
	end
end

local function OnCast(_, unit, _, spellID)
	if unit ~= "player" or F:InCombat() then return end
	spellID = Readable(spellID)
	if not spellID then return end
	C_Timer.After(0.5, function()
		if F:InCombat() then return end
		local ready = SpellReady(spellID)
		if ready then SetCooldown("s" .. spellID, SpellName(spellID), SpellIcon(spellID), ready) end
		ScanItems()
		Chars:CheckReady()
		Changed()
	end)
end

-- At login: this character's cooldowns read again (a spell no longer cooling down is ready now).
local function RefreshMine()
	if not (mine and mine.cds) or F:InCombat() then return end
	for key, entry in pairs(mine.cds) do
		local id = tonumber(key:match("^s(%d+)$"))
		if id then
			local ready = SpellReady(id)
			if ready then
				SetCooldown(key, SpellName(id), SpellIcon(id), ready)
			elseif entry.ready > time() then
				entry.ready = time()
			end
		end
	end
	ScanItems()
end

-- The cooldowns that are ready and were not told yet, on every character: told in one line.
function Chars:CheckReady()
	local now, ready, waiting = time(), {}, false
	for _, char in pairs(settings.alts) do
		for key, entry in pairs(type(char) == "table" and char.cds or {}) do
			if type(entry) ~= "table" or not entry.ready or now - entry.ready > KEEP_READY then
				char.cds[key] = nil -- (removing a key while going through the table is allowed)
			else
				if entry.ready <= now then
					if not entry.told then
						entry.told = true
						ready[#ready + 1] = {entry.name or "?", ClassColored(char.name or "?", char.class)}
					end
				else
					waiting = true
				end
			end
		end
	end
	if #ready == 1 and settings.qol.cooldownAlerts then
		ns:Print(L.CD_READY:format(ready[1][1], ready[1][2]))
	elseif #ready > 1 and settings.qol.cooldownAlerts then
		for i, each in ipairs(ready) do ready[i] = ("%s (%s)"):format(each[1], each[2]) end
		ns:Print(L.CD_READY_MANY:format(table.concat(ready, ", ")))
	end
	-- (the Hub's Defer is the next frame: a timer of the core's for the minute)
	if waiting then
		F:After("hub-chars-cooldowns", function() Chars:CheckReady() end, CHECK_EVERY)
	end
end


--[[ Reading every character ]]--

-- The rested XP now: the saved one grown while logged out.
local function RestedNow(char)
	local rested, maximum = char.rested or 0, char.xpMax
	if not maximum or maximum <= 0 then return nil end
	if char == mine or not char.at then return rested / maximum end
	local gain = (time() - char.at) / REST_EVERY * REST_STEP * maximum * (char.resting and 1 or OUT_RATE)
	return math.min(rested + gain, maximum * REST_CAP) / maximum
end

-- Every character known: its line, or what the other parts kept.
local function Rows()
	local rows, seen = {}, {}
	local snapshots = settings.realms or {}
	for key, char in pairs(settings.alts) do
		if type(char) == "table" then
			seen[key] = true
			local snap = snapshots[char.realm or ""] and snapshots[char.realm][key]
			rows[#rows + 1] = {key = key, char = char, snap = type(snap) == "table" and snap or nil}
		end
	end
	for key, entry in pairs(F.saved.characters or {}) do
		if not seen[key] and type(entry) == "table" then
			local snap = snapshots[entry.realm or ""] and snapshots[entry.realm][key]
			rows[#rows + 1] = {key = key, old = true, snap = type(snap) == "table" and snap or nil,
				char = {name = entry.name, realm = entry.realm, class = entry.class, level = entry.level, at = entry.seen,
					money = type(snap) == "table" and snap.money or nil}}
		end
	end
	local me = ns.playerKey
	table.sort(rows, function(a, b)
		if (a.key == me) ~= (b.key == me) then return a.key == me end
		local la, lb = a.char.level or 0, b.char.level or 0
		if la ~= lb then return la > lb end
		return (a.char.name or "") < (b.char.name or "")
	end)
	return rows
end

local function ProfLine(prof)
	local icon = prof.icon and ("|T%s:14:14:0:0:64:64:5:59:5:59|t "):format(prof.icon) or ""
	if prof.skill and prof.max and prof.max > 0 then
		return ("%s%s %d/%d"):format(icon, prof.name, prof.skill, prof.max)
	end
	return icon .. prof.name
end

-- The cooldowns sorted by when they are ready, and a line for each.
local function Cooldowns(char)
	local list = {}
	for _, entry in pairs(char.cds or {}) do
		if type(entry) == "table" and entry.ready then list[#list + 1] = entry end
	end
	table.sort(list, function(a, b) return a.ready < b.ready end)
	return list
end

local function CooldownLine(entry)
	local icon = entry.icon and ("|T%s:14:14:0:0:64:64:5:59:5:59|t "):format(entry.icon) or ""
	local left = entry.ready - time()
	local when = left <= 0 and T.Paint("success", L.CHARS_READY) or T.Paint("textMuted", Span(left))
	return ("%s%s  %s"):format(icon, entry.name or "?", when)
end


--[[ The page ]]--

-- A page of the character window (Blizzard/CharacterPages.lua, our side tab under the window's
-- own). The columns that fit the window's width (UI.Columns: 631, or 398 with its right pane
-- collapsed), the least needed dropped first: name, gold, cooldowns, professions, rested,
-- where, gear. The row's tooltip has everything.

local ICON = "char_alts" -- Media/Tabs (temp/prompts/icons/72-character-pages.md)
local HEAD = 18 -- the columns' names
-- left to right: key, width (0: the rest), keep (1: the last dropped), the rest's least width
local COLUMNS = UI.Columns({{"name", 132, 1}, {"rested", 80, 5}, {"gold", 100, 2}, {"where", 128, 6},
	{"profs", 84, 4}, {"gear", 72, 7}, {"cds", 0, 3, 104}})
local NAMES = {"name", "rested", "gold", "where", "profs", "gear", "cds"}

local page -- Kit.CharacterPage

-- to the silver from a gold up (the column stays narrow; the tooltip has it all)
local function ShortMoney(copper)
	copper = math.max(0, math.floor(copper or 0))
	if copper >= 10000 then copper = copper - copper % 100 end
	return GetMoneyString(copper, true)
end

-- a profession in a cell: its icon and skill
local function ProfShort(prof)
	local icon = prof.icon and ("|T%s:14:14:0:0:64:64:5:59:5:59|t "):format(prof.icon) or (prof.name .. " ")
	if prof.skill and prof.max and prof.max > 0 then return ("%s%d/%d"):format(icon, prof.skill, prof.max) end
	return icon
end

local function Where(data)
	local char = data.char
	local ago = data.key == ns.playerKey and L.CHARS_NOW or (char.at and L.CHARS_AGO:format(Span(time() - char.at)))
	local sub = char.sub and char.sub ~= "" and char.sub ~= char.zone and char.sub
	return char.zone, sub and (sub .. "  ·  " .. (ago or "")) or ago
end

local function Cell(row)
	local cell = CreateFrame("Frame", nil, row)
	cell:SetHeight(ROW)
	cell.top = UI.Label(cell, nil, "Body")
	cell.bottom = UI.Label(cell, nil, "Small")
	for _, label in ipairs({cell.top, cell.bottom}) do
		label:SetJustifyH("LEFT")
		label:SetWordWrap(false)
	end
	cell.top:SetPoint("TOPLEFT", 0, -5)
	cell.top:SetPoint("TOPRIGHT", 0, -5)
	cell.bottom:SetPoint("TOPLEFT", cell.top, "BOTTOMLEFT", 0, -2)
	cell.bottom:SetPoint("TOPRIGHT", cell.top, "BOTTOMRIGHT", 0, -2)
	cell.bottom:SetTextColor(T.RGBA("textMuted"))
	return cell
end

local function Heading(text)
	local r, g, b = T.RGBA("title")
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine(text, r, g, b)
end

local function ShowTip(row)
	local data = row.fuiData
	if not data then return end
	local char = data.char
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	GameTooltip:AddLine(ClassColored(char.name or "?", char.class))
	local level = char.level or 0
	if char.xp and char.xpMax and char.xpMax > 0 then
		GameTooltip:AddLine(L.CHARS_LEVEL:format(level, math.floor(char.xp / char.xpMax * 100)), 1, 1, 1)
	else
		GameTooltip:AddLine(L.CHARS_LEVEL_ONLY:format(level), 1, 1, 1)
	end
	local rested = RestedNow(char)
	if rested then
		GameTooltip:AddLine(L.CHARS_RESTED_TIP:format(math.floor(rested * 100 + 0.5),
			char.resting and L.CHARS_RESTING or L.CHARS_NOT_RESTING), 1, 1, 1)
	end
	if char.money then GameTooltip:AddLine(L.CHARS_GOLD_TIP:format(Money(char.money)), 1, 1, 1) end
	local zone, ago = Where(data)
	if zone then GameTooltip:AddLine(L.CHARS_WHERE_TIP:format(zone, ago or ""), 1, 1, 1) end
	if char.ilvl or char.durability then
		local parts = {}
		if char.ilvl then parts[#parts + 1] = L.CHARS_ILVL:format(char.ilvl) end
		if char.durability then parts[#parts + 1] = L.CHARS_DURABILITY:format(char.durability) end
		GameTooltip:AddLine(table.concat(parts, "  ·  "), 1, 1, 1)
	end
	if char.realm then GameTooltip:AddLine(L.CHARS_REALM:format(char.realm), 1, 1, 1) end
	if char.played then GameTooltip:AddLine(L.CHARS_PLAYED:format(Span(char.played)), 1, 1, 1) end
	if data.old then GameTooltip:AddLine(L.CHARS_NO_DATA, 0.6, 0.6, 0.6, true) end
	if char.profs and #char.profs > 0 then
		Heading(L.CHARS_PROFS)
		for _, prof in ipairs(char.profs) do GameTooltip:AddLine(ProfLine(prof), 1, 1, 1) end
	end
	local cds = Cooldowns(char)
	if #cds > 0 then
		Heading(L.CHARS_CDS)
		for _, entry in ipairs(cds) do GameTooltip:AddLine(CooldownLine(entry), 1, 1, 1) end
	end
	local equip = data.snap and data.snap.equip
	if type(equip) == "table" and next(equip) then
		Heading(L.CHARS_EQUIPMENT)
		for _, slot in ipairs(SLOTS) do
			local link = equip[slot]
			if type(link) == "string" then GameTooltip:AddLine(link, 1, 1, 1) end
		end
	end
	GameTooltip:AddLine(" ")
	GameTooltip:AddLine(L.CHARS_FORGET_TIP, 0.6, 0.6, 0.6, true)
	GameTooltip:Show()
end

local function BuildRow(row)
	for _, key in ipairs(NAMES) do row[key] = Cell(row) end
	row:HookScript("OnEnter", ShowTip)
	row:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

local function UpdateRow(row, data)
	COLUMNS:Place(row)
	local char = data.char
	local level = char.level or 0
	row.name.top:SetText(ClassColored(char.name or "?", char.class))
	if char.xp and char.xpMax and char.xpMax > 0 then
		row.name.bottom:SetText(L.CHARS_LEVEL:format(level, math.floor(char.xp / char.xpMax * 100)))
	else
		row.name.bottom:SetText(L.CHARS_LEVEL_ONLY:format(level))
	end

	local rested = RestedNow(char)
	row.rested.top:SetText(rested and T.Paint("accent", ("%d%%"):format(math.floor(rested * 100 + 0.5))) or "-")
	row.rested.bottom:SetText(rested and (char.resting and L.CHARS_RESTING or L.CHARS_NOT_RESTING) or "")

	row.gold.top:SetText(char.money and ShortMoney(char.money) or "-")
	row.gold.bottom:SetText("")

	local zone, ago = Where(data)
	row.where.top:SetText(zone or "-")
	row.where.bottom:SetText(ago or "")

	local profs = char.profs or {}
	row.profs.top:SetText(profs[1] and ProfShort(profs[1]) or "-")
	row.profs.bottom:SetText(profs[2] and ProfShort(profs[2]) .. (#profs > 2 and ("  " .. L.CHARS_MORE:format(#profs - 2)) or "") or "")

	row.gear.top:SetText(char.ilvl and L.CHARS_ILVL:format(char.ilvl) or "-")
	local durability = char.durability
	row.gear.bottom:SetText(durability and T.Paint(durability < 20 and "danger" or durability < 50 and "warning" or "textMuted",
		L.CHARS_DURABILITY_SHORT:format(durability)) or "")

	local cds = Cooldowns(char)
	row.cds.top:SetText(cds[1] and CooldownLine(cds[1]) or "-")
	row.cds.bottom:SetText(cds[2] and (CooldownLine(cds[2]) .. (#cds > 2 and ("  " .. L.CHARS_MORE:format(#cds - 2)) or "")) or "")
end

local function Refresh(frame)
	if mine then RecordBasics() end
	local rows = Rows()
	frame.list:SetData(rows)
	local total = 0
	for _, data in ipairs(rows) do total = total + (data.char.money or 0) end
	frame.total:SetText(L.CHARS_TOTAL:format(Money(total), #rows))
end

local function Resize(frame, width)
	if COLUMNS:Fit(frame.list:RowWidth(width)) then
		COLUMNS:Place(frame.head)
		frame.list:Refresh()
	end
end

local function Build(frame, content)
	-- the columns' names over the rows (which sit 4 in and leave the scroll bar's room)
	local head = CreateFrame("Frame", nil, content)
	head:SetHeight(HEAD)
	head:SetPoint("TOPLEFT", 4, 0)
	head:SetPoint("TOPRIGHT", -(4 + T.size.scrollBar + 6), 0)
	for _, key in ipairs(NAMES) do
		local label = UI.Label(head, L["CHARS_" .. key:upper()] or "", "Small")
		label:SetTextColor(T.RGBA("textMuted"))
		label:SetJustifyH("LEFT")
		label:SetWordWrap(false)
		head[key] = label
	end
	frame.head = head
	frame.list = UI.List(content, {rowHeight = ROW, empty = L.CHARS_LIST_EMPTY, build = BuildRow, update = UpdateRow})
	frame.list:SetPoint("TOPLEFT", 0, -HEAD)
	frame.list:SetPoint("BOTTOMRIGHT", 0, T.size.control)
	frame.total = UI.Label(content, nil, "Body")
	frame.total:SetPoint("BOTTOMLEFT", 0, T.space.xs)
	frame.total:SetPoint("BOTTOMRIGHT", 0, T.space.xs)
	frame.total:SetJustifyH("LEFT")
end

function Chars:Refresh()
	if page then page:Refresh() end
end

-- /foui chars, the minimap button's menu, Options > Character: the character window on this page.
function Chars:Open()
	if page then page:Open() end
end

function Chars:Toggle()
	if page then page:Toggle() end
end


--[[ Module ]]--

function Chars:OnInitialize()
	settings = ns.db
end

function Chars:OnLogin()
	mine = F:CharData(settings.alts)
	-- (rested and played come from the client a moment after login)
	C_Timer.After(2, function()
		RecordAll()
		RefreshMine()
		Chars:CheckReady()
	end)
	ns:RegisterEvent("PLAYER_MONEY", function() if mine then mine.money = Readable(GetMoney()) or mine.money end end)
	for _, event in ipairs({"PLAYER_XP_UPDATE", "UPDATE_EXHAUSTION", "PLAYER_UPDATE_RESTING", "PLAYER_LEVEL_UP",
		"ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS"}) do
		ns:RegisterEvent(event, function() Later("basics", RecordBasics) end)
	end
	for _, event in ipairs({"UPDATE_INVENTORY_DURABILITY", "PLAYER_EQUIPMENT_CHANGED"}) do
		ns:RegisterEvent(event, function() Later("gear", RecordGear) end)
	end
	ns:RegisterEvent("SKILL_LINES_CHANGED", function() Later("profs", RecordProfs) end)
	ns:RegisterEvent("TIME_PLAYED_MSG", function(_, total)
		if mine then mine.played = Readable(total) or mine.played end
	end)
	ns:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", OnCast, "player")
	ns:RegisterEvent("PLAYER_LOGOUT", function()
		if mine then
			RecordBasics()
			RecordGear()
		end
	end)
	page = Kit.CharacterPage({key = "characters", order = 20, icon = ICON, title = L.CHARS_TITLE, hint = L.CHARS_HINT,
		build = Build, refresh = Refresh, resize = Resize})
	ns:RegisterCommand("chars", function() Chars:Toggle() end, L.CMD_CHARS)
	ns:RegisterCommand("personagens", function() Chars:Toggle() end, L.CMD_CHARS)
end
