--[[
	Death log: what killed you, in order, ending on the killing blow.

	At a death the game keeps a recap (C_DeathRecap: each hit or heal of the last seconds, its
	source, amount and the health left; nil asks for the newest) and offers it only from the
	death dialog's "Recap" button (Blizzard_DeathRecap). Here the recap is copied at the death
	(PLAYER_DEAD), a line in the chat says what dealt the killing blow with a link, and the link
	opens our window with the whole recap, oldest first. The last few deaths of the session
	are kept, so a death from before the release can still be read after it. The game's own
	recap window (the dialog's button, a death link) opens ours in its place.

	Every value passes F.Readable: a secret one is left out (the game gives recaps plain).
--]]

local _, F = ...
local ns = F.Hub
local L = F.L -- (F.AddStrings writes there; the Hub's own table is ns.L)
local T = F.Theme
local Skin = T.Skin
local UI = F.UI

local DeathLog = ns:NewModule("DeathLog")

F.AddStrings({
	OPT_DEATH_LOG = "Death log in the chat",
	OPT_DEATH_LOG_TIP = "When you die, a chat line says what dealt the killing blow; its link opens what hit you in the last seconds, in order.",
	OPT_DEATH_RECAP = "Death log in place of the game's recap",
	OPT_DEATH_RECAP_TIP = "The Recap button of the death dialog opens the death log instead of the game's window.",
	DEATH_LOG = "Death log",
	DEATH_LOG_LINK = "Death log",
	DEATH_LINE = "You died: %s.",
	DEATH_BY = "%s from %s",
	DEATH_NONE = "The game kept nothing of this death.",
	DEATH_TITLE = "Death log · %s",
	DEATH_HP = "%d%% health",
	DEATH_OVERKILL = "%s over",
	DEATH_MELEE = "Melee",
	DEATH_FALLING = "Falling",
	DEATH_DROWNING = "Drowning",
	DEATH_FIRE = "Fire",
	DEATH_LAVA = "Lava",
	DEATH_SLIME = "Slime",
	DEATH_FATIGUE = "Fatigue",
	DEATH_ENVIRONMENT = "The environment",
	CMD_DEATH = "the death log of your last death",
	DEATH_NO_DEATH = "No death this session.",
}, {
	OPT_DEATH_LOG = "Registro da morte no chat",
	OPT_DEATH_LOG_TIP = "Quando você morre, uma linha no chat diz o que deu o golpe final; o link dela abre o que bateu em você nos últimos segundos, em ordem.",
	OPT_DEATH_RECAP = "Registro da morte no lugar do recapitular do jogo",
	OPT_DEATH_RECAP_TIP = "O botão Recapitular da janela de morte abre o registro da morte em vez da janela do jogo.",
	DEATH_LOG = "Registro da morte",
	DEATH_LOG_LINK = "Registro da morte",
	DEATH_LINE = "Você morreu: %s.",
	DEATH_BY = "%s de %s",
	DEATH_NONE = "O jogo não guardou nada desta morte.",
	DEATH_TITLE = "Registro da morte · %s",
	DEATH_HP = "%d%% de vida",
	DEATH_OVERKILL = "%s a mais",
	DEATH_MELEE = "Corpo a corpo",
	DEATH_FALLING = "Queda",
	DEATH_DROWNING = "Afogamento",
	DEATH_FIRE = "Fogo",
	DEATH_LAVA = "Lava",
	DEATH_SLIME = "Gosma",
	DEATH_FATIGUE = "Fadiga",
	DEATH_ENVIRONMENT = "O ambiente",
	CMD_DEATH = "o registro da sua última morte",
	DEATH_NO_DEATH = "Nenhuma morte nesta sessão.",
})

local KEEP = 5 -- deaths kept in the session
local ROW = 30
local ICON = 22
local WIDTH, HEIGHT = 460, 380
local SWING_ICON = 132223 -- Ability_MeleeDamage
local ENVIRONMENT_ICONS = {
	DROWNING = 136148, FALLING = 132091, FIRE = 135805, LAVA = 135805, SLIME = 134437, FATIGUE = 136140,
}

local Readable = F.Readable
local settings
local deaths = {} -- newest last: {id, at, maxHealth, events = {oldest first}}
local serial = 0 -- the id of the last death (links name it: the list moves)
local window, list

local function Num(value)
	value = math.floor(value + 0.5)
	return BreakUpLargeNumbers and BreakUpLargeNumbers(value) or tostring(value)
end

-- One recap event as plain values: name, icon, source, amount, overkill, school, hp, time.
local function Plain(event)
	local kind = Readable(event.event)
	local entry = {
		amount = Readable(event.amount), overkill = Readable(event.overkill), school = Readable(event.school),
		hp = Readable(event.currentHP), at = Readable(event.timestamp), source = Readable(event.sourceName),
		spellID = Readable(event.spellId), name = Readable(event.spellName),
	}
	if kind == "SWING_DAMAGE" then
		entry.name, entry.icon = L.DEATH_MELEE, SWING_ICON
	elseif kind == "ENVIRONMENTAL_DAMAGE" then
		local env = Readable(event.environmentalType)
		env = type(env) == "string" and env:upper() or ""
		entry.name = L["DEATH_" .. env] or L.DEATH_ENVIRONMENT
		entry.icon = ENVIRONMENT_ICONS[env] or ENVIRONMENT_ICONS.FATIGUE
		entry.source = nil
	end
	if not entry.icon and type(entry.spellID) == "number" and C_Spell and C_Spell.GetSpellTexture then
		entry.icon = C_Spell.GetSpellTexture(entry.spellID)
	end
	if type(entry.name) ~= "string" then entry.name = "?" end
	return entry
end

-- A recap read from the game (recapID nil: the newest), not kept.
local function Read(recapID)
	if not (C_DeathRecap and C_DeathRecap.GetRecapEvents) then return end
	local ok, events = pcall(C_DeathRecap.GetRecapEvents, recapID)
	if not ok or type(events) ~= "table" then events = {} end
	local okMax, maxHealth = pcall(C_DeathRecap.GetRecapMaxHealth, recapID)
	local death = {maxHealth = okMax and Readable(maxHealth) or nil, events = {}}
	-- (the game lists them newest first: read in reverse, so the log ends on the killing blow)
	for i = #events, 1, -1 do
		if type(events[i]) == "table" then death.events[#death.events + 1] = Plain(events[i]) end
	end
	local last = death.events[#death.events]
	if last and last.at then
		for _, entry in ipairs(death.events) do
			entry.before = entry.at and (entry.at - last.at) or nil
		end
	end
	return death
end

-- The newest recap, kept with the session's deaths.
local function Copy()
	local death = Read()
	if not death then return end
	serial = serial + 1
	death.id, death.at = serial, time()
	deaths[#deaths + 1] = death
	if #deaths > KEEP then table.remove(deaths, 1) end
	return death
end


--[[ The window ]]--

local function BuildRow(row)
	row.time = UI.Label(row, nil, "Number")
	row.time:SetPoint("LEFT", T.space.sm, 0)
	row.time:SetWidth(44)
	row.time:SetJustifyH("RIGHT")
	row.icon = row:CreateTexture(nil, "ARTWORK")
	row.icon:SetSize(ICON, ICON)
	row.icon:SetPoint("LEFT", row.time, "RIGHT", T.space.sm, 0)
	row.icon:SetTexCoord(Skin.CROP, 1 - Skin.CROP, Skin.CROP, 1 - Skin.CROP)
	Skin.IconBox(row, row.icon)
	row.amount = UI.Label(row, nil, "Number")
	row.amount:SetPoint("TOPRIGHT", -T.space.sm, -3)
	row.amount:SetJustifyH("RIGHT")
	row.hp = UI.Label(row, nil, "Small")
	row.hp:SetPoint("BOTTOMRIGHT", -T.space.sm, 3)
	row.hp:SetJustifyH("RIGHT")
	row.name = UI.Label(row, nil, "Body")
	row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", T.space.sm, 1)
	row.name:SetPoint("RIGHT", row.amount, "LEFT", -T.space.sm, 0)
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
	row.source = UI.Label(row, nil, "Small")
	row.source:SetPoint("BOTTOMLEFT", row.icon, "BOTTOMRIGHT", T.space.sm, -1)
	row.source:SetPoint("RIGHT", row.hp, "LEFT", -T.space.sm, 0)
	row.source:SetJustifyH("LEFT")
	row.source:SetWordWrap(false)
	row.source:SetTextColor(T.RGBA("textMuted"))
end

local function UpdateRow(row, entry)
	row.time:SetText(entry.before and ("%.1f s"):format(entry.before) or "")
	row.time:SetTextColor(T.RGBA("textMuted"))
	row.icon:SetTexture(entry.icon or 134400)
	row.name:SetText(entry.name)
	local color = type(entry.school) == "number" and T.school[entry.school]
	if color then row.name:SetTextColor(color[1], color[2], color[3]) else row.name:SetTextColor(T.RGBA("text")) end
	row.source:SetText(entry.source or "")
	local amount = type(entry.amount) == "number" and entry.amount > 0 and ("-" .. Num(entry.amount)) or ""
	if entry.final and type(entry.overkill) == "number" and entry.overkill > 0 then
		amount = amount .. "  " .. L.DEATH_OVERKILL:format(Num(entry.overkill))
	end
	row.amount:SetText(amount)
	row.amount:SetTextColor(T.RGBA(entry.final and "danger" or "text"))
	row.hp:SetText(entry.percent and L.DEATH_HP:format(entry.percent) or "")
	row.hp:SetTextColor(T.RGBA("textMuted"))
end

local function Build()
	if window then return end
	window = UI.Window({name = "ForeverUIDeathLog", title = L.DEATH_LOG, width = WIDTH, height = HEIGHT,
		store = ns.db.automation.positions})
	list = UI.List(window.content, {rowHeight = ROW, empty = L.DEATH_NONE, build = BuildRow, update = UpdateRow})
	list:SetAllPoints()
end

-- Opens a death: one of ours (by id; nil: the newest), or else the one given.
local function Show(id, death)
	if not death then
		death = deaths[#deaths]
		if id then
			death = nil
			for _, each in ipairs(deaths) do
				if each.id == id then death = each end
			end
		end
	end
	if not death then
		F:Print(L.DEATH_NO_DEATH)
		return
	end
	Build()
	window:SetTitle(death.at and L.DEATH_TITLE:format(date("%H:%M", death.at)) or L.DEATH_LOG)
	local rows = {}
	for i, entry in ipairs(death.events) do
		entry.final = i == #death.events
		if type(entry.hp) == "number" and type(death.maxHealth) == "number" and death.maxHealth > 0 then
			entry.percent = math.max(0, math.floor(entry.hp / death.maxHealth * 100 + 0.5))
		end
		rows[i] = entry
	end
	list:SetData(rows)
	window:Show()
end
DeathLog.Show = Show


--[[ The game's recap window ]]--

-- The game's recap (the death dialog's button, a death link: OpenDeathRecapUI) opens our window:
-- the game's is hidden as it shows. A recapID set (a link to an older death) is read from the
-- game; none is the newest death, ours if the session kept it.
local function OpenInstead(frame)
	if not settings.deathRecap then return end
	local recapID = frame.GetRecapID and frame:GetRecapID()
	frame:Hide()
	if recapID == nil and deaths[1] then
		Show()
	else
		local death = Read(recapID)
		if death then Show(nil, death) end
	end
end

local function TakeOverRecap()
	if not F.IsFrame(DeathRecapFrame) then return end
	DeathRecapFrame:HookScript("OnShow", function(frame) F.Call(OpenInstead, frame) end)
end


--[[ The chat line ]]--

local function Announce(death)
	local last = death.events[#death.events]
	local what = L.DEATH_NONE
	if last then
		what = last.source and L.DEATH_BY:format(last.name, last.source) or last.name
		if type(last.amount) == "number" and last.amount > 0 then what = what .. " (" .. Num(last.amount) .. ")" end
	end
	local link = ("|Haddon:ForeverHub:death:%d|h%s[%s]|r|h"):format(death.id, T.Hex("accent"), L.DEATH_LOG_LINK)
	F:Print(L.DEATH_LINE:format(what) .. " " .. link)
end

local function OnDead()
	-- (a moment: the recap is written as the death is handled)
	C_Timer.After(0.3, function()
		local death = Copy()
		if death and settings.deathLog then Announce(death) end
	end)
end

function DeathLog:OnInitialize()
	settings = ns.db.automation
end

function DeathLog:OnLogin()
	ns:RegisterEvent("PLAYER_DEAD", OnDead)
	EventRegistry:RegisterCallback("SetItemRef", function(_, link)
		if type(link) ~= "string" then return end
		local id = link:match("^addon:ForeverHub:death:(%d+)$")
		if id then Show(tonumber(id)) end
	end)
	ns:RegisterCommand("death", function() Show() end, L.CMD_DEATH)
	F.SkinKit.WhenLoaded("Blizzard_DeathRecap", TakeOverRecap)
end
