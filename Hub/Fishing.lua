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
--]]

local _, F = ...
local ns = F.Hub

local Fishing = ns:NewModule("Fishing")

F.AddStrings({
	OPT_FISHING = "Fish with a double right-click",
	OPT_FISHING_TIP = "With a fishing pole equipped, two quick right-clicks on the world cast Fishing. A single right-click and turning the camera stay as they were. Not in combat.",
}, {
	OPT_FISHING = "Pescar com duplo clique direito",
	OPT_FISHING_TIP = "Com uma vara de pesca equipada, dois cliques direitos rápidos no mundo lançam Pesca. O clique direito simples e girar a câmera continuam como eram. Não em combate.",
})

local FISHING = 7620 -- Fishing (rank 1: by its name the game casts the character's best)
local DOUBLE = 0.4 -- seconds between the two clicks

local settings
local button
local lastDown = 0
local bound = false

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
	local channel = UnitChannelInfo("player")
	if channel ~= nil then return false end
	return true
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
	local name = FishingName()
	if not name then return end
	lastDown = 0
	button:SetAttribute("spell", name)
	SetOverrideBindingClick(button, true, "BUTTON2", button:GetName(), "LeftButton")
	bound = true
end

local function OnMouseUp(_, mouse)
	if mouse ~= "RightButton" or not bound then return end
	-- (the next frame: this release still goes to the binding)
	C_Timer.After(0, Unbind)
end

function Fishing:OnInitialize()
	settings = ns.db.automation
end

function Fishing:OnLogin()
	button = CreateFrame("Button", "ForeverUIFishing", UIParent, "SecureActionButtonTemplate")
	button:SetAttribute("type", "spell")
	button:RegisterForClicks("AnyUp")
	ns:RegisterEvent("GLOBAL_MOUSE_DOWN", OnMouseDown)
	ns:RegisterEvent("GLOBAL_MOUSE_UP", OnMouseUp)
	-- (just before combat locks the bindings: InCombatLockdown is still false here)
	ns:RegisterEvent("PLAYER_REGEN_DISABLED", function()
		if bound then
			bound = false
			ClearOverrideBindings(button)
		end
	end)
end
