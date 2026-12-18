--[[
	ForeverUI - Dialogue: the window and its page (the API: Blizzard/Dialogue/Core.lua)

	The window (UI.Window with the medallion), the page's scroll area and what the pages put in
	it (paragraphs, the NPC's words, sections, objectives, pooled frames), and a page's life:
	D.Open clears it, D.Finish sizes the window and fades the page in, D.Close and D.OnHidden
	end it. Build asks Header.lua and Footer.lua for their parts (header, footer, then the page).
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local UI = F.UI
local D = F.Dialogue
local ui = D.ui

local WIDTH = 560
local PAD = T.space.lg -- (the window's own padding: given to UI.Window)
local BAR, GAP, FOOTER_H = D.BAR, D.GAP, D.FOOTER_H
local MIN_BODY, MAX_BODY = 140, 520
local INDENT = 16 -- the speech and the objectives, right of their bar / diamond
-- the medallion's painted icon per page (UI.Window's opts.medallion): talk, or the quest's state
local MEDALLION = {
	gossip = "Media/Dialogue/gossip_talk", greeting = "Media/Dialogue/gossip_talk",
	detail = "Map/Media/Pins/quest_available", progress = "Map/Media/Pins/quest_turnin_incomplete",
	complete = "Map/Media/Pins/quest_turnin",
}

local window, header, body, area, content
local y = 0
local texts = {}   -- pooled font strings: {free = {}, used = {}}
local regions = {} -- pooled textures and lines of the page: [kind] = {free = {}, used = {}}
local serial = 0
local quietHide -- a hide asked by the game (its interaction is already over)

-- "Missões" -> "MISSÕES": string.upper leaves the accented letters (UTF-8, two bytes) alone
local function Upper(text)
	return (text:upper():gsub("\195([\160-\190])", function(low)
		local b = low:byte()
		if b == 183 then return nil end -- (the division sign has no capital)
		return "\195" .. string.char(b - 32)
	end))
end

local function Build()
	local db = D.db()
	window = UI.Window({name = "ForeverUIDialogue", title = "", width = WIDTH, height = 360,
		store = db, key = "dialoguePosition", strata = "HIGH", medallion = MEDALLION.gossip, padding = PAD,
		onClose = function() D.OnHidden() end})
	D.window = window

	-- the quest's kind stripe, the NPC's face in the title bar and the header (Header.lua)
	header = D.BuildHeader(window)
	local root = window.content
	-- the note and the buttons (Footer.lua)
	local footer = D.BuildFooter(root)

	body = CreateFrame("Frame", nil, root)
	body:SetPoint("BOTTOMLEFT", footer, "TOPLEFT", 0, GAP * 2)
	body:SetPoint("BOTTOMRIGHT", footer, "TOPRIGHT", 0, GAP * 2)
	area, content = UI.ScrollArea(body)
	area:SetPoint("TOPLEFT")
	area:SetPoint("BOTTOMRIGHT", -BAR, 0)
	D.content = content
	ui.body, ui.area = body, area

	local fade = content:CreateAnimationGroup()
	local alpha = fade:CreateAnimation("Alpha")
	alpha:SetFromAlpha(0)
	alpha:SetToAlpha(1)
	alpha:SetDuration(0.18)
	alpha:SetSmoothing("OUT")
	content.fade = fade

	D.Keyboard(window, function(key) return D.HandleKey(key) end)
end

-- the page's text width
function D.Width()
	return WIDTH - PAD * 2 - BAR - 4
end

function D.Y() return y end
function D.Gap(px) y = y + (px or GAP) end

local function Text()
	local fs = tremove(texts)
	if not fs then
		fs = content:CreateFontString(nil, "OVERLAY")
		fs:SetJustifyH("LEFT")
		fs:SetWordWrap(true)
	end
	texts.used = texts.used or {}
	texts.used[#texts.used + 1] = fs
	fs:ClearAllPoints()
	fs:Show()
	return fs
end

-- a pooled texture / line of the page (make() once), shown, points cleared; released by D.Open
local function Region(kind, make)
	local pool = regions[kind]
	if not pool then
		pool = {free = {}, used = {}}
		regions[kind] = pool
	end
	local region = tremove(pool.free) or make()
	pool.used[#pool.used + 1] = region
	region:ClearAllPoints()
	region:Show()
	return region
end

function D.Paragraph(text, font, color, x)
	if not text or text == "" then return end
	local fs = Text()
	local object = T.font[font or "Reading"]
	fs:SetFontObject(object)
	-- (a pooled string keeps the colour its last use set: always set one)
	if color then fs:SetTextColor(D.RGB(color)) else fs:SetTextColor(object:GetTextColor()) end
	fs:SetWidth(D.Width() - (x or 0))
	fs:SetText(text)
	fs:SetPoint("TOPLEFT", content, "TOPLEFT", x or 0, -y)
	y = y + math.ceil(fs:GetStringHeight()) + GAP
	return fs
end

local function QuoteBar()
	local bar = content:CreateTexture(nil, "ARTWORK")
	bar:SetWidth(2)
	bar:SetColorTexture(D.RGB("rim", 0.6))
	return bar
end

-- the NPC's words: warm text, indented, a gold bar along its left
function D.Quote(text)
	if not text or text == "" then return end
	local top = y
	local fs = D.Paragraph(text, "Reading", "speech", INDENT)
	local bar = Region("quoteBar", QuoteBar)
	bar:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -top)
	bar:SetHeight(math.max(1, math.ceil(fs:GetStringHeight())))
	return fs
end

local function SectionLine()
	return Skin.Line(content, "rimSoft")
end

-- a section: small gold upper-case title, a thin line to the right edge
function D.Section(text)
	if not text or text == "" then return end
	if y > 0 then D.Gap(GAP) end
	local fs = Text()
	fs:SetFontObject(T.font.Caps)
	fs:SetTextColor(T.RGBA("rim", 1))
	fs:SetWidth(D.Width())
	fs:SetText(Upper(text))
	local w = math.min(D.Width() - 20, math.ceil(fs:GetUnboundedStringWidth()) + 2)
	fs:SetWidth(w)
	fs:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -y)
	local line = Region("sectionLine", SectionLine)
	line:SetPoint("LEFT", fs, "RIGHT", 8, 0)
	line:SetWidth(math.max(1, D.Width() - w - 8))
	y = y + math.ceil(fs:GetStringHeight()) + 6
	return fs
end
D.Heading = D.Section

-- a 45-degree square: a Line as long as it is thick (a texture cannot turn its own quad)
local DIAMOND = 6
local function Diamond()
	local mark
	if content.CreateLine then
		mark = content:CreateLine(nil, "OVERLAY")
		mark:SetThickness(DIAMOND)
	else
		mark = content:CreateTexture(nil, "OVERLAY")
		mark:SetSize(5, 5)
	end
	mark:SetColorTexture(T.RGBA("rim", 1))
	mark.isLine = content.CreateLine ~= nil
	return mark
end

-- an objective: a small gold diamond, the text indented after it
function D.Bullet(text, color)
	if not text or text == "" then return end
	local fs = Text()
	local object = T.font.Reading
	fs:SetFontObject(object)
	if color then fs:SetTextColor(D.RGB(color)) else fs:SetTextColor(object:GetTextColor()) end
	fs:SetWidth(D.Width() - INDENT)
	fs:SetText(text)
	fs:SetPoint("TOPLEFT", content, "TOPLEFT", INDENT, -y)

	local _, size = object:GetFont()
	local cx, cy = 4, y + math.floor((size or 13) / 2 + 1) -- (the middle of the first line)
	local mark = Region("diamond", Diamond)
	if mark.isLine then
		local a = DIAMOND / (2 * math.sqrt(2))
		mark:SetStartPoint("TOPLEFT", content, cx - a, -cy - a)
		mark:SetEndPoint("TOPLEFT", content, cx + a, -cy + a)
	else
		mark:SetPoint("CENTER", content, "TOPLEFT", cx, -cy)
	end
	y = y + math.ceil(fs:GetStringHeight()) + T.space.xs + 2
	return fs
end

function D.Place(frame, height, x)
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", content, "TOPLEFT", x or 0, -y)
	y = y + (height or frame:GetHeight()) + GAP
	return frame
end

function D.Pool(key, create)
	D.pools[key] = D.pools[key] or {create = create, free = {}, used = {}}
end

function D.Get(key)
	local pool = D.pools[key]
	local frame = tremove(pool.free)
	if not frame then frame = pool.create(content) end
	pool.used[#pool.used + 1] = frame
	frame:SetParent(content)
	frame:ClearAllPoints()
	frame:Show()
	return frame
end

local function Release()
	for _, pool in pairs(D.pools) do
		for i = #pool.used, 1, -1 do
			local frame = pool.used[i]
			frame:Hide()
			pool.free[#pool.free + 1] = frame
			pool.used[i] = nil
		end
	end
	for _, pool in pairs(regions) do
		for i = #pool.used, 1, -1 do
			local region = pool.used[i]
			region:Hide()
			pool.free[#pool.free + 1] = region
			pool.used[i] = nil
		end
	end
	for i = #(texts.used or {}), 1, -1 do
		local fs = texts.used[i]
		fs:Hide()
		fs:SetText("")
		texts[#texts + 1] = fs
		texts.used[i] = nil
	end
	y = 0
end


--[[ A page's life ]]--

local keptScroll -- the scroll of a page built again (D.Open's keep), put back by D.Finish

-- keep: the page shown built again (its data changed), not a new one
function D.Open(kind, unit, keep)
	if not window then Build() end
	serial = serial + 1
	keptScroll = keep and (area:GetVerticalScroll() or 0) or nil
	if D.kind == "gossip" or D.kind == "greeting" then
		if kind == "detail" or kind == "progress" or kind == "complete" then D.fromGossip = true end
	end
	D.kind, D.unit = kind, unit
	D.npcName = unit and UnitName(unit) or nil
	Release()
	D.ResetFooter(keep) -- (Footer.lua: the keys, the note; Space held back again unless keep)
	D.SetStripe(nil)
	D.SetHeader(nil)
	area:SetVerticalScroll(0)

	D.Portrait(window.face, unit)
	window:SetMedallion(MEDALLION[kind] or MEDALLION.gossip)
	window:Show()
	return serial
end

function D.Finish()
	content:SetHeight(math.max(1, y))
	local bodyH = math.min(MAX_BODY, math.max(MIN_BODY, y))
	local headerH = header:IsShown() and (header:GetHeight() + GAP * 1.5) or 0
	window:SetHeight(window.fuiBarHeight + PAD * 2 + headerH + bodyH + GAP * 2 + FOOTER_H)
	content:SetWidth(D.Width())
	if keptScroll then
		-- the same page built again: no fade, the scroll where it was
		content.fade:Stop()
		content:SetAlpha(1)
		if keptScroll > 0 then
			area:SetVerticalScroll(math.min(keptScroll, area:GetVerticalScrollRange() or keptScroll))
		end
		keptScroll = nil
	elseif D.db().dialogueMotion then
		content.fade:Stop()
		content.fade:Play()
	end
end

-- The player is clicking in the window (the left button held over it): a rebuild now would hide
-- the row or card under the mouse and the click would be lost. The pages wait for it to end.
function D.Pressing()
	return window ~= nil and window:IsShown() and IsMouseButtonDown("LeftButton") and window:IsMouseOver()
end

function D.Close()
	if window and window:IsShown() then window:Hide() end
end

-- the window hid: by the player (end the game's interaction) or by the game (quietHide)
function D.OnHidden()
	D.StopTicker()
	local kind = D.kind
	D.kind, D.fromGossip = nil, nil
	if quietHide then return end
	if kind == "gossip" then
		C_GossipInfo.CloseGossip()
	elseif kind then
		CloseQuest()
		if C_GossipInfo and C_GossipInfo.CloseGossip then C_GossipInfo.CloseGossip() end
	end
end

-- the game ended the interaction: hide a moment later unless another page opens meanwhile
-- (accepting a quest picked from the gossip list: QUEST_FINISHED, then GOSSIP_SHOW)
function D.HideSoon()
	local mine = serial
	C_Timer.After(0.15, function()
		if serial == mine then D.HideQuietly() end
	end)
end

-- hides the window without ending the game's interaction (over already, or another one goes on)
function D.HideQuietly()
	if not (window and window:IsShown()) then return end
	quietHide = true
	window:Hide()
	quietHide = nil
end
