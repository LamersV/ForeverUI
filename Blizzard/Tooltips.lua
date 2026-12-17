--[[
	ForeverUI - Tooltips: the game's tooltips in our box (see Blizzard/Core.lua for the rules)

	Every tooltip keeps its own NineSlice: the game lays it out again and re-colours it on
	each show (SharedTooltip_SetBackdropStyle), so it is left working and only made
	invisible (alpha 0 on that frame; a layout or a colour does not touch the alpha). Our
	box is drawn under the text: a rounded near-black fill and a thin rim, two textures on
	the tooltip at BACKGROUND sublevels (the lines are ARTWORK; inserted frames, the health
	bar and the money lines are child frames, above). Nothing is written into the tooltip's
	tables: the textures and their state live in `boxes`.

	Rim: edge on any tooltip, rimSoft on an item, the item's quality colour from uncommon up
	(option tooltipQuality). A player's name (first line) in the class colour (tooltipClass).

	Hooks, all after the game's own code:
		SharedTooltip_SetBackdropStyle    keeps the NineSlice invisible and our box shown
		                                  with it (an embedded tooltip hides its NineSlice)
		TooltipDataProcessor post-calls   Item: rim colour; Unit: class colour of line 1
		                                  (OnTooltipSetItem / OnTooltipSetUnit without it)
		OnTooltipCleared, OnHide          back to the neutral rim

	Fonts are left as they are: the theme's font is the game's own (Friz Quadrata on Latin
	clients), and the lines take theirs from global font objects (GameTooltipHeaderText,
	GameTooltipText) that no part of ForeverUI changes.
--]]

local _, F = ...
local T = F.Theme
local Kit = F.SkinKit

local MIN_QUALITY = 2 -- uncommon; poor and common items keep the soft gold rim
local QUALITY_ALPHA = 0.9

-- The standard tooltips (GameTooltip widgets with a NineSlice); a missing one is skipped,
-- and the list is checked again when an addon loads.
local NAMES = {
	"GameTooltip", "ItemRefTooltip", "EmbeddedItemTooltip",
	"ShoppingTooltip1", "ShoppingTooltip2", "ItemRefShoppingTooltip1", "ItemRefShoppingTooltip2",
	"GameNoHeaderTooltip", "GameSmallHeaderTooltip", "BuffFrameTooltip", "SmallTextTooltip",
	"NamePlateTooltip", "QuickKeybindTooltip", "SettingsTooltip", "ReputationParagonTooltip",
	"WorldMapTooltip", "WorldMapCompareTooltip1", "WorldMapCompareTooltip2", "WorldMapCompareTooltip3",
}

local Tooltips = {}
local db -- F.saved.skins
local boxes = setmetatable({}, {__mode = "k"}) -- tooltip -> {fill = texture, rim = texture, item = bool, quality = number}
local IsSecret = F.IsSecret

-- Whether a tooltip may be touched at all: a forbidden one (secure UI's, the store's) raises
-- an error on any call but IsForbidden, so every entry point asks this first.
local function Touchable(tooltip)
	if type(tooltip) ~= "table" or not tooltip.IsForbidden then return false end
	return not tooltip:IsForbidden()
end


--[[ Colours ]]--

local function QualityColor(quality)
	if not quality or quality < MIN_QUALITY then return nil end
	local color = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
	if color and color.r then return color.r, color.g, color.b end
	if C_Item and C_Item.GetItemQualityColor then
		return C_Item.GetItemQualityColor(quality)
	end
end

local function PaintRim(box)
	if box.item then
		local r, g, b = QualityColor(db.tooltipQuality and box.quality)
		if r then
			box.rim:SetVertexColor(r, g, b, QUALITY_ALPHA)
		else
			box.rim:SetVertexColor(T.RGBA("rimSoft"))
		end
	else
		box.rim:SetVertexColor(T.RGBA("edge"))
	end
end


--[[ Items ]]--

-- The quality of the item a tooltip shows (nil while the item is not cached: the tooltip is
-- built again when it arrives, and this runs again).
local function ItemQuality(tooltip, data)
	local item
	if tooltip.GetItem then
		local _, link = tooltip:GetItem()
		if link ~= nil and not IsSecret(link) and link ~= "" then item = link end
	end
	if not item and data then
		local id = data.id
		if id ~= nil and not IsSecret(id) then item = id end
	end
	if not item then return nil end

	local quality
	if C_Item and C_Item.GetItemQualityByID then quality = C_Item.GetItemQualityByID(item) end
	if quality == nil and GetItemInfo then quality = select(3, GetItemInfo(item)) end
	if quality == nil or IsSecret(quality) or type(quality) ~= "number" then return nil end
	return quality
end

local function OnItem(tooltip, data)
	if not Touchable(tooltip) then return end
	local box = boxes[tooltip]
	if not box then return end
	box.item = true
	box.quality = ItemQuality(tooltip, data)
	PaintRim(box)
end

-- Back to the neutral rim when the tooltip is cleared or hidden.
local function Reset(tooltip)
	local box = boxes[tooltip]
	if box and box.item then
		box.item, box.quality = nil, nil
		PaintRim(box)
	end
end


--[[ Players ]]--

-- The class file ("MAGE") of the player a unit tooltip shows; nil for anyone else or when
-- the game hides the unit (secret values are never tested).
local function PlayerClass(tooltip, data)
	local _, unit = tooltip:GetUnit()
	if unit ~= nil and not IsSecret(unit) then
		local isPlayer = UnitIsPlayer(unit)
		if isPlayer == nil or IsSecret(isPlayer) or not isPlayer then return nil end
		local _, class = UnitClass(unit)
		return class
	end
	local guid = data and data.guid
	if guid ~= nil and not IsSecret(guid) and GetPlayerInfoByGUID then
		local _, class = GetPlayerInfoByGUID(guid) -- nil for a GUID that is not a player
		return class
	end
end

local function PaintName(tooltip, data)
	local class = PlayerClass(tooltip, data)
	if class == nil or IsSecret(class) then return end
	local color = C_ClassColor and C_ClassColor.GetClassColor and C_ClassColor.GetClassColor(class)
	color = color or (RAID_CLASS_COLORS and RAID_CLASS_COLORS[class])
	if not color then return end
	local line = tooltip.GetLeftLine and tooltip:GetLeftLine(1) or tooltip.TextLeft1
	if line then line:SetTextColor(color.r, color.g, color.b) end
end

local function OnUnit(tooltip, data)
	if not db.tooltipClass or not Touchable(tooltip) or not boxes[tooltip] then return end
	F.Call(PaintName, tooltip, data) -- (every value it uses is checked for secrets first)
end


--[[ The box ]]--

-- A theme texture on the tooltip, nine-sliced (as Theme/Skin.lua's boxes, without writing
-- fields on the tooltip).
local function SlicedTexture(tooltip, file, sublevel)
	local texture = Kit.Sliced(tooltip, file, "BACKGROUND", sublevel)
	texture:SetAllPoints(tooltip)
	return texture
end

-- After every backdrop change: the game's NineSlice stays invisible, our box follows its
-- shown state. (A tooltip whose size is secret is still followed: only alpha and shown states
-- are set, nothing is read from its size; skipping it could leave our box hidden under it.)
local function FollowStyle(tooltip)
	if not Touchable(tooltip) then return end
	local box = boxes[tooltip]
	if not box then return end
	local nineSlice = tooltip.NineSlice
	nineSlice:SetAlpha(0)
	local shown = nineSlice:IsShown() and true or false
	box.fill:SetShown(shown)
	box.rim:SetShown(shown)
end

local useProcessor = TooltipDataProcessor and Enum.TooltipDataType and true or false

-- Not while its width is secret (it shows a player's secret text): the textures are anchored
-- to it then; the check runs again on the next ADDON_LOADED.
local function Dress(tooltip)
	if boxes[tooltip] or not Touchable(tooltip) or not tooltip.IsObjectType then return end
	if not tooltip:IsObjectType("GameTooltip") or not tooltip.NineSlice or tooltip.IsEmbedded then return end
	if IsSecret(tooltip:GetWidth()) then return end

	local fill = SlicedTexture(tooltip, "fill", -8)
	fill:SetVertexColor(T.RGBA("window"))
	local rim = SlicedTexture(tooltip, "rim", 7)
	local box = {fill = fill, rim = rim}
	boxes[tooltip] = box
	PaintRim(box)
	FollowStyle(tooltip)

	if tooltip:HasScript("OnTooltipCleared") then tooltip:HookScript("OnTooltipCleared", Reset) end
	tooltip:HookScript("OnHide", Reset)
	if not useProcessor then
		if tooltip:HasScript("OnTooltipSetItem") then tooltip:HookScript("OnTooltipSetItem", OnItem) end
		if tooltip:HasScript("OnTooltipSetUnit") then tooltip:HookScript("OnTooltipSetUnit", OnUnit) end
	end
end

local function DressAll()
	for _, name in ipairs(NAMES) do
		local tooltip = _G[name]
		if tooltip and not boxes[tooltip] then Dress(tooltip) end
	end
end


--[[ Module ]]--

function Tooltips.Apply(_, saved)
	db = saved
	DressAll()

	for _, name in ipairs({"SharedTooltip_SetBackdropStyle", "GameTooltip_SetBackdropStyle"}) do
		if type(_G[name]) == "function" then hooksecurefunc(name, Kit.Safe(FollowStyle)) end -- (every tooltip: a hot path)
	end

	if useProcessor then
		local types = Enum.TooltipDataType
		if types.Item then TooltipDataProcessor.AddTooltipPostCall(types.Item, OnItem) end
		if types.Unit then TooltipDataProcessor.AddTooltipPostCall(types.Unit, OnUnit) end
	end

	F:RegisterEvent("ADDON_LOADED", DressAll) -- tooltips of the game's load-on-demand parts
end

-- tooltipQuality / tooltipClass changed: rims repainted now; names take effect on the next
-- tooltip (the game colours line 1 again each time).
function Tooltips.Refresh(_, saved)
	db = saved
	for _, box in pairs(boxes) do PaintRim(box) end
end

F.Skins:Register("tooltips", Tooltips, {section = "tooltips",
	defaults = {
		tooltipQuality = true, -- an item tooltip's rim in the item's quality colour
		tooltipClass = true, -- a player's name in the class colour
	},
	options = function(P, row, Skins)
		P:Check{"tooltipQuality", F.L.OPT_SKIN_TOOLTIP_QUALITY, parent = row,
			apply = function() Skins:Refresh("tooltips") end}
		P:Check{"tooltipClass", F.L.OPT_SKIN_TOOLTIP_CLASS, parent = row,
			apply = function() Skins:Refresh("tooltips") end}
	end})
