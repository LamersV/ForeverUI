--[[
	ForeverUI - /foui cpu: the addon's CPU and memory, as the game measures them

	CPU comes from the game's addon profiler (C_AddOnProfiler, the one behind the addon list's
	numbers; times in ms per frame): now (average of the last 60 frames), the session's
	average, the last boss fight's, the peak, the share of the whole game and of all addons,
	and how many frames ForeverUI took more than 5/10/50/100 ms. Metric names from
	Blizzard_APIDocumentationGenerated/AddOnProfilerConstantsDocumentation.lua
	(Enum.AddOnProfilerMetric). Memory from GetAddOnMemoryUsage, read out of combat only
	(updating it walks every addon), and what the map's quest data took when it was built
	(F.questDataKB, Map/Quests.lua).

	/foui cpu rec: starts or stops the core's profile (Core/Core.lua, the same one /foui mem
	uses) and lists the handlers that took the most time: which event, timer or hook of which
	file, how many calls, the average and the worst one.
--]]

local _, F = ...
local L = F.L

local Profiler = C_AddOnProfiler
local SLOW = {{5, "CountTimeOver5Ms"}, {10, "CountTimeOver10Ms"}, {50, "CountTimeOver50Ms"}, {100, "CountTimeOver100Ms"}}

-- A number from the profiler, or nil (missing metric, error, or a value that cannot be read).
local function Read(func, ...)
	if not func then return end
	local ok, value = pcall(func, ...)
	if not ok or value == nil or F.IsSecret(value) or type(value) ~= "number" then return end
	return value
end

local function Memory(kb)
	if kb >= 1024 then
		return ("%.1f MB"):format(kb / 1024)
	end
	return ("%.0f KB"):format(kb)
end

-- "value · share of the game · share of all addons" for one time metric
local function TimeLine(text, metric, enum)
	local id = enum[metric]
	local mine = id and Read(Profiler.GetAddOnMetric, F.addon, id)
	if not mine then return end
	local parts = {text:format(mine)}
	local game = Read(Profiler.GetApplicationMetric, id)
	if game and game > 0 then
		parts[#parts + 1] = L.CPU_OF_GAME:format(mine / game * 100)
	end
	local addons = Read(Profiler.GetOverallMetric, id)
	if addons and addons > 0 then
		parts[#parts + 1] = L.CPU_OF_ADDONS:format(mine / addons * 100)
	end
	return "  " .. table.concat(parts, "  ·  "), mine
end

local function ReportCpu()
	local enum = Enum and Enum.AddOnProfilerMetric
	if not (Profiler and Profiler.GetAddOnMetric and enum) then
		print("  " .. L.CPU_MISSING)
		return
	end
	if Profiler.IsEnabled and not Profiler.IsEnabled() then
		print("  " .. L.CPU_DISABLED)
		return
	end

	local now = TimeLine(L.CPU_NOW, "RecentAverageTime", enum)
	if not now then
		print("  " .. L.CPU_NODATA)
		return
	end
	print(now)
	local average = TimeLine(L.CPU_AVERAGE, "SessionAverageTime", enum)
	if average then print(average) end
	local encounter, value = TimeLine(L.CPU_ENCOUNTER, "EncounterAverageTime", enum)
	if encounter and value > 0 then print(encounter) end

	local peak = enum.PeakTime and Read(Profiler.GetAddOnMetric, F.addon, enum.PeakTime)
	if peak then
		print("  " .. L.CPU_PEAK:format(peak))
	end

	local counts = {}
	for _, slow in ipairs(SLOW) do
		local id = enum[slow[2]]
		local count = id and Read(Profiler.GetAddOnMetric, F.addon, id)
		if count then
			counts[#counts + 1] = L.CPU_OVER_ITEM:format(slow[1], count)
		end
	end
	if #counts > 0 then
		print("  " .. L.CPU_OVER .. " " .. table.concat(counts, "  ·  "))
	end
end

local function ReportMemory()
	if not (UpdateAddOnMemoryUsage and GetAddOnMemoryUsage) then return end
	if InCombatLockdown() then
		print("  " .. L.CPU_MEMORY_COMBAT)
		return
	end
	UpdateAddOnMemoryUsage()
	local kb = Read(GetAddOnMemoryUsage, F.addon)
	if kb then
		print("  " .. L.CPU_MEMORY:format(Memory(kb), Memory(collectgarbage("count"))))
	end
	if F.questDataKB then
		print("  " .. L.CPU_QUEST_DATA:format(Memory(F.questDataKB)))
	else
		print("  " .. L.CPU_QUEST_DATA_OFF)
	end
end

local REC_ROWS = 15

local function ReportRecording(profile)
	local seconds = math.max(GetTime() - profile.at, 1)
	local keys = {}
	for key in pairs(profile.ms) do keys[#keys + 1] = key end
	table.sort(keys, function(a, b) return profile.ms[a] > profile.ms[b] end)
	F:Print(L.CPU_REC_REPORT:format(seconds / 60))
	for i = 1, math.min(#keys, REC_ROWS) do
		local key = keys[i]
		local ms, calls = profile.ms[key], profile.calls[key] or 1
		print(("  |cffffd200%s|r  "):format(key) .. L.CPU_REC_ROW:format(ms, ms / seconds, calls,
			ms / calls, profile.peak[key] or 0))
	end
	if #keys == 0 then print("  " .. L.CPU_REC_NOTHING) end
end

F:RegisterCommand("cpu", function(rest)
	if (rest or ""):lower() == "rec" then
		if F:IsProfiling() then
			local profile = F:StopProfile()
			if profile then ReportRecording(profile) end
		else
			F:StartProfile()
			F:Print(L.CPU_REC_STARTED)
		end
		return
	end
	F:Print(L.CPU_HEADER)
	ReportCpu()
	ReportMemory()
end, L.CMD_CPU)
