--[[
	ForeverUI - the HUD in the game's Edit Mode

	While the game's Edit Mode is open, every HUD frame registered here shows a box of ours
	over it (the label, a cyan rim under the mouse, gold while dragged):
		drag          moves the frame, snapped to a grid of GRID px, and saves it through the
		              frame's own save path
		right-click   puts the frame back in its default place (its own reset)
	/foui hud shows the same boxes without Edit Mode (and hides them again).

	Edit Mode itself is only listened to: the EventRegistry callbacks "EditMode.Enter" and
	"EditMode.Exit" (Blizzard_EditMode/Shared/EditModeManager.lua) and, while it is open,
	whether its window is shown (it hides without "EditMode.Exit" when another panel locks it).
	Nothing is written into EditModeManagerFrame or any Blizzard table: no taint.

	Never in combat: the boxes hide when combat starts (a drag in progress is dropped where it
	began) and come back after it if Edit Mode is still open; /foui hud ends at combat.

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
local Skin = T.Skin
local UI = F.UI
local L = F.L

local HUD = {}
F.HUD = HUD

local GRID = 8
local MIN_WIDTH, MIN_HEIGHT = 64, T.size.controlSmall
local POLL = 0.25 -- seconds between checks while the boxes are up (sizes, Edit Mode locked)

-- the box: see-through cyan at rest (the frame shows under it), cyan rim under the mouse,
-- gold while dragged
local MOVER_STYLE = {
	normal = {"accentSoft", "edgeHover"},
	hover = {"accentSoft", "accent"},
	pressed = {"goldSoft", "gold"},
}

local entries, byKey = {}, {}
local editMode = false -- between "EditMode.Enter" and "EditMode.Exit"
local manual = false -- /foui hud
local combat = InCombatLockdown()
local dragging -- the box being dragged
local poller


--[[ Saving ]]--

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

local function Snap(value)
	return math.floor(value / GRID + 0.5) * GRID
end


--[[ The boxes ]]--

-- The box over its frame: the frame's size, at least the label's width and MIN_*.
local function Fit(mover)
	local frame = mover.entry.frame
	local width, height = frame:GetSize()
	local label = mover.Label:GetStringWidth() + 2 * T.space.sm
	mover:SetSize(math.max(width or 0, label, MIN_WIDTH), math.max(height or 0, MIN_HEIGHT))
	mover:ClearAllPoints()
	mover:SetPoint("CENTER", frame, "CENTER")
end

-- Ends a drag; apply: move the frame by what the box moved (snapped) and save it.
local function Drop(mover, apply)
	mover:StopMovingOrSizing()
	if dragging == mover then dragging = nil end
	local entry = mover.entry
	local frame = entry.frame
	local cx, cy = mover:GetCenter()
	if apply and not combat and not InCombatLockdown() and cx and mover.startX then
		local ratio = mover:GetEffectiveScale() / frame:GetEffectiveScale()
		local dx, dy = (cx - mover.startX) * ratio, (cy - mover.startY) * ratio
		local point, relativeTo, relPoint, x, y = frame:GetPoint(1)
		if type(point) == "string" and type(x) == "number" and type(y) == "number"
			and (relativeTo == nil or relativeTo == UIParent) then
			-- same anchor point (the one the frame saves), new offsets on the grid
			frame:ClearAllPoints()
			frame:SetPoint(point, UIParent, relPoint, Snap(x + dx), Snap(y + dy))
		else
			-- no anchor, or one on another frame: by its centre from UIParent's bottom left
			-- (GetCenter and the offsets are both in the frame's own units)
			local fx, fy = frame:GetCenter()
			if fx then
				frame:ClearAllPoints()
				frame:SetPoint("CENTER", UIParent, "BOTTOMLEFT", Snap(fx + dx), Snap(fy + dy))
			end
		end
		Save(entry)
		T.Play("click")
	end
	mover.startX, mover.startY = nil, nil
	Skin.SetState(mover, mover:IsMouseOver() and "hover" or "normal")
	Fit(mover)
end

local function OnDragStart(mover)
	if combat or InCombatLockdown() or dragging then return end
	local cx, cy = mover:GetCenter()
	if not cx then return end
	-- free of the frame while dragged (the frame moves once, on the drop)
	mover.startX, mover.startY = cx, cy
	mover:ClearAllPoints()
	mover:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cx, cy)
	dragging = mover
	Skin.SetState(mover, "pressed")
	GameTooltip_Hide()
	mover:StartMoving()
end

local function OnDragStop(mover)
	if dragging == mover then
		Drop(mover, true)
	end
end

local function Reset(entry)
	local opts = entry.opts
	if opts.reset then
		F.Call(opts.reset)
	else
		local store = Store(opts)
		if store then store[opts.key] = nil end
	end
	T.Play("click")
end

local function CreateMover(entry)
	local mover = CreateFrame("Frame", nil, UIParent)
	mover.entry = entry
	mover:SetFrameStrata("HIGH")
	mover:SetToplevel(true)
	mover:SetClampedToScreen(true)
	mover:SetMovable(true)
	if mover.SetDontSavePosition then mover:SetDontSavePosition(true) end
	mover:EnableMouse(true)
	mover:RegisterForDrag("LeftButton")
	Skin.Box(mover, "card")
	mover.fuiStyle = MOVER_STYLE
	Skin.SetState(mover, "normal")

	mover.Label = T.Text(mover, "SmallText")
	mover.Label:SetPoint("CENTER")
	mover.Label:SetText(entry.opts.label or entry.opts.key)

	mover:SetScript("OnDragStart", OnDragStart)
	mover:SetScript("OnDragStop", OnDragStop)
	mover:SetScript("OnMouseUp", function(self, button)
		if button == "RightButton" and not dragging and not combat and not InCombatLockdown() then
			Reset(self.entry)
			Fit(self)
		end
	end)
	mover:SetScript("OnEnter", function(self)
		if dragging then return end
		Skin.SetState(self, "hover")
		UI.ShowTooltip(self, self.entry.opts.label or self.entry.opts.key, L.HUD_MOVER_TIP:format(GRID), "ANCHOR_TOP")
	end)
	mover:SetScript("OnLeave", function(self)
		if dragging ~= self then Skin.SetState(self, "normal") end
		UI.HideTooltip()
	end)
	mover:Hide()
	return mover
end


--[[ Showing ]]--

-- Edit Mode counts while its window is shown: another panel can hide it (a "lock") without
-- "EditMode.Exit", and it comes back later without "EditMode.Enter".
local function EditModeOpen()
	if not editMode then return false end
	local manager = EditModeManagerFrame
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
	local active = (manual or EditModeOpen()) and not combat
	local any = false
	for _, entry in ipairs(entries) do
		local mover = entry.mover
		if active and Wanted(entry) then
			if not mover then
				mover = CreateMover(entry)
				entry.mover = mover
			end
			if mover ~= dragging then Fit(mover) end
			mover:Show()
			any = true
		elseif mover then
			if mover == dragging then Drop(mover, false) end
			mover:Hide()
		end
	end
	-- the check runs only while Edit Mode or /foui hud is on (never all the time)
	poller:SetShown((editMode or manual) and not combat)
	-- (the faded HUD shows in full while it is being arranged: Layout/Fade.lua)
	if F.Fade then F.Fade:SetEditing(active) end
	return any
end

poller = CreateFrame("Frame")
poller:Hide()
poller.wait = 0
poller:SetScript("OnUpdate", function(self, elapsed)
	self.wait = self.wait - elapsed
	if self.wait > 0 then return end
	self.wait = POLL
	HUD:Refresh()
end)

function HUD:Register(frame, opts)
	assert(type(frame) == "table" and type(opts) == "table" and opts.key, "F.HUD:Register(frame, {key = ...})")
	local entry = byKey[opts.key]
	if entry then
		-- the same key again (a frame made again): the newer one counts
		entry.frame, entry.opts = frame, opts
		if entry.mover then
			entry.mover.Label:SetText(opts.label or opts.key)
		end
	else
		entry = {frame = frame, opts = opts}
		byKey[opts.key] = entry
		entries[#entries + 1] = entry
	end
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

if EventRegistry and EventRegistry.RegisterCallback then
	EventRegistry:RegisterCallback("EditMode.Enter", function()
		editMode = true
		HUD:Refresh()
	end, HUD)
	EventRegistry:RegisterCallback("EditMode.Exit", function()
		editMode = false
		HUD:Refresh()
	end, HUD)
end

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
