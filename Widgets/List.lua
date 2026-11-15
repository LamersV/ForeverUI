--[[
	ForeverUI - scrolling

	UI.List(parent, opts)          a long list drawn with recycled rows (the game's ScrollBox)
		opts.rowHeight (26), opts.spacing (2)
		opts.build(row)            once per row frame: create its textures and texts
		opts.update(row, data)     every time a row shows an item
		opts.onClick(row, data, mouseButton)
		opts.empty                 text shown while the list is empty
		list:SetData(items)        an array; list:Refresh() redraws the shown rows

	UI.ScrollArea(parent)          free content that scrolls: returns the area and its
	                               content frame (set the content's height to what it holds)

	Rows light up gold under the mouse, as every clickable row of the interface does.
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local UI = F.UI

local BAR_GAP = 6


--[[ List ]]--

function UI.List(parent, opts)
	opts = opts or {}
	local list = CreateFrame("Frame", nil, parent)
	Skin.Box(list, "card")

	local box = CreateFrame("Frame", nil, list, "WowScrollBoxList")
	box:SetPoint("TOPLEFT", 4, -4)
	box:SetPoint("BOTTOMRIGHT", -(4 + T.size.scrollBar + BAR_GAP), 4)
	local bar = CreateFrame("EventFrame", nil, list, "MinimalScrollBar")
	bar:SetPoint("TOPLEFT", box, "TOPRIGHT", BAR_GAP, -2)
	bar:SetPoint("BOTTOMLEFT", box, "BOTTOMRIGHT", BAR_GAP, 2)
	list.ScrollBox, list.ScrollBar = box, bar

	local empty = UI.Label(list, opts.empty, "Small")
	empty:SetPoint("CENTER", box)
	empty:Hide()
	list.fuiEmpty = empty

	local view = CreateScrollBoxListLinearView(0, 0, 0, 0, opts.spacing or 2)
	view:SetElementExtent(opts.rowHeight or T.size.row)
	view:SetElementInitializer("Button", function(row, data)
		if not row.fuiBuilt then
			row.fuiBuilt = true
			Skin.Box(row, "row")
			row:SetScript("OnEnter", function(self) Skin.SetState(self, "hover") end)
			row:SetScript("OnLeave", function(self) Skin.SetState(self, "normal") end)
			row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
			if opts.build then opts.build(row) end
		end
		row.fuiData = data
		row:SetScript("OnClick", opts.onClick and function(self, mouse) opts.onClick(self, self.fuiData, mouse) end or nil)
		if opts.update then opts.update(row, data) end
	end)
	ScrollUtil.InitScrollBoxListWithScrollBar(box, bar, view)

	function list:SetData(items)
		self.fuiItems = items or {}
		box:SetDataProvider(CreateDataProvider(self.fuiItems), ScrollBoxConstants and ScrollBoxConstants.RetainScrollPosition)
		empty:SetShown(#self.fuiItems == 0)
	end

	function list:Refresh()
		box:ForEachFrame(function(row)
			if opts.update then opts.update(row, row.fuiData) end
		end)
	end

	list:SetData({})
	return list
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
	area.ScrollBar = bar
	if ScrollUtil and ScrollUtil.InitScrollFrameWithScrollBar then
		ScrollUtil.InitScrollFrameWithScrollBar(area, bar)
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
