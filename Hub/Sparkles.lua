--[[
	Quest item sparkle: the game's own loot sparkle on quest items
	(outlineModeShowLootEffectWhenDisabled) is held on (CVars:Hold, Hub/CVars.lua): the
	player's value comes back when it is switched off. Not at logout: the client reads it only
	when the game starts (CVars:ReadAtStartup). Graphics presets switch it off, so it is held
	again after them.

	The light on the object you are about to use (ore, herbs, quest objects, chests...) is
	the Glow module (Glow\Glow.lua). Both belong to the "sparkles" module switch.
--]]

local _, F = ...
local ns = F.Hub

F.AddStrings({
	-- automation
	SPARKLES_RESTART = "the quest item sparkle goes away after restarting the game (/reload is not enough).",
}, {
	SPARKLES_RESTART = "o brilho dos itens de missão só some depois de reiniciar o jogo (/reload não basta).",
})

local Sparkles = ns:NewModule("Sparkles")

local OWNER = "sparkles" -- (its hold in CVars:Hold)
local LOOT_EFFECT = "outlineModeShowLootEffectWhenDisabled"
-- the game resets the sparkle when one of these changes
local PRESETS = {graphicsquality = true, raidgraphicsquality = true, [LOOT_EFFECT:lower()] = true}

local settings
local active

local function ApplyLootEffect()
	if not active or not settings.questLoot then return end
	ns.CVars:Hold(OWNER, LOOT_EFFECT, 1)
end

-- The player's own value back. Switching the sparkle off only takes effect after restarting
-- the game: said when that value is off. (announce: from the option)
local function ReleaseLootEffect(announce)
	local mine, held = ns.CVars:PlayerValue(LOOT_EFFECT)
	ns.CVars:Release(OWNER, LOOT_EFFECT)
	if announce and held and tonumber(mine) == 0 then ns:Print(ns.L.SPARKLES_RESTART) end
end

function Sparkles:Refresh()
	active = ns:IsModuleActive("sparkles")
	if active and settings.questLoot then ApplyLootEffect() else ReleaseLootEffect() end
	if ns.Glow then ns.Glow:Refresh() end
end

function Sparkles:SetQuestLoot(value)
	settings.questLoot = value
	if value then
		ApplyLootEffect()
	elseif active then
		ReleaseLootEffect(true)
	end
end

function Sparkles:OnInitialize()
	settings = ns.db.sparkles
	-- (read by the client only when the game starts: held across logouts, not given back then)
	ns.CVars:ReadAtStartup(LOOT_EFFECT)
	-- Once: versions before CVars:Hold wrote 1 and kept nothing, so the 1 in the client is
	-- ours, and switching the option off wrote 0: 0 is the value to give back.
	if not settings.holdMigrated then
		settings.holdMigrated = true
		if settings.questLoot and ns:IsModuleActive("sparkles") then ns.CVars:Leftover(LOOT_EFFECT, 0, 1) end
	end
end

function Sparkles:OnLogin()
	active = ns:IsModuleActive("sparkles")
	ApplyLootEffect()
	-- account settings can arrive after login and overwrite it
	C_Timer.After(5, ApplyLootEffect)
	ns:RegisterEvent("CVAR_UPDATE", function(_, name)
		if type(name) == "string" and PRESETS[name:lower()] and active and settings.questLoot then
			C_Timer.After(1, ApplyLootEffect)
		end
	end)
end
