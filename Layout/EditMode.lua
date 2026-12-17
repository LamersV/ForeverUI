--[[
	ForeverUI - the HUD in the game's Edit Mode

	While the game's Edit Mode is open, every HUD frame registered here shows a box over it that
	looks and behaves like the game's own (Blizzard_EditMode, EditModeSystemSelectionTemplate):
		the box       covers the frame exactly, in the game's blue nine-slice; under the mouse
		              the brighter rim and "Click to edit", the frame's name in the tooltip
		click         selects it: the game's yellow nine-slice with the name on it (the game's
		              own selection is cleared, and selecting one of the game's clears ours);
		              the arrow keys then move it 1 px (Shift: 10 px)
		drag          moves the frame; on the drop it snaps (Layout/Snap.lua) to the screen, the
		              grid, the facing sides of the frames beside it (the game's and ours, the
		              chosen gap apart) and the sides and centres of any other, with the game's
		              red guide lines while dragging. Only when "Snap to elements" is on.
		right-click   puts the frame back in its default place (its own reset) and lets it go
	/foui hud shows the same boxes without Edit Mode; they then always snap (no grid).

	Linked frames: a frame dropped touching another stays linked to it (ForeverUIDB.hud.links,
	by HUD key, or "blizz:<name>" for one of the game's frames): when that one moves or changes
	size, the linked ones follow, and their boxes move along while it is dragged. A frame of the
	game is never anchored to ours (its layout would save an addon frame); ours are never
	anchored to anything either: following moves them through their own save path, so every
	frame keeps its own saved place on the screen.

	The bar (our window while the boxes are up): arrange (clears overlaps, Snap.Arrange, one
	undo), unlink all, and the gap between touching frames.

	The game's art is used on purpose here (the atlases editmode-actionbar-highlight/selected
	and its fonts): the boxes must be the same as the game's.

	Edit Mode itself is only listened to and read: the EventRegistry callbacks "EditMode.Enter"
	and "EditMode.Exit", whether its window is shown (it hides without "EditMode.Exit" when
	another panel locks it), IsSnapEnabled, its grid lines, registeredSystemFrames, and hooks
	after SelectSystem, OnSystemPositionChange and OnSystemSettingChange. The only call into it
	is ClearSelectedSystem, which the game runs through its own secure delegate. Nothing is
	written into EditModeManagerFrame or any Blizzard table: no taint.

	Nothing runs all the time: the boxes follow their frames' OnShow / OnHide / OnSizeChanged,
	and only while they are up. Never in combat: the boxes hide when combat starts (a drag in
	progress is dropped where it began) and come back after it; /foui hud ends at combat; links
	waiting to follow do so after it.

	F.HUD:Register(frame, opts)
		key      unique name (the frame's position key)
		label    text on the box
		reset    function: the frame back to its default place
		save     function(frame): the frame's own save path; without it the position is
		         written to store[key] as {point, relPoint, x, y} (F.SavePoint's format)
		store    table, or a function returning it, for the default save
		shown    function(frame) -> whether the box shows (default: always)
--]]

local _, F = ...
local T = F.Theme
local UI = F.UI
local L = F.L
local Snap = F.HUDSnap

local HUD = {}
F.HUD = HUD

local MIN_WIDTH, MIN_HEIGHT = 64, T.size.controlSmall -- a box over an empty frame
local RANGE = 8 -- the game's magnetism range in screen pixels, when its manager has none
local GUIDE_PIXELS = 1.5 -- the game's guide lines (MagnetismPreviewLineMixin)
local GAP_MAX = 16
local NUDGE, NUDGE_BIG = 1, 10
local BLIZZ = "blizz:"

-- the game's EditModeSystemSelectionLayout
local HIGHLIGHT_KIT, SELECTED_KIT = "editmode-actionbar-highlight", "editmode-actionbar-selected"
local SELECTION_LAYOUT = {
	TopRightCorner = {atlas = "%s-NineSlice-Corner", mirrorLayout = true, x = 8, y = 8},
	TopLeftCorner = {atlas = "%s-NineSlice-Corner", mirrorLayout = true, x = -8, y = 8},
	BottomLeftCorner = {atlas = "%s-NineSlice-Corner", mirrorLayout = true, x = -8, y = -8},
	BottomRightCorner = {atlas = "%s-NineSlice-Corner", mirrorLayout = true, x = 8, y = -8},
	TopEdge = {atlas = "_%s-NineSlice-EdgeTop"},
	BottomEdge = {atlas = "_%s-NineSlice-EdgeBottom"},
	LeftEdge = {atlas = "!%s-NineSlice-EdgeLeft"},
	RightEdge = {atlas = "!%s-NineSlice-EdgeRight"},
	Center = {atlas = "%s-NineSlice-Center", x = -8, y = 8, x1 = 8, y1 = -8},
}
local PIECES = {"TopLeftCorner", "TopRightCorner", "BottomLeftCorner", "BottomRightCorner",
	"TopEdge", "BottomEdge", "LeftEdge", "RightEdge", "Center"}
-- the label shrinks through these until it fits (ShrinkUntilTruncateFontStringMixin)
local LABEL_FONTS = {"GameFontHighlightLarge", "GameFontHighlightMedium", "GameFontHighlightSmall"}
local ARROWS = {UP = {0, 1}, DOWN = {0, -1}, LEFT = {-1, 0}, RIGHT = {1, 0}}

local entries, byKey = {}, {}
local hooked = setmetatable({}, {__mode = "k"}) -- frames whose scripts we follow
local editMode = false -- between "EditMode.Enter" and "EditMode.Exit"
local manual = false -- /foui hud
local combat = InCombatLockdown()
local active = false -- the boxes are up
local dragging -- the box being dragged
local selected -- the box selected (yellow)
local undo -- the last arrange, to put back: {{key, dx, dy}, ...}
local guides, bar
local ShowOptions, HideOptions -- the options of the selected box (below)


--[[ Saved data ]]--

local data
local function DB()
	if not data and F.saved then
		data = (F:DomainData("hud"))
		if type(data.links) ~= "table" then data.links = {} end
		if type(data.gap) ~= "number" then data.gap = 0 end
	end
	return data or {links = {}, gap = 0}
end

local function Store(opts)
	local store = opts.store
	if type(store) == "function" then store = store() end
	return type(store) == "table" and store or nil
end

local function Save(entry)
	local frame, opts = entry.frame, entry.opts
	if opts.save then
		F.Call(opts.save, frame)
		return
	end
	local store = Store(opts)
	local point, _, relPoint, x, y = frame:GetPoint(1)
	if store and type(point) == "string" and type(relPoint) == "string" and type(x) == "number" and type(y) == "number" then
		store[opts.key] = {point, relPoint, x, y}
	end
end


--[[ Geometry (UIParent units) ]]--

-- A region's rect {l, r, b, t}, or nil without one; into: a table to fill again instead of a new
-- one (a drag asks every frame).
local function RectOf(region, into)
	local left, bottom, width, height = region:GetRect()
	if not left or not width then return nil end
	local ratio = region:GetEffectiveScale() / UIParent:GetEffectiveScale()
	local rect = into or {}
	rect[1], rect[2], rect[3], rect[4] = left * ratio, (left + width) * ratio, bottom * ratio, (bottom + height) * ratio
	return rect
end

-- An entry's box: its frame's rect, at least MIN_* around its centre.
local function BoxRect(entry)
	local rect = RectOf(entry.frame) or {0, 0, 0, 0}
	local cx, cy = (rect[1] + rect[2]) / 2, (rect[3] + rect[4]) / 2
	local w, h = math.max(rect[2] - rect[1], MIN_WIDTH) / 2, math.max(rect[4] - rect[3], MIN_HEIGHT) / 2
	return {cx - w, cx + w, cy - h, cy + h}
end

local function Screen()
	local l, b, w, h = UIParent:GetRect()
	return {l, l + w, b, b + h}
end

local function Manager()
	return rawget(_G, "EditModeManagerFrame")
end

-- One of the game's Edit Mode frames: its selection's rect (what its box shows), else its own.
local function BlizzRect(system)
	local selection = system.Selection
	return (F.IsFrame(selection) and RectOf(selection)) or RectOf(system)
end

-- The game's Edit Mode frames shown now (read from its list, never written).
local function BlizzSystems()
	local list = {}
	local manager = Manager()
	local systems = manager and manager.registeredSystemFrames
	if type(systems) ~= "table" then return list end
	for _, system in ipairs(systems) do
		if F.IsFrame(system) and system:IsVisible() then
			local rect = BlizzRect(system)
			if rect then
				local name = system:GetName()
				rect.id = name and (BLIZZ .. name) or nil
				list[#list + 1] = rect
			end
		end
	end
	return list
end

-- The rect of a link's target (a HUD key or "blizz:<name>"), or nil when it is not there.
local function TargetRect(id)
	if type(id) ~= "string" then return nil end
	if id:sub(1, #BLIZZ) == BLIZZ then
		local system = rawget(_G, id:sub(#BLIZZ + 1))
		return F.IsFrame(system) and BlizzRect(system) or nil
	end
	local entry = byKey[id]
	return entry and BoxRect(entry) or nil
end

-- Moves an entry's frame by dx, dy (UIParent units) and saves it through its own path.
local function MoveBy(entry, dx, dy)
	if combat or InCombatLockdown() then return false end
	if math.abs(dx) < 0.01 and math.abs(dy) < 0.01 then return false end
	local frame = entry.frame
	local ratio = UIParent:GetEffectiveScale() / frame:GetEffectiveScale()
	dx, dy = dx * ratio, dy * ratio
	local point, relativeTo, relPoint, x, y = frame:GetPoint(1)
	if type(point) == "string" and type(x) == "number" and type(y) == "number"
		and (relativeTo == nil or relativeTo == UIParent) then
		-- same anchor point (the one the frame saves), new offsets
		frame:ClearAllPoints()
		frame:SetPoint(point, UIParent, relPoint, x + dx, y + dy)
	else
		-- no anchor, or one on another frame: by its centre from UIParent's bottom left
		-- (GetCenter and the offsets are both in the frame's own units)
		local fx, fy = frame:GetCenter()
		if not fx then return false end
		frame:ClearAllPoints()
		frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", fx + dx, fy + dy)
	end
	Save(entry)
	return true
end


--[[ Links ]]--

local function Links()
	return DB().links
end

local function IsBlizz(id)
	return type(id) == "string" and id:sub(1, #BLIZZ) == BLIZZ
end

-- Every key linked to key, directly or through others (a set).
local function Descendants(key, set)
	set = set or {}
	for child, link in pairs(Links()) do
		if link.to == key and not set[child] then
			set[child] = true
			Descendants(child, set)
		end
	end
	return set
end

-- Puts a linked frame where its link says, from its target as it is now.
local function Place(key)
	local link, entry = Links()[key], byKey[key]
	if not (link and entry) then return end
	local target = TargetRect(link.to)
	if not target then return end
	local tx, ty = Snap.PointOf(target, link.relPoint)
	local mx, my = Snap.PointOf(BoxRect(entry), link.point)
	MoveBy(entry, tx + (link.x or 0) - mx, ty + (link.y or 0) - my)
end

-- The frames linked to key follow it (and theirs follow them).
local function Follow(key, seen)
	seen = seen or {}
	if seen[key] then return end
	seen[key] = true
	for child, link in pairs(Links()) do
		if link.to == key then
			Place(child)
			Follow(child, seen)
		end
	end
end

-- Every link from its roots (the game's frames, and ours linked to nothing).
local function FollowAll()
	local seen, links = {}, Links()
	for _, link in pairs(links) do
		local to = link.to
		if IsBlizz(to) or not links[to] then Follow(to, seen) end
	end
end

-- (links whose frames are gone stay: a part turned off may come back)
local function Unlink(key)
	Links()[key] = nil
end


--[[ Snapping and guide lines ]]--

local function SnapEnabled()
	if not editMode then return true end -- /foui hud
	local manager = Manager()
	if manager and manager.IsSnapEnabled then
		return manager:IsSnapEnabled() and true or false
	end
	return true
end

local function Magnetism()
	return rawget(_G, "EditModeMagnetismManager")
end

-- The range in UIParent units (the game compares distance * UIParent's scale with it).
local function Range()
	local manager = Magnetism()
	local range = manager and type(manager.magnetismRange) == "number" and manager.magnetismRange or RANGE
	return range / UIParent:GetEffectiveScale()
end

-- What a box can snap to, taken when its drag starts (nothing else moves meanwhile): the
-- game's frames shown, our other boxes but the ones linked to it, and the grid lines; with them
-- the screen, the range and the gap (Snap.Find's opts), read once for the whole drag.
local function Targets(mover)
	local own = mover.entry.opts.key
	local skip = Descendants(own)
	local frames = BlizzSystems()
	for _, entry in ipairs(entries) do
		local other = entry.mover
		local key = entry.opts.key
		if other and other ~= mover and other:IsShown() and not skip[key] then
			local rect = RectOf(other)
			if rect then
				rect.id = key
				frames[#frames + 1] = rect
			end
		end
	end
	local vertical, horizontal = {}, {}
	local manager = Magnetism()
	local grid = editMode and manager and manager.magneticGridLines
	if type(grid) == "table" then
		for _, x in pairs(grid.vertical or {}) do
			if type(x) == "number" then vertical[#vertical + 1] = x end
		end
		for _, y in pairs(grid.horizontal or {}) do
			if type(y) == "number" then horizontal[#horizontal + 1] = y end
		end
	end
	return {frames = frames, vertical = vertical, horizontal = horizontal,
		opts = {screen = Screen(), range = Range(), gap = DB().gap}}
end

local dragRect = {} -- the dragged box's rect, filled again at each look (no new table per frame)

-- Where a box being dragged snaps now: dx, dy, lineX, lineY, link (nothing when off). noLink: the
-- link is not worked out (each frame of a drag wants only the lines; the drop wants it).
local function Find(mover, noLink)
	local targets = mover.targets
	if not targets or not SnapEnabled() then return 0, 0 end
	local rect = RectOf(mover, dragRect)
	if not rect then return 0, 0 end
	return Snap.Find(rect, targets, targets.opts, noLink)
end

-- (the lines hidden and forgotten: the next drag anchors them again and takes their thickness
-- again, the UI scale may have changed)
local function HideGuides()
	if not guides then return end
	guides:Hide()
	guides.X:Hide()
	guides.Y:Hide()
	guides.lineX, guides.lineY, guides.thick = nil, nil, nil
end

-- The guide lines where the box snaps now; each frame of a drag asks, a line is anchored again
-- only when it moved.
local function ShowGuides(lineX, lineY)
	if not guides then
		guides = CreateFrame("Frame", nil, UIParent)
		guides:SetAllPoints(UIParent)
		guides:SetFrameStrata("FULLSCREEN_DIALOG")
		guides.X = guides:CreateTexture(nil, "OVERLAY")
		guides.Y = guides:CreateTexture(nil, "OVERLAY")
		guides.X:SetColorTexture(T.RGBA("danger", 1))
		guides.Y:SetColorTexture(T.RGBA("danger", 1))
		guides.X:Hide()
		guides.Y:Hide()
	end
	if not guides.thick then
		local thick = GUIDE_PIXELS
		if PixelUtil and PixelUtil.ConvertPixelsToUI then
			thick = PixelUtil.ConvertPixelsToUI(GUIDE_PIXELS, UIParent:GetEffectiveScale())
		end
		guides.thick = thick
		guides.X:SetWidth(thick)
		guides.Y:SetHeight(thick)
	end
	if lineX ~= guides.lineX then
		guides.lineX = lineX
		guides.X:SetShown(lineX ~= nil)
		if lineX then
			local left = UIParent:GetRect()
			guides.X:ClearAllPoints()
			guides.X:SetPoint("TOP", UIParent, "TOPLEFT", lineX - left, 0)
			guides.X:SetPoint("BOTTOM", UIParent, "BOTTOMLEFT", lineX - left, 0)
		end
	end
	if lineY ~= guides.lineY then
		guides.lineY = lineY
		guides.Y:SetShown(lineY ~= nil)
		if lineY then
			local _, bottom = UIParent:GetRect()
			guides.Y:ClearAllPoints()
			guides.Y:SetPoint("LEFT", UIParent, "BOTTOMLEFT", 0, lineY - bottom)
			guides.Y:SetPoint("RIGHT", UIParent, "BOTTOMRIGHT", 0, lineY - bottom)
		end
	end
	guides:SetShown(lineX ~= nil or lineY ~= nil)
end


--[[ The boxes ]]--

-- The game's selection nine-slice on a frame of ours, in a texture kit (run again to change
-- the kit, as the game does: it keeps the pieces and swaps their atlases).
local function SetKit(frame, kit)
	NineSliceUtil.ApplyLayout(frame, SELECTION_LAYOUT, kit)
end

local function Name(entry)
	return entry.opts.label or entry.opts.key
end

-- A link target's name: our box's label, or the game's frame's own name.
local function TargetName(id)
	if IsBlizz(id) then
		local system = rawget(_G, id:sub(#BLIZZ + 1))
		if F.IsFrame(system) and system.GetSystemName then
			local ok, name = pcall(system.GetSystemName, system)
			if ok and type(name) == "string" then return name end
		end
		return id:sub(#BLIZZ + 1)
	end
	local entry = byKey[id]
	return entry and Name(entry) or id
end

-- The label as the game shows it: the name while selected, "Click to edit" under the mouse,
-- nothing at rest; it shrinks a font size at a time until it fits.
local function UpdateLabel(mover)
	local label = mover.Label
	local isSelected = selected == mover
	if not (isSelected or mover.hover) then
		label:Hide()
		return
	end
	local text = isSelected and Name(mover.entry)
		or rawget(_G, "HUD_EDIT_MODE_INSTRUCTIONS_CLICK_TO_EDIT") or L.HUD_CLICK_TO_EDIT
	local width = mover:GetWidth()
	for _, fontName in ipairs(LABEL_FONTS) do
		local font = rawget(_G, fontName)
		if font then label:SetFontObject(font) end
		label:SetText(text)
		if label:GetStringWidth() <= width then break end
	end
	label:Show()
end

local function Paint(mover)
	local kit = (selected == mover or dragging == mover) and SELECTED_KIT or HIGHLIGHT_KIT
	if mover.kit ~= kit then
		SetKit(mover.Selection, kit)
		mover.kit = kit
	end
	mover.HoverGlow:SetShown(mover.hover and true or false)
	UpdateLabel(mover)
end

-- The box over its frame.
local function Fit(mover)
	local rect = BoxRect(mover.entry)
	local left, bottom = UIParent:GetRect()
	mover:ClearAllPoints()
	mover:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", rect[1] - left, rect[3] - bottom)
	mover:SetSize(rect[2] - rect[1], rect[4] - rect[3])
end

local function FitAll()
	for _, entry in ipairs(entries) do
		local mover = entry.mover
		if mover and mover:IsShown() and mover ~= dragging and not mover.following then Fit(mover) end
	end
end

local function Select(mover)
	local previous = selected
	selected = mover
	if previous and previous ~= mover then
		previous:EnableKeyboard(false)
		Paint(previous)
	end
	if mover then
		-- one selection at a time, as in the game (its own secure path clears its systems)
		local manager = Manager()
		if editMode and manager and manager.ClearSelectedSystem then
			HUD.clearing = true
			manager:ClearSelectedSystem()
			HUD.clearing = false
		end
		-- the arrow keys move it (the others go on to the game)
		mover:EnableKeyboard(true)
		Paint(mover)
		ShowOptions(mover)
	else
		HideOptions()
	end
end

-- Ends a drag; apply: snap the box, move the frame by what the box moved, link it to the frame
-- it touches (or let it go), and the frames linked to it follow.
local function Drop(mover, apply)
	mover:StopMovingOrSizing()
	mover:SetScript("OnUpdate", nil)
	HideGuides()
	if dragging == mover then dragging = nil end
	local entry = mover.entry
	local key = entry.opts.key
	local cx, cy = mover:GetCenter()
	if apply and not combat and not InCombatLockdown() and cx and mover.startX then
		local sx, sy, _, _, link = Find(mover)
		MoveBy(entry, cx + sx - mover.startX, cy + sy - mover.startY)
		if link and link.to ~= key and not Descendants(key)[link.to] then
			Links()[key] = link
		else
			Unlink(key)
		end
		Follow(key)
		undo = nil
		T.Play("click")
		HUD:UpdateBar()
	end
	for _, follower in ipairs(mover.followers or {}) do follower.mover.following = nil end
	mover.startX, mover.startY, mover.targets, mover.followers = nil, nil, nil, nil
	Fit(mover)
	FitAll()
	Paint(mover)
end

-- OnUpdate only while a box is dragged: the guide lines, and the boxes linked to it move along.
local function OnDragUpdate(mover)
	local _, _, lineX, lineY = Find(mover, true)
	ShowGuides(lineX, lineY)
	local cx, cy = mover:GetCenter()
	if not cx or not mover.followers then return end
	local dx, dy = cx - mover.startX, cy - mover.startY
	for _, follower in ipairs(mover.followers) do
		follower.mover:ClearAllPoints()
		follower.mover:SetPoint("CENTER", UIParent, "BOTTOMLEFT", follower.x + dx, follower.y + dy)
	end
end

local function OnDragStart(mover)
	if combat or InCombatLockdown() or dragging then return end
	local cx, cy = mover:GetCenter()
	if not cx then return end
	-- free of the frame while dragged (the frame moves once, on the drop)
	mover.startX, mover.startY = cx, cy
	mover.targets = Targets(mover)
	mover.followers = {}
	for key in pairs(Descendants(mover.entry.opts.key)) do
		local other = byKey[key] and byKey[key].mover
		if other and other:IsShown() then
			local ox, oy = other:GetCenter()
			if ox then
				other.following = true
				mover.followers[#mover.followers + 1] = {mover = other, x = ox, y = oy}
			end
		end
	end
	mover:ClearAllPoints()
	mover:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cx, cy)
	dragging = mover
	Select(mover)
	GameTooltip_Hide()
	mover:StartMoving()
	mover:SetScript("OnUpdate", OnDragUpdate)
end

local function OnDragStop(mover)
	if dragging == mover then
		Drop(mover, true)
	end
end

local function Reset(entry)
	local opts = entry.opts
	Unlink(opts.key)
	if opts.reset then
		F.Call(opts.reset)
	else
		local store = Store(opts)
		if store then store[opts.key] = nil end
	end
	undo = nil
	T.Play("click")
	-- (a part's reset may place its frame on the next frame)
	F:NextFrame("hud:reset", function()
		Follow(opts.key)
		FitAll()
	end)
end

-- Arrow keys: 1 px (Shift: 10); a linked frame keeps its link, a little further.
local function OnKeyDown(mover, key)
	if combat or InCombatLockdown() then return end -- (the boxes are hidden then anyway)
	local arrow = ARROWS[key]
	if not arrow or dragging or selected ~= mover then
		mover:SetPropagateKeyboardInput(true)
		return
	end
	mover:SetPropagateKeyboardInput(false)
	local step = IsShiftKeyDown() and NUDGE_BIG or NUDGE
	local entry = mover.entry
	local own = entry.opts.key
	local dx, dy = arrow[1] * step, arrow[2] * step
	if MoveBy(entry, dx, dy) then
		local link = Links()[own]
		if link then link.x, link.y = (link.x or 0) + dx, (link.y or 0) + dy end
		Follow(own)
		undo = nil
		FitAll()
	end
end

local function Tooltip(mover)
	local entry = mover.entry
	local own = entry.opts.key
	local lines = {L.HUD_MOVER_TIP}
	local link = Links()[own]
	if link then lines[#lines + 1] = L.HUD_LINKED_TO:format(TargetName(link.to)) end
	local count = 0
	for _ in pairs(Descendants(own)) do count = count + 1 end
	if count > 0 then lines[#lines + 1] = L.HUD_LINKED_HERE:format(count) end
	UI.ShowTooltip(mover, Name(entry), table.concat(lines, "\n"), "ANCHOR_CURSOR")
end

local function CreateMover(entry)
	local mover = CreateFrame("Frame", nil, UIParent)
	mover.entry = entry
	mover:SetFrameStrata("HIGH")
	mover:SetFrameLevel(1000)
	mover:SetToplevel(true)
	mover:SetClampedToScreen(true)
	mover:SetMovable(true)
	if mover.SetDontSavePosition then mover:SetDontSavePosition(true) end
	mover:EnableMouse(true)
	mover:EnableKeyboard(false)
	mover:SetPropagateKeyboardInput(true)
	mover:RegisterForDrag("LeftButton")

	-- the game's selection: its nine-slice, and the same again added at 40% under the mouse
	-- (each in a child frame of ours: the game's layout code keeps its pieces on the frame)
	mover.Selection = CreateFrame("Frame", nil, mover)
	mover.Selection:SetAllPoints()
	SetKit(mover.Selection, HIGHLIGHT_KIT)
	mover.kit = HIGHLIGHT_KIT
	mover.HoverGlow = CreateFrame("Frame", nil, mover)
	mover.HoverGlow:SetAllPoints()
	mover.HoverGlow:SetAlpha(0.4)
	SetKit(mover.HoverGlow, HIGHLIGHT_KIT)
	for _, name in ipairs(PIECES) do
		local piece = mover.HoverGlow[name]
		if piece then piece:SetBlendMode("ADD") end
	end
	mover.HoverGlow:Hide()
	-- the label over both
	local top = CreateFrame("Frame", nil, mover)
	top:SetAllPoints()
	top:SetFrameLevel(mover:GetFrameLevel() + 3)
	mover.HoverGlow:SetFrameLevel(mover:GetFrameLevel() + 2)

	mover.Label = top:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
	mover.Label:SetAllPoints()
	mover.Label:SetWordWrap(false)
	mover.Label:Hide()

	mover:SetScript("OnDragStart", OnDragStart)
	mover:SetScript("OnDragStop", OnDragStop)
	mover:SetScript("OnKeyDown", OnKeyDown)
	mover:SetScript("OnMouseDown", function(self, button)
		if button == "LeftButton" and not dragging then
			Select(self)
			GameTooltip_Hide()
		end
	end)
	mover:SetScript("OnMouseUp", function(self, button)
		if button == "RightButton" and not dragging and not combat and not InCombatLockdown() then
			Reset(self.entry)
			Fit(self)
		end
	end)
	mover:SetScript("OnEnter", function(self)
		self.hover = true
		Paint(self)
		if dragging or selected == self then return end
		Tooltip(self)
	end)
	mover:SetScript("OnLeave", function(self)
		self.hover = false
		Paint(self)
		UI.HideTooltip()
	end)
	mover:Hide()
	return mover
end


--[[ The options of the selected box (as the game's EditModeSystemSettingsDialog) ]]--

-- opts.options of a registered frame names its rows on the options pages:
--	{page = key, paths = {...}}   those rows, in that order
--	{page = key, section = title} the rows of that section
--	{page = key, prefix = "frames.focus."}   every row whose path starts so, in the page's order
--	onOpen = function   runs before the link opens the whole page (to show this frame's rows)
-- They are drawn by the options window's own code (S:BuildRows): the same controls, values
-- and rules. Under them, as the game's: revert the changes made since the box was selected,
-- and back to the default place; a link opens the whole page.

local OPTIONS_WIDTH = 340
local OPTIONS_MAX = 420 -- the rows' area at most this high (then it scrolls)
local FOOTER_GAP = T.space.sm
local optionsWindow
local optionViews = {} -- key .. "|" .. which rows hide -> {holder, view, rows}
local snapshot = {} -- row -> its value when the box was selected

local function OptionRows(spec)
	local S = F.Settings
	if type(spec) ~= "table" or not S then return {} end
	S:Declare()
	local page = S.pages[spec.page]
	if not page then return {} end
	local rows = {}
	if spec.paths then
		local byPath = {}
		for _, row in ipairs(page.rows) do
			if row.path and byPath[row.path] == nil then byPath[row.path] = row end
		end
		for _, path in ipairs(spec.paths) do
			if byPath[path] then rows[#rows + 1] = byPath[path] end
		end
	elseif spec.section then
		for _, row in ipairs(page.rows) do
			if row.kind ~= "section" and row.section and row.section.label == spec.section then
				rows[#rows + 1] = row
			end
		end
	elseif spec.prefix then
		local prefix = spec.prefix
		for _, row in ipairs(page.rows) do
			if row.kind ~= "section" and type(row.path) == "string" and row.path:sub(1, #prefix) == prefix then
				rows[#rows + 1] = row
			end
		end
	end
	return rows
end

-- Which of rows hide now (a view is built for each such state, as the options page does).
local function HiddenMarks(rows)
	local marks = {}
	for index, row in ipairs(rows) do
		if row.hidden and row.hidden() then marks[#marks + 1] = index end
	end
	return table.concat(marks, ",")
end

local function RowsChanged(rows)
	local S = F.Settings
	for _, row in ipairs(rows or {}) do
		if snapshot[row] ~= nil and S:Get(row) ~= snapshot[row] then return true end
	end
	return false
end

local function UpdateRevert()
	local window = optionsWindow
	if not (window and window:IsShown() and window.current) then return end
	UI.SetEnabled(window.fuiRevert, RowsChanged(window.current.rows))
end

local function BuildOptionsWindow()
	local window = UI.Window({title = "", width = OPTIONS_WIDTH, height = 200, strata = "DIALOG"})
	local content = window.content
	local area, scroll = UI.ScrollArea(content)
	area:SetPoint("TOPLEFT")
	area:SetPoint("TOPRIGHT", -T.space.md, 0)
	window.fuiArea, window.fuiScroll = area, scroll

	local empty = UI.Label(content, L.HUD_OPTIONS_NONE, "Small")
	empty:SetPoint("TOPLEFT")
	empty:SetPoint("RIGHT")
	empty:SetJustifyH("LEFT")
	window.fuiEmpty = empty

	local all = UI.Link(content, {text = L.HUD_OPTIONS_ALL, onClick = function()
		local spec = window.current and window.current.spec
		if spec and F.Settings then
			if spec.onOpen then F.Call(spec.onOpen) end
			F.Settings:Open(spec.page)
		end
	end})
	all:SetPoint("BOTTOMLEFT")
	window.fuiAll = all
	local reset = UI.Button(content, {text = rawget(_G, "HUD_EDIT_MODE_RESET_POSITION") or L.HUD_OPTIONS_RESET,
		onClick = function()
			if selected then
				Reset(selected.entry)
				Fit(selected)
			end
		end})
	reset:SetPoint("BOTTOMLEFT", all, "TOPLEFT", 0, FOOTER_GAP)
	reset:SetPoint("RIGHT", content, "RIGHT")
	local revert = UI.Button(content, {text = rawget(_G, "HUD_EDIT_MODE_REVERT_CHANGES") or L.HUD_OPTIONS_REVERT,
		onClick = function()
			local S = F.Settings
			for _, row in ipairs(window.current and window.current.rows or {}) do
				if snapshot[row] ~= nil and S:Get(row) ~= snapshot[row] then S:Set(row, snapshot[row]) end
			end
			UpdateRevert()
		end})
	revert:SetPoint("BOTTOMLEFT", reset, "TOPLEFT", 0, FOOTER_GAP)
	revert:SetPoint("RIGHT", content, "RIGHT")
	window.fuiRevert = revert
	window.fuiFooter = all:GetHeight() + reset:GetHeight() + revert:GetHeight() + 3 * FOOTER_GAP

	if F.Settings then
		F.Settings:On("Changed", function()
			-- a change that hides or shows one of its rows: drawn again for the rows now
			local current = window:IsShown() and window.current
			if current and selected and HiddenMarks(current.rows) ~= current.marks then
				ShowOptions(selected, true)
			end
			-- (a size or a scale changed: the boxes over the frames again)
			if active then FitAll() end
			UpdateRevert()
		end)
	end
	return window
end

-- Beside the box, on the side with more room (the game's dialog sits apart, ours follows the box).
local function PlaceOptions(mover)
	local window = optionsWindow
	if not (window and mover) then return end
	local cx = mover:GetCenter()
	local screen = Screen()
	window:ClearAllPoints()
	if cx and cx > (screen[1] + screen[2]) / 2 then
		window:SetPoint("TOPRIGHT", mover, "TOPLEFT", -T.space.md, 0)
	else
		window:SetPoint("TOPLEFT", mover, "TOPRIGHT", T.space.md, 0)
	end
end

-- keep: the same box again (its rows changed what hides): the values to revert to stay
ShowOptions = function(mover, keep)
	optionsWindow = optionsWindow or BuildOptionsWindow()
	local window = optionsWindow
	local entry = mover.entry
	local spec = entry.opts.options
	local rows = OptionRows(spec)
	local marks = HiddenMarks(rows)
	local key = entry.opts.key .. "|" .. marks
	local current = optionViews[key]
	if not current then
		local holder = CreateFrame("Frame", nil, window.fuiScroll)
		holder:SetPoint("TOPLEFT")
		holder:SetPoint("RIGHT")
		local width = OPTIONS_WIDTH - 2 * T.space.md - T.space.md
		local view = #rows > 0 and F.Settings:BuildRows(holder, rows, width) or {height = 1}
		holder:SetHeight(view.height)
		current = {holder = holder, view = view, rows = rows, spec = spec, marks = marks}
		optionViews[key] = current
	end
	for _, other in pairs(optionViews) do other.holder:SetShown(other == current) end
	window.current = current
	if current.view.Refresh then current.view:Refresh() end

	if not keep then
		wipe(snapshot)
		local S = F.Settings
		for _, row in ipairs(current.rows) do
			if S:IsValue(row) then snapshot[row] = S:Get(row) end
		end
	end

	local hasRows = #current.rows > 0
	window.fuiEmpty:SetShown(not hasRows)
	window.fuiAll:SetShown(current.spec ~= nil)
	window.fuiScroll:SetHeight(current.view.height)
	local areaHeight = hasRows and math.min(current.view.height, OPTIONS_MAX) or window.fuiEmpty:GetStringHeight()
	window.fuiArea:SetHeight(math.max(1, areaHeight))
	window.fuiArea:SetVerticalScroll(0)
	window:SetTitle(Name(entry))
	window:SetHeight(-window.contentTop + areaHeight + window.fuiFooter + T.space.md + T.space.md)
	PlaceOptions(mover)
	window:Show()
	UpdateRevert()
end

HideOptions = function()
	if optionsWindow and optionsWindow:IsShown() then
		optionsWindow.current = nil
		optionsWindow:Hide()
	end
end


--[[ Arranging ]]--

-- Our shown frames in groups (one linked to nothing, with every shown frame linked to it) as
-- the units to arrange; frames linked to the game's frames stay where they are (obstacles).
function HUD:Arrange()
	if not active or combat or InCombatLockdown() then return end
	local links = Links()
	local units, obstacles = {}, BlizzSystems()
	for _, entry in ipairs(entries) do
		local mover, key = entry.mover, entry.opts.key
		if mover and mover:IsShown() then
			local root = key
			local seen = {}
			while links[root] and not seen[root] and not IsBlizz(links[root].to) do
				seen[root] = true
				root = links[root].to
			end
			if links[root] and IsBlizz(links[root].to) then
				obstacles[#obstacles + 1] = RectOf(mover)
			elseif root == key then
				local rect = RectOf(mover)
				for child in pairs(Descendants(key)) do
					local other = byKey[child] and byKey[child].mover
					local r = other and other:IsShown() and RectOf(other)
					if r then
						rect[1], rect[2] = math.min(rect[1], r[1]), math.max(rect[2], r[2])
						rect[3], rect[4] = math.min(rect[3], r[3]), math.max(rect[4], r[4])
					end
				end
				rect.entry = entry
				units[#units + 1] = rect
			end
		end
	end
	local moves = Snap.Arrange(units, obstacles, Screen(), DB().gap)
	local done = {}
	for unit, move in pairs(moves) do
		local key = unit.entry.opts.key
		if MoveBy(unit.entry, move[1], move[2]) then
			Follow(key)
			done[#done + 1] = {key, -move[1], -move[2]}
		end
	end
	undo = #done > 0 and done or nil
	FitAll()
	F:Print(#done > 0 and L.HUD_ARRANGED:format(#done) or L.HUD_ARRANGED_NONE)
	T.Play("click")
	self:UpdateBar()
end

function HUD:Undo()
	if not undo or combat or InCombatLockdown() then return end
	for _, move in ipairs(undo) do
		local entry = byKey[move[1]]
		if entry and MoveBy(entry, move[2], move[3]) then Follow(move[1]) end
	end
	undo = nil
	FitAll()
	T.Play("click")
	self:UpdateBar()
end

function HUD:UnlinkAll()
	wipe(Links())
	self:UpdateBar()
end


--[[ The bar ]]--

local function BuildBar()
	-- (no global name: Escape must leave Edit Mode, not close this first)
	local window = UI.Window({title = L.HUD_BAR_TITLE, width = 300, height = 196,
		store = DB(), key = "bar", point = {"TOP", 0, -80}, strata = "DIALOG",
		onClose = function() if not HUD.hidingBar then HUD.barClosed = true end end})
	local content = window.content
	local arrange = UI.Button(content, {text = L.HUD_ARRANGE, style = "primary", width = 134,
		tooltip = L.HUD_ARRANGE_TIP, onClick = function() HUD:Arrange() end})
	arrange:SetPoint("TOPLEFT", 0, 0)
	local back = UI.Button(content, {text = L.HUD_UNDO, width = 134, tooltip = L.HUD_UNDO_TIP,
		onClick = function() HUD:Undo() end})
	back:SetPoint("TOPRIGHT", 0, 0)
	local unlink = UI.Button(content, {text = L.HUD_UNLINK_ALL, style = "ghost", tooltip = L.HUD_UNLINK_ALL_TIP,
		onClick = function()
			UI.Confirm({title = L.HUD_UNLINK_ALL, text = L.HUD_UNLINK_CONFIRM, onAccept = function() HUD:UnlinkAll() end})
		end})
	unlink:SetPoint("TOPLEFT", arrange, "BOTTOMLEFT", 0, -T.space.sm)
	unlink:SetPoint("TOPRIGHT", back, "BOTTOMRIGHT", 0, -T.space.sm)
	local gap = UI.Slider(content, {label = L.HUD_GAP, min = 0, max = GAP_MAX, step = 1, value = DB().gap,
		width = 276, onChange = function(value) DB().gap = value end})
	gap:SetPoint("TOPLEFT", unlink, "BOTTOMLEFT", 0, -T.space.md)
	local note = UI.Label(content, L.HUD_BAR_NOTE, "Small")
	note:SetPoint("TOPLEFT", gap, "BOTTOMLEFT", 0, -T.space.sm)
	note:SetPoint("RIGHT", content, "RIGHT")
	note:SetJustifyH("LEFT")
	window.fuiBack, window.fuiUnlink = back, unlink
	return window
end

function HUD:UpdateBar()
	if not bar then return end
	UI.SetEnabled(bar.fuiBack, undo ~= nil)
	UI.SetEnabled(bar.fuiUnlink, next(Links()) ~= nil)
end


--[[ Showing ]]--

-- Edit Mode counts while its window is shown: another panel can hide it (a "lock") without
-- "EditMode.Exit", and it comes back later without "EditMode.Enter".
local function EditModeOpen()
	if not editMode then return false end
	local manager = Manager()
	if manager and manager.IsShown then
		return manager:IsShown() and true or false
	end
	return true
end

local function Wanted(entry)
	local check = entry.opts.shown
	if not check then return true end
	-- (a callback's error is reported; the box then counts as not wanted)
	return F.Call(check, entry.frame) and true or false
end

-- Shows or hides every box for the state now; true when any box is shown.
function HUD:Refresh()
	active = (manual or EditModeOpen()) and not combat
	local any = false
	for _, entry in ipairs(entries) do
		local mover = entry.mover
		if active and Wanted(entry) then
			if not mover then
				mover = CreateMover(entry)
				entry.mover = mover
			end
			if mover ~= dragging and not mover.following then Fit(mover) end
			mover:Show()
			Paint(mover)
			any = true
		elseif mover then
			if mover == dragging then Drop(mover, false) end
			if mover == selected then Select(nil) end
			mover.hover = false
			mover:EnableKeyboard(false)
			mover:Hide()
		end
	end
	if not active then
		if selected then Select(nil) end
		undo = nil
		HUD.barClosed = nil
	end
	if active and any and not HUD.barClosed then
		bar = bar or BuildBar()
		bar:Show()
		self:UpdateBar()
	elseif bar and bar:IsShown() then
		HUD.hidingBar = true
		bar:Hide()
		HUD.hidingBar = nil
	end
	-- (the faded HUD shows in full while it is being arranged: Layout/Fade.lua)
	if F.Fade then F.Fade:SetEditing(active) end
	return any
end

-- Something changed (a frame shown, hidden or resized; Edit Mode locked): once, next frame.
local function Changed()
	if editMode or manual then
		F:NextFrame("hud:refresh", function() HUD:Refresh() end)
	end
end

local function FollowSoon()
	F:After("hud:follow", function()
		F:RunOutOfCombat("hud:follow", function()
			FollowAll()
			if active then FitAll() end
		end)
	end, 0.1)
end

-- A registered frame: its box follows its scripts (hooked once per frame); a resize moves the
-- frames linked to it.
local function Watch(entry)
	local frame = entry.frame
	if hooked[frame] or not frame.HookScript then return end
	-- (a protected frame's scripts are hooked out of combat only)
	if InCombatLockdown() and frame.IsProtected and frame:IsProtected() then
		F:RunOutOfCombat("hud:watch:" .. tostring(entry.opts.key), function() Watch(entry) end)
		return
	end
	hooked[frame] = true
	frame:HookScript("OnShow", Changed)
	frame:HookScript("OnHide", Changed)
	frame:HookScript("OnSizeChanged", function()
		Changed()
		local key = entry.opts.key
		if not dragging and byKey[key] == entry and next(Links()) then
			for _, link in pairs(Links()) do
				if link.to == key then
					FollowSoon()
					break
				end
			end
		end
	end)
end

function HUD:Register(frame, opts)
	assert(type(frame) == "table" and type(opts) == "table" and opts.key, "F.HUD:Register(frame, {key = ...})")
	local entry = byKey[opts.key]
	if entry then
		-- the same key again (a frame made again): the newer one counts
		entry.frame, entry.opts = frame, opts
	else
		entry = {frame = frame, opts = opts}
		byKey[opts.key] = entry
		entries[#entries + 1] = entry
	end
	Watch(entry)
	if manual or editMode then
		self:Refresh()
	end
	return entry
end

-- /foui hud: the boxes without Edit Mode. Returns whether they are now on.
function HUD:Toggle()
	if combat or InCombatLockdown() then
		F:Print(L.HUD_COMBAT)
		return false
	end
	manual = not manual
	local any = self:Refresh()
	if manual then
		F:Print(any and L.HUD_ON or L.HUD_NOTHING)
	else
		F:Print(L.HUD_OFF)
	end
	return manual
end


--[[ Edit Mode and combat ]]--

-- Hooked on the first Edit Mode, when its window surely exists: one of the game's frames
-- selected lets ours go (as the game's own do); one of them moved or resized (and the frames
-- the game then places again) moves the frames linked to them; its window hidden or shown
-- (a lock) shows or hides the boxes.
local function HookManager()
	local manager = Manager()
	if HUD.hooked or not (manager and manager.SelectSystem) then return end
	HUD.hooked = true
	hooksecurefunc(manager, "SelectSystem", function()
		if selected and not HUD.clearing then Select(nil) end
	end)
	if manager.OnSystemPositionChange then
		hooksecurefunc(manager, "OnSystemPositionChange", FollowSoon)
	end
	if manager.OnSystemSettingChange then
		hooksecurefunc(manager, "OnSystemSettingChange", FollowSoon)
	end
	manager:HookScript("OnShow", Changed)
	manager:HookScript("OnHide", Changed)
end

if EventRegistry and EventRegistry.RegisterCallback then
	EventRegistry:RegisterCallback("EditMode.Enter", function()
		HookManager()
		editMode = true
		HUD:Refresh()
	end, HUD)
	EventRegistry:RegisterCallback("EditMode.Exit", function()
		editMode = false
		HUD:Refresh()
		FollowSoon()
	end, HUD)
end

-- the game places its frames from its layout at login and on a layout change: ours follow
F:RegisterEvent("EDIT_MODE_LAYOUTS_UPDATED", FollowSoon)
F:RegisterEvent("PLAYER_ENTERING_WORLD", function()
	F:After("hud:login", FollowSoon, 2)
end)

F:RegisterEvent("PLAYER_REGEN_DISABLED", function()
	combat = true
	if manual then
		manual = false
		F:Print(L.HUD_COMBAT_CLOSED)
	end
	HUD:Refresh()
end)

F:RegisterEvent("PLAYER_REGEN_ENABLED", function()
	combat = false
	HUD:Refresh()
end)

F:RegisterCommand("hud", function() HUD:Toggle() end, L.CMD_HUD)
