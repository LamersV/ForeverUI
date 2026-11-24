--[[
	ForeverUI - GameMenu: the game menu (Esc) in our look (see Blizzard/Core.lua for the rules)

	One window like ours (Blizzard/Window.lua): dark body, thin gold rim, the title in our font
	inside the body with a line under it (the diamond-metal header plate and the dialog border
	go); every button in our raised box (soft gold rim, strong under the mouse). The buttons'
	texts, what they do and the layout stay the game's.

	What this client's code is (Blizzard_GameMenu, Shared/GameMenuFrame.xml / .lua, on
	MainMenuFrameTemplate of Blizzard_SharedXML, Mainline/Frame/MainMenuFrameTemplates.xml and
	Shared/Frame/MainMenuFrameTemplates.lua):
	  * GameMenuFrame (VerticalLayoutFrame, 260 wide, padding 48 top / 34 bottom / 28 sides,
	    strata DIALOG): Border (DialogBorderTemplate: a nine-slice frame at the menu's level,
	    its Bg inside), Header (DialogHeaderTemplate, TOP 0, +11: LeftBG / RightBG / CenterBG
	    atlases, Text at TOP -13; its width follows the text, the text is never anchored again)
	  * the buttons come from a pool (buttonPool, GameMenuFrameButtonTemplate <
	    BigRedThreeSliceButtonTemplate, 200 x 36): Left / Center / Right set again with SetAtlas
	    on each state (UpdateButton: the alpha holds), the highlight atlas set once (InitButton).
	    InitButtons (OnShow, and OnEvent on a store or trial change) releases them all and
	    acquires them again: a new button only when the menu has more than before

	Taint: as every skin, only looks; hooksecurefunc on the menu's InitButtons (the game's runs
	first, untouched) to dress a button the pool has just made; the header's text anchored again
	(a font string, looks only). The menu is not protected: it is dressed in combat too.
--]]

local _, F = ...
local Kit = F.SkinKit
local IsFrame, Fade = Kit.IsFrame, Kit.Fade

F.AddStrings({
	OPT_SKIN_GAMEMENU = "Game menu (Esc) in ForeverUI's look",
	OPT_SKIN_GAMEMENU_TIP = "The game menu like ForeverUI's windows: dark body, thin gold rim, the title in our font and each button in our box.",
}, {
	OPT_SKIN_GAMEMENU = "Menu do jogo (Esc) no visual do ForeverUI",
	OPT_SKIN_GAMEMENU_TIP = "O menu do jogo como as janelas do ForeverUI: fundo escuro, filete dourado fino, o título na nossa fonte e cada botão na nossa caixa.",
})

local GameMenu = {}
local parts = Kit.parts
local dressed = false

local TITLE_H = 32 -- our title band (the first button starts 48 down)
local BUTTON_GAP = F.Theme.space.xs -- our box inside each 36-high button, top and bottom

-- A pool button (BigRedThreeSliceButtonTemplate) in our box.
local function DressButton(button)
	if parts[button] or not (IsFrame(button) and button:IsObjectType("Button")) then return end
	if not (IsFrame(button.Left) and IsFrame(button.Center) and IsFrame(button.Right)) then return end
	Fade(button.Left)
	Fade(button.Center)
	Fade(button.Right)
	Fade(button:GetHighlightTexture())
	-- the buttons touch (36 high, no spacing): our box BUTTON_GAP shorter at the top and the
	-- bottom leaves a gap between two (the rims drew one thick line otherwise)
	local fill = Kit.ButtonBox(button)
	fill:ClearAllPoints()
	fill:SetPoint("TOPLEFT", button, "TOPLEFT", 0, -BUTTON_GAP)
	fill:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 0, BUTTON_GAP)
	parts[button] = fill
end

-- every button the menu has (the pool's frames are the menu's children)
local function DressButtons(menu)
	for _, child in ipairs({menu:GetChildren()}) do DressButton(child) end
end

local function Setup()
	if dressed then return end
	local menu = _G.GameMenuFrame
	-- not the frame we know: nothing is touched
	if not (IsFrame(menu) and IsFrame(menu.Header) and IsFrame(menu.Border)) then return end
	if Kit.MustWait(menu) then -- (only a protected window waits out combat: Kit.MustWait)
		F:RegisterEventOnce("PLAYER_REGEN_ENABLED", function() F.Call(Setup) end)
		return
	end
	dressed = true

	F.Call(Kit.Body, menu, TITLE_H)
	Fade(menu.Border)
	local header = menu.Header
	Fade(header.LeftBG)
	Fade(header.CenterBG)
	Fade(header.RightBG)
	local text = header.Text
	if Kit.Font(text, "Title", "title") then
		Kit.Shadowed(text)
		text:ClearAllPoints()
		text:SetPoint("CENTER", menu, "TOP", 0, -TITLE_H / 2)
	end
	DressButtons(menu)
	if type(menu.InitButtons) == "function" then
		hooksecurefunc(menu, "InitButtons", Kit.Safe(DressButtons))
	else
		menu:HookScript("OnShow", Kit.Safe(DressButtons))
	end
end

function GameMenu.Apply()
	Kit.WhenLoaded("Blizzard_GameMenu", Setup)
end

F.Skins:Register("gamemenu", GameMenu)
