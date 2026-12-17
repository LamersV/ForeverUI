--[[
	ForeverUI - the "General" page: the minimap button, the HUD (moved in Edit Mode), the parts
	with their state (each with a shortcut to its page), the commands and the credits.
--]]

local _, F = ...
local T = F.Theme
local UI = F.UI
local S = F.Settings
local L = F.L

local PART_HEIGHT = 28

-- {module key (nil: always on), name, page}
local function Parts()
	local hub = F.Hub.L
	return {
		{"bags", hub.MODULE_BAGS, "bags"},
		{"mover", hub.MODULE_MOVER, "windows"},
		{"errors", hub.MODULE_ERRORS, "windows"},
		{"disenchant", hub.SEC_DISENCHANT, "bags"},
		{"sparkles", hub.SECTION_SPARKLES, "interface"},
		{nil, F.L.PAGE_WORLD_MAP, "worldmap"},
		{nil, F.L.PAGE_MINIMAP, "minimap"},
		{nil, F.L.PAGE_GROUPS, "groups"},
	}
end

local function BuildParts(parent, width)
	local frame = CreateFrame("Frame", nil, parent)
	local parts = Parts()
	frame:SetSize(math.min(width, 460), #parts * PART_HEIGHT)
	local states = {}
	for index, part in ipairs(parts) do
		local y = -(index - 1) * PART_HEIGHT
		local name = UI.Label(frame, part[2], "Body")
		name:SetPoint("TOPLEFT", 0, y - 6)
		local state = UI.Label(frame, nil, "Body")
		state:SetPoint("TOPLEFT", 230, y - 6)
		local open = UI.Button(frame, {text = L.OPEN, style = "ghost", width = 80,
			onClick = function() S:Open(part[3]) end})
		open:SetPoint("TOPRIGHT", 0, y - 1)
		states[#states + 1] = {state = state, key = part[1]}
	end
	frame.Refresh = function()
		local modules = F.Hub.db.modules
		for _, info in ipairs(states) do
			local on = not info.key or modules[info.key] ~= false
			info.state:SetText(on and T.Paint("success", L.ON) or T.Paint("textMuted", L.OFF))
		end
	end
	frame:Refresh()
	return frame
end

S:AddPage({key = "general", title = L.PAGE_GENERAL, icon = F.media .. "Hub\\Media\\icon", group = "general",
	order = 0, domain = "core", desc = L.GENERAL_DESC,
	-- (the options button is hidden by default: the chat's sidebar has one, Launcher.lua)
	db = function() return F.saved end, defaults = {launcher = {hide = true}}},
	function(P)
		P:Section(L.SEC_LAUNCHER)
		P:Check{"launcher.hide", L.OPT_LAUNCHER, invert = true, tip = L.OPT_LAUNCHER_TIP,
			apply = function(value) F.Launcher:SetShown("options", value) end}
		local groups = P:Check{"minimap.hide", L.OPT_GROUPS_BUTTON, invert = true, tip = L.OPT_GROUPS_BUTTON_TIP,
			domain = "groups", db = function() return F.Groups.db end, defaults = F.Groups.defaults.account,
			apply = function(value) F.Launcher:SetShown("groups", value) end}
		P:Check{"unreadCounter", F.Groups.L.SET_UNREAD, domain = "groups", parent = groups,
			db = function() return F.Groups.db end, defaults = F.Groups.defaults.account,
			apply = function() F.Launcher:Refresh() end}
		P:Check{"minimap.hide", L.OPT_ERRORS_BUTTON, invert = true, tip = L.OPT_ERRORS_BUTTON_TIP,
			domain = "hub", db = function() return F.Hub.db end, defaults = F.Hub.defaults,
			apply = function(value) F.Launcher:SetShown("errors", value) end}
		P:Note(L.LAUNCHER_HELP)

		-- the HUD moves in the game's Edit Mode (Layout/EditMode.lua); the button is /foui hud
		P:Section(L.SEC_HUD)
		P:Note(L.HUD_NOTE)
		P:Button{L.HUD_MOVE_NOW, tip = L.HUD_MOVE_NOW_TIP, keywords = L.HUD_KEYWORDS, onClick = function()
			-- out of the way, so the boxes can be seen and dragged
			if F.HUD and F.HUD:Toggle() then S:Close() end
		end}

		P:Section(L.SEC_PARTS, {note = L.PARTS_NOTE})
		P:Custom{label = L.SEC_PARTS, build = BuildParts}

		P:Section(L.SEC_COMMANDS)
		P:Note(F.Hub.L.GEN_COMMANDS)
		P:Note(F.Map.L.HELP)
		P:Note(F.Map.L.WAY_HELP)
		P:Note(L.KEYBIND_HELP)

		P:Section(L.SEC_ABOUT)
		P:Note(F.Map.L.DATA_CREDIT)
	end)
