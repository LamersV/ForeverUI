--[[
	ForeverUI - Popups: the game's dialogs in our look (see Blizzard/Core.lua for the rules)

	The StaticPopup dialogs (every question the game asks: confirm, delete an item, release the
	spirit, accept a resurrection, the logout countdown...) as our dialog box: dark body, thin
	gold rim and soft shadow (the diamond border and its dark background go); the first button
	our main button (gold), the others our raised box (soft gold rim, strong under the mouse);
	the close button as our close box; the text field, the dropdown and the item as ours; the
	line above the extra button in our soft gold. The texts keep the game's fonts (they follow
	the game's text size option: UserScaledFont*), the alert icon, the progress bar, the pulse
	of a button and everything the dialogs do stay the game's.

	What this client's code is (Blizzard_StaticPopup_Game, GameDialog.xml / .lua, Mainline
	overrides; loaded for Camelot):
	  * StaticPopup1..4 (StaticPopupTemplate < StaticPopupBaseTemplate < DefaultDialogPanelTemplate,
	    ResizeLayoutFrame; toplevel, sized by its contents on each show): BG (a frame at the
	    dialog's level: Top = "UI-DiamondDialogBox-Border", Bottom = "UI-DialogBox-Background-Dark",
	    set once in OnLoad), CloseButton (UIPanelCloseButton, TOPRIGHT -3, -3; its textures set
	    again by SetCloseButtonToMinimize / ToHide: the alpha holds), Text / ConfirmText /
	    SubText and AlertIcon (regions of the dialog itself, ARTWORK), Separator (a white colour
	    texture at 20%), ButtonContainer.Button1..4 and ExtraButton (StaticPopupButtonTemplate:
	    UI-DialogBox-Button-Up / Down / Disabled / Highlight, set once in the template; Flash
	    and PulseAnim), EditBox (TooltipBackdropTemplate: a NineSlice), Dropdown
	    (WowStyle1DropdownTemplate), MoneyInputFrame, ItemFrame (NameFrame, Item: an
	    ItemButton), ProgressBarBorder / Fill, CoverFrame (strata HIGH), DarkOverlay, Spinner
	  * the dialog's own texts are regions of the dialog: our body (a frame of ours) sits one
	    level under it, so the texts draw over it

	Taint: as every skin, only looks (textures of ours on the game's frames, kept in Kit.parts;
	the separator's colour); our body's own OnShow takes its level again. The dialogs are not
	protected: they are dressed at login, in combat too.
--]]

local _, F = ...
local T = F.Theme
local Kit = F.SkinKit
local IsFrame, Fade, Sliced = Kit.IsFrame, Kit.Fade, Kit.Sliced

F.AddStrings({
	OPT_SKIN_POPUPS = "Game dialogs in ForeverUI's look",
	OPT_SKIN_POPUPS_TIP = "The game's questions (confirm, delete an item, release the spirit, resurrection, logout countdown...) like ForeverUI's dialogs: dark body, thin gold rim, our buttons.",
}, {
	OPT_SKIN_POPUPS = "Diálogos do jogo no visual do ForeverUI",
	OPT_SKIN_POPUPS_TIP = "As perguntas do jogo (confirmar, destruir item, liberar espírito, ressurreição, contagem para sair...) como os diálogos do ForeverUI: fundo escuro, filete dourado fino, nossos botões.",
})

local Popups = {}
local parts = Kit.parts
local dressed = false

local MAX_POPUPS = 10 -- StaticPopup1.. while one exists (the game makes 4)

-- our body one level under its dialog (the dialog's texts are its own regions)
local function BodyUnder(body)
	local dialog = body:GetParent()
	if dialog then body:SetFrameLevel(math.max(0, dialog:GetFrameLevel() - 1)) end
end

-- A dialog button (four state textures) in our box; primary: our main button.
local function DressButton(button, primary)
	if not IsFrame(button) or parts[button] then return end
	Fade(button:GetNormalTexture())
	Fade(button:GetPushedTexture())
	Fade(button:GetDisabledTexture())
	Fade(button:GetHighlightTexture())
	parts[button] = primary and Kit.ButtonBox(button, "primary", "rim") or Kit.ButtonBox(button)
end

-- The text field (TooltipBackdropTemplate): its nine-slice faded, our input box.
local function DressEditBox(box)
	if not IsFrame(box) or parts[box] then return end
	Fade(box.NineSlice)
	local fill = Sliced(box, "fill", "BACKGROUND", -8, "control")
	fill:SetAllPoints(box)
	Sliced(box, "rim", "BORDER", -8, "edge"):SetAllPoints(fill)
	parts[box] = fill
end

local function DressMoney(frame)
	if not IsFrame(frame) then return end
	local name = frame.GetName and frame:GetName()
	for _, key in ipairs({"Gold", "Silver", "Copper"}) do
		local box = frame[key:lower()] or (name and _G[name .. key])
		F.Call(Kit.InputBox, box)
	end
end

local function DressItem(frame)
	if not IsFrame(frame) then return end
	Fade(frame.NameFrame)
	if IsFrame(frame.Item) then F.Call(Kit.ItemButton, frame.Item) end
end

local function DressPopup(popup)
	if not IsFrame(popup) or parts[popup] then return end
	if not (IsFrame(popup.BG) and IsFrame(popup.ButtonContainer)) then return end -- (not the frame we know)
	Fade(popup.BG)
	Fade(popup.NineSlice) -- (DefaultDialogPanelTemplate has none here; another flavour's may)
	local body = Kit.Body(popup)
	BodyUnder(body)
	body:SetScript("OnShow", BodyUnder)

	local container = popup.ButtonContainer
	for index = 1, 4 do F.Call(DressButton, container["Button" .. index], index == 1) end
	F.Call(DressButton, popup.ExtraButton)
	F.Call(Kit.TitleButton, popup.CloseButton, Kit.TITLE_RIGHT, "close")
	F.Call(DressEditBox, popup.EditBox)
	F.Call(Kit.Dropdown, popup.Dropdown)
	F.Call(DressMoney, popup.MoneyInputFrame)
	F.Call(DressItem, popup.ItemFrame)
	local separator = popup.Separator
	if IsFrame(separator) and separator:IsObjectType("Texture") then
		separator:SetColorTexture(T.RGBA("rimSoft"))
	end
end

local function Setup()
	if dressed then return end
	dressed = true
	for index = 1, MAX_POPUPS do
		local popup = _G["StaticPopup" .. index]
		if not IsFrame(popup) then break end
		F.Call(DressPopup, popup)
	end
end

function Popups.Apply()
	Kit.WhenLoaded("Blizzard_StaticPopup_Game", Setup)
end

F.Skins:Register("popups", Popups)
