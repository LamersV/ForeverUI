--[[
	Chat skin: the whole chat in the look of the design system (docs/DESIGN.md), as one family
	of rounded dark boxes (Theme/Skin.lua: the same nine-sliced fill and rim, so the same
	stroke and corner radius everywhere): the tab strip, the channel bar (ChatBar.lua), the
	chat window and the input box under it. Gold is structure; the cyan accent marks a state.

	  * one rim for the whole family: the soft gold rim ("rimSoft") at rest, the window gold
	    ("rim") while the mouse is over the chat (the game's own fade in and out of the chat,
	    FCF_FadeInChatFrame / FCF_FadeOutChatFrame, eased in 0.15 s and out in 0.6 s). The
	    tab strip and the channel bar follow the dock (ChatFrame1), a window out of the dock
	    and its own strip follow that window
	  * edges: the strip starts on the window box's left edge, the channel bar ends on its
	    right edge, both 20 px tall and centered on the tabs' text; the input box is as wide
	    as the window box, 2 px under it (the space between the strips and the box)
	  * tabs: the selected tab has light text and the cyan line under it, the others muted
	    grey text, a tab flashing for a new message gold text; a soft gold light under the
	    mouse. Text, light and line ignore the game's tab fade (0.2 for a tab at rest), so
	    every tab stays readable; the strip ignores it too and stays as solid as the bar
	  * chat window: the game's background and frame give way to the box (3 px past the
	    game's background left and right, so the text no longer touches the rim); its fill
	    keeps the opacity the player chose for the window (never under 0.4) and the game's
	    fade on hover
	  * input box: idle, a calm dark box with the family's rim and a placeholder ("Enter to
	    chat"); while typing, a darker fill and the rim in the colour of the channel being
	    typed to (guild green, party blue...). The channel's header ("Guild:") keeps the
	    colour the game gives it

	Verified in the game's code (Blizzard_ChatFrameBase, Mainline files on this client):
	  * why the input looked faded: with the chat style "im" (the default) the edit box stays
	    shown when idle and ChatFrameEditBoxMixin:Deactivate sets its alpha to 0.35
	    (ChatFrameUtil.ActivateChat puts it back to 1). Our box was a child of the edit box,
	    so it was drawn at 0.35 too: a 10% white rim times 0.35 is invisible and the fill a
	    grey wash. The box now ignores its parent's alpha (it still hides with the edit box:
	    in the "classic" style the game hides the edit box when idle, and so the box)
	  * the tabs' fade: FCF_FadeIn/OutChatFrame fade each tab to the alphas of
	    ChatFrameUtil.GetTabAlphas (selected 1 / 0.4, other 0.6 / 0.2, alerting 1 / 1); the
	    old strip was a child of the first tab, so its rim and the tabs' text dimmed with it
	    while the bar and the window box stayed solid: three different rims
	  * the tabs sit on the dock, whose bottom is the background's top; the text is 5 px
	    under the middle of a 32 px tab, so the strip (centered on it) ends 1 px over the
	    background and the box's top (1 px under the background's top) leaves 2 px

	Taint: the game's frames only get looks: their textures emptied (SetTexture(nil), never
	moved or hidden: their places, sizes and opacity keep working for the game and for the
	other modules), the colour and the "ignore parent alpha" of the tabs' text, hooks with
	hooksecurefunc / HookScript. What this module keeps is in its own tables, never in a
	field of a game's frame. The new message glow of the tabs is kept (tinted gold).
	Switching the skin off takes a /reload.
--]]

local _, F = ...
local ns = F.Hub
local T = F.Theme
local Skin = T.Skin

F.AddStrings({
	CHAT_INPUT_HINT = "%s to chat",
	CHAT_INPUT_CLICK = "Click to chat",
}, {
	CHAT_INPUT_HINT = "%s para conversar",
	CHAT_INPUT_CLICK = "Clique para conversar",
})

local L = F.L

local ChatSkin = ns:NewModule("ChatSkin")

local HEIGHT = T.size.controlSmall -- 20: the tab strip and the channel bar
local EDIT_HEIGHT = T.size.control -- 24: the input box
local INSET = 2 -- from a strip's rim to what sits inside it (light, accent line, buttons)
local PAD = T.space.xs -- from the last tab to the strip's right end
local GAP = 2 -- between the window box and the input box (as between the strips and the box)
local BOX_PAD = 3 -- the window box past the game's background, left and right
local FILL_ALPHA = 0.8 -- "window" fill of the strips, the bar and the idle input box
local RIM_REST, RIM_LIT = "rimSoft", "rim" -- the family's rim: at rest / mouse over the chat
local FADE_IN, FADE_OUT = 0.15, 0.6 -- seconds (the game fades the chat in in 0.15 s)

local settings
local ours = {} -- textures this module made: never emptied


--[[ Shared look ]]--

local level = {} -- chat frame -> 0 (at rest) .. 1 (mouse over the chat)
local goal = {} -- chat frame -> the level it eases to
local lights = {} -- box of ours -> the chat frame whose level lights its rim
local editOf = {} -- input box -> its edit box (a focused one keeps the channel's colour)

-- The family's rim at a level: soft gold at rest, the window gold over the chat.
local function Rim(at)
	local r, g, b, a = T.RGBA(RIM_REST)
	if not at or at <= 0 then return r, g, b, a end
	local r2, g2, b2, a2 = T.RGBA(RIM_LIT)
	return r + (r2 - r) * at, g + (g2 - g) * at, b + (b2 - b) * at, a + (a2 - a) * at
end

local function PaintRims()
	for box, chatFrame in pairs(lights) do
		local editBox = editOf[box]
		if not (editBox and editBox:HasFocus()) then
			box.fuiRim:SetVertexColor(Rim(level[chatFrame]))
		end
	end
end

-- Eases the levels to their goals, then stops (no OnUpdate while nothing moves).
local driver = CreateFrame("Frame")
driver:Hide()
driver:SetScript("OnUpdate", ns:Track("chat-skin:rim", function(self, elapsed)
	local moving = false
	for chatFrame, to in pairs(goal) do
		local now = level[chatFrame] or 0
		if now ~= to then
			if to > now then
				now = math.min(to, now + elapsed / FADE_IN)
			else
				now = math.max(to, now - elapsed / FADE_OUT)
			end
			level[chatFrame] = now
			if now ~= to then moving = true end
		end
	end
	PaintRims()
	if not moving then self:Hide() end
end))

local function Light(chatFrame, on)
	if not chatFrame then return end
	local to = on and 1 or 0
	if goal[chatFrame] ~= to then
		goal[chatFrame] = to
		driver:Show()
	end
end

-- A box of the family on a frame of ours (also the channel bar): the rounded "window" fill
-- (alpha: its opacity, default FILL_ALPHA) and the family's rim, lit while the mouse is over
-- chatFrame (default ChatFrame1, the dock). Painting again only repaints.
function ChatSkin.Style(frame, alpha, chatFrame)
	if not frame.fuiFill then
		Skin.Box(frame, "card")
	end
	lights[frame] = chatFrame or ChatFrame1
	frame.fuiFill:SetVertexColor(T.RGBA("window", alpha or FILL_ALPHA))
	-- with the chat skin off nothing lights the rim up (the channel bar alone): it stays lit
	local off = settings and not settings.skin
	frame.fuiRim:SetVertexColor(Rim(off and 1 or level[lights[frame]]))
end

-- Drawn at its own alpha, not at its parent's (a game's tab or edit box fading).
local function OwnAlpha(region)
	if region and region.SetIgnoreParentAlpha then
		region:SetIgnoreParentAlpha(true)
	end
end

-- A frame of ours just under parent, for a box drawn behind it.
local function Under(parent)
	local box = CreateFrame("Frame", nil, parent)
	box:SetFrameLevel(math.max(parent:GetFrameLevel() - 1, 0))
	return box
end

-- A rounded theme texture (Theme/Media "fill", nine-sliced) as a region of a game's frame:
-- Skin.Box would write its fields on that frame, so the texture is made here.
local function Rounded(frame, layer, color)
	return Skin.Sliced(frame, "fill", layer, nil, color)
end

local function Empty(texture)
	if texture and not ours[texture] and texture.GetObjectType and texture:GetObjectType() == "Texture" then
		texture:SetTexture(nil)
	end
end

-- Walks the regions as arguments: no table is made (this runs on every tab update).
local function EmptyEach(keep, region, ...)
	if not region then return end
	if region ~= keep then Empty(region) end
	return EmptyEach(keep, ...)
end

local function EmptyRegions(frame, keep)
	EmptyEach(keep, frame:GetRegions())
end

local function Own(texture)
	ours[texture] = true
	return texture
end


--[[ Chat windows ]]--

local FRAME_TEXTURES = CHAT_FRAME_TEXTURES or {"Background", "TopLeftTexture", "BottomLeftTexture",
	"TopRightTexture", "BottomRightTexture", "LeftTexture", "RightTexture", "BottomTexture", "TopTexture"}

local windows = {} -- chat frame -> its box: the edge every other piece lines up with
local followed = {} -- the game's (emptied) background texture -> the box whose fill follows it

-- The box of a chat window (the channel bar lines up with it too).
function ChatSkin:WindowBox(frame)
	return windows[frame]
end

-- The game keeps setting the opacity of its (emptied) background: the one the player chose
-- for the window, and more while the mouse is over the chat (its fades). The box's fill
-- takes it, so the window stays as see-through as the player wants.
local MIN_ALPHA = 0.4
local OnBackgroundAlpha = ns:Track("chat-skin:alpha", function(background)
	local box = followed[background]
	if box then
		-- the player's opacity, never lighter than the old box (0.4): the game's default is ~0.25
		box.fuiFill:SetVertexColor(T.RGBA("window", math.max(MIN_ALPHA, background:GetAlpha() or 0)))
	end
end)

local function SkinWindow(frame)
	if windows[frame] then return end
	local name = frame:GetName()
	if not name then return end
	for _, suffix in ipairs(FRAME_TEXTURES) do
		Empty(_G[name .. suffix])
	end
	local background = _G[name .. "Background"]
	local box = Under(frame)
	if background and background.GetAlpha then
		ChatSkin.Style(box, math.max(MIN_ALPHA, background:GetAlpha() or 0), frame)
		-- the game's background reaches 2 px past the text left and right, 3 above, 6 below:
		-- a little wider (the text clear of the rim), the top and bottom just inside it (the
		-- strips sit right over its top)
		box:SetPoint("TOPLEFT", background, "TOPLEFT", -BOX_PAD, -1)
		box:SetPoint("BOTTOMRIGHT", background, "BOTTOMRIGHT", BOX_PAD, 1)
		followed[background] = box
		hooksecurefunc(background, "SetAlpha", OnBackgroundAlpha)
	else
		ChatSkin.Style(box, FILL_ALPHA, frame)
		box:SetPoint("TOPLEFT", frame, "TOPLEFT", -BOX_PAD - 2, 2)
		box:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", BOX_PAD + 2, -5)
	end
	windows[frame] = box
end

-- Horizontal distance from a frame's edges to its window box's edges (nil before layout).
local function EdgesTo(frame, box)
	if not (box and frame:GetLeft() and box:GetLeft()) then return end
	return box:GetLeft() - frame:GetLeft(), box:GetRight() - frame:GetRight()
end


--[[ Edit box ]]--

local boxes = {} -- edit box -> its box

-- The placeholder names the key that opens the chat (Enter, unless the player moved it).
local function HintText()
	local key = GetBindingKey and GetBindingKey("OPENCHAT")
	if key then
		return L.CHAT_INPUT_HINT:format(GetBindingText and GetBindingText(key) or key)
	end
	return L.CHAT_INPUT_CLICK
end

-- Idle: the family's box and the placeholder. Typing: a darker fill and the rim in the colour
-- of the channel being typed to (green /g, blue /p...): it tells where the line will go. The
-- game colours the header ("Guild:") the same way; that colour is left as it is.
local function PaintEditBox(editBox)
	local box = boxes[editBox]
	if not box then return end
	EmptyRegions(editBox) -- the game sets its focus art again on some changes
	-- in use: typing, or left with unsent text (the game keeps the box and its header up then)
	local text = editBox:GetText()
	local inUse = editBox:HasFocus() or (type(text) == "string" and text ~= "")
	local newcomer = editBox.NewcomerHint and editBox.NewcomerHint:IsShown()
	if inUse or newcomer then
		box.fuiHint:Hide()
	else
		box.fuiHint:SetText(HintText())
		box.fuiHint:Show()
	end
	if not inUse then
		box.fuiFill:SetVertexColor(T.RGBA("window", FILL_ALPHA))
		box.fuiRim:SetVertexColor(Rim(level[lights[box]]))
		return
	end
	box.fuiFill:SetVertexColor(T.RGBA("control"))
	local chatType = editBox:GetAttribute("chatType")
	if chatType == "CHANNEL" then
		local target = editBox:GetAttribute("channelTarget")
		chatType = target and ("CHANNEL" .. target) or chatType
	end
	local info = chatType and ChatTypeInfo and ChatTypeInfo[chatType]
	if info then
		box.fuiRim:SetVertexColor(info.r or 1, info.g or 1, info.b or 1, 1)
	else
		box.fuiRim:SetVertexColor(T.RGBA("accent"))
	end
end

-- The box hangs under the chat window's box, as wide, GAP below it; the game's edit box is
-- placed inside it, so the typed text is centered. Anchors, not measured numbers: the edit
-- box and the window may differ in scale. When the game places the edit box again
-- (docking...), it goes back.
local placing = false

local function AlignEditBox(editBox)
	local box = boxes[editBox]
	if not box or placing then return end
	local window = windows[editBox.chatFrame or editBox:GetParent()]
	placing = true
	box:ClearAllPoints()
	if window then
		box:SetPoint("TOPLEFT", window, "BOTTOMLEFT", 0, -GAP)
		box:SetPoint("TOPRIGHT", window, "BOTTOMRIGHT", 0, -GAP)
		box:SetHeight(EDIT_HEIGHT)
		editBox:ClearAllPoints()
		editBox:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
		editBox:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 0)
	else
		box:SetPoint("TOPLEFT", editBox, "TOPLEFT", T.space.xs, -T.space.xs)
		box:SetPoint("BOTTOMRIGHT", editBox, "BOTTOMRIGHT", -T.space.xs, T.space.xs)
	end
	placing = false
end

local function SkinEditBox(editBox)
	if not editBox or boxes[editBox] then return end
	EmptyRegions(editBox)
	local box = Under(editBox)
	-- the game draws the idle edit box at 0.35 (chat style "im"): the box keeps its own
	OwnAlpha(box)
	ChatSkin.Style(box, FILL_ALPHA, editBox.chatFrame or editBox:GetParent())
	editOf[box] = editBox
	-- the placeholder, where the game writes the channel's header
	local hint = box:CreateFontString(nil, "ARTWORK")
	hint:SetFontObject(ChatFontNormal)
	hint:SetTextColor(T.RGBA("textDisabled"))
	hint:SetWordWrap(false)
	local header = editBox.header
	if header then
		hint:SetPoint("LEFT", header, "LEFT", 0, 0)
	else
		hint:SetPoint("LEFT", box, "LEFT", 15, 0) -- (the template's header inset)
	end
	hint:SetPoint("RIGHT", box, "RIGHT", -T.space.sm, 0)
	hint:SetJustifyH("LEFT")
	box.fuiHint = hint
	boxes[editBox] = box
	AlignEditBox(editBox)
	editBox:HookScript("OnShow", AlignEditBox)
	-- the game anchors it again on some changes: back under the window right after
	local function Align() AlignEditBox(editBox) end
	hooksecurefunc(editBox, "SetPoint", function()
		if not placing then
			ns:Defer("chat-skin-edit", Align)
		end
	end)
	editBox:HookScript("OnEditFocusGained", PaintEditBox)
	editBox:HookScript("OnEditFocusLost", PaintEditBox)
	if editBox.UpdateHeader then
		hooksecurefunc(editBox, "UpdateHeader", PaintEditBox)
	end
	-- channel events show or hide the game's newcomer hint without the calls above
	if editBox.UpdateNewcomerEditBoxHint then
		hooksecurefunc(editBox, "UpdateNewcomerEditBoxHint", PaintEditBox)
	end
	PaintEditBox(editBox)
end


--[[ Tabs ]]--

local tabs = {} -- tab -> {light, bar}
local strips = {} -- the docked tabs' strip, and one per undocked tab

local function TabText(tab)
	local name = tab:GetName()
	return tab.Text or (name and _G[name .. "Text"])
end

-- How far the tab's text sits above the tab's middle: the strip is centered on the text.
local function TextOffset(tab)
	local text = TabText(tab)
	local _, textY = (text or tab):GetCenter()
	local _, tabY = tab:GetCenter()
	return textY and tabY and (textY - tabY) or 0
end

local function SkinTab(tab)
	local parts = tabs[tab]
	if not parts then
		parts = {}
		-- under the mouse: the soft gold light of our clickable rows (the HIGHLIGHT layer:
		-- the game's button shows it by itself)
		parts.light = Own(Rounded(tab, "HIGHLIGHT", "goldSoft"))
		OwnAlpha(parts.light)
		-- the selected tab: the accent line under its text, as in UI.Tabs
		parts.bar = Own(tab:CreateTexture(nil, "OVERLAY"))
		parts.bar:SetColorTexture(T.RGBA("accent"))
		parts.bar:SetHeight(2)
		OwnAlpha(parts.bar)
		-- the text stays readable: the game fades a tab at rest to 0.2 (0.4 when selected)
		OwnAlpha(TabText(tab))
		tabs[tab] = parts
	end
	if tab.conversationIcon then
		ours[tab.conversationIcon] = true -- (kept, before emptying)
		OwnAlpha(tab.conversationIcon) -- (whisper windows: as solid as the text beside it)
	end
	EmptyRegions(tab, tab.glow) -- the new message glow stays
	return parts
end

-- Whether a tab flashes for a new message. The game keeps that off the tab, in a table of its
-- own read through ChatFrameUtil.IsTabAlerting (tab.alerting only on older clients).
local function IsAlerting(tab)
	if ChatFrameUtil and ChatFrameUtil.IsTabAlerting then
		return ChatFrameUtil.IsTabAlerting(tab) and true or false
	end
	return tab.alerting and true or false
end

-- Text: light when selected, gold while flashing for a new message, muted grey otherwise
-- (legible: the text no longer fades with the tab). The glow of the flash in gold too (the
-- game tints it on each of its colour updates: this runs after).
local function ColorTab(tab, selected)
	local parts = tabs[tab]
	if not parts then return end
	EmptyRegions(tab, tab.glow)
	parts.bar:SetShown(selected and true or false)
	local text = TabText(tab)
	if text then
		local token = selected and "text" or (IsAlerting(tab) and "gold" or "textMuted")
		text:SetTextColor(T.RGBA(token))
	end
	local glow = tab.glow
	if glow and glow.SetVertexColor then
		glow:SetVertexColor(T.RGBA("gold"))
	end
end

-- The light and the accent line of a tab, inside the strip (centered offset above the tab's
-- middle).
local function PlaceParts(tab, offset)
	local parts = tabs[tab]
	local top, bottom = offset + HEIGHT / 2 - INSET, offset - HEIGHT / 2 + INSET
	parts.light:ClearAllPoints()
	parts.light:SetPoint("TOPLEFT", tab, "LEFT", 1, top)
	parts.light:SetPoint("BOTTOMRIGHT", tab, "RIGHT", -1, bottom)
	parts.bar:ClearAllPoints()
	parts.bar:SetPoint("BOTTOMLEFT", tab, "LEFT", T.space.sm, bottom)
	parts.bar:SetPoint("BOTTOMRIGHT", tab, "RIGHT", -T.space.sm, bottom)
end

-- A strip from the first tab to the last, its left end on the window box's left edge. A
-- child of the first tab (it hides with the tabs) drawn at its own alpha: the game's fade of
-- the tabs would dim its rim under the rest of the family.
local function Strip(key, first, last, offset, box, chatFrame)
	local strip = strips[key]
	if not strip then
		strip = CreateFrame("Frame", nil, first)
		OwnAlpha(strip)
		ChatSkin.Style(strip, FILL_ALPHA, chatFrame)
		strips[key] = strip
	end
	strip:SetParent(first)
	strip:SetFrameLevel(math.max(first:GetFrameLevel() - 1, 0))
	strip:SetHeight(HEIGHT)
	strip:ClearAllPoints()
	local left = EdgesTo(first, box)
	strip:SetPoint("LEFT", first, "LEFT", left or -PAD, offset)
	strip:SetPoint("RIGHT", last, "RIGHT", PAD, offset)
	strip:Show()
end

local function SelectedWindow()
	return FCFDock_GetSelectedWindow and GENERAL_CHAT_DOCK and FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK)
end

local FALLBACK_DOCK = {}
local function DockList()
	if GENERAL_CHAT_DOCK and GENERAL_CHAT_DOCK.DOCKED_CHAT_FRAMES then
		return GENERAL_CHAT_DOCK.DOCKED_CHAT_FRAMES
	end
	FALLBACK_DOCK[1] = ChatFrame1
	return FALLBACK_DOCK
end

local docked = {} -- reused by every layout

local function Layout()
	local selected = SelectedWindow()
	wipe(docked)
	local dockList = DockList()
	for _, frame in ipairs(dockList) do
		docked[frame] = true
	end

	-- docked tabs, in their order, on one strip (lit with the dock: ChatFrame1)
	local first, last, offset
	for _, frame in ipairs(dockList) do
		local tab = _G[frame:GetName() .. "Tab"]
		if tab and tab:IsShown() then
			SkinTab(tab)
			if not first then
				first, offset = tab, TextOffset(tab)
			end
			PlaceParts(tab, offset)
			ColorTab(tab, frame == selected)
			last = tab
		end
	end
	if first then
		Strip("dock", first, last, offset, windows[ChatFrame1], ChatFrame1)
	end

	-- windows out of the dock: each tab on its own strip
	for _, frame in ipairs(ns:ChatWindows()) do
		local tab = _G[(frame:GetName() or "") .. "Tab"]
		if tab and not docked[frame] and tab:IsShown() then
			SkinTab(tab)
			local own = TextOffset(tab)
			PlaceParts(tab, own)
			ColorTab(tab, true)
			Strip(tab, tab, tab, own, windows[frame], frame)
		elseif tab and strips[tab] then
			strips[tab]:Hide()
		end
	end
end

-- The game's Edit Mode box over the chat (ChatFrame1.Selection) around our family: its XML puts
-- it 32 / 60 / 25 / 32 px past the frame, room for the game's own chat art, so it stood well
-- past ours. Here it spans the strip's (and the channel bar's) top, the window box's sides and
-- the input box's bottom, as offsets from the chat frame (the first point TOPLEFT and the
-- second BOTTOMRIGHT, as the game reads them for its snapping). Only its anchors change; the
-- game's code never anchors it again.
local function Edge(region, side)
	if not (region and region:IsShown()) then return end
	local value = region["Get" .. side](region)
	if not value then return end
	return value * region:GetEffectiveScale()
end

local function FitSelection()
	local chat = ChatFrame1
	local selection = chat and chat.Selection
	local box = windows[chat]
	if not (selection and selection.SetPoint and box and chat:GetLeft()) then return end
	local scale = chat:GetEffectiveScale()
	local left, right = Edge(box, "Left"), Edge(box, "Right")
	local top, bottom = Edge(box, "Top"), Edge(box, "Bottom")
	if not (left and right and top and bottom) then return end
	for _, region in ipairs({strips.dock, _G.ForeverHubChatBar}) do
		local edge = Edge(region, "Top")
		if edge and edge > top then top = edge end
	end
	local input = boxes[_G.ChatFrame1EditBox]
	local low = Edge(input, "Bottom")
	if low and low < bottom then bottom = low end
	selection:ClearAllPoints()
	selection:SetPoint("TOPLEFT", chat, "TOPLEFT", left / scale - chat:GetLeft(), top / scale - chat:GetTop())
	selection:SetPoint("BOTTOMRIGHT", chat, "BOTTOMRIGHT", right / scale - chat:GetRight(), bottom / scale - chat:GetBottom())
end

local function Relayout()
	Layout()
	for editBox in pairs(boxes) do AlignEditBox(editBox) end
	FitSelection()
end

local function Update()
	ns:Defer("chat-skin", Relayout)
end

-- What the tabs' layout depends on, kept from the last check and compared in place: the game
-- calls FCFDock_UpdateTabs every frame (it returns at once when nothing changed), and a
-- layout on each call filled the memory with garbage. Four slots per docked tab.
local seen = {count = 0}

local function DockChanged()
	local changed = false
	local selected = SelectedWindow() or false
	if seen.selected ~= selected then
		seen.selected, changed = selected, true
	end
	local n = 0
	for _, frame in ipairs(DockList()) do
		local name = frame:GetName()
		local tab = name and _G[name .. "Tab"]
		local shown = tab and tab:IsShown() or false
		local left = tab and tab:GetLeft() or 0
		local width = tab and tab:GetWidth() or 0
		local slot = n * 4
		if seen[slot + 1] ~= frame or seen[slot + 2] ~= shown or seen[slot + 3] ~= left or seen[slot + 4] ~= width then
			seen[slot + 1], seen[slot + 2], seen[slot + 3], seen[slot + 4] = frame, shown, left, width
			changed = true
		end
		n = n + 1
	end
	if seen.count ~= n then
		seen.count, changed = n, true
	end
	return changed
end

local function OnDockTabs()
	if DockChanged() then Update() end
end


--[[ Module ]]--

local function SkinAll()
	for _, frame in ipairs(ns:ChatWindows()) do
		SkinWindow(frame)
		SkinEditBox(frame.editBox or _G[(frame:GetName() or "") .. "EditBox"])
	end
	Update()
end

local function RefreshBar()
	if ns.ChatBar then ns.ChatBar:Refresh() end
end

function ChatSkin:OnInitialize()
	settings = ns.db.chat
end

function ChatSkin:OnLogin()
	if not settings.skin then return end
	SkinAll()
	for _, name in ipairs({"FCF_DockFrame", "FCF_UnDockFrame", "FCF_Close", "FCF_OpenNewWindow",
		"FCF_OpenTemporaryWindow"}) do
		if _G[name] then hooksecurefunc(name, SkinAll) end
	end
	-- called every frame by the game: lays out only when the tabs really changed
	if FCFDock_UpdateTabs then
		hooksecurefunc("FCFDock_UpdateTabs", ns:Track("chat-skin:dock-tabs", OnDockTabs))
	end
	if FCFTab_UpdateColors then
		hooksecurefunc("FCFTab_UpdateColors", ns:Track("chat-skin:tab-colors", ColorTab))
	end
	if FCFDock_SelectWindow then
		hooksecurefunc("FCFDock_SelectWindow", Update)
	end
	-- a tab starts or stops flashing for a new message: its text goes gold and back
	for _, name in ipairs({"FCF_StartAlertFlash", "FCF_StopAlertFlash"}) do
		if _G[name] then hooksecurefunc(name, Update) end
	end
	-- the mouse comes over a chat and leaves it (the game's fades, after its own delays; the
	-- dock's selected window fades the other docked ones, ChatFrame1 among them, with it)
	if _G.FCF_FadeInChatFrame then
		hooksecurefunc("FCF_FadeInChatFrame", function(chatFrame) Light(chatFrame, true) end)
	end
	if _G.FCF_FadeOutChatFrame then
		hooksecurefunc("FCF_FadeOutChatFrame", function(chatFrame) Light(chatFrame, false) end)
	end
	-- a real change of size only (the event can repeat with the same size)
	local sizes = {} -- chat frame -> {width, height}
	local OnSizeChanged = ns:Track("chat-skin:size", function(frame, width, height)
		local last = sizes[frame]
		if not last then
			last = {}
			sizes[frame] = last
		elseif last[1] and math.abs(last[1] - (width or 0)) < 0.5 and math.abs(last[2] - (height or 0)) < 0.5 then
			return
		end
		last[1], last[2] = width or 0, height or 0
		Update()
		for editBox in pairs(boxes) do AlignEditBox(editBox) end
		-- once per frame while the chat is being resized
		if ns.ChatBar then ns:Defer("chat-bar-resize", RefreshBar) end
	end)
	-- every skinned window, also the ones opened later (whisper windows, tabs of one place)
	local sized = {}
	local function HookSizes()
		for frame in pairs(windows) do
			if not sized[frame] then
				sized[frame] = true
				frame:HookScript("OnSizeChanged", OnSizeChanged)
			end
		end
	end
	HookSizes()
	for _, name in ipairs({"FCF_OpenNewWindow", "FCF_OpenTemporaryWindow"}) do
		if _G[name] then hooksecurefunc(name, HookSizes) end
	end
	-- the placeholder names the chat key: again when the player changes the key bindings
	ns:RegisterEvent("UPDATE_BINDINGS", function()
		for editBox in pairs(boxes) do PaintEditBox(editBox) end
	end)
	-- the Edit Mode box fitted again when it shows (and after each layout: Relayout)
	if EventRegistry and EventRegistry.RegisterCallback then
		EventRegistry:RegisterCallback("EditMode.Enter", function() C_Timer.After(0, FitSelection) end, ChatSkin)
	end
	-- the tabs are laid out a moment after login
	C_Timer.After(1, function()
		Update()
		for editBox in pairs(boxes) do AlignEditBox(editBox) end
		if ns.ChatBar then ns.ChatBar:Refresh() end
	end)
end

--[[ The HUD's fade (Layout/Fade.lua): the chat is an area of its own ]]--

-- The chat windows (with what hangs on them: the edit box's text, the copy and tab buttons),
-- the dock (the docked tabs and the channel bar), and our pieces drawn at their own alpha (see
-- OwnAlpha): the input boxes, the strips, the tabs' text, light and line. The tabs themselves
-- are left out: the game fades them by itself (FCF_FadeOutChatFrame).
F.AddStrings({FADE_AREA_chat = "Chat"}, {FADE_AREA_chat = "Chat"})

local function ChatFrames(func)
	if type(CHAT_FRAMES) == "table" then
		for _, name in ipairs(CHAT_FRAMES) do func(_G[name]) end
	else
		for i = 1, NUM_CHAT_WINDOWS or 10 do func(_G["ChatFrame" .. i]) end
	end
end

local function FadeParts()
	local list = {_G.GeneralDockManager}
	local function Add(item)
		if item then list[#list + 1] = item end
	end
	ChatFrames(Add)
	for _, box in pairs(boxes) do Add(box) end
	for _, strip in pairs(strips) do Add(strip) end
	for tab, parts in pairs(tabs) do
		Add(parts.light)
		Add(parts.bar)
		Add(TabText(tab))
		Add(tab.conversationIcon)
	end
	return list
end

-- full while typing (or a line left unsent in the box)
local function Typing()
	local typing = false
	ChatFrames(function(frame)
		local editBox = frame and (frame.editBox or _G[(frame:GetName() or "") .. "EditBox"])
		if editBox and editBox:IsShown() then
			local text = editBox:GetText()
			if editBox:HasFocus() or (type(text) == "string" and text ~= "") then typing = true end
		end
	end)
	return typing
end

if F.Fade then F.Fade:Register("chat", "FADE_AREA_chat", FadeParts, {keep = Typing}) end
