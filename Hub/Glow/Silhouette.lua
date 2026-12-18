--[[
	Glow: the light passes behind the character.
--]]

local _, F = ...
local ns = F.Hub
local L = F.L
local FX = ns.GlowFX
local Glow = ns.Glow
local G = Glow.shared
local Ask, Clamp, Look, Notify, current = G.Ask, G.Clamp, G.Look, G.Notify, G.current
local ReadCVar = G.ReadCVar

local db
G.OnData(function(data) db = data end)

local SILHOUETTE_RATE = 1 / 30

F.AddStrings({
	GLOW_FAIL_MASK = "this client cannot cut the light out around the character.",
}, {
	GLOW_FAIL_MASK = "este cliente não consegue recortar a luz em volta do personagem.",
})

-- The interface is always drawn over the world: nothing can go behind a 3D model. The
-- character is the one model whose place on the screen is known without measuring (the
-- camera looks at it, its size depends on the zoom only), so an elliptic mask cuts the
-- light out there, and it seems to pass behind.
local BODY_HEIGHT = 1.9 -- character height in screen heights, camera at 1 yard, default field of view

local silhouette = {}

local function Smoothstep(low, high, value)
	local t = Clamp((value - low) / (high - low), 0, 1)
	return t * t * (3 - 2 * t)
end

-- Width and height of the character on the screen and its feet below the middle; nil in
-- first person.
local function MeasureBody()
	local zoom = Ask(GetCameraZoom)
	if not zoom or zoom < 2 then return end
	if not silhouette.fov then
		silhouette.fov = math.tan(math.rad((tonumber(ReadCVar("cameraFov")) or 90) / 2))
	end
	local height = BODY_HEIGHT * UIParent:GetHeight() / zoom / silhouette.fov * db.bodyScale / 100
	local width = height * 0.45
	if Ask(IsMounted) == true then
		height = height * 1.3
		width = height * 0.8
	end
	height = height * 0.9 -- seen from above, the body looks shorter
	return width, height, (db.bodyShift / 100 - 0.92) * height
end

local function UpdateSilhouette(self, elapsed)
	self.wait = (self.wait or 0) - elapsed
	if self.wait > 0 then return end
	self.wait = SILHOUETTE_RATE
	local mask, outline = silhouette.mask, silhouette.outline
	local width, height, feet = MeasureBody()
	if not width then
		if silhouette.w ~= 0.01 then
			silhouette.w, silhouette.h = 0.01, 0.01
			mask:SetSize(0.01, 0.01)
		end
		outline:Hide()
		return
	end
	-- only when the object is farther than the character, so higher on the screen than its
	-- feet; nearer the camera, the light covers the character
	local strength = 1
	if current.anchor then
		local _, y = G.glow:ScreenPosition() -- (the light, made by Glow.lua's Attach)
		if y then strength = Smoothstep(feet - 0.1 * height, feet + 0.2 * height, y - UIParent:GetHeight() / 2) end
	end
	local middle = feet + height / 2
	local w, h = width * 1.9, height * 1.5
	local mw, mh = math.max(w * strength, 0.01), math.max(h * strength, 0.01)
	-- moving a mask redraws every layer it cuts: only when it changed by half a pixel
	if math.abs(mw - (silhouette.w or 0)) + math.abs(mh - (silhouette.h or 0)) + math.abs(middle - (silhouette.y or 0)) > 0.5 then
		silhouette.w, silhouette.h, silhouette.y = mw, mh, middle
		mask:SetSize(mw, mh)
		mask:SetPoint("CENTER", silhouette.owner, "CENTER", 0, middle)
	end
	if silhouette.show then
		outline:SetSize(w * 0.55 / 0.74, h * 0.55 / 0.74) -- the fully hidden part, drawn by the ring
		outline:SetPoint("CENTER", silhouette.owner, "CENTER", 0, middle)
		outline:Show()
	else
		outline:Hide()
	end
end

local function CreateSilhouette()
	local owner = CreateFrame("Frame", nil, UIParent)
	owner:SetSize(1, 1)
	owner:SetPoint("CENTER", WorldFrame or UIParent, "CENTER")
	owner:Hide()
	local ok, mask = pcall(owner.CreateMaskTexture, owner)
	if not ok or not mask then
		silhouette.failed = L.GLOW_FAIL_MASK
		return
	end
	local set = pcall(mask.SetTexture, mask, FX.MEDIA .. "hole.tga", "CLAMPTOWHITE", "CLAMPTOWHITE")
	if not set then
		silhouette.failed = L.GLOW_FAIL_MASK
		return
	end
	mask:SetSize(0.01, 0.01)
	mask:SetPoint("CENTER", owner, "CENTER")
	local outline = owner:CreateTexture(nil, "OVERLAY")
	outline:SetTexture(FX.MEDIA .. "ring.tga")
	outline:SetVertexColor(1, 0.25, 0.25, 0.9)
	outline:Hide()
	silhouette.owner, silhouette.mask, silhouette.outline = owner, mask, outline
	owner:SetScript("OnUpdate", ns:Track("glow:silhouette", UpdateSilhouette))
end

local function ApplySilhouette()
	local wanted = current.anchor ~= nil and Look(current.category, "silhouette") and not silhouette.failed
	if not (wanted or silhouette.show or silhouette.owner) then return end
	if not silhouette.owner and not silhouette.failed then CreateSilhouette() end
	if not silhouette.owner then return end
	local glow = G.glow
	if glow and not glow:SetMask(wanted and silhouette.mask or nil) then
		glow:SetMask(nil)
		silhouette.failed = L.GLOW_FAIL_MASK
		wanted = false
	end
	silhouette.owner:SetShown(wanted or silhouette.show or false)
end

function Glow:ShowZone(shown)
	silhouette.show = shown or nil
	ApplySilhouette()
	Notify()
end

function Glow:IsZoneShown()
	return silhouette.show == true
end

function Glow:SilhouetteFailure()
	return silhouette.failed
end

G.silhouette, G.ApplySilhouette = silhouette, ApplySilhouette
