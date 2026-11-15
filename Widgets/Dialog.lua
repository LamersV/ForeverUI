--[[
	ForeverUI - dialog

	UI.Confirm(opts)    a question with two buttons over a dimmed screen
		opts.title (optional), opts.text
		opts.accept (text of the main button, default OKAY), opts.cancel (default CANCEL;
		false: no cancel button), opts.onAccept(), opts.onCancel()
		opts.input = true: a text field (opts.value, opts.placeholder, opts.maxLetters (255; 0: no
		limit), opts.select: its text comes selected, ready for Ctrl+C); onAccept(text)
		opts.danger = true: the main button says so in red (deleting something)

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

local WIDTH = 360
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

	overlay.accept = UI.Button(box, {style = "primary", width = 120, onClick = function() overlay:Finish(true) end})
	overlay.cancel = UI.Button(box, {width = 120, onClick = function() overlay:Finish(false) end})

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

-- Closes the open dialog (as cancelled), if any.
function UI.CloseConfirm()
	if dialog and dialog:IsShown() then dialog:Hide() end
end

function UI.Confirm(opts)
	opts = opts or {}
	dialog = dialog or Build()
	if dialog.opts then dialog:Finish(false) end
	dialog.opts = opts

	local y = T.space.lg
	dialog.title:SetShown(opts.title ~= nil)
	if opts.title then
		dialog.title:SetText(opts.title)
		y = y + 20 + T.space.sm
	end
	dialog.text:ClearAllPoints()
	dialog.text:SetPoint("TOPLEFT", T.space.lg, -y)
	dialog.text:SetText(opts.text or "")
	y = y + math.ceil(dialog.text:GetStringHeight()) + T.space.md

	dialog.input:SetShown(opts.input and true or false)
	if opts.input then
		dialog.input:ClearAllPoints()
		dialog.input:SetPoint("TOPLEFT", T.space.lg, -y)
		dialog.input:SetMaxLetters(opts.maxLetters or 255)
		dialog.input:SetValue(opts.value or "", true)
		dialog.input:SetPlaceholder(opts.placeholder)
		y = y + T.size.control + T.space.md
	end

	dialog.accept:SetText(opts.accept or OKAY)
	dialog.accept.fuiLabelColor = opts.danger and "danger" or "title"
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
	dialog.box:SetHeight(y + T.size.control + T.space.lg)

	dialog:Show()
	if opts.input then
		dialog.input:SetFocus()
		if opts.select then dialog.input:HighlightText() end
	end
	T.Play("open")
	return dialog
end
