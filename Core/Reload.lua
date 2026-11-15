--[[
	ForeverUI - reloading the interface

	ReloadUI is protected on this client: only a click on a secure button reloads. Our buttons
	are not secure (a secure child would make the whole window protected, and then it could
	not open, close or move in combat), so the reload is a secure button of its own, laid over
	the button the player sees:

		F:ArmReload(button)   from button's OnEnter: lays the secure button over it. It goes
		                      away again when the mouse leaves it.
		F:PlaceReload(nil)    puts it away now (our button hid)
		F:Reload()            a click on our button itself (the secure one was not over it:
		                      in combat, or it could not be placed): tells the player why

	The secure button is up only while the mouse is over our button: OnEnter reaches our button
	only when nothing covers it, so the invisible secure button can never take a click meant
	for another window raised over ours. It lives on a secure parent that a state driver hides
	in combat (a protected button cannot be hidden by an addon in combat), it is placed on
	UIParent at our button's coordinates (a protected frame cannot anchor to an insecure one),
	and its macro stops itself in combat.
--]]

local _, F = ...
local L = F.L

local MACRO = "/stopmacro [combat]\n/reload"

local parent, secure, target, pendingHide

local function Hover(hover, pressed)
	if not target then return end
	target.fuiHover, target.fuiPressed = hover, pressed
	if F.UI then F.UI.Refresh(target) end
end

local function Put()
	if InCombatLockdown() then
		pendingHide = true -- (its parent is hidden in combat anyway; put away when it ends)
		return
	end
	if secure then secure:Hide() end
end

local function Secure()
	if secure then return secure end
	if InCombatLockdown() then return nil end
	parent = CreateFrame("Frame", "ForeverUIReloadParent", UIParent, "SecureHandlerStateTemplate")
	parent:SetAllPoints(UIParent)
	RegisterStateDriver(parent, "visibility", "[combat] hide; show")

	secure = CreateFrame("Button", "ForeverUIReloadButton", parent, "SecureActionButtonTemplate")
	-- above our windows (HIGH), below our dialogs (FULLSCREEN_DIALOG) and the tooltips
	secure:SetFrameStrata("DIALOG")
	-- left button only; both press and release registered, the secure code acts on the one
	-- the client uses (useOnKeyDown / the ActionButtonUseKeyDown setting)
	secure:RegisterForClicks("LeftButtonUp", "LeftButtonDown")
	secure:SetAttribute("type", "macro")
	secure:SetAttribute("macrotext", MACRO)
	secure:Hide()

	-- it covers our button: the mouse over it lights ours up, and leaving puts it away
	secure:SetScript("OnEnter", function()
		Hover(true, false)
		local tip = target and target.fuiTooltip
		if tip and F.UI then F.UI.ShowTooltip(secure, tip[1], tip[2], tip[3]) end
	end)
	secure:SetScript("OnLeave", function()
		Hover(false, false)
		GameTooltip:Hide()
		Put()
	end)
	secure:HookScript("OnMouseDown", function() Hover(true, true) end)
	secure:HookScript("OnMouseUp", function() Hover(true, false) end)
	secure:SetScript("PreClick", function()
		if F.Theme then F.Theme.Play("click") end
	end)
	return secure
end

function F:ArmReload(button)
	if InCombatLockdown() or not (button and button:IsVisible()) then return end
	local reload = Secure()
	if not reload then return end
	local left, bottom, width, height = button:GetRect()
	if not left then return end
	target = button
	local scale = button:GetEffectiveScale() / UIParent:GetEffectiveScale()
	reload:ClearAllPoints()
	reload:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", left * scale, bottom * scale)
	reload:SetSize(width * scale, height * scale)
	reload:Show()
end

function F:PlaceReload(button)
	if button then
		F:ArmReload(button)
		return
	end
	Hover(false, false)
	Put()
end

-- (the secure parent hides when a fight starts: our button would stay lit)
F:RegisterEvent("PLAYER_REGEN_DISABLED", function() Hover(false, false) end)

F:RegisterEvent("PLAYER_REGEN_ENABLED", function()
	if pendingHide then
		pendingHide = nil
		if secure and not (secure:IsMouseOver() and target and target:IsVisible()) then secure:Hide() end
	end
end)

-- Made at login, out of combat (a secure frame made in a fight could not be set up).
F:RegisterEventOnce("PLAYER_LOGIN", Secure)

-- Our button was clicked, not the secure one over it.
function F:Reload()
	F:Print(InCombatLockdown() and L.RELOAD_COMBAT or L.RELOAD_BLOCKED)
end
