--[[
	ForeverUI - Loot: the loot window in our look (see Blizzard/Core.lua for the rules)

	One window like ours (Blizzard/Window.lua): dark body, thin gold rim, a line under the title,
	our close button and scroll bar; each item in a dark row box (gold rim under the mouse), its
	icon in our box with the rim in the item's quality colour, its name in the quality colour as
	the game gives it. Looting, the tooltips and the animations stay the game's.

	What this client's code is (Blizzard_UIPanels_Game, Mainline/LootFrame.xml / .lua, loaded for
	Camelot too; no page arrows: a scroll box):
	  * LootFrame (ScrollingFlatPanelTemplate < DefaultPanelFlatTemplate): NineSlice, Bg (a frame
	    of four flat textures), TitleContainer.TitleText (SetTitle(ITEMS) once), ClosePanelButton
	    (UIPanelCloseButtonDefaultAnchors), ScrollBox (WowScrollBoxList, 22 below the top; its
	    edge shadows are the game's "_looting_itemcard_shadow"), ScrollBar (MinimalScrollBar).
	    Its height follows the number of items (Resize): our body follows it
	  * the rows come from the scroll box's pools (LootFrameItemElementTemplate,
	    LootFrameMoneyElementTemplate; LootFrameBaseElementTemplate is empty), initialized by
	    Init: NameFrame (the card, vertex colour = quality), BorderFrame, HighlightNameFrame /
	    PushedNameFrame (shown / hidden by the Item's scripts), QualityStripe and QualityText,
	    Text (vertex colour = quality), IconQuestTexture, Item (an ItemButton spanning the row
	    by its hit rectangle: icon, IconBorder from SetItemButtonQuality, Count)

	Taint: as every skin, only looks (Blizzard/Window.lua's weak table, hooksecurefunc on the
	scroll box's Update and SetItemButtonQuality); the item buttons are not protected, so new
	rows are dressed in combat too, but the first pass waits for the end of combat.
--]]

local _, F = ...
local Kit = F.SkinKit
local IsFrame, Fade, Sliced = Kit.IsFrame, Kit.Fade, Kit.Sliced

F.AddStrings({
	OPT_SKIN_LOOT = "Loot window in ForeverUI's look",
	OPT_SKIN_LOOT_TIP = "The loot window like ForeverUI's windows: dark body, each item in our box with its name and rim in the item's quality colour.",
}, {
	OPT_SKIN_LOOT = "Janela de saque no visual do ForeverUI",
	OPT_SKIN_LOOT_TIP = "A janela de saque como as janelas do ForeverUI: fundo escuro, cada item na nossa caixa com o nome e o filete na cor da qualidade do item.",
})

local Loot = {}
local parts = Kit.parts
local dressed = false

local TITLE_H = 24 -- the title bar (the scroll box starts 22 down, its first row 28)


local function DressRow(row)
	local item = row.Item
	if parts[row] or not IsFrame(item) then return end
	parts[row] = true
	Fade(row.NameFrame)
	Fade(row.BorderFrame)
	Fade(row.HighlightNameFrame)
	Fade(row.PushedNameFrame)
	Fade(row.QualityStripe)
	Sliced(row, "fill", "BACKGROUND", -8, "surface"):SetAllPoints(row)
	Sliced(row, "rim", "BORDER", -8, "edge"):SetAllPoints(row)
	-- under the mouse: the item's hit rectangle covers the row, so its HIGHLIGHT layer lights the row
	Sliced(item, "rim", "HIGHLIGHT", 1, "rimStrong"):SetAllPoints(row)
	Kit.ItemButton(item)
	Kit.Font(row.QualityText, "Small", "textMuted", true)
end

local function Setup()
	if dressed then return end
	local frame = _G.LootFrame
	-- not the frame we know: nothing is touched
	if not (IsFrame(frame) and IsFrame(frame.ScrollBox) and frame.TitleContainer) then return end
	if Kit.MustWait(frame) then -- (only a protected window waits out combat: Kit.MustWait)
		F:RegisterEventOnce("PLAYER_REGEN_ENABLED", function() F.Call(Setup) end)
		return
	end
	dressed = true

	F.Call(Kit.Body, frame, TITLE_H)
	F.Call(Kit.FadePortraitFrame, frame)
	F.Call(Kit.Title, frame)
	F.Call(Kit.TitleButton, frame.ClosePanelButton, Kit.TITLE_RIGHT, "close")
	F.Call(Kit.ScrollBar, frame.ScrollBar)
	local box = frame.ScrollBox
	-- the edge shadows (their alpha may follow the scroll: vertex alpha)
	if box.GetUpperShadowTexture then F.Call(Fade, box:GetUpperShadowTexture(), true) end
	if box.GetLowerShadowTexture then F.Call(Fade, box:GetLowerShadowTexture(), true) end
	Kit.EachElement(box, DressRow)
end

function Loot.Apply()
	F.Call(Setup)
end

F.Skins:Register("loot", Loot)
