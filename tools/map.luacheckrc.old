-- luacheck configuration: tools/lint.ps1 runs it on every .lua file of the addon.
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

-- written by the addon (GetMinimapShape: the square minimap tells other addons its shape)
globals = {
	"ForeverMapDB", "ForeverMapCharDB", "SLASH_FOREVERMAP1", "SLASH_FOREVERMAP2", "SLASH_FOREVERMAPWAY1", "SlashCmdList", "ForeverMap_OnCompartmentClick", "GetMinimapShape",
}

-- read: the WoW API and Blizzard frames/strings the addon uses
read_globals = {
	"QUEST_OBJECTIVE_COMPLETED_FONT_COLOR",
	"AddonCompartmentFrame", "BackdropTemplateMixin", "BreakUpLargeNumbers", "C_AddOns",
	"C_AreaPoiInfo", "C_CVar", "C_DeathInfo", "C_GossipInfo", "C_Map", "C_MapExplorationInfo", "C_Minimap",
	"C_QuestLog", "C_Reputation", "C_Spell", "C_SuperTrack", "C_TaxiMap", "C_Texture", "C_Timer",
	"C_TooltipInfo", "C_UI", "C_VignetteInfo", "ChatTypeInfo", "CombatLogGetCurrentEventInfo",
	"CreateFrame", "CreateVector2D", "date", "Enum", "EventUtil", "ExpansionLandingPageMinimapButton",
	"FACTION_ALLIANCE", "FACTION_HORDE", "GameFontDisable", "GameFontHighlight", "GameFontNormal",
	"GameTimeFrame", "GameTooltip", "GameTooltip_Hide", "GetCursorPosition", "GetCVar",
	"geterrorhandler", "GetGameTime", "GetLFGDungeonInfo", "GetLocale", "GetNumGroupMembers",
	"GetNumQuestLeaderBoards", "GetNumSkillLines", "GetNumSubgroupMembers", "GetPlayerFacing",
	"GetProfessionInfo", "GetProfessions", "GetQuestDifficultyColor", "GetQuestGreenRange",
	"GetQuestLogLeaderBoard", "GetQuestLogRewardXP", "GetQuestUiMapID", "GetSkillLineInfo", "GetTime",
	"hooksecurefunc", "InCombatLockdown", "IsControlKeyDown", "IsIndoors", "IsInInstance", "IsInRaid",
	"IsMouseButtonDown", "IsPlayerMoving", "IsPlayerSpell", "issecretvalue", "IsShiftKeyDown", "LEVEL",
	"Menu", "MenuResponse", "MenuUtil", "Minimap", "MinimapBackdrop", "MinimapBorder",
	"MinimapBorderTop", "MinimapCluster", "MinimapCompassTexture", "MinimapNorthTag",
	"MinimapToggleButton", "MiniMapTracking", "MiniMapWorldMapButton", "MinimapZoneText",
	"MinimapZoomIn", "MinimapZoomOut", "Mixin", "NumTaxiNodes", "PlaySound", "QUEST_DASH",
	"QUEST_TEMPLATE_MAP_DETAILS", "QUEST_TEMPLATE_MAP_REWARDS", "QuestDifficultyColors",
	"QuestInfo_Display", "QuestInfoDescriptionHeader", "QuestInfoObjectivesFrame",
	"QuestInfoObjectivesHeader", "QuestInfoTitleHeader", "QuestLogQuests_Update", "QuestMapFrame",
	"QuestScrollFrame", "RAID_CLASS_COLORS", "RaidNotice_AddMessage", "RaidWarningFrame", "SetCVar",
	"Settings", "SOUNDKIT", "STANDARD_TEXT_FONT", "strsplit", "strtrim", "TaxiNodeGetType",
	"TaxiNodeName", "time", "TIMEMANAGER_TITLE", "TimeManager_Toggle", "TimeManagerClockButton",
	"tIndexOf", "ToggleCalendar", "UiMapPoint", "UIParent", "UnitCanAttack", "UnitClass",
	"UnitClassification", "UnitExists", "UnitFactionGroup", "UnitGUID", "UnitIsDead",
	"UnitIsDeadOrGhost", "UnitIsGhost", "UnitIsPlayer", "UnitIsUnit", "UnitLevel", "UnitName",
	"UnitPosition", "UnitRace", "UnitXPMax", "wipe", "WorldFrame", "WorldMapFrame",
}
