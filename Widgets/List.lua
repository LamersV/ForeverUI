--[[
	ForeverUI - scrolling

	UI.List(parent, opts)          a long list drawn with recycled rows (the game's ScrollBox)
		opts.rowHeight (26), opts.spacing (2)
		opts.build(row)            once per row frame: create its textures and texts
		opts.update(row, data)     every time a row shows an item
		opts.onClick(row, data, mouseButton)
		opts.empty                 text shown while the list is empty; list:SetEmptyText(text)
		opts.selected(data)        true: the row shows as selected (the "selected" style, cyan), on
		                           show and at each list:Refresh() (call it after the selection changes)
		opts.headers               rows may be section headers, drawn by the list: an item with
		                           .header (true, or the header's text) and .text, .count (muted
		                           "(n)" after the text), .right (muted, at the right), .folded
		                           (true / false: a +/- and the row clicks as any row, onClick;
		                           nil: no mouse). A soft gold rule at its foot. The row's own cells
		                           go on body (build(row, body)): hidden while it is a header;
		                           update is not called for a header
		list:SetData(items)        an array; list:Refresh() redraws the shown rows
		list:RowWidth(width)       how wide its rows are when the list is width wide (default: now)

	UI.Columns(columns)            the columns of a list's rows that fit its width, the least
	                               needed dropped first (a window that can be narrow: the
	                               character window's pages). columns, left to right:
	                               {key, width, keep, least}: width 0 = the rest of the row (at
	                               least `least`, MIN_FLEX by default); keep 1 = the last dropped.
	                               cols:Fit(rowWidth) picks them (true when that changed);
	                               cols:Place(row) lays row[key] out (a font string or a frame;
	                               a column left out is hidden), once per change; cols:Shows(key)
	                               cols:Follow(list): fitted again to list's rows whenever its
	                               size changes (the rows and the head laid out again when that
	                               changed); cols:Refit(list) does it now (a page's OnShow)
	                               cols:Head(list, labels, opts): the columns' names in a strip
	                               just over list (labels: {key = text}), as wide as its rows,
	                               each over its column; follows the list (cols:Follow).
	                               opts.height (T.size.controlSmall), opts.gap (0: px between it
	                               and the list); opts.sort = {get = function() -> key, desc end,
	                               onClick = function(key)}: the names sort (the sorted one gold,
	                               a chevron pointing down for high first). Returns the head;
	                               head:Paint() after the sort changed

	UI.ScrollBox(parent, empty)    the pieces of a list for a view of one's own (a tree, rows of
	                               several templates): the game's ScrollBox and our bar inside
	                               parent, and a notice for an empty list (text empty); returns
	                               box, bar, notice. UI.SetScrollView(box, bar, view) binds the
	                               view (the bar shows only while there is something to scroll)

	UI.ScrollArea(parent)          free content that scrolls: returns the area and its
	                               content frame (set the content's height to what it holds)

	UI.SkinScrollBar(bar)          the theme's look on a MinimalScrollBar (both above use it)

	Rows light up gold under the mouse, as every clickable row of the interface does.
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local UI = F.UI

local BAR_GAP = 6
local THUMB_WIDTH = 4


--[[ Scroll bar ]]--

-- The game's thin scroll bar (MinimalScrollBar: its scrolling, dragging and steppers) with
-- our look: its art goes (alpha 0 survives the atlases it swaps on hover) and a neutral
-- track, thumb and chevrons are drawn on top.

local function HideArt(frame)
	if not frame then return end
	for _, region in ipairs({frame:GetRegions()}) do
		if region:IsObjectType("Texture") then region:SetAlpha(0) end
	end
end

local function PaintThumb(thumb)
	local color = thumb.fuiDragging and "accent" or (thumb.fuiHover and "textMuted" or "edgeHover")
	thumb.fuiTexture:SetColorTexture(T.RGBA(color))
end

local function PaintStepper(stepper)
	local color = not stepper:IsEnabled() and "textDisabled" or (stepper.fuiHover and "text" or "textMuted")
	stepper.fuiIcon:SetVertexColor(T.RGBA(color))
end

local function SkinStepper(stepper, up)
	if not stepper then return end
	HideArt(stepper)
	local icon = Skin.Glyph(stepper, "chevron", T.size.glyphTiny, "OVERLAY", nil, "textMuted")
	icon:SetPoint("CENTER")
	if up then icon:SetTexCoord(0, 1, 1, 0) end -- (the chevron points down; flipped, it points up)
	stepper.fuiIcon = icon
	stepper:HookScript("OnEnter", function(self) self.fuiHover = true; PaintStepper(self) end)
	stepper:HookScript("OnLeave", function(self) self.fuiHover = false; PaintStepper(self) end)
	stepper:HookScript("OnEnable", PaintStepper)
	stepper:HookScript("OnDisable", PaintStepper)
	PaintStepper(stepper)
end

function UI.SkinScrollBar(bar)
	if not bar or bar.fuiSkinned then return bar end
	bar.fuiSkinned = true
	local track = bar.GetTrack and bar:GetTrack() or bar.Track
	local thumb = bar.GetThumb and bar:GetThumb() or (track and track.Thumb)
	HideArt(bar)
	HideArt(track)
	if track then
		local line = track:CreateTexture(nil, "BACKGROUND", nil, 1)
		line:SetColorTexture(T.RGBA("line"))
		line:SetPoint("TOP")
		line:SetPoint("BOTTOM")
		line:SetWidth(T.size.stroke)
	end
	if thumb then
		HideArt(thumb)
		local texture = thumb:CreateTexture(nil, "OVERLAY")
		texture:SetPoint("TOP")
		texture:SetPoint("BOTTOM")
		texture:SetWidth(THUMB_WIDTH)
		thumb.fuiTexture = texture
		thumb:HookScript("OnEnter", function(self) self.fuiHover = true; PaintThumb(self) end)
		thumb:HookScript("OnLeave", function(self) self.fuiHover = false; PaintThumb(self) end)
		thumb:HookScript("OnMouseDown", function(self) self.fuiDragging = true; PaintThumb(self) end)
		thumb:HookScript("OnMouseUp", function(self) self.fuiDragging = false; PaintThumb(self) end)
		PaintThumb(thumb)
	end
	SkinStepper(bar.GetBackStepper and bar:GetBackStepper() or bar.Back, true)
	SkinStepper(bar.GetForwardStepper and bar:GetForwardStepper() or bar.Forward, false)
	return bar
end


--[[ List ]]--

function UI.ScrollBox(parent, emptyText)
	local box = CreateFrame("Frame", nil, parent, "WowScrollBoxList")
	local inset = T.space.xs
	box:SetPoint("TOPLEFT", inset, -inset)
	box:SetPoint("BOTTOMRIGHT", -(inset + T.size.scrollBar + BAR_GAP), inset)
	local bar = CreateFrame("EventFrame", nil, parent, "MinimalScrollBar")
	bar:SetPoint("TOPLEFT", box, "TOPRIGHT", BAR_GAP, -2)
	bar:SetPoint("BOTTOMLEFT", box, "BOTTOMRIGHT", BAR_GAP, 2)
	UI.SkinScrollBar(bar)
	local notice = UI.Label(parent, emptyText, "Small")
	notice:SetPoint("LEFT", box, T.space.sm, 0)
	notice:SetPoint("RIGHT", box, -T.space.sm, 0)
	notice:SetJustifyH("CENTER")
	notice:SetWordWrap(true)
	notice:Hide()
	return box, bar, notice
end

function UI.SetScrollView(box, bar, view)
	ScrollUtil.InitScrollBoxListWithScrollBar(box, bar, view)
	if ScrollUtil.AddManagedScrollBarVisibilityBehavior then
		ScrollUtil.AddManagedScrollBarVisibilityBehavior(box, bar)
	end
end

--[[ Section headers (UI.List's opts.headers) ]]--

-- One look for every header inside a list (Kit.ListHeader's, for the game's lists): the title in
-- gold, a muted count after it, a muted value at the right, a +/- when it folds, a soft gold
-- rule at its foot. Its pieces are made on a row the first time it shows a header.
local function HeaderParts(row)
	local head = row.fuiHead
	if head then return head end
	local space = T.space.sm
	head = {}
	head.glyph = Skin.Glyph(row, "minus", T.size.glyphTiny, "ARTWORK", nil, "title")
	head.glyph:SetPoint("LEFT", space, 0)
	head.right = UI.Label(row, nil, "Small")
	head.right:SetPoint("RIGHT", -space, 0)
	head.text = UI.Label(row, nil, "Body")
	head.text:SetTextColor(T.RGBA("title"))
	head.text:SetPoint("RIGHT", head.right, "LEFT", -space, 0)
	head.rule = Skin.Line(row, "rimSoft", false, "BORDER")
	head.rule:SetPoint("BOTTOMLEFT", T.space.xs, 2)
	head.rule:SetPoint("BOTTOMRIGHT", -T.space.xs, 2)
	row.fuiHead = head
	return head
end

local function SetHeaderShown(row, head, shown)
	head.shown = shown
	head.text:SetShown(shown)
	head.right:SetShown(shown)
	head.rule:SetShown(shown)
	if not shown then head.glyph:Hide() end
	row.fuiBody:SetShown(not shown)
end

-- The row as a header when item is one (true), else its own cells back (false).
local function ShowHeader(row, item)
	if item == nil or not item.header then
		local head = row.fuiHead
		if head and head.shown then
			SetHeaderShown(row, head, false)
			row:EnableMouse(true)
		end
		return false
	end
	local head = HeaderParts(row)
	SetHeaderShown(row, head, true)
	local folds = item.folded ~= nil
	head.glyph:SetShown(folds)
	if folds then
		head.glyph:SetTexture(T.Texture(item.folded and "plus" or "minus"))
		head.text:SetPoint("LEFT", head.glyph, "RIGHT", T.space.sm, 0)
	else
		head.text:SetPoint("LEFT", row, "LEFT", T.space.sm, 0)
	end
	local text = item.text or (type(item.header) == "string" and item.header) or ""
	if item.count ~= nil then text = text .. "  " .. T.Paint("textMuted", "(" .. tostring(item.count) .. ")") end
	head.text:SetText(text)
	head.right:SetText(item.right or "")
	-- (a header that does not fold takes no mouse: no hover, no click, no tooltip)
	row:EnableMouse(folds)
	if not folds then Skin.SetState(row, "normal") end
	return true
end


function UI.List(parent, opts)
	opts = opts or {}
	local list = CreateFrame("Frame", nil, parent)
	Skin.Box(list, "card")

	local box, bar, empty = UI.ScrollBox(list, opts.empty)
	list.ScrollBox, list.ScrollBar = box, bar
	list.fuiEmpty = empty -- (read by older code: list:SetEmptyText)

	-- a row shows its item: a header (opts.headers), or its cells (opts.update), selected or not
	local function Show(row, data)
		if opts.headers and ShowHeader(row, data) then
			if opts.selected then Skin.SetStyle(row, "row") end
			return
		end
		if opts.selected then Skin.SetStyle(row, opts.selected(data) and "selected" or "row") end
		if opts.update then opts.update(row, data) end
	end

	local view = CreateScrollBoxListLinearView(0, 0, 0, 0, opts.spacing or 2)
	view:SetElementExtent(opts.rowHeight or T.size.row)
	-- (one click handler for every row, set when the row is built: it reads the row's data)
	local onClick = opts.onClick and function(self, mouse) opts.onClick(self, self.fuiData, mouse) end
	view:SetElementInitializer("Button", function(row, data)
		if not row.fuiBuilt then
			row.fuiBuilt = true
			Skin.Box(row, "row")
			row:SetScript("OnEnter", function(self) Skin.SetState(self, "hover") end)
			row:SetScript("OnLeave", function(self) Skin.SetState(self, "normal") end)
			row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
			row:SetScript("OnClick", onClick)
			local body = row
			if opts.headers then
				body = CreateFrame("Frame", nil, row)
				body:SetAllPoints()
				row.fuiBody = body
			end
			if opts.build then opts.build(row, body) end
		end
		row.fuiData = data
		Show(row, data)
	end)
	UI.SetScrollView(box, bar, view)

	function list:SetData(items)
		self.fuiItems = items or {}
		box:SetDataProvider(CreateDataProvider(self.fuiItems), ScrollBoxConstants and ScrollBoxConstants.RetainScrollPosition)
		empty:SetShown(#self.fuiItems == 0)
	end

	function list:SetEmptyText(text)
		empty:SetText(text or "")
	end

	function list:Refresh()
		box:ForEachFrame(function(row) Show(row, row.fuiData) end)
	end

	-- (the rows: the box's width, UI.ScrollBox's 4 in on each side and the bar's room)
	function list:RowWidth(width)
		return (width or self:GetWidth() or 0) - 2 * T.space.xs - T.size.scrollBar - BAR_GAP
	end

	list:SetData({})
	return list
end


--[[ Columns ]]--

local MIN_FLEX = 96

function UI.Columns(columns)
	local cols = {shown = {}, width = -1, version = 0}
	-- the order they are kept in: keep, then left to right
	local byKeep = {}
	for i, col in ipairs(columns) do byKeep[i] = {col = col, rank = (col[3] or 99) * 100 + i} end
	table.sort(byKeep, function(a, b) return a.rank < b.rank end)

	function cols:Fit(width)
		width = math.floor(width or 0)
		if width == self.width then return false end
		self.width = width
		local shown, used = {}, T.space.sm
		for _, each in ipairs(byKeep) do
			local col = each.col
			local need = col[2] > 0 and col[2] or (col[4] or MIN_FLEX)
			if used + need > width and next(shown) then break end
			shown[col[1]] = true
			used = used + need
		end
		self.shown = shown
		self.version = self.version + 1
		return true
	end

	function cols:Shows(key)
		return self.shown[key] == true
	end

	function cols:Place(row)
		if row.fuiColumns == self.version then return end
		row.fuiColumns = self.version
		local fixed = 0
		for _, col in ipairs(columns) do
			if self.shown[col[1]] and col[2] > 0 then fixed = fixed + col[2] end
		end
		local x = T.space.sm
		for _, col in ipairs(columns) do
			local cell, on = row[col[1]], self.shown[col[1]] == true
			if cell then
				cell:SetShown(on)
				if on then
					local width = col[2] > 0 and col[2] or math.max(self.width - T.space.sm - fixed, col[4] or MIN_FLEX)
					cell:ClearAllPoints()
					cell:SetPoint("LEFT", row, "LEFT", x, 0)
					cell:SetWidth(width - T.space.sm)
					x = x + width
				end
			end
		end
	end

	-- fitted to list's rows now: the head and the rows laid out again when that changed
	function cols:Refit(list)
		if not self:Fit(list:RowWidth()) then return end
		local head = self.head
		if head then self:Place(head) end
		list:Refresh()
		if head then head:Paint() end
	end

	function cols:Follow(list)
		if self.followed == list then return end
		self.followed = list
		list:HookScript("OnSizeChanged", function() F.Call(cols.Refit, cols, list) end)
	end

	-- the columns' names over list: a strip of its parent, from the rows' left (UI.ScrollBox's
	-- inset) to the scroll bar's room, gap above the list
	function cols:Head(list, labels, opts)
		opts = opts or {}
		local height, gap, sort = opts.height or T.size.controlSmall, opts.gap or 0, opts.sort
		local head = CreateFrame("Frame", nil, list:GetParent())
		head:SetHeight(height)
		head:SetPoint("BOTTOMLEFT", list, "TOPLEFT", T.space.xs, gap)
		head:SetPoint("BOTTOMRIGHT", list, "TOPRIGHT", -(T.space.xs + T.size.scrollBar + BAR_GAP), gap)
		local names, arrow = {}, nil
		for key, text in pairs(labels) do
			if sort then
				local button = CreateFrame("Button", nil, head)
				button:SetHeight(height)
				local label = UI.Label(button, text, "Small")
				label:SetPoint("LEFT")
				button:SetScript("OnClick", function() sort.onClick(key) end)
				button:SetScript("OnEnter", function() label:SetTextColor(T.RGBA("text")) end)
				button:SetScript("OnLeave", function() head:Paint() end)
				names[key] = label
				head[key] = button
			else
				local label = UI.Label(head, text, "Small")
				label:SetJustifyH("LEFT")
				head[key] = label
			end
		end
		if sort then arrow = Skin.Glyph(head, "chevron", T.size.glyphTiny, "OVERLAY", nil, "title") end

		-- the sorted name in gold, the chevron after it (down: high first)
		function head:Paint()
			if not sort then return end
			local current, desc = sort.get()
			for key, label in pairs(names) do label:SetTextColor(T.RGBA(key == current and "title" or "textMuted")) end
			local button = head[current]
			arrow:ClearAllPoints()
			if names[current] and button:IsShown() then
				arrow:SetPoint("LEFT", names[current], "RIGHT", 2, 0)
				if desc then arrow:SetTexCoord(0, 1, 0, 1) else arrow:SetTexCoord(0, 1, 1, 0) end
				arrow:Show()
			else
				arrow:Hide()
			end
		end

		self.head = head
		self:Follow(list)
		return head
	end

	return cols
end


--[[ Free scrolling content ]]--

function UI.ScrollArea(parent)
	local area = CreateFrame("ScrollFrame", nil, parent)
	local content = CreateFrame("Frame", nil, area)
	content:SetSize(1, 1)
	area:SetScrollChild(content)
	area:SetScript("OnSizeChanged", function(self, width) content:SetWidth(width) end)

	local bar = CreateFrame("EventFrame", nil, parent, "MinimalScrollBar")
	bar:SetPoint("TOPLEFT", area, "TOPRIGHT", BAR_GAP, -2)
	bar:SetPoint("BOTTOMLEFT", area, "BOTTOMRIGHT", BAR_GAP, 2)
	UI.SkinScrollBar(bar)
	area.ScrollBar = bar
	if ScrollUtil and ScrollUtil.InitScrollFrameWithScrollBar then
		ScrollUtil.InitScrollFrameWithScrollBar(area, bar)
		-- the bar only while there is something to scroll
		bar:Hide()
		area:HookScript("OnScrollRangeChanged", function(_, _, yRange)
			if F.IsSecret(yRange) then return end -- (a secret value inside the content: left as is)
			bar:SetShown((yRange or 0) > 0.5)
		end)
		-- (the bar is the parent's child: hidden with the area, back with it when there is still something to scroll)
		area:HookScript("OnHide", function() bar:Hide() end)
		area:HookScript("OnShow", function(self)
			local range = self:GetVerticalScrollRange()
			if not F.IsSecret(range) then bar:SetShown((range or 0) > 0.5) end
		end)
	else
		-- (no helper on this client: the wheel scrolls, the bar stays hidden)
		bar:Hide()
		area:EnableMouseWheel(true)
		area:SetScript("OnMouseWheel", function(self, delta)
			local range = self:GetVerticalScrollRange()
			self:SetVerticalScroll(math.max(0, math.min(range, self:GetVerticalScroll() - delta * 40)))
		end)
	end
	return area, content
end
