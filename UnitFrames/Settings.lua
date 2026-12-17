--[[
	ForeverUI - unit frames: the options page (Interface > Unit frames)

	Saved in F.saved.unitframes (account). Turning the module or one of its frames on or off
	takes a reload (the frames are made, and the game's parked, at login); the rest applies at
	once: size, bar width and the auras' side re-lay the frames (after the fight when in one; the
	frames keep their place on screen, positions are saved in UIParent units), the auras' switch
	waits for the end of a fight, colours and texts redraw.

	Every frame has its own options (frames.<unit>.<key>, UF.FRAME_KEYS; the party's under
	"party"): the page shows one frame's at a time, picked in "Frame" (the rows' panel field: the
	others stay declared, for profiles and for the Edit Mode, which shows a frame's own when its
	box is clicked: UF.HudOptions).
--]]

local _, F = ...
local L = F.L
local S = F.Settings
local UF = F.UnitFrames

-- the frames, in the picker's order
local FRAMES = {"player", "pet", "target", "targettarget", "focus", "focustarget", "party", "boss"}

local function FrameName(unit)
	if unit == "party" then return L.UF_PARTY end
	if unit == "boss" then return L.UF_BOSSES end
	return L[UF.UNITS[unit].label]
end

-- The rows the Edit Mode shows when one of our frames' boxes is clicked (Layout/EditMode.lua,
-- opts.options): every row of that frame, in the page's order.
function UF.HudOptions(unit)
	return {page = "unitframes", prefix = "frames." .. unit .. ".",
		onOpen = function() UF:DB().editFrame = unit end}
end

-- a reset may leave the saved table without some keys: merged with the defaults again
S:On("Reset", function() UF.InvalidateDB() end)

local function Redraw()
	if UF.started then UF.UpdateAllFrames() end
end

local function Relayout()
	if UF.started then UF.Relayout() end
end

-- the range fade: redrawn (a frame turned off goes back to full), then its checks started or
-- stopped (Extras.lua's UF.WatchRange)
local function RangeFade()
	Redraw()
	if UF.started and UF.WatchRange then UF.WatchRange() end
end

local function Auras()
	if not UF.started then return end
	for _, f in pairs(UF.frames) do UF.ShowAuras(f) end
end

-- The auras' and the cast bar's rows of the target or the focus (prefix "frames.<unit>.");
-- parent greys them all; panel: the page's frame picker.
local function TargetRows(P, prefix, parent, panel)
	local auras = P:Check{prefix .. "auras", L.UF_OPT_AURAS, tip = L.UF_OPT_AURAS_TIP, parent = parent, panel = panel,
		apply = Auras}
	P:Check{prefix .. "aurasBelow", L.UF_OPT_AURAS_BELOW, tip = L.UF_OPT_AURAS_BELOW_TIP, parent = auras, panel = panel,
		apply = Relayout}
	P:Slider{prefix .. "auraSizeMine", L.UF_OPT_AURA_SIZE_MINE, 14, 32, 1, half = true, parent = auras, panel = panel,
		apply = Relayout}
	P:Slider{prefix .. "auraSizeOther", L.UF_OPT_AURA_SIZE_OTHER, 12, 28, 1, half = true, parent = auras, panel = panel,
		apply = Relayout}
	P:Slider{prefix .. "auraPerLine", L.UF_OPT_AURA_PER_LINE, 0, 16, 1, tip = L.UF_OPT_AURA_PER_LINE_TIP, parent = auras,
		panel = panel, format = function(value) return value == 0 and L.UF_AURA_PER_LINE_AUTO or tostring(value) end,
		apply = Relayout}
	P:Slider{prefix .. "auraMaxDebuffs", L.UF_OPT_AURA_MAX_DEBUFFS, 1, 24, 1, tip = L.UF_OPT_AURA_MAX_TIP, half = true,
		parent = auras, panel = panel, apply = Auras}
	P:Slider{prefix .. "auraMaxBuffs", L.UF_OPT_AURA_MAX_BUFFS, 1, 32, 1, tip = L.UF_OPT_AURA_MAX_TIP, half = true,
		parent = auras, panel = panel, apply = Auras}
	P:Check{prefix .. "auraOthersDebuffs", L.UF_OPT_AURA_OTHERS_DEBUFFS, tip = L.UF_OPT_AURA_OTHERS_DEBUFFS_TIP, half = true,
		parent = auras, panel = panel, apply = Auras}
	P:Check{prefix .. "auraOthersBuffs", L.UF_OPT_AURA_OTHERS_BUFFS, tip = L.UF_OPT_AURA_OTHERS_BUFFS_TIP, half = true,
		parent = auras, panel = panel, apply = Auras}
	UF.CastRows(P, prefix, parent, panel)
end

-- The cast bar's rows (the target, the focus, the bosses).
function UF.CastRows(P, prefix, parent, panel)
	-- (the cast bar's side moves the auras when both take one side: a relayout)
	local cast = P:Check{prefix .. "castbar", L.UF_OPT_CAST, parent = parent, panel = panel, apply = Relayout}
	P:Slider{prefix .. "castHeight", L.UF_OPT_CAST_HEIGHT, 8, 24, 1, half = true, parent = cast, panel = panel,
		apply = Relayout}
	P:Choice{prefix .. "castSide", L.UF_OPT_CAST_SIDE, {
		{"auto", L.UF_CAST_AUTO}, {"above", L.UF_CAST_ABOVE}, {"below", L.UF_CAST_BELOW},
	}, half = true, parent = cast, panel = panel, apply = Relayout}
end

-- One frame's rows: its look, then what only it has.
local function FrameRows(P, unit, module)
	local prefix = "frames." .. unit .. "."
	local keys = {}
	for _, key in ipairs(UF.FRAME_KEYS[unit]) do keys[key] = true end
	local function panel() return UF:DB().editFrame == unit end
	local name = FrameName(unit)

	P:Section(name .. " · " .. L.UF_SEC_LOOK, {panel = panel})
	if keys.style then
		P:Choice{prefix .. "style", L.UF_OPT_STYLE, {
			{"ring", L.UF_STYLE_RING}, {"square", L.UF_STYLE_SQUARE},
		}, tip = L.UF_OPT_STYLE_TIP, parent = module, panel = panel, apply = Relayout}
	end
	if keys.focusSize then
		P:Choice{prefix .. "focusSize", L.UF_OPT_FOCUS_SIZE, {
			{"big", L.UF_SIZE_BIG}, {"compact", L.UF_SIZE_COMPACT},
		}, tip = L.UF_OPT_FOCUS_SIZE_TIP, parent = module, panel = panel, apply = Relayout}
	end
	P:Slider{prefix .. "scale", L.UF_OPT_SCALE, 0.6, 1.6, 0.05, percent = true, half = true, parent = module,
		panel = panel, apply = Relayout}
	if keys.width then
		-- (the compact focus has a width of its own)
		P:Slider{prefix .. "width", L.UF_OPT_WIDTH, 140, 280, 4, half = true, parent = module, panel = panel,
			hidden = unit == "focus" and function() return UF.Opt("focus", "focusSize") == "compact" end or nil,
			apply = Relayout}
	end
	P:Check{prefix .. "classColor", L.UF_OPT_CLASS, tip = L.UF_OPT_CLASS_TIP, parent = module, panel = panel,
		apply = Redraw}
	P:Choice{prefix .. "healthText", L.UF_OPT_HEALTH_TEXT, {
		{"percent", L.UF_TEXT_PERCENT}, {"value", L.UF_TEXT_VALUE}, {"both", L.UF_TEXT_BOTH}, {"none", L.UF_TEXT_NONE},
	}, parent = module, panel = panel, apply = Redraw}
	P:Check{prefix .. "powerText", L.UF_OPT_POWER_TEXT, parent = module, panel = panel, apply = Redraw}
	P:Check{prefix .. "shortNumbers", L.UF_OPT_SHORT_NUMBERS, tip = L.UF_OPT_SHORT_NUMBERS_TIP, parent = module,
		panel = panel, apply = Redraw}
	P:Check{prefix .. "healPrediction", L.UF_OPT_HEAL, tip = L.UF_OPT_HEAL_TIP, parent = module, panel = panel,
		apply = Redraw}
	if keys.powerCost then
		P:Check{prefix .. "powerCost", L.UF_OPT_COST, tip = L.UF_OPT_COST_TIP, parent = module, panel = panel,
			apply = Redraw}
	end
	if keys.combo then
		P:Check{prefix .. "combo", L.UF_OPT_COMBO, parent = module, panel = panel, apply = Redraw}
	end
	if keys.rangeFade then
		P:Check{prefix .. "rangeFade", L.UF_OPT_RANGE, parent = module, panel = panel, apply = RangeFade}
	end
	if keys.threatPercent then
		P:Check{prefix .. "threatPercent", L.UF_OPT_THREAT, tip = L.UF_OPT_THREAT_TIP, parent = module, panel = panel,
			apply = Redraw}
	end
	if keys.auras then
		P:Section(name .. " · " .. L.UF_SEC_AURAS, {panel = panel})
		TargetRows(P, prefix, module, panel)
	elseif keys.castbar then
		P:Section(name .. " · " .. L.UF_OPT_CAST, {panel = panel})
		UF.CastRows(P, prefix, module, panel)
	end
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
		P:Check{"units.boss", L.UF_BOSSES, tip = L.UF_BOSS_TIP, reload = true, half = true, parent = module}

		-- one frame's options at a time (the page is laid out again for the frame picked)
		P:Section(L.UF_SEC_EACH)
		local options = {}
		for _, unit in ipairs(FRAMES) do options[#options + 1] = {unit, FrameName(unit)} end
		P:Choice{"editFrame", L.UF_OPT_EDIT_FRAME, options, tip = L.UF_OPT_EDIT_FRAME_TIP, parent = module}
		for _, unit in ipairs(FRAMES) do FrameRows(P, unit, module) end

		P:Section(L.UF_SEC_MOVE)
		P:Note{L.UF_MOVE_NOTE, parent = module}
		P:Note(L.UF_CREDIT)
	end)
