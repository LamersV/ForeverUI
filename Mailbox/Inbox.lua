--[[
	ForeverUI - Mailbox: the Inbox page (docs/interfaces/correio.html)

	The bar: search (sender, subject; no accents, any case), the quick filters (one at a time:
	gold, items, auction house, unread; a click on the lit one turns it off), "N of M" when the
	server keeps more letters than the mailbox holds (its tooltip says why), "Take all".

	Every letter in one list (no pages of 7), in the game's order: the first item's icon (or the
	letter's), the sender over the subject, the days left, the gold or the C.O.D. and the item
	count. A letter already read is dimmed. A click opens it in the panel on the right; Shift-click
	takes it all (as the game's Shift-click).

	The panel: sender, subject, the time left (deleted or returned), the text (an auction house
	invoice as its lines), the attachments (a click takes one, Shift-click links it; C.O.D. asks
	first), the gold (a click takes it), Take / Reply, and Return / Delete (both ask first; the one
	the game allows for the letter).

	Every action works on a copy of the letter taken at the click (ns.Ref) and finds it again
	before acting (indices move when a letter goes away).
--]]

local _, F = ...
local ns = F.Mailbox
local L = ns.L
local T = F.Theme
local Skin = T.Skin
local UI = F.UI
local Inbox, Run = ns.Inbox, ns.Run

local ipairs, pairs = ipairs, pairs
local floor, ceil = math.floor, math.ceil
local wipe = wipe

local PAD, GAP, SMALL = T.space.md, T.space.sm, T.space.xs
local ROW = 40 -- a letter's row
local ICON = 32
local PANEL_W = 300 -- the open letter
local SLOT, SLOT_GAP = 36, 4 -- an attachment
local SLOT_COLS = 6
local SEARCH_W = 180
local DIM = 0.55 -- a letter already read

-- the quick filters: key, string, test
local FILTERS = {
	{"money", "MBX_F_MONEY", function(m) return m.money > 0 end},
	{"items", "MBX_F_ITEMS", function(m) return m.items > 0 end},
	{"auction", "MBX_F_AUCTION", function(m) return m.auction end},
	{"unread", "MBX_F_UNREAD", function(m) return not m.read end},
}

local R = {view = {}, checks = {}}
local page


--[[ Small pieces ]]--

local function QualityRim(rim, quality)
	local r, g, b
	if quality and C_Item and C_Item.GetItemQualityColor then r, g, b = C_Item.GetItemQualityColor(quality) end
	F.SkinKit.PaintQualityRim(rim, r, g, b)
end

local function LinkQuality(link)
	if not (link and C_Item and C_Item.GetItemInfo) then return nil end
	local _, _, quality = C_Item.GetItemInfo(link)
	return F.ReadableNumber(quality)
end

local function Tone(label, token, dim)
	local r, g, b = T.RGBA(token)
	label:SetTextColor(r, g, b, dim and DIM or 1)
end

-- the days left in their colour: red under a day, orange under three
local function LeftToken(days)
	if days < 1 then return "danger" end
	if days < 3 then return "warning" end
	return "textMuted"
end

local function MyFirstName()
	local name = UnitName("player")
	return F.ReadableText(name)
end


--[[ The list ]]--

local FillList, ShowLetter

FillList = function()
	if not (page and page:IsShown()) then return end
	local view, query = R.view, R.query
	wipe(view)
	local test
	for _, spec in ipairs(FILTERS) do
		if spec[1] == R.filter then test = spec[3] end
	end
	for _, m in ipairs(Inbox.list) do
		if (not test or test(m)) and (not query or query == "" or ns.SearchText(m):find(query, 1, true)) then
			view[#view + 1] = m
		end
	end
	ShowLetter() -- (first: the selection's index made current for the rows)
	R.list:SetData(view)
	R.list.fuiEmpty:SetText(Inbox.shown == 0 and L.MBX_EMPTY or L.MBX_NO_MATCH)
end

local function LetterTip(owner, m)
	if not m then return end
	GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
	GameTooltip:SetText(m.sender, T.RGBA("title"))
	local tr, tg, tb = T.RGBA("text")
	local mr, mg, mb = T.RGBA("textMuted")
	if m.subject ~= "" then GameTooltip:AddLine(m.subject, tr, tg, tb, true) end
	if m.money > 0 then GameTooltip:AddLine(L.MBX_GOLD_LINE:format(ns.Coins(m.money)), tr, tg, tb) end
	if m.cod > 0 then GameTooltip:AddLine(L.MBX_COD_LINE:format(ns.Coins(m.cod)), T.RGBA("danger")) end
	if m.items > 0 then GameTooltip:AddLine(L.MBX_ITEMS_N:format(m.items), tr, tg, tb) end
	local deletes = InboxItemCanDelete(m.index)
	local when = (F.Readable(deletes) and L.MBX_EXPIRES_DELETE or L.MBX_EXPIRES_RETURN):format(ns.Left(m.days))
	GameTooltip:AddLine(when, mr, mg, mb)
	GameTooltip:Show()
end

local function BuildRow(row)
	row.iconBox = CreateFrame("Frame", nil, row)
	row.iconBox:SetSize(ICON, ICON)
	row.iconBox:SetPoint("LEFT", SMALL, 0)
	row.icon = row.iconBox:CreateTexture(nil, "ARTWORK")
	row.icon:SetAllPoints()
	row.icon:SetTexCoord(Skin.CROP, 1 - Skin.CROP, Skin.CROP, 1 - Skin.CROP)
	row.rim = Skin.IconBox(row.iconBox, row.icon, 1)
	row.count = UI.Label(row.iconBox, nil, "Number", "OVERLAY")
	row.count:SetPoint("BOTTOMRIGHT", -1, 2)

	row.days = UI.Label(row, nil, "Small")
	row.days:SetPoint("TOPRIGHT", -GAP, -SMALL)
	row.sender = UI.Label(row, nil, "Body")
	row.sender:SetPoint("TOPLEFT", row.iconBox, "TOPRIGHT", GAP, -1)
	row.sender:SetPoint("RIGHT", row.days, "LEFT", -GAP, 0)
	row.sender:SetWordWrap(false)

	row.extra = UI.Label(row, nil, "SmallText")
	row.extra:SetPoint("BOTTOMRIGHT", -GAP, SMALL)
	row.subject = UI.Label(row, nil, "SmallText")
	row.subject:SetPoint("BOTTOMLEFT", row.iconBox, "BOTTOMRIGHT", GAP, 1)
	row.subject:SetPoint("RIGHT", row.extra, "LEFT", -GAP, 0)
	row.subject:SetWordWrap(false)

	row.sel = Skin.Sliced(row, "fill", "BACKGROUND", -5, "accentSoft")
	row.sel:SetAllPoints()
	row:HookScript("OnEnter", function(self) LetterTip(self, self.fuiData) end)
	row:HookScript("OnLeave", UI.HideTooltip)
end

local function UpdateRow(row, m)
	local dim = m.read
	row.icon:SetTexture(m.icon)
	row.icon:SetDesaturated(dim)
	row.icon:SetAlpha(dim and DIM or 1)
	QualityRim(row.rim, LinkQuality(m.firstLink))
	row.count:SetText(m.firstCount and m.firstCount > 1 and m.firstCount or "")

	row.sender:SetText(m.returned and (m.sender .. "  " .. T.Paint("textMuted", L.MBX_RETURNED)) or m.sender)
	Tone(row.sender, dim and "text" or "title", dim)
	row.subject:SetText(m.subject)
	Tone(row.subject, "text", dim)
	row.days:SetText(ns.Left(m.days))
	Tone(row.days, LeftToken(m.days), false)

	local parts = {}
	if m.cod > 0 then
		parts[#parts + 1] = T.Paint("danger", L.MBX_COD .. " " .. ns.Coins(m.cod))
	elseif m.money > 0 then
		parts[#parts + 1] = ns.Coins(m.money)
	end
	if m.items > 1 then parts[#parts + 1] = T.Paint("textMuted", "x" .. m.items) end
	row.extra:SetText(table.concat(parts, "  "))
	row.extra:SetAlpha(dim and DIM or 1)

	local sel = R.sel
	row.sel:SetShown(sel ~= nil and sel.sender == m.sender and sel.subject == m.subject and sel.index == m.index)
end

local function Select(m)
	R.sel = m and ns.Ref(m) or nil
	R.list:Refresh()
	ShowLetter(true)
end

local function ClickRow(_, m, button)
	if not m then return end
	if button == "LeftButton" and IsShiftKeyDown() then
		ns.TakeLetter(ns.Ref(m))
		return
	end
	T.Play("click")
	Select(m)
end


--[[ The open letter ]]--

local function PaintSlot(button, item)
	button.item = item
	if not item then
		button:Hide()
		return
	end
	button.icon:SetTexture(item.texture)
	if item.canUse then button.icon:SetVertexColor(1, 1, 1) else button.icon:SetVertexColor(T.RGBA("danger")) end
	button.count:SetText(item.count > 1 and item.count or "")
	QualityRim(button.rim, item.quality)
	button:Show()
end

-- the attachments in rows of SLOT_COLS from the panel's left; returns the rows' height
local function PlaceSlots(count)
	local P = R.panel
	for i, button in ipairs(P.slots) do
		if i <= count then
			local col, line = (i - 1) % SLOT_COLS, floor((i - 1) / SLOT_COLS)
			button:ClearAllPoints()
			button:SetPoint("TOPLEFT", P.slotArea, "TOPLEFT", col * (SLOT + SLOT_GAP), -line * (SLOT + SLOT_GAP))
		end
	end
	local lines = ceil(count / SLOT_COLS)
	return lines > 0 and (lines * SLOT + (lines - 1) * SLOT_GAP) or 0
end

local function Empty(on)
	local P = R.panel
	P.empty:SetShown(on)
	for _, part in ipairs(P.parts) do part:SetShown(not on) end
	-- (the text's bar is the panel's child: it comes back when the next text needs it)
	if on and P.area and P.area.ScrollBar then P.area.ScrollBar:Hide() end
end

-- the panel for the selected letter (opened: its text read, so marked read); fresh = just picked
-- (the text scrolled back to the top)
ShowLetter = function(fresh)
	local P = R.panel
	local index = R.sel and ns.Locate(R.sel)
	if not index then
		R.sel = nil
		Empty(true)
		return
	end
	local m = Inbox.list[index]
	-- (the list is read a moment after the inbox changed: until then, the panel as it is)
	if not (m and m.sender == R.sel.sender and m.subject == R.sel.subject) then return end
	R.sel = ns.Ref(m)
	Empty(false)
	local d = ns.Details(index)

	P.icon:SetTexture(m.icon)
	P.sender:SetText(m.sender)
	P.subject:SetText(m.subject ~= "" and m.subject or " ")
	local when = (d.canDelete and L.MBX_EXPIRES_DELETE or L.MBX_EXPIRES_RETURN):format(ns.Left(m.days))
	P.when:SetText(when)
	Tone(P.when, LeftToken(m.days), false)

	-- the text: an invoice's lines first, then the letter's
	local lines = {}
	if d.invoice then
		for _, line in ipairs(d.invoice.lines) do
			if line[2] then
				local amount = line[2]
				local coins = amount < 0 and ("-" .. ns.Coins(-amount)) or ns.Coins(amount)
				lines[#lines + 1] = line[1] .. ": " .. (coins ~= "" and coins or "0")
			else
				lines[#lines + 1] = line[1]
			end
		end
		if d.body ~= "" then lines[#lines + 1] = "" end
	end
	if d.body ~= "" then lines[#lines + 1] = d.body end
	local text = table.concat(lines, "\n")
	P.text:SetText(text ~= "" and text or L.MBX_NO_TEXT)
	Tone(P.text, text ~= "" and "text" or "textMuted", false)
	P.content:SetHeight(P.text:GetStringHeight() + GAP)
	if fresh then P.area:SetVerticalScroll(0) end

	-- attachments, gold, C.O.D.
	for i, button in ipairs(P.slots) do PaintSlot(button, d.attachments[i]) end
	local height = PlaceSlots(#d.attachments)
	P.slotArea:SetHeight(math.max(height, 1))
	P.attachHead:SetShown(#d.attachments > 0 or m.money > 0)
	P.gold:SetShown(m.money > 0)
	if m.money > 0 then P.gold:SetText(L.MBX_GOLD_LINE:format(ns.Coins(m.money))) end
	P.cod:SetShown(m.cod > 0)
	if m.cod > 0 then P.cod:SetText(L.MBX_COD_LINE:format(ns.Coins(m.cod))) end
	-- the lower block's height: the heading, the slots, the gold and the C.O.D. lines
	local block = 0
	if P.attachHead:IsShown() then block = block + 14 + SMALL + height + (height > 0 and SMALL or 0) end
	if m.money > 0 then block = block + 16 + SMALL end
	if m.cod > 0 then block = block + 14 + SMALL end
	P.lower:SetHeight(math.max(block, 1))

	-- the buttons: what the game allows for this letter
	local me = MyFirstName()
	local fromMe = me ~= nil and (m.sender == me or m.sender:match("^%S+") == me)
	P.take:SetEnabled((m.money > 0 or m.items > 0) and not Run.active)
	P.reply:SetEnabled(m.canReply and not fromMe)
	P.delete:SetShown(d.canDelete)
	P.ret:SetShown(not d.canDelete)
end

local function NewSlot(parent)
	local button = CreateFrame("Button", nil, parent)
	button:SetSize(SLOT, SLOT)
	button.icon = button:CreateTexture(nil, "ARTWORK")
	button.icon:SetAllPoints()
	button.icon:SetTexCoord(Skin.CROP, 1 - Skin.CROP, Skin.CROP, 1 - Skin.CROP)
	button.rim = Skin.IconBox(button, button.icon, 1)
	button.count = UI.Label(button, nil, "Number", "OVERLAY")
	button.count:SetPoint("BOTTOMRIGHT", -2, 2)
	button:SetScript("OnClick", function(self)
		local item, ref = self.item, R.sel
		if not (item and ref) then return end
		if IsModifiedClick("CHATLINK") and item.link then
			HandleModifiedItemClick(item.link)
			return
		end
		ns.TakeOne(ref, item.slot)
	end)
	button:SetScript("OnEnter", function(self)
		local index = R.sel and ns.Locate(R.sel)
		if not (index and self.item) then return end
		GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
		pcall(GameTooltip.SetInboxItem, GameTooltip, index, self.item.slot)
		if (R.sel.cod or 0) > 0 then GameTooltip:AddLine(L.MBX_COD_LINE:format(ns.Coins(R.sel.cod)), T.RGBA("danger")) end
		GameTooltip:AddLine(L.MBX_ATTACH_TIP, T.RGBA("textMuted"))
		GameTooltip:Show()
	end)
	button:SetScript("OnLeave", UI.HideTooltip)
	button:Hide()
	return button
end

local function BuildPanel(parent)
	local P = {parts = {}, slots = {}}
	R.panel = P
	local panel = CreateFrame("Frame", nil, parent)
	panel:SetWidth(PANEL_W)
	Skin.Box(panel, "card")
	P.frame = panel
	local inner = PANEL_W - 2 * PAD
	local function Part(region)
		P.parts[#P.parts + 1] = region
		return region
	end

	P.empty = UI.Label(panel, L.MBX_PICK_LETTER, "Small")
	P.empty:SetPoint("CENTER")

	-- the head: the letter's icon, sender, subject, time left
	local iconBox = Part(CreateFrame("Frame", nil, panel))
	iconBox:SetSize(ICON, ICON)
	iconBox:SetPoint("TOPLEFT", PAD, -PAD)
	P.icon = iconBox:CreateTexture(nil, "ARTWORK")
	P.icon:SetAllPoints()
	P.icon:SetTexCoord(Skin.CROP, 1 - Skin.CROP, Skin.CROP, 1 - Skin.CROP)
	Skin.IconBox(iconBox, P.icon, 1)
	P.sender = Part(UI.Label(panel, nil, "Heading"))
	P.sender:SetPoint("TOPLEFT", iconBox, "TOPRIGHT", GAP, -1)
	P.sender:SetWidth(inner - ICON - GAP)
	P.sender:SetWordWrap(false)
	P.when = Part(UI.Label(panel, nil, "Small"))
	P.when:SetPoint("TOPLEFT", P.sender, "BOTTOMLEFT", 0, -3)
	P.when:SetWidth(inner - ICON - GAP)
	P.when:SetWordWrap(false)
	P.subject = Part(UI.Label(panel, nil, "Body"))
	P.subject:SetPoint("TOPLEFT", iconBox, "BOTTOMLEFT", 0, -GAP)
	P.subject:SetWidth(inner)
	P.subject:SetJustifyH("LEFT")
	P.subject:SetWordWrap(true)
	if P.subject.SetMaxLines then P.subject:SetMaxLines(2) end
	local line = Part(Skin.Line(panel, "line"))
	line:SetPoint("TOPLEFT", P.subject, "BOTTOMLEFT", 0, -GAP)
	line:SetWidth(inner)

	-- the foot: Return or Delete (links), above them Take and Reply ("Take all" is the window's
	-- main button: these two are plain)
	P.ret = Part(UI.Link(panel, {text = L.MBX_RETURN, onClick = function() if R.sel then ns.Return(R.sel) end end}))
	P.ret:SetPoint("BOTTOMLEFT", PAD, PAD)
	UI.AttachTooltip(P.ret, L.MBX_RETURN_TIP)
	P.delete = Part(UI.Link(panel, {text = L.MBX_DELETE, onClick = function() if R.sel then ns.Delete(R.sel) end end}))
	P.delete:SetPoint("BOTTOMLEFT", PAD, PAD)
	local linkH = P.ret:GetHeight()
	local half = floor((inner - GAP) / 2)
	P.take = Part(UI.Button(panel, {text = L.MBX_TAKE, width = half, tooltip = L.MBX_TAKE_TIP,
		onClick = function() if R.sel then ns.TakeLetter(R.sel) end end}))
	P.take:SetPoint("BOTTOMLEFT", PAD, PAD + linkH + GAP)
	P.reply = Part(UI.Button(panel, {text = L.MBX_REPLY, width = half,
		onClick = function() if R.sel then ns.Reply(R.sel) end end}))
	P.reply:SetPoint("LEFT", P.take, "RIGHT", GAP, 0)

	-- above the foot: the attachments, the gold, the C.O.D. (P.lower's height set per letter)
	local foot = T.size.control + GAP + linkH -- the foot's buttons and links
	local lower = Part(CreateFrame("Frame", nil, panel))
	lower:SetPoint("BOTTOMLEFT", PAD, foot + PAD + GAP)
	lower:SetPoint("BOTTOMRIGHT", -PAD, foot + PAD + GAP)
	lower:SetHeight(1)
	P.lower = lower
	P.attachHead = UI.Label(lower, L.MBX_ATTACHED, "Small")
	P.attachHead:SetTextColor(T.RGBA("title"))
	P.attachHead:SetPoint("TOPLEFT")
	P.slotArea = CreateFrame("Frame", nil, lower)
	P.slotArea:SetPoint("TOPLEFT", P.attachHead, "BOTTOMLEFT", 0, -SMALL)
	P.slotArea:SetSize(SLOT_COLS * (SLOT + SLOT_GAP), 1)
	for i = 1, ns.RECEIVE do P.slots[i] = NewSlot(P.slotArea) end
	P.gold = UI.Link(lower, {text = "", onClick = function() if R.sel then ns.TakeOne(R.sel, nil) end end})
	P.gold:SetPoint("TOPLEFT", P.slotArea, "BOTTOMLEFT", 0, -SMALL)
	P.cod = UI.Label(lower, nil, "Small")
	P.cod:SetTextColor(T.RGBA("danger"))
	P.cod:SetPoint("BOTTOMLEFT")

	-- the text between the head and the lower block
	local area, content = UI.ScrollArea(panel)
	area:SetPoint("TOPLEFT", line, "BOTTOMLEFT", 0, -GAP)
	area:SetPoint("BOTTOMRIGHT", lower, "TOPRIGHT", -(T.size.scrollBar + 6), GAP)
	Part(area)
	P.area, P.content = area, content
	P.text = UI.Label(content, nil, "Body")
	P.text:SetPoint("TOPLEFT")
	P.text:SetPoint("TOPRIGHT")
	P.text:SetJustifyH("LEFT")
	P.text:SetWordWrap(true)
	if P.text.SetSpacing then P.text:SetSpacing(3) end
	content:SetScript("OnSizeChanged", function()
		P.content:SetHeight(P.text:GetStringHeight() + GAP)
	end)

	Empty(true)
	return panel
end


--[[ The bar: search, filters, count, Take all ]]--

local function PaintRun()
	if not page then return end
	local active = Run.active
	R.takeAll:SetText(active and L.MBX_STOP or L.MBX_TAKE_ALL)
	R.takeAll:SetEnabled(active or Inbox.shown > 0)
	if active then
		R.count:SetText(L.MBX_TAKING:format(Run.taken or 0))
		R.count:Show()
	elseif Inbox.total > Inbox.shown then
		R.count:SetText(L.MBX_COUNT_MORE:format(Inbox.shown, Inbox.total))
		R.count:Show()
	else
		R.count:Hide()
	end
	if R.panel and R.sel and R.panel.take:IsShown() then
		R.panel.take:SetEnabled(not active and ((R.sel.money or 0) > 0 or (R.sel.items or 0) > 0))
	end
end

local function SetFilter(key, on)
	R.filter = on and key or nil
	for other, check in pairs(R.checks) do
		if other ~= key and check:GetValue() then check:SetValue(false, true) end
	end
	FillList()
end

local function Build(p)
	page = p
	-- the bar
	R.search = UI.SearchBox(page, {width = SEARCH_W, placeholder = L.MBX_SEARCH,
		onChange = function(text)
			R.query = F.Fold(text)
			FillList()
		end})
	R.search:SetPoint("TOPLEFT")
	local anchor = R.search
	for _, spec in ipairs(FILTERS) do
		local key = spec[1]
		local check = UI.Check(page, {label = L[spec[2]], tooltip = {L[spec[2]], L[spec[2] .. "_TIP"]},
			onChange = function(value) SetFilter(key, value) end})
		check:SetPoint("LEFT", anchor, "RIGHT", PAD, 0)
		R.checks[key] = check
		anchor = check
	end
	R.takeAll = UI.Button(page, {text = L.MBX_TAKE_ALL, style = "primary", tooltip = {L.MBX_TAKE_ALL, L.MBX_TAKE_ALL_TIP},
		onClick = function()
			if Run.active then Run:Stop("user") else Run:Start() end
		end})
	R.takeAll:SetPoint("TOPRIGHT")
	R.count = UI.Label(page, nil, "Small")
	R.count:SetPoint("RIGHT", R.takeAll, "LEFT", -PAD, 0)
	local countTip = CreateFrame("Frame", nil, page)
	countTip:SetAllPoints(R.count)
	countTip:EnableMouse(true)
	countTip:SetScript("OnEnter", function(self)
		if Inbox.total > Inbox.shown and not Run.active then
			UI.ShowTooltip(self, L.MBX_COUNT_MORE:format(Inbox.shown, Inbox.total),
				L.MBX_COUNT_MORE_TIP:format(Inbox.total, Inbox.shown), "ANCHOR_BOTTOM")
		end
	end)
	countTip:SetScript("OnLeave", UI.HideTooltip)

	-- the open letter on the right, the list on the left
	local panel = BuildPanel(page)
	panel:SetPoint("TOPRIGHT", 0, -(T.size.control + GAP))
	panel:SetPoint("BOTTOMRIGHT")
	R.list = UI.List(page, {rowHeight = ROW, spacing = 2, empty = L.MBX_EMPTY,
		build = BuildRow, update = UpdateRow, onClick = ClickRow})
	R.list:SetPoint("TOPLEFT", R.search, "BOTTOMLEFT", 0, -GAP)
	R.list:SetPoint("BOTTOMRIGHT", panel, "BOTTOMLEFT", -GAP, 0)

	page:SetScript("OnShow", function()
		ns.SendShowing(false)
		F.Call(FillList)
		F.Call(PaintRun)
	end)
end

ns.Page("inbox", Build)

ns:On("Inbox", function()
	F.Call(FillList)
	F.Call(PaintRun)
end)

ns:On("Run", function() F.Call(PaintRun) end)

-- Reply (Send.lua fills the page): from the panel's button
function ns.Reply(ref)
	local index = ns.Locate(ref)
	if not index then return end
	ns.ShowTab("send")
	ns:Fire("Reply", ref, index)
end
