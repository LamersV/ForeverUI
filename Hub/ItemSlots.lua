--[[
	Item level on each slot of the character window and of the inspect window, in
	the item's quality color, in the slot's top right corner (Durability.lua writes the
	durability at the bottom, centred).
--]]

local _, F = ...
local ns = F.Hub

local ItemSlots = ns:NewModule("ItemSlots")

local GetDetailedItemLevelInfo = C_Item and C_Item.GetDetailedItemLevelInfo or GetDetailedItemLevelInfo
local GetItemInfo = C_Item and C_Item.GetItemInfo or GetItemInfo

-- shirt, tabard and ammo have no level worth showing
local SKIP = {[0] = true, [4] = true, [19] = true}

-- the game's number font (ARIALN on Latin clients), small: a slot is 37 across
local LEVEL_SIZE = 13

local settings
local labels = {} -- slot button -> {Level}

local function Labels(button)
	local label = labels[button]
	if not label then
		label = {}
		-- the top right corner, small and outlined: the bottom holds the durability
		-- (Durability.lua); both stay inside the icon, clear of each other
		label.Level = button:CreateFontString(nil, "OVERLAY")
		F.Theme.IconText(label.Level, LEVEL_SIZE)
		label.Level:SetJustifyH("RIGHT")
		label.Level:SetPoint("TOPRIGHT", -3, -3)
		label.tag = F.Theme.IconTag(label.Level) -- (the quality colour on a dark tag)
		labels[button] = label
	end
	return label
end

local function Fill(button, unit)
	local slot = button:GetID()
	-- the bag bar buttons go through the same update (with their bag slot IDs, above 19)
	if not slot or SKIP[slot] or slot > (INVSLOT_LAST_EQUIPPED or 19) then return end
	local label = Labels(button)
	local link = settings.slotLevels and GetInventoryItemLink(unit, slot)
	local level = link and GetDetailedItemLevelInfo(link)
	if type(level) == "number" and level > 1 then
		local quality = select(3, GetItemInfo(link))
		local color = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
		label.Level:SetText(level)
		label.tag:Show()
		if color then
			label.Level:SetTextColor(color.r, color.g, color.b)
		else
			label.Level:SetTextColor(1, 1, 1)
		end
	else
		label.Level:SetText("")
		label.tag:Hide()
	end

end

local function UpdateCharacter()
	for _, name in ipairs({"Head", "Neck", "Shoulder", "Back", "Chest", "Wrist", "Hands", "Waist", "Legs",
		"Feet", "Finger0", "Finger1", "Trinket0", "Trinket1", "MainHand", "SecondaryHand", "Ranged"}) do
		local button = _G["Character" .. name .. "Slot"]
		if button then Fill(button, "player") end
	end
end

function ItemSlots:Refresh()
	UpdateCharacter()
end

function ItemSlots:OnInitialize()
	settings = ns.db.qol
end

function ItemSlots:OnLogin()
	if PaperDollItemSlotButton_Update then
		hooksecurefunc("PaperDollItemSlotButton_Update", function(button) Fill(button, "player") end)
	end

	local function HookInspect()
		if not InspectPaperDollItemSlotButton_Update then return false end
		hooksecurefunc("InspectPaperDollItemSlotButton_Update", function(button)
			local unit = InspectFrame and InspectFrame.unit
			if unit then Fill(button, unit) end
		end)
		return true
	end
	if not HookInspect() then
		local function OnLoaded(_, name)
			if name == "Blizzard_InspectUI" and HookInspect() then
				ns:UnregisterEvent("ADDON_LOADED", OnLoaded)
			end
		end
		ns:RegisterEvent("ADDON_LOADED", OnLoaded)
	end
end
