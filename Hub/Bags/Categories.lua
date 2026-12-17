--[[
	Bags - item categories of the view by type (Container.lua, settings.byType)

	Categories.Classify(item, quality, questInfo) -> key, classID, subClassID
	  item       an itemID or an item link
	  quality    the item's quality (nil: unknown)
	  questInfo  C_Container.GetContainerItemQuestInfo of the slot, only at the live bags
	A pure function: the class comes from C_Item.GetItemInfoInstant, which answers at once (no
	item data to wait for). A quest item (by its quest info) is never junk; then the poor quality
	wins over the class; an item the client does not describe is "misc".

	Categories.order: the keys in the order the window shows them ("free" is the view's own: one
	empty slot per bag type, Container.lua).
--]]

local _, F = ...
local ns = F.Hub

local Categories = {}
ns.BagCategories = Categories

F.AddStrings({
	BAGCAT_GEAR = "Equipment",
	BAGCAT_CONSUMABLE = "Consumables",
	BAGCAT_MATERIALS = "Materials",
	BAGCAT_RECIPE = "Recipes",
	BAGCAT_QUEST = "Quest",
	BAGCAT_CONTAINER = "Bags and ammo",
	BAGCAT_MISC = "Miscellaneous",
	BAGCAT_JUNK = "Junk",
	BAGCAT_FREE = "Free",
	BYTYPE_OPT_INVENTORY = "Organize by type: inventory",
	BYTYPE_OPT_BANK = "Organize by type: bank",
	BYTYPE_OPT_TIP = "The items in sections (equipment, consumables, materials...), and the free space in one slot per kind of bag. Off: bag by bag, as they are in the bags. The window's toolbar button switches it too.",
	BYTYPE_VIEW_TYPE = "View: by type",
	BYTYPE_VIEW_BAG = "View: by bag",
	BYTYPE_TO_BAG = "Click to see the items bag by bag, as they are in the bags.",
	BYTYPE_TO_TYPE = "Click to see the items in sections by type: equipment, consumables, materials...",
}, {
	BAGCAT_GEAR = "Equipamento",
	BAGCAT_CONSUMABLE = "Consumíveis",
	BAGCAT_MATERIALS = "Materiais",
	BAGCAT_RECIPE = "Receitas",
	BAGCAT_QUEST = "Missão",
	BAGCAT_CONTAINER = "Bolsas e munição",
	BAGCAT_MISC = "Diversos",
	BAGCAT_JUNK = "Lixo",
	BAGCAT_FREE = "Livres",
	BYTYPE_OPT_INVENTORY = "Organizar por tipo: inventário",
	BYTYPE_OPT_BANK = "Organizar por tipo: banco",
	BYTYPE_OPT_TIP = "Os itens em seções (equipamento, consumíveis, materiais...) e os espaços livres num espaço só por tipo de bolsa. Desligado: bolsa por bolsa, como estão nas bolsas. O botão na barra da janela também alterna.",
	BYTYPE_VIEW_TYPE = "Visão: por tipo",
	BYTYPE_VIEW_BAG = "Visão: por bolsa",
	BYTYPE_TO_BAG = "Clique para ver os itens bolsa por bolsa, como estão nas bolsas.",
	BYTYPE_TO_TYPE = "Clique para ver os itens em seções por tipo: equipamento, consumíveis, materiais...",
})

local GetItemInfoInstant = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
local ItemClass = Enum.ItemClass or {}

Categories.order = {"gear", "consumable", "materials", "recipe", "quest", "container", "misc", "junk", "free"}

-- item class -> category (Enum.ItemClass, with the numbers when a client lacks a name)
local BY_CLASS = {
	[ItemClass.Weapon or 2] = "gear",
	[ItemClass.Armor or 4] = "gear",
	[ItemClass.Consumable or 0] = "consumable",
	[ItemClass.Tradegoods or 7] = "materials",
	[ItemClass.Reagent or 5] = "materials",
	[ItemClass.Gem or 3] = "materials",
	[ItemClass.ItemEnhancement or 8] = "materials",
	[ItemClass.Recipe or 9] = "recipe",
	[ItemClass.Questitem or 12] = "quest",
	[ItemClass.Container or 1] = "container",
	[ItemClass.Projectile or 6] = "container",
	[ItemClass.Quiver or 11] = "container",
}
local POOR = Enum.ItemQuality and Enum.ItemQuality.Poor or 0

function Categories.Classify(item, quality, questInfo)
	local classID, subClassID
	if item then
		local _
		_, _, _, _, _, classID, subClassID = GetItemInfoInstant(item)
	end
	if questInfo and (questInfo.isQuestItem or questInfo.questID) then
		return "quest", classID, subClassID
	end
	if quality == POOR then
		return "junk", classID, subClassID
	end
	return classID and BY_CLASS[classID] or "misc", classID, subClassID
end

-- The name of a category, as its title shows it.
function Categories.Name(key)
	return F.L["BAGCAT_" .. key:upper()] or key
end
