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

		P:Section(L.UF_SEC_LOOK)
		P:Slider{"scale", L.UF_OPT_SCALE, 0.6, 1.6, 0.05, percent = true, half = true, parent = module, apply = Relayout}
		P:Slider{"width", L.UF_OPT_WIDTH, 140, 280, 4, half = true, parent = module, apply = Relayout}
		P:Check{"classColor", L.UF_OPT_CLASS, tip = L.UF_OPT_CLASS_TIP, parent = module, apply = Redraw}
		P:Choice{"healthText", L.UF_OPT_HEALTH_TEXT, {
			{"percent", L.UF_TEXT_PERCENT}, {"value", L.UF_TEXT_VALUE}, {"both", L.UF_TEXT_BOTH}, {"none", L.UF_TEXT_NONE},
		}, parent = module, apply = Redraw}
		P:Check{"powerText", L.UF_OPT_POWER_TEXT, parent = module, apply = Redraw}
		P:Check{"healPrediction", L.UF_OPT_HEAL, tip = L.UF_OPT_HEAL_TIP, parent = module, apply = Redraw}
		P:Check{"powerCost", L.UF_OPT_COST, tip = L.UF_OPT_COST_TIP, parent = module, apply = Redraw}

		P:Section(L.UF_SEC_TARGET)
		P:Check{"auras", L.UF_OPT_AURAS, tip = L.UF_OPT_AURAS_TIP, parent = module, apply = Auras}
		P:Check{"aurasBelow", L.UF_OPT_AURAS_BELOW, tip = L.UF_OPT_AURAS_BELOW_TIP, parent = module, apply = Relayout}
		P:Check{"castbar", L.UF_OPT_CAST, half = true, parent = module, apply = Redraw}
		P:Check{"combo", L.UF_OPT_COMBO, half = true, parent = module, apply = Redraw}
		P:Check{"rangeFade", L.UF_OPT_RANGE, parent = module, apply = Redraw}
		P:Check{"threatPercent", L.UF_OPT_THREAT, tip = L.UF_OPT_THREAT_TIP, parent = module, apply = Redraw}

		P:Section(L.UF_SEC_MOVE)
		P:Note{L.UF_MOVE_NOTE, parent = module}
		P:Note(L.UF_CREDIT)
	end)
