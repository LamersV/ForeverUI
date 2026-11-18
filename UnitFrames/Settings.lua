--[[
	ForeverUI - unit frames: the options page (Interface > Unit frames)

	Saved in F.saved.unitframes (account). Turning the module or one of its frames on or off
	takes a reload (the frames are made, and the game's parked, at login); the rest applies at
	once: size, bar width and the auras' side re-lay the frames (after the fight when in one; the
	frames keep their place on screen, positions are saved in UIParent units), the auras' switch
	waits for the end of a fight, colours and texts redraw.
--]]

local _, F = ...
local L = F.L
local S = F.Settings
local UF = F.UnitFrames

-- a reset may leave the saved table without some keys: merged with the defaults again
S:On("Reset", function() UF.InvalidateDB() end)

local function Redraw()
	if UF.started then UF.UpdateAllFrames() end
end

local function Relayout()
	if UF.started then UF.Relayout() end
end

local function Auras()
	if not UF.started then return end
	for _, f in pairs(UF.frames) do UF.ShowAuras(f) end
end

-- The auras' and the cast bar's options (UF.TARGET_DEFAULTS): prefix "" for the target (and
-- the focus without its own), "focus." for the focus' own; parent greys them all.
local function TargetRows(P, prefix, parent)
	local auras = P:Check{prefix .. "auras", L.UF_OPT_AURAS, tip = L.UF_OPT_AURAS_TIP, parent = parent, apply = Auras}
	P:Check{prefix .. "aurasBelow", L.UF_OPT_AURAS_BELOW, tip = L.UF_OPT_AURAS_BELOW_TIP, parent = auras, apply = Relayout}
	P:Slider{prefix .. "auraSizeMine", L.UF_OPT_AURA_SIZE_MINE, 14, 32, 1, half = true, parent = auras, apply = Relayout}
	P:Slider{prefix .. "auraSizeOther", L.UF_OPT_AURA_SIZE_OTHER, 12, 28, 1, half = true, parent = auras, apply = Relayout}
	P:Slider{prefix .. "auraPerLine", L.UF_OPT_AURA_PER_LINE, 0, 16, 1, tip = L.UF_OPT_AURA_PER_LINE_TIP, parent = auras,
		format = function(value) return value == 0 and L.UF_AURA_PER_LINE_AUTO or tostring(value) end, apply = Relayout}
	P:Slider{prefix .. "auraMaxDebuffs", L.UF_OPT_AURA_MAX_DEBUFFS, 1, 24, 1, tip = L.UF_OPT_AURA_MAX_TIP, half = true,
		parent = auras, apply = Auras}
	P:Slider{prefix .. "auraMaxBuffs", L.UF_OPT_AURA_MAX_BUFFS, 1, 32, 1, tip = L.UF_OPT_AURA_MAX_TIP, half = true,
		parent = auras, apply = Auras}
	P:Check{prefix .. "auraOthersDebuffs", L.UF_OPT_AURA_OTHERS_DEBUFFS, tip = L.UF_OPT_AURA_OTHERS_DEBUFFS_TIP, half = true,
		parent = auras, apply = Auras}
	P:Check{prefix .. "auraOthersBuffs", L.UF_OPT_AURA_OTHERS_BUFFS, tip = L.UF_OPT_AURA_OTHERS_BUFFS_TIP, half = true,
		parent = auras, apply = Auras}
	-- (the cast bar's side moves the auras when both take one side: a relayout)
	local cast = P:Check{prefix .. "castbar", L.UF_OPT_CAST, parent = parent, apply = Relayout}
	P:Slider{prefix .. "castHeight", L.UF_OPT_CAST_HEIGHT, 8, 24, 1, half = true, parent = cast, apply = Relayout}
	P:Choice{prefix .. "castSide", L.UF_OPT_CAST_SIDE, {
		{"auto", L.UF_CAST_AUTO}, {"above", L.UF_CAST_ABOVE}, {"below", L.UF_CAST_BELOW},
	}, half = true, parent = cast, apply = Relayout}
end

S:AddPage({key = "unitframes", title = L.UF_PAGE, icon = "Interface\\Icons\\INV_Misc_Head_Human_01",
	group = "interface", order = 62, domain = "unitframes", desc = L.UF_DESC,
	db = function() return UF:DB() end, defaults = UF.defaults},
	function(P)
		local module = P:Check{"enabled", L.UF_ENABLE, tip = L.UF_ENABLE_TIP, reload = true}

		P:Section(L.UF_SEC_FRAMES)
		for _, unit in ipairs({"pet", "targettarget", "focus", "focustarget"}) do
			P:Check{"units." .. unit, L[UF.UNITS[unit].label], tip = unit == "focus" and L.UF_FOCUS_TIP or L.UF_UNIT_TIP,
				reload = true, half = true, parent = module}
		end

		P:Check{"units.party", L.UF_PARTY, tip = L.UF_PARTY_TIP, reload = true, half = true, parent = module}

		P:Section(L.UF_SEC_LOOK)
		P:Slider{"scale", L.UF_OPT_SCALE, 0.6, 1.6, 0.05, percent = true, half = true, parent = module, apply = Relayout}
		P:Slider{"width", L.UF_OPT_WIDTH, 140, 280, 4, half = true, parent = module, apply = Relayout}
		P:Check{"classColor", L.UF_OPT_CLASS, tip = L.UF_OPT_CLASS_TIP, parent = module, apply = Redraw}
		P:Choice{"partyHealthColor", L.UF_OPT_PARTY_COLOR, {
			{"same", L.UF_PARTY_COLOR_SAME}, {"class", L.UF_PARTY_COLOR_CLASS}, {"green", L.UF_PARTY_COLOR_GREEN},
		}, tip = L.UF_OPT_PARTY_COLOR_TIP, parent = module, apply = Redraw}
		P:Choice{"healthText", L.UF_OPT_HEALTH_TEXT, {
			{"percent", L.UF_TEXT_PERCENT}, {"value", L.UF_TEXT_VALUE}, {"both", L.UF_TEXT_BOTH}, {"none", L.UF_TEXT_NONE},
		}, parent = module, apply = Redraw}
		P:Check{"powerText", L.UF_OPT_POWER_TEXT, parent = module, apply = Redraw}
		P:Check{"shortNumbers", L.UF_OPT_SHORT_NUMBERS, tip = L.UF_OPT_SHORT_NUMBERS_TIP, parent = module, apply = Redraw}
		P:Check{"healPrediction", L.UF_OPT_HEAL, tip = L.UF_OPT_HEAL_TIP, parent = module, apply = Redraw}
		P:Check{"powerCost", L.UF_OPT_COST, tip = L.UF_OPT_COST_TIP, parent = module, apply = Redraw}

		P:Section(L.UF_SEC_TARGET)
		TargetRows(P, "", module)
		P:Check{"combo", L.UF_OPT_COMBO, parent = module, apply = Redraw}
		P:Check{"rangeFade", L.UF_OPT_RANGE, parent = module, apply = Redraw}
		P:Check{"threatPercent", L.UF_OPT_THREAT, tip = L.UF_OPT_THREAT_TIP, parent = module, apply = Redraw}
		-- the first time on, the focus starts from the target's settings of the moment
		local own = P:Check{"focusOwn", L.UF_OPT_FOCUS_OWN, tip = L.UF_OPT_FOCUS_OWN_TIP, parent = module,
			apply = function(value)
				local db = UF:DB()
				if value and not db.focusSeeded and type(db.focus) == "table" then
					for key in pairs(UF.TARGET_DEFAULTS) do db.focus[key] = db[key] end
					db.focusSeeded = true
				end
				Relayout()
			end}

		P:Section(L.UF_SEC_FOCUS)
		TargetRows(P, "focus.", own)

		P:Section(L.UF_SEC_MOVE)
		P:Note{L.UF_MOVE_NOTE, parent = module}
		P:Note(L.UF_CREDIT)
	end)
