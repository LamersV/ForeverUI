--[[
	ForeverUI - window

	UI.Window(opts)
		opts.name        global name (needed for Escape to close it; also its saved position)
		opts.title, opts.icon (file or atlas, optional), opts.width (480), opts.height (360)
		opts.medallion   our medallion in the top left corner (UI.Medallion) with this painted
		                 icon (a Media/Tabs name or a path from the addon's folder: "Hub/Media/icon"),
		                 in place of opts.icon; the title bar then as high as the medallion, the
		                 title right of it, the window window.fuiExtra px higher than opts.height
		                 (the content keeps its size; minHeight / maxHeight too)
		opts.store       table where the position (and size) is kept, e.g. a part's db.positions;
		                 opts.key: its key there (default opts.name)
		opts.resizable, opts.minWidth, opts.minHeight, opts.maxWidth, opts.maxHeight
		opts.strata ("HIGH"), opts.onClose(), opts.onResize(width, height), opts.onMove()
		opts.padding (12): the space between the rim and window.content

	window.content     the area under the title bar, inside the padding
	window.titleBar    the strip that drags the window (add buttons to it at its right)
	window:SetTitle(text), window:Toggle(), window:ResetPosition()
	window:SetMedallion(name)   another icon in the medallion (a window made with opts.medallion)
	window.fuiTitleX   the title's left in the title bar; window.fuiBarHeight the bar's height

	UI.Medallion(frame, name)   our medallion (Blizzard/Window.lua: Kit.MedallionArt) on any frame of
	                            ours, in its top left corner, painted icon name in it (nil: none);
	                            again on the same frame: only the icon changes. UI.MedallionSize()
	                            its side (the frame leaves that corner free)

	It opens where it was left, stays inside the screen and closes with Escape.
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local UI = F.UI

local GRIP = "Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-"
local MEDALLION = 50 -- Blizzard/Window.lua's Kit.MEDALLION (that file loads after this one)


--[[ Medallion ]]--

function UI.MedallionSize()
	local Kit = F.SkinKit
	return Kit and Kit.MEDALLION or MEDALLION
end

-- The game windows' medallion (Blizzard/Window.lua) on a frame of ours: a holder over the frame
-- (two levels up: over its title bar; no mouse, so the bar under it still drags) with the Kit's
-- plate, rim and our painted icon. The Kit is made after this file: a call before it exists
-- does nothing (our windows are built when first opened, long after).
function UI.Medallion(frame, name)
	local Kit = F.SkinKit
	if not Kit then return end
	local refs = frame.fuiMedallion
	if not refs then
		local holder = CreateFrame("Frame", nil, frame)
		holder:SetSize(Kit.MEDALLION, Kit.MEDALLION)
		holder:SetPoint("TOPLEFT", frame, "TOPLEFT", Kit.MEDAL_X, Kit.MEDAL_Y)
		holder:SetFrameLevel(frame:GetFrameLevel() + 2)
		holder:EnableMouse(false)
		local _, _, icon = Kit.MedallionArt(holder, holder, holder, 0, 0)
		refs = {holder = holder, icon = icon}
		frame.fuiMedallion = refs
	end
	Kit.MedallionIcon(refs.icon, name)
	return refs
end


local function SavePosition(window)
	local store = window.fuiStore
	if not store then return end
	local point, _, relPoint, x, y = window:GetPoint(1)
	if type(point) ~= "string" or type(x) ~= "number" then return end
	local entry = {point, relPoint, x, y}
	if window.fuiResizable then
		entry[5], entry[6] = window:GetWidth(), window:GetHeight()
	end
	store[window.fuiKey] = entry
end

local function RestorePosition(window)
	local entry = window.fuiStore and window.fuiStore[window.fuiKey]
	window:ClearAllPoints()
	if type(entry) == "table" and type(entry[1]) == "string" and type(entry[3]) == "number" and type(entry[4]) == "number" then
		window:SetPoint(entry[1], UIParent, entry[2] or entry[1], entry[3], entry[4])
		if window.fuiResizable and type(entry[5]) == "number" and type(entry[6]) == "number" then
			window:SetSize(entry[5], entry[6])
		end
	else
		window:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
	end
end

local function AddGrip(window, opts)
	window:SetResizable(true)
	local minW, minH = opts.minWidth or 320, opts.minHeight or 200
	if window.SetResizeBounds then
		window:SetResizeBounds(minW, minH, opts.maxWidth or 2000, opts.maxHeight or 1400)
	end
	local grip = CreateFrame("Button", nil, window)
	grip:SetSize(16, 16)
	grip:SetPoint("BOTTOMRIGHT", -3, 3)
	grip:SetNormalTexture(GRIP .. "Up")
	grip:SetHighlightTexture(GRIP .. "Highlight")
	grip:SetPushedTexture(GRIP .. "Down")
	grip:GetNormalTexture():SetVertexColor(T.RGBA("rim"))
	grip:SetScript("OnMouseDown", function(_, button)
		if button == "LeftButton" then window:StartSizing("BOTTOMRIGHT") end
	end)
	grip:SetScript("OnMouseUp", function()
		window:StopMovingOrSizing()
		SavePosition(window)
		if opts.onResize then F.Call(opts.onResize, window:GetWidth(), window:GetHeight()) end
	end)
	window.fuiGrip = grip
end

function UI.Window(opts)
	opts = opts or {}
	local window = CreateFrame("Frame", opts.name, opts.parent or UIParent)
	-- the medallion: the title bar as high as it, the window higher by as much
	local medal = opts.medallion and UI.MedallionSize() or 0
	local barHeight = math.max(T.size.titleBar, medal)
	local extra = barHeight - T.size.titleBar
	window.fuiExtra, window.fuiBarHeight = extra, barHeight
	window:SetSize(opts.width or 480, (opts.height or 360) + extra)
	window:SetFrameStrata(opts.strata or "HIGH")
	window:SetToplevel(true)
	window:SetClampedToScreen(true)
	window:SetMovable(true)
	-- (its place is ours, in store: the client keeps no layout of its own for it, which could
	-- undo ResetPosition at the next login)
	if window.SetDontSavePosition then window:SetDontSavePosition(true) end
	window:EnableMouse(true) -- (clicks do not fall through to the world)
	window:Hide()
	Skin.Window(window)
	window.fuiStore, window.fuiKey = opts.store, opts.key or opts.name or "window"
	window.fuiResizable = opts.resizable

	-- title bar: drags the window
	local bar = CreateFrame("Frame", nil, window)
	bar:SetPoint("TOPLEFT")
	bar:SetPoint("TOPRIGHT")
	bar:SetHeight(barHeight)
	bar:EnableMouse(true)
	bar:RegisterForDrag("LeftButton")
	bar:SetScript("OnDragStart", function() window:StartMoving() end)
	bar:SetScript("OnDragStop", function()
		window:StopMovingOrSizing()
		SavePosition(window)
		if opts.onMove then F.Call(opts.onMove) end
	end)
	window.titleBar = bar

	local x = T.space.md
	if opts.medallion then
		x = medal + T.space.sm
		window.fuiMedalName = opts.medallion
	elseif opts.icon then
		local icon = bar:CreateTexture(nil, "ARTWORK")
		icon:SetSize(18, 18)
		icon:SetPoint("LEFT", x, 0)
		if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(opts.icon) then
			icon:SetAtlas(opts.icon)
		else
			icon:SetTexture(opts.icon)
		end
		window.fuiIcon = icon
		x = x + 18 + T.space.sm
	end
	local title = UI.Label(bar, opts.title, "Title")
	title:SetPoint("LEFT", x, 0)
	title:SetPoint("RIGHT", -40, 0)
	window.fuiTitle = title
	window.fuiTitleX = x

	local close = UI.IconButton(bar, {icon = "close", size = 22, iconSize = 14, tooltip = CLOSE,
		onClick = function() window:Hide() end})
	close:SetPoint("RIGHT", -5, 0)
	window.fuiClose = close

	local line = Skin.Line(window, "rimSoft")
	line:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", medal + T.space.sm, 0)
	line:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", -T.space.sm, 0)

	local pad = opts.padding or T.space.md
	local content = CreateFrame("Frame", nil, window)
	content:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", pad, -pad)
	content:SetPoint("BOTTOMRIGHT", -pad, pad)
	window.content = content

	if opts.resizable then
		AddGrip(window, opts)
		if extra > 0 and window.SetResizeBounds then
			window:SetResizeBounds(opts.minWidth or 320, (opts.minHeight or 200) + extra,
				opts.maxWidth or 2000, (opts.maxHeight or 1400) + extra)
		end
	end
	if opts.name then tinsert(UISpecialFrames, opts.name) end -- Escape closes it

	window:SetScript("OnShow", function() T.Play("open") end)
	window:SetScript("OnHide", function()
		window:StopMovingOrSizing()
		T.Play("close")
		if opts.onClose then F.Call(opts.onClose) end
	end)

	function window:SetTitle(text) self.fuiTitle:SetText(text or "") end
	function window:SetMedallion(name)
		self.fuiMedalName = name
		UI.Medallion(self, name)
	end
	function window:Toggle() self:SetShown(not self:IsShown()) end
	function window:ResetPosition()
		if self.fuiStore then self.fuiStore[self.fuiKey] = nil end
		self:SetSize(opts.width or 480, (opts.height or 360) + extra)
		RestorePosition(self)
	end

	if opts.medallion then
		if F.SkinKit then
			UI.Medallion(window, opts.medallion)
		else -- (made before Blizzard/Window.lua ran: drawn when first shown)
			window:HookScript("OnShow", function(self)
				if not self.fuiMedallion then UI.Medallion(self, self.fuiMedalName) end
			end)
		end
	end

	RestorePosition(window)
	return window
end
