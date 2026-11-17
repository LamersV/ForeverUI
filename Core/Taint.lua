--[[
	ForeverUI - /foui taint: which of the game's tables our hooks left insecure (taint)

	A "blocked action" in combat usually starts long before it: a field of one of the game's
	tables written by an addon (taint) is read later by the game's secure code. The game's taint
	log does not work on this client, so this watches instead (the model: FlareUI's
	TaintWatch.lua). While it runs, every string field of the tables below is checked with
	issecurevariable twice a second and after each fight starts or ends, and the first time a
	field turns insecure it is noted with the addon the game blames and what was going on.
	Blocked actions themselves already go to the error window (Hub/Errors/Grabber.lua).

	It only reads, and runs only until stopped (or the session ends).
	  /foui taint          start or stop watching
	  /foui taint report   what was noted (kept across sessions, the last 100)
	  /foui taint clear    forget it

	The tables are the ones our code hooks or moves (looked up each time: some load on demand):
	the Edit Mode manager, the panel manager's list, the windows we dress and move, the world
	map, the quest log, the tracker and the minimap.
--]]

local _, F = ...

F.AddStrings({
	CMD_TAINT = "watch the game's tables for taint (report, clear)",
	TAINT_STARTED = "watching %d of the game's tables for taint. Play normally (fights, windows, the map), then type /foui taint again.",
	TAINT_STOPPED = "stopped: %d new field(s) noted. /foui taint report lists them.",
	TAINT_FOUND = "%s is tainted (by %s)%s",
	TAINT_AFTER = ", after %s",
	TAINT_NONE = "nothing noted.",
	TAINT_CLEARED = "notes cleared.",
	TAINT_MISSING = "this client has no issecurevariable: taint cannot be watched here.",
}, {
	CMD_TAINT = "vigiar as tabelas do jogo contra taint (report, clear)",
	TAINT_STARTED = "vigiando %d tabelas do jogo contra taint. Jogue normalmente (lutas, janelas, o mapa) e digite /foui taint de novo.",
	TAINT_STOPPED = "parado: %d campo(s) novo(s) anotado(s). /foui taint report lista.",
	TAINT_FOUND = "%s está contaminado (por %s)%s",
	TAINT_AFTER = ", depois de %s",
	TAINT_NONE = "nada anotado.",
	TAINT_CLEARED = "anotações apagadas.",
	TAINT_MISSING = "este cliente não tem issecurevariable: não dá para vigiar o taint aqui.",
})

local L = F.L
local MAX_NOTES, INTERVAL = 100, 0.5

-- name -> the table, looked up at each scan
local WATCHED = {
	{"EditModeManagerFrame", function() return _G.EditModeManagerFrame end},
	{"UIPanelWindows", function() return _G.UIPanelWindows end},
	{"PlayerSpellsFrame", function() return _G.PlayerSpellsFrame end},
	{"CharacterFrame", function() return _G.CharacterFrame end},
	{"WorldMapFrame", function() return _G.WorldMapFrame end},
	{"QuestMapFrame", function() return _G.QuestMapFrame end},
	{"ObjectiveTrackerFrame", function() return _G.ObjectiveTrackerFrame end},
	{"Minimap", function() return _G.Minimap end},
}

local running, ticker, events
local seen = {} -- "Table.field" -> true once noted this run
local found = 0

local function Notes()
	local saved = F.saved
	if not saved then return {} end
	if type(saved.taintNotes) ~= "table" then saved.taintNotes = {} end
	return saved.taintNotes
end

local function Note(text)
	local notes = Notes()
	notes[#notes + 1] = date("%m-%d %H:%M:%S") .. (InCombatLockdown() and " [combat] " or " ") .. text
	while #notes > MAX_NOTES do table.remove(notes, 1) end
	F:Print(text)
end

local function Scan(trigger)
	for _, watched in ipairs(WATCHED) do
		local name, get = watched[1], watched[2]
		local t = get()
		if type(t) == "table" then
			for key in pairs(t) do
				if type(key) == "string" then
					local id = name .. "." .. key
					if not seen[id] then
						local secure, blamed = issecurevariable(t, key)
						if not secure then
							seen[id] = true
							found = found + 1
							local who = tostring(blamed or "?")
							if who == F.addon then who = "|cffff7070" .. who .. "|r" end
							Note(L.TAINT_FOUND:format(id, who, trigger and L.TAINT_AFTER:format(trigger) or ""))
						end
					end
				end
			end
		end
	end
end

local function Start()
	running = true
	wipe(seen)
	found = 0
	events = events or CreateFrame("Frame")
	for _, event in ipairs({"PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "ADDON_ACTION_BLOCKED",
		"ADDON_ACTION_FORBIDDEN"}) do
		pcall(events.RegisterEvent, events, event)
	end
	events:SetScript("OnEvent", function(_, event) F.Call(Scan, event) end)
	ticker = C_Timer.NewTicker(INTERVAL, function() F.Call(Scan, nil) end)
	F:Print(L.TAINT_STARTED:format(#WATCHED))
	Scan("start")
end

local function Stop()
	running = false
	if ticker then ticker:Cancel() ticker = nil end
	if events then events:UnregisterAllEvents() end
	F:Print(L.TAINT_STOPPED:format(found))
end

F:RegisterCommand("taint", function(rest)
	local arg = (rest or ""):lower()
	if arg == "report" then
		local notes = Notes()
		if #notes == 0 then F:Print(L.TAINT_NONE) return end
		for _, line in ipairs(notes) do print("  " .. line) end
	elseif arg == "clear" then
		wipe(Notes())
		F:Print(L.TAINT_CLEARED)
	elseif type(issecurevariable) ~= "function" then
		F:Print(L.TAINT_MISSING)
	elseif running then
		Stop()
	else
		Start()
	end
end, function() return L.CMD_TAINT end)
