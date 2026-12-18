--[[
	Action bars: the mana cost of each spell, in blue, on the action buttons, and the
	auto-attack flash on macros that show Attack, Shoot (wand, bow, gun), Throw or Auto Shot.

	Only text and one texture are added to Blizzard's secure buttons (no hooks, no
	attributes, no field written on a button), so nothing taints them. Events are coalesced
	into one pass on the next frame, when Blizzard has already updated each button's action slot.

	Attack flash (what the game does, Blizzard_ActionBar Shared/ActionButton.lua, read from this
	client): on PLAYER_ENTER_COMBAT (auto-attack on; not "in combat", that is
	PLAYER_REGEN_DISABLED) every button whose slot passes C_ActionBar.IsAttackAction starts its
	red Flash texture (atlas UI-HUD-ActionBar-IconFrame-Flash), shown and hidden every
	ATTACK_BUTTON_FLASH_TIME (0.4 s) by its OnUpdate; PLAYER_LEAVE_COMBAT stops it. But its
	UpdateFlash (on every aura, flag or pet change) keeps it only while IsAttackAction AND
	IsCurrentAction, and a macro with "#showtooltip Ataque" does not seem to be the current
	action (it stays unchecked in game, 27/11): the game's flash on it dies at once, so only
	that pair counts as "the game flashes it" (/foui flash shows both). GetActionInfo resolves the macro
	("macro", spellID, "spell": the spell its #showtooltip shows; with only the macro index, its
	text is read), so a macro showing Attack (6603) gets our copy of the flash:
	our own texture with the game's atlas, on the game's Flash rect, blinking with an animation
	group (no OnUpdate). The game's Flash is not used: its own UpdateFlash hides it again on
	every aura or pet change. Nothing runs while not auto-attacking.

	Auto-repeat (the same file): START_AUTOREPEAT_SPELL starts the flash of every button whose
	slot passes C_ActionBar.IsAutoRepeatAction (Auto Shot, a wand's Shoot...),
	STOP_AUTOREPEAT_SPELL stops it unless the button is also an attack. Same for our macros:
	a macro whose spell passes C_Spell.IsAutoRepeatSpell (documented in this client's
	SpellDocumentation, with IsAutoAttackSpell) flashes while auto-repeat is on. The game
	names no spell in the event, so every auto-repeat macro flashes (one is used at a time).
--]]

local _, F = ...
local ns = F.Hub
local L = ns.L

F.AddStrings({
	-- action bars
	CMD_FLASH = "Action bars: why each macro flashes or not (run it while attacking)",
	FLASH_NO_MACROS = "No macro on the action bars.",
}, {
	CMD_FLASH = "Barras de ações: por que cada macro pisca ou não (rode atacando)",
	FLASH_NO_MACROS = "Nenhuma macro nas barras de ações.",
})

local ActionBars = ns:NewModule("ActionBars")

local IsSecret = F.IsSecret
local GetActionInfo, GetMacroSpell = GetActionInfo, GetMacroSpell
local GetPowerCost = C_Spell and C_Spell.GetSpellPowerCost or GetSpellPowerCost
local MANA = Enum and Enum.PowerType and Enum.PowerType.Mana or 0
-- (all in this client's API documentation; missing on another client: the spell lists below,
-- a flash on every such macro, no state after a /reload until the next event)
local C_ActionBar, C_Spell = C_ActionBar or {}, C_Spell or {}
local IsAttackAction, IsAutoRepeatAction = C_ActionBar.IsAttackAction, C_ActionBar.IsAutoRepeatAction
local HasAction, IsCurrentAction = C_ActionBar.HasAction, C_ActionBar.IsCurrentAction
local IsCurrentSpell, GetSpellName = C_Spell.IsCurrentSpell, C_Spell.GetSpellName
local IsAutoAttackSpell, IsAutoRepeatSpell = C_Spell.IsAutoAttackSpell, C_Spell.IsAutoRepeatSpell
local AUTO_ATTACK = 6603 -- "Attack" / "Ataque"
-- Auto Shot, Shoot (wand), Shoot (bow / gun / crossbow), Throw
local AUTO_REPEAT = {[75] = true, [5019] = true, [3018] = true, [2764] = true}
local FLASH_ATLAS = "UI-HUD-ActionBar-IconFrame-Flash"

local BARS = {"ActionButton", "MultiBarBottomLeftButton", "MultiBarBottomRightButton",
	"MultiBarRightButton", "MultiBarLeftButton", "MultiBar5Button", "MultiBar6Button", "MultiBar7Button"}

local buttons = {} -- every action button found
local labels = {} -- button -> cost font string (created when first needed)
local macroButtons = {} -- buttons showing a macro: their spell changes with modifiers and target
local flashes = setmetatable({}, {__mode = "k"}) -- button -> {texture, blink} (when first needed)
local attacking = false -- auto-attack on (PLAYER_ENTER_COMBAT / PLAYER_LEAVE_COMBAT)
local repeating = false -- auto-repeat on (START_AUTOREPEAT_SPELL / STOP_AUTOREPEAT_SPELL)
local settings

local function ActionSlot(button)
	local slot = button.action
	if not slot or IsSecret(slot) then
		slot = button:GetAttribute("action")
	end
	return type(slot) == "number" and slot or nil
end

-- spellID, isMacro, macro index (when the game gives one)
local function SpellOf(slot)
	local actionType, id, subType = GetActionInfo(slot)
	if actionType == "spell" then
		return id, false
	elseif actionType == "macro" then
		-- newer clients give the macro's spell directly; older ones the macro index
		if subType == "spell" then
			return id, true
		end
		return id and GetMacroSpell(id), true, id
	end
end

-- Mana cost by spell: the game's answer is a new table each time, so it is read once per
-- spell until level or talents change. Costs that depend on an aura are always read again.
local costCache = {} -- spellID -> cost, or false for none

local function ReadManaCost(spellID)
	local costs = GetPowerCost(spellID)
	if not costs or IsSecret(costs) then return nil, false end
	local cacheable = true
	local found
	for _, info in ipairs(costs) do
		local cost = info.cost
		local needsAura = info.requiredAuraID and info.requiredAuraID ~= 0
		if needsAura then
			cacheable = false
		end
		if not found and info.type == MANA and cost and not IsSecret(cost) and cost > 0
			and (not needsAura or info.hasRequiredAura) then
			found = cost
		end
	end
	return found, cacheable
end

local function ManaCost(spellID)
	if not spellID or IsSecret(spellID) or not GetPowerCost then return end
	local cached = costCache[spellID]
	if cached ~= nil then
		return cached or nil
	end
	local cost, cacheable = ReadManaCost(spellID)
	if cacheable then
		costCache[spellID] = cost or false
	end
	return cost
end

--[[ Attack flash ]]--

local function FlashOn()
	return (attacking or repeating) and settings.attackFlash
end

-- A readable true from the game's test (a secret or missing answer counts as no).
local function Says(test, ...)
	if not test then return false end
	local yes = test(...)
	return not IsSecret(yes) and yes == true
end

-- The game's flash rect and atlas (the small bars resize it), blinking like the game's: on for
-- ATTACK_BUTTON_FLASH_TIME, off for as long, from the moment it starts.
local function NewFlash(button)
	local native = button.Flash
	local isTexture = type(native) == "table" and type(native.GetObjectType) == "function"
		and native:GetObjectType() == "Texture"
	local atlas = isTexture and type(native.GetAtlas) == "function" and native:GetAtlas()
	local texture = button:CreateTexture(nil, "ARTWORK", nil, 2) -- (the game's: ARTWORK 1)
	texture:SetAtlas(type(atlas) == "string" and atlas ~= "" and atlas or FLASH_ATLAS)
	texture:SetAllPoints(isTexture and native or button)
	texture:Hide()

	local time = tonumber(ATTACK_BUTTON_FLASH_TIME) or 0.4
	local blink = texture:CreateAnimationGroup()
	blink:SetLooping("REPEAT")
	for order, alpha in ipairs({1, 0}) do
		local step = blink:CreateAnimation("Alpha")
		step:SetFromAlpha(alpha)
		step:SetToAlpha(alpha)
		step:SetDuration(time)
		step:SetOrder(order)
	end
	local flash = {texture = texture, blink = blink}
	flashes[button] = flash
	return flash
end

local function SetFlash(button, on)
	local flash = flashes[button]
	if on then
		flash = flash or NewFlash(button)
		if not flash.texture:IsShown() then
			flash.texture:Show()
			flash.blink:Play()
		end
	elseif flash and flash.texture:IsShown() then
		flash.blink:Stop()
		flash.texture:Hide()
	end
end

-- The macro's own text, when the game gives no spell for it ("macro", macro index, not
-- "spell"): its "#showtooltip" / "#show" line names Attack (any option of a [condition] list).
local showsAttack = {} -- macro index -> true / false, until UPDATE_MACROS
local function IsAttackName(name)
	name = strtrim(name):lower()
	if name == "" then return false end
	local own = GetSpellName and GetSpellName(AUTO_ATTACK)
	if type(own) == "string" and not IsSecret(own) and name == own:lower() then return true end
	return name == "attack" or name == "ataque"
end
local function MacroTextShowsAttack(index)
	if type(index) ~= "number" or IsSecret(index) or index <= 0 then return false end
	local known = showsAttack[index]
	if known ~= nil then return known end
	local _, _, body = GetMacroInfo(index)
	local yes = false
	if type(body) == "string" and not IsSecret(body) then
		for line in body:gmatch("[^\r\n]+") do
			local rest = line:match("^%s*#show%a*%s+(.+)$")
			if rest then
				for option in (rest .. ";"):gmatch("([^;]*);") do
					if IsAttackName((option:gsub("%b[]", ""))) then
						yes = true
					end
				end
			end
		end
	end
	showsAttack[index] = yes
	return yes
end

-- The game keeps a button flashing only while (IsAttackAction and IsCurrentAction) or
-- IsAutoRepeatAction (UpdateFlash, run again on every aura and pet change). IsAttackAction
-- can say yes for an Attack macro with IsCurrentAction no: the game then starts the flash on
-- PLAYER_ENTER_COMBAT and puts it out at the next UpdateFlash. Only a lasting flash counts.
local function GameFlashesAttack(slot)
	return Says(IsAttackAction, slot) and Says(IsCurrentAction, slot)
end

-- A macro showing Attack while auto-attacking, or an auto-repeat spell while auto-repeating,
-- that the game does not flash itself.
local function ShouldFlash(slot, spellID, isMacro, macroIndex)
	if not isMacro then return false end
	if IsSecret(spellID) then spellID = nil end
	if attacking and ((spellID and (spellID == AUTO_ATTACK or Says(IsAutoAttackSpell, spellID)))
		or (not spellID and MacroTextShowsAttack(macroIndex))) then
		return not GameFlashesAttack(slot)
	end
	if repeating and spellID and (AUTO_REPEAT[spellID] or Says(IsAutoRepeatSpell, spellID)) then
		return not Says(IsAutoRepeatAction, slot)
	end
	return false
end

local function StopAllFlashes()
	for button in pairs(flashes) do
		SetFlash(button, false)
	end
end

--[[ Buttons ]]--

local function UpdateButton(button, slot)
	slot = slot or ActionSlot(button)
	local spellID, isMacro, macroIndex
	if slot then
		spellID, isMacro, macroIndex = SpellOf(slot)
	end
	macroButtons[button] = isMacro or nil
	if FlashOn() or flashes[button] then
		SetFlash(button, FlashOn() and slot and ShouldFlash(slot, spellID, isMacro, macroIndex))
	end

	local cost = settings.manaCost and ManaCost(spellID)
	local label = labels[button]
	if cost then
		if not label then
			-- bottom left (the key binding takes the top right: the two ran together), 13, a
			-- light mana blue on a dark tag
			label = button:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
			F.Theme.IconTextFixed(label, 13)
			label:SetTextColor(0.5, 0.78, 1)
			label.tag = F.Theme.IconTag(label)
			labels[button] = label
		end
		-- a macro's name takes the bottom strip (the game's Name, BOTTOM 0, 2): the cost goes up
		-- to the middle of the left side then
		local name = button.Name
		local text = name and name:IsShown() and name:GetText()
		local raised = type(text) == "string" and not F.IsSecret(text) and text ~= ""
		if label.raised ~= raised then
			label.raised = raised
			label:ClearAllPoints()
			if raised then
				label:SetPoint("LEFT", 3, 0)
			else
				label:SetPoint("BOTTOMLEFT", 3, 3)
			end
		end
		if label.cost ~= cost then
			label.cost = cost
			label:SetText(cost)
		end
		label:Show()
		label.tag:Show()
	elseif label then
		label:Hide()
		label.tag:Hide()
	end
end

local function UpdateAll()
	for i = 1, #buttons do
		UpdateButton(buttons[i])
	end
end

-- Slots named by ACTIONBAR_SLOT_CHANGED this frame: only the buttons showing them are redone.
local changedSlots = {}
local function UpdateSlots()
	for i = 1, #buttons do
		local button = buttons[i]
		local slot = ActionSlot(button)
		if slot and changedSlots[slot] then
			UpdateButton(button, slot)
		end
	end
	wipe(changedSlots)
end

local function UpdateMacros()
	for button in pairs(macroButtons) do
		UpdateButton(button)
	end
end

function ActionBars:Refresh()
	UpdateAll()
end

function ActionBars:OnInitialize()
	settings = ns.db.actionbars
end

function ActionBars:OnLogin()
	for _, prefix in ipairs(BARS) do
		for i = 1, 12 do
			local button = _G[prefix .. i]
			if button then
				buttons[#buttons + 1] = button
			end
		end
	end
	if #buttons == 0 then return end

	-- (nothing to do with the mana cost off and no auto-attack)
	local function Busy()
		return settings.manaCost or next(labels) or FlashOn()
	end
	local function All()
		if Busy() then
			ns:Defer("actionbars", UpdateAll)
		end
	end
	local function Macros()
		if (settings.manaCost or FlashOn()) and next(macroButtons) then
			ns:Defer("actionbarsMacros", UpdateMacros)
		end
	end

	-- auto-attack: the game's own state, for a /reload while attacking (zoning stops it)
	local function ReadAttacking()
		return Says(IsCurrentSpell, AUTO_ATTACK)
	end
	-- auto-repeat: the game has no "is repeating" question, only per slot; seen when the
	-- spell itself (not only a macro) is on a bar
	local function ReadRepeating()
		for i = 1, #buttons do
			local slot = ActionSlot(buttons[i])
			if slot and Says(HasAction, slot) and Says(IsAutoRepeatAction, slot) then
				return true
			end
		end
		return false
	end
	-- on and off in the same frame as the game's flash (no deferred pass)
	local function Changed()
		if FlashOn() then
			UpdateAll()
		else
			StopAllFlashes()
		end
	end
	ns:RegisterEvent("PLAYER_ENTER_COMBAT", function() attacking = true; Changed() end)
	ns:RegisterEvent("PLAYER_LEAVE_COMBAT", function() attacking = false; Changed() end)
	ns:RegisterEvent("START_AUTOREPEAT_SPELL", function() repeating = true; Changed() end)
	ns:RegisterEvent("STOP_AUTOREPEAT_SPELL", function() repeating = false; Changed() end)
	ns:RegisterEvent("PLAYER_ENTERING_WORLD", function()
		attacking, repeating = ReadAttacking(), ReadRepeating()
		if not FlashOn() then StopAllFlashes() end
		All()
	end)
	attacking, repeating = ReadAttacking(), ReadRepeating()

	for _, event in ipairs({"ACTIONBAR_PAGE_CHANGED",
		"UPDATE_BONUS_ACTIONBAR", "UPDATE_SHAPESHIFT_FORM", "SPELLS_CHANGED", "UPDATE_MACROS"}) do
		ns:RegisterEvent(event, All)
	end
	-- costs change with level and talents
	local function CostsChanged()
		wipe(costCache)
		All()
	end
	for _, event in ipairs({"PLAYER_LEVEL_UP", "PLAYER_TALENT_UPDATE"}) do
		ns:RegisterEvent(event, CostsChanged)
	end
	-- one slot changed (0 or none: all of them)
	ns:RegisterEvent("ACTIONBAR_SLOT_CHANGED", function(_, slot)
		if not Busy() then return end
		if IsSecret(slot) or type(slot) ~= "number" or slot == 0 then
			All()
			return
		end
		changedSlots[slot] = true
		ns:Defer("actionbarsSlots", UpdateSlots)
	end)
	-- a macro's spell can depend on [mod] and [harm]/[help] conditions
	ns:RegisterEvent("MODIFIER_STATE_CHANGED", Macros)
	ns:RegisterEvent("PLAYER_TARGET_CHANGED", Macros)
	ns:RegisterEvent("UPDATE_MACROS", function() wipe(showsAttack) end)
	-- while flashing: whether the game flashes a macro itself (IsCurrentAction) can change
	ns:RegisterEvent("ACTIONBAR_UPDATE_STATE", function()
		if FlashOn() and next(macroButtons) then
			ns:Defer("actionbarsMacros", UpdateMacros)
		end
	end)
	ns:RegisterCommand("flash", function() ActionBars:Debug() end, L.CMD_FLASH)
	All()
end

-- /foui flash: what each macro button gives, to see why one flashes or not
local function Show(value)
	if IsSecret(value) then return "secret" end
	return tostring(value)
end
function ActionBars:Debug()
	F:Print(("attack %s, repeat %s, option %s"):format(Show(attacking), Show(repeating),
		Show(settings.attackFlash)))
	local any
	for i = 1, #buttons do
		local button = buttons[i]
		local slot = ActionSlot(button)
		local actionType, id, subType
		if slot then actionType, id, subType = GetActionInfo(slot) end
		if actionType == "macro" then
			any = true
			local spellID, _, macroIndex = SpellOf(slot)
			local flash = flashes[button]
			print(("  %s slot %s: %s %s %s | spell %s | text %s | attack %s current %s repeat %s | ours %s, shown %s"):format(
				button:GetName() or "?", Show(slot), Show(actionType), Show(id), Show(subType), Show(spellID),
				Show(MacroTextShowsAttack(macroIndex)), Show(IsAttackAction and IsAttackAction(slot)),
				Show(IsCurrentAction and IsCurrentAction(slot)), Show(IsAutoRepeatAction and IsAutoRepeatAction(slot)),
				Show(ShouldFlash(slot, spellID, true, macroIndex)), Show(flash and flash.texture:IsShown())))
		end
	end
	if not any then print("  " .. L.FLASH_NO_MACROS) end
end
