--[[
	Enter confirms a dialog: while one of the game's questions is up (StaticPopup1..4: accept
	a group invite, confirm a trade, sell an item...), Enter presses its first button.

	The game only does this for the few dialogs that ask for it (enterClicksFirstButton,
	Blizzard_StaticPopup/StaticPopup.lua). Clicking the button from addon code would run the
	dialog's OnAccept as addon code, and some of those call the game's protected functions.
	So Enter is bound (an override binding, out of combat only) to a secure button of ours that
	clicks the dialog's first button: the press is the player's, the click is the game's own.

	Left alone: a dialog that types (its edit box takes Enter itself), one that already does
	it, the death dialog (Enter would release the spirit while waiting for a resurrection), a
	warning (showAlert: the game marks so what can't be undone), one that destroys or gives
	something up (destroy an item or a mail, abandon a quest, unlearn a profession, reset the
	instances, buy out an auction, bind the hearthstone; Enter is the key pressed by reflex to
	open the chat) and a disabled or hidden first button. The binding goes away when no dialog
	is up and just before combat (PLAYER_REGEN_DISABLED: bindings can't change in combat), so
	Enter opens the chat as usual then; after the fight it comes back for the dialog still up.
--]]

local _, F = ...
local ns = F.Hub

local PopupKeys = ns:NewModule("PopupKeys")

F.AddStrings({
	OPT_POPUP_ENTER = "Enter confirms the game's dialogs",
	OPT_POPUP_ENTER_TIP = "While a question is up (group invite, trade, sell...), Enter presses its first button. Not in combat, not on the death dialog, not on one that destroys or gives something up (destroy an item, abandon a quest, unlearn a profession...), and not while typing in it.",
}, {
	OPT_POPUP_ENTER = "Enter confirma os diálogos do jogo",
	OPT_POPUP_ENTER_TIP = "Com uma pergunta aberta (convite de grupo, troca, vender...), Enter aperta o primeiro botão. Não em combate, não no diálogo de morte, não num que destrói ou abre mão de algo (destruir item, abandonar missão, desaprender profissão...) e não enquanto se digita nele.",
})

local DIALOGS = 4 -- StaticPopup1..4
-- Dialogs Enter never confirms (names from Blizzard_StaticPopup_Game and the auction house's):
-- the death dialog and the ones that destroy or give something up, by name and by prefix
-- (DELETE_ITEM, DELETE_MAIL, ABANDON_QUEST, CONFIRM_RESET_INSTANCES...). Any warning too
-- (info.showAlert: CONFIRM_LOOT_ROLL, XP_LOSS, CONFIRM_LEAVE_BATTLEFIELD...).
local SKIP = {
	DEATH = true, UNLEARN_SKILL = true, UNLEARN_SKILL_GAMEPAD = true,
	BUYOUT_AUCTION = true, CONFIRM_BINDER = true,
}
local SKIP_PREFIXES = {"DELETE_", "ABANDON_", "CONFIRM_RESET_"}

local function Skipped(which, info)
	if SKIP[which] or info.showAlert then return true end
	for _, prefix in ipairs(SKIP_PREFIXES) do
		if which:sub(1, #prefix) == prefix then return true end
	end
	return false
end

local settings
local button -- the secure button the binding clicks
local order = {} -- shown dialogs, oldest first
local bound = false

local function FirstButton(dialog)
	local first = dialog.GetButton1 and dialog:GetButton1() or (dialog.ButtonContainer and dialog.ButtonContainer.Button1)
	if F.IsFrame(first) and first:IsShown() and first:IsEnabled() then return first end
end

-- The first button of the newest dialog, when Enter may confirm it.
local function Target()
	for i = #order, 1, -1 do
		local dialog = order[i]
		if dialog:IsShown() then
			local which = dialog.which
			local info = type(which) == "string" and StaticPopupDialogs and StaticPopupDialogs[which]
			if type(info) == "table" and not Skipped(which, info) and not info.enterClicksFirstButton
				and not info.hasEditBox and not info.ignoreKeys then
				local first = FirstButton(dialog)
				if first then return first end
			end
			-- (the newest one decides: Enter never reaches past it to an older dialog)
			return
		end
	end
end

local function Unbind()
	if not bound then return end
	ClearOverrideBindings(button)
	bound = false
end

local function Update()
	if not button or F:InCombat() then return end
	local first = settings.popupEnter and Target()
	if not first then
		Unbind()
		return
	end
	button:SetAttribute("clickbutton", first)
	if not bound then
		SetOverrideBindingClick(button, true, "ENTER", button:GetName(), "LeftButton")
		bound = true
	end
end

local function Later()
	F:NextFrame("Hub:popupKeys", Update)
end

local function OnShow(dialog)
	for i = #order, 1, -1 do
		if order[i] == dialog then table.remove(order, i) end
	end
	order[#order + 1] = dialog
	Later()
end

local function OnHide(dialog)
	for i = #order, 1, -1 do
		if order[i] == dialog then table.remove(order, i) end
	end
	Later()
end

function PopupKeys:Refresh()
	Later()
end

function PopupKeys:OnInitialize()
	settings = ns.db.automation
end

function PopupKeys:OnLogin()
	button = CreateFrame("Button", "ForeverUIPopupEnter", UIParent, "SecureActionButtonTemplate")
	button:SetAttribute("type", "click")
	-- (one click per press: on the way down)
	button:RegisterForClicks("AnyDown")
	for i = 1, DIALOGS do
		local dialog = _G["StaticPopup" .. i]
		if F.IsFrame(dialog) then
			dialog:HookScript("OnShow", OnShow)
			dialog:HookScript("OnHide", OnHide)
			if dialog:IsShown() then OnShow(dialog) end
		end
	end
	-- (the dialog's buttons change while it is up: StaticPopup_Show on a shown one)
	if StaticPopup_Show then hooksecurefunc("StaticPopup_Show", Later) end
	ns:RegisterEvent("PLAYER_REGEN_DISABLED", Unbind)
	ns:RegisterEvent("PLAYER_REGEN_ENABLED", Later)
end
