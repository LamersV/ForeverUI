--[[
	ForeverUI - ObjectiveTracker: the game's quest / objective tracker in our look (see
	Blizzard/Core.lua for the rules)

	Calm and readable over the world: the headers as our section headings (gold text in the
	heading font, a thin gold rule across, our + / - for collapsing instead of the red
	button), quest titles in our body font (the difficulty colours stay the game's),
	objectives in the body font, light (finished ones in our success colour); every text with a
	thin dark outline and a soft shadow, so it reads over bright ground (yellow grass, snow,
	sand) with no background at all. The quest buttons as our quest badges (Map/Media/Pins),
	the quest item buttons in our box and a soft band behind a quest under the mouse. The
	game's background (its Edit Mode opacity, 0 by default) becomes our card: the window's
	dark gradient and a soft gold rim, both at that opacity.

	What the game does with it (Blizzard_ObjectiveTracker, read from this client; its only
	Camelot override, Blizzard_QuestObjectiveTrackerOverride.lua, turns timer bars off and
	changes the quest tags):
	  * ObjectiveTrackerFrame (ObjectiveTrackerContainerTemplate): a NineSlice background whose
	    frame alpha is the Edit Mode opacity (SetBackgroundAlpha) and a Header ("Todos os
	    objetivos": Background, Text, MinimizeButton, FilterButton). Header:SetCollapsed sets the
	    button's atlases again
	  * the modules (ObjectiveTrackerManager:Init's list: QuestObjectiveTracker, Campaign...,
	    Achievement..., Bonus..., Scenario...) each have a Header (Background, Text, Shine and
	    Glow under alpha animations, MinimizeButton; SetCollapsed sets its atlases again) and lay
	    out on every update: BeginLayout, LayoutContents, EndLayout. Blocks, lines and the right
	    edge buttons come from frame pools (ObjectiveTrackerManager:AcquireFrame) and are
	    reused for other quests: they are dressed the first time they are seen, after EndLayout
	  * a block (ObjectiveTrackerBlockTemplate): HeaderText (the title, coloured by difficulty
	    in UpdateHighlight), HeaderButton over it (the mouse: OnEnter / OnLeave / OnClick to the
	    block's OnHeader* and the module's OnBlockHeader*; nothing else in the block or its
	    lines takes the mouse, but a progress bar's Bar for its tooltip), usedLines; a quest
	    block also has poiButton (POIButtonTemplate from the tracker's own pool:
	    NormalTexture, PushedTexture whose alpha UpdateButtonAlpha sets, HighlightTexture, Glow
	    and the Display frame, set by SetStyle / UpdateButtonStyle)
	  * a line (ObjectiveTrackerLineTemplate / ObjectiveTrackerAnimLineTemplate): Dash, Text
	    (its colour set by SetStringText only when its colorStyle changes, and by the block's
	    UpdateHighlight), Icon (the check of a finished objective)
	  * the right edge buttons (module.usedRightEdgeFrames): QuestObjectiveItemButtonTemplate
	    (icon, NormalTexture frame, Glow under an alpha animation, Count, Cooldown; the item is
	    used by its click, so it is never scripted, moved or shown from here) and the find
	    group button
	The play button on the right of some titles is Spoken's own (Spoken_Quests): left alone.

	Taint: only looks. Our textures are made on the game's frames but kept in a weak table;
	fonts, colours and alphas are set on the game's regions; hooks are hooksecurefunc only
	(each module's EndLayout, each header's SetCollapsed, each block's UpdateHighlight); a
	protected button met in combat waits for the next layout. One anchor more: each block's
	HeaderButton is stretched down over the objectives and its click area left over the quest
	button's column (out of combat), so the whole quest takes the hover and the clicks through
	the game's own scripts; none is called from here. The pooled quest button is put one frame
	level over that title button, so it keeps its own clicks.
--]]

local _, F = ...
local T = F.Theme

F.AddStrings({
	OPT_SKIN_TRACKER = "Quest tracker in ForeverUI's look",
	OPT_SKIN_TRACKER_TIP = "The quest list at the side of the screen: headings in gold with a thin line and our + / - buttons, titles and objectives in the theme's fonts (finished objectives in green), the quest buttons as the map's quest pins and the quest items in our box. Its background follows the tracker's opacity in Edit Mode.",
}, {
	OPT_SKIN_TRACKER = "Rastreador de missões no visual do ForeverUI",
	OPT_SKIN_TRACKER_TIP = "A lista de missões ao lado da tela: títulos de seção em dourado com um filete fino e nossos botões + / -, títulos e objetivos nas fontes do tema (objetivos concluídos em verde), os botões das missões como os marcadores de missão do mapa e os itens de missão na nossa caixa. O fundo segue a opacidade do rastreador no Modo de Edição.",
})

local PINS = F.media .. "Map\\Media\\Pins\\"
local POI_SIZE = 20 -- our badge on a quest button (the button is 20 x 20)
local HOVER_LEFT, HOVER_PAD = 30, 3 -- the hover band past a block: left over its quest button
local GLYPH, TOGGLE_BOX = 10, 16 -- the headers' + / -
local RULE_LIFT_TRACKER, RULE_LIFT_MODULE = 5, 2 -- the headers' rule over their bottom (32 / 26 high)
local FIND_BOX = 20 -- the find group button's box
-- an objective not done yet: light grey, between the theme's text and its muted text (the muted
-- one sank into bright ground); under the mouse the theme's text
local OBJECTIVE = {0.82, 0.82, 0.84}

-- The modules of ObjectiveTrackerManager:Init (those this client has).
local MODULES = {
	"ScenarioObjectiveTracker", "UIWidgetObjectiveTracker", "CampaignQuestObjectiveTracker",
	"QuestObjectiveTracker", "AdventureObjectiveTracker", "AchievementObjectiveTracker",
	"MonthlyActivitiesObjectiveTracker", "InitiativeTasksObjectiveTracker", "ProfessionsRecipeTracker",
	"BonusObjectiveTracker", "WorldQuestObjectiveTracker",
}

local Tracker = {}
local parts = setmetatable({}, {__mode = "k"}) -- a game frame -> what we drew on it
local installed = false


--[[ Pieces ]]--

local function IsFrame(value)
	return F.SkinKit.IsFrame(value)
end

local function NoSnap(texture)
	if texture.SetSnapToPixelGrid then
		texture:SetSnapToPixelGrid(false)
		texture:SetTexelSnappingBias(0)
	end
	return texture
end

-- Text in one of our fonts at the game's size (the game measured it in its own), with a thin
-- outline and a soft shadow: it floats over the world, often with no background.
local function Font(text, font)
	if not F.SkinKit.Font(text, font, nil, true) then return end
	local path, size = text:GetFont()
	if path and type(size) == "number" and size > 0 then text:SetFont(path, size, "OUTLINE") end
	text:SetShadowColor(0, 0, 0, 0.5)
	text:SetShadowOffset(1, -1)
end

-- a texture's own alpha may be set by the game or an animation: its vertex alpha holds
local function Hide(region)
	if IsFrame(region) and region:IsObjectType("Texture") then region:SetVertexColor(1, 1, 1, 0) end
end

local function Unhide(region)
	if IsFrame(region) and region:IsObjectType("Texture") then region:SetVertexColor(1, 1, 1, 1) end
end


--[[ Headers: the tracker's ("Todos os objetivos") and each module's ("Missões") ]]--

local function OwnerCollapsed(header)
	local owner = header:GetParent()
	return owner and type(owner.IsCollapsed) == "function" and owner:IsCollapsed() or false
end

-- after header:SetCollapsed(collapsed): its atlases are new, ours follow the state
local function PaintToggle(header, collapsed)
	local refs = parts[header]
	local button = header.MinimizeButton
	if not (refs and IsFrame(button)) then return end
	Hide(button:GetNormalTexture())
	Hide(button:GetPushedTexture())
	Hide(button:GetHighlightTexture())
	collapsed = collapsed and true or false
	refs.plus:SetShown(collapsed)
	refs.minus:SetShown(not collapsed)
end

-- lift: the rule's height over the header's bottom edge (the text is centred in the header)
local function DressHeader(header, lift)
	if not IsFrame(header) or parts[header] then return end
	local refs = {}
	parts[header] = refs
	Hide(header.Background)
	Hide(header.Shine)
	Hide(header.Glow)
	Font(header.Text, "Heading")
	if IsFrame(header.Text) then header.Text:SetTextColor(T.RGBA("title")) end

	-- the rule: one pixel of gold across the whole header, at a fixed height over its bottom
	-- edge (the first block always starts fromHeaderOffsetY under that edge)
	local rule = T.Skin.Line(header, "rim", false, "BORDER")
	rule:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", 0, lift)
	rule:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", 0, lift)

	local button = header.MinimizeButton
	if IsFrame(button) then
		local hover = F.SkinKit.Sliced(button, "fill", "HIGHLIGHT", 0, "goldSoft")
		hover:SetSize(TOGGLE_BOX, TOGGLE_BOX)
		hover:SetPoint("CENTER")
		refs.plus = F.SkinKit.Glyph(button, "plus", GLYPH, "OVERLAY", 1, "gold")
		refs.minus = F.SkinKit.Glyph(button, "minus", GLYPH, "OVERLAY", 1, "gold")
		refs.plus:SetPoint("CENTER")
		refs.minus:SetPoint("CENTER")
		PaintToggle(header, OwnerCollapsed(header))
		if type(header.SetCollapsed) == "function" then
			hooksecurefunc(header, "SetCollapsed", function(self, collapsed)
				F.Call(PaintToggle, self, collapsed)
			end)
		end
	end
end

-- The game's background (alpha: the Edit Mode opacity, the frame's: ours follow it) as our
-- card: the window's dark gradient (lighter at the top) and a soft gold rim.
local function DressBackground(tracker)
	local nine = tracker.NineSlice
	if not IsFrame(nine) or parts[nine] then return end
	F.SkinKit.FadeRegions(nine)
	local fill = F.SkinKit.Sliced(nine, "fill", "BACKGROUND", -8)
	fill:SetAllPoints(nine)
	local top, bottom = T.color.windowTop, T.color.window
	if fill.SetGradient and CreateColor then
		fill:SetGradient("VERTICAL", CreateColor(bottom[1], bottom[2], bottom[3], bottom[4]),
			CreateColor(top[1], top[2], top[3], top[4]))
	else
		fill:SetVertexColor(T.RGBA("window"))
	end
	F.SkinKit.Sliced(nine, "rim", "BORDER", -8, "rimSoft"):SetAllPoints(fill)
	parts[nine] = fill
end


--[[ The hover band ]]--

-- A soft band behind the quest while the mouse is on it: on the HIGHLIGHT layer of a button
-- that takes the mouse over the quest (the title button, stretched over the block and, by its
-- click area, over the column of the quest button; the quest button itself), so the game shows
-- it under the mouse, no script of ours. Placed on the block (again when a pooled quest button
-- goes to another block: AnchorBand).
local function AnchorBand(refs, block)
	refs.band:ClearAllPoints()
	refs.band:SetPoint("TOPLEFT", block, "TOPLEFT", -HOVER_LEFT, HOVER_PAD)
	refs.band:SetPoint("BOTTOMRIGHT", block, "BOTTOMRIGHT", HOVER_PAD, -HOVER_PAD)
end

local function HoverBand(block, button)
	local r, g, b = T.RGBA("gold")
	local band = button:CreateTexture(nil, "HIGHLIGHT", nil, -8)
	band:SetColorTexture(1, 1, 1, 1)
	band:SetGradient("HORIZONTAL", CreateColor(r, g, b, 0.10), CreateColor(r, g, b, 0))
	local edge = button:CreateTexture(nil, "HIGHLIGHT", nil, -7)
	edge:SetColorTexture(T.RGBA("gold", 0.7))
	edge:SetWidth(2)
	edge:SetPoint("TOPLEFT", band, "TOPLEFT")
	edge:SetPoint("BOTTOMLEFT", band, "BOTTOMLEFT")
	local refs = {band = band, edge = edge}
	AnchorBand(refs, block)
	return refs
end


--[[ Quest buttons: our map's quest pins ]]--

local function PoiIcon(button)
	local util = _G.POIButtonUtil
	local styles = type(util) == "table" and util.Style
	if not (styles and type(button.GetStyle) == "function") then return end
	local style = button:GetStyle()
	if style == styles.QuestInProgress then
		return PINS .. "quest_poi_progress", PINS .. "quest_poi_progress_selected"
	elseif style == styles.QuestComplete then
		return PINS .. "quest_poi_complete", PINS .. "quest_poi_complete_selected"
	end
end

-- The game's art of a quest button (all set again by its style, none of it vertex coloured).
local function PoiArt(button, shown)
	local swap = shown and Unhide or Hide
	swap(button.NormalTexture)
	swap(button.PushedTexture)
	swap(button.HighlightTexture)
	swap(button.Glow)
	if IsFrame(button.Display) then button.Display:SetAlpha(shown and 1 or 0) end
end

-- A quest button new to the tracker plays the game's AddAnim (ObjectiveTrackerPOIButtonTemplate:
-- its scale 1 -> 1.2 -> 1 and its alpha 0 -> 1, 0.3 s) as its block is laid out, before
-- EndLayout dresses it: textures made while that scale plays were drawn with a wrong transform
-- (huge, then shrinking into place). Ours just made then stay out of sight until it ends
-- (HookScript on the game's animation group: OnFinished, OnStop).
local function AfterAddAnim(refs)
	if not refs.waiting then return end
	refs.waiting = false
	refs.icon:SetAlpha(1)
end

local function HideDuringAdd(button, refs)
	local anim = button.AddAnim
	if not (type(anim) == "table" and type(anim.IsPlaying) == "function" and anim:IsPlaying()) then return end
	refs.waiting = true
	refs.icon:SetAlpha(0)
	if not refs.animHooked then
		refs.animHooked = true
		anim:HookScript("OnFinished", function() F.Call(AfterAddAnim, refs) end)
		anim:HookScript("OnStop", function() F.Call(AfterAddAnim, refs) end)
	end
end

-- The quest button (pooled: it goes from block to block): our badge, the block's hover band on
-- its own HIGHLIGHT layer (the mouse on the badge lights the quest as on its title; no ring
-- around the badge, whose rim is enough), one level over the block's title button (whose click
-- area reaches under the badge: the badge keeps its own clicks).
local function PaintPoi(button, block)
	if not IsFrame(button) then return end
	local refs = parts[button]
	local fresh = not refs
	if not refs then
		refs = {}
		refs.icon = NoSnap(button:CreateTexture(nil, "OVERLAY", nil, 7))
		refs.icon:SetSize(POI_SIZE, POI_SIZE)
		refs.icon:SetPoint("CENTER")
		parts[button] = refs
	end
	if IsFrame(block) then
		if refs.hover then
			if refs.block ~= block then AnchorBand(refs.hover, block) end
		else
			refs.hover = HoverBand(block, button)
		end
		refs.block = block
		local title = block.HeaderButton
		if IsFrame(title) and not button:IsProtected() and button:GetFrameLevel() <= title:GetFrameLevel() then
			button:SetFrameLevel(title:GetFrameLevel() + 1)
		end
	end
	local icon, selectedIcon = PoiIcon(button)
	if not icon then
		-- another style (a world quest, a disabled quest): the game's art
		if refs.ours then PoiArt(button, true) end
		refs.ours = false
		refs.icon:Hide()
		return
	end
	refs.ours = true
	PoiArt(button, false)
	local selected = type(button.IsSelected) == "function" and button:IsSelected()
	refs.icon:SetTexture(selected and selectedIcon or icon)
	refs.icon:Show()
	if fresh then HideDuringAdd(button, refs) end
end


--[[ Right edge buttons: the quest item, find group ]]--

local function DressItem(button)
	local icon = button.icon
	if not (IsFrame(icon) and icon:IsObjectType("Texture")) then return end
	local crop = F.SkinKit.CROP
	icon:SetTexCoord(crop, 1 - crop, crop, 1 - crop)
	F.SkinKit.Fade(button:GetNormalTexture())
	F.SkinKit.Fade(button:GetPushedTexture())
	F.SkinKit.Fade(button:GetHighlightTexture())
	if IsFrame(button.Glow) then
		button.Glow:SetDesaturated(true)
		button.Glow:SetVertexColor(T.RGBA("gold"))
	end
	if IsFrame(button.Count) and button.Count.GetFont then
		local _, size = button.Count:GetFont()
		T.IconText(button.Count, F.Readable(size)) -- (the theme's numbers on icons)
	end
	return F.SkinKit.IconBox(button, icon)
end

local function DressFindGroup(button)
	F.SkinKit.Fade(button:GetNormalTexture())
	F.SkinKit.Fade(button:GetPushedTexture())
	F.SkinKit.Fade(button:GetDisabledTexture())
	F.SkinKit.Fade(button:GetHighlightTexture())
	local Kit = F.SkinKit
	local fill = Kit.Sliced(button, "fill", "BACKGROUND", -8, "control")
	fill:SetSize(FIND_BOX, FIND_BOX)
	fill:SetPoint("CENTER", -1, 0)
	Kit.Sliced(button, "rim", "BORDER", -8, "rimSoft"):SetAllPoints(fill)
	Kit.Sliced(button, "rim", "HIGHLIGHT", 0, "rimStrong"):SetAllPoints(fill)
	return fill
end

local RIGHT_EDGE = {
	QuestObjectiveItemButtonTemplate = DressItem,
	QuestObjectiveFindGroupButtonTemplate = DressFindGroup,
}

local function DressRightEdge(frame)
	if not IsFrame(frame) or parts[frame] then return end
	local dress = RIGHT_EDGE[frame.template]
	if not dress then return end
	if InCombatLockdown() and frame:IsProtected() then return end -- (the next layout tries again)
	parts[frame] = dress(frame) or true
end


--[[ Blocks and lines ]]--

local function LineToken(style)
	local colors = _G.OBJECTIVE_TRACKER_COLOR
	if type(colors) ~= "table" or style == nil then return end
	if style == colors.Normal then
		return "objective"
	elseif style == colors.NormalHighlight then
		return "text"
	elseif style == colors.Complete then
		return "success"
	elseif style == colors.Failed or style == colors.FailedHighlight then
		return "danger"
	elseif style == colors.TimeLeft or style == colors.TimeLeftHighlight then
		return "warning"
	end
end

local function PaintLine(line, highlighted)
	if not parts[line] then
		parts[line] = true
		Font(line.Text, "Body")
		Font(line.Dash, "Body")
		if IsFrame(line.Icon) and line.Icon:IsObjectType("Texture") then
			line.Icon:SetDesaturated(true)
			line.Icon:SetVertexColor(T.RGBA("success"))
		end
	end
	local text = line.Text
	if not IsFrame(text) then return end
	local token = LineToken(text.colorStyle)
	if token == "objective" then
		text:SetTextColor(OBJECTIVE[1], OBJECTIVE[2], OBJECTIVE[3], 1)
	elseif token then
		text:SetTextColor(T.RGBA(token))
	end
	if IsFrame(line.Dash) then line.Dash:SetTextColor(T.RGBA(highlighted and "text" or "textMuted")) end
end

-- after block:UpdateHighlight() and after each layout: the lines' colours in ours
local function PaintBlock(block)
	local lines = block.usedLines
	if type(lines) ~= "table" then return end
	local highlighted = block.isHighlighted and true or false
	for _, line in pairs(lines) do
		if IsFrame(line) then PaintLine(line, highlighted) end
	end
end


-- The title button over the whole quest: the game's own HeaderButton (its OnEnter / OnLeave /
-- OnClick: highlight, party tooltip, open the quest / super-track, menu, untrack) is given the
-- block's height, its width stays the title's (left of the quest item / find group buttons,
-- right of the quest button). Only an anchor of an unprotected button: the game never moves it
-- and nothing protected hangs on it, and its scripts still run from the click itself, so no
-- handler of the game is ever called from here. Once per pooled block, out of combat (the
-- block holds the protected item button; a block met in combat waits for the next layout).
local stretched = setmetatable({}, {__mode = "k"})

local function StretchHeaderButton(block)
	if stretched[block] or InCombatLockdown() then return end
	local button, title = block.HeaderButton, block.HeaderText
	if not (IsFrame(button) and IsFrame(title)) or button:IsProtected() then return end
	stretched[block] = true
	button:ClearAllPoints()
	button:SetPoint("TOPLEFT", title, "TOPLEFT")
	button:SetPoint("TOPRIGHT", title, "TOPRIGHT")
	button:SetPoint("BOTTOMLEFT", block, "BOTTOMLEFT")
	-- (its click area also over the quest button's column, left of the title: the mouse under the
	-- badge lights the quest too; the badge, one level up, keeps its own)
	button:SetHitRectInsets(-HOVER_LEFT, 0, 0, 0)
end

local function DressBlock(block)
	StretchHeaderButton(block)
	if parts[block] then return end
	parts[block] = true
	Font(block.HeaderText, "Body")
	if IsFrame(block.HeaderButton) then HoverBand(block, block.HeaderButton) end -- (a block's band stays on it)
	if type(block.UpdateHighlight) == "function" then
		hooksecurefunc(block, "UpdateHighlight", function(self) F.Call(PaintBlock, self) end)
	end
end

-- after module:EndLayout(): every block, line and button it shows now
local function DressModule(module)
	if type(module.usedBlocks) == "table" then
		for _, blocks in pairs(module.usedBlocks) do
			if type(blocks) == "table" then
				for _, block in pairs(blocks) do
					if IsFrame(block) and block.used then
						DressBlock(block)
						PaintBlock(block)
						if block.poiButton then PaintPoi(block.poiButton, block) end
					end
				end
			end
		end
	end
	if type(module.usedRightEdgeFrames) == "table" then
		for _, frame in pairs(module.usedRightEdgeFrames) do DressRightEdge(frame) end
	end
end


--[[ Module ]]--

local function Install()
	local tracker = _G.ObjectiveTrackerFrame
	if installed or not IsFrame(tracker) then return end
	installed = true
	DressHeader(tracker.Header, RULE_LIFT_TRACKER)
	DressBackground(tracker)
	for _, name in ipairs(MODULES) do
		local module = _G[name]
		if IsFrame(module) and type(module.EndLayout) == "function" then
			DressHeader(module.Header, RULE_LIFT_MODULE)
			hooksecurefunc(module, "EndLayout", function(self) F.Call(DressModule, self) end)
			F.Call(DressModule, module)
		end
	end
end

function Tracker.Apply()
	F.SkinKit.WhenLoaded("Blizzard_ObjectiveTracker", Install)
end

F.Skins:Register("tracker", Tracker)
