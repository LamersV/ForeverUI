--[[
	ForeverMap: the minimap's top bar, layout and start (see Core.lua).

	One block inside one rim: on top a bar (day and night, zone, real and game time,
	calendar), a divider, then the map with a square button in each corner (Buttons.lua)
	and the game's coordinates at the bottom center. The minimap's box (the one Edit Mode
	shows) is made exactly that size. The bar keeps one size on screen whatever the map's
	size.
--]]

local _, F = ...
local ns = F.Map
local L = ns.L

F.AddStrings({
	-- settings
	MINI_CLOCK = "%s  |cffaaaaaa·  realm %s|r",
	MINI_CLOCK_TITLE = "Clock",
	MINI_TRACKING_HINT = "Click: choose what to track",
	MINI_DATE = "%A, %m/%d/%Y",
	MINI_CALENDAR_HINT = "Click: calendar",
	MINI_TIME_LOCAL = "Local time",
	MINI_TIME_GAME = "Realm time",
	MINI_CLOCK_HINT = "Click: the game's clock (alarm and stopwatch)",
}, {
	MINI_CLOCK = "%s  |cffaaaaaa·  jogo %s|r",
	MINI_CLOCK_TITLE = "Relógio",
	MINI_TRACKING_HINT = "Clique: escolher o que rastrear",
	MINI_DATE = "%d/%m/%Y",
	MINI_CALENDAR_HINT = "Clique: calendário",
	MINI_TIME_LOCAL = "Hora real",
	MINI_TIME_GAME = "Hora do jogo",
	MINI_CLOCK_HINT = "Clique: relógio do jogo (alarme e cronômetro)",
})

local MiniMap = ns.Minimap
local S = ns.MinimapState
local T = F.Theme
local Skin = T.Skin

local abs, max = math.abs, math.max
local Run = S.Run

local BAR, BORDER = T.size.titleBar, 5 -- top bar height; border outside the map
local CLOCK_EVERY = 10 -- seconds between looks at the clock (it shows minutes: at most this late)


-- The day and night indicator: a nameless frame in the minimap's container.
local function DayNight()
	local container = MinimapCluster and MinimapCluster.MinimapContainer
	if not container then return end
	for _, frame in ipairs({container:GetChildren()}) do
		if frame ~= Minimap and not frame:GetName() and frame ~= container.PlayerCoords then
			local width, height = frame:GetSize()
			if width >= 30 and width <= 56 and abs(width - height) < 2 then
				return frame
			end
		end
	end
end


--[[ Top bar ]]--

local bar, trackingHome, calendarHome, clock
local weatherHome -- the game's day and night indicator sits here, at the left of the bar

local function GameTimeText()
	local hour, minute = GetGameTime()
	return ("%02d:%02d"):format(hour or 0, minute or 0)
end

local lastClock, lastDay
local function UpdateClock()
	if not clock then return end
	local text = L.MINI_CLOCK:format(date("%H:%M"), GameTimeText())
	local day = tostring(tonumber(date("%d"))) -- (no leading zero)
	if day ~= lastDay then
		lastDay = day
		calendarHome.Day:SetText(day)
	end
	if text ~= lastClock then
		lastClock = text
		clock.Text:SetText(text)
		clock:SetWidth(clock.Text:GetStringWidth() + 6)
	end
end

-- The bar's tooltips: the title as the tracking button's (S.ShowTip), the rest in the theme's text
-- colours, the click's hint muted.
local function ClockTooltip(self)
	S.ShowTip(self, TIMEMANAGER_TITLE or L.MINI_CLOCK_TITLE, nil, "ANCHOR_BOTTOM")
	local r, g, b = T.RGBA("textMuted")
	local tr, tg, tb = T.RGBA("text")
	GameTooltip:AddDoubleLine(L.MINI_TIME_LOCAL, date("%H:%M"), r, g, b, tr, tg, tb)
	GameTooltip:AddDoubleLine(L.MINI_TIME_GAME, GameTimeText(), r, g, b, tr, tg, tb)
	GameTooltip:AddLine(L.MINI_CLOCK_HINT, r, g, b)
	GameTooltip:Show()
end

local function CalendarTooltip(self)
	S.ShowTip(self, date(L.MINI_DATE), nil, "ANCHOR_BOTTOM")
	local r, g, b = T.RGBA("textMuted")
	GameTooltip:AddLine(L.MINI_CALENDAR_HINT, r, g, b)
	GameTooltip:Show()
end

local function CreateBar()
	local cluster = MinimapCluster
	bar = CreateFrame("Frame", nil, cluster)
	bar:SetFrameLevel(Minimap:GetFrameLevel() + 3)
	-- (opaque: the game's zone header lies under it)
	local background = bar:CreateTexture(nil, "BACKGROUND")
	background:SetAllPoints()
	background:SetColorTexture(T.RGBA("windowTop"))
	local divider = Skin.Line(bar, "rimSoft") -- a gold separator
	divider:SetPoint("BOTTOMLEFT")
	divider:SetPoint("BOTTOMRIGHT")
	S.ours[bar] = true

	-- tracking, in the top left corner of the map: our menu; the tooltip says what is tracked
	local onMouseDown, onClick = S.MenuToggle(S.ShowTrackingMenu, S.IsTrackingMenuOpen, S.CloseTrackingMenu)
	trackingHome = S.BarButton(Minimap, onClick, function(self)
		S.ShowTip(self, L.MINI_TRACKING, L.MINI_TRACKING_HINT)
	end, onMouseDown)
	trackingHome:SetFrameLevel(Minimap:GetFrameLevel() + 7)
	S.ButtonIcon(trackingHome, S.MEDIA .. "tracking")
	S.ours[trackingHome] = true
	S.trackingHome = trackingHome
	if ns.db.miniClutter then S.AddHover(trackingHome) end

	-- the game's day and night indicator, at the left of the bar
	weatherHome = CreateFrame("Frame", nil, bar)
	S.SkinBox(weatherHome)
	weatherHome:SetPoint("LEFT", 3, 0)

	-- calendar: opens the game's calendar
	calendarHome = S.BarButton(bar, function()
		if ToggleCalendar then
			ToggleCalendar()
		elseif GameTimeFrame then
			GameTimeFrame:Click()
		end
	end, CalendarTooltip)
	calendarHome:SetPoint("RIGHT", -3, 0)
	S.ButtonIcon(calendarHome, S.MEDIA .. "calendar")
	if ns.db.miniClutter then S.AddHover(calendarHome) end
	-- today's day in the corner, like the count on the addons button
	calendarHome.Day = T.Text(calendarHome, "Number")
	calendarHome.Day:SetPoint("BOTTOMRIGHT", -2, 2)

	-- real time and game time; a click opens the game's clock (alarm, stopwatch)
	clock = CreateFrame("Button", nil, bar)
	clock:SetPoint("RIGHT", calendarHome, "LEFT", -T.space.xs, 0)
	clock:SetHeight(BAR)
	clock.Text = T.Text(clock, "Body")
	clock.Text:SetPoint("RIGHT")
	clock:SetScript("OnEnter", ClockTooltip)
	clock:SetScript("OnLeave", GameTooltip_Hide)
	clock:SetScript("OnClick", function()
		if TimeManager_Toggle then
			TimeManager_Toggle()
		elseif TimeManagerClockButton then
			TimeManagerClockButton:Click()
		end
	end)
	-- (looked at while the bar shows, and at once when it shows again)
	C_Timer.NewTicker(CLOCK_EVERY, function()
		if bar:IsVisible() then UpdateClock() end
	end)
	bar:HookScript("OnShow", UpdateClock)
	UpdateClock()
end

local function PlaceBar()
	local cluster = MinimapCluster
	local zone = cluster and cluster.ZoneTextButton
	if not cluster then return end
	if not bar then CreateBar() end
	local ratio = Minimap:GetEffectiveScale() / bar:GetEffectiveScale()
	bar:ClearAllPoints()
	bar:SetPoint("BOTTOMLEFT", Minimap, "TOPLEFT", 0, 1 * ratio)
	bar:SetPoint("BOTTOMRIGHT", Minimap, "TOPRIGHT", 0, 1 * ratio)
	bar:SetHeight(BAR)

	local inner = BAR - T.space.xs
	weatherHome:SetSize(inner, inner)
	calendarHome:SetSize(inner, inner)
	S.Adopt(DayNight(), weatherHome, 0.92, true)
	-- the game's tracking and calendar buttons are replaced by ours
	local blizzard = S.blizzard
	local replaced = {
		tracking = blizzard.tracking,
		trackingButton = blizzard.tracking and blizzard.tracking.Button,
		calendar = blizzard.calendar,
		clock = blizzard.clock,
	}
	for _, frame in pairs(replaced) do
		ns.Own(frame).replaced = true -- never shown again by the hover option
		frame:SetAlpha(0)
		frame:EnableMouse(false)
	end


	if zone then
		zone:ClearAllPoints()
		zone:SetPoint("TOPLEFT", weatherHome, "TOPRIGHT", T.space.xs, 2)
		zone:SetPoint("BOTTOMRIGHT", clock, "BOTTOMLEFT", -6, 0)
		zone:SetFrameLevel(bar:GetFrameLevel() + 2)
		if not ns.Own(zone).faded then
			ns.Own(zone).faded = true
			S.FadeTextures(zone)
			local text = MinimapZoneText or (zone.GetFontString and zone:GetFontString())
			if text then
				text:SetFontObject(T.font.Body) -- (the game colours it by the zone's PvP state)
				-- a long name ends in "..." before the clock instead of running under it
				text:ClearAllPoints()
				text:SetPoint("LEFT", zone, "LEFT", 0, -1)
				text:SetPoint("RIGHT", zone, "RIGHT", 0, -1)
				text:SetJustifyH("LEFT")
				text:SetWordWrap(false)
				if text.SetMaxLines then text:SetMaxLines(1) end
			end
		end
	end

	-- the map's rim goes around the bar as well (and the dark body under it, anchored to it)
	local mapBorder = S.mapBorder
	if mapBorder then
		mapBorder:ClearAllPoints()
		mapBorder:SetPoint("TOPLEFT", bar, "TOPLEFT", -BORDER, BORDER)
		mapBorder:SetPoint("BOTTOMRIGHT", Minimap, "BOTTOMRIGHT", BORDER, -BORDER)
		if S.mapBack then
			S.mapBack:SetFrameLevel(max(0, Minimap:GetFrameLevel() - 1)) -- (still under the map)
		end
	end
end

-- Size of the square map at 100%: the game's round map is 198, too small for a
-- square with a bar and corner buttons of their own size.
local MAP_SIZE = 250

-- The minimap's box hugs the map, the bar and the border.
local function SizeCluster()
	local cluster = MinimapCluster
	if not cluster then return end
	if abs(Minimap:GetWidth() - MAP_SIZE) > 0.5 or abs(Minimap:GetHeight() - MAP_SIZE) > 0.5 then
		Minimap:SetSize(MAP_SIZE, MAP_SIZE)
	end
	local ratio = Minimap:GetEffectiveScale() / cluster:GetEffectiveScale()
	local width = (Minimap:GetWidth() + BORDER * 2) * ratio
	local height = (Minimap:GetHeight() + BORDER * 2 + 1) * ratio + BAR
	if abs(cluster:GetWidth() - width) > 0.5 or abs(cluster:GetHeight() - height) > 0.5 then
		cluster:SetSize(width, height)
	end
	Minimap:ClearAllPoints()
	Minimap:SetPoint("BOTTOM", cluster, "BOTTOM", 0, BORDER)
end

function MiniMap:Align()
	if not ns.db.miniSquare then return end
	SizeCluster()
	PlaceBar()
	S.PlaceCorners()
end


--[[ /foui map quadros: what is around the minimap, to copy ]]--

local function Describe(frame, label, cx, cy, ms)
	local ok, key = pcall(function() return frame.GetParentKey and frame:GetParentKey() end)
	local name = frame.GetName and frame:GetName() or (ok and key and ("." .. key)) or "?"
	local width, height = frame:GetSize()
	local fx, fy = frame:GetCenter()
	local where = "?"
	if fx and cx then
		local fs = frame:GetEffectiveScale()
		where = ("%+.0f,%+.0f"):format((fx * fs - cx * ms) / ms, (fy * fs - cy * ms) / ms)
	end
	local point, relative, relativePoint, x, y = frame:GetPoint(1)
	local relativeName = relative and relative.GetName and relative:GetName() or "?"
	local anchor = point and ("%s>%s.%s %+.0f,%+.0f"):format(point, relativeName, relativePoint or "?", x or 0, y or 0) or "-"
	return ("%s%s [%s] %.0fx%.0f shown=%s vis=%s a=%.2f %s/%d centro=%s ancora=%s"):format(label, name,
		frame:GetObjectType(), width or 0, height or 0, tostring(frame:IsShown()), tostring(frame:IsVisible()),
		frame:GetAlpha(), frame.GetFrameStrata and frame:GetFrameStrata() or "-",
		frame.GetFrameLevel and frame:GetFrameLevel() or 0, where, anchor)
end

local function Dump()
	local ours = S.ours
	local lines = {}
	local cx, cy = Minimap:GetCenter()
	local ms = Minimap:GetEffectiveScale()
	lines[#lines + 1] = ("Minimap %.0fx%.0f escala=%.2f forma=%s"):format(Minimap:GetWidth(), Minimap:GetHeight(), ms,
		GetMinimapShape and GetMinimapShape() or "?")
	local function Walk(frame, label, depth)
		for _, child in ipairs({frame:GetChildren()}) do
			if not ours[child] then
				lines[#lines + 1] = Describe(child, label, cx, cy, ms)
				if depth < 2 then Walk(child, label .. "  ", depth + 1) end
			end
		end
	end
	for _, info in ipairs({{"MinimapCluster", MinimapCluster}, {"Minimap", Minimap}, {"MinimapBackdrop", MinimapBackdrop}}) do
		if info[2] then
			lines[#lines + 1] = "== " .. info[1]
			Walk(info[2], "", info[2] == Minimap and 2 or 1)
		end
	end
	lines[#lines + 1] = "== globais"
	for _, name in ipairs({"QueueStatusButton", "ExpansionLandingPageMinimapButton", "GameTimeFrame", "TimeManagerClockButton",
		"MiniMapLFGFrame", "LFGMinimapFrame", "MiniMapMailFrame", "MiniMapTracking", "MinimapZoneTextButton"}) do
		local frame = _G[name]
		lines[#lines + 1] = frame and frame.GetObjectType and Describe(frame, "", cx, cy, ms) or (name .. " (não existe)")
	end
	local text = table.concat(lines, "\n")
	local hub = F.Hub
	if hub and hub.Chat and hub.Chat.OpenCopy then
		hub.Chat:OpenCopy("ForeverUI: minimapa", text)
	else
		for _, line in ipairs(lines) do print(line) end
	end
end
MiniMap.Dump = Dump


--[[ Module ]]--

ns:On("Login", function()
	S.FindParts()
	Run(S.ApplyShape)
	Run(function() MiniMap:ApplyScale() end)
	Run(S.SetupZoom)
	Run(S.SetupTracking)
	Run(S.ApplyClutter)
	Run(S.SetupDrawer)
	Run(S.SetupPins)
	Run(S.SetupPing)
	Run(function() MiniMap:ApplyCompass() end)
	-- (as before the split: the list stops at the first missing frame)
	for _, frame in ipairs({S.handle, S.pinLayer, S.ping}) do
		if frame then S.ours[frame] = true end
	end
	-- once the game has laid the minimap out
	local function Align() Run(function() MiniMap:Align() end) end
	C_Timer.After(1, Align)
	ns:RegisterEvent("PLAYER_ENTERING_WORLD", function() C_Timer.After(0.5, Align) end)
	-- the game may give the map back its own size
	Minimap:HookScript("OnSizeChanged", function() ns:Defer("miniAlign", Align, 0.1) end)
	if MinimapCluster then
		MinimapCluster:HookScript("OnSizeChanged", function() ns:Defer("miniAlign", Align, 0.1) end)
		-- Edit Mode settings of the minimap (size, icon scale, header)
		if MinimapCluster.UpdateSystemSetting then
			hooksecurefunc(MinimapCluster, "UpdateSystemSetting", function() ns:Defer("miniAlign", Align, 0.1) end)
		end
		-- Edit Mode's minimap size scales the container
		if MinimapCluster.MinimapContainer then
			hooksecurefunc(MinimapCluster.MinimapContainer, "SetScale", function() ns:Defer("miniAlign", Align, 0.1) end)
		end
		if MinimapCluster.SetHeaderUnderneath then
			hooksecurefunc(MinimapCluster, "SetHeaderUnderneath", function() ns:Defer("miniAlign", Align, 0.1) end)
		end
	end
end)
