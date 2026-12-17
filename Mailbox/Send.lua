--[[
	ForeverUI - Mailbox: the Send page (docs/interfaces/correio.html)

	  To        the recipient: the full name ("Name Surname": the server refuses the first name
	            alone, Hub/Mail.lua's rule); a first name it learned is completed when the box is
	            left; the chevron lists your characters and the latest recipients (Hub/Mail.lua's
	            names); the last one is filled in, selected, when the page opens empty
	  Subject   filled with the first attachment's name while empty (as the game's)
	  The text  a page of its own; a click on it with an item in the cursor attaches the item
	  Attached  the game's own slots (ATTACHMENTS_MAX_SEND): drop an item on one, or right-click
	            it in the bags (the client attaches while SetSendMailShowing is on: this page sets
	            it while shown); a right click on a slot gives the item back, dragging picks it up
	  Gold      send gold or C.O.D. (only with items attached, when the server allows it; at most
	            10,000 gold), in gold / silver / copper; postage and your gold at the foot
	  Send      only with a full name and a subject, gold you have, a C.O.D. under the cap; off
	            until the server answers (MAIL_SEND_SUCCESS clears the page, MAIL_FAILED gives it back)

	The fields are ours (nothing is typed in the game's hidden boxes); the attachments, the gold
	and the sending are the game's API, as its SendMailFrame does.
--]]

local _, F = ...
local ns = F.Mailbox
local L = ns.L
local T = F.Theme
local Skin = T.Skin
local UI = F.UI

local ipairs = ipairs
local ReadableNumber, ReadableText = F.ReadableNumber, F.ReadableText

local PAD, GAP, SMALL = T.space.md, T.space.sm, T.space.xs
local LABEL_W = 64 -- "To", "Subject"
local NAME_W = 260
local SLOT, SLOT_GAP = 36, 4
local GOLD_W, COIN_W = 72, 40
local SEND_TIMEOUT = 15 -- seconds: Send given back if the server never answers

local S = {slots = {}}
local page


--[[ Reading the form ]]--

local function Trim(text)
	return ((text or ""):match("^%s*(.-)%s*$"))
end

local function Number(input)
	return tonumber(input:GetText()) or 0
end

local function Copper()
	return Number(S.gold) * 10000 + Number(S.silver) * 100 + Number(S.copper)
end

local function Money()
	return ReadableNumber(GetMoney()) or 0
end

local function Postage()
	return GetSendMailPrice and ReadableNumber(GetSendMailPrice()) or 0
end

local function HasItems()
	for slot = 1, ns.SEND do
		if HasSendMailItem(slot) then return true end
	end
	return false
end

local function CodAllowed()
	return HasItems() and (not (C_Mail and C_Mail.IsCODEnabled) or C_Mail.IsCODEnabled())
end


--[[ The state of Send, the warnings, the foot ]]--

local function Validate()
	if not page then return end
	local name = Trim(S.to:GetText())
	local full = ns.IsFullName(name)
	S.surname:SetShown(name ~= "" and not full)

	local copper, cod = Copper(), S.mode:GetValue() == "cod"
	local money, postage = Money(), Postage()
	local warning
	if cod and copper > ns.MAX_COD then
		warning = L.MBX_COD_MAX
	elseif not cod and copper + postage > money then
		warning = L.MBX_TOO_MUCH
	end
	S.warning:SetText(warning or "")

	local postageText = ns.Coins(postage)
	if postageText == "" then postageText = "0" end
	S.foot:SetText(T.Paint(postage > money and "danger" or "textMuted", L.MBX_POSTAGE:format(postageText))
		.. "      " .. T.Paint("textMuted", L.MBX_YOU_HAVE:format(ns.Coins(money) ~= "" and ns.Coins(money) or "0")))

	local ok = not S.sending and full and Trim(S.subject:GetText()) ~= "" and not warning and postage <= money
	S.send:SetEnabled(ok and true or false)
end

-- the attachments as the game holds them; the subject follows the first one while untouched
local function FillSlots()
	if not page then return end
	local title
	for slot, button in ipairs(S.slots) do
		if HasSendMailItem(slot) then
			local name, _, texture, count, quality = GetSendMailItem(slot)
			name, count = ReadableText(name), ReadableNumber(count) or 1
			button.icon:SetTexture(F.Readable(texture))
			button.count:SetText(count > 1 and count or "")
			local r, g, b
			quality = ReadableNumber(quality)
			if quality and C_Item and C_Item.GetItemQualityColor then r, g, b = C_Item.GetItemQualityColor(quality) end
			F.SkinKit.PaintQualityRim(button.rim, r, g, b)
			if not title and name then title = count > 1 and (name .. " (" .. count .. ")") or name end
		else
			button.icon:SetTexture(nil)
			button.count:SetText("")
			F.SkinKit.PaintQualityRim(button.rim)
		end
	end
	local subject = S.subject:GetText()
	if title then
		if subject == "" or subject == S.previous then
			S.subject:SetValue(title, true)
			S.previous = title
		end
	else
		if subject ~= "" and subject == S.previous then S.subject:SetValue("", true) end
		S.previous = nil
	end
	local allowed = CodAllowed()
	if not allowed and S.mode:GetValue() == "cod" then S.mode:SetValue("money", true) end
	S.mode:SetEnabled(allowed)
	Validate()
end

local function Reset()
	S.to:SetValue("", true)
	S.subject:SetValue("", true)
	S.body:SetText("")
	S.gold:SetValue("", true)
	S.silver:SetValue("", true)
	S.copper:SetValue("", true)
	S.mode:SetValue("money", true)
	S.previous, S.replyRef = nil, nil
	FillSlots()
end


--[[ Sending ]]--

local function Send()
	if S.sending or not S.send:IsEnabled() then return end
	local name, subject = Trim(S.to:GetText()), Trim(S.subject:GetText())
	local copper = Copper()
	S.sending = true
	Validate()
	if SetSendMailCOD then SetSendMailCOD(0) end
	if SetSendMailMoney then SetSendMailMoney(0) end
	if copper > 0 then
		if S.mode:GetValue() == "cod" then
			if SetSendMailCOD then SetSendMailCOD(copper) end
		elseif SetSendMailMoney then
			SetSendMailMoney(copper)
		end
	end
	S.sentTo = name
	-- (the letter replied to found again now: the indices move as letters go, Take all may run
	-- meanwhile; gone, the mail is sent as a new one)
	local reply = S.replyRef and ns.Locate(S.replyRef) or nil
	if not ns.Try(SendMail, name, subject, S.body:GetText() or "", reply) then
		S.sending = false
		Validate()
		return
	end
	-- (no answer at all: Send comes back)
	if S.timer then S.timer:Cancel() end
	S.timer = C_Timer.NewTimer(SEND_TIMEOUT, function()
		S.timer = nil
		S.sending = false
		Validate()
	end)
end

local function Done(ok)
	if not S.sending then return end
	S.sending = false
	if S.timer then
		S.timer:Cancel()
		S.timer = nil
	end
	if ok then
		F:Print(L.MBX_SENT:format(S.sentTo or ""))
		Reset()
		-- (the game's reset puts the focus in its own hidden box: taken back)
		C_Timer.After(0, function()
			local box = _G.SendMailNameEditBox
			if F.IsFrame(box) and box:HasFocus() then box:ClearFocus() end
			if page and page:IsShown() then S.to:SetFocus() end
		end)
	end
	Validate()
end


--[[ Recipients ]]--

local function Pick(name)
	S.to:SetValue(name, true)
	Validate()
	S.subject:SetFocus()
end

local function RecipientsMenu(owner)
	if not (MenuUtil and MenuUtil.CreateContextMenu) then return end
	MenuUtil.CreateContextMenu(owner, function(_, root)
		local alts, recent = ns.Recipients()
		if #alts > 0 then
			root:CreateTitle(L.MBX_ALTS)
			for _, name in ipairs(alts) do root:CreateButton(name, function() Pick(name) end) end
		end
		if #recent > 0 then
			root:CreateTitle(L.MBX_RECENT)
			for _, name in ipairs(recent) do root:CreateButton(name, function() Pick(name) end) end
		end
		if #alts == 0 and #recent == 0 then root:CreateTitle(L.MBX_NONE) end
	end)
end

-- a first name the addon learned becomes the full name when the box is left
local function Complete(text)
	text = Trim(text)
	if text ~= "" and not ns.IsFullName(text) then
		local full = ns.FullName(text)
		if full and full ~= text then S.to:SetValue(full, true) end
	end
	Validate()
end


--[[ Building ]]--

local function FieldLabel(text, input)
	local label = UI.Label(page, text, "Body")
	label:SetTextColor(T.RGBA("title"))
	label:SetPoint("RIGHT", input, "LEFT", -GAP, 0)
	return label
end

local function NewSlot(parent, slot)
	local button = CreateFrame("Button", nil, parent)
	button:SetSize(SLOT, SLOT)
	button.slot = slot
	button.icon = button:CreateTexture(nil, "ARTWORK")
	button.icon:SetAllPoints()
	button.icon:SetTexCoord(Skin.CROP, 1 - Skin.CROP, Skin.CROP, 1 - Skin.CROP)
	button.rim = Skin.IconBox(button, button.icon, 1)
	button.count = UI.Label(button, nil, "Number", "OVERLAY")
	button.count:SetPoint("BOTTOMRIGHT", -2, 2)
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:RegisterForDrag("LeftButton")
	-- (the game's own calls, as its SendMailAttachmentButton does)
	button:SetScript("OnClick", function(self, mouse)
		ClickSendMailItemButton(self.slot, mouse == "RightButton")
	end)
	button:SetScript("OnReceiveDrag", function(self) ClickSendMailItemButton(self.slot) end)
	button:SetScript("OnDragStart", function(self)
		if HasSendMailItem(self.slot) then ClickSendMailItemButton(self.slot) end
	end)
	button:SetScript("OnEnter", function(self)
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		if HasSendMailItem(self.slot) then
			pcall(GameTooltip.SetSendMailItem, GameTooltip, self.slot)
		else
			GameTooltip:SetText(L.MBX_ATTACHED, T.RGBA("title"))
			GameTooltip:AddLine(L.MBX_ATTACH_HINT, 1, 1, 1, true)
		end
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", UI.HideTooltip)
	return button
end

local function CoinInput(width, letters, after, suffix, token)
	local input = UI.Input(page, {width = width, numeric = true, maxLetters = letters, onChange = Validate})
	input:SetJustifyH("RIGHT")
	input:SetPoint("LEFT", after, "RIGHT", after.fuiCoin and SMALL or PAD, 0)
	local label = UI.Label(page, suffix, "Body")
	label:SetTextColor(T.RGBA(token))
	label:SetPoint("LEFT", input, "RIGHT", 2, 0)
	label.fuiCoin = true
	return input, label
end

local function Build(p)
	page = p
	-- To: the name, the recipients' chevron, the surname warning
	S.to = UI.Input(page, {width = NAME_W, placeholder = L.MBX_TO_HINT, maxLetters = 48,
		onChange = Validate, onCommit = Complete})
	S.to:SetPoint("TOPLEFT", LABEL_W + GAP, 0)
	FieldLabel(L.MBX_TO, S.to)
	local pick = UI.IconButton(page, {icon = "chevron", size = T.size.control, iconSize = 12,
		tooltip = {L.MBX_PICK, L.MBX_PICK_TIP}, onClick = function(self) RecipientsMenu(self) end})
	pick:SetPoint("LEFT", S.to, "RIGHT", SMALL, 0)
	S.surname = UI.Label(page, L.MBX_NEED_SURNAME, "Small")
	S.surname:SetTextColor(T.RGBA("warning"))
	S.surname:SetPoint("LEFT", pick, "RIGHT", GAP, 0)
	S.surname:Hide()

	-- Subject
	S.subject = UI.Input(page, {placeholder = L.MBX_SUBJECT, maxLetters = 64, onChange = Validate})
	S.subject:SetPoint("TOPLEFT", S.to, "BOTTOMLEFT", 0, -GAP)
	S.subject:SetPoint("RIGHT")
	FieldLabel(L.MBX_SUBJECT, S.subject)

	-- the foot: postage and your gold, Clear, Send
	S.send = UI.Button(page, {text = L.MBX_SEND, style = "primary", width = 120, onClick = function() F.Call(Send) end})
	S.send:SetPoint("BOTTOMRIGHT")
	local clear = UI.Link(page, {text = L.MBX_CLEAR, onClick = function() Reset() end})
	clear:SetPoint("RIGHT", S.send, "LEFT", -PAD, 0)
	S.foot = UI.Label(page, nil, "Small")
	S.foot:SetPoint("LEFT", page, "BOTTOMLEFT", 0, T.size.control / 2) -- (centred on Send's row)

	-- gold or C.O.D.
	S.mode = UI.RadioGroup(page, {options = {{"money", L.MBX_SEND_MONEY}, {"cod", L.MBX_SEND_COD}}, value = "money",
		onChange = function() Validate() end})
	S.mode:SetPoint("BOTTOMLEFT", 0, T.size.control + GAP + 2)
	UI.AttachTooltip(S.mode, {L.MBX_SEND_COD, L.MBX_COD_TIP})
	local goldSuffix, silverSuffix
	S.gold, goldSuffix = CoinInput(GOLD_W, 6, S.mode, L.MBX_GOLD, "gold")
	S.silver, silverSuffix = CoinInput(COIN_W, 2, goldSuffix, L.MBX_SILVER, "textMuted")
	local copperSuffix
	S.copper, copperSuffix = CoinInput(COIN_W, 2, silverSuffix, L.MBX_COPPER, "warning")
	S.warning = UI.Label(page, nil, "Small")
	S.warning:SetTextColor(T.RGBA("danger"))
	S.warning:SetPoint("LEFT", copperSuffix, "RIGHT", PAD, 0)

	-- the attachments above the gold
	local slots = CreateFrame("Frame", nil, page)
	slots:SetSize(ns.SEND * (SLOT + SLOT_GAP), SLOT)
	slots:SetPoint("BOTTOMLEFT", S.mode, "TOPLEFT", 0, PAD)
	for slot = 1, ns.SEND do
		local button = NewSlot(slots, slot)
		button:SetPoint("LEFT", (slot - 1) * (SLOT + SLOT_GAP), 0)
		S.slots[slot] = button
	end
	local head = UI.Label(page, L.MBX_ATTACHED, "Small")
	head:SetTextColor(T.RGBA("title"))
	head:SetPoint("BOTTOMLEFT", slots, "TOPLEFT", 0, SMALL)
	local hint = UI.Label(page, L.MBX_ATTACH_HINT, "Small")
	hint:SetPoint("LEFT", head, "RIGHT", GAP, 0)
	hint:SetPoint("RIGHT")
	hint:SetWordWrap(false)

	-- the letter's text, from the subject to the attachments
	local card = CreateFrame("Frame", nil, page)
	card:SetPoint("TOPLEFT", S.subject, "BOTTOMLEFT", -(LABEL_W + GAP), -GAP)
	card:SetPoint("RIGHT")
	card:SetPoint("BOTTOM", head, "TOP", 0, GAP)
	Skin.Box(card, "card")
	card:EnableMouse(true)
	local body = CreateFrame("EditBox", nil, card)
	body:SetPoint("TOPLEFT", PAD, -GAP)
	body:SetPoint("BOTTOMRIGHT", -PAD, GAP)
	body:SetMultiLine(true)
	body:SetAutoFocus(false)
	body:SetMaxLetters(500)
	body:SetFontObject(T.font.Body)
	body:SetTextColor(T.RGBA("text"))
	if body.SetSpacing then body:SetSpacing(3) end
	S.body = body
	local placeholder = UI.Label(card, L.MBX_BODY, "Small")
	placeholder:SetPoint("TOPLEFT", PAD, -GAP)
	local function Placeholder()
		placeholder:SetShown(body:GetText() == "" and not body:HasFocus())
	end
	body:SetScript("OnTextChanged", Placeholder)
	body:SetScript("OnEditFocusGained", Placeholder)
	body:SetScript("OnEditFocusLost", Placeholder)
	body:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
	body:SetScript("OnTabPressed", function() S.gold:SetFocus() end)
	-- a click on the page: the text; with an item in the cursor, attached (as the game's letter)
	local function Drop()
		if CursorHasItem() then
			ClickSendMailItemButton()
		else
			body:SetFocus()
		end
	end
	card:SetScript("OnMouseUp", Drop)
	body:SetScript("OnMouseUp", function() if CursorHasItem() then ClickSendMailItemButton() end end)
	card:SetScript("OnReceiveDrag", function() if CursorHasItem() then ClickSendMailItemButton() end end)

	-- Tab: To > Subject > text > gold > silver > copper > To
	local order = {S.to, S.subject, body, S.gold, S.silver, S.copper}
	for i, input in ipairs(order) do
		if input ~= body then
			input:SetScript("OnTabPressed", function() order[i % #order + 1]:SetFocus() end)
		end
	end
	S.subject:SetScript("OnEnterPressed", function() body:SetFocus() end)

	page:SetScript("OnShow", function()
		ns.SendShowing(true)
		if S.to:GetText() == "" then
			local last = ns.LastRecipient()
			if last then
				S.to:SetValue(last, true)
				S.to:SetFocus()
				S.to:HighlightText()
			end
		end
		F.Call(FillSlots)
	end)
	page:SetScript("OnHide", function()
		ns.SendShowing(false)
		for _, input in ipairs(order) do input:ClearFocus() end
	end)
	Validate()
end

ns.Page("send", Build)

ns:On("SendInfo", function() F.Call(FillSlots) end)
ns:On("SendDone", function(ok) F.Call(Done, ok) end)
ns:On("Money", function() F.Call(Validate) end)

-- Reply (Inbox.lua): the sender, "Re: subject", the text focused; sent as a reply to the letter
-- (kept as its copy, found again when sent: Send)
ns:On("Reply", function(ref)
	if not page then return end
	S.to:SetValue(ref.sender, true)
	local prefix = L.MBX_REPLY_PREFIX .. " "
	local subject = ref.subject or ""
	if subject:sub(1, #prefix) ~= prefix then subject = prefix .. subject end
	S.subject:SetValue(subject, true)
	S.previous = nil
	S.replyRef = ref
	Validate()
	S.body:SetFocus()
end)

