--[[
	ForeverUI - EditMode: the game's Edit Mode windows in our look (see Blizzard/Core.lua for the rules)

	  * the Edit Mode window (EditModeManagerFrame): our dark body with the thin gold rim (the
	    game's translucent border faded), the title in our font and colour, our close box; the
	    layout dropdown, every check box (grid, snap, advanced options and each frame's switch)
	    and the Revert / Save buttons in our boxes (Save the main one, greyed while the game
	    disables it); the frames' list on our dark card (its nine-slice faded) with our scroll
	    bar, its section titles and labels in our fonts
	  * the options of one of the game's frames (EditModeSystemSettingsDialog): the same body,
	    title and close box; its check boxes, dropdowns and buttons (made from pools as each
	    frame is selected) dressed after each UpdateSettings / UpdateButtons /
	    UpdateExtraButtons
	  * the layout dialogs (new / rename, import, unsaved changes): body, buttons, name boxes;
	    their "Title" is the message (fixed size dialogs): our body font at the game's size
	The grid slider (MinimalSliderWithSteppersTemplate) and the help button stay the game's.
	ForeverUI's own boxes in Edit Mode keep the game's selection look on purpose
	(Layout/EditMode.lua).

	What this client's code is (Blizzard_EditMode, loaded with the interface; Shared/
	EditModeManager.xml, EditModeDialogs.xml, EditModeTemplates.xml):
	  * EditModeManagerFrame (ResizeLayoutFrame, fixed width 510, DIALOG): Title, LayoutLabel,
	    Border (DialogBorderTranslucentTemplate, ignoreInLayout), Tutorial, CloseButton,
	    LayoutDropdown (WowStyle1DropdownTemplate), ShowGridCheckButton / EnableSnapCheckButton /
	    EnableAdvancedOptionsCheckButton (EditModeCheckButtonTemplate: .Button a CheckButton with
	    the UI-CheckBox art, .Label), GridSpacingSlider, AccountSettings (VerticalLayoutFrame:
	    SettingsContainer, a ScrollFrame with BorderArt and the frames' check boxes moved into
	    BasicOptionsContainer or AdvancedOptionsContainer's FramesContainer / CombatContainer /
	    MiscContainer, each under a title frame; Expander with Divider and Label),
	    SaveChangesButton and RevertAllChangesButton (UIPanelButtonTemplate; SetEnabled)
	  * EditModeSystemSettingsDialog (ResizeLayoutFrame, level 200): Title, Border, CloseButton,
	    Settings (a pool per kind: EditModeSettingDropdownTemplate (.Dropdown, .Label),
	    EditModeSettingSliderTemplate, EditModeSettingCheckboxTemplate (.Button, .Label)),
	    Buttons (RevertChangesButton and a pool of extra buttons)

	Taint: as every skin, only looks: our textures are made on the game's frames (kept in
	Kit.parts), art is faded with alpha 0, fonts are set; hooks are hooksecurefunc only (the
	dialog's Update*, Kit's: the buttons' Enable / Disable / SetEnabled) and HookScript (the
	windows' OnShow, the frames list's OnShow / OnHide: our card shows with it). These windows size themselves from their children (ResizeLayoutFrame):
	nothing of ours is made a child of them (our bodies sit beside them: Kit.Body's outside; the
	list's card is a child of AccountSettings, a layout that only counts children with a
	layoutIndex), and no size or anchor of theirs is changed.
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local Kit = F.SkinKit
local IsFrame = F.IsFrame

F.AddStrings({
	OPT_SKIN_EDITMODE = "Edit Mode windows in ForeverUI's look",
	OPT_SKIN_EDITMODE_TIP = "The Edit Mode window and the options of the game's frames like ForeverUI's windows: dark body, our check boxes, dropdowns, buttons and scroll bar. The boxes over the frames stay the game's.",
}, {
	OPT_SKIN_EDITMODE = "Janelas do Modo de Edição no visual do ForeverUI",
	OPT_SKIN_EDITMODE_TIP = "A janela do Modo de Edição e as opções dos quadros do jogo como as janelas do ForeverUI: fundo escuro, nossas caixas de marcar, listas, botões e barra de rolagem. As caixas sobre os quadros continuam as do jogo.",
})

local EditMode = {}
-- the windows already dressed (not Kit.parts: Kit.Body keeps each window's body there, and a
-- mark of ours in it would stop the body from being made)
local dressed = setmetatable({}, {__mode = "k"})

local TITLE_H = 38 -- the options dialog's line under its title (15 down; its settings 12 under it)
-- (the Edit Mode window gets no line: its "Layout:" label starts right under the title)
local DEPTH = 6 -- how deep the walk through a window's children goes

-- A row the game builds: a check box (.Button, a CheckButton), a dropdown (.Dropdown), a label.
local function DressRow(frame)
	local button = frame.Button
	if IsFrame(button) and button:IsObjectType("CheckButton") then F.Call(Kit.Check, button) end
	if IsFrame(frame.Dropdown) then F.Call(Kit.Dropdown, frame.Dropdown) end
	if IsFrame(frame.Label) and frame.Label:IsObjectType("FontString") then
		Kit.Font(frame.Label, "Body", "text")
	end
end

-- A UIPanelButtonTemplate button (Left / Middle / Right art).
local function IsPanelButton(frame)
	return frame:IsObjectType("Button") and frame.Left and frame.Middle and frame.Right
end

-- Every row and panel button under frame (its children, theirs...).
local function Walk(frame, depth)
	if depth > DEPTH or not IsFrame(frame) then return end
	for _, child in ipairs({frame:GetChildren()}) do
		if IsPanelButton(child) then
			F.Call(Kit.StyledButton, child, "button")
		elseif child:IsObjectType("EditBox") and child.Left and child.Middle and child.Right then
			F.Call(Kit.InputBox, child) -- (InputBoxTemplate: a layout's name, an import code)
		else
			DressRow(child)
		end
		Walk(child, depth + 1)
	end
end

-- The usual dress of the Edit Mode's windows: body beside it, border faded, title, close box.
-- message: the window's "Title" is its message (the layout dialogs: GameFontHighlight in a
-- fixed size dialog), kept at its size in our body font, light: a title font wrapped it into
-- more lines, over the buttons.
local function DressWindow(window, titleH, message)
	Kit.Body(window, titleH, true)
	Kit.Fade(window.Border)
	if IsFrame(window.Title) then
		if message then
			Kit.Font(window.Title, "Body", "text", true)
		else
			Kit.Font(window.Title, "Title", "title")
		end
		Kit.Shadowed(window.Title)
	end
	if IsFrame(window.CloseButton) then Kit.TitleButton(window.CloseButton, Kit.TITLE_RIGHT, "close") end
end


--[[ The Edit Mode window ]]--

local function DressList(manager)
	local settings = manager.AccountSettings
	local container = IsFrame(settings) and settings.SettingsContainer
	if not IsFrame(container) then return end
	-- our card where the game's nine-slice was (a child of AccountSettings: see the header)
	local border = container.BorderArt
	if IsFrame(border) and not Kit.parts[border] then
		Kit.Fade(border)
		local card = CreateFrame("Frame", nil, settings)
		card:SetPoint("TOPLEFT", container, "TOPLEFT", -T.space.sm, T.space.sm)
		card:SetPoint("BOTTOMRIGHT", container, "BOTTOMRIGHT", T.space.sm, -T.space.sm)
		card:SetFrameLevel(math.max(settings:GetFrameLevel(), container:GetFrameLevel() - 1))
		Skin.Box(card, "card")
		-- shown with the list ("Collapse options" hides it; a hidden list keeps a stale size)
		card:SetShown(container:IsShown())
		container:HookScript("OnShow", function() card:Show() end)
		container:HookScript("OnHide", function() card:Hide() end)
		Kit.parts[border] = card
	end
	if IsFrame(container.ScrollBar) then F.Call(Kit.ScrollBar, container.ScrollBar) end
	local child = container.ScrollChild
	local advanced = IsFrame(child) and child.AdvancedOptionsContainer
	if IsFrame(advanced) then
		for _, key in ipairs({"FramesTitle", "CombatTitle", "MiscTitle"}) do
			local holder = advanced[key]
			if IsFrame(holder) and IsFrame(holder.Title) then Kit.Font(holder.Title, "Heading", "title") end
		end
	end
	Walk(container, 1)
	local expander = settings.Expander
	if IsFrame(expander) then
		Kit.Fade(expander.Divider)
		if IsFrame(expander.Label) then Kit.Font(expander.Label, "Body", "textMuted") end
	end
end

local function DressManager()
	local manager = _G.EditModeManagerFrame
	if not IsFrame(manager) or dressed[manager] then return end
	dressed[manager] = true
	DressWindow(manager, nil)
	if IsFrame(manager.LayoutLabel) then Kit.Font(manager.LayoutLabel, "Small", "title") end
	F.Call(Kit.Dropdown, manager.LayoutDropdown)
	for _, key in ipairs({"ShowGridCheckButton", "EnableSnapCheckButton", "EnableAdvancedOptionsCheckButton"}) do
		if IsFrame(manager[key]) then DressRow(manager[key]) end
	end
	if IsFrame(manager.GridSpacingSlider) and IsFrame(manager.GridSpacingSlider.Label) then
		Kit.Font(manager.GridSpacingSlider.Label, "Body", "text")
	end
	F.Call(Kit.StyledButton, manager.SaveChangesButton, "primary")
	F.Call(Kit.StyledButton, manager.RevertAllChangesButton, "button")
	F.Call(DressList, manager)
	-- the basic / advanced lists swap their check boxes around: again at each opening
	manager:HookScript("OnShow", function() F.Call(DressList, manager) end)
end


--[[ The options of one of the game's frames ]]--

local function DressDialogParts(dialog)
	Walk(dialog.Settings, 1)
	Walk(dialog.Buttons, 1)
end

local function DressSettingsDialog()
	local dialog = _G.EditModeSystemSettingsDialog
	if not IsFrame(dialog) or dressed[dialog] then return end
	dressed[dialog] = true
	DressWindow(dialog, TITLE_H)
	DressDialogParts(dialog)
	local function Again() F.Call(DressDialogParts, dialog) end
	for _, method in ipairs({"UpdateSettings", "UpdateButtons", "UpdateExtraButtons"}) do
		if type(dialog[method]) == "function" then hooksecurefunc(dialog, method, Again) end
	end
end

-- The layout dialogs: body, title, buttons, check boxes.
local function DressSmallDialog(name)
	local dialog = _G[name]
	if not IsFrame(dialog) or dressed[dialog] then return end
	dressed[dialog] = true
	DressWindow(dialog, nil, true)
	Walk(dialog, 1)
end


--[[ Setup ]]--

local function Setup()
	F.Call(DressManager)
	F.Call(DressSettingsDialog)
	for _, name in ipairs({"EditModeLayoutDialog", "EditModeImportLayoutDialog", "EditModeImportLayoutLinkDialog",
		"EditModeUnsavedChangesDialog"}) do
		F.Call(DressSmallDialog, name)
	end
end

function EditMode.Apply()
	Kit.WhenLoaded("Blizzard_EditMode", function()
		if Kit.MustWait(_G.EditModeManagerFrame) then
			Kit.OutOfCombat(Setup)
		else
			Setup()
		end
	end)
end

F.Skins:Register("editmode", EditMode)
