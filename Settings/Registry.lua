--[[
	ForeverUI - options registry

	Every option of the addon is declared here as data, page by page; the options window
	(Settings/Panel.lua) draws them, the search finds them, reset and profiles read and write
	them. A part declares its pages in its own file:

		S:AddPage({key = "bags", title = L.PAGE_BAGS, icon = "...", group = "interface",
			order = 10, domain = "hub", db = function() return ns.db end, defaults = ns.defaults},
			function(P)
				local module = P:Check{"modules.bags", L.ENABLE_BAGS, tip = ..., reload = true}
				P:Section(L.SEC_LOOK)
				P:Slider{"bags.columns", L.OPT_BAG_COLUMNS, 6, 24, 1, half = true, parent = module, apply = Apply}
			end)

	The function runs once, at login (it only makes tables: no frames). Each P:Kind{...}
	returns the row, so a later row can name it as its parent.

	Row fields (all optional but the kind):
		[1] path       "bags.columns": the key in the page's saved table (dots go deeper)
		[2] label
		get, set       functions instead of a path (values that live elsewhere: console
		               variables, messages per language...)
		invert         the saved value is the opposite (a "hide" key shown as "Show ...")
		tip            tooltip text; reload = true adds "takes effect after reloading"
		parent         the row this one depends on: greyed out while that one is off
		apply(value)   runs after every change (the part redraws what it shows)
		live           sliders: apply while dragging (default: when let go)
		half           two per line
		hidden()       true: not drawn and not searchable
		panel()        false: not drawn on the options page nor searchable, but still a row
		               everywhere else (profiles, S:BuildRows): a page that shows one of several
		               alike groups at a time (the unit frames' frame picker)
		disabled()     true: greyed out (besides the parent rule)
		keywords       extra words for the search
		default        when the page's defaults table does not have it
		db, defaults, domain   a row that belongs to another part than its page's
	Kinds: Check, Slider{path, label, min, max, step}, Choice{path, label, options}, Input,
	Button{label, onClick}, Note{text}, Section(title, opts), Custom{build = function(parent,
	width, row) -> frame}.

	S:Get(row), S:Set(row, value), S:Default(row), S:Reset(rows)
	S:Search(text) -> results; S:Collect() / S:ApplyValues(values) for profiles
	S:On(event, func): "Changed" (row, value), "ReloadChanged" (pending), "Reset"
	S:WindowOptions(P, opts): an own window's rows ("Our window", its size, reset its place)
--]]

local _, F = ...

local S = {pages = {}, groups = {}, listeners = {}}
F.Settings = S

-- Groups of the navigation, in order (titles filled by Settings/Panel.lua from F.L)
S.groupOrder = {"general", "interface", "game", "map", "social", "system"}

local VALUE_KINDS = {check = true, slider = true, choice = true, input = true}


--[[ Events ]]--

function S:On(event, func)
	self.listeners[event] = self.listeners[event] or {}
	table.insert(self.listeners[event], func)
end

function S:Fire(event, ...)
	for _, func in ipairs(self.listeners[event] or {}) do
		F.Call(func, ...)
	end
end


--[[ Declaring ]]--

local Declare = {}
Declare.__index = Declare

local function Add(self, kind, row)
	row = row or {}
	row.kind = kind
	row.page = self.page
	row.section = self.section
	if row[1] ~= nil and row.path == nil and kind ~= "button" and kind ~= "note" then row.path = row[1] end
	if kind == "button" or kind == "note" then
		row.label = row.label or row[1]
	else
		row.label = row.label or row[2]
	end
	table.insert(self.page.rows, row)
	if self.section then table.insert(self.section.rows, row) end
	return row
end

function Declare:Section(title, opts)
	local row = opts or {}
	row.kind = "section"
	row.label = title
	row.page = self.page
	row.rows = {}
	table.insert(self.page.rows, row)
	self.section = row
	return row
end

function Declare:Check(row) return Add(self, "check", row) end
function Declare:Input(row) return Add(self, "input", row) end
function Declare:Button(row) return Add(self, "button", row) end
function Declare:Custom(row) return Add(self, "custom", row) end

function Declare:Note(row)
	if type(row) == "string" then row = {row} end
	row.text = row.text or row[1]
	return Add(self, "note", row)
end

function Declare:Slider(row)
	row.min, row.max, row.step = row.min or row[3], row.max or row[4], row.step or row[5]
	if type(row.format) == "string" then
		local pattern = row.format
		row.format = function(value) return pattern:format(value) end
	end
	-- percent = true: a 0..1 value shown and typed as 0..100%
	if row.percent then
		row.format = row.format or function(value) return ("%d%%"):format(value * 100 + 0.5) end
		row.parse = row.parse or function(text)
			local number = tonumber(((text or ""):gsub("%%", ""):gsub(",", ".")))
			return number and number / 100
		end
	end
	return Add(self, "slider", row)
end

-- options: {{value, text}, ...} or a function returning that list
function Declare:Choice(row)
	row.options = row.options or row[3]
	return Add(self, "choice", row)
end

--[[
	page: key, title, icon, group (S.groupOrder), order (within the group), domain ("hub",
	"map", "groups": profiles and the export use it), db = function() -> the saved table the
	paths start from, defaults (the same shape), desc (a line under the title)
--]]
function S:AddPage(page, declare)
	page.rows = {}
	page.declare = declare
	page.order = page.order or 100
	page.group = page.group or "interface"
	self.pages[page.key] = page
	table.insert(self.groups, page)
	return page
end

F.AddStrings({
	WIN_SET_SCALE = "Window size",
	WIN_SET_SCALE_TIP = "The whole window, texts and rows included, larger or smaller.",
	WIN_SET_RESET = "Reset the window's place and size",
}, {
	WIN_SET_SCALE = "Tamanho da janela",
	WIN_SET_SCALE_TIP = "A janela inteira, com textos e linhas, maior ou menor.",
	WIN_SET_RESET = "Voltar a janela ao lugar e tamanho iniciais",
})

-- The rows every page of an own window has (Guild, Friends, Mailbox...), in a page's declare(P):
--	opts.enabled = {text, tip, apply(value)}: "Our window", path "enabled" (first)
--	opts.rows(P): the page's own rows after it
--	opts.apply(): the "Window size" slider (path "scale", 80 to 140%, live) applies it
--	opts.reset(): "Reset the window's place and size"
function S:WindowOptions(P, opts)
	local enabled = opts.enabled
	if enabled then
		P:Check{"enabled", enabled.text or enabled[1], tip = enabled.tip or enabled[2], apply = enabled.apply or enabled[3]}
	end
	if opts.rows then opts.rows(P) end
	P:Slider{"scale", F.L.WIN_SET_SCALE, 0.8, 1.4, 0.05, percent = true, live = true, tip = F.L.WIN_SET_SCALE_TIP,
		apply = opts.apply}
	P:Button{F.L.WIN_SET_RESET, onClick = opts.reset}
end

-- Runs every page's declaration once (at login: the parts' saved data is ready).
function S:Declare()
	if self.declared then return end
	self.declared = true
	for _, page in pairs(self.pages) do
		if page.declare then
			local declare = setmetatable({page = page}, Declare)
			F.Call(page.declare, declare)
		end
	end
end

-- Pages in the order of the navigation: {group, pages = {...}} for each group with pages.
function S:Ordered()
	local byGroup = {}
	for _, page in pairs(self.pages) do
		if not (page.hidden and page.hidden()) then
			byGroup[page.group] = byGroup[page.group] or {}
			table.insert(byGroup[page.group], page)
		end
	end
	local ordered = {}
	for _, group in ipairs(self.groupOrder) do
		local pages = byGroup[group]
		if pages then
			table.sort(pages, function(a, b)
				if a.order ~= b.order then return a.order < b.order end
				return (a.title or a.key) < (b.title or b.key)
			end)
			table.insert(ordered, {group = group, pages = pages})
		end
	end
	return ordered
end


--[[ Values ]]--

local function Path(root, path)
	if type(root) ~= "table" or type(path) ~= "string" then return end
	local table_, key = root, nil
	for part in path:gmatch("[^%.]+") do
		if key ~= nil then
			table_ = table_[key]
			if type(table_) ~= "table" then return end
		end
		key = part
	end
	return table_, key
end

local function RowDB(row)
	local source = row.db or row.page.db
	return type(source) == "function" and source() or source
end

local function RowDefaults(row)
	local source = row.defaults or row.page.defaults
	return type(source) == "function" and source() or source
end

function S:Domain(row)
	return row.domain or row.page.domain or "core"
end

function S:Get(row)
	if row.get then return row.get(row) end
	local table_, key = Path(RowDB(row), row.path)
	if not table_ then return end
	local value = table_[key]
	if row.invert then value = not value end
	return value
end

-- Writes without telling anyone (Set, Reset and the profiles tell once at the end).
local function Write(row, value)
	if row.set then
		row.set(value, row)
		return
	end
	local table_, key = Path(RowDB(row), row.path)
	if not table_ then return end
	if row.invert then value = not value end
	table_[key] = value
end

local function Apply(row, value)
	if row.apply then F.Call(row.apply, value, row) end
end

function S:Set(row, value)
	Write(row, value)
	Apply(row, value)
	self:CheckReload()
	self:Fire("Changed", row, value)
end

function S:Default(row)
	if row.default ~= nil then return row.default end
	if not row.path then return end
	local table_, key = Path(RowDefaults(row), row.path)
	if not table_ then return end
	local value = table_[key]
	if row.invert and value ~= nil then value = not value end
	return value
end

-- A row that holds a value with a known default (reset and profiles handle it).
function S:IsValue(row)
	return VALUE_KINDS[row.kind] and (row.path ~= nil or row.set ~= nil) and self:Default(row) ~= nil
end

function S:IsDefault(row)
	return self:Get(row) == self:Default(row)
end

-- Back to the default every value row given; reports how many changed.
function S:Reset(rows)
	if InCombatLockdown() then
		F:Print(F.L.COMBAT_LOCK)
		return 0
	end
	local changed = 0
	for _, row in ipairs(rows) do
		if self:IsValue(row) and not self:IsDefault(row) and not (row.hidden and row.hidden()) then
			local value = self:Default(row)
			Write(row, value)
			Apply(row, value)
			changed = changed + 1
		end
	end
	self:CheckReload()
	self:Fire("Reset")
	return changed
end

local warned = {} -- option ids already reported as declared twice

-- The value row saving domain:path (as profiles name it), or nil.
function S:FindRow(domain, path)
	local _, known = self:AllValueRows()
	return known[domain .. ":" .. path]
end

-- Every value row of every page, each saved value once (a row may show on two pages).
-- (the second return is a set: id -> the row, truthy)
function S:AllValueRows()
	self:Declare()
	local rows, seen = {}, {}
	for _, page in pairs(self.pages) do
		for _, row in ipairs(page.rows) do
			if self:IsValue(row) and row.path then
				local id = self:Domain(row) .. ":" .. row.path
				local first = seen[id]
				if not first then
					seen[id] = row
					rows[#rows + 1] = row
				elseif RowDB(first) ~= RowDB(row) and not warned[id] then
					-- two settings under one id: profiles would keep only one of them
					warned[id] = true
					geterrorhandler()("ForeverUI: the option id " .. id .. " is declared for two settings")
				end
			end
		end
	end
	return rows, seen
end


--[[ Reload: compared with the values of the session's start ]]--

local initial = {} -- row -> value at login
local reloadPending = false

function S:SnapshotReload()
	for _, page in pairs(self.pages) do
		for _, row in ipairs(page.rows) do
			if row.reload and VALUE_KINDS[row.kind] then initial[row] = self:Get(row) end
		end
	end
end

function S:CheckReload()
	local pending = false
	for row, value in pairs(initial) do
		if self:Get(row) ~= value then
			pending = true
			break
		end
	end
	if pending ~= reloadPending then
		reloadPending = pending
		self:Fire("ReloadChanged", pending)
	end
	return pending
end

function S:ReloadPending()
	return reloadPending
end


--[[ Search: no accents, no case, every word must match ]]--

-- Plain text for matching: colour codes and textures out, then F.Fold (accents out, lower case).
function S.Fold(text)
	text = tostring(text or "")
	text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|A.-|a", "")
	return F.Fold(text)
end

local function Searchable(row)
	if row.hidden and row.hidden() then return false end
	if row.panel and not row.panel() then return false end
	return row.kind ~= "note" and row.label ~= nil
end

-- Results, best first: {row = row, page = page, section = section row or nil}
function S:Search(text)
	self:Declare()
	local words = {}
	for word in S.Fold(text):gmatch("%S+") do words[#words + 1] = word end
	if #words == 0 then return {} end

	local results = {}
	for _, page in pairs(self.pages) do
		if not (page.hidden and page.hidden()) then
			for index, row in ipairs(page.rows) do
				if Searchable(row) then
					-- (folded once per row, not at every key: the label, and the rest it is found by)
					row.fuiFolded = row.fuiFolded or S.Fold(row.label)
					row.fuiExtra = row.fuiExtra or S.Fold((row.tip or "") .. " " .. (row.keywords or "") .. " "
						.. (row.section and row.section.label or "") .. " " .. (page.title or ""))
					local label, extra = row.fuiFolded, row.fuiExtra
					local score, all = 0, true
					for _, word in ipairs(words) do
						local at = label:find(word, 1, true)
						if at == 1 then
							score = score + 30
						elseif at and label:sub(at - 1, at - 1):match("[%s%p]") then
							score = score + 20 -- the start of a word of the label
						elseif at then
							score = score + 10
						elseif extra:find(word, 1, true) then
							score = score + 3
						else
							all = false
							break
						end
					end
					if all then
						if row.kind == "section" then score = score + 5 end
						results[#results + 1] = {row = row, page = page, section = row.section, score = score, index = index}
					end
				end
			end
		end
	end
	table.sort(results, function(a, b)
		if a.score ~= b.score then return a.score > b.score end
		if a.page ~= b.page then return (a.page.title or "") < (b.page.title or "") end
		return a.index < b.index
	end)
	return results
end


--[[ Profiles: the values that differ from the defaults ]]--

-- {[domain] = {[path] = value}}: what a profile or an export holds.
function S:Collect()
	local values = {}
	for _, row in ipairs((self:AllValueRows())) do
		if not self:IsDefault(row) then
			local domain = self:Domain(row)
			values[domain] = values[domain] or {}
			values[domain][row.path] = self:Get(row)
		end
	end
	return values
end

-- The value a row accepts, from one read in a profile (nil: not acceptable).
local function Valid(row, value)
	if row.kind == "check" then
		if type(value) == "boolean" then return value end
	elseif row.kind == "slider" then
		value = tonumber(value)
		if not value or value ~= value then return end -- (NaN)
		value = math.max(row.min, math.min(row.max, value))
		if row.step and row.step > 0 then
			value = row.min + math.floor((value - row.min) / row.step + 0.5) * row.step
		end
		return tonumber(("%.4f"):format(value))
	elseif row.kind == "choice" then
		local options = type(row.options) == "function" and row.options() or row.options or {}
		for _, option in ipairs(options) do
			if option[1] == value then return value end
		end
	elseif row.kind == "input" then
		if type(value) == "string" and #value <= (row.maxLetters or 255) then return value end
	end
end

-- Pages that saved under "core" in profiles made before 2026-11-15 (both had an "auras"
-- option, which then shared one id: such a value goes to both).
local OLD_CORE = {"skins", "unitframes"}

-- The option ids a profile's domain:path stands for (nil: none of this version).
local function IdsFor(known, domain, path)
	local id = domain .. ":" .. path
	if known[id] then return {id} end
	if domain ~= "core" then return end
	local ids
	for _, moved in ipairs(OLD_CORE) do
		local movedID = moved .. ":" .. path
		if known[movedID] then
			ids = ids or {}
			ids[#ids + 1] = movedID
		end
	end
	return ids
end

-- Only what this version can apply of a profile's values (an imported code is saved this way):
-- known options, each value checked against its kind and range, under its own domain. Returns
-- the clean values, how many were kept and how many dropped.
function S:CleanValues(values)
	local _, known = self:AllValueRows()
	local clean, kept, dropped = {}, 0, 0
	for domain, list in pairs(type(values) == "table" and values or {}) do
		if type(list) == "table" then
			for path, value in pairs(list) do
				local ids = type(domain) == "string" and type(path) == "string" and IdsFor(known, domain, path)
				local valid = ids and Valid(known[ids[1]], value)
				if valid ~= nil then
					for _, id in ipairs(ids) do
						local row = known[id]
						local rowDomain = self:Domain(row)
						clean[rowDomain] = clean[rowDomain] or {}
						clean[rowDomain][row.path] = valid
					end
					kept = kept + 1
				else
					dropped = dropped + 1
				end
			end
		else
			dropped = dropped + 1
		end
	end
	return clean, kept, dropped
end

--[[
	Makes the options exactly what values say: every value row goes back to its default
	unless values has it. Only rows of this version are written, each checked against its
	kind and range: anything else is skipped and counted.
	Returns applied, skipped.
--]]
function S:ApplyValues(values)
	if InCombatLockdown() then
		F:Print(F.L.COMBAT_LOCK)
		return 0, 0
	end
	local rows, known = self:AllValueRows()
	local wanted, applied, skipped = {}, 0, 0
	for domain, list in pairs(type(values) == "table" and values or {}) do
		if type(list) == "table" then
			for path, value in pairs(list) do
				local ids = type(domain) == "string" and type(path) == "string" and IdsFor(known, domain, path)
				if ids then
					for _, id in ipairs(ids) do wanted[id] = value end
				else
					skipped = skipped + 1
				end
			end
		end
	end
	for _, row in ipairs(rows) do
		local id = self:Domain(row) .. ":" .. row.path
		local value = self:Default(row)
		if wanted[id] ~= nil then
			local valid = Valid(row, wanted[id])
			if valid == nil then
				skipped = skipped + 1
			else
				value = valid
				applied = applied + 1
			end
		end
		if self:Get(row) ~= value then
			Write(row, value)
			Apply(row, value)
		end
	end
	self:CheckReload()
	self:Fire("Reset")
	return applied, skipped
end


--[[ Login: every part declared its pages by now ]]--

F:RegisterEventOnce("PLAYER_LOGIN", function()
	S:Declare()
	S:SnapshotReload()
end)
