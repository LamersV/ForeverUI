-- luacheck configuration: run toolsin\luacheck.exe . from the addon folder.
--
-- The point is the class of bug only the game would show: a local used before the line that
-- defines it reads a global of the same name (nil). Every global the addon reads is listed in
-- read_globals; a new name luacheck calls "undefined" is either a WoW API to add here (after
-- checking it exists in this client) or a mistake in the code.

std = "lua51"
max_line_length = false
exclude_files = {"tools/**", "temp/**"}
ignore = {
	"212", -- unused argument: event handlers and callbacks receive more than they use
	"431", "432", "433", -- shadowing: "self" of a closure inside a method, on purpose
}

-- written by the addon (GetMinimapShape: the square minimap tells other addons its shape;
-- seterrorhandler: the error catcher keeps other addons from replacing it)
globals = {
	"BINDING_HEADER_FOREVERUI", "BINDING_NAME_FOREVERGROUPS_TOGGLE", "ForeverGroups_Toggle",
	"ForeverUI_OnCompartmentClick", "ForeverUI_OnCompartmentEnter", "ForeverUI_OnCompartmentLeave",
	"BINDING_NAME_FOREVERUI_OPTIONS", "ForeverUI_ToggleOptions", "BINDING_NAME_FOREVERUI_INSPECT", "ForeverUI_Inspect",
	"ForeverUICharDB", "ForeverUIDB", "GetMinimapShape", "seterrorhandler", "SLASH_FOREVERMAPWAY1",
	"SLASH_FOREVERUI1", "SLASH_FOREVERUI2", "SlashCmdList",
}

-- read: the WoW API and Blizzard frames/strings the addon uses
read_globals = {
	-- the guild window (Guild/): club streams, news, the game's window toggles
	"BNGetInfo", "BNConnected", "BNFeaturesEnabled", "BNGetNumFriendInvites", "BNAcceptFriendInvite",
	"BNDeclineFriendInvite", "BNSetFriendNote", "BNRemoveFriend", "BNSendFriendInvite", "BNGetNumBlocked",
	"BNGetBlockedInfo", "C_RecentAllies", "SocialUITabType", "SocialUISideWindowType", "ToggleFriendsFrame",
	"LOCALIZED_CLASS_NAMES_FEMALE", "FriendsListUtil",
	"GetInboxText", "HasInboxItem", "DeleteInboxItem", "ReturnInboxItem", "InboxItemCanDelete", "CloseMail",
	"SetSendMailMoney", "SetSendMailCOD", "GetSendMailPrice", "HasSendMailItem", "ClickSendMailItemButton",
	"SetSendMailShowing", "GetInboxInvoiceInfo",
	"AbandonSkill", "UpdateUIPanelPositions", "ToggleProfessionsBook", "SecondsToTime",
	"C_AuctionHouse", "GetServerTime",
	"C_Club", "GetClassInfo", "SetItemRef", "GetNumGuildNews", "QueryGuildNews", "ToggleGuildFrame",
	"ToggleCommunitiesFrame",
	"GetGuildRosterLastOnline", "GetMaxPlayerLevel", "GuildControlGetNumRanks", "CanGuildPromote", "CanGuildDemote",
	"CanGuildRemove", "CanEditPublicNote", "CanGuildInvite", "CanEditMOTD", "CanEditGuildInfo",
	-- (26/11/2026) dungeon run: the loot and reset lines (the DungeonJournal reads them on this client)
	"LOOT_ITEM_SELF", "LOOT_ITEM_SELF_MULTIPLE", "INSTANCE_RESET_SUCCESS", "OpenWorldMap",
	-- (24/11/2026) death log, Enter on dialogs
	"C_DeathRecap", "DeathRecapFrame", "ClearOverrideBindings", "SetOverrideBindingClick", "SetOverrideBinding",
	"GetNumRoutes", "TaxiGetNodeSlot", "TakeTaxiNode", "TaxiNodeOnButtonEnter",
	-- (16/12/2026) the leave button's early landing (blizzard_actionbar/shared/vehicleleavebutton.lua)
	"TaxiRequestEarlyLanding",
	-- (17/12/2026) our damage meter (Meter/): blizzard_apidocumentationgenerated/damagemeterdocumentation.lua,
	-- localizationdocumentation.lua (AbbreviateLargeNumbers takes secrets from addon code)
	"C_DamageMeter", "AbbreviateLargeNumbers",
	"GetLootRollItemInfo",
	"AcceptResurrect", "AddonCompartmentFrame", "ALT_KEY_TEXT", "Ambiguate", "ATTACHMENTS_MAX_RECEIVE", "ATTACK_BUTTON_FLASH_TIME",
	"AttemptToSaveBindings", "AuctionFrame", "AuctionHouseFrame", "BackdropTemplateMixin", "BACKPACK_TOOLTIP",
	"BackpackTokenFrame", "BAGSLOT", "BANK", "BANK_CONTAINER", "BankButtonIDToInvSlotID", "BankFrame", "bit",
	"BNET_CLIENT_WOW", "BNet_GetBNetIDAccount", "BNGetNumFriends", "BreakUpLargeNumbers", "BugGrabber",
	"ButtonFrameTemplate_HideButtonBar", "ButtonFrameTemplate_HidePortrait", "BuyMerchantItem",
	"C_ActionBar", "C_AddOnProfiler", "C_AddOns", "C_EncodingUtil", "RegisterStateDriver", "ReloadUI", "C_AreaPoiInfo", "C_Bank", "C_BattleNet", "C_ChatInfo", "C_ClassColor", "C_Container",
	"C_CreatureInfo", "C_CurrencyInfo", "C_CVar", "C_DeathInfo", "C_Flyout", "PlayerSpellsUtil", "C_FriendList", "C_GameRules", "C_GossipInfo",
	"C_GuildInfo", "C_Item", "C_KeyBindings", "C_LFGList", "C_LFGListRoles", "C_Mail", "C_Map",
	"C_MapExplorationInfo", "C_MerchantFrame", "C_Minimap", "C_NamePlate", "C_Navigation", "SuperTrackedFrame", "C_NewItems", "C_PartyInfo",
	"C_QuestLog", "C_Reputation", "C_Secrets", "C_SkillInfo", "C_SpecializationInfo", "C_Spell", "C_SpellBook", "C_SuperTrack",
	"C_TaxiMap", "C_Texture", "C_Timer", "C_TooltipInfo", "C_TradeSkillUI", "C_Traits", "C_UI", "C_UnitAuras",
	"C_VignetteInfo", "canaccessvalue", "CANCEL", "CanDualWield", "CanGuildBankRepair", "CanLootUnit",
	"CanMerchantRepair", "CharacterFrame", "CHAT_FRAME_TEXTURES", "CHAT_FRAMES", "CHAT_MSG_GUILD",
	"CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER", "CHAT_MSG_OFFICER", "CHAT_MSG_PARTY",
	"CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_RAID_WARNING", "CHAT_MSG_SAY",
	"CHAT_MSG_YELL", "ChatEdit_InsertLink", "ChatFontNormal", "ChatFrame1", "ChatFrame1Background",
	"ChatFrame1Tab", "ChatFrame2", "ChatFrame_AddMessageEventFilter", "ChatFrameMenuButton", "ChatFrameUtil", "ChatTypeInfo",
	"QuickJoinToastButton",
	"CLASS_ICON_TCOORDS", "CLASS_SORT_ORDER", "ClearCursor", "CLOSE", "CloseBankFrame", "ColorPickerFrame",
	"CombatLogGetCurrentEventInfo", "Constants", "ContainerFrameCombinedBags", "CooldownFrame_Set",
	"COPY_CHARACTER_NAME", "CopyTable", "CreateColor", "CreateDataProvider", "CreateFont", "CreateFontFamily", "CreateFrame",
	"CreateScrollBoxListLinearView", "CreateScrollBoxListTreeListView", "CreateTreeDataProvider",
	"CreateVector2D", "CTRL_KEY_TEXT", "CursorHasItem", "CursorUpdate", "date", "debuglocals", "debugprofilestop", "debugstack",
	"DEFAULT_CHAT_FRAME", "DELETE", "EditModeManagerFrame", "ENCHANTED_TOOLTIP_LINE", "Enum", "ERR_CLIENT_LOCKED_OUT", "ERR_NOT_ENOUGH_MONEY", "ERR_NOT_IN_COMBAT", "EventRegistry",
	"EventUtil", "ExpandCurrencyList", "ExpandQuestHeader", "ExpansionLandingPageMinimapButton", "FACTION_ALLIANCE", "FACTION_HORDE",
	"FCF_OpenNewWindow", "FCF_OpenTemporaryWindow", "FCFDock_GetSelectedWindow", "FCFDock_SelectWindow",
	"FCF_Tab_OnClick", "CLOSE_CHAT_WINDOW", -- (the chat tab's click, hooked; the game's "Close Window" menu text)
	"FCFDock_UpdateTabs", "FCFTab_UpdateColors", "floor", "ForeverGroupsCharDB", "ForeverGroupsDB",
	"ForeverHubDB", "ForeverMapCharDB", "ForeverMapDB", "FrameUtil", "GameEvent", "GameFontDisable",
	"GameFontDisableSmall", "GameFontHighlight", "GameFontHighlightMed2", "GameFontHighlightSmall",
	"GameFontNormal", "GameFontNormalMed2", "GameFontNormalSmall", "GameTimeFrame", "GameTooltip",
	"GameTooltip_AddInstructionLine", "GameTooltip_AddNormalLine", "GameTooltip_Hide", "GameTooltip_SetTitle",
	"GENERAL_CHAT_DOCK", "GeneralDockManager", "GetActionInfo", "GetAddOnMemoryUsage",
	"GetBackpackCurrencyInfo", "GetBankSlotCost", "GetBindingAction", "GetBindingKey", "GetBindingText",
	"GetBuildInfo", "GetCallstackHeight", "GetCameraZoom", "GetChannelList", "GetChatWindowInfo",
	"GetCurrencyListInfo", "GetCurrencyListLink", "GetCurrencyListSize", "GetCurrentBindingSet",
	"GetCursorInfo", "GetCursorPosition", "GetCVar", "GetCVarBool", "GetCVarDefault",
	"GetDetailedItemLevelInfo", "GetErrorCallstackHeight", "geterrorhandler", "GetFileIDFromPath",
	"GetFramerate", "GetGameTime", "GetGeneralPlaystyleString", "GetGuildBankWithdrawMoney",
	"GetGuildRosterInfo", "GetGuildInfo", "GetInboxHeaderInfo", "GetInboxItem", "ITEM_SPELL_KNOWN", "MERCHANT_ITEMS_PER_PAGE", "GetSendMailItem", "SendMail", "ATTACHMENTS_MAX_SEND", "GetInboxItemLink", "GetInboxNumItems",
	"GetInstanceInfo", "UnitTokenFromGUID", "GetUnitName", "UnitGroupRolesAssigned", "GetInventoryAlertStatus", "GetInventoryItemCount", "GetInventoryItemDurability", "GetInventoryItemID",
	"GetInventoryItemLink", "GetInventoryItemTexture", "GetInventorySlotInfo", "GetItemCount", "GetItemIcon",
	"GetItemInfo", "GetItemInfoInstant", "GetItemSpell", "GetItemStats", "GetLFGDungeonInfo", "GetLocale",
	"GetLootSlotInfo", "GetLootSlotLink", "GetLootSlotType", "GetLootSourceInfo", "GetMacroSpell", "GetMacroInfo",
	"GetMaxLevelForPlayerExpansion", "GetMerchantItemID", "GetMerchantItemInfo", "GetMerchantItemLink",
	"GetMerchantItemMaxStack", "TaxiNodeCost", "TaxiNodeOnButtonLeave", "DrawOneHopLines", "GetNumMacros", "EditMacro", "CreateMacro", "DeleteMacro", "PickupMacro", "CreateAndInitFromMixin", "IconDataProviderMixin", "IconDataProviderExtraType", "ShowMacroFrame", "CanAffordMerchantItem", "MAX_ITEM_COST", "MERCHANT_HIGH_PRICE_COST", "GetMerchantItemCostInfo", "GetMerchantItemCostItem", "CurrencyContainerUtil", "GetNumBuybackItems", "GetBuybackItemInfo", "GetBuybackItemLink", "BuybackItem", "CloseMerchant", "GetMerchantNumItems", "GetMoney", "GetMoneyString", "GetNetStats",
	"GetNumBankSlots", "GetNumGroupMembers", "GetNumGuildMembers", "GetNumLootItems", "GetNumQuestChoices",
	"GetNumQuestLeaderBoards", "GetNumQuestItemDrops", "GetQuestLogItemDrop", "GetNumSkillLines", "GetNumSubgroupMembers", "GetNumTalentTabs",
	"GetPetHappiness", "GetPlayerFacing", "GetPlayerInfoByGUID", "GetProfessionInfo", "GetProfessions",
	"GetQuestDifficultyColor", "GetQuestGreenRange", "GetQuestItemInfo", "GetQuestItemLink",
	"QuestMapUpdateAllQuests", "QuestPOIUpdateIcons", 
	-- the dialogue window (Blizzard/Dialogue/)
	"ACCEPT", "AcceptQuest", "AcknowledgeAutoAcceptQuest", "COMPLETE_QUEST", "CONTINUE", "C_QuestInfoSystem", "C_QuestOffer", "C_MajorFactions", "CloseItemText", "CompleteQuest", "DECLINE", "GOODBYE", "GOSSIP_OPTION_PREPEND", "GameTooltip_ShowCompareItem", "GetActiveQuestID", "GetActiveTitle", "GetAvailableQuestInfo", "GetAvailableTitle", "GetGreetingText", "GetNumActiveQuests", "GetNumAvailableQuests", "GetNumQuestCurrencies", "GetNumQuestItems", "GetNumQuestRewards", "GetObjectiveText", "GetProgressText", "GetQuestID", "GetQuestItemInfoLootType", "GetQuestMoneyToGet", "GetQuestReward", "GetQuestText", "GetRewardHonor", "GetRewardMoney", "GetRewardSkillPoints", "GetRewardText", "GetRewardTitle", "GetRewardXP", "GetSuggestedGroupSize", "GetTitleText", "ITEM_TEXT_FROM", "IsActiveQuestTrivial", "IsQuestCompletable", "IsQuestItemHidden", "ItemTextFrame", "ItemTextGetCreator", "ItemTextGetItem", "ItemTextGetMaterial", "ItemTextGetPage", "ItemTextGetText", "ItemTextHasNextPage", "ItemTextNextPage", "ItemTextPrevPage", "MouseIsOver", "PLAY_MOVIE_PREPEND", "QUEST_OBJECTIVES", "QUEST_PREPEND", "QUEST_SUGGESTED_GROUP_NUM", "QuestFlagsPVP", "QuestGetAutoAccept", "QuestIsFromAdventureMap", "REQUIRED_MONEY", "REWARD_CHOICES", "REWARD_CHOOSE", "REWARD_ITEMS", "REWARD_ITEMS_ONLY", "SelectActiveQuest", "SelectAvailableQuest", "Spoken", "StaticPopup_FindVisible", 
	"IsModifierKeyDown", "CloseQuest", "C_EventUtils", "CustomGossipFrameManager", "QuestFrame", "BuyTrainerService", "C_Trainer", "GetNumTrainerServices", "GetTrainerServiceCost", "GetTrainerServiceInfo", "GetTrainerServiceSkillReq", "GetTrainerServiceNumAbilityReq", "GetTrainerServiceAbilityReq", "GetTrainerTradeskillRankValues", "GetTrainerServiceSkillLine", "GetTrainerServiceTypeFilter", "SetTrainerServiceTypeFilter", "CloseTrainer", "UNKNOWN", "TRAINER_CANNOT_EXCEED_MAX_PROFESSIONS", "PROFESSION_CONFIRMATION1", "PROFESSION_CONFIRMATION2", "GetQuestLogLeaderBoard", "GetQuestLogRewardXP", "GetQuestLogTitle", "GetQuestUiMapID", "GetRealmName",
	"GetRealZoneText", "GetSubZoneText", "GetRepairAllCost", "GetSkillLineInfo", "GetSpellInfo", "GetSpellPowerCost",
	"GetSpellTexture", "GetTalentTabInfo", "GetTime", "GetWeaponEnchantInfo", "GetXPExhaustion",
	"GRAY_FONT_COLOR", "GroupFinderVanillaStyle_LoadUI", "HandleModifiedItemClick", "HasKey", "HideUIPanel",
	"hooksecurefunc", "InboxFrame", "InCombatLockdown", "InitiateRolePoll", "InspectFrame",
	"InspectPaperDollItemSlotButton_Update", "InviteUnit", "INVSLOT_LAST_EQUIPPED", "INVSLOT_MAINHAND", "INVSLOT_OFFHAND", "INVSLOT_RANGED", "GetAverageItemLevel", "C_PaperDollInfo", "IsAltKeyDown",
	"IsBuiltinChatWindow", "IsControlKeyDown", "IsEquippableItem", "IsFishingLoot", "IsGuildMember", "IsIndoors", "IsInGroup",
	"IsInGuild", "IsInInstance", "IsInRaid", "IsModifiedClick", "IsMounted", "IsMouseButtonDown",
	"IsPlayerMoving", "IsPlayerSpell", "issecretvalue", "issecurevariable", "IsShiftKeyDown", "IsSpellKnown", "IsXPUserDisabled",
	"ITEM_DISENCHANT_NOT_DISENCHANTABLE", "ITEM_LEVEL", "ITEM_QUALITY_COLORS", "ITEM_UNIQUE",
	"ITEM_UNIQUE_MULTIPLE", "ItemRefTooltip", "KEYRING_CONTAINER", "KeyRingButtonIDToInvSlotID",
	"LARGE_NUMBER_SEPERATOR", "CreateAbbreviateConfig", "LE_PARTY_CATEGORY_HOME", "LE_PARTY_CATEGORY_INSTANCE", "LeaPlusDB", "LEVEL", "LFGBrowseFrame",
	"LFGBrowseGroupDataDisplay_Update", "LFGBrowseSearchEntryTooltip",
	"LFGBrowseSearchEntryTooltip_UpdateAndShow", "LFGBrowseUtil_GetBestDisplayTypeForActivityIDs",
	"LFGBrowseUtil_GetInviteActionForResult", "LFGParentFrame", "LFGUtil_GetActivityInfoName",
	"LFGUtil_SortActivityGroupIDs", "LFGVanilla_ToggleFrame", "LOCALIZED_CLASS_NAMES_MALE", "LOCKED",
	"LootSlot", "MailFrame", "MAX_PLAYER_LEVEL", "MAX_WATCHED_TOKENS", "MAXIMUM", "Menu", "MenuResponse",
	"MenuUtil", "MerchantFrame", "MinimalSliderWithSteppersMixin", "Minimap", "MinimapBackdrop",
	"MinimapBorder", "MinimapBorderTop", "MinimapCluster", "MinimapCompassTexture", "MinimapNorthTag",
	"MinimapToggleButton", "MiniMapTracking", "MiniMapWorldMapButton", "MinimapZoneText", "MinimapZoomIn",
	"MinimapZoomOut", "MINIMUM", "Mixin", "NORMAL_FONT_COLOR", "HIGHLIGHT_FONT_COLOR", "BUFF_DURATION_WARNING_TIME", "NUM_BAG_SLOTS", "NUM_BANKBAGSLOTS",
	"NineSliceUtil", "NUM_CHAT_WINDOWS", "NUM_CONTAINER_FRAMES", "NUM_TOTAL_EQUIPPED_BAG_SLOTS", "NumTaxiNodes",
	"ObjectiveTrackerBlockMixin", "OKAY", "PaperDollItemSlotButton_Update", "PetFrame", "PickupBagFromSlot",
	"PixelUtil", "PlaySound", "PROFESSIONS_FISHING", "ProfessionsFrame", "PurchaseSlot", "PutItemInBag",
	"QUEST_DASH", "QUEST_OBJECTIVE_COMPLETED_FONT_COLOR", "QUEST_TEMPLATE_MAP_DETAILS",
	"QUEST_TEMPLATE_MAP_REWARDS", "QUEST_TRACKER_MODULE", "QuestDifficultyColors", "QuestInfo_Display",
	"QuestInfoDescriptionHeader", "QuestInfoFrame", "QuestInfoObjectivesFrame", "QuestInfoObjectivesHeader",
	"QuestInfoRewardsFrame", "QuestInfoTitleHeader", "QuestLog_Update", "QuestLogQuests_Update",
	"QuestMapFrame", "QUESTS_DISPLAYED", "OBJECTIVES_WATCH_TOO_MANY", "QuestScrollFrame", "RAID_CLASS_COLORS", "RaidNotice_AddMessage",
	"RaidWarningFrame", "RepairAllItems", "SAVE", "SaveBindings", "ScriptErrorsFrame", "ScrollBoxConstants",
	"ScrollUtil", "SEARCH", "securecallfunction", "SELECTED_CHAT_FRAME", "SELL_PRICE", "SendMailFrame",
	"SendMailNameEditBox", "SendMailSubjectEditBox", "SetBinding", "SetCurrencyBackpack", "SetCVar",
	"SetItemButtonCount", "SetItemButtonDesaturated", "SetItemButtonQuality", "SetItemButtonTexture",
	"SetPortraitTexture", "SetCursor", "ResetCursor", "GetMouseFoci", "GetMouseFocus", "Settings", "SettingsPanel", "SetUnitCursorTexture", "SHIFT_KEY_TEXT", "SOUNDKIT",
	"StackSplitFrame", "STANDARD_TEXT_FONT", "StaticPopup_Show", "StaticPopupDialogs", "strsplit", "strtrim", "TabSystemMixin",
	"TabSystemOwnerMixin", "TakeInboxItem", "TakeInboxMoney", "TaxiNodeGetType", "TaxiNodeName", "tContains",
	"tDeleteItem", "time", "TIMEMANAGER_TITLE", "TimeManager_Toggle", "TimeManagerClockButton", "tIndexOf",
	"tinsert", "ToggleCalendar", "ToggleCharacter", "TokenFrame", "TooltipDataProcessor", "TradeFrame",
	"TreeDataProviderConstants", "tremove", "UIErrorsFrame", "UiMapPoint", "UIParent", "UIPanelWindows", "UISpecialFrames", "ShowUIPanel",
	"UNIT_SKINNABLE_LEATHER", "UnitAffectingCombat", "UnitBuff", "UnitCanAttack", "UnitChannelInfo",
	"UnitClass", "UnitClassification", "UnitCreatureFamily", "UnitCreatureType", "GetUnitSpeed", "UnitExists", "UnitFactionGroup", "UnitGUID",
	"UnitInVehicle", "UnitIsDead", "UnitIsDeadOrGhost", "UnitIsGameObject", "UnitIsGhost",
	"UnitIsGroupAssistant", "UnitIsGroupLeader", "UnitIsInInteractRange", "UnitIsInteractable", "UnitIsPlayer",
	"UnitIsTapDenied", "UnitIsUnit", "UnitLevel", "UnitName", "UnitOnTaxi", "UnitPopup_OpenMenu",
	"UnitPosition", "UnitRace", "UnitSex", "UNKNOWNOBJECT", "UnitXP", "UnitXPMax", "UpdateAddOnMemoryUsage", "WhoFrameEditBox",
	"wipe", "WorldFrame", "WorldMapFrame", "WOW_PROJECT_ID",
	-- unit frames (UnitFrames/): read in this client's Blizzard_UnitFrame / Blizzard_AuraContainer
	-- code or used by FlareUI on this client
	"AbbreviateNumbers", "AnchorUtil", "AuraContainerSortMethod", "C_DurationUtil", "C_InputInterfaceStyle",
	"C_PlayerInfo", "C_PlayerInteractionManager", "C_StringUtil", "CurveConstants", "GameTooltip_SetDefaultAnchor",
	"GetBossPortraitFrameData", "GetComboPoints", "GetDifficultyColor", "GetRaidTargetIndex", "GetShapeshiftFormID",
	"GetThreatStatusColor", "IsResting", "IsTargetLoose", "PlayerFrame_AdjustAttachments", "PlayerFrame_AttachCastBar",
	"SetRaidTargetIconTexture", "UnitCastingDuration", "UnitCastingInfo", "UnitChannelDuration", "UnitEffectiveLevel",
	"UnitHealth", "UnitHealthMax", "UnitHealthPercent", "UnitInParty", "UnitInRaid", "UnitInRange", "UnitIsConnected",
	"UnitIsCorpse", "UnitIsEnemy", "UnitIsFeignDeath", "UnitIsFriend", "UnitIsPVP", "UnitIsPVPFreeForAll",
	"UnitIsQuestBoss", "UnitPlayerControlled", "UnitPower", "UnitPowerMax", "UnitPowerType", "UnitReaction",
	"UnitThreatSituation", "CreateUnitHealPredictionCalculator", "UnitGetDetailedHealPrediction",
	"UnitGetIncomingHeals", "UnitDetailedThreatSituation",
}
