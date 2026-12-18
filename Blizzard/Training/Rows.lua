--[[
	ForeverUI - Training rows: the one look of our spell lists (docs/revisao-2026-12-16 WINA-08)

	Two pages of ours list spells: "What to train" (Blizzard/Training/Tab.lua) and "All spells"
	(Blizzard/Training/All.lua). Each lives in two houses: over the game's spellbook pages (our
	tabs on the book, Tab.lua) and in our own spellbook window (Spellbook/). One code for the four:
	a page is made on any frame (Training.NewTrainingPage, Training.NewSpellsPage) and the house only
	places it. Both pages have this list:
	  * UI.List with its own section headers (gold title, muted count, the muted value at the right,
	    a +/- when it folds, a soft gold rule at its foot), its scroll bar and its centred notice
	    when nothing shows;
	  * one row: the spell's icon in our box (Skin.IconBox) and its name with the rank muted after
	    it, then columns that fit the list's width (UI.Columns: on the narrow book the least needed
	    go first) under a strip of their names (cols:Head).

	Training.NewList(parent, opts) -> list, cols, head
		opts.columns   {{key, width, keep, least}...} (UI.Columns): "name" is the spell (icon and
		               text, a frame), the others text cells (font opts.fonts[key], "SmallText" by
		               default)
		opts.labels    {key = text}: the names over the rows
		opts.empty, opts.update(row, item), opts.onClick(row, item, button), opts.selected(item)
		opts.onEnter(row, item), opts.onDrag(row, item): a row's tooltip and drag (also a header's
		               tooltip: onEnter is called for it too)
	Training.PaintName(row, icon, text, opts)   opts.dim (muted text, faded icon), opts.grey (a
		               desaturated icon), opts.indent (px: a flyout's spell under it)
	Training.SetCell(row, key, text, token, dim)
	Training.ROW, Training.ICON, Training.DIM

	Frames of ours only.
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local UI = F.UI
local Training = F.Training

local ipairs, pairs = ipairs, pairs

local GAP = T.space.sm
local ROW = 32 -- a row (and a header)
local ICON = T.size.control -- the spell's icon
local HEAD_H = T.size.controlSmall -- the strip of the columns' names
local DIM = 0.55

Training.ROW, Training.ICON, Training.DIM, Training.HEAD_H = ROW, ICON, DIM, HEAD_H

local function BuildRow(row, body, opts)
	local name = CreateFrame("Frame", nil, body)
	name:SetHeight(ROW)
	name.box = CreateFrame("Frame", nil, name)
	name.box:SetSize(ICON, ICON)
	name.box:SetPoint("LEFT")
	name.icon = name.box:CreateTexture(nil, "ARTWORK")
	name.icon:SetAllPoints()
	name.icon:SetTexCoord(Skin.CROP, 1 - Skin.CROP, Skin.CROP, 1 - Skin.CROP)
	Skin.IconBox(name.box, name.icon, 1)
	name.text = UI.Label(name, nil, "Body")
	name.text:SetPoint("LEFT", name.box, "RIGHT", GAP, 0)
	name.text:SetPoint("RIGHT")
	name.text:SetJustifyH("LEFT")
	name.text:SetWordWrap(false)
	row.name = name
	for _, col in ipairs(opts.columns) do
		local key = col[1]
		if key ~= "name" then
			local label = UI.Label(body, nil, opts.fonts and opts.fonts[key] or "SmallText")
			label:SetJustifyH("LEFT")
			label:SetWordWrap(false)
			row[key] = label
		end
	end
	row:RegisterForDrag("LeftButton")
	row:SetScript("OnDragStart", function(self)
		if opts.onDrag and self.fuiData and not self.fuiData.header then F.Call(opts.onDrag, self, self.fuiData) end
	end)
	row:HookScript("OnEnter", function(self)
		if opts.onEnter and self.fuiData then F.Call(opts.onEnter, self, self.fuiData) end
	end)
	row:HookScript("OnLeave", UI.HideTooltip)
end

-- The list of a page, its columns and the strip of their names over it (the list placed by the
-- caller, HEAD_H + 2 below what is above it: the strip goes in that room).
function Training.NewList(parent, opts)
	local cols = UI.Columns(opts.columns)
	local list
	list = UI.List(parent, {rowHeight = ROW, spacing = 0, headers = true, empty = opts.empty,
		build = function(row, body) BuildRow(row, body, opts) end,
		update = function(row, item)
			cols:Place(row)
			if opts.update then opts.update(row, item) end
		end,
		onClick = opts.onClick, selected = opts.selected})
	local head = cols:Head(list, opts.labels or {}, {height = HEAD_H, gap = 2})
	parent:HookScript("OnShow", function() F.Call(cols.Refit, cols, list) end)
	return list, cols, head
end

-- the spell's cell: its icon (opts.grey desaturated, opts.dim faded) and text (muted when dim)
function Training.PaintName(row, icon, text, opts)
	opts = opts or {}
	local name = row.name
	name.box:ClearAllPoints()
	name.box:SetPoint("LEFT", opts.indent or 0, 0)
	name.icon:SetTexture(icon or 134400)
	name.icon:SetDesaturated(opts.grey and true or false)
	name.icon:SetAlpha(opts.dim and DIM or 1)
	name.text:SetText(text or "")
	name.text:SetTextColor(T.RGBA(opts.dim and "textMuted" or "text"))
end

-- a text cell (a column that does not show keeps its text: cols:Place hides it)
function Training.SetCell(row, key, text, token, dim)
	local cell = row[key]
	if not cell then return end
	cell:SetText(text or "")
	local r, g, b = T.RGBA(token or "text")
	cell:SetTextColor(r, g, b, dim and DIM or 1)
end

-- the game's own suggestions in the book's search box: no name to look for in a list
local SUGGESTIONS = {"SPELLBOOK_SEARCH_NOT_ON_ACTIONBAR", "SPELLBOOK_SEARCH_ASSISTED_COMBAT"}

-- A search's text folded (F.Fold: no accents, any case), nil for none (empty, or one of the
-- book's suggestions).
function Training.Query(text)
	text = F.ReadableText(text) or ""
	for _, key in ipairs(SUGGESTIONS) do
		if text == _G[key] then text = "" end
	end
	local query = F.Fold(text)
	return query ~= "" and query or nil
end

-- a folded group of a page (the key in the page's own table; a search shows every group open)
function Training.Header(text, count, right, folded, extra)
	local item = {header = true, text = text, count = count, right = right, folded = folded}
	if extra then
		for key, value in pairs(extra) do item[key] = value end
	end
	return item
end
