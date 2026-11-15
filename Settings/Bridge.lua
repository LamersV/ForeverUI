--[[
	ForeverUI - the page in the game's Options > AddOns

	The options live in our own window; the game's list keeps one page for ForeverUI that
	says so and opens it (players look for an addon's options there first).
--]]

local _, F = ...
local T = F.Theme
local UI = F.UI
local S = F.Settings
local L = F.L

local function Open()
	-- the game's window would cover ours
	if SettingsPanel and SettingsPanel:IsShown() and HideUIPanel then pcall(HideUIPanel, SettingsPanel) end
	S:Open()
end

local function KeyText()
	local key = GetBindingKey and GetBindingKey("FOREVERUI_OPTIONS")
	return key and (GetBindingText and GetBindingText(key) or key) or nil
end

local function Build(frame)
	local icon = frame:CreateTexture(nil, "ARTWORK")
	icon:SetSize(48, 48)
	icon:SetPoint("TOPLEFT", 24, -24)
	icon:SetTexture(F.media .. "Hub\\Media\\icon")

	local title = UI.Label(frame, F.title .. "  " .. T.Paint("textMuted", F.version), "Title")
	title:SetPoint("TOPLEFT", icon, "TOPRIGHT", T.space.md, -4)
	local tagline = UI.Label(frame, L.BRIDGE_TAGLINE, "BodyMuted")
	tagline:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -T.space.xs)

	local text = UI.Label(frame, L.BRIDGE_DESC, "Body")
	text:SetPoint("TOPLEFT", icon, "BOTTOMLEFT", 0, -T.space.lg)
	text:SetWidth(520)
	text:SetJustifyH("LEFT")
	text:SetWordWrap(true)

	local open = UI.Button(frame, {text = L.BRIDGE_OPEN, style = "primary", width = 220, onClick = Open})
	open:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -T.space.lg)

	local hint = UI.Label(frame, nil, "Small")
	hint:SetPoint("TOPLEFT", open, "BOTTOMLEFT", 0, -T.space.md)
	hint:SetWidth(520)
	hint:SetJustifyH("LEFT")
	hint:SetWordWrap(true)
	local function UpdateHint()
		local key = KeyText()
		hint:SetText(key and L.BRIDGE_HINT_KEY:format(key) or L.BRIDGE_HINT)
	end
	frame:HookScript("OnShow", UpdateHint)
	UpdateHint()
end

F:RegisterEventOnce("PLAYER_LOGIN", function()
	local frame = CreateFrame("Frame")
	frame:Hide()
	frame:SetScript("OnShow", function(self)
		self:SetScript("OnShow", nil)
		Build(self)
	end)
	F:SetSettingsRoot(frame, F.name)
end)
