--[[
	Item level on each slot of the character window and of the inspect window, in
	the item's quality color, in the slot's top right corner (Durability.lua writes the
	durability at the bottom, centred); and the average item level of the gear worn, on a
	line of its own under the "class, level" line of each window.

	The average: the player's is the game's (GetAverageItemLevel, equipped), another player's
	the game's too where the client has it (C_PaperDollInfo.GetInspectItemLevel), else
	ours with the game's rule: every slot but shirt and tabard, an empty one counting 0, a
	two-handed weapon with nothing in the off hand counting twice.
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
local L = ns.L

F.AddStrings({
	-- automation
	AVG_ITEM_LEVEL = "Average item level",
	DECIMAL_MARK = ".",
}, {
	AVG_ITEM_LEVEL = "Nível de item médio",
	DECIMAL_MARK = ",",
})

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
			label.Level:SetTextColor(F.Theme.RGBA("text"))
		end
	else
		label.Level:SetText("")
		label.tag:Hide()
	end

end


--[[ Average item level ]]--

-- the slots the average counts (the ranged one only where the client has it)
local AVERAGE_SLOTS = {1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17}
if INVSLOT_RANGED then AVERAGE_SLOTS[#AVERAGE_SLOTS + 1] = INVSLOT_RANGED end
local MAIN_HAND, OFF_HAND = INVSLOT_MAINHAND or 16, INVSLOT_OFFHAND or 17
local TWO_HANDED = {INVTYPE_2HWEAPON = true}

local GetItemInfoInstant = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
local RETRY_DELAY, RETRIES = 0.5, 6 -- an item the client hasn't loaded yet: asked again

-- ours: nil while a worn item's level is not known yet (asked again later)
local function ComputeAverage(unit)
	local total = 0
	for _, slot in ipairs(AVERAGE_SLOTS) do
		local link = GetInventoryItemLink(unit, slot)
		if link then
			local level = GetDetailedItemLevelInfo(link)
			if type(level) ~= "number" then return nil end
			total = total + level
			if slot == MAIN_HAND and not GetInventoryItemLink(unit, OFF_HAND) then
				local equipLoc = GetItemInfoInstant and select(4, GetItemInfoInstant(link))
				if TWO_HANDED[equipLoc] then total = total + level end
			end
		elseif GetInventoryItemTexture(unit, slot) then
			return nil -- (worn, but the link isn't here yet: an inspect still arriving)
		end
	end
	return total / #AVERAGE_SLOTS
end

local function Average(unit)
	if UnitIsUnit(unit, "player") and GetAverageItemLevel then
		local _, equipped = GetAverageItemLevel()
		if type(equipped) == "number" and equipped > 0 then return equipped end
	elseif C_PaperDollInfo and C_PaperDollInfo.GetInspectItemLevel then
		local level = C_PaperDollInfo.GetInspectItemLevel(unit)
		if type(level) == "number" and level > 0 then return level end
	end
	return ComputeAverage(unit)
end

local averages = {} -- "player" / "inspect" -> {text, levelText, unit(), pending, retries}

local function Line(key, parent, levelText)
	local line = averages[key]
	if not line and parent and levelText then
		line = {text = F.Theme.Text(parent, "Body"), levelText = levelText}
		line.text:SetJustifyH("CENTER")
		line.text:SetPoint("TOP", levelText, "BOTTOM", 0, -2)
		averages[key] = line
	end
	return line
end

local function ShowAverage(key, unit)
	local line = averages[key]
	if not line then return end
	line.pending = nil
	if not (settings.avgItemLevel and unit and UnitExists(unit)) then
		line.text:SetText("")
		return
	end
	local level = Average(unit)
	if not level then
		-- (an item not loaded yet: asked again a few times, the line empty meanwhile)
		line.text:SetText("")
		line.retries = (line.retries or 0) + 1
		if line.retries <= RETRIES then
			C_Timer.After(RETRY_DELAY, function() ShowAverage(key, line.unit()) end)
		end
		return
	end
	line.retries = 0
	-- one decimal, with the client's decimal mark (a comma in Portuguese)
	local value = ("%.1f"):format(level)
	if L.DECIMAL_MARK ~= "." then value = value:gsub("%.", L.DECIMAL_MARK) end
	line.text:SetText(F.Theme.Paint("gold", L.AVG_ITEM_LEVEL) .. " " .. F.Theme.Paint("text", value))
end

-- once per frame, however many slots update in it
local function QueueAverage(key)
	local line = averages[key]
	if not line or line.pending then return end
	line.pending = true
	line.retries = 0
	C_Timer.After(0, function() ShowAverage(key, line.unit()) end)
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
	QueueAverage("player")
	QueueAverage("inspect")
end

function ItemSlots:OnInitialize()
	settings = ns.db.qol
end

function ItemSlots:OnLogin()
	local player = Line("player", _G.PaperDollLevelInfo, _G.CharacterLevelText)
	if player then
		player.unit = function() return "player" end
		_G.PaperDollLevelInfo:HookScript("OnShow", function() QueueAverage("player") end)
		-- (the game's average changes with gear swapped while the window is closed)
		ns:RegisterEvent("PLAYER_EQUIPMENT_CHANGED", function() QueueAverage("player") end)
	end
	if PaperDollItemSlotButton_Update then
		hooksecurefunc("PaperDollItemSlotButton_Update", function(button)
			Fill(button, "player")
			QueueAverage("player")
		end)
	end

	local function HookInspect()
		if not InspectPaperDollItemSlotButton_Update then return false end
		local inspect = Line("inspect", _G.InspectPaperDollFrame, _G.InspectLevelText)
		if inspect then inspect.unit = function() return InspectFrame and InspectFrame.unit end end
		hooksecurefunc("InspectPaperDollItemSlotButton_Update", function(button)
			local unit = InspectFrame and InspectFrame.unit
			if unit then
				Fill(button, unit)
				QueueAverage("inspect")
			end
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
