--[[
	ForeverUI - tabs and side navigation

	UI.Tabs(parent, opts)      a row of tabs over a thin line; the chosen one is underlined
		opts.tabs = {{key, text}, ...}, opts.selected, opts.onSelect(key)

	UI.SideNav(parent, opts)   a column of rows (a window's sections); the chosen one is lit
		opts.items = {{key, text, icon}, ...} (icon: a file or an atlas name, optional);
		             {heading = text} is a small grey title over the items that follow
		opts.width (180), opts.selected, opts.onSelect(key)

	Both: widget:Select(key, silent), widget:GetSelected(); as every widget also
	widget:SetValue(key, silent) / widget:GetValue() (the same), and opts.onChange(key, widget)
	in place of opts.onSelect.
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local UI = F.UI


--[[ Tabs ]]--

local function PaintTab(tab)
	local selected = tab.fuiSelected
	local token = selected and "text" or (tab.fuiHover and "text" or "textMuted")
	tab.fuiLabel:SetTextColor(T.RGBA(token))
	tab.fuiBar:SetShown(selected)
end

local function TabsSelect(self, key, silent)
	self.fuiSelected = key
	for _, tab in ipairs(self.fuiTabs) do
		tab.fuiSelected = tab.fuiKey == key
		PaintTab(tab)
	end
	if not silent and self.fuiOnSelect then F.Call(self.fuiOnSelect, key, self) end
end

function UI.Tabs(parent, opts)
	opts = opts or {}
	local row = CreateFrame("Frame", nil, parent)
	row:SetHeight(T.size.tab)
	row.fuiTabs, row.fuiOnSelect = {}, opts.onSelect or opts.onChange
	local line = Skin.Line(row, "line")
	line:SetPoint("BOTTOMLEFT")
	line:SetPoint("BOTTOMRIGHT")

	local x = 0
	for _, info in ipairs(opts.tabs or {}) do
		local tab = CreateFrame("Button", nil, row)
		tab.fuiKey = info[1]
		local label = UI.Label(tab, info[2], "Body")
		label:SetPoint("CENTER", 0, 1)
		tab.fuiLabel = label
		tab:SetSize(math.ceil(label:GetUnboundedStringWidth()) + T.space.lg * 2, T.size.tab)
		tab:SetPoint("BOTTOMLEFT", x, 0)
		x = x + tab:GetWidth()
		local bar = tab:CreateTexture(nil, "OVERLAY")
		bar:SetColorTexture(T.RGBA("accent"))
		bar:SetPoint("BOTTOMLEFT", T.space.sm, 0)
		bar:SetPoint("BOTTOMRIGHT", -T.space.sm, 0)
		bar:SetHeight(T.size.stroke)
		tab.fuiBar = bar
		tab:SetScript("OnEnter", function(self) self.fuiHover = true; PaintTab(self) end)
		tab:SetScript("OnLeave", function(self) self.fuiHover = false; PaintTab(self) end)
		tab:SetScript("OnClick", function(self)
			if row.fuiSelected == self.fuiKey then return end
			T.Play("tab")
			row:Select(self.fuiKey)
		end)
		row.fuiTabs[#row.fuiTabs + 1] = tab
	end
	row:SetWidth(math.max(x, 1))

	row.Select, row.GetSelected = TabsSelect, function(self) return self.fuiSelected end
	row.SetValue, row.GetValue = row.Select, row.GetSelected
	row:Select(opts.selected or (opts.tabs and opts.tabs[1] and opts.tabs[1][1]), true)
	return row
end


--[[ Side navigation ]]--

local function PaintItem(item)
	local selected = item.fuiSelected
	Skin.SetStyle(item, selected and "selected" or "row")
	Skin.SetState(item, item.fuiHover and "hover" or "normal")
	item.fuiLabel:SetTextColor(T.RGBA((selected or item.fuiHover) and "text" or "textMuted"))
	item.fuiBar:SetShown(selected)
	if item.fuiIcon then item.fuiIcon:SetDesaturated(not selected and not item.fuiHover) end
end

local function NavSelect(self, key, silent)
	self.fuiSelected = key
	for _, item in ipairs(self.fuiItems) do
		item.fuiSelected = item.fuiKey == key
		PaintItem(item)
	end
	if not silent and self.fuiOnSelect then F.Call(self.fuiOnSelect, key, self) end
end

function UI.SideNav(parent, opts)
	opts = opts or {}
	local nav = CreateFrame("Frame", nil, parent)
	local width = opts.width or T.size.nav
	nav.fuiItems, nav.fuiOnSelect = {}, opts.onSelect or opts.onChange
	local height = T.size.row + 2
	local y = 0

	for _, info in ipairs(opts.items or {}) do
		if info.heading then
			if y > 0 then y = y + T.space.sm end
			local heading = UI.Label(nav, info.heading, "Small")
			heading:SetPoint("TOPLEFT", T.space.md, -(y + 6))
			heading:SetPoint("RIGHT", -T.space.sm, 0)
			heading:SetJustifyH("LEFT")
			y = y + 22
		else
			local item = CreateFrame("Button", nil, nav)
			item.fuiKey = info[1]
			item:SetSize(width, height)
			item:SetPoint("TOPLEFT", 0, -y)
			y = y + height + 2
			Skin.Box(item, "row")
			local bar = item:CreateTexture(nil, "OVERLAY")
			bar:SetColorTexture(T.RGBA("accent"))
			bar:SetPoint("TOPLEFT", 0, -5)
			bar:SetPoint("BOTTOMLEFT", 0, 5)
			bar:SetWidth(T.size.stroke)
			item.fuiBar = bar
			local x = T.space.md
			if info[3] then
				local icon = item:CreateTexture(nil, "ARTWORK")
				icon:SetSize(T.size.icon, T.size.icon)
				icon:SetPoint("LEFT", x, 0)
				if C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(info[3]) then
					icon:SetAtlas(info[3])
				else
					icon:SetTexture(info[3])
				end
				item.fuiIcon = icon
				x = x + T.size.icon + T.space.sm
			end
			local label = UI.Label(item, info[2], "Body")
			label:SetPoint("LEFT", x, 0)
			label:SetPoint("RIGHT", -T.space.sm, 0)
			item.fuiLabel = label
			item:SetScript("OnEnter", function(self) self.fuiHover = true; PaintItem(self) end)
			item:SetScript("OnLeave", function(self) self.fuiHover = false; PaintItem(self) end)
			item:SetScript("OnClick", function(self)
				if nav.fuiSelected == self.fuiKey then return end
				T.Play("tab")
				nav:Select(self.fuiKey)
			end)
			nav.fuiItems[#nav.fuiItems + 1] = item
		end
	end
	nav:SetSize(width, math.max(1, y - 2))

	nav.Select, nav.GetSelected = NavSelect, function(self) return self.fuiSelected end
	nav.SetValue, nav.GetValue = nav.Select, nav.GetSelected
	nav:Select(opts.selected or (opts.items and opts.items[1] and opts.items[1][1]), true)
	return nav
end
