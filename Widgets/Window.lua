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
		opts.point       its place until moved: {point, x, y} on the screen (default CENTER, 0, 40)
		opts.scale       a function that reads the saved size (a part's db.scale): the window that
		                 large (kept between 0.7 and 1.5) once made and at each window:ApplyScale()
		opts.titleLink   {text, tip, onClick}: a link at the right of the title bar, left of the close
		                 button ("Game window": L.WIN_GAME_WINDOW), its tooltip {text, tip}; the title
		                 stops short of it (one line). window.fuiTitleLink

	window.content     the area under the title bar, inside the padding
	window.contentTop  the y of window.content's top from the window's top (for a layout anchored
	                   on the window itself); UI.WindowContentTop(medallion, padding) the same
	                   before the window exists (a file's layout constants)
	window.titleBar    the strip that drags the window (add buttons to it at its right)
	window.fuiTitle, window.fuiClose   the title text and the close button
	window:SetTitle(text), window:Toggle(), window:ResetPosition(), window:ApplyScale()
	window:SetMedallion(name)   another icon in the medallion (a window made with opts.medallion)
	window.fuiTitleX   the title's left in the title bar; window.fuiBarHeight the bar's height

	UI.Medallion(frame, name)   our medallion (Theme/Medallion.lua) on any frame of ours, in its top
	                            left corner, painted icon name in it (nil: none); again on the same
	                            frame: only the icon changes. UI.MedallionSize() its side (the frame
	                            leaves that corner free)

	It opens where it was left, stays inside the screen and closes with Escape.
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local UI = F.UI

local Medal = T.Medallion
local MIN_SCALE, MAX_SCALE = 0.7, 1.5 -- opts.scale's limits (the option itself goes 0.8 to 1.4)


--[[ Medallion ]]--

function UI.MedallionSize()
	return Medal.SIZE
end

-- The medallion on a frame of ours: a holder two levels over the frame (over its title bar; no
-- mouse, so the bar under it still drags) with the plate, rim and our painted icon.
function UI.Medallion(frame, name)
	local refs = frame.fuiMedallion
	if not refs then
		local holder, icon = Medal.Holder(frame, {lift = 2})
		refs = {holder = holder, icon = icon}
		frame.fuiMedallion = refs
	end
	Medal.Icon(refs.icon, name)
	return refs
end


-- (the core's saved places: F.SavePoint / F.ApplyPoint)
local function SavePosition(window)
	if window.fuiStore then F.SavePoint(window.fuiStore, window.fuiKey, window, window.fuiResizable) end
end

local function RestorePosition(window)
	window:ClearAllPoints()
	if not F.ApplyPoint(window.fuiStore, window.fuiKey, window, window.fuiResizable) then
		local point = window.fuiPoint
		window:SetPoint(point[1], UIParent, point[1], point[2], point[3])
	end
end

-- The title bar's height: the medallion's when the window has one.
local function BarHeight(medallion)
	return math.max(T.size.titleBar, medallion and Medal.SIZE or 0)
end

function UI.WindowContentTop(medallion, padding)
	return -(BarHeight(medallion) + (padding or T.space.md))
end

local function AddGrip(window, opts)
	window:SetResizable(true)
	local minW, minH = opts.minWidth or 320, opts.minHeight or 200
	if window.SetResizeBounds then
		window:SetResizeBounds(minW, minH, opts.maxWidth or 2000, opts.maxHeight or 1400)
	end
	local grip = CreateFrame("Button", nil, window)
	grip:SetSize(T.size.icon, T.size.icon)
	grip:SetPoint("BOTTOMRIGHT", -3, 3)
	-- our painted grip (Theme/Media/grip): soft gold at rest, bright gold under the mouse
	Skin.HoverGlyph(grip, "grip", T.size.icon, "rimSoft", "rimStrong")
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
	local barHeight = BarHeight(opts.medallion)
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
	window.fuiPoint = opts.point or {"CENTER", 0, 40}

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
	elseif opts.icon then
		local icon = bar:CreateTexture(nil, "ARTWORK")
		icon:SetSize(T.size.titleIcon, T.size.titleIcon)
		icon:SetPoint("LEFT", x, 0)
		if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(opts.icon) then
			icon:SetAtlas(opts.icon)
		else
			icon:SetTexture(opts.icon)
		end
		window.fuiIcon = icon
		x = x + T.size.titleIcon + T.space.sm
	end
	local title = UI.Label(bar, opts.title, "Title")
	title:SetPoint("LEFT", x, 0)
	title:SetPoint("RIGHT", -40, 0)
	window.fuiTitle = title
	window.fuiTitleX = x

	local close = UI.IconButton(bar, {icon = "close", size = T.size.close, iconSize = T.size.glyph, tooltip = CLOSE,
		onClick = function() window:Hide() end})
	close:SetPoint("RIGHT", -5, 0)
	window.fuiClose = close

	-- a link left of the close button (the own windows' "Game window"), the title up to it
	local spec = opts.titleLink
	if spec then
		local link = UI.Link(bar, {text = spec.text or spec[1], onClick = spec.onClick or spec[3]})
		link:SetPoint("RIGHT", close, "LEFT", -T.space.md, 0)
		UI.AttachTooltip(link, {spec.text or spec[1], spec.tip or spec[2]}, "ANCHOR_BOTTOM")
		title:SetPoint("RIGHT", link, "LEFT", -T.space.md, 0)
		title:SetWordWrap(false)
		window.fuiTitleLink = link
	end

	local line = Skin.Line(window, "rimSoft")
	line:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", medal + T.space.sm, 0)
	line:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", -T.space.sm, 0)

	local pad = opts.padding or T.space.md
	window.contentTop = UI.WindowContentTop(opts.medallion, pad)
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
	function window:SetMedallion(name) UI.Medallion(self, name) end
	function window:Toggle() self:SetShown(not self:IsShown()) end
	function window:ResetPosition()
		if self.fuiStore then self.fuiStore[self.fuiKey] = nil end
		self:SetSize(opts.width or 480, (opts.height or 360) + extra)
		RestorePosition(self)
	end

	-- the saved size (the own windows' "Window size" option), after the place: as before
	function window:ApplyScale()
		if not opts.scale then return end
		self:SetScale(math.max(MIN_SCALE, math.min(tonumber(opts.scale()) or 1, MAX_SCALE)))
	end

	if opts.medallion then UI.Medallion(window, opts.medallion) end

	RestorePosition(window)
	window:ApplyScale()
	return window
end
