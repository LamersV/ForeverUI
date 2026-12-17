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

local notice, noticeText
local lineEndAt -- when the line out comes back on its own (GetTime() seconds)
local restoreTimer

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

local function Same(a, b)
	return a ~= nil and b ~= nil and math.abs(a - b) < 0.005
end

-- ns.db.fishingVolumes: cvar -> {the player's value, ours}, while ours is on. Kept in the
-- saved data: a crash while fishing still gives them back (a /reload or a logout gives them
-- back at PLAYER_LOGOUT). A variable chosen in our options (CVars.lua: sound in the background)
-- is left alone: its hook would take our value for the player's choice.
local function SoundUp()
	if restoreTimer then
		restoreTimer:Cancel()
		restoreTimer = nil
	end
	if not settings.fishingSound or ReadCVar("Sound_EnableAllSound") == 0 then return end
	local volumes = ns.db.fishingVolumes or {}
	local cvars = ns.CVars
	for name, value in pairs(Targets()) do
		local current = ReadCVar(name)
		local entry = volumes[name]
		if current and not Same(current, value) and not (cvars and cvars:IsManaged(name)) then
			-- (a value the player changed meanwhile is the new one to give back)
			if not entry or not Same(current, entry[2]) then
				entry = {current, value}
				volumes[name] = entry
			end
			entry[2] = value
			pcall(SetCVar, name, value)
		end
	end
	ns.db.fishingVolumes = next(volumes) and volumes or nil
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

-- The player's values back, except where they changed one meanwhile. (leaving: the logout,
-- with no next frame for the music to start again: it would stay off)
local function SoundBack(leaving)
	if restoreTimer then
		restoreTimer:Cancel()
		restoreTimer = nil
	end
	local volumes = ns.db.fishingVolumes
	if not volumes then return end
	ns.db.fishingVolumes = nil
	local music = false
	for name, entry in pairs(volumes) do
		if Same(ReadCVar(name), entry[2]) then
			pcall(SetCVar, name, entry[1])
			-- (music given back from silence: its track had stopped)
			if name == "Sound_MusicVolume" and entry[2] < 0.01 and entry[1] > 0 then music = true end
		end
	end
	if music and not leaving then RestartMusic() end
end

local function SoundBackLater()
	if not ns.db.fishingVolumes then return end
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

local function LineStarted()
	local _, _, _, _, endMs = UnitChannelInfo("player")
	endMs = F.ReadableNumber(endMs)
	lineEndAt = endMs and endMs / 1000 or GetTime() + 20
	if notice then notice:Hide() end
	SoundUp()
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
	-- volumes left up by a crash while fishing; after a /reload with the line still out, the
	-- volumes given back at the logout go up again for the rest of it
	if LineOut() then SoundUp() else SoundBack() end
	-- (given back at the logout too: with the addon turned off afterwards they would stay ours)
	ns:RegisterEvent("PLAYER_LOGOUT", function() SoundBack(true) end)
	-- (made now: it moves in Edit Mode before the first line)
	if settings.fishingLine then BuildNotice() end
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
