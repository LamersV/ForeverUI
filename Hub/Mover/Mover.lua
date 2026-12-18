--[[
	Mover - drag and scale Blizzard windows.

	Positions are re-applied from a SetPoint hook, so they survive the UI panel
	manager (and anything else) repositioning a window, with no polling.

	Held while open (option "hold"): the game's panel manager places a window when it opens and
	then pushes it aside, or scales it to fit (checkFit), whenever another panel opens or closes
	(the Legacy window moved while the world map was open and came back when it closed; the
	spellbook changed size). A window not moved by the player keeps the place and scale it had
	once opened, until it closes; the next opening is the game's again.

	Windows not in FrameList.lua are taken when the game opens them as a panel (ShowUIPanel):
	named, mouse-enabled and not full screen; they are dragged by themselves.

	Ctrl+wheel: a window takes the mouse wheel only while Ctrl is held (MODIFIER_STATE_CHANGED),
	as FlareUI does: a wheel always on over a window ate the camera zoom over every open one.
	Gamepad UI: off while it is on (FlareUI: the mover tripped it, taint and client freezes); the
	hooks stay, they just do nothing until the keyboard UI is back.
--]]

local _, F = ...
local ns = F.Hub
local L = ns.L

F.AddStrings({
	-- /foui commands (the help of each in the command list)
	CMD_RESET = "Reset positions of moved frames",
	-- mover
	MOVER_RESET = "positions of all moved frames were reset.",
}, {
	CMD_RESET = "Volta as janelas movidas para o lugar original",
	MOVER_RESET = "as posições de todas as janelas movidas foram restauradas.",
})

local Mover = ns:NewModule("Mover")

local MIN_SCALE, MAX_SCALE, SCALE_STEP = 0.5, 2, 0.05

local registry = {} -- frame -> data
local handleOwner = {} -- drag handle -> root frame
local sessionPositions = {}
local moving
local settings

-- Frames owned by the bags module while it is active.
local bagFrames = {BankFrame = true, ContainerFrameCombinedBags = true}

-- Never moved (FlareUI's list, Modules/Tweaks.lua MOVE_EXCLUDED, tried on this client): the game's
-- system windows, and Edit Mode's own (its manager and the frames it places: moving one from an
-- addon taints Edit Mode). Any frame Edit Mode places (a .system) is left alone as well.
local EXCLUDED = {
	EditModeManagerFrame = true, GameMenuFrame = true, SettingsPanel = true, HelpFrame = true,
	ChatConfigFrame = true, StaticPopup1 = true, LootFrame = true,
}

local InCombatLockdown = InCombatLockdown

-- The gamepad UI is on: the mover does nothing meanwhile (see above).
local suspended = false
local function GamepadUI()
	return C_InputInterfaceStyle ~= nil and Enum.InputDeviceInterfaceType ~= nil
		and C_InputInterfaceStyle.GetCurrentStyle() == Enum.InputDeviceInterfaceType.Gamepad
end

-- A game window our own window stands in for (Crafting/) is kept open but shrunk to
-- nothing, as hiding it would end the NPC's session: left alone while it is.
local function Parked(frame)
	return frame:GetScale() < 0.01
end

-- Out of the player's reach: parked, or kept open invisible and deaf (Kit.Conceal: Trainer/,
-- Vendor/). The wheel and the clicks leave it alone (Ctrl+wheel over the invisible window scaled
-- it, and the scale was saved); it is still placed, so the game's window shows where it was put.
local function OutOfReach(frame)
	if Parked(frame) then return true end
	local Kit = F.SkinKit
	return Kit ~= nil and Kit.IsConcealed(frame)
end

-- Frames that take the mouse wheel only while Ctrl is held (those that had none of their own).
local wheelOnCtrl = {}
local function UpdateWheels()
	local on = IsControlKeyDown() and not suspended
	local combat = InCombatLockdown()
	for frame in pairs(wheelOnCtrl) do
		if not (combat and frame:IsProtected()) and not OutOfReach(frame) then
			frame:EnableMouseWheel(on)
		end
	end
end

local function Resolve(path)
	local object
	for key in path:gmatch("[^%.]+") do
		if object == nil then
			object = _G[key]
		else
			object = object[key]
		end
		if type(object) ~= "table" then
			return nil
		end
	end
	return object and object.GetObjectType and object or nil
end

local function Positions()
	return settings.save == "always" and settings.positions or sessionPositions
end

local function IsLocked(frame)
	return InCombatLockdown() and frame:IsProtected()
end

local function ModifierDown()
	local mod = settings.modifier
	return mod == "NONE"
		or (mod == "SHIFT" and IsShiftKeyDown())
		or (mod == "CTRL" and IsControlKeyDown())
		or (mod == "ALT" and IsAltKeyDown())
end


--[[ Positioning ]]--

-- Keeps the original anchors so a reset puts the window back where Blizzard had it.
local function RememberOriginal(frame, data)
	if data.original or frame:GetNumPoints() == 0 then return end
	data.original = {}
	for i = 1, frame:GetNumPoints() do
		data.original[i] = {frame:GetPoint(i)}
	end
end

local function Apply(frame)
	local data = registry[frame]
	local pos = data and Positions()[data.name]
	if not pos or Parked(frame) then return end

	if IsLocked(frame) then
		return ns:RunOutOfCombat("mover:" .. data.name, function() Apply(frame) end)
	end
	if frame.IsMaximized and frame:IsMaximized() then return end -- world map

	data.applying = true
	if pos.scale and frame:GetScale() ~= pos.scale then
		frame:SetScale(pos.scale)
	end
	if pos.point then
		-- a position saved before a /reload: the game's anchors are taken before ours, so
		-- Shift+Right-click can still put the window back
		RememberOriginal(frame, data)
		frame:ClearAllPoints()
		frame:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
	end
	data.applying = false
end

local function Save(frame)
	local data = registry[frame]
	local point, _, relPoint, x, y = frame:GetPoint(1)
	if not point then return end

	local pos = Positions()[data.name] or {}
	pos.point, pos.relPoint, pos.x, pos.y = point, relPoint, x, y
	local scale = frame:GetScale()
	pos.scale = math.abs(scale - 1) > 0.001 and scale or nil
	Positions()[data.name] = pos
end

-- Held while open: where (left, top) and how big the window was once the game had opened it.
local function Hold(frame)
	local data = registry[frame]
	local held = data.held
	if not (held and settings.hold and frame:IsShown()) or Parked(frame) then return end
	if IsLocked(frame) then
		return ns:RunOutOfCombat("mover-hold:" .. data.name, function() Hold(frame) end)
	end
	data.applying = true
	if math.abs(frame:GetScale() - held[3]) > 0.001 then frame:SetScale(held[3]) end
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", held[1], held[2])
	data.applying = false
end

-- Taken a frame after it opened (the panel manager has placed and scaled it by then).
local function Capture(frame)
	local data = registry[frame]
	data.held = nil
	-- (a window moved by the player keeps its own place; the world map places itself, maximized or not)
	if not (settings.hold and frame:IsShown()) or Positions()[data.name] or frame == WorldMapFrame
		or Parked(frame) then return end
	local left, top = frame:GetLeft(), frame:GetTop()
	if left and top then data.held = {left, top, frame:GetScale()} end
end

local function CaptureSoon(frame)
	C_Timer.After(0, function()
		if registry[frame] and frame:IsShown() and moving ~= frame then Capture(frame) end
	end)
end

local function Reset(frame)
	local data = registry[frame]
	if IsLocked(frame) then return end

	Positions()[data.name] = nil
	data.applying = true
	frame:SetScale(1)
	if data.original and #data.original > 0 then
		frame:ClearAllPoints()
		for _, point in ipairs(data.original) do
			frame:SetPoint(unpack(point))
		end
	end
	data.applying = false
	data.original = nil
	data.held = nil
	if frame:IsShown() then CaptureSoon(frame) end -- (held where the game had it)
end


--[[ Scripts ]]--

local function OnMouseDown(self, button)
	local frame = handleOwner[self] or self
	if suspended or IsLocked(frame) or OutOfReach(frame) then return end

	if button == "LeftButton" and ModifierDown() then
		RememberOriginal(frame, registry[frame])
		registry[frame].held = nil -- (its place is the player's from now on)
		frame:StartMoving()
		moving = frame
	elseif button == "RightButton" and IsShiftKeyDown() then
		Reset(frame)
	end
end

local function OnMouseUp()
	if moving then
		local frame = moving
		moving = nil
		frame:StopMovingOrSizing()
		frame:SetUserPlaced(false) -- keep it out of the layout cache
		Save(frame)
	end
end

local function OnMouseWheel(self, delta)
	if suspended or not (settings.scaling and IsControlKeyDown()) then return end
	local frame = handleOwner[self] or self
	if IsLocked(frame) or OutOfReach(frame) then return end

	local old = frame:GetScale()
	local new = math.max(MIN_SCALE, math.min(MAX_SCALE, old + delta * SCALE_STEP))
	if new == old then return end
	registry[frame].held = nil

	-- scale around the top-left corner so the window does not jump
	local left, top = frame:GetLeft(), frame:GetTop()
	if not left then return end
	RememberOriginal(frame, registry[frame])

	local before = frame:GetEffectiveScale()
	frame:SetScale(new)
	local after = frame:GetEffectiveScale()
	frame:ClearAllPoints()
	frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left * before / after, top * before / after)
	Save(frame)
end

local function OnShow(frame)
	if suspended then return end
	Apply(frame)
	CaptureSoon(frame)
end

local function OnHide(frame)
	if moving == frame then
		OnMouseUp()
	end
	registry[frame].held = nil
	if settings.save == "off" then
		local data = registry[frame]
		if Positions()[data.name] then
			Reset(frame)
		end
	end
end

local OnSetPoint = ns:Track("mover:setpoint", function(frame) -- /foui mem
	local data = registry[frame]
	if suspended or data.applying or moving == frame then return end
	if Positions()[data.name] then
		Apply(frame)
	elseif data.held then
		Hold(frame) -- (pushed aside by the panel manager while open: back where it was)
	end
end)


--[[ Registration ]]--

local function Setup(frame, data, handles)
	frame:SetMovable(true)
	frame:SetClampedToScreen(true)
	if not frame:IsMouseEnabled() then
		frame:EnableMouse(true)
	end

	frame:HookScript("OnMouseDown", OnMouseDown)
	frame:HookScript("OnMouseUp", OnMouseUp)
	frame:HookScript("OnHide", OnHide)
	frame:HookScript("OnShow", OnShow) -- for windows that Blizzard positions only once; held from then
	if settings.scaling then
		frame:HookScript("OnMouseWheel", OnMouseWheel)
		-- (a window with a wheel of its own keeps it; any other takes it only while Ctrl is held)
		if not frame:IsMouseWheelEnabled() then
			wheelOnCtrl[frame] = true
			frame:EnableMouseWheel(IsControlKeyDown())
		end
	end
	hooksecurefunc(frame, "SetPoint", OnSetPoint)

	if type(handles) == "table" then
		for _, path in ipairs(handles) do
			local handle = Resolve(path)
			if handle and not handleOwner[handle] and not registry[handle] and handle.HookScript then
				handleOwner[handle] = frame
				handle:HookScript("OnMouseDown", OnMouseDown)
				handle:HookScript("OnMouseUp", OnMouseUp)
			end
		end
	end

	if frame:IsShown() then
		OnShow(frame)
	end
end

local function Register(name, handles, found)
	if EXCLUDED[name] then return end
	local frame = found or Resolve(name)
	if not frame or registry[frame] or handleOwner[frame] then return end
	if frame.IsForbidden and frame:IsForbidden() then return end
	if frame.system ~= nil then return end -- (an Edit Mode system)

	local data = {name = name}
	registry[frame] = data

	if IsLocked(frame) then
		ns:RunOutOfCombat("mover-setup:" .. name, function() Setup(frame, data, handles) end)
	else
		Setup(frame, data, handles)
	end
end

local function RegisterAddon(addon)
	local frames = ns.MoverFrames[addon]
	if not frames then return end

	local skipBags = addon == "" and ns:IsModuleActive("bags")
	for name, handles in pairs(frames) do
		if not (skipBags and bagFrames[name]) then
			Register(name, handles)
		end
	end
	ns.MoverFrames[addon] = nil -- processed
end

-- A window the game opens as a panel and FrameList.lua does not list (the Legacy window was one):
-- taken as it opens. Only a named one that already takes the mouse (a frame that did not would
-- start eating clicks) and is not full screen (the "full" area: cinematics, the maximized map).
local function TakePanel(frame)
	if type(frame) ~= "table" or not frame.GetName or registry[frame] or handleOwner[frame] then return end
	if frame.IsForbidden and frame:IsForbidden() then return end
	local name = frame:GetName()
	if not name or _G[name] ~= frame or not frame:IsMouseEnabled() then return end
	if bagFrames[name] and ns:IsModuleActive("bags") then return end
	local info = UIPanelWindows and UIPanelWindows[name]
	local area = (info and info.area) or (frame.GetAttribute and frame:GetAttribute("UIPanelLayout-area"))
	if area == "full" then return end
	local width, screen = frame:GetWidth(), UIParent:GetWidth()
	if width and screen and width >= screen * 0.95 then return end
	Register(name, nil, frame)
end


--[[ Module ]]--

function Mover:OnInitialize()
	settings = ns.db.mover
end

function Mover:OnLogin()
	if not ns:IsModuleActive("mover") then return end

	RegisterAddon("")
	for addon in pairs(ns.MoverFrames) do
		if C_AddOns.IsAddOnLoaded(addon) then
			RegisterAddon(addon)
		end
	end
	ns:RegisterEvent("ADDON_LOADED", function(_, addon)
		RegisterAddon(addon)
	end)
	if type(ShowUIPanel) == "function" then
		hooksecurefunc("ShowUIPanel", function(frame) TakePanel(frame) end)
	end

	ns:RegisterEvent("MODIFIER_STATE_CHANGED", function(_, key)
		if key == "LCTRL" or key == "RCTRL" then UpdateWheels() end
	end)
	suspended = GamepadUI()
	ns:RegisterEvent("INPUT_DEVICE_INTERFACE_TRANSITION", function()
		suspended = GamepadUI()
		for frame, data in pairs(registry) do
			data.held = nil
			if not suspended and frame:IsShown() then OnShow(frame) end
		end
		UpdateWheels()
	end)

	ns:RegisterCommand("reset", function() Mover:ResetAll() end, L.CMD_RESET)
	self.active = true
end

function Mover:ResetAll()
	-- protected windows cannot move in combat: all of it after the fight, not half now
	if InCombatLockdown() then
		return ns:RunOutOfCombat("mover-reset-all", function() Mover:ResetAll() end)
	end
	for frame in pairs(registry) do
		Reset(frame)
	end
	wipe(sessionPositions)
	wipe(settings.positions)
	ns:Print(L.MOVER_RESET)
end

-- Switching save mode keeps the current layout.
function Mover:SetSaveMode(mode)
	local from = Positions()
	settings.save = mode
	local to = Positions()
	if from ~= to then
		wipe(to)
		for k, v in pairs(from) do
			to[k] = v
		end
		if mode ~= "always" then
			wipe(settings.positions)
		end
	end
end
