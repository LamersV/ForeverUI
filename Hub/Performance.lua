--[[
	Performance: a small always-visible line with FPS, latency, Lua memory and
	the clock. One update per second using only cheap calls; the per-addon memory
	(costly: it walks every addon) is read only while the tooltip is open, at
	most every 10 seconds and never in combat.

	CPU: the game does not tell addons how busy the processor or the video card
	are. What it does measure is the time addons take every frame (the addon
	profiler behind the game's own addon list); the tooltip shows that, the
	share of the frame it takes and the heaviest addons.
--]]

local _, F = ...
local ns = F.Hub
local L = ns.L

F.AddStrings({
	-- performance
	PERF_TITLE = "Performance",
	PERF_FPS = "FPS",
	PERF_FPS_AVERAGE = "Average (last minute)",
	PERF_FPS_LOWEST = "Lowest",
	PERF_FRAME_TIME = "Frame time",
	PERF_LATENCY_HOME = "Latency (home)",
	PERF_LATENCY_WORLD = "Latency (world)",
	PERF_BANDWIDTH = "Bandwidth in / out",
	PERF_MEMORY = "Interface memory (Lua)",
	PERF_CPU = "Addon CPU (per frame)",
	PERF_CPU_PEAK = "Peak",
	PERF_CPU_NONE = "not measured by this client",
	PERF_CPU_SYSTEM = "The game does not tell addons the whole CPU and GPU usage: see them in the NVIDIA overlay (Alt+R).",
	PERF_MORE = "+%d more addons",
	PERF_MORE_ONE = "+%d more addon",
	PERF_ADDONS_COMBAT = "Addon memory is read out of combat.",
	PERF_FREED = "%s of memory freed.",
	PERF_COMBAT = "Only out of combat: freeing memory freezes the game for a moment.",
	PERF_COMMAND = "Show or hide the performance line",
}, {
	PERF_TITLE = "Desempenho",
	PERF_FPS = "FPS",
	PERF_FPS_AVERAGE = "Média (último minuto)",
	PERF_FPS_LOWEST = "Mínimo",
	PERF_FRAME_TIME = "Tempo por quadro",
	PERF_LATENCY_HOME = "Latência (casa)",
	PERF_LATENCY_WORLD = "Latência (mundo)",
	PERF_BANDWIDTH = "Banda entrada / saída",
	PERF_MEMORY = "Memória da interface (Lua)",
	PERF_CPU = "CPU dos addons (por quadro)",
	PERF_CPU_PEAK = "Pico",
	PERF_CPU_NONE = "não medido neste cliente",
	PERF_CPU_SYSTEM = "O jogo não informa aos addons o uso total de CPU e GPU: veja no overlay da NVIDIA (Alt+R).",
	PERF_MORE = "+%d outros addons",
	PERF_MORE_ONE = "+%d outro addon",
	PERF_ADDONS_COMBAT = "A memória por addon é lida fora de combate.",
	PERF_FREED = "%s de memória liberados.",
	PERF_COMBAT = "Só fora de combate: liberar memória congela o jogo por um instante.",
	PERF_COMMAND = "Mostrar ou esconder a linha de desempenho",
})

local T = F.Theme
local Skin = T.Skin

local Performance = ns:NewModule("Performance")

local GetFramerate, GetNetStats, GetTime = GetFramerate, GetNetStats, GetTime
local floor, max, min = math.floor, math.max, math.min

local POSITION = "ForeverHubPerformance"
local SAMPLES = 60 -- seconds of FPS kept for the average
local ADDON_ROWS = 8
local GREEN, YELLOW, RED = T.Hex("success"), T.Hex("warning"), T.Hex("danger")
-- the HUD's box: the theme's surface with a soft gold rim, brighter under the mouse
local HUD_STYLE = {normal = {"surface", "rimSoft"}, hover = {"surface", "rim"}}

local frame, settings, ticker
local samples, sampleIndex, sampleCount = {}, 0, 0
local lowest
local ignoreUntil = 0 -- loading screens drag the FPS down; skip a few seconds after them
local parts = {}
local addons, addonCount, addonTime = {}, 0, -math.huge

local Profiler = C_AddOnProfiler
local METRIC = Enum and Enum.AddOnProfilerMetric
local CPU_ROWS = 5
local cpuRows, cpuCount = {}, 0

local function FpsColor(fps)
	if fps >= 50 then return GREEN elseif fps >= 30 then return YELLOW end
	return RED
end

local function MsColor(ms)
	if ms < 100 then return GREEN elseif ms < 250 then return YELLOW end
	return RED
end

local function Memory(kb)
	if kb >= 1024 then
		return ("%.1f MB"):format(kb / 1024)
	end
	return ("%.0f KB"):format(kb)
end

local function Latency()
	local _, _, home, world = GetNetStats()
	return home or 0, world or 0
end

local function Sample(fps)
	if GetTime() < ignoreUntil then return end
	sampleIndex = sampleIndex % SAMPLES + 1
	samples[sampleIndex] = fps
	sampleCount = min(sampleCount + 1, SAMPLES)
	if not lowest or fps < lowest then
		lowest = fps
	end
end

local function Average()
	if sampleCount == 0 then return end
	local total = 0
	for i = 1, sampleCount do
		total = total + samples[i]
	end
	return total / sampleCount
end

local function Update()
	if not frame then return end
	local fps = GetFramerate()
	Sample(fps)

	local n = 0
	if settings.fps then
		n = n + 1
		parts[n] = ("%s%d|r fps"):format(FpsColor(fps), floor(fps + 0.5))
	end
	if settings.latency then
		-- the worse of the two: either one makes the game feel slow
		local ms = max(Latency())
		n = n + 1
		parts[n] = ("%s%d|r ms"):format(MsColor(ms), ms)
	end
	if settings.memory then
		n = n + 1
		parts[n] = Memory(collectgarbage("count"))
	end
	if settings.clock then
		n = n + 1
		parts[n] = date("%H:%M")
	end
	for i = n + 1, #parts do
		parts[i] = nil
	end

	frame.Text:SetText(table.concat(parts, "  ·  "))
	frame:SetSize(floor(frame.Text:GetStringWidth() + 2 * T.space.sm + 0.5), T.size.controlSmall)
end


--[[ Tooltip ]]--

local function SortByMemory(a, b)
	return a.kb > b.kb
end

-- Fills the reused `addons` rows; returns the total of the addons' memory.
local function ReadAddons()
	if not (UpdateAddOnMemoryUsage and GetAddOnMemoryUsage) then return end
	if InCombatLockdown() then return end
	if GetTime() - addonTime >= 10 then
		addonTime = GetTime()
		UpdateAddOnMemoryUsage()
	end

	addonCount = 0
	for i = 1, C_AddOns.GetNumAddOns() do
		if C_AddOns.IsAddOnLoaded(i) then
			local kb = GetAddOnMemoryUsage(i)
			if kb and kb > 0 then
				addonCount = addonCount + 1
				local row = addons[addonCount]
				if not row then
					row = {}
					addons[addonCount] = row
				end
				local name, title = C_AddOns.GetAddOnInfo(i)
				row.name = title or name
				row.kb = kb
			end
		end
	end
	for i = addonCount + 1, #addons do
		addons[i] = nil
	end
	table.sort(addons, SortByMemory)
	return true
end

--[[ Addon CPU (game's addon profiler, values in ms per frame) ]]--

local function ProfilerReady()
	return Profiler and METRIC and Profiler.GetOverallMetric and Profiler.GetAddOnMetric
		and (not Profiler.IsEnabled or Profiler.IsEnabled())
end

-- Share of the frame taken by addons: under 5% is light, over 15% is felt.
local function ShareColor(percent)
	if percent < 5 then return GREEN elseif percent < 15 then return YELLOW end
	return RED
end

local function SortByTime(a, b)
	return a.ms > b.ms
end

-- Fills the reused `cpuRows` with the addons that took any time recently.
local function ReadCpu()
	cpuCount = 0
	for i = 1, C_AddOns.GetNumAddOns() do
		if C_AddOns.IsAddOnLoaded(i) then
			local name, title = C_AddOns.GetAddOnInfo(i)
			local ok, ms = pcall(Profiler.GetAddOnMetric, name, METRIC.RecentAverageTime)
			if ok and ms and ms >= 0.005 then
				cpuCount = cpuCount + 1
				local row = cpuRows[cpuCount]
				if not row then
					row = {}
					cpuRows[cpuCount] = row
				end
				row.name = title or name
				row.ms = ms
			end
		end
	end
	for i = cpuCount + 1, #cpuRows do
		cpuRows[i] = nil
	end
	table.sort(cpuRows, SortByTime)
end

-- tooltip lines in the theme's colours: label and value (tokens, default text), grey notes
local function Pair(label, value, valueToken, labelToken)
	local r, g, b = T.RGBA(labelToken or "text")
	local vr, vg, vb = T.RGBA(valueToken or "text")
	GameTooltip:AddDoubleLine(label, value, r, g, b, vr, vg, vb)
end

local function Note(text, wrap)
	local r, g, b = T.RGBA("textMuted")
	GameTooltip:AddLine(text, r, g, b, wrap)
end

local function AddCpu()
	GameTooltip:AddLine(" ")
	if not ProfilerReady() then
		Pair(L.PERF_CPU, L.PERF_CPU_NONE, "textMuted")
	else
		local overall = Profiler.GetOverallMetric(METRIC.RecentAverageTime) or 0
		local app = Profiler.GetApplicationMetric and Profiler.GetApplicationMetric(METRIC.RecentAverageTime)
		local value = ("%.2f ms"):format(overall)
		if app and app > 0 then
			local percent = overall / app * 100
			value = value .. (" (%s%.1f%%|r)"):format(ShareColor(percent), percent)
		end
		Pair(L.PERF_CPU, value)
		local peak = METRIC.PeakTime and Profiler.GetOverallMetric(METRIC.PeakTime)
		if peak then
			Pair(L.PERF_CPU_PEAK, ("%.1f ms"):format(peak))
		end
		ReadCpu()
		for i = 1, min(cpuCount, CPU_ROWS) do
			local row = cpuRows[i]
			Pair("   " .. row.name, ("%.2f ms"):format(row.ms), "textMuted", "textMuted")
		end
		if cpuCount > CPU_ROWS then
			Note("   " .. ns:Plural("PERF_MORE", cpuCount - CPU_ROWS))
		end
	end
	Note(L.PERF_CPU_SYSTEM, true)
end

local function OnEnter(self)
	GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
	GameTooltip:SetText(L.PERF_TITLE)

	local fps = GetFramerate()
	local average = Average()
	Pair(L.PERF_FPS, ("%s%.0f|r"):format(FpsColor(fps), fps))
	if average then
		Pair(L.PERF_FPS_AVERAGE, ("%.0f"):format(average))
	end
	if lowest then
		Pair(L.PERF_FPS_LOWEST, ("%.0f"):format(lowest))
	end
	if fps > 0 then
		Pair(L.PERF_FRAME_TIME, ("%.1f ms"):format(1000 / fps))
	end
	AddCpu()

	local home, world = Latency()
	local bandwidthIn, bandwidthOut = GetNetStats()
	GameTooltip:AddLine(" ")
	Pair(L.PERF_LATENCY_HOME, ("%s%d|r ms"):format(MsColor(home), home))
	Pair(L.PERF_LATENCY_WORLD, ("%s%d|r ms"):format(MsColor(world), world))
	if bandwidthIn then
		Pair(L.PERF_BANDWIDTH, ("%.1f / %.1f KB/s"):format(bandwidthIn, bandwidthOut or 0))
	end

	GameTooltip:AddLine(" ")
	Pair(L.PERF_MEMORY, Memory(collectgarbage("count")))
	if ReadAddons() then
		for i = 1, min(addonCount, ADDON_ROWS) do
			local row = addons[i]
			Pair("   " .. row.name, Memory(row.kb), "textMuted", "textMuted")
		end
		if addonCount > ADDON_ROWS then
			Note("   " .. ns:Plural("PERF_MORE", addonCount - ADDON_ROWS))
		end
	elseif InCombatLockdown() then
		Note("   " .. L.PERF_ADDONS_COMBAT)
	end

	GameTooltip:AddLine(" ")
	Note(L.PERF_HINT, true)
	GameTooltip:Show()
end

local function RefreshTooltip()
	if frame and GameTooltip:IsOwned(frame) then
		OnEnter(frame)
	end
end


--[[ Frame ]]--

local function DefaultPoint()
	frame:ClearAllPoints()
	frame:SetPoint("TOP", UIParent, "TOP", 0, -4)
end

local function Tick()
	Update()
	RefreshTooltip()
end

local function CollectGarbage()
	if InCombatLockdown() then
		ns:Print(L.PERF_COMBAT)
		return
	end
	local before = collectgarbage("count")
	collectgarbage("collect")
	ns:Print(L.PERF_FREED:format(Memory(max(0, before - collectgarbage("count")))))
	addonTime = -math.huge -- the per-addon memory is read again now, not up to 10 s later
	Tick()
end

local function Create()
	frame = CreateFrame("Frame", "ForeverHubPerformance", UIParent)
	frame:SetFrameStrata("MEDIUM")
	frame:SetClampedToScreen(true)
	frame:SetMovable(true)
	frame:EnableMouse(true)
	frame:RegisterForDrag("LeftButton")
	Skin.Box(frame, "card")
	frame.fuiStyle = HUD_STYLE
	Skin.SetState(frame, "normal")

	frame.Text = T.Text(frame, "SmallText")
	frame.Text:SetPoint("CENTER")

	if not F.ApplyPoint(ns.db.positions, POSITION, frame) then
		DefaultPoint()
	end

	frame:SetScript("OnDragStart", function(self)
		GameTooltip_Hide()
		self:StartMoving()
	end)
	frame:SetScript("OnDragStop", function(self)
		self:StopMovingOrSizing()
		self:SetUserPlaced(false)
		F.SavePoint(ns.db.positions, POSITION, self)
	end)
	frame:SetScript("OnMouseUp", function(_, mouse)
		if mouse == "RightButton" then
			Performance:ResetStats()
		elseif mouse == "LeftButton" and IsShiftKeyDown() then
			CollectGarbage()
		end
	end)
	frame:SetScript("OnEnter", function(self)
		Skin.SetState(self, "hover")
		OnEnter(self)
	end)
	frame:SetScript("OnLeave", function(self)
		Skin.SetState(self, "normal")
		GameTooltip_Hide()
	end)
	-- also moved in the game's Edit Mode (Layout/EditMode.lua): same key, save and reset
	if F.HUD then
		F.HUD:Register(frame, {key = POSITION, label = L.PERF_TITLE,
			options = {page = "interface", paths = {"performance.show", "performance.fps", "performance.latency",
				"performance.memory", "performance.clock"}},
			save = function(self) F.SavePoint(ns.db.positions, POSITION, self) end,
			reset = function() Performance:ResetPosition() end,
			shown = function(self) return self:IsShown() end})
	end
	frame:SetScript("OnShow", function()
		Update()
		ticker = ticker or C_Timer.NewTicker(1, ns:Track("performance:tick", Tick))
	end)
	frame:SetScript("OnHide", function()
		if ticker then
			ticker:Cancel()
			ticker = nil
		end
	end)
	frame:Hide()
end

function Performance:ResetStats()
	wipe(samples)
	sampleIndex, sampleCount, lowest = 0, 0, nil
	RefreshTooltip()
end

function Performance:ResetPosition()
	ns.db.positions[POSITION] = nil
	if frame then
		DefaultPoint()
	end
end

function Performance:Refresh()
	local show = settings.show and (settings.fps or settings.latency or settings.memory or settings.clock)
	if show and not frame then
		Create()
	end
	if frame then
		frame:SetShown(show)
		if show then
			Update()
		end
	end
end

function Performance:Toggle()
	settings.show = not settings.show
	self:Refresh()
end

function Performance:OnInitialize()
	settings = ns.db.performance
end

function Performance:OnLogin()
	ns:RegisterEvent("LOADING_SCREEN_ENABLED", function()
		ignoreUntil = math.huge
	end)
	ns:RegisterEvent("PLAYER_ENTERING_WORLD", function()
		ignoreUntil = GetTime() + 5
	end)
	ns:RegisterCommand("perf", function() Performance:Toggle() end, L.PERF_COMMAND)
	self:Refresh()
end
