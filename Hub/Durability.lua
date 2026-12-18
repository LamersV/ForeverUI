--[[
	Durability: percentage on the character window's item slots, and a warning
	when any equipped item drops to the threshold (once per drop, again after a repair).
	Repair cost, also away from a merchant: of each damaged item in its tooltip, of everything
	in the tooltip of the bag window's money and in the warning.
--]]

local _, F = ...
local ns = F.Hub
local L = ns.L

F.AddStrings({
	-- equipment
	REPAIR_ITEM = "Repair",
	REPAIR_TOTAL = "Repairing everything (about)",
	REPAIR_ABOUT = "Repair: about %s.",
	DURABILITY_LOW = "Low durability: an item is at %d%%. Repair soon!",
}, {
	REPAIR_ITEM = "Reparo",
	REPAIR_TOTAL = "Reparar tudo (aprox.)",
	REPAIR_ABOUT = "Reparo: cerca de %s.",
	DURABILITY_LOW = "Durabilidade baixa: um item está com %d%%. Repare logo!",
})

local Durability = ns:NewModule("Durability")

local SLOTS = {"HeadSlot", "ShoulderSlot", "ChestSlot", "WaistSlot", "LegsSlot", "FeetSlot", "WristSlot",
	"HandsSlot", "MainHandSlot", "SecondaryHandSlot", "RangedSlot"}

local slotIDs = {} -- slot name -> inventory slot id (only slots this client has)
local labels = {} -- slot name -> font string on the character window
local settings
local warned = false

local function Percent(slotID)
	local current, maximum = GetInventoryItemDurability(slotID)
	if current and maximum and maximum > 0 then
		return current / maximum * 100
	end
end

local function Color(percent)
	if percent > 50 then
		return 0.2, 1, 0.2
	elseif percent > settings.threshold then
		return 1, 0.82, 0
	end
	return 1, 0.25, 0.2
end

local function UpdateLabels()
	if not (CharacterFrame and CharacterFrame:IsShown()) then return end
	for name, slotID in pairs(slotIDs) do
		local button = _G["Character" .. name]
		local percent = settings.show and Percent(slotID)
		local label = labels[name]
		if percent and percent < 100 and button then
			if not label then
				-- small and outlined at the bottom, like the item level at the top right
				-- (ItemSlots.lua): both stay inside the icon, clear of each other
				label = button:CreateFontString(nil, "OVERLAY")
				F.Theme.IconText(label, 11)
				label:SetPoint("BOTTOM", 0, 2)
				labels[name] = label
			end
			label:SetFormattedText("%d%%", math.floor(percent))
			label:SetTextColor(Color(percent))
			label:Show()
		elseif label then
			label:Hide()
		end
	end
end

--[[ Repair cost ]]--

-- The game gives each damaged item's repair cost in its tooltip data ("repairCost"), also far
-- from a merchant. The sum is an estimate: a merchant's reputation discount is not counted.
local IsSecret = F.IsSecret
local costCache -- the total, or false when it cannot be told; nil: to read again

local function DataCost(data)
	local cost = type(data) == "table" and data.repairCost
	if type(cost) == "number" and not IsSecret(cost) then return cost end
end

local function Damaged(current, maximum)
	return type(current) == "number" and type(maximum) == "number" and current < maximum
end

-- Every damaged item, equipped and in the bags (a full repair at a merchant also takes these).
function Durability:RepairCost()
	if costCache ~= nil then return costCache or nil end
	costCache = false
	if not (C_TooltipInfo and C_TooltipInfo.GetInventoryItem) then return nil end
	local total, damaged, known = 0, false, false
	local function Add(ok, data)
		damaged = true
		local cost = ok and DataCost(data)
		if cost then
			total, known = total + cost, true
		end
	end
	for slot = 1, INVSLOT_LAST_EQUIPPED or 19 do
		if Damaged(GetInventoryItemDurability(slot)) then
			Add(pcall(C_TooltipInfo.GetInventoryItem, "player", slot))
		end
	end
	local bagDurability = C_Container and C_Container.GetContainerItemDurability
	if bagDurability and C_TooltipInfo.GetBagItem then
		for bag = 0, NUM_BAG_SLOTS or 4 do
			for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
				if Damaged(bagDurability(bag, slot)) then
					Add(pcall(C_TooltipInfo.GetBagItem, bag, slot))
				end
			end
		end
	end
	-- nothing damaged costs nothing; damaged items without a cost in their data: unknown
	if damaged and not known then return nil end
	costCache = total
	return total
end

-- The cost of one item, under its tooltip (bags and character window).
function Durability:AddItemRepair(tooltip, data)
	-- (the main tooltips only: not the comparison ones beside them)
	if not settings.repairCost or (tooltip ~= GameTooltip and tooltip ~= ItemRefTooltip) then return end
	local cost = DataCost(data)
	if cost and cost > 0 then
		tooltip:AddDoubleLine(L.REPAIR_ITEM, GetMoneyString(cost, true), 1, 0.82, 0, 1, 1, 1)
	end
end

-- The total, in the tooltip of the money on the bag window.
function Durability:AddTooltipTotal(tooltip)
	if not settings.repairCost then return end
	local cost = self:RepairCost()
	if cost and cost > 0 then
		tooltip:AddLine(" ")
		tooltip:AddDoubleLine(L.REPAIR_TOTAL, GetMoneyString(cost, true), 1, 0.82, 0, 1, 1, 1)
	end
end

local function CheckWarning()
	if not settings.warn then return end
	local lowest
	for _, slotID in pairs(slotIDs) do
		local percent = Percent(slotID)
		if percent and (not lowest or percent < lowest) then
			lowest = percent
		end
	end
	if lowest and lowest <= settings.threshold then
		if not warned then
			warned = true
			local text = L.DURABILITY_LOW:format(math.floor(lowest))
			local cost = settings.repairCost and Durability:RepairCost()
			if cost and cost > 0 then
				text = text .. " " .. L.REPAIR_ABOUT:format(GetMoneyString(cost, true))
			end
			ns:Print("|cffff6040" .. text .. "|r")
			if UIErrorsFrame then
				UIErrorsFrame:AddMessage(text, 1, 0.35, 0.2)
			end
		end
	else
		warned = false
	end
end

function Durability:Refresh()
	UpdateLabels()
	CheckWarning()
end

function Durability:OnInitialize()
	settings = ns.db.durability
end

function Durability:OnLogin()
	for _, name in ipairs(SLOTS) do
		local ok, slotID = pcall(GetInventorySlotInfo, name)
		if ok and slotID then
			slotIDs[name] = slotID
		end
	end

	ns:RegisterEvent("UPDATE_INVENTORY_DURABILITY", function()
		costCache = nil
		ns:Defer("durability", function() Durability:Refresh() end)
	end)
	ns:RegisterEvent("PLAYER_EQUIPMENT_CHANGED", function()
		costCache = nil
		ns:Defer("durability", function() Durability:Refresh() end)
	end)
	-- damaged items moved into or out of the bags
	ns:RegisterEvent("BAG_UPDATE_DELAYED", function() costCache = nil end)
	if CharacterFrame then
		CharacterFrame:HookScript("OnShow", UpdateLabels)
	end
	CheckWarning()
end
