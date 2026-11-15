-- luacheck configuration: tools/lint.ps1 runs it on every .lua file of the addon.
--
-- The point is the class of bug only the game would show: a local used before the line that
-- defines it reads a global of the same name (nil). Every global the addon reads is listed in
-- read_globals; a new name luacheck calls "undefined" is either a WoW API to add here (after
-- checking it exists in this client) or a mistake in the code.

std = "lua51"
max_line_length = false
exclude_files = {"tools/**"}
ignore = {
	"212", -- unused argument: event handlers and callbacks receive more than they use
}

-- written by the addon
globals = {
	"ForeverHub", "ForeverHubDB", "SLASH_FOREVERHUB1", "SLASH_FOREVERHUB2", "SlashCmdList", "ForeverHub_OnCompartmentClick", "ForeverHub_OnCompartmentEnter", "ForeverHub_OnCompartmentLeave", "seterrorhandler",
}

-- read: the WoW API and Blizzard frames/strings the addon uses
read_globals = {
	"ClearCursor", "GetCursorInfo",
	"AcceptResurrect", "ALT_KEY_TEXT", "Ambiguate", "ATTACHMENTS_MAX_RECEIVE", "AttemptToSaveBindings",
	"AuctionFrame", "AuctionHouseFrame", "BACKPACK_TOOLTIP", "BackpackTokenFrame", "BAGSLOT", "BANK",
	"BANK_CONTAINER", "BankButtonIDToInvSlotID", "BankFrame", "bit", "BreakUpLargeNumbers",
	"BugGrabber", "ButtonFrameTemplate_HideButtonBar", "ButtonFrameTemplate_HidePortrait",
	"BuyMerchantItem", "C_AddOnProfiler", "C_AddOns", "C_Bank", "C_Container", "C_CreatureInfo",
	"C_CurrencyInfo", "C_CVar", "C_FriendList", "C_GuildInfo", "C_Item", "C_KeyBindings", "C_Mail",
	"C_MerchantFrame", "C_NamePlate", "C_NewItems", "C_PartyInfo", "C_QuestLog", "C_Secrets",
	"C_Spell", "C_SpellBook", "C_Texture", "C_Timer", "C_TooltipInfo", "C_TradeSkillUI", "C_UI",
	"C_UnitAuras", "CanDualWield", "CanGuildBankRepair", "CanLootUnit", "CanMerchantRepair",
	"CharacterFrame", "CHAT_FRAME_TEXTURES", "CHAT_FRAMES", "CHAT_MSG_GUILD", "CHAT_MSG_INSTANCE_CHAT",
	"CHAT_MSG_INSTANCE_CHAT_LEADER", "CHAT_MSG_OFFICER", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER",
	"CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_RAID_WARNING", "CHAT_MSG_SAY", "CHAT_MSG_YELL",
	"ChatEdit_InsertLink", "ChatFontNormal", "ChatFrame1", "ChatFrame1Background", "ChatFrame1Tab",
	"ChatFrame2", "ChatFrame_AddMessageEventFilter", "ChatFrameUtil", "ChatTypeInfo",
	"CLASS_ICON_TCOORDS", "CloseBankFrame", "ColorPickerFrame", "Constants",
	"ContainerFrameCombinedBags", "CooldownFrame_Set", "CopyTable", "CreateFrame", "CTRL_KEY_TEXT",
	"CursorHasItem", "CursorUpdate", "date", "debuglocals", "debugstack", "ENCHANTED_TOOLTIP_LINE",
	"Enum", "ERR_NOT_ENOUGH_MONEY", "EventRegistry", "ExpandCurrencyList", "FCF_OpenNewWindow",
	"FCF_OpenTemporaryWindow", "FCFDock_GetSelectedWindow", "FCFDock_SelectWindow",
	"FCFDock_UpdateTabs", "FCFTab_UpdateColors", "floor", "GameEvent", "GameFontDisable",
	"GameFontHighlight", "GameFontHighlightSmall", "GameTooltip", "GameTooltip_AddInstructionLine",
	"GameTooltip_AddNormalLine", "GameTooltip_Hide", "GameTooltip_SetTitle", "GENERAL_CHAT_DOCK",
	"GeneralDockManager", "GetActionInfo", "GetAddOnMemoryUsage", "GetBackpackCurrencyInfo",
	"GetBankSlotCost", "GetBindingAction", "GetBindingKey", "GetBindingText", "GetBuildInfo",
	"GetCallstackHeight", "GetCameraZoom", "GetChannelList", "GetChatWindowInfo",
	"GetCurrencyListInfo", "GetCurrencyListLink", "GetCurrencyListSize", "GetCurrentBindingSet",
	"GetCursorPosition", "GetCVar", "GetCVarBool", "GetCVarDefault", "GetDetailedItemLevelInfo",
	"GetErrorCallstackHeight", "geterrorhandler", "GetFileIDFromPath", "GetFramerate",
	"GetGuildBankWithdrawMoney", "GetGuildRosterInfo", "GetInboxHeaderInfo", "GetInboxItem",
	"GetInboxItemLink", "GetInboxNumItems", "GetInstanceInfo", "GetInventoryItemCount",
	"GetInventoryItemDurability", "GetInventoryItemID", "GetInventoryItemLink",
	"GetInventoryItemTexture", "GetInventorySlotInfo", "GetItemCount", "GetItemIcon", "GetItemInfo",
	"GetItemInfoInstant", "GetItemSpell", "GetItemStats", "GetLocale", "GetLootSlotInfo",
	"GetLootSlotLink", "GetLootSlotType", "GetLootSourceInfo", "GetMacroSpell",
	"GetMaxLevelForPlayerExpansion", "GetMerchantItemID", "GetMerchantItemInfo", "GetMerchantItemLink",
	"GetMerchantItemMaxStack", "GetMerchantNumItems", "GetMinimapShape", "GetMoney", "GetMoneyString",
	"GetNetStats", "GetNumBankSlots", "GetNumGroupMembers", "GetNumGuildMembers", "GetNumLootItems",
	"GetNumQuestChoices", "GetNumSubgroupMembers", "GetNumTalentTabs", "GetPetHappiness",
	"GetPlayerInfoByGUID", "GetProfessionInfo", "GetProfessions", "GetQuestDifficultyColor",
	"GetQuestItemInfo", "GetQuestItemLink", "GetQuestLogRewardXP", "GetQuestLogTitle", "GetRealmName",
	"GetRealZoneText", "GetRepairAllCost", "GetSpellInfo", "GetSpellPowerCost", "GetSpellTexture",
	"GetTalentTabInfo", "GetTime", "GetWeaponEnchantInfo", "GetXPExhaustion",
	"HandleModifiedItemClick", "HasKey", "HideUIPanel", "hooksecurefunc", "InboxFrame",
	"InCombatLockdown", "InspectFrame", "InspectPaperDollItemSlotButton_Update", "InviteUnit",
	"INVSLOT_LAST_EQUIPPED", "IsAltKeyDown", "IsBuiltinChatWindow", "IsControlKeyDown",
	"IsEquippableItem", "IsInGroup", "IsInGuild", "IsInInstance", "IsInRaid", "IsModifiedClick",
	"IsMounted", "IsPlayerSpell", "issecretvalue", "IsShiftKeyDown", "IsSpellKnown",
	"IsXPUserDisabled", "ITEM_DISENCHANT_NOT_DISENCHANTABLE", "ITEM_LEVEL", "ITEM_QUALITY_COLORS",
	"ITEM_UNIQUE", "ITEM_UNIQUE_MULTIPLE", "ItemRefTooltip", "KEYRING_CONTAINER",
	"KeyRingButtonIDToInvSlotID", "LE_PARTY_CATEGORY_HOME", "LE_PARTY_CATEGORY_INSTANCE", "LeaPlusDB",
	"LOCKED", "LootSlot", "MailFrame", "MAX_PLAYER_LEVEL", "MAX_WATCHED_TOKENS", "MAXIMUM", "MenuUtil",
	"MerchantFrame", "MinimalSliderWithSteppersMixin", "Minimap", "MINIMUM", "Mixin", "NUM_BAG_SLOTS",
	"NUM_BANKBAGSLOTS", "NUM_CHAT_WINDOWS", "NUM_CONTAINER_FRAMES", "NUM_TOTAL_EQUIPPED_BAG_SLOTS",
	"ObjectiveTrackerBlockMixin", "PaperDollItemSlotButton_Update", "PetFrame", "PickupBagFromSlot",
	"PlaySound", "PROFESSIONS_FISHING", "ProfessionsFrame", "PurchaseSlot", "PutItemInBag",
	"QUEST_TRACKER_MODULE", "QuestInfoFrame", "QuestInfoRewardsFrame", "QuestLog_Update",
	"QuestLogQuests_Update", "QUESTS_DISPLAYED", "QuestScrollFrame", "RAID_CLASS_COLORS",
	"RepairAllItems", "SaveBindings", "ScriptErrorsFrame", "securecallfunction", "SELECTED_CHAT_FRAME",
	"SELL_PRICE", "SendMailFrame", "SendMailNameEditBox", "SendMailSubjectEditBox", "SetBinding",
	"SetCurrencyBackpack", "SetCVar", "SetItemButtonCount", "SetItemButtonDesaturated",
	"SetItemButtonQuality", "SetItemButtonTexture", "SetPortraitTexture", "Settings", "SettingsPanel",
	"SetUnitCursorTexture", "SHIFT_KEY_TEXT", "SOUNDKIT", "StackSplitFrame", "StaticPopupDialogs",
	"strsplit", "strtrim", "TakeInboxItem", "TakeInboxMoney", "time", "tinsert", "ToggleCharacter",
	"TokenFrame", "TooltipDataProcessor", "TradeFrame", "tremove", "UIErrorsFrame", "UIParent",
	"UISpecialFrames", "UNIT_SKINNABLE_LEATHER", "UnitAffectingCombat", "UnitBuff", "UnitCanAttack",
	"UnitChannelInfo", "UnitClass", "UnitCreatureType", "UnitExists", "UnitFactionGroup", "UnitGUID",
	"UnitInVehicle", "UnitIsDead", "UnitIsDeadOrGhost", "UnitIsGameObject", "UnitIsInInteractRange",
	"UnitIsInteractable", "UnitIsPlayer", "UnitIsTapDenied", "UnitIsUnit", "UnitLevel", "UnitName",
	"UnitOnTaxi", "UnitXP", "UnitXPMax", "UpdateAddOnMemoryUsage", "wipe", "WorldFrame",
	"WOW_PROJECT_ID",
}
