--[[
	Options of the Hub part (bags, merchant, character, chat, tooltips, screen and glow,
	windows, professions, graphics and camera), declared for the options window
	(Settings/Registry.lua explains the rows; Settings/Panel.lua draws them).

	Every option of the old pages is here, with the same saved key and the same effect.
--]]

local _, F = ...
local ns = F.Hub
local L = ns.L
local S = F.Settings
local T = F.Theme
local UI = F.UI

ns.Options = true -- (the load check looks for it)

local ICONS = "Interface\\Icons\\"

local function Page(key, title, icon, order, group)
	return {key = key, title = title, icon = ICONS .. icon, order = order, group = group or "interface",
		domain = "hub", db = function() return ns.db end, defaults = ns.defaults}
end

local function Modifiers(none)
	return {
		{"NONE", none},
		{"SHIFT", SHIFT_KEY_TEXT or "Shift"},
		{"CTRL", CTRL_KEY_TEXT or "Ctrl"},
		{"ALT", ALT_KEY_TEXT or "Alt"},
	}
end

local function BagsApply()
	if ns.Bags.active then ns.Bags:ApplySettings() end
end


--[[ Bags and bank ]]--

S:AddPage(Page("bags", L.PAGE_BAGS, "INV_Misc_Bag_08", 10), function(P)
	local function ApplyUpgrade()
		ns.Upgrade:Reset(true)
		BagsApply()
	end
	local module = P:Check{"modules.bags", L.ENABLE_BAGS, tip = L.MODULE_BAGS_DESC, reload = true}

	P:Section(L.SEC_LOOK)
	P:Check{"bags.byType.inventory", F.L.BYTYPE_OPT_INVENTORY, tip = F.L.BYTYPE_OPT_TIP, half = true, parent = module, apply = BagsApply}
	P:Check{"bags.byType.bank", F.L.BYTYPE_OPT_BANK, tip = F.L.BYTYPE_OPT_TIP, half = true, parent = module, apply = BagsApply}
	P:Slider{"bags.columns", L.OPT_BAG_COLUMNS, 6, 24, 1, half = true, parent = module, apply = BagsApply}
	P:Slider{"bags.bankColumns", L.OPT_BANK_COLUMNS, 6, 30, 1, half = true, parent = module, apply = BagsApply}
	P:Slider{"bags.itemScale", L.OPT_ITEM_SCALE, 0.5, 1.5, 0.05, format = "%.2f", half = true, parent = module, apply = BagsApply}
	P:Slider{"bags.spacing", L.OPT_SPACING, 0, 8, 1, half = true, parent = module, apply = BagsApply}
	P:Slider{"bags.lowSpace", L.OPT_LOW_SPACE, 0, 10, 1, half = true, parent = module, apply = BagsApply}
	P:Check{"bags.reverseBags", L.OPT_REVERSE, half = true, parent = module, apply = BagsApply}
	P:Check{"bags.splitBags", L.OPT_SPLIT_BAGS, half = true, parent = module, apply = BagsApply}
	P:Check{"bags.colorBags", L.OPT_COLOR_BAGS, half = true, parent = module, apply = BagsApply}

	P:Section(L.SEC_MARKS)
	for _, entry in ipairs({
		{"qualityBorder", L.OPT_QUALITY}, {"itemLevel", L.OPT_ITEM_LEVEL}, {"junkIcon", L.OPT_JUNK},
		{"questIcon", L.OPT_QUEST}, {"unusable", L.OPT_UNUSABLE}, {"newGlow", L.OPT_NEW_GLOW}, {"boe", L.OPT_BOE},
	}) do
		P:Check{"bags." .. entry[1], entry[2], half = true, parent = module, apply = BagsApply}
	end
	P:Note(L.JUNK_HINT)
	P:Note(L.LOCK_HINT)

	P:Section(L.SEC_COMPARE)
	local upgrade = P:Check{"bags.upgrade", L.OPT_UPGRADE, tip = L.OPT_UPGRADE_DESC, parent = module, apply = ApplyUpgrade}
	P:Check{"bags.upgradeOnly", L.OPT_UPGRADE_ONLY, parent = upgrade, apply = ApplyUpgrade}
	P:Choice{"bags.upgradeMode", L.OPT_UPGRADE_MODE, {
		{"stats", L.OPT_UPGRADE_STATS},
		{"level", L.OPT_UPGRADE_LEVEL},
	}, parent = upgrade, apply = ApplyUpgrade, width = 240}

	-- everything about disenchanting together: the bag icon and the tooltip lines
	P:Section(L.SEC_DISENCHANT)
	local disenchant = P:Check{"modules.disenchant", L.ENABLE_DISENCHANT, apply = BagsApply}
	local mark = P:Check{"bags.disenchantMark", L.OPT_DE_MARK, tip = L.OPT_DE_MARK_TIP, parent = disenchant, apply = BagsApply}
	P:Check{"bags.disenchantMarkAlways", L.OPT_DE_MARK_ALWAYS, parent = mark, apply = BagsApply}
	local deTip = P:Check{"tooltip.disenchant", L.OPT_TIP_DISENCHANT, parent = disenchant}
	P:Choice{"tooltip.disenchantModifier", L.OPT_TIP_DISENCHANT_MOD, Modifiers(L.MOD_ALWAYS), parent = deTip}

	P:Section(L.SEC_EXTRAS)
	local function Extras() ns.BagExtras:Refresh() end
	P:Check{"bags.tooltipCounts", L.OPT_TIPCOUNTS, parent = module, apply = BagsApply}
	P:Check{"qol.openBoxes", L.OPT_OPEN_BOXES, tip = L.OPT_OPEN_BOXES_TIP, parent = module, apply = Extras}
	P:Check{"qol.ammo", L.OPT_AMMO, tip = L.OPT_AMMO_TIP, apply = Extras}
	P:Check{"qol.ammoWarn", L.OPT_AMMO_WARN, apply = Extras}
end)


--[[ Merchant, loot and mail ]]--

S:AddPage(Page("merchant", L.PAGE_MERCHANT, "INV_Misc_Coin_01", 20), function(P)
	P:Section(L.SECTION_MERCHANT)
	P:Check{"bags.sellJunkButton", L.OPT_SELL_JUNK, tip = L.JUNK_HINT, apply = BagsApply}
	P:Check{"merchant.autoSell", L.OPT_AUTO_SELL}
	local repair = P:Check{"merchant.autoRepair", L.OPT_AUTO_REPAIR}
	P:Check{"merchant.guildRepair", L.OPT_GUILD_REPAIR, parent = repair}
	P:Check{"merchant.knownGray", L.OPT_KNOWN_GRAY, tip = L.OPT_KNOWN_GRAY_TIP}
	local restock = P:Check{"merchant.restockEnabled", L.OPT_RESTOCK}
	-- (the window also with the automatic restock off: its "Buy now" button still works)
	P:Button{L.RESTOCK_OPEN, onClick = function() ns.Restock:Open() end}
	P:Note{L.RESTOCK_HELP, parent = restock}
	P:Note(L.MERCHANT_SHIFT_HINT)

	P:Section(L.SEC_LOOT)
	P:Check{"automation.fasterLoot", L.OPT_FASTER_LOOT}
	P:Check{"automation.lootLimit", L.OPT_LOOT_LIMIT}
	P:Check{"automation.autoRes", L.OPT_AUTO_RES}
	P:Check{"automation.hideErrors", L.OPT_HIDE_ERRORS, tip = L.OPT_HIDE_ERRORS_TIP,
		apply = function() ns.Automation:RefreshErrors() end}
	P:Check{"automation.keepTracking", F.L.OPT_KEEP_TRACKING, tip = F.L.OPT_KEEP_TRACKING_TIP}
	P:Check{"automation.popupEnter", F.L.OPT_POPUP_ENTER, tip = F.L.OPT_POPUP_ENTER_TIP,
		apply = function() ns.PopupKeys:Refresh() end}
	P:Check{"automation.deathLog", F.L.OPT_DEATH_LOG, tip = F.L.OPT_DEATH_LOG_TIP}
	P:Check{"automation.deathRecap", F.L.OPT_DEATH_RECAP, tip = F.L.OPT_DEATH_RECAP_TIP}

	P:Section(F.L.SEC_FISHING)
	local fishing = P:Check{"automation.fishing", F.L.OPT_FISHING, tip = F.L.OPT_FISHING_TIP}
	P:Check{"automation.fishingLure", F.L.OPT_FISHING_LURE, tip = F.L.OPT_FISHING_LURE_TIP, parent = fishing}
	P:Note(F.L.FISHING_KEY_NOTE)
	P:Check{"automation.fishingLine", F.L.OPT_FISHING_LINE, tip = F.L.OPT_FISHING_LINE_TIP}
	local function Sound() ns.FishingSoundRefresh() end
	local sound = P:Check{"automation.fishingSound", F.L.OPT_FISHING_SOUND, tip = F.L.OPT_FISHING_SOUND_TIP,
		apply = Sound}
	P:Slider{"automation.fishingMaster", F.L.OPT_FISHING_MASTER, 0, 1, 0.05, percent = true, parent = sound,
		apply = Sound}
	P:Slider{"automation.fishingMusic", F.L.OPT_FISHING_MUSIC, 0, 1, 0.05, percent = true, parent = sound,
		apply = Sound}
	P:Slider{"automation.fishingAmbience", F.L.OPT_FISHING_AMBIENCE, 0, 1, 0.05, percent = true, parent = sound,
		apply = Sound}
	P:Slider{"automation.fishingEffects", F.L.OPT_FISHING_EFFECTS, 0, 1, 0.05, percent = true, parent = sound,
		apply = Sound}

	P:Section(L.SEC_MAIL)
	local function Mail() ns.Mail:Refresh() end
	P:Check{"qol.mailRecipients", L.OPT_MAIL_RECIPIENTS, tip = L.OPT_MAIL_RECIPIENTS_TIP, apply = Mail}
end)


--[[ Character and quests ]]--

S:AddPage(Page("character", L.PAGE_CHARACTER, "INV_Chest_Plate01", 30), function(P)
	P:Section(L.SECTION_EQUIPMENT)
	P:Check{"qol.slotLevels", L.OPT_SLOT_LEVELS, apply = function() ns.ItemSlots:Refresh() end}
	P:Check{"qol.avgItemLevel", L.OPT_AVG_ITEM_LEVEL, apply = function() ns.ItemSlots:Refresh() end}
	local function Durability() ns.Durability:Refresh() end
	P:Check{"durability.show", L.OPT_DURABILITY_SHOW, apply = Durability}
	local warn = P:Check{"durability.warn", L.OPT_DURABILITY_WARN, apply = Durability}
	P:Slider{"durability.threshold", L.OPT_DURABILITY_THRESHOLD, 5, 50, 5, format = "%d%%", parent = warn}
	P:Check{"durability.repairCost", L.OPT_REPAIR_COST, tip = L.OPT_REPAIR_COST_TIP}

	P:Section(L.SEC_XP)
	local xp = P:Check{"xp.show", L.OPT_XP_SHOW, tip = L.XP_HINT, apply = function() ns.Experience:Refresh() end}
	P:Check{"qol.readyXP", L.OPT_READY_XP, tip = L.OPT_READY_XP_TIP, parent = xp,
		apply = function() ns.Experience:UpdateText() end}
	P:Button{L.OPT_XP_RESET_POSITION, parent = xp, onClick = function() ns.Experience:ResetPosition() end}

	P:Section(L.SEC_QUESTS)
	P:Check{"qol.questLevels", L.OPT_QUEST_LEVELS, apply = function() ns.Quests:Refresh() end}
	P:Check{"qol.bestReward", L.OPT_BEST_REWARD, tip = L.OPT_BEST_REWARD_TIP}

	P:Section(F.L.SEC_CHARS)
	P:Button{F.L.CHARS_OPEN, onClick = function() ns.Characters:Open() end}
	P:Check{"qol.cooldownAlerts", F.L.OPT_CD_ALERTS, tip = F.L.OPT_CD_ALERTS_TIP,
		apply = function() ns.Characters:CheckReady() end}

	P:Section(F.L.SEC_PVP)
	P:Button{F.L.PVP_OPEN, onClick = function() ns.Encounters:Open() end}
	P:Check{"qol.pvpEncounters", F.L.OPT_PVP, tip = F.L.OPT_PVP_TIP}

	P:Section(L.SEC_REMINDERS, {note = L.REMINDERS_HINT})
	local function Reminders() ns.Reminders:Refresh() end
	P:Check{"qol.buffReminders", L.OPT_BUFF_REMINDERS, apply = Reminders}
	P:Check{"qol.petReminders", L.OPT_PET_REMINDERS, apply = Reminders}
end)


--[[ Chat ]]--

S:AddPage(Page("chat", L.PAGE_CHAT, "INV_Letter_15", 40), function(P)
	P:Section(L.SEC_CHAT_READ)
	P:Check{"chat.copyButton", L.OPT_CHAT_COPY, apply = function() ns.Chat:Refresh() end}
	P:Check{"chat.urls", L.OPT_CHAT_URLS}
	P:Check{"chat.tooltips", L.OPT_CHAT_TOOLTIPS}
	P:Check{"chat.itemInfo", L.OPT_CHAT_ITEMINFO}
	P:Check{"chat.terms", L.OPT_CHAT_TERMS, tip = L.OPT_CHAT_TERMS_TIP}
	P:Check{"chat.filterButton", L.OPT_CHAT_FILTER, tip = L.OPT_CHAT_BAR_TIP, apply = function() ns.ChatTabs:Refresh() end}
	P:Check{"chat.shortChannels", L.OPT_CHAT_SHORT}
	P:Check{"chat.playerInfo", L.OPT_CHAT_PLAYERINFO}

	P:Section(L.SEC_CHAT_HIGHLIGHT)
	local highlight = P:Check{"chat.highlight", L.OPT_CHAT_HIGHLIGHT}
	-- words to highlight, besides the character's name
	P:Input{"chat.keywords", L.OPT_CHAT_KEYWORDS, parent = highlight, maxLetters = 200, width = 360,
		apply = function() ns.Chat:UpdateKeywords() end}
	P:Check{"chat.highlightSound", L.OPT_CHAT_SOUND, parent = highlight}

	P:Section(L.SEC_CHAT_COMFORT)
	P:Check{"chat.history", L.OPT_CHAT_HISTORY}
	P:Check{"chat.arrows", L.OPT_CHAT_ARROWS, apply = function() ns.ChatFrames:Refresh() end}
	P:Check{"chat.altInvite", L.OPT_CHAT_INVITE}
	P:Check{"chat.compactLoot", L.OPT_CHAT_COMPACT_LOOT, tip = L.OPT_CHAT_COMPACT_LOOT_TIP}
	P:Check{"chat.channelBar", L.OPT_CHAT_BAR, tip = L.OPT_CHAT_BAR_TIP, apply = function() ns.ChatBar:Refresh() end}

	P:Section(L.SEC_CHAT_LOOK)
	P:Check{"chat.hideButtons", L.OPT_CHAT_BUTTONS, reload = true}
	P:Check{"chat.skin", L.OPT_CHAT_SKIN, tip = L.OPT_CHAT_SKIN_TIP, reload = true}
	-- (ChatSidebar.lua: its strings are in F.L)
	P:Check{"chat.sidebar", F.L.OPT_CHAT_SIDEBAR, tip = F.L.OPT_CHAT_SIDEBAR_TIP, reload = true}
end)


--[[ Tooltips ]]--

S:AddPage(Page("tooltips", L.PAGE_TOOLTIPS, "INV_Misc_QuestionMark", 50), function(P)
	P:Section(L.SECTION_TOOLTIPS)
	P:Choice{"tooltip.anchor", L.OPT_TIP_ANCHOR, {
		{"default", L.TIP_ANCHOR_DEFAULT},
		{"cursor", L.TIP_ANCHOR_CURSOR},
	}, tip = L.OPT_TIP_ANCHOR_TIP, width = 240}
	P:Check{"tooltip.itemLevel", L.OPT_TIP_ITEM_LEVEL, tip = L.OPT_TIP_ITEM_LEVEL_TIP}
	P:Check{"tooltip.ids", L.OPT_TIP_IDS}
	P:Check{"tooltip.unitPrice", L.OPT_TIP_UNIT_PRICE}
	P:Check{"tooltip.targetOfTarget", L.OPT_TIP_TARGET}
	P:Check{"tooltip.questItem", L.OPT_TIP_QUEST_ITEM, tip = L.OPT_TIP_QUEST_ITEM_TIP}
	P:Check{"gold.show", L.OPT_GOLD_SHOW, tip = L.GOLD_HINT}
	P:Button{F.L.LEDGER_OPEN, onClick = function() ns.Ledger:Open() end}
	P:Note(L.TIP_ELSEWHERE)
end)


--[[ Screen and glow (was "Interface") ]]--

S:AddPage(Page("interface", F.L.PAGE_SCREEN, "INV_Misc_Gear_01", 60), function(P)
	local perf, sparkles = "performance.", "sparkles."
	P:Section(L.SECTION_PERFORMANCE)
	local function Perf() ns.Performance:Refresh() end
	local show = P:Check{perf .. "show", L.OPT_PERF_SHOW, tip = L.PERF_HINT, apply = Perf}
	P:Check{perf .. "fps", L.OPT_PERF_FPS, half = true, parent = show, apply = Perf}
	P:Check{perf .. "latency", L.OPT_PERF_LATENCY, half = true, parent = show, apply = Perf}
	P:Check{perf .. "memory", L.OPT_PERF_MEMORY, half = true, parent = show, apply = Perf}
	P:Check{perf .. "clock", L.OPT_PERF_CLOCK, half = true, parent = show, apply = Perf}
	P:Button{L.OPT_PERF_RESET_POSITION, parent = show, onClick = function() ns.Performance:ResetPosition() end}

	P:Section(L.SECTION_ACTIONBARS)
	P:Check{"actionbars.manaCost", L.OPT_MANA_COST, tip = L.OPT_MANA_COST_DESC,
		apply = function() ns.ActionBars:Refresh() end}
	P:Check{"actionbars.attackFlash", L.OPT_ATTACK_FLASH, tip = L.OPT_ATTACK_FLASH_DESC,
		apply = function() ns.ActionBars:Refresh() end}

	P:Section(L.SECTION_SPARKLES)
	local function Beacon() ns.QuestGlow:Refresh() end
	local module = P:Check{"modules.sparkles", L.ENABLE_SPARKLES,
		apply = function() ns.Sparkles:Refresh(); Beacon() end}
	P:Note{L.GLOW_SECTION_HINT, parent = module}
	P:Button{L.GLOW_OPEN, parent = module, tip = L.GLOW_OPEN_TIP, onClick = function()
		-- (its own window, with the preview: ours steps aside)
		S:Close()
		ns.GlowWindow:Open()
	end}
	P:Check{sparkles .. "questLoot", L.OPT_SPARKLE_QUEST, tip = L.OPT_SPARKLE_QUEST_TIP, parent = module,
		apply = function(value) ns.Sparkles:SetQuestLoot(value) end}

	P:Section(L.SECTION_QUEST_GLOW)
	P:Check{sparkles .. "questMobs", L.OPT_QUEST_MOBS, tip = L.OPT_QUEST_MOBS_TIP, parent = module, apply = Beacon}
	P:Choice{sparkles .. "questStyle", L.OPT_QUEST_STYLE, {{"icon", L.OPT_QUEST_STYLE_ICON}, {"beacon", L.OPT_QUEST_STYLE_BEACON}},
		tip = L.OPT_QUEST_STYLE_TIP, parent = module, apply = Beacon}
	P:Check{sparkles .. "questProgress", L.OPT_QUEST_PROGRESS, parent = module, apply = Beacon}
	local halo = P:Check{sparkles .. "questHalo", L.OPT_QUEST_HALO, tip = L.OPT_QUEST_HALO_TIP, parent = module, apply = Beacon}
	P:Slider{sparkles .. "questHaloAlpha", L.OPT_QUEST_HALO_ALPHA, 10, 100, 10, format = "%d%%", half = true,
		parent = halo, apply = Beacon}
	P:Check{sparkles .. "questBeam", L.OPT_QUEST_BEAM, parent = module, apply = Beacon}
	local colors = {}
	for _, color in ipairs(ns.QuestGlow.COLORS) do
		colors[#colors + 1] = {color[1], L["GLOW_COLOR_" .. color[1]:upper()]}
	end
	P:Choice{sparkles .. "questColor", L.OPT_QUEST_COLOR, colors, parent = module, apply = Beacon}
	P:Slider{sparkles .. "questScale", L.OPT_QUEST_SCALE, 60, 160, 10, format = "%d%%", half = true, parent = module, apply = Beacon}
	P:Slider{sparkles .. "questIntensity", L.OPT_QUEST_INTENSITY, 10, 100, 10, format = "%d%%", half = true, parent = module, apply = Beacon}
	P:Note{L.QUEST_GLOW_HINT, parent = module}
end)


--[[ Windows and errors ]]--

S:AddPage(Page("windows", L.PAGE_WINDOWS, "INV_Misc_Spyglass_02", 70), function(P)
	P:Section(L.MODULE_MOVER)
	local mover = P:Check{"modules.mover", L.ENABLE_MOVER, tip = L.MODULE_MOVER_DESC, reload = true}
	P:Note{L.MOVER_HINT, parent = mover}
	P:Choice{"mover.save", L.OPT_MOVER_SAVE, {
		{"off", L.OPT_MOVER_SAVE_OFF},
		{"session", L.OPT_MOVER_SAVE_SESSION},
		{"always", L.OPT_MOVER_SAVE_ALWAYS},
	}, parent = mover, apply = function(value) ns.Mover:SetSaveMode(value) end}
	P:Choice{"mover.modifier", L.OPT_MOVER_MODIFIER, Modifiers(L.MOD_NONE), parent = mover}
	P:Check{"mover.scaling", L.OPT_MOVER_SCALING, reload = true, parent = mover}
	P:Check{"mover.hold", L.OPT_MOVER_HOLD, tip = L.OPT_MOVER_HOLD_TIP, parent = mover}
	P:Button{L.OPT_MOVER_RESET, parent = mover, onClick = function()
		if ns.Mover.active then ns.Mover:ResetAll() end
	end}

	P:Section(L.MODULE_ERRORS)
	local errors = P:Check{"modules.errors", L.ENABLE_ERRORS, tip = L.MODULE_ERRORS_DESC, reload = true}
	P:Check{"errors.chat", L.OPT_ERR_CHAT, parent = errors}
	P:Check{"errors.sound", L.OPT_ERR_SOUND, parent = errors}
	P:Check{"errors.popup", L.OPT_ERR_POPUP, parent = errors}
	P:Check{"errors.suppressBlizzard", L.OPT_ERR_SUPPRESS, reload = true, parent = errors}
	P:Button{L.OPT_ERR_OPEN, parent = errors, onClick = function()
		if ns.Errors:IsActive() and ns.db.modules.errors then ns.ErrorWindow:Open() end
	end}
end)


--[[ Professions ]]--

S:AddPage(Page("professions", L.PAGE_PROFESSIONS, "Trade_BlackSmithing", 80), function(P)
	P:Section(L.PAGE_PROFESSIONS, {note = L.PROF_NOTE})
	local shopping = P:Check{"professions.shopping", L.OPT_PROF_SHOPPING, tip = L.OPT_PROF_SHOPPING_TIP,
		apply = function() ns.Shopping:Refresh() end}
	P:Button{L.OPT_PROF_RESET_POSITION, parent = shopping, onClick = function() ns.Shopping:ResetPosition() end}
	P:Check{"professions.guide", L.OPT_PROF_GUIDE, tip = L.OPT_PROF_GUIDE_TIP,
		apply = function() ns.ProfessionGuide:Refresh() end}
	P:Check{"professions.tooltip", L.OPT_PROF_TOOLTIP}
	P:Check{"professions.skinning", L.OPT_PROF_SKINNING}
end)


--[[ Graphics and camera: console variables (CVars.lua) ]]--

local COST_COLOR = {cpu = "warning", gpu = "accent", both = "gold"}
local INDENT_LEGEND = 26 -- the legend under the control, in line with a check box's text

-- What a value does, then what it costs and the suggested value.
local function Legend(info)
	local CVars = ns.CVars
	local text = L[info.desc]
	if info.impact then
		local line = T.Paint(COST_COLOR[info.cost] or "text", L["CV_COST_" .. info.cost:upper()]) .. "  " .. L[info.impact]
		if info.suggest ~= nil then
			line = line .. "  " .. T.Paint("accent", L.CV_SUGGESTED:format(CVars:Format(info, info.suggest)))
		end
		text = text .. "\n" .. line
	end
	return text
end

-- One console variable: its control, a "Default" button, what the game kept and the legend.
local function CVarRow(info)
	return function(parent, width)
		local CVars = ns.CVars
		local name = info.name
		local exists = CVars:Exists(name)
		local frame = CreateFrame("Frame", nil, parent)
		local control, status
		local tip = {L[info.label], T.Paint("textMuted", "/console " .. name)}

		local function Status(requested)
			if not status then return end
			if not CVars:Exists(name) then
				status:SetText(L.CV_MISSING)
				return
			end
			local current = CVars:Get(name)
			if requested and InCombatLockdown() then
				status:SetText(L.CV_COMBAT)
			elseif requested and current and math.abs(current - requested) > info.step / 2 then
				status:SetText(L.CV_CLAMPED:format(CVars:Format(info, current)))
			else
				local default = CVars:GetDefault(name)
				local text = default and (L.CV_DEFAULT .. ": " .. CVars:Format(info, default)) or ""
				if CVars:IsManaged(name) then text = text .. "  " .. T.Paint("accent", L.CV_MANAGED) end
				status:SetText(text)
			end
		end

		if info.bool then
			control = UI.Check(frame, {label = L[info.label], tooltip = tip,
				onChange = function(value) CVars:Set(name, value and 1 or 0) end})
		else
			control = UI.Slider(frame, {label = L[info.label], min = info.min, max = info.max, step = info.step,
				width = 340, tooltip = tip, format = function(value) return CVars:Format(info, value) end,
				onCommit = function(value)
					CVars:Set(name, value)
					Status(value) -- (says so when the game kept another value)
				end})
		end
		control:SetPoint("TOPLEFT")
		local default = UI.Button(frame, {text = L.CV_DEFAULT, style = "ghost", tooltip = L.CV_DEFAULT_TIP,
			onClick = function()
				CVars:Reset(name)
				frame:Refresh()
			end})
		default:SetPoint("BOTTOMLEFT", control, "BOTTOMRIGHT", T.space.md, info.bool and -2 or -4)
		if not info.bool then
			status = UI.Label(frame, nil, "Small")
			status:SetPoint("LEFT", default, "RIGHT", T.space.md, 0)
			status:SetPoint("RIGHT", frame, "RIGHT")
			status:SetJustifyH("LEFT")
		end
		local legend = UI.Note(frame, Legend(info), width - INDENT_LEGEND)
		legend:SetPoint("TOPLEFT", control, "BOTTOMLEFT", INDENT_LEGEND, -T.space.xs)
		frame:SetSize(width, control:GetHeight() + T.space.xs + legend:GetHeight())

		function frame:Refresh()
			local value = CVars:Get(name)
			if info.bool then
				control:SetValue(value == 1, true)
			else
				control:SetValue(value or info.min, true)
			end
			Status()
		end
		if not exists then
			control:SetEnabled(false)
			default:SetEnabled(false)
		end
		frame:Refresh()
		return frame
	end
end

local function CVarPage(P, page)
	local CVars = ns.CVars
	for _, group in ipairs(CVars.groups) do
		if group.page == page then
			P:Section(L[group.title], {note = group.note and L[group.note] or nil})
			if group.key == "perf" then
				P:Button{L.CV_APPLY_SUGGESTED, tip = L.CV_APPLY_SUGGESTED_TIP, onClick = function()
					CVars:ApplySuggested()
					S:RefreshShown()
				end}
			end
			for _, info in ipairs(CVars.list) do
				if info.group == group.key then
					P:Custom{label = L[info.label], keywords = info.name .. " " .. L[info.desc], build = CVarRow(info)}
				end
			end
		end
	end
end

local graphics = Page("graphics", L.PAGE_GRAPHICS, "Spell_Holy_MindVision", 10, "game")
graphics.desc = L.GRAPHICS_DESC
S:AddPage(graphics, function(P) CVarPage(P, "graphics") end)

local camera = Page("camera", L.PAGE_CAMERA, "INV_Misc_Eye_01", 20, "game")
camera.desc = L.CAMERA_DESC
S:AddPage(camera, function(P) CVarPage(P, "camera") end)


-- Opens the options, on a page when given ("bags", "chat"...).
function ns:OpenOptions(page)
	F:OpenOptions(page)
end
