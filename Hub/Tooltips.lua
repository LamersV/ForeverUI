--[[
	Tooltip extras: item level of gear, upgrade %, disenchant results (Disenchant.lua),
	item and spell IDs, and the target of the unit under the mouse.
	Unit data can be a "secret" value in this client (combat, instances); those
	are never compared or colored, and the whole unit addition is protected.
--]]

local _, F = ...
local ns = F.Hub
local L = ns.L

F.AddStrings({
	-- options
	UPGRADE_TIP = "Compared to equipped",
	UPGRADE_TIP_SPEC = "Compared to equipped (%s)",
	TIP_ITEM_LEVEL = "Item level",
	UPGRADE_EMPTY_SLOT = "empty slot",
	-- tooltips
	TIP_ITEM_ID = "Item ID",
	TIP_SPELL_ID = "Spell ID",
	TIP_TARGET = "Target: %s",
	TIP_YOU = ">> YOU <<",
}, {
	UPGRADE_TIP = "Comparado ao equipado",
	UPGRADE_TIP_SPEC = "Comparado ao equipado (%s)",
	TIP_ITEM_LEVEL = "Nível do item",
	UPGRADE_EMPTY_SLOT = "espaço vazio",
	TIP_ITEM_ID = "ID do item",
	TIP_SPELL_ID = "ID do feitiço",
	TIP_TARGET = "Alvo: %s",
	TIP_YOU = ">> VOCÊ <<",
})

local T = F.Theme

local Tooltips = ns:NewModule("Tooltips")

local IsSecret = F.IsSecret
local settings

local function IsMainTooltip(tooltip)
	return tooltip == GameTooltip or tooltip == ItemRefTooltip
end

-- (the left colour of a double line is unpacked: only the last argument gives all of T.RGBA)
local function AddID(tooltip, label, id)
	if not settings.ids or not IsMainTooltip(tooltip) or id == nil or IsSecret(id) then return end
	local r, g, b = T.RGBA("textMuted")
	tooltip:AddDoubleLine(label, tostring(id), r, g, b, T.RGBA("text"))
end

-- Item level of gear (classic tooltips do not show it). Every item has one, but on bags,
-- shirts, tabards and ammo it means nothing, and level 1 is starting or joke gear.
local GetDetailedItemLevelInfo = C_Item and C_Item.GetDetailedItemLevelInfo or GetDetailedItemLevelInfo
local GetItemInfoInstant = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
local NO_LEVEL = {
	INVTYPE_BAG = true, INVTYPE_QUIVER = true, INVTYPE_TABARD = true, INVTYPE_BODY = true,
	INVTYPE_AMMO = true, INVTYPE_NON_EQUIP = true, INVTYPE_NON_EQUIP_IGNORE = true,
}
local LEVEL_PREFIX = type(ITEM_LEVEL) == "string" and ITEM_LEVEL:match("^(.-)%%d") or nil

local function AddItemLevel(tooltip, data)
	if not settings.itemLevel or not IsMainTooltip(tooltip) then return end
	local _, link = tooltip:GetItem()
	if not link or IsSecret(link) then return end
	local equipLoc = select(4, GetItemInfoInstant(link))
	if not equipLoc or equipLoc == "" or NO_LEVEL[equipLoc] then return end
	local level = GetDetailedItemLevelInfo and GetDetailedItemLevelInfo(link)
	if not level or level <= 1 then return end
	-- the game may already write it
	if LEVEL_PREFIX and LEVEL_PREFIX ~= "" and data and type(data.lines) == "table" then
		for _, line in ipairs(data.lines) do
			local text = line.leftText
			if type(text) == "string" and not IsSecret(text) and text:find(LEVEL_PREFIX, 1, true) == 1 then return end
		end
	end
	local r, g, b = T.RGBA("title")
	tooltip:AddDoubleLine(L.TIP_ITEM_LEVEL, tostring(level), r, g, b, T.RGBA("text"))
end

-- How the item compares with what is equipped in the same slot, and the talent tree the
-- estimate follows.
local function AddUpgrade(tooltip)
	if not ns.db.bags.upgrade or not IsMainTooltip(tooltip) or not ns.Upgrade then return end
	local _, link = tooltip:GetItem()
	if not link or IsSecret(link) then return end
	local text, r, g, b = ns.Upgrade:Format(ns.Upgrade:Compare(link))
	if text then
		if text == "+" then
			text = L.UPGRADE_EMPTY_SLOT
		end
		local spec = ns.Upgrade:SpecName()
		local tr, tg, tb = T.RGBA("title")
		tooltip:AddDoubleLine(spec and L.UPGRADE_TIP_SPEC:format(spec) or L.UPGRADE_TIP, text, tr, tg, tb, r, g, b)
	end
end

local function AddDisenchant(tooltip)
	if not IsMainTooltip(tooltip) or not ns.Disenchant then return end
	local _, link = tooltip:GetItem()
	ns.Disenchant:AddTooltip(tooltip, link)
end

local function OnItem(tooltip, data)
	AddItemLevel(tooltip, data)
	AddUpgrade(tooltip)
	AddDisenchant(tooltip)
	AddID(tooltip, L.TIP_ITEM_ID, data and data.id)
	if ns.Durability and ns.Durability.AddItemRepair then ns.Durability:AddItemRepair(tooltip, data) end
end

local function OnSpell(tooltip, data)
	AddID(tooltip, L.TIP_SPELL_ID, data and data.id)
end

local function AddTargetLine(tooltip)
	local _, unit = tooltip:GetUnit()
	if not unit or IsSecret(unit) then return end
	local target = unit .. "target"
	if not UnitExists(target) then return end

	local text
	if UnitIsUnit(target, "player") then
		text = T.Paint("danger", L.TIP_YOU)
	else
		local name = UnitName(target)
		if not name or IsSecret(name) then return end
		local _, class = UnitClass(target)
		local color = UnitIsPlayer(target) and class and not IsSecret(class) and RAID_CLASS_COLORS[class]
		text = color and color:WrapTextInColorCode(name) or name
	end
	local r, g, b = T.RGBA("title")
	tooltip:AddLine(L.TIP_TARGET:format(text), r, g, b)
end

local function OnUnit(tooltip)
	if settings.targetOfTarget and IsMainTooltip(tooltip) then
		pcall(AddTargetLine, tooltip) -- secret values raise errors when tested; then the line is skipped
	end
end

function Tooltips:OnInitialize()
	settings = ns.db.tooltip
end

-- Where tooltips go (settings.anchor): "default" is the game's fixed corner; "cursor" puts
-- every tooltip the game anchors to that corner (the world, unit frames, most panels) next
-- to the mouse instead. ForeverUI's own hover tooltips (chat links, quest areas on the map)
-- call GameTooltip_SetDefaultAnchor too, so one choice moves them all alike. Tooltips the
-- game ties to a button (ANCHOR_RIGHT and the like) stay beside that button.
local CURSOR_X, CURSOR_Y = 12, 4

-- (a forbidden tooltip raises an error on any call but IsForbidden: left where the game put it)
local function AfterDefaultAnchor(tooltip, parent)
	if not settings or settings.anchor ~= "cursor" or type(tooltip) ~= "table" or not tooltip.SetOwner then return end
	if tooltip.IsForbidden and tooltip:IsForbidden() then return end
	tooltip:SetOwner(parent or UIParent, "ANCHOR_CURSOR_RIGHT", CURSOR_X, CURSOR_Y)
end

hooksecurefunc("GameTooltip_SetDefaultAnchor", AfterDefaultAnchor)

function Tooltips:OnLogin()
	if not (TooltipDataProcessor and Enum.TooltipDataType) then return end
	local types = Enum.TooltipDataType
	TooltipDataProcessor.AddTooltipPostCall(types.Item, ns:Track("tooltip:item", OnItem))
	local spell = ns:Track("tooltip:spell", OnSpell)
	TooltipDataProcessor.AddTooltipPostCall(types.Spell, spell)
	if types.UnitAura then
		TooltipDataProcessor.AddTooltipPostCall(types.UnitAura, spell)
	end
	TooltipDataProcessor.AddTooltipPostCall(types.Unit, ns:Track("tooltip:unit", OnUnit))
end
