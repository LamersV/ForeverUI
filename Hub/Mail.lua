--[[
	Mail:
	  - a button beside the recipient box with this realm's characters of the same
	    faction and the latest recipients; the last one is filled in when the send
	    tab opens (selected, so typing replaces it).

	Surnames: on the Forever server a character is "Name Surname", and the mail needs both (the
	server answers "enter the character's full name" to the first name alone, and the game leaves
	its Send button off). The game gives only the first name of our own characters
	(Core/Character.lua), so their full names are learned from the letters that reach them:
	store.full[first name lowercased] = the full name sent to.
--]]

local _, F = ...
local ns = F.Hub
local L = ns.L

F.AddStrings({
	-- automation
	MAIL_PICK = "Recipients",
	MAIL_PICK_TIP = "Your characters on this realm and the latest recipients.",
	MAIL_ALTS = "Your characters",
	MAIL_RECENT = "Recent",
	MAIL_NONE = "No names yet",
}, {
	MAIL_PICK = "Destinatários",
	MAIL_PICK_TIP = "Seus personagens neste reino e os últimos destinatários.",
	MAIL_ALTS = "Seus personagens",
	MAIL_RECENT = "Recentes",
	MAIL_NONE = "Nenhum nome ainda",
})

local Mail = ns:NewModule("Mail")

local settings, store


--[[ Recipients ]]--

local function Recent()
	store.recent = store.recent or {}
	return store.recent
end

local function Remember(name)
	if type(name) ~= "string" or name == "" then return end
	local recent = Recent()
	for i = #recent, 1, -1 do
		if recent[i]:lower() == name:lower() then table.remove(recent, i) end
	end
	table.insert(recent, 1, name)
	for i = #recent, 11, -1 do recent[i] = nil end
	store.last = name
	local first = name:match("^(%S+)%s+%S")
	if first then
		store.full = store.full or {}
		store.full[first:lower()] = name
	end
end

-- The name a letter to this character needs: the full name learned from a letter that reached it
-- (also from the recent list, kept before the full names were), else the first name.
local function FullName(name)
	local first = name:lower()
	local full = store.full and store.full[first]
	if full then return full end
	for _, recent in ipairs(Recent()) do
		local head = recent:match("^(%S+)%s+%S")
		if head and head:lower() == first then return recent end
	end
	return name
end

-- Other characters on this realm with the same faction, from the bags' saved data. The
-- snapshots are kept by character key (the GUID, or the first name for those not moved yet):
-- the name to send to is the one kept in the snapshot, or the one F:CharName finds.
local function Alts()
	local list, seen, faction = {}, {}, UnitFactionGroup("player")
	local chars = ns.db.realms and ns.db.realms[GetRealmName()] or {}
	for key, char in pairs(chars) do
		local name = type(char) == "table" and type(char.name) == "string" and char.name or F:CharName(key)
		if type(char) == "table" and key ~= ns.playerKey and name ~= ns.playerName and not seen[name]
			and (not char.faction or char.faction == faction) then
			seen[name] = true
			list[#list + 1] = FullName(name)
		end
	end
	table.sort(list)
	return list
end

local function Pick(name)
	SendMailNameEditBox:SetText(name)
	if SendMailSubjectEditBox then SendMailSubjectEditBox:SetFocus() end
end

local function CreateRecipients()
	local box = SendMailNameEditBox
	if not box then return end
	-- (the theme's icon button, its chevron pointing down at the list it opens)
	local button = F.UI.IconButton(box, {icon = "chevron", size = 22, iconSize = 12, onClick = function(self)
		MenuUtil.CreateContextMenu(self, function(_, root)
			root:SetTag("MENU_FOREVERHUB_MAIL")
			local alts, recent = Alts(), Recent()
			if #alts > 0 then
				root:CreateTitle(L.MAIL_ALTS)
				for _, name in ipairs(alts) do
					root:CreateButton(name, function() Pick(name) end)
				end
			end
			if #recent > 0 then
				root:CreateTitle(L.MAIL_RECENT)
				for _, name in ipairs(recent) do
					root:CreateButton(name, function() Pick(name) end)
				end
			end
			if #alts == 0 and #recent == 0 then
				root:CreateTitle(L.MAIL_NONE)
			end
		end)
	end})
	button:SetPoint("LEFT", box, "RIGHT", 2, 0)
	F.UI.AttachTooltip(button, {L.MAIL_PICK, L.MAIL_PICK_TIP}, "ANCHOR_TOP")
	Mail.recipientButton = button
	button:SetShown(settings.mailRecipients)

	-- the last recipient, selected so that typing replaces it
	if SendMailFrame then
		SendMailFrame:HookScript("OnShow", function()
			if settings.mailRecipients and store.last and box:GetText() == "" then
				box:SetText(store.last)
				box:HighlightText()
			end
		end)
	end
end


--[[ For ForeverUI's own mail window (Mailbox/Send.lua): the same names, read only ]]--

-- this realm's characters of the same faction (full names when learned) and the latest
-- recipients, newest first: copies, safe to keep
function Mail.Recipients()
	if not store then return {}, {} end
	local recent = {}
	for i, name in ipairs(Recent()) do recent[i] = name end
	return Alts(), recent
end

-- the full name a first name stands for, once a letter reached it (else the name as given)
function Mail.FullName(name)
	if not store or type(name) ~= "string" or name == "" then return name end
	return FullName(name)
end

-- a name the server takes: "Name Surname" (the first name alone is refused)
function Mail.IsFullName(name)
	return type(name) == "string" and name:match("^%S+%s+%S") ~= nil
end

-- the last recipient, when the option to fill it in is on
function Mail.Last()
	return store and settings and settings.mailRecipients and store.last or nil
end


--[[ Module ]]--

function Mail:Refresh()
	if self.recipientButton then self.recipientButton:SetShown(settings.mailRecipients) end
end

function Mail:OnInitialize()
	settings = ns.db.qol
	local realm = GetRealmName()
	ns.db.mail = ns.db.mail or {}
	ns.db.mail[realm] = ns.db.mail[realm] or {}
	store = ns.db.mail[realm]
end

function Mail:OnLogin()
	local pending
	for _, func in ipairs({"SendMail"}) do
		if _G[func] then
			hooksecurefunc(func, function(name) pending = name end)
		end
	end
	if C_Mail and C_Mail.SendMail then
		hooksecurefunc(C_Mail, "SendMail", function(name) pending = name end)
	end
	ns:RegisterEvent("MAIL_SEND_SUCCESS", function()
		Remember(pending)
		pending = nil
	end)
	ns:RegisterEventOnce("MAIL_SHOW", function()
		CreateRecipients()
	end)
end
