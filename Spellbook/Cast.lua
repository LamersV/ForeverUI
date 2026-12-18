--[[
	ForeverUI - Spellbook: a click on a row casts its spell

	Casting is protected: only the game's secure code may do it, from a click. So each row that
	can cast (Training.CastSpec: a spell learned, active, of this spec; a flyout's spell; the pet's)
	has a secure button of ours over it (SecureActionButtonTemplate, type "spell": the game's
	SECURE_ACTIONS.spell casts it by ID, the pet's by name). A pet's spell the pet may cast by itself
	answers a right click with the game's own /petautocasttoggle (type2 "macro", macrotext2): the
	autocast on or off. A shift-click casts nothing (the attributes have no modifier: only a plain
	click matches) and links the spell (PostClick); a drag picks it up; the tooltip and the row's
	hover are ours (the button takes the row's mouse); the mouse wheel over it scrolls the list.
	The title bar's "Talents" and "Game window" have one too (type "click"): the game's micro
	buttons clicked in its own code (Core.lua).

	A protected frame makes its parents, and the frames it is anchored to, protected: as children
	of the rows, or anchored on them, the buttons made the rows protected, and the list's ScrollBox
	could no longer lay them (no scrolling, folding or page change). So they are never the window's:
	they live on Kit.SecureLayer (Blizzard/Window.lua), a holder of ours on UIParent, each laid on
	UIParent over its row's rect, cut to the list's box (a row half out of it is covered only where
	it shows; one almost out of it, or a header, has none), in the window's strata over the row's
	level. They are laid again, out of combat only, after each update of the list (scroll, fold,
	search, page change), on a page change, on show and hide, and when the window moves, is sized or
	raised (the layer looks at it every 0.1 s while it shows). Just before combat (PLAYER_REGEN_
	DISABLED) every one is hidden, and the window only reads until it ends (the rows' own mouse: the
	tooltip, the drag, the link); after it the rows are armed and laid again. Their attributes,
	places and visibility change only out of combat. Nothing here writes on a game frame.
--]]

local _, F = ...
local ns = F.Spellbook
local T = F.Theme
local Skin = T.Skin
local UI = F.UI
local Kit = F.SkinKit
local Training = F.Training

local ipairs, type = ipairs, type

local Cast = {}
ns.Cast = Cast

local OVER = 4 -- the buttons' frame level above their row's (or link's)

local layer -- Kit.SecureLayer over the window (Cast.SetWindow)
local rowButtons, clickers = {}, {}
local watched = setmetatable({}, {__mode = "k"}) -- list boxes whose updates lay the buttons again

-- laid again on the next frame (out of combat; Window.lua: a page change)
function Cast.Queue()
	if layer then layer:Queue() end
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

-- (the button is not the list's: the wheel over it is handed to the list's box, as over the row)
local function RowWheel(self, delta)
	local page = self.fuiPage
	local box = page and page.list and page.list.ScrollBox
	if box and type(box.OnMouseWheel) == "function" then box:OnMouseWheel(delta) end
end

local function NewRowButton()
	local button = layer:Button()
	button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
	button:SetAttribute("useOnKeyDown", false) -- (on release, whatever ActionButtonUseKeyDown says)
	button:SetAttribute("type", "spell")
	button:RegisterForDrag("LeftButton")
	button:EnableMouseWheel(true)
	button:SetScript("OnEnter", RowEnter)
	button:SetScript("OnLeave", RowLeave)
	button:SetScript("OnDragStart", RowDrag)
	button:SetScript("PostClick", RowPostClick)
	button:SetScript("OnMouseWheel", RowWheel)
	rowButtons[#rowButtons + 1] = button
	return button
end

-- each update of page's list (a scroll, new data, a new size) lays the buttons again
local function Watch(page)
	local box = page and page.list and page.list.ScrollBox
	if not box or watched[box] or type(box.RegisterCallback) ~= "function" then return end
	local event = box.Event and box.Event.OnUpdate
	if not event then return end
	watched[box] = true
	box:RegisterCallback(event, Cast.Queue, Cast)
end

-- The row just drawn with item (a page's opts.onRow): its secure button set to the item's spell
-- and laid over the row on the next frame, or hidden when it casts nothing. Out of combat only.
function Cast.Arm(row, item, page)
	if F:InCombat() or not layer then return end
	local spell, autocast = Training.CastSpec(item)
	local button = row.fuiCast
	if not spell then
		if button then
			button.fuiItem = nil
			button:Hide()
		end
		return
	end
	if not button then
		button = NewRowButton()
		row.fuiCast = button
	end
	button.fuiRow, button.fuiItem, button.fuiPage = row, item, page
	button:SetAttribute("spell", spell)
	button:SetAttribute("type2", autocast and "macro" or nil)
	button:SetAttribute("macrotext2", autocast and ("/petautocasttoggle " .. autocast) or nil)
	Watch(page)
	layer:Queue()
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
-- opts.pre(): before the click; opts.post(): after it. Laid with the rows (Place).
function Cast.Clicker(link, target, opts)
	opts = opts or {}
	local button = layer:Button()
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
	button.fuiLink, button.fuiTarget = link, target
	clickers[#clickers + 1] = button
	return button
end

-- the links' buttons laid again (Window.lua: on show, after combat)
function Cast.PlaceClickers()
	Cast.Queue()
end


--[[ Laying them (the layer's place: out of combat, the window shown) ]]--

-- Each armed row's button over the row's part inside its list's box (none when the row shows
-- another item now, a header, or is not shown: the other page). Each link's button over it while
-- the game's button is there and on (else the link's own click); the game's button off (the
-- talents before the first point): the link greyed, as the game's.
local function Place()
	for _, button in ipairs(rowButtons) do
		local row, item, page = button.fuiRow, button.fuiItem, button.fuiPage
		if item and row and row.fuiData == item and row:IsVisible() and page and page.list then
			layer:Over(button, row, page.list.ScrollBox, OVER)
		else
			button:Hide()
		end
	end
	for _, button in ipairs(clickers) do
		local link = button.fuiLink
		local target = button.fuiTarget()
		local on = not (F.IsFrame(target) and type(target.IsEnabled) == "function") or target:IsEnabled()
		link:SetEnabled(on and true or false)
		if on and F.IsFrame(target) and link:IsVisible() then
			button:SetAttribute("clickbutton", target)
			layer:Over(button, link, nil, OVER)
		else
			button:Hide()
			button:SetAttribute("clickbutton", nil)
		end
	end
end

-- the window the buttons lie over (Window.lua, once, before its links are made)
function Cast.SetWindow(window)
	if layer then return end
	layer = Kit.SecureLayer(window, Place)
	-- (rows drawn in combat were not armed: armed now, then laid)
	ns:RegisterEvent("PLAYER_REGEN_ENABLED", function() ns:Fire("Rearm") end)
end
