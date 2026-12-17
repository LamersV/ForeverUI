--[[
	Bags - Blizzard integration

	Blizzard's bag frames keep working as the "state" of the inventory: every way the
	game opens or closes bags (keybinds, bag bar, merchants, mail...) still runs, but
	the frames live under a hidden parent and our window mirrors whether any is open.
	Only secure hooks are used, so no Blizzard code is replaced.

	The bank frame is parented to an invisible, tiny frame instead of a hidden one so
	its OnShow/OnHide (which talk to the server) keep running normally.

	Our window can also open on its own (Bags:ShowDetached: the bag bar's right-click and key
	ring, /foui bags) while the game's bags stay closed. Then the next ToggleAllBags /
	ToggleBackpack (B, the backpack button) would open the game's under ours and leave both
	open, so the toggle closes them both instead; a CloseAllBags() for no frame in particular
	closes ours too (one for a frame that did not open the bags closes nothing, as the game's).
	The game's bags opened any other way (a merchant, the mailbox) put the two in step again.
--]]

local _, F = ...
local ns = F.Hub
local Bags, Data = ns.Bags, ns.BagData

local Hooks = ns:NewModule("BagHooks")

F.AddStrings({
	BAGS_BANK_TALK_AGAIN = "the game's bank window is closed: talk to the banker again to open it.",
}, {
	BAGS_BANK_TALK_AGAIN = "a janela do banco do jogo está fechada: fale com o banqueiro de novo para abri-la.",
})

local hiddenParent = CreateFrame("Frame")
hiddenParent:Hide()

local invisibleParent = CreateFrame("Frame", nil, UIParent)
invisibleParent:SetAlpha(0)
invisibleParent:SetScale(0.001)

local blizzardBags = {}
local syncing = false
local detached = false -- ours open while the game's bags are closed (Bags:ShowDetached)
local useBlizzardBank = false

local KEYRING_CONTAINER = KEYRING_CONTAINER or -2


--[[ Inventory ]]--

local function IsInventoryFrame(frame)
	if frame == ContainerFrameCombinedBags then return true end
	local bag = frame:GetID()
	return bag == KEYRING_CONTAINER or (bag >= 0 and bag <= Data.numBags)
end

local function AnyBlizzardBagOpen()
	for i = 1, #blizzardBags do
		local frame = blizzardBags[i]
		if frame:IsShown() and IsInventoryFrame(frame) then
			return true
		end
	end
	return false
end

local function Attach()
	if detached and AnyBlizzardBagOpen() then detached = false end
end

local function Sync()
	local open = AnyBlizzardBagOpen()
	-- the game's opened under our detached window: in step again from the next frame on,
	-- unless this was a toggle, whose hook (right after, this frame) closes both
	if detached and open then F:NextFrame("bags-attach", Attach) end
	if open ~= (Bags:IsShown("inventory") and true or false) then
		syncing = true
		if open then
			Bags:Show("inventory")
		else
			Bags:Hide("inventory")
		end
		syncing = false
	end
end

local function TakeOver(frame)
	frame:SetParent(hiddenParent)
	hooksecurefunc(frame, "Show", Sync)
	hooksecurefunc(frame, "Hide", Sync)
	hooksecurefunc(frame, "SetShown", Sync)
	blizzardBags[#blizzardBags + 1] = frame
end


-- Our inventory window without the game's bags (when none of them is open).
function Bags:ShowDetached()
	if self:IsShown("inventory") then return end
	detached = not AnyBlizzardBagOpen()
	self:Show("inventory")
end

-- after ToggleAllBags / ToggleBackpack: the toggle meant to close our detached window
local function AfterToggle()
	if not (detached and AnyBlizzardBagOpen()) then return end
	detached = false
	Bags:Hide("inventory") -- (OnFrameHidden hides the game's it just opened)
end

-- after CloseAllBags(frame): with no frame given, everything closes, ours too
local function AfterCloseAll(frame)
	if detached and frame == nil then
		detached = false
		Bags:Hide("inventory")
	end
end


--[[ Bank ]]--

local function CloseBank()
	if C_Bank and C_Bank.CloseBankFrame then
		C_Bank.CloseBankFrame()
	elseif CloseBankFrame then
		CloseBankFrame()
	end
end

function Bags:UseBlizzardBank()
	if not BankFrame or not Data.atBank then return end
	-- The game may have closed its (invisible) window while ours stayed open. Shown again from our
	-- code, its OnShow would run as ours, and what it does after (buying a bank slot) could be
	-- refused: the banker opens it again.
	if not BankFrame:IsShown() then
		ns:Print(F.L.BAGS_BANK_TALK_AGAIN)
		return
	end
	useBlizzardBank = true
	BankFrame:SetParent(UIParent)
	self:Hide("bank")
end

-- Back to our window after buying a bank slot; Blizzard's stays open, invisible, so the
-- visit goes on.
local function BackToOurBank()
	if not useBlizzardBank then return end
	useBlizzardBank = false
	BankFrame:SetParent(invisibleParent)
	if Data.atBank then
		Data:ScanAll(Data:GetBankBags())
		Bags:Show("bank")
	end
end

local function OnBankShown()
	if not useBlizzardBank then
		Bags:Show("bank")
	end
end

local function OnBankHidden()
	if useBlizzardBank then
		useBlizzardBank = false
		BankFrame:SetParent(invisibleParent)
		-- Closing Blizzard's window ends the visit (BANK_CLOSED follows). If the bank is
		-- still open a moment later, it was only the game's window manager: ours comes back.
		C_Timer.After(0.3, function()
			if Data.atBank and not useBlizzardBank then
				Bags:Show("bank")
			end
		end)
		return
	end
	-- Blizzard's (invisible) bank window can be closed by the game's window manager, for
	-- example when another window opens on the same side, while the bank is still open.
	-- Ours stays then; BANK_CLOSED closes it when the visit really ends.
	if not Data.atBank then
		Bags:Hide("bank")
	end
end


--[[ Our windows closing ]]--

function Bags:OnFrameHidden(kind)
	if kind == "inventory" then detached = false end
	if syncing then return end
	if kind == "inventory" then
		-- the game's frames are hidden directly: CloseAllBags() would write its global
		-- FRAME_THAT_OPENED_BAGS from addon code, which the merchant frame reads on its way to
		-- the item buttons (their use in combat could then be blocked). Under the hidden
		-- parent their OnHide does not run, as with CloseAllBags.
		for i = 1, #blizzardBags do
			local frame = blizzardBags[i]
			if frame:IsShown() and IsInventoryFrame(frame) then
				frame:Hide()
			end
		end
	elseif kind == "bank" and Data.atBank and not useBlizzardBank then
		CloseBank()
	end
end


--[[ Module ]]--

function Hooks:OnLogin()
	if not Bags.active then return end

	if ContainerFrameCombinedBags then
		TakeOver(ContainerFrameCombinedBags)
	end
	for i = 1, NUM_CONTAINER_FRAMES or 13 do
		local frame = _G["ContainerFrame" .. i]
		if frame then
			TakeOver(frame)
		end
	end
	-- (called by name: the bag key binding, the backpack button, the windows that close the bags)
	for _, name in ipairs({"ToggleAllBags", "ToggleBackpack"}) do
		if type(_G[name]) == "function" then hooksecurefunc(name, AfterToggle) end
	end
	if type(_G.CloseAllBags) == "function" then hooksecurefunc("CloseAllBags", AfterCloseAll) end

	if BankFrame then
		BankFrame:SetParent(invisibleParent)
		BankFrame:HookScript("OnShow", OnBankShown)
		BankFrame:HookScript("OnHide", OnBankHidden)
	end

	-- a bank slot was bought in Blizzard's window: back to ours, where the bag goes in
	for _, event in ipairs({"BANK_TABS_CHANGED", "PLAYERBANKBAGSLOTS_CHANGED"}) do
		ns:RegisterEvent(event, function()
			if useBlizzardBank then C_Timer.After(0.3, BackToOurBank) end
		end)
	end

	Data:RegisterListener(function(event)
		if event == "BANK_OPENED" then
			OnBankShown()
		elseif event == "BANK_CLOSED" and not useBlizzardBank then
			Bags:Hide("bank")
		end
	end)

	-- Blizzard bags may already be flagged open (e.g. after a reload)
	Sync()
end
