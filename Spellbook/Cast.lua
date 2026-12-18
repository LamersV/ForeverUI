--[[
	ForeverUI - Spellbook: a click on a row casts its spell

	Casting is protected: only the game's secure code may do it, from a click. So each row that
	can cast (Training.CastSpec: a spell learned, active, of this spec; a flyout's spell; the pet's)
	has a secure button of ours over it (SecureActionButtonTemplate, type "spell": the game's
	SECURE_ACTIONS.spell casts it by ID, the pet's by name). A pet's spell the pet may cast by itself
	answers a right click with the game's own /petautocasttoggle (type2 "macro", macrotext2): the
	autocast on or off. A shift-click casts nothing (the attributes have no modifier: only a plain
	click matches) and links the spell (PostClick); a drag picks it up; the tooltip and the row's
	hover are ours (the button takes the row's mouse). The title bar's "Talents" and "Game window"
	have one too (type "click"): the game's micro buttons clicked in its own code (Core.lua).

	A protected frame makes its parents, and the frames it is anchored to, protected: the window
	could no longer move, close or scroll in combat. So the buttons are on the rows only out of
	combat (each one a child of its row's cells, laid over them as the row is drawn: it scrolls and
	is clipped with the row); when combat starts (PLAYER_REGEN_DISABLED, just before the lockdown)
	every one of them is hidden and handed to a holder of UIParent's, out of the window (as
	Crafting/Overview.lua's), and the window only reads until it ends (the rows' own mouse: the
	tooltip, the drag, the link). After it they come back on the rows shown. Their attributes and
	places change only out of combat. Nothing here writes on a game frame.
--]]

local _, F = ...
local ns = F.Spellbook
local T = F.Theme
local Skin = T.Skin
local UI = F.UI
local Training = F.Training

local ipairs = ipairs

local Cast = {}
ns.Cast = Cast

local OVER = 4 -- the buttons' frame level above their row's

-- (where the buttons wait, hidden, out of the window: in combat, and those not in use)
local holder = CreateFrame("Frame", nil, UIParent)
holder:Hide()
local rowButtons, clickers = {}, {}

local function Stow(button)
	button:Hide()
	button:SetParent(holder)
	button:ClearAllPoints()
end

-- every button out of the window (just before the lockdown: none may stay there)
local listening = false
local function Listen()
	if listening then return end
	listening = true
	ns:RegisterEvent("PLAYER_REGEN_DISABLED", function()
		for _, button in ipairs(rowButtons) do Stow(button) end
		for _, button in ipairs(clickers) do Stow(button) end
	end)
	ns:RegisterEvent("PLAYER_REGEN_ENABLED", function() ns:Fire("Rearm") end)
end


--[[ The rows ]]--

local function ItemOf(button)
	local row = button.fuiRow
	local item = row and row.fuiData
	if item and not item.header then return item, row end
end

local function RowEnter(self)
	local item, row = ItemOf(self)
	if not item then return end
	Skin.SetState(row, "hover")
	local page = self.fuiPage
	if page then F.Call(page.Tip, page, self, item) end
end

local function RowLeave(self)
	local row = self.fuiRow
	if row then Skin.SetState(row, "normal") end
	GameTooltip:Hide()
end

local function RowDrag(self)
	local item = ItemOf(self)
	local page = self.fuiPage
	if item and page then F.Call(page.Drag, page, item) end
end

-- (after the game's own click: a shift-click cast nothing and links the spell)
local function RowPostClick(self, button, down)
	if down or button ~= "LeftButton" then return end
	local item = ItemOf(self)
	local page = self.fuiPage
	if item and page then F.Call(page.Link, page, item) end
end

local function NewRowButton()
	Listen()
	local button = CreateFrame("Button", nil, holder, "SecureActionButtonTemplate")
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:SetAttribute("useOnKeyDown", false) -- (on release, whatever ActionButtonUseKeyDown says)
	button:SetAttribute("type", "spell")
	button:RegisterForDrag("LeftButton")
	button:SetScript("OnEnter", RowEnter)
	button:SetScript("OnLeave", RowLeave)
	button:SetScript("OnDragStart", RowDrag)
	button:SetScript("PostClick", RowPostClick)
	button:Hide()
	rowButtons[#rowButtons + 1] = button
	return button
end

-- The row just drawn with item (a page's opts.onRow): its secure button set to the item's spell
-- and laid over the row's cells, or put away when it casts nothing. Out of combat only.
function Cast.Arm(row, item, page)
	if F:InCombat() then return end
	local spell, autocast = Training.CastSpec(item)
	local button = row.fuiCast
	if not spell then
		if button then Stow(button) end
		return
	end
	if not button then
		button = NewRowButton()
		row.fuiCast = button
	end
	button.fuiRow, button.fuiPage = row, page
	-- (on the cells: UI.List hides them under a header, the button with them)
	local body = row.fuiBody or row
	if button:GetParent() ~= body then button:SetParent(body) end
	button:ClearAllPoints()
	button:SetAllPoints(body)
	button:SetFrameLevel(row:GetFrameLevel() + OVER)
	button:SetAttribute("spell", spell)
	button:SetAttribute("type2", autocast and "macro" or nil)
	button:SetAttribute("macrotext2", autocast and ("/petautocasttoggle " .. autocast) or nil)
	button:Show()
end

-- every row of list shown, armed again (after combat; the page shown)
function Cast.ArmList(list, page)
	if F:InCombat() or not list then return end
	list.ScrollBox:ForEachFrame(function(row) Cast.Arm(row, row.fuiData, page) end)
end


--[[ The title bar's links ]]--

local function LinkEnter(self)
	local link = self.fuiLink
	link.fuiHover = true
	UI.Refresh(link)
	local tip = link.fuiTooltip
	if tip and tip[1] then UI.ShowTooltip(self, tip[1], tip[2], tip[3]) end
end

local function LinkLeave(self)
	local link = self.fuiLink
	link.fuiHover = false
	UI.Refresh(link)
	GameTooltip:Hide()
end

-- A secure button over link (ours) that clicks target() (a game's button) in the game's code.
-- opts.pre(): before the click; opts.post(): after it. Placed by Cast.PlaceClickers.
function Cast.Clicker(link, target, opts)
	opts = opts or {}
	Listen()
	local button = CreateFrame("Button", nil, holder, "SecureActionButtonTemplate")
	button:RegisterForClicks("LeftButtonUp")
	button:SetAttribute("type", "click")
	button:SetAttribute("useOnKeyDown", false)
	button:SetScript("OnEnter", LinkEnter)
	button:SetScript("OnLeave", LinkLeave)
	button:SetScript("PreClick", function() if opts.pre then F.Call(opts.pre) end end)
	button:SetScript("PostClick", function()
		T.Play("click")
		if opts.post then F.Call(opts.post) end
	end)
	button:Hide()
	button.fuiLink, button.fuiTarget = link, target
	clickers[#clickers + 1] = button
	return button
end

-- each link's button over it while the window shows (out of combat; none when the game's button
-- is not there: the link's own click then). The game's button off (the talents before the first
-- point): the link greyed, as the game's.
function Cast.PlaceClickers()
	if F:InCombat() then return end
	for _, button in ipairs(clickers) do
		local link = button.fuiLink
		local target = button.fuiTarget()
		local on = not (F.IsFrame(target) and type(target.IsEnabled) == "function") or target:IsEnabled()
		link:SetEnabled(on and true or false)
		if on and F.IsFrame(target) and link:IsVisible() then
			button:SetAttribute("clickbutton", target)
			if button:GetParent() ~= link then button:SetParent(link) end
			button:ClearAllPoints()
			button:SetAllPoints(link)
			button:SetFrameLevel(link:GetFrameLevel() + OVER)
			button:Show()
		else
			button:SetAttribute("clickbutton", nil)
			Stow(button)
		end
	end
end
