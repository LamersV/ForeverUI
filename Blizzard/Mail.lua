--[[
	ForeverUI - Mail: the mailbox window in our look (see Blizzard/Core.lua for the rules)

	Two windows like ours (Blizzard/Window.lua): the mailbox and the open letter, each a dark
	body, thin gold rim, a line under the title, our close button; the game's portrait as a
	medallion in the top left corner (our dark disc and gold ring, the picture made smaller;
	our painted icon in the ring in its place: the mailbox's mail_inbox or mail_send by the
	selected tab, the open letter's mail_inbox);
	the tabs as side bookmarks with an icon (Kit.SideTabBox: cyan when selected; moved). Inbox: each of the 7 letters in a
	dark row box (cyan when it is the open one, gold rim with the mouse on its item button,
	the only part of the row that takes clicks), its item in our box with the rim in the item's
	quality colour; the page arrows in square boxes with our chevrons, "Open all" in our button
	box. Send: the To / Subject boxes and the three money boxes in our input boxes, the letter
	on a dark page with its text light, the attachment slots in our boxes, the send-money / COD
	radios as our round boxes (the game's dot tinted cyan), the player's money in a dark box,
	the buttons in our button boxes, our scroll bar. Open letter: the same page and scroll bar,
	its text (letter and auction invoice) light, the attachments through Kit.ItemButton, the
	buttons in our boxes. What everything does stays the game's.

	What this client's code is (Blizzard_MailFrame, DefaultState enabled: loaded at startup,
	before PLAYER_LOGIN; Kit.WhenLoaded covers both cases):
	  * MailFrame (ButtonFrameTemplate: NineSlice, PortraitContainer.portrait (62 x 62 at the
	    container's TOPLEFT -5, 7, a circle mask anchored on it; SetPortraitToAsset only sets its
	    texture, never its alpha), Bg, TopTileStreaks, TitleContainer.TitleText, CloseButton,
	    Inset (Bg, NineSlice; re-anchored by MailFrameTab_OnClick)). Tabs MailFrameTab1 / 2
	    (FriendsFrameTabTemplate < PanelTabButtonTemplate: Left / Middle / Right, *Active,
	    *Highlight, shown / hidden by PanelTemplates_SelectTab / DeselectTab, which also move
	    the text between 2 and -3 from the tab's centre), 32 high under the window (BOTTOMLEFT
	    14, -30, the second 8 into the first); every switch goes through the global
	    MailFrameTab_OnClick (followed)
	  * InboxFrame (all the window): InboxFrameBg (the parchment), MailItem1..7
	    (MailItemTemplate, 305 x 45, stacked from TOPLEFT 13, -70: two border textures and a
	    line, Sender / Subject, ExpireTime, Button: a CheckButton (Slot in BACKGROUND, Icon,
	    IconBorder, COD texts, CheckedTexture), hidden on an empty row). InboxFrame:Update
	    (followed) shows / fills / checks them, SetItemButtonQuality on the item, the border
	    greyed on a read letter, SetEnabled on PrevPageButton / NextPageButton (square file art,
	    their PREV / NEXT text a FontString of their own). OpenAllMail (UIPanelButtonTemplate)
	  * SendMailFrame: four horizontal bars and SendMailErrorCoin (shown by the game: kept),
	    SendMailScrollFrame (ScrollFrameTemplate: its ScrollBar made by ScrollFrame_OnLoad; the
	    stationery textures are its regions, SetTexture / SetHeight by SendMailFrame_Update,
	    which also sets the frame's height and places the attachments: our boxes are anchored
	    on them, so they follow), SendMailBodyEditBox (MailTextFontNormal: dark brown),
	    SendMailNameEditBox / SendMailSubjectEditBox ($parentLeft / Middle / Right art),
	    SendMailAttachment1..16 (plain Buttons: UI-Slot-Background, the item as their normal
	    texture, IconBorder), SendMailMoney (MoneyInputFrameTemplate: SendMailMoneyGold /
	    Silver / Copper), SendMailSendMoneyButton / SendMailCODButton (UIRadioButtonTemplate:
	    file art), SendMailMoneyInset, SendMailMoneyBg (ThinGoldEdgeTemplate),
	    SendMailMoneyFrame, SendMailMailButton / SendMailCancelButton (UIPanelButtonTemplate)
	  * OpenMailFrame (ButtonFrameTemplate as MailFrame; its portrait, the letter's stationery
	    icon, set by InboxFrame:Update):
	    two horizontal bars, OpenMailScrollFrame (stationery as above, OpenMailBodyText a
	    SimpleHTML in MailTextFontNormal, OpenMailInvoiceFrame / ConsortiumMailFrame texts in
	    InvoiceTextFontNormal: nothing in the game's code sets their colour),
	    OpenMailLetterButton, OpenMailMoneyButton, OpenMailAttachmentButton1..16 (ItemButtons),
	    OpenMailReplyButton / DeleteButton / CancelButton / ReportSpamButton
	  * Hub/Mail.lua adds a recipient button beside the To box (left as it is) and, only when
	    the game has no OpenAllMail, a "Take all" button on the inbox (dressed like the game's
	    buttons when it is there)

	Taint: as every skin, only looks: our textures are made on the game's frames but kept in
	Blizzard/Window.lua's weak table; art is faded with alpha 0 (the game only sets its texture
	or shows / hides it); hooks are hooksecurefunc only (InboxFrame.Update, the globals
	MailFrameTab_OnClick (the bookmarks and the medallion's icon) and SendMailFrame_Update;
	Kit's SetItemButtonQuality); the portraits' alpha is 0 under our icon, 1 again without
	it. The only geometry of the game's we touch is the portrait texture's size and place (no
	code of the game's anchors it again; none of these frames is protected). The first pass
	waits for the end of combat.
--]]

local _, F = ...
local T = F.Theme
local Kit = F.SkinKit
local IsFrame, Fade, FadeRegions, Sliced = Kit.IsFrame, Kit.Fade, Kit.FadeRegions, Kit.Sliced

F.AddStrings({
	OPT_SKIN_MAIL = "Mailbox in ForeverUI's look",
	OPT_SKIN_MAIL_TIP = "The mailbox window (inbox, send mail and the open letter) like ForeverUI's windows: dark body, the letters, items, boxes and buttons in our look, the letter's text light on a dark page.",
	MAIL_COUNT_NONE = "No mail",
	MAIL_COUNT_ONE = "1 letter",
	MAIL_COUNT_MANY = "%d letters",
	MAIL_COUNT_MORE = "%d of %d letters shown (the rest arrive as you take these)",
}, {
	OPT_SKIN_MAIL = "Caixa de correio no visual do ForeverUI",
	OPT_SKIN_MAIL_TIP = "A janela da caixa de correio (caixa de entrada, enviar carta e a carta aberta) como as janelas do ForeverUI: fundo escuro, as cartas, os itens, as caixas e os botões no nosso visual, o texto da carta claro numa página escura.",
	MAIL_COUNT_NONE = "Nenhuma carta",
	MAIL_COUNT_ONE = "1 carta",
	MAIL_COUNT_MANY = "%d cartas",
	MAIL_COUNT_MORE = "%d de %d cartas (as outras chegam ao pegar estas)",
})

local L = F.L
local Mail = {}
local parts = Kit.parts
local window -- MailFrame
local dressed = false
local inboxChildren = 0 -- InboxFrame's children already looked at (a button added later is dressed)

local TITLE_H = 22 -- the title bar (the send view's To box starts 30 down)
local ROW_GAP = 1 -- a letter's box: 1 in from its row's top and bottom (the rows touch)
local SQUARE = 24 -- our box on the page arrows (32 x 32)
local PAGE = 4 -- the letter's page: past the scroll frame's edges
local RADIO = 14 -- our round box under a radio (16 x 16)
-- the tabs as side bookmarks (as the character window's): the first TAB_TOP under the window's
-- top right corner, each TAB_GAP under the one above, our painted icon in each (TAB_ICONS, by
-- the tab's id: MailFrameTab1 the inbox, MailFrameTab2 send; Kit.SetTabIcon), the name in a
-- tooltip
local TAB_TOP, TAB_GAP = -36, 2
-- the inbox's header (the band between the title line and the first letter, 70 down): how
-- many letters, right of the medallion, centred in the band
local COUNT_X, COUNT_Y = 60, -46
-- the letters and the bottom buttons apart: the first letter LIST_TOP down (the XML's -70), the
-- page arrows BUTTONS_Y up from the bottom (the XML's 10) and "Open all" 16 above them (26)
local LIST_TOP, BUTTONS_Y = -64, 7
local TAB_ICONS = {"mail_inbox", "mail_send"}
-- the portrait as a medallion: our disc and ring of MEDALLION px centred MEDAL_X / MEDAL_Y from
-- the window's top left corner (as the group finder's eye), the picture PORTRAIT px (its
-- circle mask is 4 px narrower and sits MASK_SHIFT px above its centre: TOPLEFT 2, 0 /
-- BOTTOMRIGHT -2, 4); dot.tga's disc is 26 of its 32 px, ring.tga's ring 25 (its opening 22);
-- our painted icon MEDAL_ICON px in place of the picture: about 70% of the ring's opening
local MEDAL_X, MEDAL_Y, MEDALLION, PORTRAIT, MASK_SHIFT = 27, -25, 44, 40, 2
local MEDAL_ICON = MEDALLION * 22 / 25 * 0.7


--[[ Pieces ]]--

-- every texture region of frame to alpha 0 but keep
local function FadeRegionsBut(frame, keep)
	if not (IsFrame(frame) and frame.GetRegions) then return end
	for _, region in ipairs({frame:GetRegions()}) do
		if region ~= keep and region:IsObjectType("Texture") then region:SetAlpha(0) end
	end
end

-- An inset of the template (Bg, NineSlice) faded.
local function FadeInset(inset)
	if not IsFrame(inset) then return end
	FadeRegions(inset)
	Fade(inset.NineSlice)
end

-- Our dark page on owner around region, outset past its edges (fill under, soft rim).
local function Page(owner, region, outset, sublevel)
	if not (IsFrame(owner) and IsFrame(region)) then return end
	local fill = Kit.Around(Sliced(owner, "fill", "BACKGROUND", sublevel, "control"), region, outset)
	Sliced(owner, "rim", "BORDER", 0, "edge"):SetAllPoints(fill)
	return fill
end

-- text in our light colour (on a dark page in place of the parchment)
local function Light(text)
	if IsFrame(text) and text.SetTextColor then text:SetTextColor(T.RGBA("text")) end
end

-- UIPanelButtonTemplate: its three pieces faded (the game gives them files only), our button box.
local function DressPanelButton(button)
	if not IsFrame(button) or parts[button] then return end
	Fade(button.Left)
	Fade(button.Middle)
	Fade(button.Right)
	Fade(button:GetHighlightTexture())
	local fill = Sliced(button, "fill", "BACKGROUND", -8, "raised")
	fill:SetAllPoints(button)
	Sliced(button, "rim", "BORDER", -8, "rimSoft"):SetAllPoints(fill)
	Sliced(button, "rim", "HIGHLIGHT", 0, "rimStrong"):SetAllPoints(fill)
	parts[button] = fill
end

local function IsPanelButton(frame)
	return IsFrame(frame) and frame:IsObjectType("Button")
		and IsFrame(frame.Left) and IsFrame(frame.Middle) and IsFrame(frame.Right)
end

-- An edit box with Left / Middle / Right art (by key or as $parentLeft...): the art faded, our
-- input box where it was. Without that art the box stays the game's.
local function DressInput(box)
	if not IsFrame(box) or parts[box] then return end
	local name = box.GetName and box:GetName()
	local function Piece(key)
		local piece = box[key]
		if not IsFrame(piece) and name then piece = _G[name .. key] end
		return IsFrame(piece) and piece or nil
	end
	local left, middle, right = Piece("Left"), Piece("Middle"), Piece("Right")
	if not (left and right) then return end
	Fade(left)
	Fade(middle)
	Fade(right)
	local fill = Sliced(box, "fill", "BACKGROUND", -8, "control")
	fill:SetPoint("TOPLEFT", left, "TOPLEFT")
	fill:SetPoint("BOTTOMRIGHT", right, "BOTTOMRIGHT")
	Sliced(box, "rim", "BORDER", -8, "edge"):SetAllPoints(fill)
	parts[box] = fill
end

-- The rim of a slot of ours in the colour the game gives the item's border (shown for a
-- quality; greyed by the game on a read letter), else ours.
local function PaintSlot(button)
	local rim = parts[button]
	if not IsFrame(rim) then return end
	local border = button.IconBorder
	if IsFrame(border) and border:IsShown() then
		Kit.PaintQualityRim(rim, border:GetVertexColor())
	else
		rim:SetVertexColor(T.RGBA("rimSoft"))
	end
end

-- An item slot that is no ItemButton of Kit's kind (the inbox's letter button: painted again
-- on every inbox update, as the game hides its border without SetItemButtonQuality; a send
-- slot: its item is its normal texture): the slot art (BACKGROUND) and the quality border
-- faded, the icon cropped in our box (around the button when the icon is its normal texture).
local function DressSlot(button, icon, outset)
	if not IsFrame(button) or parts[button] then return end
	for _, region in ipairs({button:GetRegions()}) do
		if region ~= icon and region:IsObjectType("Texture") and region:GetDrawLayer() == "BACKGROUND" then
			region:SetAlpha(0)
		end
	end
	Fade(button.IconBorder)
	local highlight = button:GetHighlightTexture()
	if highlight then
		highlight:SetDesaturated(true)
		highlight:SetVertexColor(T.RGBA("gold"))
	end
	if IsFrame(icon) then icon:SetTexCoord(Kit.CROP, 1 - Kit.CROP, Kit.CROP, 1 - Kit.CROP) end
	parts[button] = Kit.IconBox(button, IsFrame(icon) and icon or button, outset)
	PaintSlot(button)
end


--[[ Window: body, medallion, tabs ]]--

-- The portrait (a texture of PortraitContainer, frame level 400) made smaller in the corner,
-- our dark disc under it and our gold ring over its edge (frames of ours one level under / over
-- the container; they take no mouse); our painted icon on the ring's frame, under the ring
-- (PaintMedallion).
local function Medallion(frame)
	local container = frame.PortraitContainer
	local portrait = IsFrame(container) and container.portrait
	if not (IsFrame(portrait) and portrait:IsObjectType("Texture")) or parts[container] then return end
	local level = container:GetFrameLevel()
	local under = CreateFrame("Frame", nil, frame)
	under:SetFrameLevel(math.max(0, level - 1))
	under:SetAllPoints(container)
	local disc = under:CreateTexture(nil, "BACKGROUND")
	disc:SetTexture(T.Texture("dot"))
	disc:SetSize(MEDALLION * 32 / 26, MEDALLION * 32 / 26)
	disc:SetPoint("CENTER", frame, "TOPLEFT", MEDAL_X, MEDAL_Y)
	disc:SetVertexColor(T.RGBA("window"))
	local over = CreateFrame("Frame", nil, frame)
	over:SetFrameLevel(level + 1)
	over:SetAllPoints(container)
	local ring = over:CreateTexture(nil, "OVERLAY")
	ring:SetTexture(T.Texture("ring"))
	ring:SetSize(MEDALLION * 32 / 25, MEDALLION * 32 / 25)
	ring:SetPoint("CENTER", disc, "CENTER")
	ring:SetVertexColor(T.RGBA("rim"))
	local icon = over:CreateTexture(nil, "ARTWORK")
	icon:SetSize(MEDAL_ICON, MEDAL_ICON)
	icon:SetPoint("CENTER", disc, "CENTER")
	icon:SetTexCoord(0, 1, 0, 1)
	icon:Hide()
	parts[container] = {under = under, icon = icon}
	portrait:ClearAllPoints()
	portrait:SetSize(PORTRAIT, PORTRAIT)
	portrait:SetPoint("CENTER", frame, "TOPLEFT", MEDAL_X, MEDAL_Y - MASK_SHIFT)
end

-- Our painted icon (Media/Tabs/<name>.tga) in frame's medallion, the game's portrait faded; no
-- name: ours hidden, the portrait's alpha back to 1 (as before: this file never set it).
local function PaintMedallion(frame, name)
	local container = IsFrame(frame) and frame.PortraitContainer
	local refs = IsFrame(container) and parts[container]
	local portrait = IsFrame(container) and container.portrait
	if type(refs) ~= "table" or not refs.icon or not IsFrame(portrait) then return end
	if name then
		refs.icon:SetTexture(F.media .. "Media\\Tabs\\" .. name)
		refs.icon:Show()
		portrait:SetAlpha(0)
	else
		refs.icon:Hide()
		portrait:SetAlpha(1)
	end
end

-- One of the two windows: our body, its art faded (the portrait kept for the medallion), the
-- title and the close button.
local function DressFrame(frame)
	Kit.Body(frame, TITLE_H)
	Fade(frame.NineSlice)
	FadeRegions(frame) -- Bg, TopTileStreaks (and the open letter's two bars)
	FadeInset(frame.Inset)
	F.Call(Medallion, frame)
	Kit.Title(frame)
	Kit.TitleButton(frame.CloseButton, Kit.TITLE_RIGHT, "close")
end

local function EachTab(fn)
	for i = 1, window.numTabs or 2 do
		local tab = _G["MailFrameTab" .. i]
		if IsFrame(tab) then fn(tab) end
	end
end

local function PaintTabs()
	local selected = window.selectedTab -- (PanelTemplates_SetTab's, read only)
	EachTab(function(tab)
		Kit.PaintTabBox(parts[tab], selected == tab:GetID())
	end)
	F.Call(PaintMedallion, window, TAB_ICONS[selected])
end

-- The tabs (bottom left in the game, XML anchors only) as a column of bookmarks on the window's
-- right edge, each as wide as its bookmark (PanelTemplates_TabResize sets the width again on
-- show: followed). Out of combat; a plain Button, never protected.
local function PlaceTabs()
	if InCombatLockdown() then return end
	local above
	EachTab(function(tab)
		if tab:IsProtected() then return end
		tab:ClearAllPoints()
		if above then
			tab:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -TAB_GAP)
		else
			tab:SetPoint("TOPLEFT", window, "TOPRIGHT", 0, TAB_TOP)
		end
		tab:SetSize(Kit.SIDE_TAB_WIDTH, Kit.SIDE_TAB_HEIGHT)
		above = tab
	end)
end

local tabNames = setmetatable({}, {__mode = "k"}) -- tab -> its name (the tab's own text is emptied)

local function TabTooltip(tab)
	local text = tabNames[tab]
	if type(text) ~= "string" or text == "" then return end
	GameTooltip:SetOwner(tab, "ANCHOR_RIGHT")
	GameTooltip:SetText(text)
	GameTooltip:Show()
end

-- A side bookmark (Kit.SideTabBox: cyan when selected) with our icon; the tab's art and its
-- name out of sight (the name shows in the tooltip).
local function DressTab(tab)
	if parts[tab] then return end
	FadeRegions(tab) -- the tab art, its active art and its highlight
	-- the name kept for the tooltip and the tab's text emptied (an alpha did not hold: each state
	-- change sets the button's font object again, its alpha with it). The game sets these texts
	-- only from the XML (INBOX, SENDMAIL).
	tabNames[tab] = tab:GetText()
	tab:SetText("")
	local box = Kit.SideTabBox(tab, 0, true)
	local name = TAB_ICONS[tab:GetID()]
	if name then Kit.SetTabIcon(box, name) end
	parts[tab] = box
	-- (the selected tab is disabled: motion scripts only while enabled, as the game's own)
	tab:HookScript("OnEnter", TabTooltip)
	tab:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

local function DressTabs()
	EachTab(function(tab) F.Call(DressTab, tab) end)
	PlaceTabs()
	PaintTabs()
	if type(_G.MailFrameTab_OnClick) == "function" then
		hooksecurefunc("MailFrameTab_OnClick", function() F.Call(PaintTabs) end)
	end
	if type(_G.PanelTemplates_TabResize) == "function" then
		hooksecurefunc("PanelTemplates_TabResize", function(tab)
			if parts[tab] and type(tab.GetName) == "function" and (tab:GetName() or ""):find("^MailFrameTab") then
				F.Call(PlaceTabs)
			end
		end)
	end
end


--[[ Inbox ]]--

-- A page arrow: its art faded, our square box and our chevron (dimmed while disabled).
local function DressPage(button, direction)
	if not IsFrame(button) or parts[button] then return end
	Fade(button:GetNormalTexture())
	Fade(button:GetPushedTexture())
	Fade(button:GetDisabledTexture())
	Fade(button:GetHighlightTexture())
	local fill = Sliced(button, "fill", "BACKGROUND", -8, "raised")
	fill:SetSize(SQUARE, SQUARE)
	fill:SetPoint("CENTER")
	Sliced(button, "rim", "BORDER", -8, "rimSoft"):SetAllPoints(fill)
	Sliced(button, "rim", "HIGHLIGHT", 0, "rimStrong"):SetAllPoints(fill)
	local chevron = Kit.Glyph(button, "chevron", 10, "OVERLAY", 1, "text")
	chevron:SetPoint("CENTER", fill)
	Kit.PointChevron(chevron, direction)
	parts[button] = chevron
end

local function PaintPage(button)
	local chevron = IsFrame(button) and parts[button]
	if not IsFrame(chevron) then return end
	chevron:SetVertexColor(T.RGBA(button:IsEnabled() and "text" or "textDisabled"))
end

-- A letter's row: its art faded, our row box (a cyan wash and rim on the open letter's, set by
-- PaintRows), a gold rim over it with the mouse on the item button (its HIGHLIGHT layer), the
-- item in our box.
local function DressRow(row)
	local button = row.Button
	if not IsFrame(button) or parts[row] then return end
	FadeRegions(row) -- the two border textures and the line under the row
	local fill = Sliced(row, "fill", "BACKGROUND", -8, "surface")
	fill:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -ROW_GAP)
	fill:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 0, ROW_GAP)
	local wash = Sliced(row, "fill", "BACKGROUND", -7, "accentSoft")
	wash:SetAllPoints(fill)
	wash:Hide()
	local rim = Sliced(row, "rim", "BORDER", -8, "edge")
	rim:SetAllPoints(fill)
	Sliced(button, "rim", "HIGHLIGHT", 1, "rimStrong"):SetAllPoints(fill)
	Fade(button:GetCheckedTexture()) -- (the open letter is our cyan row)
	DressSlot(button, button.Icon, 1)
	parts[row] = {wash = wash, rim = rim, button = button}
end

local function EachRow(fn)
	for i = 1, _G.INBOXITEMS_TO_DISPLAY or 7 do
		local row = _G["MailItem" .. i]
		if IsFrame(row) then fn(row) end
	end
end

-- the buttons on the inbox (the game's "Open all", or Hub/Mail.lua's "Take all", made on the
-- first MAIL_SHOW): looked at again when InboxFrame has more children
local function DressInboxButtons()
	local inbox = _G.InboxFrame
	local count = inbox:GetNumChildren()
	if count == inboxChildren then return end
	inboxChildren = count
	for _, child in ipairs({inbox:GetChildren()}) do
		if IsPanelButton(child) and not parts[child] then F.Call(DressPanelButton, child) end
	end
end

local function PaintRows()
	EachRow(function(row)
		local box = parts[row]
		if type(box) ~= "table" or not box.rim then return end
		local button = box.button
		local open = button:IsShown() and button:GetChecked() and true or false
		box.wash:SetShown(open)
		box.rim:SetVertexColor(T.RGBA(open and "accent" or "edge"))
		PaintSlot(button)
	end)
end

-- the inbox's header: how many letters (all of them when the server holds more than it sent)
local countText
local function PaintCount()
	if not countText or type(GetInboxNumItems) ~= "function" then return end
	local shown, total = GetInboxNumItems()
	shown, total = tonumber(shown) or 0, tonumber(total) or 0
	if total > shown then
		countText:SetFormattedText(L.MAIL_COUNT_MORE, shown, total)
	elseif shown == 0 then
		countText:SetText(L.MAIL_COUNT_NONE)
	elseif shown == 1 then
		countText:SetText(L.MAIL_COUNT_ONE)
	else
		countText:SetFormattedText(L.MAIL_COUNT_MANY, shown)
	end
end

local function AfterInbox()
	local inbox = _G.InboxFrame
	F.Call(PaintCount)
	F.Call(PaintRows)
	F.Call(PaintPage, inbox.PrevPageButton)
	F.Call(PaintPage, inbox.NextPageButton)
	F.Call(DressInboxButtons)
end

-- More room between the last letter and the buttons (XML anchors only, never set by the game's
-- code; plain frames, moved out of combat)
local function SpreadInbox(inbox)
	if InCombatLockdown() then return end
	local function Move(frame, point, relative, x, y)
		if not IsFrame(frame) or frame:IsProtected() then return end
		frame:ClearAllPoints()
		frame:SetPoint(point, inbox, relative, x, y)
	end
	Move(_G.MailItem1, "TOPLEFT", "TOPLEFT", 13, LIST_TOP)
	Move(inbox.PrevPageButton, "BOTTOMLEFT", "BOTTOMLEFT", 14, BUTTONS_Y)
	Move(inbox.NextPageButton, "BOTTOMRIGHT", "BOTTOMRIGHT", -14, BUTTONS_Y)
	Move(_G.OpenAllMail, "CENTER", "BOTTOM", 0, BUTTONS_Y + 16)
end

local function DressInbox()
	local inbox = _G.InboxFrame
	FadeRegions(inbox) -- the parchment
	countText = inbox:CreateFontString(nil, "OVERLAY")
	countText:SetFontObject(T.font.BodyMuted)
	countText:SetPoint("LEFT", window, "TOPLEFT", COUNT_X, COUNT_Y)
	countText:SetPoint("RIGHT", window, "TOPRIGHT", -16, COUNT_Y)
	countText:SetJustifyH("LEFT")
	countText:SetWordWrap(false)
	EachRow(function(row) F.Call(DressRow, row) end)
	F.Call(DressPage, inbox.PrevPageButton, "left")
	F.Call(DressPage, inbox.NextPageButton, "right")
	F.Call(SpreadInbox, inbox)
	AfterInbox()
	if type(inbox.Update) == "function" then hooksecurefunc(inbox, "Update", AfterInbox) end
end


--[[ Send ]]--

-- our round box under a radio (its art faded), the game's checked dot tinted cyan
local function DressRadio(button)
	if not IsFrame(button) or parts[button] then return end
	Fade(button:GetNormalTexture())
	Fade(button:GetPushedTexture())
	Fade(button:GetHighlightTexture())
	local disc = button:CreateTexture(nil, "BACKGROUND", nil, -8)
	disc:SetTexture(T.Texture("dot"))
	disc:SetSize(RADIO * 32 / 26, RADIO * 32 / 26)
	disc:SetPoint("CENTER")
	disc:SetVertexColor(T.RGBA("control"))
	for _, layer in ipairs({"BORDER", "HIGHLIGHT"}) do
		local ring = button:CreateTexture(nil, layer, nil, -8)
		ring:SetTexture(T.Texture("ring"))
		ring:SetSize(RADIO * 32 / 25, RADIO * 32 / 25)
		ring:SetPoint("CENTER")
		ring:SetVertexColor(T.RGBA(layer == "BORDER" and "edge" or "edgeHover"))
	end
	local checked = button:GetCheckedTexture()
	if checked then
		checked:SetDesaturated(true)
		checked:SetVertexColor(T.RGBA("accent"))
	end
	parts[button] = disc
end

local function EachAttachment(list, fn)
	if type(list) ~= "table" then return end
	for _, button in ipairs(list) do
		if IsFrame(button) then fn(button) end
	end
end

local function PaintSend()
	local send = _G.SendMailFrame
	EachAttachment(send.SendMailAttachments, PaintSlot)
end

local function DressSend()
	local send = _G.SendMailFrame
	FadeRegionsBut(send, _G.SendMailErrorCoin) -- the four bars (the error's coin is shown by the game)
	local scroll = _G.SendMailScrollFrame
	if IsFrame(scroll) then
		FadeRegions(scroll) -- the stationery
		Page(send, scroll, PAGE, -8)
		F.Call(Kit.ScrollBar, scroll.ScrollBar)
	end
	Light(_G.SendMailBodyEditBox)
	F.Call(DressInput, _G.SendMailNameEditBox)
	F.Call(DressInput, _G.SendMailSubjectEditBox)
	for _, coin in ipairs({"Gold", "Silver", "Copper"}) do
		F.Call(DressInput, _G["SendMailMoney" .. coin])
	end
	F.Call(DressRadio, _G.SendMailSendMoneyButton)
	F.Call(DressRadio, _G.SendMailCODButton)
	FadeInset(_G.SendMailMoneyInset)
	local money = _G.SendMailMoneyBg
	if IsFrame(money) then
		FadeRegions(money) -- the thin gold edge
		Page(money, money, 0, -8)
	end
	EachAttachment(send.SendMailAttachments, function(button) F.Call(DressSlot, button, nil, 1) end)
	F.Call(DressPanelButton, _G.SendMailMailButton)
	F.Call(DressPanelButton, _G.SendMailCancelButton)
	if type(_G.SendMailFrame_Update) == "function" then
		hooksecurefunc("SendMailFrame_Update", function() F.Call(PaintSend) end)
	end
end


--[[ Open letter ]]--

-- the letter's text (a SimpleHTML: its colour with or without a text type, as the client takes it)
local function LightLetter(body)
	if not (IsFrame(body) and body.SetTextColor) then return end
	local r, g, b, a = T.RGBA("text")
	if not pcall(body.SetTextColor, body, r, g, b, a) then pcall(body.SetTextColor, body, "P", r, g, b, a) end
end

local INVOICE_TEXTS = {"OpenMailInvoiceItemLabel", "OpenMailInvoicePurchaser", "OpenMailInvoiceSalePrice",
	"OpenMailInvoiceDeposit", "OpenMailInvoiceHouseCut", "OpenMailInvoiceAmountReceived",
	"OpenMailInvoiceNotYetSent", "OpenMailInvoiceMoneyDelay"}
local CONSORTIUM_TEXTS = {"OpeningText", "CrafterText", "CommissionReceived", "CrafterNote", "ConsortiumNote"}

local function DressOpen()
	local open = _G.OpenMailFrame
	F.Call(DressFrame, open)
	F.Call(PaintMedallion, open, "mail_inbox") -- (the letter's stationery icon varies: ours always)
	local scroll = _G.OpenMailScrollFrame
	if IsFrame(scroll) then
		FadeRegions(scroll) -- the stationery
		Page(parts[open], scroll, PAGE, -4) -- (on our body: the window has no other layer under it)
		F.Call(Kit.ScrollBar, scroll.ScrollBar)
	end
	LightLetter(_G.OpenMailBodyText)
	for _, name in ipairs(INVOICE_TEXTS) do Light(_G[name]) end
	local sale = _G.OpenMailSalePriceMoneyFrame
	if IsFrame(sale) then Light(sale.Count) end
	local consortium = _G.ConsortiumMailFrame
	if IsFrame(consortium) then
		for _, key in ipairs(CONSORTIUM_TEXTS) do Light(consortium[key]) end
	end
	F.Call(Kit.ItemButton, _G.OpenMailLetterButton)
	F.Call(Kit.ItemButton, _G.OpenMailMoneyButton)
	EachAttachment(open.OpenMailAttachments, function(button) F.Call(Kit.ItemButton, button) end)
	for _, name in ipairs({"OpenMailReplyButton", "OpenMailDeleteButton", "OpenMailCancelButton", "OpenMailReportSpamButton"}) do
		F.Call(DressPanelButton, _G[name])
	end
end


--[[ Setup ]]--

local function Setup()
	if dressed then return end
	window = _G.MailFrame
	-- not the frames we know: nothing is touched
	if not (IsFrame(window) and IsFrame(_G.InboxFrame) and IsFrame(_G.SendMailFrame)
		and IsFrame(_G.OpenMailFrame) and IsFrame(_G.MailItem1)) then
		return
	end
	if InCombatLockdown() then
		F:RegisterEventOnce("PLAYER_REGEN_ENABLED", function() F.Call(Setup) end)
		return
	end
	dressed = true

	-- (each part on its own: one that fails leaves the others dressed)
	F.Call(DressFrame, window)
	F.Call(DressTabs)
	F.Call(DressInbox)
	F.Call(DressSend)
	F.Call(DressOpen)
end

function Mail.Apply()
	Kit.WhenLoaded("Blizzard_MailFrame", function() Kit.OutOfCombat(Setup) end)
end

F.Skins:Register("mail", Mail)
