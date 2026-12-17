--[[
	ForeverUI - Trainer: the window (docs/interfaces/treinador.html)

	560 x 600, resizable (UI.Window with our medallion). The title bar: the trainer's name and how
	many skills it can teach now, "Game window" at its right.
	  * the bar: search (skill or rank; no accents, any case), the totals at the right (now, and in
	    the next levels)
	  * a profession trainer's skill as our bar (Bars.RoundFill), under the bar
	  * the list in groups (Core.lua: available, missing, next, future, quest, known), each a header
	    (+/-, its count, its total price) that closes; each skill a row: its icon in our box, the
	    name and rank, the level in its difficulty colour and what it still needs (red), the price
	    on the right (red beyond the money; "Quest" for one a quest teaches). A known skill is
	    dimmed. A click selects it (cyan), Shift-click links a class spell What's Training knows.
	    The tooltip is the game's (GameTooltip:SetTrainerService)
	  * the foot: the player's money, Train all (the total of what can be learned now, as the
	    skin's button) and Learn (the selected skill; a new profession asks first)

	Built the first time it opens. While it is open (and only then) it listens to the trainer's
	events; nothing here writes on a game frame.
--]]

local _, F = ...
local ns = F.Trainer
local L = ns.L
local T = F.Theme
local Skin = T.Skin
local Bars = T.Bars
local UI = F.UI
local Book = ns.Book

local ipairs = ipairs
local max, min = math.max, math.min
local sort, wipe, concat = table.sort, wipe, table.concat

local NAME = "ForeverUITrainerFrame"
local WIDTH, HEIGHT, MIN_W, MIN_H = 560, 600, 460, 440
local PAD, GAP = T.space.md, T.space.sm
local ROW = 38 -- a skill's row (and a group's header)
local ICON = 28
local SEARCH_W = 200
local BAR_H = 16
local DIM = 0.55 -- a known skill

-- the groups whose price counts in their header (and in red beyond the money)
local PRICED = {available = true, missing = true, next = true, future = true}

local frame
local R = {view = {}, headers = {}}


--[[ Small pieces ]]--

local function LevelText(level)
	if not level or level <= 1 then return "" end
	local text = L.TRN_LEVEL:format(level)
	local color = GetQuestDifficultyColor and GetQuestDifficultyColor(level)
	if color then return ("|cff%02x%02x%02x%s|r"):format(color.r * 255, color.g * 255, color.b * 255, text) end
	return text
end

local function PriceText(item)
	if item.quest then return T.Paint("gold", L.TRN_QUEST) end
	if item.group == "known" or (item.cost or 0) <= 0 then return "" end
	local coins = ns.Coins(item.cost)
	if item.cost > ns.Money() then return T.Paint("danger", coins) end
	return coins
end

local function Selected()
	if not R.sel then return nil end
	for _, entry in ipairs(Book.list) do
		if entry.key == R.sel then return entry end
	end
end


--[[ The list ]]--

local function Match(entry, query)
	return not query or query == "" or ns.SearchText(entry):find(query, 1, true) ~= nil
end

local function ByLevel(a, b)
	local la, lb = a.level or 0, b.level or 0
	if la ~= lb then return la < lb end
	return (a.index or a.id or 0) < (b.index or b.id or 0)
end

local Fill

-- the totals at the right of the bar: now, and in the next levels
local function Summary(groups)
	local now, soon = 0, 0
	for _, entry in ipairs(groups.available) do now = now + entry.cost end
	for _, entry in ipairs(groups.next) do soon = soon + entry.cost end
	local parts = {}
	if now > 0 then parts[#parts + 1] = L.TRN_NOW:format(ns.Coins(now)) end
	if soon > 0 then
		local training = F.Training
		parts[#parts + 1] = L.TRN_SOON:format(training and training.NEXT_LEVELS or 2, ns.Coins(soon))
	end
	R.summary:SetText(concat(parts, "  " .. T.Paint("textMuted", "·") .. "  "))
end

local function UpdateTitle(available)
	local text = Book.name or L.TRN_TITLE
	if available > 0 then text = text .. "  " .. T.Paint("textMuted", L.TRN_TO_LEARN:format(available)) end
	frame:SetTitle(text)
end

-- the first skill the trainer can teach now (the game's window selects the same at its opening)
local function FirstAvailable()
	for _, entry in ipairs(Book.list) do
		if entry.group == "available" then return entry.key end
	end
end

Fill = function()
	if not (frame and frame:IsShown()) then return end
	local query = R.query
	local searching = query ~= nil and query ~= ""
	local groups = {}
	for _, key in ipairs(ns.GROUPS) do groups[key] = {} end
	for _, entry in ipairs(Book.list) do
		if Match(entry, query) then
			local list = groups[entry.group]
			list[#list + 1] = entry
		end
	end
	for _, entry in ipairs(Book.quest) do
		if Match(entry, query) then
			local list = groups.quest
			list[#list + 1] = entry
		end
	end
	local view = R.view
	wipe(view)
	for _, key in ipairs(ns.GROUPS) do
		local list = groups[key]
		if #list > 0 then
			sort(list, ByLevel)
			local header = R.headers[key]
			if not header then
				header = {header = true, group = key}
				R.headers[key] = header
			end
			local total = 0
			if PRICED[key] then
				for _, entry in ipairs(list) do total = total + entry.cost end
			end
			header.count, header.total = #list, total
			header.folded = not searching and ns.db.collapsed[key] == true
			view[#view + 1] = header
			if not header.folded then
				for _, entry in ipairs(list) do view[#view + 1] = entry end
			end
		end
	end
	-- (none yet, or the selected one was just learned: the next one it can teach, as the game's window does)
	local selected = Selected()
	if not selected or selected.group == "known" then R.sel = FirstAvailable() or (selected and selected.key) end
	R.list:SetData(view)
	R.list.fuiEmpty:SetText(#Book.list + #Book.quest == 0 and L.TRN_EMPTY or L.TRN_NO_MATCH)
	Summary(groups)
	UpdateTitle(#groups.available)
end

local function BuildRow(row)
	row.glyph = Skin.Glyph(row, "minus", 10, "OVERLAY", nil, "textMuted")
	row.glyph:SetPoint("LEFT", GAP, 0)

	row.iconBox = CreateFrame("Frame", nil, row)
	row.iconBox:SetSize(ICON, ICON)
	row.iconBox:SetPoint("LEFT", GAP, 0)
	row.icon = row.iconBox:CreateTexture(nil, "ARTWORK")
	row.icon:SetAllPoints()
	row.icon:SetTexCoord(Skin.CROP, 1 - Skin.CROP, Skin.CROP, 1 - Skin.CROP)
	row.rim = Skin.IconBox(row.iconBox, row.icon, 1)

	row.right = UI.Label(row, nil, "Body")
	row.right:SetPoint("RIGHT", -GAP, 0)
	row.right:SetJustifyH("RIGHT")
	row.name = UI.Label(row, nil, "Body")
	row.name:SetJustifyH("LEFT")
	row.name:SetWordWrap(false)
	row.detail = UI.Label(row, nil, "Small")
	row.detail:SetJustifyH("LEFT")
	row.detail:SetWordWrap(false)

	row.sel = Skin.Sliced(row, "fill", "BACKGROUND", -5, "accentSoft")
	row.sel:SetAllPoints()
	row:HookScript("OnEnter", function(self) F.Call(R.Tip, self, self.fuiData) end)
	row:HookScript("OnLeave", UI.HideTooltip)
end

local function PlaceTexts(row, header)
	row.name:ClearAllPoints()
	row.detail:ClearAllPoints()
	if header then
		row.name:SetPoint("LEFT", row.glyph, "RIGHT", GAP, 0)
		row.name:SetPoint("RIGHT", row.right, "LEFT", -GAP, 0)
		return
	end
	row.name:SetPoint("TOPLEFT", row.iconBox, "TOPRIGHT", GAP, 0)
	row.name:SetPoint("RIGHT", row.right, "LEFT", -GAP, 0)
	row.detail:SetPoint("BOTTOMLEFT", row.iconBox, "BOTTOMRIGHT", GAP, 0)
	row.detail:SetPoint("RIGHT", row.right, "LEFT", -GAP, 0)
end

local function UpdateRow(row, item)
	if item.header then
		PlaceTexts(row, true)
		row.glyph:SetTexture(T.Texture(item.folded and "plus" or "minus"))
		row.glyph:Show()
		row.iconBox:Hide()
		row.detail:Hide()
		row.name:SetText(L[ns.LABELS[item.group]] .. "  " .. T.Paint("textMuted", "(" .. item.count .. ")"))
		row.name:SetTextColor(T.RGBA("title"))
		row.name:SetAlpha(1)
		row.right:SetText(item.total > 0 and ns.Coins(item.total) or "")
		row.right:SetAlpha(1)
		row.sel:Hide()
		return
	end
	PlaceTexts(row, false)
	row.glyph:Hide()
	row.iconBox:Show()
	local known = item.group == "known"
	row.icon:SetTexture(item.icon or 134400)
	row.icon:SetDesaturated(known or item.group == "missing")
	row.icon:SetAlpha(known and DIM or 1)
	local name = item.name
	if item.rank then name = name .. "  " .. T.Paint("textMuted", item.rank) end
	row.name:SetText(name)
	row.name:SetTextColor(T.RGBA(known and "textMuted" or "text"))
	row.name:SetAlpha(known and DIM or 1)
	local detail = LevelText(item.level)
	if item.needs and #item.needs > 0 then
		local needs = T.Paint("danger", L.TRN_NEEDS:format(concat(item.needs, ", ")))
		detail = detail ~= "" and (detail .. "  ·  " .. needs) or needs
	end
	row.detail:SetText(detail)
	row.detail:SetShown(detail ~= "")
	row.detail:SetAlpha(known and DIM or 1)
	row.right:SetText(PriceText(item))
	row.right:SetAlpha(known and DIM or 1)
	row.sel:SetShown(R.sel ~= nil and item.key == R.sel and not item.quest)
end

function R.Tip(row, item)
	if not item then return end
	if item.header then
		if item.group == "quest" then UI.ShowTooltip(row, L.TRN_G_QUEST, L.TRN_G_QUEST_TIP, "ANCHOR_RIGHT") end
		return
	end
	GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
	if item.quest then
		GameTooltip:SetSpellByID(item.id)
		GameTooltip:AddLine(" ")
		GameTooltip:AddLine(L.TRN_QUEST_TIP, T.RGBA("gold"))
	else
		local index = ns.Locate(item)
		if index then GameTooltip:SetTrainerService(index) else GameTooltip:SetText(item.name) end
	end
	if item.spellID or item.quest then GameTooltip:AddLine(L.TRN_LINK, T.RGBA("textMuted")) end
	GameTooltip:Show()
end

local function LinkToChat(id)
	local link = id and C_Spell and C_Spell.GetSpellLink and C_Spell.GetSpellLink(id)
	if link and ChatEdit_InsertLink then ChatEdit_InsertLink(link) end
end

local PaintFoot

local function ClickRow(_, item)
	if not item then return end
	if item.header then
		if R.query and R.query ~= "" then return end -- (a search shows every group open)
		T.Play("click")
		ns.db.collapsed[item.group] = (not item.folded) or nil
		Fill()
		return
	end
	if IsModifiedClick and IsModifiedClick("CHATLINK") then
		LinkToChat(item.spellID or (item.quest and item.id))
		return
	end
	if item.quest or R.sel == item.key then return end
	T.Play("click")
	R.sel = item.key
	R.list:Refresh()
	PaintFoot()
end


--[[ The top: search, totals, a profession's skill ]]--

local function UpdateBar()
	local bar = R.bar
	local shown = Book.rank ~= nil and Book.maxRank ~= nil and Book.maxRank > 0
	bar:SetShown(shown)
	R.list:ClearAllPoints()
	R.list:SetPoint("TOPLEFT", shown and bar or R.search, "BOTTOMLEFT", 0, -GAP)
	R.list:SetPoint("BOTTOMRIGHT", R.learn, "TOPRIGHT", 0, GAP)
	if not shown then return end
	bar:SetValue(min(Book.rank / Book.maxRank, 1))
	bar.text:SetText(L.TRN_POINTS:format(Book.rank, Book.maxRank))
	Bars.PaintRoundFill(R.round, T.RGBA(Book.rank >= Book.maxRank and "warning" or "accent"))
end

local function BuildTop(content)
	local game = UI.Link(frame.titleBar, {text = L.TRN_GAME_WINDOW, onClick = function() ns.OpenGameWindow() end})
	game:SetPoint("RIGHT", frame.fuiClose, "LEFT", -PAD, 0)
	UI.AttachTooltip(game, {L.TRN_GAME_WINDOW, L.TRN_GAME_WINDOW_TIP}, "ANCHOR_BOTTOM")
	frame.fuiTitle:SetPoint("RIGHT", game, "LEFT", -PAD, 0)
	frame.fuiTitle:SetWordWrap(false)

	R.search = UI.SearchBox(content, {width = SEARCH_W, placeholder = L.TRN_SEARCH,
		onChange = function(text)
			R.query = F.Fold(text)
			Fill()
		end})
	R.search:SetPoint("TOPLEFT")
	R.summary = UI.Label(content, nil, "Small")
	R.summary:SetPoint("LEFT", R.search, "RIGHT", PAD, 0)
	R.summary:SetPoint("RIGHT", content, "RIGHT", 0, 0)
	R.summary:SetJustifyH("RIGHT")
	R.summary:SetWordWrap(false)

	local bar = CreateFrame("StatusBar", nil, content)
	bar:SetHeight(BAR_H)
	bar:SetPoint("TOPLEFT", R.search, "BOTTOMLEFT", 2, -GAP)
	bar:SetPoint("RIGHT", content, "RIGHT", -2, 0)
	bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8x8")
	bar:SetMinMaxValues(0, 1)
	Bars.Track(content, bar, 2, 2, "OVERLAY", 2)
	R.round = Bars.RoundFill(bar, "ARTWORK", 1)
	Bars.RoundFillOn(R.round, bar:GetStatusBarTexture())
	bar.text = UI.Label(bar, nil, "Number", "OVERLAY")
	bar.text:SetPoint("CENTER")
	bar.text:SetShadowOffset(1, -1)
	bar:Hide()
	R.bar = bar
end


--[[ The foot: money, Train all, Learn ]]--

PaintFoot = function()
	if not frame then return end
	R.money:SetText(L.TRN_MONEY:format(ns.Coins(ns.Money())))
	local can = ns.CanLearn(Selected())
	R.learn:SetEnabled(can)
	local list, total = ns.Learnable()
	local coins = ns.Coins(total)
	R.all:SetText(coins ~= "" and (L.TRAIN_ALL .. "  " .. coins) or L.TRAIN_ALL)
	R.all:SetEnabled(#list > 0)
end

local function LearnTip(self)
	local can, why = ns.CanLearn(Selected())
	UI.ShowTooltip(self, L.TRN_LEARN, can and L.TRN_LEARN_TIP or T.Paint("danger", why), "ANCHOR_TOP")
end

local function AllTip(self)
	local list, total, skipped = ns.Learnable()
	local tr, tg, tb = T.RGBA("text")
	local mr, mg, mb = T.RGBA("textMuted")
	GameTooltip:SetOwner(self, "ANCHOR_TOP")
	GameTooltip:SetText(L.TRAIN_ALL)
	GameTooltip:AddLine(L.TRAIN_ALL_TIP, tr, tg, tb, true)
	if #list > 0 then
		GameTooltip:AddDoubleLine(L.TRAIN_ALL_COUNT:format(#list), L.TRAIN_ALL_TOTAL .. ": " .. ns.Coins(total),
			mr, mg, mb, tr, tg, tb)
		if total > ns.Money() then GameTooltip:AddLine(L.TRAIN_ALL_POOR, T.RGBA("danger")) end
	end
	if skipped then GameTooltip:AddLine(L.TRAIN_ALL_SKIPPED, mr, mg, mb, true) end
	GameTooltip:AddLine(L.TRAIN_ALL_MORE, mr, mg, mb, true)
	GameTooltip:Show()
end

local function BuildFoot(content)
	R.learn = UI.Button(content, {text = L.TRN_LEARN, style = "primary",
		onClick = function() ns.Learn(Selected()) end})
	R.learn:SetPoint("BOTTOMRIGHT")
	R.learn:SetMotionScriptsWhileDisabled(true)
	R.learn:HookScript("OnEnter", LearnTip)
	R.learn:HookScript("OnLeave", UI.HideTooltip)
	R.all = UI.Button(content, {text = L.TRAIN_ALL, onClick = function() ns.TrainAll() end})
	R.all:SetPoint("RIGHT", R.learn, "LEFT", -GAP, 0)
	R.all:SetMotionScriptsWhileDisabled(true)
	R.all:HookScript("OnEnter", AllTip)
	R.all:HookScript("OnLeave", UI.HideTooltip)
	R.money = UI.Label(content, nil, "Body")
	R.money:SetPoint("LEFT", content, "BOTTOMLEFT", 0, T.size.control / 2)
	R.money:SetPoint("RIGHT", R.all, "LEFT", -GAP, 0)
	R.money:SetJustifyH("LEFT")
	R.money:SetWordWrap(false)
end


--[[ Events, only while open ]]--

local function OnUpdate()
	ns.ReadSoon()
end

local function OnMoney()
	if R.list then R.list:Refresh() end
	PaintFoot()
end

local function Listen(on)
	if frame.listening == on then return end
	frame.listening = on
	local fn = on and ns.RegisterEvent or ns.UnregisterEvent
	fn(ns, "TRAINER_UPDATE", OnUpdate)
	fn(ns, "TRAINER_SERVICE_INFO_NAME_UPDATE", OnUpdate)
	fn(ns, "PLAYER_MONEY", OnMoney)
end

ns:On("Services", function()
	ns.KeepConcealed() -- (the game's list made rows of its own: deaf too)
	if not (frame and frame:IsShown()) then return end
	F.Call(Fill)
	F.Call(UpdateBar)
	F.Call(PaintFoot)
end)

-- What's Training's names arrive, a level is gained: the quest group and the class spells' links
if F.Training and F.Training.OnChange then
	F.Training.OnChange(function()
		if frame and frame:IsShown() then ns.ReadSoon() end
	end)
end


--[[ The window ]]--

function ns.ApplyScale()
	if frame then frame:SetScale(max(0.7, min(tonumber(ns.db.scale) or 1, 1.5))) end
end

local function Build()
	if frame then return end
	frame = UI.Window({name = NAME, store = ns.db.positions, medallion = ns.icon, title = L.TRN_TITLE,
		width = WIDTH, height = HEIGHT, resizable = true, minWidth = MIN_W, minHeight = MIN_H,
		point = {"LEFT", 60, 40},
		onClose = function()
			Listen(false)
			ns.Closed()
		end})
	local content = frame.content
	BuildTop(content)
	BuildFoot(content)
	R.list = UI.List(content, {rowHeight = ROW, spacing = 2, empty = L.TRN_EMPTY,
		build = BuildRow, update = UpdateRow, onClick = ClickRow})
	UpdateBar()
	ns.ApplyScale()
	frame:HookScript("OnShow", function()
		Listen(true)
		F.Call(Book.Read, Book)
	end)
end

function ns:Open()
	if not ns.AtTrainer() then
		F:Print(L.TRN_NOT_AT_TRAINER)
		return
	end
	Build()
	R.sel = nil -- (the first skill it can teach, once read)
	R.query = nil
	R.search:SetValue("", true)
	if frame:IsShown() then
		F.Call(Book.Read, Book)
	else
		frame:Show()
	end
end

function ns:Close()
	if frame then frame:Hide() end
end

function ns.IsShown()
	return frame ~= nil and frame:IsShown()
end

function ns:ResetWindow()
	if frame then
		frame:ResetPosition()
	elseif ns.db then
		ns.db.positions[NAME] = nil
	end
end
