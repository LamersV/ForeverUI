--[[
	ForeverUI - Dialogue: the footer and the keys (the API: Blizzard/Dialogue/Core.lua)

	A note at the left (D.SetNote; a disabled primary button's reason shows over it), the two
	buttons at the right with their key on them (D.SetButtons: Space, Esc) and the keys the window
	takes (D.HandleKey: Space, 1-9, Tab, Escape; D.SetChoices, D.SetCycle, D.SetBack). Window.lua's
	Build makes it (D.BuildFooter); D.Open clears it (D.ResetFooter).
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local UI = F.UI
local L = F.L
local D = F.Dialogue
local ui = D.ui

local GAP, FOOTER_H = D.GAP, D.FOOTER_H
-- a new page takes Space only after KEY_GUARD seconds: a key already down (a jump) does not
-- accept or complete the quest it opens on. The mouse is never held back.
local KEY_GUARD = 0.3
local LOCK_ICON = F.media .. "Hub\\Media\\lock" -- (the bags' painted padlock: a button's reason)

local footer, primaryButton, secondaryButton, noteCap, noteIcon, noteText
local keys = {}    -- choices, cycle, back, primary, secondary
local pageNote     -- {text, color, icon, key} set by the page (wins over a button's reason)
local openedAt = 0 -- when the page shown was opened (not rebuilt): Space waits KEY_GUARD after it

-- a small dark box with a key's name ("Space", "Esc", "Tab")
local CAP_LOOK = {
	normal = {"control", 1, "text", 0.18, "textMuted"},
	primary = {"primaryPressed", 1, "gold", 0.35, "gold"},
	disabled = {"control", 0.6, "text", 0.08, "textDisabled"},
}

local function KeyCap(parent)
	local cap = CreateFrame("Frame", nil, parent)
	cap:SetHeight(18)
	Skin.Box(cap, "card")
	cap.text = cap:CreateFontString(nil, "OVERLAY")
	cap.text:SetFontObject(T.font.KeyCap)
	cap.text:SetPoint("CENTER", 0, 0)
	return cap
end

local function PaintCap(cap, text, look)
	if text then
		cap.text:SetText(text)
		cap:SetWidth(math.max(18, math.ceil(cap.text:GetUnboundedStringWidth()) + 10))
	end
	local spec = CAP_LOOK[look] or CAP_LOOK.normal
	cap.fuiFill:SetVertexColor(T.RGBA(spec[1], spec[2]))
	cap.fuiRim:SetVertexColor(T.RGBA(spec[3], spec[4]))
	cap.text:SetTextColor(T.RGBA(spec[5]))
end

-- a footer button with its key cap at the left of the label
local function KeyButtonOnState(self, state)
	local disabled = state == "disabled"
	self.fuiLabel:SetTextColor(T.RGBA(disabled and "textDisabled" or (self.fuiLabelColor or "text")))
	self.fuiLabel:ClearAllPoints()
	self.fuiLabel:SetPoint("LEFT", self.cap, "RIGHT", 6, state == "pressed" and -1 or 0) -- (pressed: sinks)
	PaintCap(self.cap, nil, disabled and "disabled" or (self.fuiPrimary and "primary" or "normal"))
end

local function KeyButtonSetText(self, text)
	self.fuiLabel:SetText(text or "")
	local label = math.ceil(self.fuiLabel:GetUnboundedStringWidth())
	self:SetWidth(math.max(96, 12 + self.cap:GetWidth() + 6 + label + 16))
end

local function KeyButton(parent, style, key, onClick)
	local button = UI.Button(parent, {style = style, onClick = onClick, height = FOOTER_H})
	button.cap = KeyCap(button)
	button.cap:SetPoint("LEFT", 12, 0)
	PaintCap(button.cap, key, style == "primary" and "primary" or "normal")
	button.fuiOnState = KeyButtonOnState
	button.SetText = KeyButtonSetText
	button.SetLabel = KeyButtonSetText
	UI.Refresh(button)
	return button
end

-- the footer under the page (Window.lua's Build)
function D.BuildFooter(root)
	footer = CreateFrame("Frame", nil, root)
	footer:SetPoint("BOTTOMLEFT")
	footer:SetPoint("BOTTOMRIGHT")
	footer:SetHeight(FOOTER_H)
	primaryButton = KeyButton(footer, "primary", L.DLG_KEY_SPACE, function() D.Primary() end)
	primaryButton:SetPoint("RIGHT")
	secondaryButton = KeyButton(footer, "button", L.DLG_KEY_ESC, function() D.Secondary() end)
	secondaryButton:SetPoint("RIGHT", primaryButton, "LEFT", -T.space.sm, 0)
	noteCap = KeyCap(footer)
	noteIcon = footer:CreateTexture(nil, "ARTWORK")
	noteIcon:SetSize(13, 13)
	noteText = T.Text(footer, "Small")
	noteText:SetJustifyH("LEFT")
	noteCap:Hide()
	noteIcon:Hide()
	local line = Skin.Line(footer, "line")
	line:SetPoint("TOPLEFT", 0, GAP)
	line:SetPoint("TOPRIGHT", 0, GAP)
	return footer
end


local shownNote -- the note on screen: a key of its parts (nothing redone when unchanged)

local function ShowNote(note, rightOf)
	local mark = note and table.concat({tostring(note[1]), tostring(note[2]), tostring(note[3]),
		tostring(note[4]), tostring(rightOf)}, "\1")
	if mark == shownNote then return end
	shownNote = mark
	noteText:ClearAllPoints()
	noteCap:ClearAllPoints()
	noteIcon:ClearAllPoints()
	if not note then
		noteCap:Hide()
		noteIcon:Hide()
		noteText:SetText("")
		return
	end
	local text, color, icon, key, lock = note[1], note[2], note[3], note[4], note[5]
	local anchor, point, x = footer, "LEFT", 2
	noteCap:SetShown(key ~= nil)
	if key then
		PaintCap(noteCap, key, "normal")
		noteCap:SetPoint("LEFT", footer, "LEFT", 2, 0)
		anchor, point, x = noteCap, "RIGHT", 6
	end
	noteIcon:SetShown(icon ~= nil)
	if icon then
		noteIcon:SetTexture(icon)
		noteIcon:SetDesaturated(lock and true or false)
		if lock then noteIcon:SetVertexColor(D.RGB(color or "textMuted")) else noteIcon:SetVertexColor(1, 1, 1, 1) end
		noteIcon:SetPoint("LEFT", anchor, point, x, 0)
		anchor, point, x = noteIcon, "RIGHT", 5
	end
	noteText:SetPoint("LEFT", anchor, point, x, 0)
	noteText:SetPoint("RIGHT", rightOf or footer, rightOf and "LEFT" or "RIGHT", -T.space.sm, 0)
	noteText:SetTextColor(D.RGB(color or "textMuted"))
	noteText:SetText(text)
end

-- the reason the primary button is off, else the page's note (kept: back when the reason goes)
local function RefreshNote(rightOf)
	local note = pageNote
	local spec = keys.primary
	if spec and spec.enabled == false and spec.reason then
		note = {spec.reason, "warning", LOCK_ICON, nil, true}
	end
	ShowNote(note, rightOf)
end

local function Paint(button, spec)
	if not spec then button:Hide(); return end
	button:Show()
	local remaining = spec.lockUntil and math.ceil(spec.lockUntil - GetTime())
	if remaining and remaining > 0 then
		button:SetText(("%s (%d)"):format(spec.text, remaining))
		button:SetEnabled(false)
	else
		button:SetText(spec.text)
		button:SetEnabled(spec.enabled ~= false)
	end
	button.fuiTooltip = nil -- (AttachTooltip(nil) keeps the last page's tip)
	local tip = spec.tip
	if not tip and spec.enabled == false then tip = spec.reason end
	UI.AttachTooltip(button, tip)
end

local ticker
local function Repaint()
	Paint(primaryButton, keys.primary)
	Paint(secondaryButton, keys.secondary)
	-- right-aligned: the secondary takes the primary's place when there is none
	secondaryButton:ClearAllPoints()
	if keys.primary then
		secondaryButton:SetPoint("RIGHT", primaryButton, "LEFT", -T.space.sm, 0)
	else
		secondaryButton:SetPoint("RIGHT")
	end
	RefreshNote((keys.secondary and secondaryButton) or (keys.primary and primaryButton) or nil)
	local locked = keys.primary and keys.primary.lockUntil and keys.primary.lockUntil > GetTime()
	if locked and not ticker then
		ticker = C_Timer.NewTicker(0.25, function()
			Repaint()
		end)
	elseif not locked and ticker then
		ticker:Cancel()
		ticker = nil
	end
end

function D.SetButtons(primary, secondary)
	if primary and primary.lock and primary.lock > 0 then primary.lockUntil = GetTime() + primary.lock end
	keys.primary, keys.secondary = primary, secondary
	Repaint()
end

-- repaint after a page changed a button's spec (enabled, text, reason)
function D.RefreshButtons()
	Repaint()
end

function D.SetNote(text, color, icon, key)
	pageNote = text and {text, color, icon, key} or nil
	if footer then Repaint() end
end

local function Usable(spec)
	return spec and spec.enabled ~= false and not (spec.lockUntil and spec.lockUntil > GetTime())
end

function D.Primary()
	local spec = keys.primary
	if Usable(spec) and spec.onClick then F.Call(spec.onClick) end
end

function D.Secondary()
	local spec = keys.secondary
	if Usable(spec) and spec.onClick then F.Call(spec.onClick) end
end

function D.SetChoices(list) keys.choices = list end
function D.SetCycle(fn) keys.cycle = fn end
function D.SetBack(fn) keys.back = fn end

-- Space on a long page: down a page first, the action once the end is seen
local function ScrollFirst()
	local area = ui.area
	local range = area:GetVerticalScrollRange() or 0
	local at = area:GetVerticalScroll() or 0
	if range > 2 and at < range - 2 then
		area:SetVerticalScroll(math.min(range, at + area:GetHeight() - 30))
		return true
	end
end

function D.HandleKey(key)
	if IsModifierKeyDown() then return false end
	if key == "ESCAPE" then
		if keys.back then F.Call(keys.back) else D.Close() end
		return true
	elseif key == "SPACE" then
		if not keys.primary then return false end
		if GetTime() - openedAt < KEY_GUARD then return true end -- (taken: no jump either)
		if not ScrollFirst() then D.Primary() end
		return true
	elseif key == "TAB" and keys.cycle then
		F.Call(keys.cycle)
		return true
	end
	local n = tonumber(key:match("^NUMPAD(%d)$") or key:match("^(%d)$"))
	local fn = n and keys.choices and keys.choices[n]
	if fn then
		F.Call(fn)
		return true
	end
	return false
end

-- a new page (D.Open): its keys and note cleared, the buttons' countdown stopped; keep: the same
-- page built again (Space is not held back again)
function D.ResetFooter(keep)
	if not keep then openedAt = GetTime() end
	wipe(keys)
	if ticker then ticker:Cancel(); ticker = nil end
	pageNote = nil
	ShowNote(nil)
end

-- the window hid: the buttons' countdown stops
function D.StopTicker()
	if ticker then ticker:Cancel(); ticker = nil end
end
