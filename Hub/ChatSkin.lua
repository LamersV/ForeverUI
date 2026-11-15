--[[
	Chat skin: the whole chat in the look of the design system (docs/DESIGN.md): rounded dark
	boxes with the thin golden rim (Theme/Skin.lua), the same look as the channel bar
	(ChatBar.lua). Gold is structure; the cyan accent only marks a state.

	  * tabs: the docked tabs stand on one strip (our tab style): the selected tab has light
	    text and the accent line under it, the others grey text; a soft gold light under the
	    mouse; a tab flashing for a new message flashes in gold; the strip fades with them
	  * chat windows: the game's background and frame give way to the dark box; its fill
	    keeps the opacity the player chose for the window (and the game's fade on hover)
	  * edit box: a "control" box under the window, its rim in the accent while typing; the
	    channel's header ("Guild:") keeps the colour the game gives it

	The game's own textures are only emptied (SetTexture(nil)), never moved or hidden: their
	places, sizes and opacity keep working for the game and for the other modules. The new
	message glow of the tabs is kept (tinted gold). Switching it off takes a /reload.
--]]

local _, F = ...
local ns = F.Hub
local T = F.Theme
local Skin = T.Skin

local ChatSkin = ns:NewModule("ChatSkin")

local HEIGHT = T.size.controlSmall -- the strip of the tabs, as tall as the channel bar
local INSET = 2 -- from a strip's rim to what sits inside it (light, accent line, buttons)
local PAD = T.space.xs -- from the last tab to the strip's right end
local STRIP_ALPHA = 0.8 -- the strips' fill ("window", a little see-through over the world)

local settings
local ours = {} -- textures this module made: never emptied


--[[ Shared look ]]--

-- A strip or window box: the rounded "window" fill (alpha: its opacity, default STRIP_ALPHA)
-- and the thin golden rim, on a frame of ours (also used by the channel bar). Painting again
-- only repaints.
function ChatSkin.Style(frame, alpha)
	if not frame.fuiFill then
		Skin.Box(frame, "card")
	end
	frame.fuiFill:SetVertexColor(T.RGBA("window", alpha or STRIP_ALPHA))
	frame.fuiRim:SetVertexColor(T.RGBA("rim"))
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
	local texture = frame:CreateTexture(nil, layer)
	texture:SetTexture(T.Texture("fill"))
	if texture.SetTextureSliceMargins then
		local slice = T.slice.box
		texture:SetTextureSliceMargins(slice, slice, slice, slice)
		if Enum.UITextureSliceMode then
			texture:SetTextureSliceMode(Enum.UITextureSliceMode.Stretched)
		end
	else
		texture:SetColorTexture(1, 1, 1, 1) -- (no nine-slice on this client: square corners)
	end
	texture:SetVertexColor(T.RGBA(color))
	return texture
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
	-- the rim where the game's border line was (just inside its background)
	if background and background.GetAlpha then
		ChatSkin.Style(box, background:GetAlpha())
		box:SetPoint("TOPLEFT", background, "TOPLEFT", 1, -1)
		box:SetPoint("BOTTOMRIGHT", background, "BOTTOMRIGHT", -1, 1)
		followed[background] = box
		hooksecurefunc(background, "SetAlpha", OnBackgroundAlpha)
	else
		ChatSkin.Style(box, STRIP_ALPHA)
		box:SetPoint("TOPLEFT", frame, "TOPLEFT", -3, 3)
		box:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 3, -3)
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

-- A "control" box: its rim in the accent while typing. The game colours the header with the
-- channel being typed to (guild green, party blue...); that colour is left as it is.
local function PaintEditBox(editBox)
	local box = boxes[editBox]
	if not box then return end
	EmptyRegions(editBox) -- the game sets its focus art again on some changes
	Skin.SetState(box, editBox:HasFocus() and "focus" or "normal")
	-- while typing, the rim takes the colour of the channel being typed to (green /g, blue
	-- /p...), as before: it tells where the line will go
	if not editBox:HasFocus() then return end
	local chatType = editBox:GetAttribute("chatType")
	if chatType == "CHANNEL" then
		local target = editBox:GetAttribute("channelTarget")
		chatType = target and ("CHANNEL" .. target) or chatType
	end
	local info = chatType and ChatTypeInfo and ChatTypeInfo[chatType]
	if info and box.fuiRim then box.fuiRim:SetVertexColor(info.r or 1, info.g or 1, info.b or 1, 1) end
end

-- The box hangs under the chat window's box, as wide, GAP below it (the same space as between
-- the tabs and the window); the game's edit box is placed inside it, so the typed text is
-- centered. Anchors, not measured numbers: the edit box and the window may differ in scale.
-- When the game places the edit box again (docking...), it goes back.
local GAP, EDIT_HEIGHT = 2, T.size.control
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
	Skin.Box(box, "control")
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
		-- the selected tab: the accent line under its text, as in UI.Tabs
		parts.bar = Own(tab:CreateTexture(nil, "OVERLAY"))
		parts.bar:SetColorTexture(T.RGBA("accent"))
		parts.bar:SetHeight(2)
		tabs[tab] = parts
	end
	if tab.conversationIcon then ours[tab.conversationIcon] = true end -- (kept, before emptying)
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

-- Text: light when selected, gold while flashing for a new message, grey otherwise. The glow
-- of the flash in gold too (the game tints it on each of its colour updates: this runs after).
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

-- A strip from the first tab to the last, child of the first so it fades with the tabs; its
-- left end on the window box's left edge.
local function Strip(key, first, last, offset, box)
	local strip = strips[key]
	if not strip then
		strip = CreateFrame("Frame", nil, first)
		ChatSkin.Style(strip)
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

	-- docked tabs, in their order, on one strip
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
		Strip("dock", first, last, offset, windows[ChatFrame1])
	end

	-- windows out of the dock: each tab on its own strip
	for _, frame in ipairs(ns:ChatWindows()) do
		local tab = _G[(frame:GetName() or "") .. "Tab"]
		if tab and not docked[frame] and tab:IsShown() then
			SkinTab(tab)
			local own = TextOffset(tab)
			PlaceParts(tab, own)
			ColorTab(tab, true)
			Strip(tab, tab, tab, own, windows[frame])
		elseif tab and strips[tab] then
			strips[tab]:Hide()
		end
	end
end

local function Relayout()
	Layout()
	for editBox in pairs(boxes) do AlignEditBox(editBox) end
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
		if ns.ChatBar then ns:Defer("chat-bar-resize", function() ns.ChatBar:Refresh() end) end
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
	-- the tabs are laid out a moment after login
	C_Timer.After(1, function()
		Update()
		for editBox in pairs(boxes) do AlignEditBox(editBox) end
		if ns.ChatBar then ns.ChatBar:Refresh() end
	end)
end
