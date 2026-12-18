--[[
	ForeverUI - dialog

	UI.Confirm(opts)    a question with two buttons over a dimmed screen
		opts.title (optional), opts.text
		opts.accept (text of the main button, default OKAY), opts.cancel (default CANCEL;
		false: no cancel button), opts.onAccept(), opts.onCancel()
		opts.input = true: a text field (opts.value, opts.placeholder, opts.maxLetters (255; 0: no
		limit), opts.select: its text comes selected, ready for Ctrl+C); onAccept(text)
		opts.danger = true: the main button says so in red (the "danger" style: deleting something)
		opts.medallion: our medallion in the box's corner with this painted icon (what the
		question is about: a map marker), the texts right of it
		opts.owner: who asks (any value, "settings" for the options window): UI.CloseConfirm(owner)
		closes only a dialog of that owner, never another part's question

	UI.CloseConfirm(owner)   the open dialog cancelled when owner asked it (no owner: whichever is open)

	UI.CopyText(text, question)   text in a field, selected, for Ctrl+C (question: L.WIN_COPY_Q);
	                              one button (OKAY)

	Our own frame, not the game's StaticPopup: those hang the client in the gamepad
	interface, and their slots are shared with every other addon. It cannot run protected
	actions (an action the game reserves to its own buttons).

	Escape cancels; Enter in the text field accepts. One dialog at a time: a new one replaces
	the open one (which counts as cancelled).
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local UI = F.UI

local WIDTH = T.size.dialog
local BUTTON_WIDTH = 120
local dialog

local function Build()
	local overlay = CreateFrame("Frame", "ForeverUIDialog", UIParent)
	overlay:SetAllPoints()
	overlay:SetFrameStrata("FULLSCREEN_DIALOG")
	overlay:EnableMouse(true) -- (the dim layer takes the clicks around the box)
	overlay:Hide()
	local dim = overlay:CreateTexture(nil, "BACKGROUND")
	dim:SetAllPoints()
	dim:SetColorTexture(T.RGBA("overlay"))

	local box = CreateFrame("Frame", nil, overlay)
	box:SetWidth(WIDTH)
	box:SetPoint("CENTER", 0, 80)
	box:EnableMouse(true)
	Skin.Window(box)
	overlay.box = box

	local title = UI.Label(box, nil, "Title")
	title:SetPoint("TOPLEFT", T.space.lg, -T.space.lg)
	title:SetPoint("RIGHT", -T.space.lg, 0)
	overlay.title = title

	local text = UI.Label(box, nil, "Body")
	text:SetWordWrap(true)
	text:SetJustifyH("LEFT")
	text:SetWidth(WIDTH - T.space.lg * 2)
	overlay.text = text

	local input = UI.Input(box, {width = WIDTH - T.space.lg * 2})
	input:SetScript("OnEnterPressed", function() overlay.accept:Click() end)
	overlay.input = input

	overlay.accept = UI.Button(box, {style = "primary", width = BUTTON_WIDTH, onClick = function() overlay:Finish(true) end})
	overlay.cancel = UI.Button(box, {width = BUTTON_WIDTH, onClick = function() overlay:Finish(false) end})

	function overlay:Finish(accepted)
		local opts = self.opts
		self.opts = nil
		self:Hide()
		if not opts then return end
		if accepted and opts.onAccept then
			F.Call(opts.onAccept, opts.input and self.input:GetText() or nil)
		elseif not accepted and opts.onCancel then
			F.Call(opts.onCancel)
		end
	end

	-- Escape: the game closes the frames listed in UISpecialFrames (no keyboard capture of our
	-- own: SetPropagateKeyboardInput is blocked in combat). Hidden any way = cancelled.
	-- While the dialog is up, our other windows (ForeverUI*, ForeverHub*, ForeverGroups*) leave
	-- that list, so Escape closes only it.
	tinsert(UISpecialFrames, "ForeverUIDialog")
	local stepped = {}
	overlay:SetScript("OnShow", function()
		for index = #UISpecialFrames, 1, -1 do
			local name = UISpecialFrames[index]
			if name ~= "ForeverUIDialog" and type(name) == "string" and (name:find("^ForeverUI") or name:find("^ForeverHub") or name:find("^ForeverGroups")) and _G[name] and _G[name]:IsShown() then
				table.remove(UISpecialFrames, index)
				stepped[#stepped + 1] = name
			end
		end
	end)
	-- They come back on the next frame: Escape's CloseSpecialWindows walks that list while it hides
	-- this dialog, and names put back during the walk were reached and closed by it too. (A
	-- dialog opened again before then keeps them out.)
	local function StepBack()
		if overlay:IsShown() then return end
		for _, name in ipairs(stepped) do tinsert(UISpecialFrames, name) end
		wipe(stepped)
	end
	overlay:SetScript("OnHide", function(self)
		F:NextFrame("dialog-escape", StepBack)
		if self.opts then self:Finish(false) end
	end)
	return overlay
end

-- Closes the open dialog (as cancelled), if any; with owner, only a dialog asked with that
-- opts.owner (a part never closes another part's question).
function UI.CloseConfirm(owner)
	if not (dialog and dialog:IsShown()) then return end
	if owner ~= nil and not (dialog.opts and dialog.opts.owner == owner) then return end
	dialog:Hide()
end

function UI.Confirm(opts)
	opts = opts or {}
	dialog = dialog or Build()
	if dialog.opts then dialog:Finish(false) end
	dialog.opts = opts

	-- the medallion in the corner: the texts start right of it
	local left = T.space.lg
	if opts.medallion then
		UI.Medallion(dialog.box, opts.medallion)
		left = UI.MedallionSize() + T.space.lg
	end
	if dialog.box.fuiMedallion then dialog.box.fuiMedallion.holder:SetShown(opts.medallion ~= nil) end
	local width = WIDTH - left - T.space.lg

	local y = T.space.lg
	dialog.title:SetShown(opts.title ~= nil)
	dialog.title:ClearAllPoints()
	dialog.title:SetPoint("TOPLEFT", left, -y)
	dialog.title:SetPoint("RIGHT", -T.space.lg, 0)
	if opts.title then
		dialog.title:SetText(opts.title)
		y = y + T.size.textLine + T.space.sm
	end
	dialog.text:ClearAllPoints()
	dialog.text:SetPoint("TOPLEFT", left, -y)
	dialog.text:SetWidth(width)
	dialog.text:SetText(opts.text or "")
	y = y + math.ceil(dialog.text:GetStringHeight()) + T.space.md

	dialog.input:SetShown(opts.input and true or false)
	if opts.input then
		dialog.input:ClearAllPoints()
		dialog.input:SetPoint("TOPLEFT", left, -y)
		dialog.input:SetWidth(width)
		dialog.input:SetMaxLetters(opts.maxLetters or 255)
		dialog.input:SetValue(opts.value or "", true)
		dialog.input:SetPlaceholder(opts.placeholder)
		y = y + T.size.control + T.space.md
	end

	dialog.accept:SetText(opts.accept or OKAY)
	-- danger: the dark red button (white text on it); else the window's gold main button
	Skin.SetStyle(dialog.accept, opts.danger and "danger" or "primary")
	dialog.accept.fuiLabelColor = opts.danger and "text" or "title"
	UI.Refresh(dialog.accept)
	dialog.accept:ClearAllPoints()
	dialog.cancel:ClearAllPoints()
	y = y + T.space.xs
	if opts.cancel == false then
		dialog.cancel:Hide()
		dialog.accept:SetPoint("TOP", dialog.box, "TOP", 0, -y)
	else
		dialog.cancel:Show()
		dialog.cancel:SetText(opts.cancel or CANCEL)
		dialog.accept:SetPoint("TOPRIGHT", dialog.box, "TOP", -T.space.xs, -y)
		dialog.cancel:SetPoint("TOPLEFT", dialog.box, "TOP", T.space.xs, -y)
	end
	dialog.box:SetHeight(math.max(y + T.size.control + T.space.lg, opts.medallion and UI.MedallionSize() + T.space.lg or 0))

	dialog:Show()
	if opts.input then
		dialog.input:SetFocus()
		if opts.select then dialog.input:HighlightText() end
	end
	T.Play("open")
	return dialog
end

-- a text to copy (a name, a link of the message of the day): selected in the field
function UI.CopyText(text, question)
	return UI.Confirm({text = question, input = true, value = text, select = true, maxLetters = 0,
		accept = OKAY, cancel = false})
end
