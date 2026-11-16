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

	API for the page files (F.Dialogue, "D"):
		D.On(event, fn)                fn(...) for one of the events below while the window is on
		D.Open(kind, unit)             a new page ("gossip", "greeting", "detail", "progress",
		                               "complete"): content cleared, keys cleared, the window shown
		                               with unit's portrait and name ("npc" / "questnpc")
		D.SetHeader(opts)              the page's header: opts.title (quest title), opts.icon (texture
		                               / file, optional, else the NPC's portrait), opts.tags = list of
		                               {icon = file or atlas, atlas = bool, text, color = token, tip}
		D.Paragraph(text, font, color) a wrapped paragraph (font: "Dialogue" default, any T.font key)
		D.Heading(text)                a section title (gold) with a line
		D.Gap(px), D.Place(frame, height, x), D.Y(), D.Width()
		D.Pool(key, create)            D.Get(key): a pooled frame (create(parent) once), shown, parented
		                               to the content, points cleared; all released by D.Open
		D.SetButtons(primary, secondary)   {text, onClick, enabled, lock = seconds, tip}; nil hides
		D.SetChoices(list)             list[n] = fn: keys 1-9 run it
		D.SetCycle(fn), D.SetBack(fn)  Tab runs fn; Escape runs back instead of closing
		D.Finish()                     after the page is built: sizes the window, fades the content in
		D.Close()                      the player closes it (the game's interaction ends)
		D.kind, D.fromGossip           the page shown; true when this quest page came from a gossip
		D.window, D.content, D.db()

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
})

local D = {handlers = {}, pools = {}, activeHooks = {}}
F.Dialogue = D
D.media = F.media .. "Media\\Dialogue\\"

local WIDTH = 460
local PAD = T.space.md
local BAR = 16 -- room for the scroll bar on the right of the text
local HEADER_ICON = 40
local FOOTER_H = T.size.control
local MIN_BODY, MAX_BODY = 90, 430
local GAP = T.space.sm
local PORTRAIT_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"

-- reading fonts: a little larger than the window's body text
do
	local base = (GameFontNormal and GameFontNormal:GetFont()) or STANDARD_TEXT_FONT
	for key, spec in pairs({Dialogue = {13, "text"}, DialogueTitle = {16, "title"}}) do
		local font = CreateFont("ForeverUIFont" .. key)
		font:SetFont(base, spec[1], "")
		font:SetTextColor(T.RGBA(spec[2]))
		font:SetShadowColor(0, 0, 0, 0.9)
		font:SetShadowOffset(1, -1)
		font:SetJustifyH("LEFT")
		font:SetSpacing(3)
		T.font[key] = font
	end
end

function D.db()
	return F.Skins:DB()
end


--[[ Window ]]--

local window, header, body, area, content, footer
local primaryButton, secondaryButton, hint
local y = 0
local texts = {} -- pooled font strings: {free = {}, used = {}}
local keys = {}  -- choices, cycle, back, primary, secondary
local serial = 0
local quietHide -- a hide asked by the game (its interaction is already over)

local function Portrait(texture, unit)
	if unit and UnitExists(unit) then
		SetPortraitTexture(texture, unit)
	else
		texture:SetTexture("Interface\\QuestFrame\\UI-QuestLog-BookIcon")
	end
end

local function Chip(parent)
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

local function BuildHeader(parent)
	local frame = CreateFrame("Frame", nil, parent)
	frame:SetPoint("TOPLEFT")
	frame:SetPoint("TOPRIGHT")
	frame:SetHeight(HEADER_ICON)

	local icon = frame:CreateTexture(nil, "ARTWORK")
	icon:SetSize(HEADER_ICON - 6, HEADER_ICON - 6)
	icon:SetPoint("TOPLEFT", 3, -3)
	local mask = frame:CreateMaskTexture()
	mask:SetTexture(PORTRAIT_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	mask:SetAllPoints(icon)
	icon:AddMaskTexture(mask)
	local ring = frame:CreateTexture(nil, "OVERLAY")
	ring:SetTexture(T.Texture("ring"))
	ring:SetPoint("TOPLEFT", icon, "TOPLEFT", -4, 4)
	ring:SetPoint("BOTTOMRIGHT", icon, "BOTTOMRIGHT", 4, -4)
	ring:SetVertexColor(T.RGBA("rim"))
	frame.icon, frame.mask, frame.ring = icon, mask, ring

	local title = T.Text(frame, "DialogueTitle")
	title:SetWordWrap(true)
	title:SetMaxLines(2)
	title:SetPoint("TOPLEFT", icon, "TOPRIGHT", T.space.md, 1)
	title:SetWidth(WIDTH - PAD * 2 - HEADER_ICON - T.space.md - 4) -- (set: its height is read at once)
	frame.title = title

	frame.chips = {}
	local line = Skin.Line(frame, "rimSoft")
	line:SetPoint("BOTTOMLEFT", 0, -GAP / 2)
	line:SetPoint("BOTTOMRIGHT", 0, -GAP / 2)
	frame:Hide()
	return frame
end

local function LayoutKeysHint()
	local parts = {}
	local function add(key, what)
		parts[#parts + 1] = T.Paint("text", key) .. " " .. what
	end
	if keys.primary and keys.primary.text then add(L.DLG_KEY_SPACE, keys.primary.text) end
	if keys.choices and #keys.choices > 0 then add(L.DLG_KEY_CHOICE, L.DLG_KEY_CHOOSE) end
	if keys.back or keys.secondary then
		add(L.DLG_KEY_ESC, (keys.secondary and keys.secondary.text) or CLOSE)
	end
	hint:SetText(table.concat(parts, "   "))
end

local function Build()
	local db = D.db()
	window = UI.Window({name = "ForeverUIDialogue", title = "", width = WIDTH, height = 360,
		store = db, key = "dialoguePosition", strata = "HIGH",
		onClose = function() D.OnHidden() end})
	D.window = window

	-- the NPC's portrait before its name in the title bar
	local face = window.titleBar:CreateTexture(nil, "ARTWORK")
	face:SetSize(20, 20)
	face:SetPoint("LEFT", T.space.md, 0)
	local mask = window.titleBar:CreateMaskTexture()
	mask:SetTexture(PORTRAIT_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
	mask:SetAllPoints(face)
	face:AddMaskTexture(mask)
	window.fuiTitle:SetPoint("LEFT", face, "RIGHT", T.space.sm, 0)
	window.face = face

	local root = window.content
	header = BuildHeader(root)

	footer = CreateFrame("Frame", nil, root)
	footer:SetPoint("BOTTOMLEFT")
	footer:SetPoint("BOTTOMRIGHT")
	footer:SetHeight(FOOTER_H)
	primaryButton = UI.Button(footer, {style = "primary", width = 120, onClick = function() D.Primary() end})
	primaryButton:SetPoint("RIGHT")
	secondaryButton = UI.Button(footer, {width = 100, onClick = function() D.Secondary() end})
	secondaryButton:SetPoint("RIGHT", primaryButton, "LEFT", -T.space.sm, 0)
	hint = T.Text(footer, "Small")
	hint:SetPoint("LEFT", 2, 0)
	hint:SetPoint("RIGHT", secondaryButton, "LEFT", -T.space.sm, 0)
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

	-- (built in combat: no keys until PLAYER_REGEN_ENABLED, propagation being protected then)
	if not InCombatLockdown() then
		window:EnableKeyboard(true)
		window:SetPropagateKeyboardInput(true)
	end
	window:SetScript("OnKeyDown", function(self, key)
		if InCombatLockdown() then return end
		self:SetPropagateKeyboardInput(not D.HandleKey(key))
	end)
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

function D.Paragraph(text, font, color, x)
	if not text or text == "" then return end
	local fs = Text()
	local object = T.font[font or "Dialogue"]
	fs:SetFontObject(object)
	-- (a pooled string keeps the colour its last use set: always set one)
	if color then fs:SetTextColor(T.RGBA(color)) else fs:SetTextColor(object:GetTextColor()) end
	fs:SetWidth(D.Width() - (x or 0))
	fs:SetText(text)
	fs:SetPoint("TOPLEFT", content, "TOPLEFT", x or 0, -y)
	y = y + math.ceil(fs:GetStringHeight()) + GAP
	return fs
end

function D.Heading(text)
	D.Gap(T.space.xs)
	local fs = D.Paragraph(text, "Heading")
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
	for i = #(texts.used or {}), 1, -1 do
		local fs = texts.used[i]
		fs:Hide()
		fs:SetText("")
		texts[#texts + 1] = fs
		texts.used[i] = nil
	end
	y = 0
end


--[[ Header ]]--

function D.SetHeader(opts)
	if not opts then
		header:Hide()
		body:SetPoint("TOPLEFT", window.content, "TOPLEFT")
		body:SetPoint("TOPRIGHT", window.content, "TOPRIGHT")
		return
	end
	header:Show()
	local icon = header.icon
	if opts.icon then
		if icon:GetNumMaskTextures() > 0 then icon:RemoveMaskTexture(header.mask) end
		icon:SetTexture(opts.icon)
		icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
	else
		icon:SetTexCoord(0, 1, 0, 1)
		if icon:GetNumMaskTextures() == 0 then icon:AddMaskTexture(header.mask) end -- (not twice)
		Portrait(icon, D.unit)
	end
	header.title:SetText(opts.title or "")

	-- tags under the title, left to right, wrapped to a second row when needed
	for _, chip in ipairs(header.chips) do chip:Hide() end
	local x, row = 0, 0
	local left = HEADER_ICON + T.space.md
	local room = D.Width() + BAR - left
	local titleH = math.ceil(header.title:GetStringHeight())
	for i, tag in ipairs(opts.tags or {}) do
		local chip = header.chips[i] or Chip(header)
		header.chips[i] = chip
		if tag.atlas then chip.icon:SetAtlas(tag.icon) else chip.icon:SetTexture(tag.icon) end
		chip.icon:SetShown(tag.icon ~= nil)
		chip.text:ClearAllPoints()
		chip.text:SetPoint("LEFT", tag.icon and chip.icon or chip, tag.icon and "RIGHT" or "LEFT", tag.icon and 3 or 6, 0)
		chip.text:SetText(tag.text or "")
		chip.text:SetTextColor(T.RGBA(tag.color or "text"))
		local c = T.color[tag.color or "edge"]
		chip.fuiFill:SetVertexColor(c[1], c[2], c[3], 0.14)
		chip.fuiRim:SetVertexColor(c[1], c[2], c[3], 0.55)
		chip.tip = tag.tip
		local w = math.ceil(chip.text:GetUnboundedStringWidth()) + (tag.icon and 27 or 12)
		chip:SetWidth(w)
		if x > 0 and x + w > room then x, row = 0, row + 1 end
		chip:ClearAllPoints()
		chip:SetPoint("TOPLEFT", header, "TOPLEFT", left + x, -(titleH + 6 + row * 22))
		chip:Show()
		x = x + w + 4
	end
	local tagsH = (opts.tags and #opts.tags > 0) and (6 + (row + 1) * 22) or 0
	header:SetHeight(math.max(HEADER_ICON, titleH + tagsH + 2))
	body:SetPoint("TOPLEFT", header, "BOTTOMLEFT", 0, -GAP * 1.5)
	body:SetPoint("TOPRIGHT", header, "BOTTOMRIGHT", 0, -GAP * 1.5)
end


--[[ Buttons and keys ]]--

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
	UI.AttachTooltip(button, spec.tip)
end

local ticker
local function Repaint()
	Paint(primaryButton, keys.primary)
	Paint(secondaryButton, keys.secondary)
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
	LayoutKeysHint()
end

-- repaint after a page changed a button's spec (enabled, text)
function D.RefreshButtons()
	Repaint()
	LayoutKeysHint()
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

function D.SetChoices(list) keys.choices = list; LayoutKeysHint() end
function D.SetCycle(fn) keys.cycle = fn end
function D.SetBack(fn) keys.back = fn; LayoutKeysHint() end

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

function D.Open(kind, unit)
	if not window then Build() end
	serial = serial + 1
	if D.kind == "gossip" or D.kind == "greeting" then
		if kind == "detail" or kind == "progress" or kind == "complete" then D.fromGossip = true end
	end
	D.kind, D.unit = kind, unit
	Release()
	wipe(keys)
	if ticker then ticker:Cancel(); ticker = nil end
	D.SetHeader(nil)
	area:SetVerticalScroll(0)

	local name = unit and UnitName(unit)
	window:SetTitle(name or "")
	Portrait(window.face, unit)
	window:Show()
	return serial
end

function D.Finish()
	content:SetHeight(math.max(1, y))
	local bodyH = math.min(MAX_BODY, math.max(MIN_BODY, y))
	local headerH = header:IsShown() and (header:GetHeight() + GAP * 1.5) or 0
	window:SetHeight(T.size.titleBar + PAD * 2 + headerH + bodyH + GAP * 2 + FOOTER_H)
	content:SetWidth(D.Width())
	LayoutKeysHint()
	if D.db().dialogueMotion then
		content.fade:Stop()
		content.fade:Play()
	end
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

local core = {
	GOSSIP_CLOSED = function(continuing)
		if D.kind == "gossip" and not continuing then HideSoon() end
	end,
	QUEST_FINISHED = function()
		if QUEST_KINDS[D.kind] then HideSoon() end
	end,
	PLAYER_REGEN_DISABLED = function()
		if window then
			window:SetPropagateKeyboardInput(true) -- (before the lockdown starts)
			window:EnableKeyboard(false)
		end
	end,
	PLAYER_REGEN_ENABLED = function()
		if window then
			window:SetPropagateKeyboardInput(true)
			window:EnableKeyboard(true)
		end
	end,
}

local EVENTS = {
	"GOSSIP_SHOW", "GOSSIP_CLOSED", "GOSSIP_CONFIRM", "GOSSIP_CONFIRM_CANCEL", "GOSSIP_ENTER_CODE",
	"QUEST_GREETING", "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE", "QUEST_FINISHED",
	"QUEST_ITEM_UPDATE", "QUEST_LOG_UPDATE", "QUEST_ACCEPTED", "PLAYER_MONEY",
	"PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED",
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

local function Valid(event)
	return not (C_EventUtils and C_EventUtils.IsEventValid) or C_EventUtils.IsEventValid(event)
end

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

F.Skins:Register("dialogue", {Apply = D.Apply, Refresh = Update})
