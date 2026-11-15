--[[
	ForeverUI - WorldMap: the world map's frame in our window look (see Blizzard/Core.lua for the rules)

	  * the game's border art (BorderFrame and its NineSlice, the portrait, the rock
	    background BorderFrame.Bg that the game moves onto the map frame, the classic
	    MiniBorderFrame when there is one) goes to alpha 0: its textures stay where they are,
	    shown, anchored and laid out by the game, only invisible
	  * our window body on two frames of our own: behind the map (WorldMapFrame's level) the
	    shadow and the dark gradient; over its edges (the level of the game's border, whose art
	    the map was made to sit under) the thin gold rim and the soft line under the title bar
	  * the title: the existing FontString in our title font and colour (its text, place and
	    justification stay the game's)
	  * close and maximize/minimize buttons: only their textures' colour (grey, then gold)

	Our frames are anchored to the map's (SetAllPoints) and take no mouse, so they follow every
	move, resize, scale and full screen of the game, of Map/MapFrame.lua and Map/MapZoom.lua and
	of the Hub's mover, and every click goes through them. The game re-lays its border when the
	size mode changes (SetBorder / NineSliceUtil can set the pieces again): the alpha and the
	colours are put back after SynchronizeDisplayState, SetBorder and OnShow. Nothing of the
	game's is hidden, moved, scripted or written: only SetAlpha / SetVertexColor / SetDesaturated
	on its textures and SetFont / SetTextColor / SetShadow* on its title. The quest log beside the
	map (QuestMapFrame) and the breadcrumb bar keep the game's art.
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin

local WorldMap = {}

-- the buttons' red art turned grey before the gold tint (a texture look, like the colour);
-- false: the gold tint alone over the red art
local DESATURATE = true
local LINE_MIN, LINE_MAX = 12, 80 -- a title bar height outside this is a wrong reading

local map, border -- the game's
local back, front, line -- ours
local lineOffset

-- A number that can be read (not secret), else nil.
local function Number(value)
	value = F.Readable(value)
	if type(value) == "number" then return value end
end

local function IsFrame(value)
	return type(value) == "table" and type(value.GetObjectType) == "function"
		and not (value.IsForbidden and value:IsForbidden())
end

-- Every texture region of frame (not of its children) to alpha 0, but keep.
local function FadeArt(frame, keep)
	if not (IsFrame(frame) and frame.GetRegions) then return end
	for _, region in ipairs({frame:GetRegions()}) do
		if region ~= keep and region:IsObjectType("Texture") then
			region:SetAlpha(0)
		end
	end
end

local function FadeTexture(texture)
	if IsFrame(texture) and texture:IsObjectType("Texture") then texture:SetAlpha(0) end
end

local function FadeBorder()
	-- the border's own art (InsetBorderTop, TopTileStreaks), not its Underlay: a dimming layer
	-- the game shows on purpose, not frame art
	FadeArt(border, border.Underlay)
	FadeArt(border.NineSlice)
	FadeArt(border.PortraitContainer) -- (our windows have no portrait; its ring is the NineSlice's)
	-- the rock background: WorldMapMixin:SetupTitle moves it to the map frame itself
	-- (BorderFrame.Bg:SetParent(self)), where it would cover our gradient at the map's level
	FadeTexture(border.Bg)
	FadeArt(map.MiniBorderFrame) -- (the classic map's windowed border, when the client has one)
end

-- A button's art in our colours (the highlight stays the game's light).
local function TintButton(button)
	if not (IsFrame(button) and button.GetNormalTexture) then return end
	local textures = {
		{button:GetNormalTexture(), "rim"},
		{button.GetPushedTexture and button:GetPushedTexture(), "gold"},
		{button.GetDisabledTexture and button:GetDisabledTexture(), "textDisabled"},
	}
	for _, entry in ipairs(textures) do
		local texture, color = entry[1], entry[2]
		if texture then
			if DESATURATE and texture.SetDesaturated then texture:SetDesaturated(true) end
			texture:SetVertexColor(T.RGBA(color, 1))
		end
	end
end

local function TintButtons()
	TintButton(border.CloseButton or _G.WorldMapFrameCloseButton)
	local sizer = border.MaximizeMinimizeFrame
	if type(sizer) == "table" then
		TintButton(sizer.MaximizeButton)
		TintButton(sizer.MinimizeButton)
	end
end

local function FindTitle()
	local container = border.TitleContainer
	local text = (type(container) == "table" and container.TitleText) or border.TitleText or _G.WorldMapFrameTitleText
	if IsFrame(text) and text:IsObjectType("FontString") then return text end
end

local function StyleTitle()
	local text = FindTitle()
	if not text then return end
	local path, size, flags = T.font.Title:GetFont()
	if path then text:SetFont(path, size, flags or "") end
	text:SetTextColor(T.RGBA("title"))
	text:SetShadowColor(0, 0, 0, 0.9)
	text:SetShadowOffset(1, -1)
end

-- The title bar's height: from the window's top to the top of the highest content under it
-- (the breadcrumb bar or the map's view), read, never set. nil when it cannot be read.
local function TitleHeight()
	local top = Number(map:GetTop())
	if not top then return end
	local highest
	for _, key in ipairs({"NavBar", "ScrollContainer"}) do
		local child = map[key]
		if IsFrame(child) and child.GetTop and child:IsShown() then
			local childTop = Number(child:GetTop())
			if childTop and (not highest or childTop > highest) then highest = childTop end
		end
	end
	if not highest then return end
	local height = top - highest
	if height >= LINE_MIN and height <= LINE_MAX then return height end
end

-- The soft gold line under the title bar, where the content starts (hidden until it is known).
local function PlaceLine()
	local height = TitleHeight()
	if not height then return end
	height = math.floor(height + 0.5)
	if height ~= lineOffset then
		lineOffset = height
		line:ClearAllPoints()
		line:SetPoint("TOPLEFT", front, "TOPLEFT", T.space.sm, -height)
		line:SetPoint("TOPRIGHT", front, "TOPRIGHT", -T.space.sm, -height)
	end
	line:Show()
end

local function PlaceLineSafe()
	F.Call(PlaceLine)
end

local function PlaceLineLater()
	C_Timer.After(0, PlaceLineSafe) -- (after the game's layout of this frame)
end

-- Our look again over what the game may have just set (border layout, button art).
local function Refresh()
	FadeBorder()
	TintButtons()
	StyleTitle()
	PlaceLineLater()
end

local function OnRedraw()
	F.Call(Refresh)
end

local function CreateSkin()
	-- behind everything of the map: shadow and the dark gradient (the rim goes to the front)
	back = CreateFrame("Frame", nil, map)
	back:SetAllPoints(map)
	back:SetFrameLevel(map:GetFrameLevel())
	Skin.Window(back)

	-- over the map's edges, where the game's border art was (strata and level of its border)
	front = CreateFrame("Frame", nil, border)
	front:SetAllPoints(map)
	local level = border:GetFrameLevel() + 1
	if IsFrame(border.NineSlice) then level = math.max(level, border.NineSlice:GetFrameLevel()) end
	front:SetFrameLevel(level)
	back.fuiRim:SetParent(front) -- (our own texture; its anchors still cover the map)

	line = Skin.Line(front, "rimSoft", false, "BORDER")
	line:Hide()

	-- resizes (the game's, the grip's, full screen): the line follows the content's top
	back:SetScript("OnSizeChanged", PlaceLineLater)
end

local function Setup()
	if back then return end
	map = WorldMapFrame
	border = map and map.BorderFrame
	-- not the frame we know (no BorderFrame): nothing is touched
	if not (IsFrame(map) and IsFrame(border)) then return end

	CreateSkin()
	Refresh()

	map:HookScript("OnShow", OnRedraw)
	if type(map.SynchronizeDisplayState) == "function" then
		hooksecurefunc(map, "SynchronizeDisplayState", OnRedraw)
	end
	if type(border.SetBorder) == "function" then
		hooksecurefunc(border, "SetBorder", OnRedraw)
	end
end

local function SafeSetup()
	F.Call(Setup)
end

function WorldMap.Apply()
	if WorldMapFrame then
		Setup()
	elseif EventUtil and EventUtil.ContinueOnAddOnLoaded then
		EventUtil.ContinueOnAddOnLoaded("Blizzard_WorldMap", SafeSetup)
	end
end

F.Skins:Register("worldmap", WorldMap)
