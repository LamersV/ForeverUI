--[[
	ForeverUI - HelpTips: the game's help balloons in our look (see Blizzard/Core.lua for the rules)

	The yellow balloons with an arrow the game opens next to a button to tell something ("You
	have unspent talent points" on the micro menu, the tutorials, new features): our dark box
	with the thin gold rim (its glow box art faded), the arrow in our gold, the text in our
	font at the game's size, our close box and the Okay button in our main button.

	What this client's code is (Blizzard_SharedXML: HelpTip.xml / HelpTip.lua): every balloon is
	a frame of one pool (HelpTip.framePool, HelpTipTemplate < GlowBoxTemplate: its art are the
	frame's own textures; Text (GameFontHighlightLeft, coloured by ApplyText), OkayButton
	(UIPanelButtonTemplate), Arrow (GlowBoxArrowTemplate: Arrow and Glow textures, rotated by
	RotateArrow), CloseButton (a Texture with the yellow cross)). HelpTip:Show acquires one,
	Init anchors it and OnShow lays it out (its height from the text).

	Taint: as every skin, only looks: our textures are made on the pool's frames (kept in our
	own table), the game's art at alpha 0, the arrow tinted, the text's font face set (its size
	kept, so the game's layout still fits it); one hooksecurefunc after HelpTip:Show (each
	frame dressed once), Kit's on the Okay button.
--]]

local _, F = ...
local T = F.Theme
local Kit = F.SkinKit
local IsFrame = F.IsFrame

F.AddStrings({
	OPT_SKIN_HELPTIPS = "Help balloons in ForeverUI's look",
	OPT_SKIN_HELPTIPS_TIP = "The game's yellow balloons with an arrow (unspent talent points, tutorials, new features) as our dark box with a thin gold rim, our close box and button.",
}, {
	OPT_SKIN_HELPTIPS = "Balões de ajuda no visual do ForeverUI",
	OPT_SKIN_HELPTIPS_TIP = "Os balões amarelos com seta do jogo (pontos de talento não gastos, tutoriais, novidades) como a nossa caixa escura com filete dourado, nosso botão de fechar e nosso botão.",
})

local HelpTips = {}
local dressed = setmetatable({}, {__mode = "k"}) -- balloon -> our textures

local CLOSE_RIGHT = 0 -- our close box against the balloon's close button's right edge

local function Dress(frame)
	if not IsFrame(frame) or dressed[frame] then return end
	-- the glow box's art (the frame's own textures) out of sight, then ours under the text
	Kit.FadeRegions(frame)
	local fill = Kit.Sliced(frame, "fill", "BACKGROUND", -8, "window")
	fill:SetAllPoints(frame)
	local rim = Kit.Sliced(frame, "rim", "BORDER", -8, "rim")
	rim:SetAllPoints(frame)
	dressed[frame] = {fill = fill, rim = rim}

	local arrow = frame.Arrow
	if IsFrame(arrow) then
		Kit.Fade(arrow.Glow)
		local art = arrow.Arrow
		if IsFrame(art) and art.SetDesaturated then
			art:SetDesaturated(true)
			art:SetVertexColor(T.RGBA("rim"))
		end
	end
	if IsFrame(frame.Text) then
		Kit.Font(frame.Text, "Body", nil, true)
		Kit.Shadowed(frame.Text)
	end
	if IsFrame(frame.CloseButton) then Kit.TitleButton(frame.CloseButton, CLOSE_RIGHT, "close") end
	F.Call(Kit.StyledButton, frame.OkayButton, "primary")
end

local function DressActive()
	local pool = _G.HelpTip and _G.HelpTip.framePool
	if not (pool and pool.EnumerateActive) then return end
	for frame in pool:EnumerateActive() do F.Call(Dress, frame) end
end

function HelpTips.Apply()
	local helpTip = _G.HelpTip
	if type(helpTip) ~= "table" or type(helpTip.Show) ~= "function" then return end
	hooksecurefunc(helpTip, "Show", function() F.Call(DressActive) end)
	DressActive()
end

F.Skins:Register("helptips", HelpTips)
