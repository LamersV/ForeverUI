--[[
	ForeverUI - Dialogue: our window for talking to NPCs, in place of the game's (core)

	The game's gossip and quest windows (GossipFrame through CustomGossipFrameManager, QuestFrame)
	stop listening to their events, as DialogueUI does; this window listens instead and asks the
	page files to fill it:

		Blizzard/Dialogue/Gossip.lua   the NPC's options and quest list (GOSSIP_SHOW, QUEST_GREETING)
		Blizzard/Dialogue/Quest.lua    accept, progress and complete (QUEST_DETAIL / PROGRESS / COMPLETE)
		Blizzard/Dialogue/Rewards.lua  the quest's rewards (cards, currencies, spells, reputation)
		Blizzard/Dialogue/Book.lua     books, letters and plaques (its own window, ITEM_TEXT_*)

	The window itself is in three files: Window.lua (the window, its page and a page's life),
	Header.lua (the stripe, the title bar and the header) and Footer.lua (the note, the buttons
	and the keys). This file has what they and the pages share (the colours, the rules, the
	keyboard), the events and the taking over of the game's windows.

	The game's own windows come back (events registered again) inside dungeons and raids when the
	option says so, and stay in charge when DialogueUI is enabled (it does the same replacement).
	What the buttons do is always the game's API (C_GossipInfo, AcceptQuest, CompleteQuest,
	GetQuestReward...): no game frame is shown, moved or written to.

	The look, top to bottom: a thin coloured stripe (the quest's kind), the title bar (our medallion
	in the corner: talk, or the quest's state, per page; MEDALLION), the header
	(the quest or the NPC), the page (the NPC's speech, sections, rows), the footer (a note at the
	left, the buttons at the right with their key on them).

	API for the page files (F.Dialogue, "D"):
		D.On(event, fn)                fn(...) for one of the events below while the window is on
		D.Open(kind, unit, keep)       a new page ("gossip", "greeting", "detail", "progress",
		                               "complete"): content, keys, stripe and note cleared, the window
		                               shown with unit's face and name in the title bar; keep: the same
		                               page built again (its data changed: Space is not held back, the
		                               scroll is kept and D.Finish puts it back without the fade)
		D.Pressing()                   the left button is held over the window: rebuild later
		D.color, D.RGB(name, alpha)    the dialogue's colour names (new, legendary, raid, dungeon, pvp,
		                               elite, ready, available, progress, trivial, easy, normal, hard,
		                               veryhard, speech) -> theme tokens; D.RGB reads a name, a token
		                               or an {r, g, b, a}
		D.SetStripe(name)              the 3 px stripe at the top in D.RGB(name), fading right; nil hides
		D.SetHeader(opts)              the page's header; nil hides it. Two forms:
		                               quest: {title, icon, iconColor, iconAtlas, tags} - the icon in a
		                                 square box tinted D.RGB(iconColor or "edge"), the title, the tags
		                                 (chips) under it; the title bar shows the NPC's face and name
		                               npc: {npc = true, title, subtitle, rep = {name, standing, value,
		                                 min, max, color}} - the NPC's round portrait, name, <title> and
		                                 a reputation bar (UI.ProgressBar; color: a T.color token); the
		                                 title bar shows only L.DLG_TALK
		D.NewChip(parent), D.PaintChip(chip, tag) -> width
		                               a tag chip: tag = {text, color, icon, atlas, tip}
		D.Paragraph(text, font, color, x)   a wrapped paragraph (font: "Reading" default, any T.font key)
		D.Quote(text)                  the NPC's speech: indented, a gold bar at its left
		D.Section(text)                a section title (small, upper case, gold) and a line to the right
		D.Heading(text)                = D.Section
		D.Bullet(text, color)          an objective line with a small gold diamond
		D.Gap(px), D.Place(frame, height, x), D.Y(), D.Width()
		D.Pool(key, create)            D.Get(key): a pooled frame (create(parent) once), shown, parented
		                               to the content, points cleared; all released by D.Open
		D.SetButtons(primary, secondary)   {text, onClick, enabled, lock = seconds, tip, reason}; nil
		                               hides. A disabled primary with a reason shows it as the note
		                               (over the page's own, which comes back after) and as its tooltip
		D.SetNote(text, color, icon, key)  the footer's note at the left: an optional key cap (key), an
		                               optional icon, the text in D.RGB(color or "textMuted"); nil clears
		D.SetChoices(list)             list[n] = fn: keys 1-9 run it
		D.SetCycle(fn), D.SetBack(fn)  Tab runs fn; Escape runs back instead of closing
		D.Finish()                     after the page is built: sizes the window, fades the content in
		D.Close()                      the player closes it (the game's interaction ends)
		D.kind, D.fromGossip           the page shown; true when this quest page came from a gossip
		D.window, D.content, D.db()
		D.FOREVER_FIRST_QUEST          quest IDs above it are Forever's own (the "new" tag)
		D.MoneyCare(cost)              true for a costly sum (500 gold, or over 5% of the player's money)
		D.Difficulty(level, questID, trivial)   the quest's difficulty key (trivial ... veryhard),
		                               one rule for the gossip list and the quest header
		D.Keyboard(window, onKey)      the keys on one of our windows (onKey(key) -> true when taken),
		                               out of combat only (below)
		D.Valid(event)                 an event this client knows

	Taint: our own frames only; the game frames get UnregisterEvent / RegisterEvent and nothing
	else. Keyboard: Space / 1-9 / Tab / Escape are taken only out of combat (propagation is a
	protected call in combat: the keys then pass through and Escape closes through UISpecialFrames).
--]]

local _, F = ...
local T = F.Theme
local L = F.L

F.AddStrings({
	OPT_SKIN_DIALOGUE = "Quest and NPC dialogue window",
	OPT_SKIN_DIALOGUE_TIP = "Our window in place of the game's quest and gossip windows: numbered options, the quest's tags (new, dungeon, raid, elite, group...), rewards with the best pick marked, and the keyboard (Space, 1-9, Tab, Escape). Stays off while DialogueUI is enabled.",
	OPT_DIALOGUE_INSTANCE = "Use the game's window in dungeons and raids",
	OPT_DIALOGUE_MOTION = "Short animation when a page opens",
	OPT_DIALOGUE_COINS = "Compact currency rewards",
	OPT_DIALOGUE_COINS_TIP = "Currency rewards as a small icon and the amount, without the name.",
	OPT_DIALOGUE_FOREVER = "Mark quests new to Forever",
	OPT_DIALOGUE_BOOK = "Our window for books, letters and plaques",
	DLG_DIALOGUEUI = "DialogueUI is enabled: ForeverUI's dialogue window stays off. Disable DialogueUI to use it.",
	DLG_KEY_SPACE = "Space",
	DLG_KEY_ESC = "Esc",
	DLG_KEY_TAB = "Tab",
	DLG_KEY_CHOICE = "1-9",
	DLG_KEY_CHOOSE = "choose",
	DLG_TALK = "Talk",
	DLG_SEC_QUESTS = "Quests",
	DLG_SEC_TALK = "Talk",
	DLG_STATE_READY = "Ready",
	DLG_STATE_AVAILABLE = "Available",
	DLG_STATE_PROGRESS = "In progress",
}, {
	OPT_SKIN_DIALOGUE = "Janela de conversa e missões",
	OPT_SKIN_DIALOGUE_TIP = "Nossa janela no lugar das janelas de missão e de conversa do jogo: opções numeradas, etiquetas da missão (nova, masmorra, raide, elite, grupo...), recompensas com a melhor escolha marcada e o teclado (Espaço, 1-9, Tab, Esc). Fica desligada enquanto o DialogueUI estiver ativo.",
	OPT_DIALOGUE_INSTANCE = "Usar a janela do jogo em masmorras e raides",
	OPT_DIALOGUE_MOTION = "Animação curta ao abrir uma página",
	OPT_DIALOGUE_COINS = "Moedas compactas nas recompensas",
	OPT_DIALOGUE_COINS_TIP = "Recompensas de moeda como um ícone pequeno e a quantidade, sem o nome.",
	OPT_DIALOGUE_FOREVER = "Marcar missões novas do Forever",
	OPT_DIALOGUE_BOOK = "Nossa janela para livros, cartas e placas",
	DLG_DIALOGUEUI = "O DialogueUI está ativo: a janela de conversa do ForeverUI fica desligada. Desative o DialogueUI para usá-la.",
	DLG_KEY_SPACE = "Espaço",
	DLG_KEY_ESC = "Esc",
	DLG_KEY_TAB = "Tab",
	DLG_KEY_CHOICE = "1-9",
	DLG_KEY_CHOOSE = "escolher",
	DLG_TALK = "Conversa",
	DLG_SEC_QUESTS = "Missões",
	DLG_SEC_TALK = "Conversa",
	DLG_STATE_READY = "Pronta",
	DLG_STATE_AVAILABLE = "Disponível",
	DLG_STATE_PROGRESS = "Em andamento",
})

local D = {handlers = {}, pools = {}, activeHooks = {}}
F.Dialogue = D
D.media = F.media .. "Media\\Dialogue\\"
D.ui = {} -- the window's parts the other files reach (set by Window.lua's Build): body, area

-- the layout the window's files share (Window.lua, Header.lua, Footer.lua)
D.GAP = 10 -- the gap D.Place leaves under a frame (the pages' rows sit closer by it)
D.BAR = 16 -- room for the scroll bar on the right of the text
D.FOOTER_H = 30 -- the footer's buttons

function D.db()
	return F.Skins:DB()
end


--[[ Colours ]]--

-- the dialogue's colour names -> theme tokens (Theme/Tokens.lua): a quest's kind and state, its
-- difficulty (T.difficulty: D.Difficulty's bands) and the NPC's words
D.color = {
	new = "accent", legendary = "legendary", raid = "raid", dungeon = "dungeon", pvp = "danger",
	elite = "gold", ready = "success", available = "gold", progress = "textMuted", speech = "speech",
}
for band, token in pairs(T.difficulty) do D.color[band] = token end

-- r, g, b, a of a dialogue colour or of a theme token (alpha replaced when given)
function D.RGB(name, alpha)
	local c = (type(name) == "table" and name) or T.color[D.color[name] or name] or T.color.text
	return c[1], c[2], c[3], alpha or c[4] or 1
end


--[[ Rules the pages share ]]--

-- quest IDs above this one are Forever's own (the "new to Forever" tag; DialogueUI's test)
D.FOREVER_FIRST_QUEST = 9665

-- A costly sum: 500 gold or more, or more than 5% of what the player has. The button that pays it
-- waits longer before it can be pressed (each page its own wait: a gossip option's cost, a quest's).
local CARE_COPPER, CARE_SHARE = 500 * 10000, 0.05
function D.MoneyCare(cost)
	cost = tonumber(cost) or 0
	return cost >= CARE_COPPER or cost > (tonumber(GetMoney()) or 0) * CARE_SHARE
end

-- the game's difficulty colours (QuestDifficultyColors) -> our bands (T.difficulty)
local DIFFICULTY = {
	impossible = "veryhard", verydifficult = "hard", difficult = "normal", standard = "easy",
	trivial = "trivial", header = "normal",
}

-- A quest's difficulty for the player, the same in the gossip list and in the quest's header:
-- trivial when the page or the game says so, else the game's band for its level
-- (GetQuestDifficultyColor), else those bands by hand. A key of D.color.
function D.Difficulty(level, questID, trivial)
	local log = C_QuestLog
	if trivial or (questID and questID > 0 and log and log.IsQuestTrivial and log.IsQuestTrivial(questID)) then
		return "trivial"
	end
	local color = GetQuestDifficultyColor and GetQuestDifficultyColor(level)
	if color and QuestDifficultyColors then
		for key, c in pairs(QuestDifficultyColors) do
			if c == color and DIFFICULTY[key] then return DIFFICULTY[key] end
		end
	end
	local diff = level - (UnitLevel("player") or level)
	if diff >= 5 then return "veryhard" end
	if diff >= 3 then return "hard" end
	if diff >= -2 then return "normal" end
	local green = GetQuestGreenRange and GetQuestGreenRange() or 8
	return -diff <= green and "easy" or "trivial"
end


--[[ Keyboard ]]--

-- The keys on one of our windows (this one, the book's): onKey(key) -> true when it takes the
-- key. Out of combat only: propagation is a protected call in combat, so the keys then pass
-- through (Escape closes through UISpecialFrames); a window built in combat gets its keys at
-- PLAYER_REGEN_ENABLED.
local keyboards = {}

local function KeysOn(on)
	for _, frame in ipairs(keyboards) do
		frame:SetPropagateKeyboardInput(true) -- (before the lockdown starts)
		frame:EnableKeyboard(on)
	end
end

function D.Keyboard(frame, onKey)
	if #keyboards == 0 then
		F:RegisterEvent("PLAYER_REGEN_DISABLED", function() KeysOn(false) end)
		F:RegisterEvent("PLAYER_REGEN_ENABLED", function() KeysOn(true) end)
	end
	keyboards[#keyboards + 1] = frame
	if not InCombatLockdown() then
		frame:EnableKeyboard(true)
		frame:SetPropagateKeyboardInput(true)
	end
	frame:SetScript("OnKeyDown", function(self, key)
		if InCombatLockdown() then return end
		self:SetPropagateKeyboardInput(not onKey(key))
	end)
end


--[[ Events ]]--

function D.On(event, fn)
	D.handlers[event] = fn
end

local QUEST_KINDS = {detail = true, progress = true, complete = true, greeting = true}

-- The interactions that go on in our window (talk, quests); any other the NPC opens from a gossip
-- option (trainer, vendor, flight master, bank...: GOSSIP_CLOSED says the interaction continues)
-- shows the game's window or ours for it, and the conversation hides at once, quietly (closing
-- the gossip then would end the new interaction).
local function KeepsTalking(kind)
	local types = Enum and Enum.PlayerInteractionType
	if not types then return true end
	return kind == types.None or kind == types.Gossip or kind == types.QuestGiver
end

local core = {
	GOSSIP_CLOSED = function(continuing)
		if D.kind == "gossip" and not continuing then D.HideSoon() end
	end,
	QUEST_FINISHED = function()
		if QUEST_KINDS[D.kind] then D.HideSoon() end
	end,
	PLAYER_INTERACTION_MANAGER_FRAME_SHOW = function(kind)
		if not (D.window and D.window:IsShown()) or KeepsTalking(kind) then return end
		if D.kind ~= "gossip" and D.kind ~= "greeting" then return end
		D.HideQuietly()
	end,
	-- (the keys in and out of combat: D.Keyboard)
}

local EVENTS = {
	"GOSSIP_SHOW", "GOSSIP_CLOSED", "GOSSIP_CONFIRM", "GOSSIP_CONFIRM_CANCEL", "GOSSIP_ENTER_CODE",
	"QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE", "QUEST_FINISHED",
	"QUEST_ITEM_UPDATE", "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "PLAYER_MONEY",
	"PLAYER_INTERACTION_MANAGER_FRAME_SHOW",
}

local listener = CreateFrame("Frame")
listener:SetScript("OnEvent", function(_, event, ...)
	local own = core[event]
	if own then F.Call(own, ...) end
	local fn = D.handlers[event]
	if fn then F.Call(fn, ...) end
end)


--[[ Taking over the game's windows ]]--

-- QuestFrame_OnLoad's events (Blizzard_UIPanels_Game/Mainline/QuestFrame.lua)
local QUEST_FRAME_EVENTS = {
	"QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE", "QUEST_FINISHED",
	"QUEST_ITEM_UPDATE", "QUEST_LOG_UPDATE", "UNIT_PORTRAIT_UPDATE", "PORTRAITS_UPDATED",
	"LEARNED_SPELL_IN_SKILL_LINE",
}

-- an event this client knows (the book's listener uses it too)
local function Valid(event)
	return not (C_EventUtils and C_EventUtils.IsEventValid) or C_EventUtils.IsEventValid(event)
end
D.Valid = Valid

local active = false
function D.SetActive(on)
	on = on and true or false
	if on == active then return end
	active = on
	local gossip = CustomGossipFrameManager
	if on then
		-- (GOSSIP_CLOSED stays with it: it closes a themed frame it opened for us, else does nothing)
		if gossip then gossip:UnregisterEvent("GOSSIP_SHOW") end
		if QuestFrame then QuestFrame:UnregisterAllEvents() end
		for _, event in ipairs(EVENTS) do
			if Valid(event) then listener:RegisterEvent(event) end
		end
	else
		listener:UnregisterAllEvents()
		if gossip then gossip:RegisterEvent("GOSSIP_SHOW") end
		if QuestFrame then
			for _, event in ipairs(QUEST_FRAME_EVENTS) do
				if Valid(event) then QuestFrame:RegisterEvent(event) end
			end
		end
		D.HideQuietly()
	end
	for _, fn in ipairs(D.activeHooks) do F.Call(fn, on) end
end

function D.IsActive() return active end

-- fn(on) whenever the window takes over (on) or gives back (off) the game's windows (Book.lua)
function D.OnActive(fn)
	D.activeHooks[#D.activeHooks + 1] = fn
end

local function Update()
	local db = D.db()
	D.SetActive(not (db.dialogueInstance and IsInInstance()))
end
D.Update = Update

function D.Apply()
	if C_AddOns.IsAddOnLoaded("DialogueUI") then
		D.blocked = true
		F:Print(L.DLG_DIALOGUEUI)
		return
	end
	Update()
	F:RegisterEvent("PLAYER_ENTERING_WORLD", Update)
	F:RegisterEvent("ZONE_CHANGED_NEW_AREA", Update)
end

F.Skins:Register("dialogue", {Apply = D.Apply, Refresh = Update}, {
	defaults = {
		dialogueInstance = true, -- the game's own windows inside dungeons and raids (live)
		dialogueMotion = true, -- a short fade when a page opens (live)
		dialogueCompactCoins = true, -- currency rewards as icon + amount, no name (live)
		dialogueForeverIcon = true, -- the "new to Forever" tag on quests (live)
		dialogueBook = true, -- our window for books, letters and plaques (Blizzard/Dialogue/Book.lua)
	},
	options = function(P, row, Skins)
		local L = F.L
		P:Check{"dialogueInstance", L.OPT_DIALOGUE_INSTANCE, parent = row,
			apply = function() Skins:Refresh("dialogue") end}
		P:Check{"dialogueMotion", L.OPT_DIALOGUE_MOTION, parent = row}
		P:Check{"dialogueCompactCoins", L.OPT_DIALOGUE_COINS, tip = L.OPT_DIALOGUE_COINS_TIP, parent = row}
		P:Check{"dialogueForeverIcon", L.OPT_DIALOGUE_FOREVER, parent = row}
		P:Check{"dialogueBook", L.OPT_DIALOGUE_BOOK, parent = row, reload = true}
	end})
