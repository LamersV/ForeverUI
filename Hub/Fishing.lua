--[[
	Fishing with a double right-click: with a fishing pole equipped, two quick right-clicks on
	the world cast Fishing. A single right-click (and holding it to turn the camera) stays the
	game's.

	A spell can only be cast from a hardware press and a secure button. So when the second
	right-click of a pair goes down (GLOBAL_MOUSE_DOWN), the right button is bound for that
	press (an override binding) to a secure button of ours that casts Fishing; the cast happens
	as the button comes up, then the binding goes away. One press, one cast: the same as a key
	bound to Fishing. Not in combat (bindings can't change then), never while the cursor is on a
	window, a unit or the bobber (Fishing being channeled: that click is the loot's), and never
	without a pole. docs/hub/REGRAS-BLIZZARD.md: allowed (every cast starts from a click).

	The lure: when the pole has no lure on and there is one in the bags, that same press puts
	the best usable one on the pole instead of casting (the secure button's "item" action with
	"target-slot" 16, as a lure macro does); the next double right-click fishes. One press, one
	action, as before.

	The fishing key ("Fish" in the game's key bindings, ForeverUI): a press with no line out
	casts (or puts the lure on), the same button as the double click. While the line is out,
	the key is given for that time to the game's "Interact with target" (an override binding),
	which with the glow on (Glow.lua: the bobber is the interaction target, up to 60 yards)
	reels the fish in; when the line comes back, the key casts again. The double right-click
	does the same while the line is out. One press, one action.
--]]

local _, F = ...
local ns = F.Hub

local Fishing = ns:NewModule("Fishing")

F.AddStrings({
	OPT_FISHING = "Fish with a double right-click",
	OPT_FISHING_TIP = "With a fishing pole equipped, two quick right-clicks on the world cast Fishing. A single right-click and turning the camera stay as they were. Not in combat.",
	OPT_FISHING_LURE = "Put a lure on first",
	OPT_FISHING_LURE_TIP = "When the pole has no lure on and you carry one, the double right-click puts the best one you can use on the pole; the next one fishes.",
	BINDING_FISHING = "Fish (cast, and reel in while the line is out)",
	SEC_FISHING = "Fishing",
	FISHING_KEY_NOTE = "One key to cast and reel in: Esc > Options > Keybindings > ForeverUI > \"Fish\" (with the glow on, the bobber is the target).",
	OPT_FISHING_LINE = "Notice when the line comes back without a fish",
	OPT_FISHING_LINE_TIP = "\"The line came back\" on screen for a few seconds. The game doesn't tell addons when a fish bites; the cast bar shows the line's time. Moves in Edit Mode.",
	OPT_FISHING_SOUND = "Fishing sound easy to hear",
	OPT_FISHING_SOUND_TIP = "While the line is out, the volumes below (also with the game in the background), so the bobber's splash stands out; yours come back a few seconds after. A short sound when the line comes back without a fish.",
	OPT_FISHING_MASTER = "Master volume while fishing",
	OPT_FISHING_MUSIC = "Music while fishing",
	OPT_FISHING_AMBIENCE = "Ambience while fishing",
	OPT_FISHING_EFFECTS = "Effects while fishing",
	FISHING_LINE_BACK = "The line came back",
	OPT_FISHING_COUNTER = "Fishing counter",
	OPT_FISHING_COUNTER_TIP = "A small panel while you fish: catches, casts and catches per hour of the session. Its tooltip lists what came out, and what this character has fished in the zone. It hides a few minutes after you stop. Right-click: reset the session. Moves in Edit Mode.",
	FISHING_COUNTER_RESET = "Reset the fishing session",
	FISHING_COUNTER_RESET_DONE = "fishing session reset.",
	FISHING_COUNTER_LINE = "Fish %d  ·  Casts %d  ·  %s/h",
	FISHING_COUNTER_SESSION = "This session",
	FISHING_COUNTER_CATCHES = "Fish caught",
	FISHING_COUNTER_CASTS = "Casts",
	FISHING_COUNTER_RATE = "Fish per hour",
	FISHING_COUNTER_TIME = "Time fishing",
	FISHING_COUNTER_ZONE = "%s (this character, every session)",
	FISHING_COUNTER_NOTHING = "Nothing yet.",
	FISHING_COUNTER_MORE = "...and %d more",
	FISHING_COUNTER_HINT = "Right-click: reset the session. Drag: move. A new session also starts after 30 minutes without fishing.",
}, {
	OPT_FISHING = "Pescar com duplo clique direito",
	OPT_FISHING_TIP = "Com uma vara de pesca equipada, dois cliques direitos rápidos no mundo lançam Pesca. O clique direito simples e girar a câmera continuam como eram. Não em combate.",
	OPT_FISHING_LURE = "Pôr isca antes",
	OPT_FISHING_LURE_TIP = "Quando a vara está sem isca e você leva uma, o duplo clique direito põe na vara a melhor que você pode usar; o seguinte pesca.",
	BINDING_FISHING = "Pescar (lança e, com a linha na água, puxa)",
	SEC_FISHING = "Pesca",
	FISHING_KEY_NOTE = "Uma tecla para lançar e puxar: Esc > Opções > Atalhos > ForeverUI > \"Pescar\" (com o Brilho ligado, a boia é o alvo).",
	OPT_FISHING_LINE = "Aviso quando a linha volta sem peixe",
	OPT_FISHING_LINE_TIP = "\"A linha voltou\" na tela por alguns segundos. O jogo não avisa os addons quando o peixe fisga; a barra de lançamento mostra o tempo da linha. Move no Modo de Edição.",
	OPT_FISHING_SOUND = "Realçar o som da pesca",
	OPT_FISHING_SOUND_TIP = "Com a linha na água, os volumes abaixo (também com o jogo em segundo plano), para o espirro da boia se destacar; os seus voltam alguns segundos depois. Um som curto quando a linha volta sem peixe.",
	OPT_FISHING_MASTER = "Volume geral durante a pesca",
	OPT_FISHING_MUSIC = "Música durante a pesca",
	OPT_FISHING_AMBIENCE = "Ambiente durante a pesca",
	OPT_FISHING_EFFECTS = "Efeitos durante a pesca",
	FISHING_LINE_BACK = "A linha voltou",
	OPT_FISHING_COUNTER = "Contador da pesca",
	OPT_FISHING_COUNTER_TIP = "Um painel pequeno enquanto você pesca: peixes, lances e peixes por hora da sessão. A dica lista o que saiu e o que este personagem já pescou na zona. Some alguns minutos depois que você para. Clique direito: zera a sessão. Move no Modo de Edição.",
	FISHING_COUNTER_RESET = "Zerar a sessão de pesca",
	FISHING_COUNTER_RESET_DONE = "sessão de pesca zerada.",
	FISHING_COUNTER_LINE = "Peixes %d  ·  Lances %d  ·  %s/h",
	FISHING_COUNTER_SESSION = "Esta sessão",
	FISHING_COUNTER_CATCHES = "Peixes",
	FISHING_COUNTER_CASTS = "Lances",
	FISHING_COUNTER_RATE = "Peixes por hora",
	FISHING_COUNTER_TIME = "Tempo pescando",
	FISHING_COUNTER_ZONE = "%s (este personagem, todas as sessões)",
	FISHING_COUNTER_NOTHING = "Nada ainda.",
	FISHING_COUNTER_MORE = "...e mais %d",
	FISHING_COUNTER_HINT = "Clique direito: zera a sessão. Arrastar: move. Uma sessão nova também começa depois de 30 minutos sem pescar.",
})

-- Bindings.xml: the key clicks the secure button below
_G["BINDING_NAME_CLICK ForeverUIFishing:LeftButton"] = F.L.BINDING_FISHING

local FISHING = 7620 -- Fishing (rank 1: by its name the game casts the character's best)
local DOUBLE = 0.4 -- seconds between the two clicks
local POLE_SLOT = 16 -- main hand
local KEY_ACTION = "CLICK ForeverUIFishing:LeftButton"
local INTERACT = "INTERACTTARGET" -- the game's "Interact with target"
-- The lures, the best first: Aquadynamic Fish Attractor (+100), Bright Baubles (+75), Flesh
-- Eating Worm (+75), Nightcrawlers (+50), Aquadynamic Fish Lens (+50), Shiny Bauble (+25).
local LURES = {6533, 6532, 7307, 6530, 6811, 6529}
local LURE_WAIT = 10 -- seconds after putting one on before trying again (the lure shows late)
local lureAt = -LURE_WAIT
local pendingLure -- the lure last put on, until the pole shows it
local failedLures = {} -- itemID -> true: put on without effect (skill too low), until the skills change

local settings
local button
local lastDown = 0
local bound = false
local keyOwner -- owner of the fishing keys' override while the line is out
local keysReeling = false
local lineBackAt = -1 -- when the line last came back
-- The key that reeled in, still held as the line comes back, ends on our button: a release
-- with no press before it (the press went to "Interact with target"). Only that one is
-- skipped: a new press comes down then up, and acts at once. (REEL_TAIL: how long after the
-- line such a lone release can be the reeling key's; a client that sends no press to the
-- button is still covered: then the time alone tells.)
local REEL_TAIL = 1.5
local pressed = false -- the button saw this click's press
local mouseArmed = false -- the double click bound the right button to us for this press

local function FishingName()
	local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(FISHING)
	return type(name) == "string" and not F.IsSecret(name) and name or nil
end

local function PoleEquipped()
	if not (C_Item and C_Item.IsEquippedItemType) then return false end
	local class = C_Item.GetItemSubClassInfo and Enum.ItemClass and Enum.ItemWeaponSubclass
		and C_Item.GetItemSubClassInfo(Enum.ItemClass.Weapon, Enum.ItemWeaponSubclass.Fishingpole)
	return type(class) == "string" and C_Item.IsEquippedItemType(class) == true
end

-- (the click lands on the world: no window under the cursor, no unit, not reeling in)
local function OnWorld()
	local foci = GetMouseFoci and GetMouseFoci()
	local focus = foci and foci[1]
	if focus and focus ~= WorldFrame then return false end
	if UnitExists("mouseover") then return false end
	return true
end

-- Whether the player's channel is Fishing: the line is out.
local function LineOut()
	local channel = UnitChannelInfo("player")
	return channel ~= nil and not F.IsSecret(channel) and channel == FishingName()
end

-- (busy: a channel, or a cast such as the lure going on)
local function Busy()
	return UnitChannelInfo("player") ~= nil or UnitCastingInfo("player") ~= nil
end

-- The bag and slot of the best lure that can be used, when the pole has none on.
local function LureToApply()
	if not settings.fishingLure or not GetWeaponEnchantInfo then return end
	if GetWeaponEnchantInfo() then
		pendingLure = nil
		return
	end
	local since = GetTime() - lureAt
	if since < LURE_WAIT then return end
	-- the last one never showed (and not long ago: not one that ran out): skipped from now on
	if pendingLure and since < 120 then
		failedLures[pendingLure] = true
	end
	pendingLure = nil
	local slots = {} -- itemID -> "bag slot"
	for bag = 0, NUM_BAG_SLOTS or 4 do
		for slot = 1, C_Container.GetContainerNumSlots(bag) do
			local itemID = C_Container.GetContainerItemID(bag, slot)
			if itemID and not slots[itemID] then
				slots[itemID] = bag .. " " .. slot
			end
		end
	end
	for _, itemID in ipairs(LURES) do
		-- (a lure above the character's skill is not usable)
		if slots[itemID] and not failedLures[itemID] and (not C_Item.IsUsableItem or C_Item.IsUsableItem(itemID)) then
			return slots[itemID], itemID
		end
	end
end

-- Just before each click (the double click's or the key's): the lure, else Fishing.
-- (decided on the release: the button acts then, useOnKeyDown being off)
local function PreClick(self, _, down)
	if down then
		pressed = true
		return
	end
	local fresh = pressed or mouseArmed
	pressed, mouseArmed = false, false
	if InCombatLockdown() then return end
	if not fresh and GetTime() - lineBackAt < REEL_TAIL then
		self:SetAttribute("type", nil) -- (the reeling key let go: nothing this time)
		return
	end
	local lure, lureID = LureToApply()
	if lure then
		lureAt, pendingLure = GetTime(), lureID
		self:SetAttribute("type", "item")
		self:SetAttribute("item", lure)
		self:SetAttribute("target-slot", POLE_SLOT)
	else
		self:SetAttribute("type", "spell")
		self:SetAttribute("spell", FishingName())
		self:SetAttribute("target-slot", nil)
	end
end

-- While the line is out the fishing keys reel in; when it comes back they cast again.
local function ReelKeys(on)
	on = on and true or false
	if on == keysReeling or InCombatLockdown() then return end
	keysReeling = on
	ClearOverrideBindings(keyOwner)
	if not on then return end
	for _, key in ipairs({GetBindingKey(KEY_ACTION)}) do
		SetOverrideBinding(keyOwner, true, key, INTERACT)
	end
end

local function Unbind()
	if not bound then return end
	bound = false
	if not F:InCombat() then ClearOverrideBindings(button) end
end

local function OnMouseDown(_, mouse)
	if mouse ~= "RightButton" or not settings.fishing or F:InCombat() then return end
	local now = GetTime()
	local double = now - lastDown <= DOUBLE
	lastDown = now
	if not double or not PoleEquipped() or not OnWorld() then return end
	if LineOut() then
		-- the line is out: this press reels in
		lastDown = 0
		SetOverrideBinding(button, true, "BUTTON2", INTERACT)
		bound = true
		return
	end
	if Busy() or not FishingName() then return end
	lastDown = 0
	SetOverrideBindingClick(button, true, "BUTTON2", button:GetName(), "LeftButton")
	bound, mouseArmed = true, true
end

local function OnMouseUp(_, mouse)
	if mouse ~= "RightButton" or not bound then return end
	-- (the next frame: this release still goes to the binding)
	C_Timer.After(0, Unbind)
end

--[[ The line coming back and the fishing sound ]]--

-- The game doesn't tell addons when a fish bites (the bobber's splash is the object's own
-- animation and sound), and the cast bar already shows the line's time. So: a short notice
-- "The line came back" when it came back on its own, without a fish; and the splash made easy
-- to hear while the line is out (master, music, ambience and effects at the volumes chosen in
-- the options, sound also with the game in the background: the effects play at effects x
-- master, so both at 100% is the loudest the game goes), the player's volumes back a few
-- seconds after the line, unless another one went out.

local NOTICE_POSITION = "ForeverUIFishingLine" -- (the key of the banner before: places kept)
local NOTICE_POINT = {"CENTER", 0, -160}
local NOTICE_SHOWN = 3 -- seconds the notice stays
local RESTORE_AFTER = 4 -- seconds after the line before the volumes come back

local SOUND_OWNER = "fishing" -- (its holds in CVars:Hold)

local notice, noticeText
local lineEndAt -- when the line out comes back on its own (GetTime() seconds)
local restoreTimer
local soundHeld = false -- the volumes are held now

-- cvar -> the value while fishing (the volumes from the options)
local function Targets()
	return {
		Sound_MasterVolume = settings.fishingMaster,
		Sound_MusicVolume = settings.fishingMusic,
		Sound_AmbienceVolume = settings.fishingAmbience,
		Sound_SFXVolume = settings.fishingEffects,
		Sound_EnableSFX = 1,
		Sound_EnableSoundWhenGameIsInBG = 1,
	}
end

local function ReadCVar(name)
	local ok, value = pcall(GetCVar, name)
	if ok and value ~= nil then return tonumber(value) end
end

-- The volumes are held (CVars:Hold, Hub/CVars.lua): the player's values come back when the
-- line is in and at every logout (a /reload with the line out holds them again after it), and
-- a value the player changes meanwhile is the one given back.
local function SoundUp()
	if restoreTimer then
		restoreTimer:Cancel()
		restoreTimer = nil
	end
	if not settings.fishingSound or ReadCVar("Sound_EnableAllSound") == 0 then return end
	for name, value in pairs(Targets()) do
		ns.CVars:Hold(SOUND_OWNER, name, value)
	end
	soundHeld = true
end

-- The game stops the music track at volume 0 and doesn't start it again when the volume comes
-- back (only at the zone's next music cue, minutes later): music off and on, as the game's
-- own options do, starts the zone's music again. (the next frame: in the same one the game
-- may not notice the change)
local function RestartMusic()
	if ReadCVar("Sound_EnableMusic") ~= 1 or ReadCVar("Sound_EnableAllSound") == 0 then return end
	pcall(SetCVar, "Sound_EnableMusic", 0)
	C_Timer.After(0, function()
		pcall(SetCVar, "Sound_EnableMusic", 1)
	end)
end

-- The player's values back, except where they changed one meanwhile (CVars:Release).
local function SoundBack()
	if restoreTimer then
		restoreTimer:Cancel()
		restoreTimer = nil
	end
	if not soundHeld then return end
	soundHeld = false
	local before = ReadCVar("Sound_MusicVolume")
	ns.CVars:Release(SOUND_OWNER)
	-- (music given back from silence: its track had stopped)
	local after = ReadCVar("Sound_MusicVolume")
	if before and after and before < 0.01 and after > 0 then RestartMusic() end
end

local function SoundBackLater()
	if not soundHeld then return end
	if restoreTimer then restoreTimer:Cancel() end
	restoreTimer = C_Timer.NewTimer(RESTORE_AFTER, function()
		restoreTimer = nil
		if not LineOut() then SoundBack() end
	end)
end

-- The options: a volume moved, or the whole thing off, while the line is out.
function ns.FishingSoundRefresh()
	if not settings.fishingSound then
		SoundBack()
	elseif LineOut() then
		SoundUp()
	end
end

local function BuildNotice()
	if notice then return end
	local T = F.Theme
	notice = CreateFrame("Frame", NOTICE_POSITION, UIParent)
	notice:SetSize(220, T.size.control + T.space.sm)
	notice:SetFrameStrata("MEDIUM")
	notice:SetClampedToScreen(true)
	notice:SetMovable(true)
	if not F.ApplyPoint(settings.positions, NOTICE_POSITION, notice) then
		notice:SetPoint(NOTICE_POINT[1], UIParent, NOTICE_POINT[1], NOTICE_POINT[2], NOTICE_POINT[3])
	end
	T.Skin.Box(notice, "card")
	T.Skin.Shadow(notice)
	noticeText = F.UI.Label(notice, F.L.FISHING_LINE_BACK, "Body")
	noticeText:SetPoint("CENTER")
	noticeText:SetTextColor(T.RGBA("title"))
	notice:Hide()
	if F.HUD then
		F.HUD:Register(notice, {key = NOTICE_POSITION, label = F.L.FISHING_LINE_BACK,
			options = {page = "merchant", paths = {"automation.fishingLine", "automation.fishingSound",
				"automation.fishingMaster", "automation.fishingMusic", "automation.fishingAmbience",
				"automation.fishingEffects"}},
			save = function(self) F.SavePoint(settings.positions, NOTICE_POSITION, self) end,
			reset = function()
				settings.positions[NOTICE_POSITION] = nil
				notice:ClearAllPoints()
				notice:SetPoint(NOTICE_POINT[1], UIParent, NOTICE_POINT[1], NOTICE_POINT[2], NOTICE_POINT[3])
			end,
			shown = function() return settings.fishingLine end})
	end
end

--[[ The counter ]]--

-- A small panel while fishing: the session's catches, casts and catches per hour; its tooltip
-- lists what came out, then what this character has fished in the zone. It shows at a cast and
-- hides COUNTER_IDLE seconds after the last cast or catch. A catch is a loot window the game
-- marks as fishing loot (IsFishingLoot, as its own loot window tells), pools included. The
-- session starts again after SESSION_GAP seconds without fishing, or from a right-click on the
-- panel (or the options); the time of the rate is the time spent fishing: the gaps up to
-- ACTIVE_GAP between casts and catches, not the pauses. Nothing runs between those events.

local COUNTER_KEY = "ForeverUIFishingCounter"
local COUNTER_POINT = {"LEFT", "CENTER", 140, -160} -- (right of the notice)
local COUNTER_IDLE = 180
local SESSION_GAP = 30 * 60
local ACTIVE_GAP = 60
local RATE_AFTER = 60 -- seconds of fishing before the rate shows
local LIST_ROWS = 10 -- items per list of the tooltip
-- the HUD's box (as the performance and experience lines): surface, soft gold rim, brighter under the mouse
local HUD_STYLE = {normal = {"surface", "rimSoft"}, hover = {"surface", "rim"}}
local GetItemIcon = C_Item and C_Item.GetItemIconByID or GetItemIcon

local counter, counterTitle, counterLine
local hideTimer
local log -- this character's: {session = {casts, catches, time, last, items}, zones = {name -> {catches, items}}}
local lootCounted = false -- this loot window was counted
local itemNames = {} -- itemID -> its name from the loot window, until the game has the item

local function NewSession()
	return {casts = 0, catches = 0, time = 0, items = {}}
end

local function Zone()
	return F.ReadableText(GetRealZoneText()) or "?"
end

-- A cast or a catch: the session goes on (or starts again after a long pause) and counts the
-- time since the one before when it was short.
local function Activity()
	local session = log.session
	local now = time()
	if session.last and now - session.last > SESSION_GAP then
		session = NewSession()
		log.session = session
	end
	if session.last and now - session.last <= ACTIVE_GAP then
		session.time = session.time + (now - session.last)
	end
	session.last = now
	return session
end

local function PerHour(session)
	if session.time < RATE_AFTER then return nil end
	return session.catches / session.time * 3600
end

local function TooltipPair(label, value, labelToken)
	local T = F.Theme
	local r, g, b = T.RGBA(labelToken or "text")
	local vr, vg, vb = T.RGBA("text")
	GameTooltip:AddDoubleLine(label, value, r, g, b, vr, vg, vb)
end

local function TooltipNote(text)
	local r, g, b = F.Theme.RGBA("textMuted")
	GameTooltip:AddLine(text, r, g, b, true)
end

-- An item's line: its icon and name in its quality's color (the item's own), and how many.
local function AddItems(items)
	local list = {}
	for id, count in pairs(items) do list[#list + 1] = {id, count} end
	table.sort(list, function(a, b)
		if a[2] ~= b[2] then return a[2] > b[2] end
		return a[1] < b[1]
	end)
	if #list == 0 then
		TooltipNote(F.L.FISHING_COUNTER_NOTHING)
		return
	end
	local vr, vg, vb = F.Theme.RGBA("text")
	for i = 1, math.min(#list, LIST_ROWS) do
		local id, count = list[i][1], list[i][2]
		local name, _, quality = C_Item.GetItemInfo(id)
		name = F.ReadableText(name) or itemNames[id]
		if not name then
			if C_Item.RequestLoadItemDataByID then C_Item.RequestLoadItemDataByID(id) end
			name = "#" .. id
		end
		local icon = GetItemIcon and GetItemIcon(id)
		local color = F.ReadableNumber(quality) and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
		local r, g, b = vr, vg, vb
		if color then r, g, b = color.r, color.g, color.b end
		GameTooltip:AddDoubleLine((icon and ("|T%s:0|t "):format(icon) or "") .. name, "x" .. count, r, g, b, vr, vg, vb)
	end
	if #list > LIST_ROWS then TooltipNote(F.L.FISHING_COUNTER_MORE:format(#list - LIST_ROWS)) end
end

local function CounterTooltip(self)
	local T, L = F.Theme, F.L
	local session = log.session
	GameTooltip:SetOwner(self, "ANCHOR_TOP")
	GameTooltip:SetText(L.SEC_FISHING, T.RGBA("title"))
	TooltipPair(L.FISHING_COUNTER_SESSION, "", "title")
	TooltipPair(L.FISHING_COUNTER_CATCHES, session.catches)
	TooltipPair(L.FISHING_COUNTER_CASTS, session.casts)
	local rate = PerHour(session)
	TooltipPair(L.FISHING_COUNTER_RATE, rate and ("%.0f"):format(rate) or "-")
	TooltipPair(L.FISHING_COUNTER_TIME, ("%d min"):format(math.floor(session.time / 60)))
	AddItems(session.items)
	local zone = Zone()
	local place = log.zones[zone]
	GameTooltip:AddLine(" ")
	TooltipPair(L.FISHING_COUNTER_ZONE:format(zone), "", "title")
	TooltipPair(L.FISHING_COUNTER_CATCHES, place and place.catches or 0)
	AddItems(place and place.items or {})
	GameTooltip:AddLine(" ")
	TooltipNote(L.FISHING_COUNTER_HINT)
	GameTooltip:Show()
end

local function UpdateCounter()
	if not counter then return end
	local T = F.Theme
	local session = log.session
	local rate = PerHour(session)
	counterLine:SetText(F.L.FISHING_COUNTER_LINE:format(session.catches, session.casts, rate and ("%.0f"):format(rate) or "-"))
	local text = math.max(counterTitle:GetStringWidth(), counterLine:GetStringWidth())
	counter:SetWidth(math.ceil(T.space.sm * 2 + T.size.control + T.space.sm + text))
	if GameTooltip:IsOwned(counter) then CounterTooltip(counter) end
end

local function CounterDefaultPoint()
	counter:ClearAllPoints()
	counter:SetPoint(COUNTER_POINT[1], UIParent, COUNTER_POINT[2], COUNTER_POINT[3], COUNTER_POINT[4])
end

local function BuildCounter()
	if counter then return end
	local T = F.Theme
	local Skin = T.Skin
	counter = CreateFrame("Frame", COUNTER_KEY, UIParent)
	counter:SetFrameStrata("MEDIUM")
	counter:SetClampedToScreen(true)
	counter:SetMovable(true)
	counter:EnableMouse(true)
	counter:RegisterForDrag("LeftButton")
	counter:SetSize(T.size.field, T.size.control + T.space.sm * 2)
	Skin.Box(counter, "card")
	counter.fuiStyle = HUD_STYLE
	Skin.SetState(counter, "normal")
	-- (the Fishing spell's own icon: a spell icon, as everywhere)
	local icon = counter:CreateTexture(nil, "ARTWORK")
	icon:SetSize(T.size.control, T.size.control)
	icon:SetPoint("LEFT", T.space.sm, 0)
	icon:SetTexture(C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(FISHING) or 136245)
	icon:SetTexCoord(Skin.CROP, 1 - Skin.CROP, Skin.CROP, 1 - Skin.CROP)
	Skin.IconBox(counter, icon)
	counterTitle = T.Text(counter, "SmallText")
	counterTitle:SetPoint("TOPLEFT", icon, "TOPRIGHT", T.space.sm, 0)
	counterTitle:SetTextColor(T.RGBA("title"))
	counterTitle:SetText(F.L.SEC_FISHING)
	counterLine = T.Text(counter, "Number")
	counterLine:SetPoint("BOTTOMLEFT", icon, "BOTTOMRIGHT", T.space.sm, 0)
	if not F.ApplyPoint(settings.positions, COUNTER_KEY, counter) then CounterDefaultPoint() end
	counter:SetScript("OnDragStart", function(self)
		GameTooltip_Hide()
		self:StartMoving()
	end)
	counter:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		self:SetUserPlaced(false)
		F.SavePoint(settings.positions, COUNTER_KEY, self)
	end)
	counter:SetScript("OnMouseUp", function(_, mouse)
		if mouse == "RightButton" then Fishing:ResetSession() end
	end)
	counter:SetScript("OnEnter", function(self)
		Skin.SetState(self, "hover")
		CounterTooltip(self)
	end)
	counter:SetScript("OnLeave", function(self)
		Skin.SetState(self, "normal")
		GameTooltip_Hide()
	end)
	counter:Hide()
	UpdateCounter()
	if F.HUD then
		F.HUD:Register(counter, {key = COUNTER_KEY, label = F.L.OPT_FISHING_COUNTER,
			options = {page = "merchant", paths = {"automation.fishingCounter"}},
			save = function(self) F.SavePoint(settings.positions, COUNTER_KEY, self) end,
			reset = function()
				settings.positions[COUNTER_KEY] = nil
				CounterDefaultPoint()
			end,
			shown = function() return settings.fishingCounter end})
	end
end

-- Shown at a cast or a catch; hidden a while after the last one.
local function ShowCounter()
	if not settings.fishingCounter then return end
	BuildCounter()
	UpdateCounter()
	counter:Show()
	if hideTimer then hideTimer:Cancel() end
	hideTimer = C_Timer.NewTimer(COUNTER_IDLE, function()
		hideTimer = nil
		if counter and not LineOut() then counter:Hide() end
	end)
end

local function CountCast()
	if not settings.fishingCounter then return end
	local session = Activity()
	session.casts = session.casts + 1
	ShowCounter()
end

-- A loot window from the water: one catch, and what it holds (counted once: LOOT_READY and
-- LOOT_OPENED both come, LOOT_READY sometimes twice).
local function CountCatch()
	if lootCounted or not settings.fishingCounter or not (IsFishingLoot and IsFishingLoot()) then return end
	lootCounted = true
	local session = Activity()
	session.catches = session.catches + 1
	local zone = Zone()
	local place = log.zones[zone]
	if not place then
		place = {catches = 0, items = {}}
		log.zones[zone] = place
	end
	place.catches = place.catches + 1
	for slot = 1, F.ReadableNumber(GetNumLootItems()) or 0 do
		local link = F.ReadableText(GetLootSlotLink(slot))
		local id = link and tonumber(link:match("item:(%d+)"))
		if id then
			local _, name, quantity = GetLootSlotInfo(slot)
			quantity = math.max(F.ReadableNumber(quantity) or 1, 1)
			itemNames[id] = F.ReadableText(name) or itemNames[id]
			session.items[id] = (session.items[id] or 0) + quantity
			place.items[id] = (place.items[id] or 0) + quantity
		end
	end
	ShowCounter()
end

function Fishing:ResetSession()
	if not log then return end
	log.session = NewSession()
	UpdateCounter()
	ns:Print(F.L.FISHING_COUNTER_RESET_DONE)
end

-- The option switched on or off.
function Fishing:RefreshCounter()
	if settings.fishingCounter then
		BuildCounter() -- (made now: it moves in Edit Mode before the first cast)
	elseif counter then
		if hideTimer then hideTimer:Cancel() end
		hideTimer = nil
		counter:Hide()
	end
end

local function LineStarted()
	local _, _, _, _, endMs = UnitChannelInfo("player")
	endMs = F.ReadableNumber(endMs)
	lineEndAt = endMs and endMs / 1000 or GetTime() + 20
	if notice then notice:Hide() end
	SoundUp()
	CountCast()
end

local function LineEnded()
	SoundBackLater()
	local ranOut = lineEndAt and GetTime() >= lineEndAt - 0.3
	lineEndAt = nil
	if not ranOut then return end
	-- (no fish: it came back on its own)
	if settings.fishingSound then F.Theme.Play("notice") end
	if not settings.fishingLine then return end
	BuildNotice()
	notice:Show()
	C_Timer.After(NOTICE_SHOWN, function()
		if not lineEndAt then notice:Hide() end
	end)
end

function Fishing:OnInitialize()
	settings = ns.db.automation
end

function Fishing:OnLogin()
	-- the counter's data (a table of this session only while the character's key is unknown)
	log = F:CharData(ns.db.fishingLog) or {}
	log.session = log.session or NewSession()
	log.zones = log.zones or {}
	button = CreateFrame("Button", "ForeverUIFishing", UIParent, "SecureActionButtonTemplate")
	button:SetAttribute("type", "spell")
	-- acts as the key or the button comes up, whatever "cast on key down" says: the decision
	-- of PreClick is taken once
	button:SetAttribute("useOnKeyDown", false)
	-- (the press too, only to tell a new press from the reeling key's release: PreClick)
	button:RegisterForClicks("AnyUp", "AnyDown")
	button:SetScript("PreClick", PreClick)
	keyOwner = CreateFrame("Frame")
	F:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_START", function()
		local out = LineOut()
		ReelKeys(out)
		if out then LineStarted() end
	end, "player")
	F:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_STOP", function()
		if keysReeling then lineBackAt = GetTime() end
		ReelKeys(false)
		LineEnded()
	end, "player")
	-- (volumes an older version kept, ns.db.fishingVolumes: cvar -> {the player's, ours}: given
	-- back at login by CVars:Hold where the client still has ours)
	local old = ns.db.fishingVolumes
	if type(old) == "table" then
		for name, entry in pairs(old) do
			if type(entry) == "table" then ns.CVars:Leftover(name, entry[1], entry[2]) end
		end
	end
	ns.db.fishingVolumes = nil
	-- after a /reload with the line still out, the volumes given back at the logout go up again
	if LineOut() then SoundUp() end
	-- (made now: it moves in Edit Mode before the first line)
	if settings.fishingLine then BuildNotice() end
	if settings.fishingCounter then BuildCounter() end
	ns:RegisterEvent("LOOT_READY", CountCatch)
	ns:RegisterEvent("LOOT_OPENED", CountCatch)
	ns:RegisterEvent("LOOT_CLOSED", function() lootCounted = false end)
	-- (a line that came back during combat: the keys cast again after it)
	ns:RegisterEvent("PLAYER_REGEN_ENABLED", function() ReelKeys(LineOut()) end)
	ns:RegisterEvent("GLOBAL_MOUSE_DOWN", OnMouseDown)
	ns:RegisterEvent("GLOBAL_MOUSE_UP", OnMouseUp)
	ns:RegisterEvent("SKILL_LINES_CHANGED", function() wipe(failedLures) end)
	-- (just before combat locks the bindings: InCombatLockdown is still false here)
	ns:RegisterEvent("PLAYER_REGEN_DISABLED", function()
		if bound then
			bound = false
			ClearOverrideBindings(button)
		end
		ReelKeys(false)
	end)
end
