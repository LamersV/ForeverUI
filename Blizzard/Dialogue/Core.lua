--[[
	ForeverUI - Dialogue: our window for talking to NPCs, in place of the game's (core)

	The game's gossip and quest windows (GossipFrame through CustomGossipFrameManager, QuestFrame)
	stop listening to their events, as DialogueUI does; this window listens instead and asks the
	page files to fill it:

		Blizzard/Dialogue/Gossip.lua   the NPC's options and quest list (GOSSIP_SHOW, QUEST_GREETING)
		Blizzard/Dialogue/Quest.lua    accept, progress and complete (QUEST_DETAIL / PROGRESS / COMPLETE)
		Blizzard/Dialogue/Book.lua     books, letters and plaques (its own window, ITEM_TEXT_*)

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
		D.color, D.RGB(name, alpha)    the dialogue's colours (new, legendary, raid, dungeon, pvp,
		                               elite, ready, available, progress, trivial, easy, normal, hard,
		                               veryhard, speech); D.RGB reads them first, then T.color tokens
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
		D.Paragraph(text, font, color, x)   a wrapped paragraph (font: "Dialogue" default, any T.font key)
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
local Skin = T.Skin
local UI = F.UI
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

local WIDTH = 560
local PAD = T.space.lg -- (the window's own padding: given to UI.Window)
local BAR = 16 -- room for the scroll bar on the right of the text
local ICON_BOX = 52 -- the quest header's icon box
local PORTRAIT = 64 -- the NPC header's portrait (its ring reaches 4 px further)
local REP_W, REP_H = 120, 8 -- the NPC header's reputation bar (as high as the turn-in cards' bars)
local FOOTER_H = 30 -- the footer's buttons
local MIN_BODY, MAX_BODY = 140, 520
local GAP = 10
local INDENT = 16 -- the speech and the objectives, right of their bar / diamond
-- a new page takes Space only after KEY_GUARD seconds: a key already down (a jump) does not
-- accept or complete the quest it opens on. The mouse is never held back.
local KEY_GUARD = 0.3
D.GAP = GAP -- (the gap D.Place leaves under a frame: the pages' rows sit closer by it)
local PORTRAIT_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local LOCK_ICON = "Interface\\LFGFrame\\UI-LFG-ICON-LOCK"
local QUEST_ICON = F.media .. "Map\\Media\\Pins\\quest_available"
-- the medallion's painted icon per page (UI.Window's opts.medallion): talk, or the quest's state
local MEDALLION = {
	gossip = "Media/Dialogue/gossip_talk", greeting = "Media/Dialogue/gossip_talk",
	detail = "Map/Media/Pins/quest_available", progress = "Map/Media/Pins/quest_turnin_incomplete",
	complete = "Map/Media/Pins/quest_turnin",
}

-- reading fonts: a little larger than the window's body text; the section titles; the key caps
do
	local base = (GameFontNormal and GameFontNormal:GetFont()) or STANDARD_TEXT_FONT
	local numbers = "Fonts\\ARIALN.TTF"
	local specs = {
		Dialogue = {base, 14, "text", 4},
		DialogueTitle = {base, 18, "title", 3},
		DialogueSection = {base, 12, "rim", 0},
		DialogueKey = {numbers, 11, "textMuted", 0},
	}
	for key, spec in pairs(specs) do
		local font = CreateFont("ForeverUIFont" .. key)
		font:SetFont(spec[1], spec[2], "")
		font:SetTextColor(T.RGBA(spec[3], 1))
		font:SetShadowColor(0, 0, 0, 0.9)
		font:SetShadowOffset(1, -1)
		font:SetJustifyH("LEFT")
		font:SetSpacing(spec[4])
		T.font[key] = font
	end
end

-- the rows of the pages: a card that lights up under the mouse (muted: an option already chosen)
Skin.styles.dialogueCard = {
	normal = {"surface", "edge"}, hover = {"hover", "edgeHover"}, pressed = {"pressed", "edgeHover"},
}
Skin.styles.dialogueCardMuted = {
	normal = {"control", "line"}, hover = {"hover", "edgeHover"}, pressed = {"pressed", "edgeHover"},
}

function D.db()
	return F.Skins:DB()
end


--[[ Colours ]]--

D.color = {
	new = T.color.accent,
	legendary = {1, 0.5, 0, 1},
	raid = {0.663, 0.482, 1, 1},
	dungeon = {0.298, 0.553, 1, 1},
	pvp = T.color.danger,
	elite = T.color.gold,
	ready = T.color.success,
	available = T.color.gold,
	progress = T.color.textMuted,
	-- the quest's difficulty (its level against the player's)
	trivial = {0.60, 0.61, 0.64, 1},
	easy = {0.30, 0.78, 0.39, 1},
	normal = {1, 0.882, 0.302, 1},
	hard = {1, 0.502, 0.251, 1},
	veryhard = {1, 0.42, 0.42, 1},
	speech = {0.902, 0.871, 0.804, 1}, -- the NPC's words: warm parchment
}

-- r, g, b, a of a dialogue colour or of a theme token (alpha replaced when given)
function D.RGB(name, alpha)
	local c = (type(name) == "table" and name) or D.color[name] or T.color[name] or T.color.text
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

-- the game's difficulty colours (QuestDifficultyColors) -> ours (D.color)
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

-- "Missões" -> "MISSÕES": string.upper leaves the accented letters (UTF-8, two bytes) alone
local function Upper(text)
	return (text:upper():gsub("\195([\160-\190])", function(low)
		local b = low:byte()
		if b == 183 then return nil end -- (the division sign has no capital)
		return "\195" .. string.char(b - 32)
	end))
end


--[[ Window ]]--

local window, header, body, area, content, footer, stripe
local primaryButton, secondaryButton, noteCap, noteIcon, noteText
local y = 0
local texts = {}   -- pooled font strings: {free = {}, used = {}}
local regions = {} -- pooled textures and lines of the page: [kind] = {free = {}, used = {}}
local keys = {}    -- choices, cycle, back, primary, secondary
local pageNote     -- {text, color, icon, key} set by the page (wins over a button's reason)
local serial = 0
local openedAt = 0 -- when the page shown was opened (not rebuilt): Space waits KEY_GUARD after it
local quietHide -- a hide asked by the game (its interaction is already over)

local function Portrait(texture, unit)
	if unit and UnitExists(unit) then
		SetPortraitTexture(texture, unit)
	else
		texture:SetTexture("Interface\\QuestFrame\\UI-QuestLog-BookIcon")
	end
end

-- a small dark box with a key's name ("Space", "Esc", "Tab")
local CAP_LOOK = {
	normal = {"control", 1, "text", 0.18, "textMuted"},
	primary = {"primaryPressed", 1, "gold", 0.35, "gold"},
	disabled = {"control", 0.6, "text", 0.08, "textDisabled"},
}

local function KeyCap(parent)
	local cap = CreateFrame("Frame", nil, parent)
	cap:SetHeight(18)
	Skin.Box(cap, "card")
	cap.text = cap:CreateFontString(nil, "OVERLAY")
	cap.text:SetFontObject(T.font.DialogueKey)
	cap.text:SetPoint("CENTER", 0, 0)
	return cap
end

local function PaintCap(cap, text, look)
	if text then
		cap.text:SetText(text)
		cap:SetWidth(math.max(18, math.ceil(cap.text:GetUnboundedStringWidth()) + 10))
	end
	local spec = CAP_LOOK[look] or CAP_LOOK.normal
	cap.fuiFill:SetVertexColor(T.RGBA(spec[1], spec[2]))
	cap.fuiRim:SetVertexColor(T.RGBA(spec[3], spec[4]))
	cap.text:SetTextColor(T.RGBA(spec[5]))
end

-- a footer button with its key cap at the left of the label
local function KeyButtonOnState(self, state)
	local disabled = state == "disabled"
	self.fuiLabel:SetTextColor(T.RGBA(disabled and "textDisabled" or (self.fuiLabelColor or "text")))
	self.fuiLabel:ClearAllPoints()
	self.fuiLabel:SetPoint("LEFT", self.cap, "RIGHT", 6, state == "pressed" and -1 or 0) -- (pressed: sinks)
	PaintCap(self.cap, nil, disabled and "disabled" or (self.fuiPrimary and "primary" or "normal"))
end

local function KeyButtonSetText(self, text)
	self.fuiLabel:SetText(text or "")
	local label = math.ceil(self.fuiLabel:GetUnboundedStringWidth())
	self:SetWidth(math.max(96, 12 + self.cap:GetWidth() + 6 + label + 16))
end

local function KeyButton(parent, style, key, onClick)
	local button = UI.Button(parent, {style = style, onClick = onClick, height = FOOTER_H})
	button.cap = KeyCap(button)
	button.cap:SetPoint("LEFT", 12, 0)
	PaintCap(button.cap, key, style == "primary" and "primary" or "normal")
	button.fuiOnState = KeyButtonOnState
	button.SetText = KeyButtonSetText
	button.SetLabel = KeyButtonSetText
	UI.Refresh(button)
	return button
end

local function NewChip(parent)
	local chip = CreateFrame("Frame", nil, parent)
	chip:SetHeight(18)
	Skin.Box(chip, "card")
	chip.icon = chip:CreateTexture(nil, "ARTWORK")
	chip.icon:SetSize(14, 14)
	chip.icon:SetPoint("LEFT", 4, 0)
	chip.text = T.Text(chip, "Small")
	chip.text:SetPoint("LEFT", chip.icon, "RIGHT", 3, 0)
	chip:EnableMouse(true)
	chip:SetScript("OnEnter", function(self)
		if self.tip then UI.ShowTooltip(self, self.text:GetText(), self.tip) end
	end)
	chip:SetScript("OnLeave", UI.HideTooltip)
	return chip
end
D.NewChip = NewChip

-- paints a chip for tag {text, color, icon, atlas, tip}; returns its width (set on it)
function D.PaintChip(chip, tag)
	local icon = tag.icon
	if icon then
		if tag.atlas then chip.icon:SetAtlas(icon) else chip.icon:SetTexture(icon) end
	end
	chip.icon:SetShown(icon ~= nil)
	chip.text:ClearAllPoints()
	if icon then
		chip.text:SetPoint("LEFT", chip.icon, "RIGHT", 3, 0)
	else
		chip.text:SetPoint("LEFT", chip, "LEFT", 8, 0)
	end
	chip.text:SetText(tag.text or "")
	chip.text:SetTextColor(D.RGB(tag.color or "text"))
	local r, g, b = D.RGB(tag.color or "edge")
	if tag.color then
		chip.fuiFill:SetVertexColor(r, g, b, 0.12)
		chip.fuiRim:SetVertexColor(r, g, b, 0.45)
	else
		chip.fuiFill:SetVertexColor(r, g, b, 0.05)
		chip.fuiRim:SetVertexColor(r, g, b, 0.16)
	end
	chip.tip = tag.tip
	local w = math.ceil(chip.text:GetUnboundedStringWidth()) + (icon and 27 or 16)
	chip:SetWidth(w)
	return w
end

local function BuildHeader(parent)
	local frame = CreateFrame("Frame", nil, parent)
	frame:SetPoint("TOPLEFT")
	frame:SetPoint("TOPRIGHT")
	frame:SetHeight(ICON_BOX)

	-- quest: the icon in a square box
	local box = CreateFrame("Frame", nil, frame)
	box:SetSize(ICON_BOX, ICON_BOX)
	box:SetPoint("TOPLEFT")
	Skin.Box(box, "card")
	box.icon = box:CreateTexture(nil, "ARTWORK")
	box.icon:SetPoint("CENTER")
	frame.box = box

	-- npc: the round portrait in a gold ring
	local portrait = frame:CreateTexture(nil, "ARTWORK")
	portrait:SetSize(PORTRAIT, PORTRAIT)
	portrait:SetPoint("TOPLEFT", 4, -4)
	local mask = frame:CreateMaskTexture()
	mask:SetTexture(PORTRAIT_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	mask:SetAllPoints(portrait)
	portrait:AddMaskTexture(mask)
	local ring = frame:CreateTexture(nil, "OVERLAY")
	ring:SetTexture(T.Texture("ring"))
	ring:SetPoint("TOPLEFT", portrait, "TOPLEFT", -4, 4)
	ring:SetPoint("BOTTOMRIGHT", portrait, "BOTTOMRIGHT", 4, -4)
	ring:SetVertexColor(T.RGBA("rim", 1))
	frame.portrait, frame.ring = portrait, ring

	local title = T.Text(frame, "DialogueTitle")
	title:SetWordWrap(true)
	title:SetMaxLines(2)
	frame.title = title
	frame.subtitle = T.Text(frame, "Small")

	-- npc: the reputation with the NPC's faction (the widgets' progress bar: every bar's look)
	local rep = CreateFrame("Frame", nil, frame)
	rep:SetHeight(14)
	rep.name = T.Text(rep, "Small")
	rep.name:SetPoint("LEFT")
	local bar = UI.ProgressBar(rep, {width = REP_W, height = REP_H, color = "success"})
	bar:SetPoint("LEFT", rep.name, "RIGHT", 8, 0)
	rep.bar = bar
	rep.standing = T.Text(rep, "Number")
	rep.standing:SetPoint("LEFT", bar, "RIGHT", 8, 0)
	rep.value = T.Text(rep, "Number")
	rep.value:SetPoint("LEFT", rep.standing, "RIGHT", 8, 0)
	rep.value:SetTextColor(T.RGBA("textMuted"))
	frame.rep = rep

	frame.chips = {}
	local line = Skin.Line(frame, "line")
	line:SetPoint("BOTTOMLEFT", 0, -GAP / 2)
	line:SetPoint("BOTTOMRIGHT", 0, -GAP / 2)
	frame:Hide()
	return frame
end

-- the title bar: the NPC's face and name (a quest page) or only "Talk" (the NPC is in the header)
local function TitleMode(npc)
	local title = window.fuiTitle
	title:ClearAllPoints()
	if npc then
		window.face:Hide()
		title:SetPoint("LEFT", window.fuiTitleX, 0)
		title:SetTextColor(T.RGBA("textMuted"))
		title:SetText(L.DLG_TALK)
	else
		window.face:Show()
		title:SetPoint("LEFT", window.face, "RIGHT", T.space.sm, 0)
		title:SetTextColor(T.RGBA("title"))
		title:SetText(D.npcName or "")
	end
	title:SetPoint("RIGHT", -40, 0)
end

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

local function Build()
	local db = D.db()
	window = UI.Window({name = "ForeverUIDialogue", title = "", width = WIDTH, height = 360,
		store = db, key = "dialoguePosition", strata = "HIGH", medallion = MEDALLION.gossip, padding = PAD,
		onClose = function() D.OnHidden() end})
	D.window = window

	-- the quest's kind: a thin stripe along the top, inside the rim (from the medallion's edge)
	stripe = window:CreateTexture(nil, "BORDER", nil, 0)
	stripe:SetColorTexture(1, 1, 1, 1)
	stripe:SetPoint("TOPLEFT", UI.MedallionSize(), -1)
	stripe:SetPoint("TOPRIGHT", -2, -1)
	stripe:SetHeight(3)
	stripe:Hide()

	-- the NPC's portrait before its name in the title bar
	local face = window.titleBar:CreateTexture(nil, "ARTWORK")
	face:SetSize(20, 20)
	face:SetPoint("LEFT", window.fuiTitleX, 0)
	local mask = window.titleBar:CreateMaskTexture()
	mask:SetTexture(PORTRAIT_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	mask:SetAllPoints(face)
	face:AddMaskTexture(mask)
	window.face = face
	TitleMode(false)

	local root = window.content
	header = BuildHeader(root)

	footer = CreateFrame("Frame", nil, root)
	footer:SetPoint("BOTTOMLEFT")
	footer:SetPoint("BOTTOMRIGHT")
	footer:SetHeight(FOOTER_H)
	primaryButton = KeyButton(footer, "primary", L.DLG_KEY_SPACE, function() D.Primary() end)
	primaryButton:SetPoint("RIGHT")
	secondaryButton = KeyButton(footer, "button", L.DLG_KEY_ESC, function() D.Secondary() end)
	secondaryButton:SetPoint("RIGHT", primaryButton, "LEFT", -T.space.sm, 0)
	noteCap = KeyCap(footer)
	noteIcon = footer:CreateTexture(nil, "ARTWORK")
	noteIcon:SetSize(13, 13)
	noteText = T.Text(footer, "Small")
	noteText:SetJustifyH("LEFT")
	noteCap:Hide()
	noteIcon:Hide()
	local line = Skin.Line(footer, "line")
	line:SetPoint("TOPLEFT", 0, GAP)
	line:SetPoint("TOPRIGHT", 0, GAP)

	body = CreateFrame("Frame", nil, root)
	body:SetPoint("BOTTOMLEFT", footer, "TOPLEFT", 0, GAP * 2)
	body:SetPoint("BOTTOMRIGHT", footer, "TOPRIGHT", 0, GAP * 2)
	area, content = UI.ScrollArea(body)
	area:SetPoint("TOPLEFT")
	area:SetPoint("BOTTOMRIGHT", -BAR, 0)
	D.content = content

	local fade = content:CreateAnimationGroup()
	local alpha = fade:CreateAnimation("Alpha")
	alpha:SetFromAlpha(0)
	alpha:SetToAlpha(1)
	alpha:SetDuration(0.18)
	alpha:SetSmoothing("OUT")
	content.fade = fade

	D.Keyboard(window, function(key) return D.HandleKey(key) end)
end

-- the page's text width
function D.Width()
	return WIDTH - PAD * 2 - BAR - 4
end

function D.Y() return y end
function D.Gap(px) y = y + (px or GAP) end

local function Text()
	local fs = tremove(texts)
	if not fs then
		fs = content:CreateFontString(nil, "OVERLAY")
		fs:SetJustifyH("LEFT")
		fs:SetWordWrap(true)
	end
	texts.used = texts.used or {}
	texts.used[#texts.used + 1] = fs
	fs:ClearAllPoints()
	fs:Show()
	return fs
end

-- a pooled texture / line of the page (make() once), shown, points cleared; released by D.Open
local function Region(kind, make)
	local pool = regions[kind]
	if not pool then
		pool = {free = {}, used = {}}
		regions[kind] = pool
	end
	local region = tremove(pool.free) or make()
	pool.used[#pool.used + 1] = region
	region:ClearAllPoints()
	region:Show()
	return region
end

function D.Paragraph(text, font, color, x)
	if not text or text == "" then return end
	local fs = Text()
	local object = T.font[font or "Dialogue"]
	fs:SetFontObject(object)
	-- (a pooled string keeps the colour its last use set: always set one)
	if color then fs:SetTextColor(D.RGB(color)) else fs:SetTextColor(object:GetTextColor()) end
	fs:SetWidth(D.Width() - (x or 0))
	fs:SetText(text)
	fs:SetPoint("TOPLEFT", content, "TOPLEFT", x or 0, -y)
	y = y + math.ceil(fs:GetStringHeight()) + GAP
	return fs
end

local function QuoteBar()
	local bar = content:CreateTexture(nil, "ARTWORK")
	bar:SetWidth(2)
	bar:SetColorTexture(D.RGB("rim", 0.6))
	return bar
end

-- the NPC's words: warm text, indented, a gold bar along its left
function D.Quote(text)
	if not text or text == "" then return end
	local top = y
	local fs = D.Paragraph(text, "Dialogue", "speech", INDENT)
	local bar = Region("quoteBar", QuoteBar)
	bar:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -top)
	bar:SetHeight(math.max(1, math.ceil(fs:GetStringHeight())))
	return fs
end

local function SectionLine()
	return Skin.Line(content, "rimSoft")
end

-- a section: small gold upper-case title, a thin line to the right edge
function D.Section(text)
	if not text or text == "" then return end
	if y > 0 then D.Gap(GAP) end
	local fs = Text()
	fs:SetFontObject(T.font.DialogueSection)
	fs:SetTextColor(T.RGBA("rim", 1))
	fs:SetWidth(D.Width())
	fs:SetText(Upper(text))
	local w = math.min(D.Width() - 20, math.ceil(fs:GetUnboundedStringWidth()) + 2)
	fs:SetWidth(w)
	fs:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
	local line = Region("sectionLine", SectionLine)
	line:SetPoint("LEFT", fs, "RIGHT", 8, 0)
	line:SetWidth(math.max(1, D.Width() - w - 8))
	y = y + math.ceil(fs:GetStringHeight()) + 6
	return fs
end
D.Heading = D.Section

-- a 45-degree square: a Line as long as it is thick (a texture cannot turn its own quad)
local DIAMOND = 6
local function Diamond()
	local mark
	if content.CreateLine then
		mark = content:CreateLine(nil, "OVERLAY")
		mark:SetThickness(DIAMOND)
	else
		mark = content:CreateTexture(nil, "OVERLAY")
		mark:SetSize(5, 5)
	end
	mark:SetColorTexture(T.RGBA("rim", 1))
	mark.isLine = content.CreateLine ~= nil
	return mark
end

-- an objective: a small gold diamond, the text indented after it
function D.Bullet(text, color)
	if not text or text == "" then return end
	local fs = Text()
	local object = T.font.Dialogue
	fs:SetFontObject(object)
	if color then fs:SetTextColor(D.RGB(color)) else fs:SetTextColor(object:GetTextColor()) end
	fs:SetWidth(D.Width() - INDENT)
	fs:SetText(text)
	fs:SetPoint("TOPLEFT", content, "TOPLEFT", INDENT, -y)

	local _, size = object:GetFont()
	local cx, cy = 4, y + math.floor((size or 13) / 2 + 1) -- (the middle of the first line)
	local mark = Region("diamond", Diamond)
	if mark.isLine then
		local a = DIAMOND / (2 * math.sqrt(2))
		mark:SetStartPoint("TOPLEFT", content, cx - a, -cy - a)
		mark:SetEndPoint("TOPLEFT", content, cx + a, -cy + a)
	else
		mark:SetPoint("CENTER", content, "TOPLEFT", cx, -cy)
	end
	y = y + math.ceil(fs:GetStringHeight()) + T.space.xs + 2
	return fs
end

function D.Place(frame, height, x)
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", content, "TOPLEFT", x or 0, -y)
	y = y + (height or frame:GetHeight()) + GAP
	return frame
end

function D.Pool(key, create)
	D.pools[key] = D.pools[key] or {create = create, free = {}, used = {}}
end

function D.Get(key)
	local pool = D.pools[key]
	local frame = tremove(pool.free)
	if not frame then frame = pool.create(content) end
	pool.used[#pool.used + 1] = frame
	frame:SetParent(content)
	frame:ClearAllPoints()
	frame:Show()
	return frame
end

local function Release()
	for _, pool in pairs(D.pools) do
		for i = #pool.used, 1, -1 do
			local frame = pool.used[i]
			frame:Hide()
			pool.free[#pool.free + 1] = frame
			pool.used[i] = nil
		end
	end
	for _, pool in pairs(regions) do
		for i = #pool.used, 1, -1 do
			local region = pool.used[i]
			region:Hide()
			pool.free[#pool.free + 1] = region
			pool.used[i] = nil
		end
	end
	for i = #(texts.used or {}), 1, -1 do
		local fs = texts.used[i]
		fs:Hide()
		fs:SetText("")
		texts[#texts + 1] = fs
		texts.used[i] = nil
	end
	y = 0
end


--[[ Stripe and header ]]--

function D.SetStripe(name)
	if not stripe then return end
	if not name then
		stripe:Hide()
		return
	end
	local r, g, b = D.RGB(name)
	stripe:SetGradient("HORIZONTAL", CreateColor(r, g, b, 1), CreateColor(r, g, b, 0.25))
	stripe:Show()
end

-- a game icon (a file id or Interface\Icons\...) loses its built-in border; our painted ones do not
local function IsGameIcon(icon)
	return type(icon) == "number" or (type(icon) == "string" and icon:lower():find("^interface[\\/]icons[\\/]") ~= nil)
end

local function QuestHeader(opts)
	local room = D.Width() + BAR
	local box, icon = header.box, header.box.icon
	box:Show()
	header.portrait:Hide()
	header.ring:Hide()
	header.subtitle:Hide()
	header.rep:Hide()

	local source = opts.icon or QUEST_ICON
	if opts.iconAtlas then icon:SetAtlas(source) else icon:SetTexture(source) end
	if IsGameIcon(source) then
		icon:SetSize(ICON_BOX - 8, ICON_BOX - 8)
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	else
		icon:SetSize(30, 30)
		icon:SetTexCoord(0, 1, 0, 1)
	end
	if opts.iconColor then
		local r, g, b = D.RGB(opts.iconColor)
		box.fuiFill:SetVertexColor(r, g, b, 0.14)
		box.fuiRim:SetVertexColor(r, g, b, 0.7)
	else
		box.fuiFill:SetVertexColor(T.RGBA("surface"))
		box.fuiRim:SetVertexColor(T.RGBA("edge"))
	end

	local left = ICON_BOX + T.space.md
	local title = header.title
	title:SetWidth(room - left)
	title:SetTextColor(T.RGBA("title"))
	title:SetText(opts.title or "")
	local titleH = math.ceil(title:GetStringHeight())

	-- tags under the title, left to right, wrapped to a second row when needed
	for _, chip in ipairs(header.chips) do chip:Hide() end
	local x, row = 0, 0
	local spots = {}
	for i, tag in ipairs(opts.tags or {}) do
		local chip = header.chips[i] or NewChip(header)
		header.chips[i] = chip
		local w = D.PaintChip(chip, tag)
		if x > 0 and x + w > room - left then x, row = 0, row + 1 end
		spots[i] = {x, row}
		x = x + w + 4
	end
	local tagsH = #spots > 0 and (6 + (row + 1) * 22) or 0
	local stackH = titleH + tagsH
	local top = math.max(0, math.floor((ICON_BOX - stackH) / 2)) -- (short: centred on the icon)
	title:ClearAllPoints()
	title:SetPoint("TOPLEFT", header, "TOPLEFT", left, -top)
	for i, spot in ipairs(spots) do
		local chip = header.chips[i]
		chip:ClearAllPoints()
		chip:SetPoint("TOPLEFT", header, "TOPLEFT", left + spot[1], -(top + titleH + 6 + spot[2] * 22))
		chip:Show()
	end
	header:SetHeight(math.max(ICON_BOX, stackH + 2))
end

local function NpcHeader(opts)
	local room = D.Width() + BAR
	local size = PORTRAIT + 8
	header.box:Hide()
	for _, chip in ipairs(header.chips) do chip:Hide() end
	Portrait(header.portrait, D.unit)
	header.portrait:Show()
	header.ring:Show()

	local left = size + T.space.md
	local title = header.title
	title:SetWidth(room - left)
	title:SetTextColor(T.RGBA("title"))
	title:SetText(opts.title or D.npcName or "")
	local stackH = math.ceil(title:GetStringHeight())

	local subtitle = header.subtitle
	subtitle:SetShown(opts.subtitle ~= nil)
	local subTop
	if opts.subtitle then
		subtitle:SetWidth(room - left)
		subtitle:SetText(opts.subtitle)
		subTop = stackH + 3
		stackH = subTop + math.ceil(subtitle:GetStringHeight())
	end

	local rep, info = header.rep, opts.rep
	rep:SetShown(info ~= nil)
	local repTop
	if info then
		rep.name:SetText(info.name or "")
		local min, max, value = info.min or 0, info.max or 0, info.value or 0
		local span = max - min
		-- (min to max, the bar's 0 to 1: a level with no span, the last one, shows full)
		local share = span > 0 and math.min(1, math.max(0, (value - min) / span)) or 1
		rep.bar:SetColor(T.color[info.color] and info.color or "success")
		rep.bar:SetValue(share)
		rep.standing:SetText(info.standing or "")
		rep.standing:SetTextColor(D.RGB(info.color or "success"))
		if span > 0 then
			rep.value:SetText(BreakUpLargeNumbers(value - min) .. " / " .. BreakUpLargeNumbers(span))
		else
			rep.value:SetText("")
		end
		rep:SetWidth(room - left)
		repTop = stackH + 6
		stackH = repTop + 14
	end

	local top = math.max(0, math.floor((size - stackH) / 2))
	title:ClearAllPoints()
	title:SetPoint("TOPLEFT", header, "TOPLEFT", left, -top)
	if subTop then
		subtitle:ClearAllPoints()
		subtitle:SetPoint("TOPLEFT", header, "TOPLEFT", left, -(top + subTop))
	end
	if repTop then
		rep:ClearAllPoints()
		rep:SetPoint("TOPLEFT", header, "TOPLEFT", left, -(top + repTop))
	end
	header:SetHeight(math.max(size, stackH + 2))
end

function D.SetHeader(opts)
	TitleMode(opts ~= nil and opts.npc)
	if not opts then
		header:Hide()
		body:SetPoint("TOPLEFT", window.content, "TOPLEFT")
		body:SetPoint("TOPRIGHT", window.content, "TOPRIGHT")
		return
	end
	header:Show()
	if opts.npc then NpcHeader(opts) else QuestHeader(opts) end
	body:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -GAP * 1.5)
	body:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", 0, -GAP * 1.5)
end


--[[ Footer: note, buttons and keys ]]--

local shownNote -- the note on screen: a key of its parts (nothing redone when unchanged)

local function ShowNote(note, rightOf)
	local mark = note and table.concat({tostring(note[1]), tostring(note[2]), tostring(note[3]),
		tostring(note[4]), tostring(rightOf)}, "\1")
	if mark == shownNote then return end
	shownNote = mark
	noteText:ClearAllPoints()
	noteCap:ClearAllPoints()
	noteIcon:ClearAllPoints()
	if not note then
		noteCap:Hide()
		noteIcon:Hide()
		noteText:SetText("")
		return
	end
	local text, color, icon, key, lock = note[1], note[2], note[3], note[4], note[5]
	local anchor, point, x = footer, "LEFT", 2
	noteCap:SetShown(key ~= nil)
	if key then
		PaintCap(noteCap, key, "normal")
		noteCap:SetPoint("LEFT", footer, "LEFT", 2, 0)
		anchor, point, x = noteCap, "RIGHT", 6
	end
	noteIcon:SetShown(icon ~= nil)
	if icon then
		noteIcon:SetTexture(icon)
		noteIcon:SetDesaturated(lock and true or false)
		if lock then noteIcon:SetVertexColor(D.RGB(color or "textMuted")) else noteIcon:SetVertexColor(1, 1, 1, 1) end
		noteIcon:SetPoint("LEFT", anchor, point, x, 0)
		anchor, point, x = noteIcon, "RIGHT", 5
	end
	noteText:SetPoint("LEFT", anchor, point, x, 0)
	noteText:SetPoint("RIGHT", rightOf or footer, rightOf and "LEFT" or "RIGHT", -T.space.sm, 0)
	noteText:SetTextColor(D.RGB(color or "textMuted"))
	noteText:SetText(text)
end

-- the reason the primary button is off, else the page's note (kept: back when the reason goes)
local function RefreshNote(rightOf)
	local note = pageNote
	local spec = keys.primary
	if spec and spec.enabled == false and spec.reason then
		note = {spec.reason, "warning", LOCK_ICON, nil, true}
	end
	ShowNote(note, rightOf)
end

local function Paint(button, spec)
	if not spec then button:Hide(); return end
	button:Show()
	local remaining = spec.lockUntil and math.ceil(spec.lockUntil - GetTime())
	if remaining and remaining > 0 then
		button:SetText(("%s (%d)"):format(spec.text, remaining))
		button:SetEnabled(false)
	else
		button:SetText(spec.text)
		button:SetEnabled(spec.enabled ~= false)
	end
	button.fuiTooltip = nil -- (AttachTooltip(nil) keeps the last page's tip)
	local tip = spec.tip
	if not tip and spec.enabled == false then tip = spec.reason end
	UI.AttachTooltip(button, tip)
end

local ticker
local function Repaint()
	Paint(primaryButton, keys.primary)
	Paint(secondaryButton, keys.secondary)
	-- right-aligned: the secondary takes the primary's place when there is none
	secondaryButton:ClearAllPoints()
	if keys.primary then
		secondaryButton:SetPoint("RIGHT", primaryButton, "LEFT", -T.space.sm, 0)
	else
		secondaryButton:SetPoint("RIGHT")
	end
	RefreshNote((keys.secondary and secondaryButton) or (keys.primary and primaryButton) or nil)
	local locked = keys.primary and keys.primary.lockUntil and keys.primary.lockUntil > GetTime()
	if locked and not ticker then
		ticker = C_Timer.NewTicker(0.25, function()
			Repaint()
		end)
	elseif not locked and ticker then
		ticker:Cancel()
		ticker = nil
	end
end

function D.SetButtons(primary, secondary)
	if primary and primary.lock and primary.lock > 0 then primary.lockUntil = GetTime() + primary.lock end
	keys.primary, keys.secondary = primary, secondary
	Repaint()
end

-- repaint after a page changed a button's spec (enabled, text, reason)
function D.RefreshButtons()
	Repaint()
end

function D.SetNote(text, color, icon, key)
	pageNote = text and {text, color, icon, key} or nil
	if window then Repaint() end
end

local function Usable(spec)
	return spec and spec.enabled ~= false and not (spec.lockUntil and spec.lockUntil > GetTime())
end

function D.Primary()
	local spec = keys.primary
	if Usable(spec) and spec.onClick then F.Call(spec.onClick) end
end

function D.Secondary()
	local spec = keys.secondary
	if Usable(spec) and spec.onClick then F.Call(spec.onClick) end
end

function D.SetChoices(list) keys.choices = list end
function D.SetCycle(fn) keys.cycle = fn end
function D.SetBack(fn) keys.back = fn end

-- Space on a long page: down a page first, the action once the end is seen
local function ScrollFirst()
	local range = area:GetVerticalScrollRange() or 0
	local at = area:GetVerticalScroll() or 0
	if range > 2 and at < range - 2 then
		area:SetVerticalScroll(math.min(range, at + area:GetHeight() - 30))
		return true
	end
end

function D.HandleKey(key)
	if IsModifierKeyDown() then return false end
	if key == "ESCAPE" then
		if keys.back then F.Call(keys.back) else D.Close() end
		return true
	elseif key == "SPACE" then
		if not keys.primary then return false end
		if GetTime() - openedAt < KEY_GUARD then return true end -- (taken: no jump either)
		if not ScrollFirst() then D.Primary() end
		return true
	elseif key == "TAB" and keys.cycle then
		F.Call(keys.cycle)
		return true
	end
	local n = tonumber(key:match("^NUMPAD(%d)$") or key:match("^(%d)$"))
	local fn = n and keys.choices and keys.choices[n]
	if fn then
		F.Call(fn)
		return true
	end
	return false
end


--[[ Pages ]]--

function D.On(event, fn)
	D.handlers[event] = fn
end

local keptScroll -- the scroll of a page built again (D.Open's keep), put back by D.Finish

-- keep: the page shown built again (its data changed), not a new one
function D.Open(kind, unit, keep)
	if not window then Build() end
	serial = serial + 1
	if not keep then openedAt = GetTime() end
	keptScroll = keep and (area:GetVerticalScroll() or 0) or nil
	if D.kind == "gossip" or D.kind == "greeting" then
		if kind == "detail" or kind == "progress" or kind == "complete" then D.fromGossip = true end
	end
	D.kind, D.unit = kind, unit
	D.npcName = unit and UnitName(unit) or nil
	Release()
	wipe(keys)
	if ticker then ticker:Cancel(); ticker = nil end
	pageNote = nil
	ShowNote(nil)
	D.SetStripe(nil)
	D.SetHeader(nil)
	area:SetVerticalScroll(0)

	Portrait(window.face, unit)
	window:SetMedallion(MEDALLION[kind] or MEDALLION.gossip)
	window:Show()
	return serial
end

function D.Finish()
	content:SetHeight(math.max(1, y))
	local bodyH = math.min(MAX_BODY, math.max(MIN_BODY, y))
	local headerH = header:IsShown() and (header:GetHeight() + GAP * 1.5) or 0
	window:SetHeight(window.fuiBarHeight + PAD * 2 + headerH + bodyH + GAP * 2 + FOOTER_H)
	content:SetWidth(D.Width())
	if keptScroll then
		-- the same page built again: no fade, the scroll where it was
		content.fade:Stop()
		content:SetAlpha(1)
		if keptScroll > 0 then
			area:SetVerticalScroll(math.min(keptScroll, area:GetVerticalScrollRange() or keptScroll))
		end
		keptScroll = nil
	elseif D.db().dialogueMotion then
		content.fade:Stop()
		content.fade:Play()
	end
end

-- The player is clicking in the window (the left button held over it): a rebuild now would hide
-- the row or card under the mouse and the click would be lost. The pages wait for it to end.
function D.Pressing()
	return window ~= nil and window:IsShown() and IsMouseButtonDown("LeftButton") and window:IsMouseOver()
end

function D.Close()
	if window and window:IsShown() then window:Hide() end
end

-- the window hid: by the player (end the game's interaction) or by the game (quietHide)
function D.OnHidden()
	if ticker then ticker:Cancel(); ticker = nil end
	local kind = D.kind
	D.kind, D.fromGossip = nil, nil
	if quietHide then return end
	if kind == "gossip" then
		C_GossipInfo.CloseGossip()
	elseif kind then
		CloseQuest()
		if C_GossipInfo and C_GossipInfo.CloseGossip then C_GossipInfo.CloseGossip() end
	end
end

-- the game ended the interaction: hide a moment later unless another page opens meanwhile
-- (accepting a quest picked from the gossip list: QUEST_FINISHED, then GOSSIP_SHOW)
local function HideSoon()
	local mine = serial
	C_Timer.After(0.15, function()
		if serial ~= mine or not (window and window:IsShown()) then return end
		quietHide = true
		window:Hide()
		quietHide = nil
	end)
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
		if D.kind == "gossip" and not continuing then HideSoon() end
	end,
	QUEST_FINISHED = function()
		if QUEST_KINDS[D.kind] then HideSoon() end
	end,
	PLAYER_INTERACTION_MANAGER_FRAME_SHOW = function(kind)
		if not (window and window:IsShown()) or KeepsTalking(kind) then return end
		if D.kind ~= "gossip" and D.kind ~= "greeting" then return end
		quietHide = true
		window:Hide()
		quietHide = nil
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
		if window and window:IsShown() then
			quietHide = true
			window:Hide()
			quietHide = nil
		end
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
