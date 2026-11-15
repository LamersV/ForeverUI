--[[
	ForeverUI - GroupFrames: the game's party and raid frames in ForeverUI's look (see Blizzard/Core.lua for the rules)

	Each member of the raid-style frames (party, raid groups, the flat raid list and their pets)
	sits in our dark rounded box with the thin soft gold rim (a brighter gold rim under the mouse);
	the health and power bars get our rounded fill (Kit.RoundFill: every bar's look, over the
	game's fill held at alpha 0; placed out of combat, the game's fill is set in XML only) in the
	game's class / reaction / power colour as CompactUnitFrame_UpdateHealthColor /
	_UpdatePowerColor leave it (followed; a secret colour shows the game's fill); the game's light
	background is faded, our box (the bars' dark track) is behind both bars. The name
	and the status text (dead, offline, health) are in our font: no outline, full shadow, on the
	pixel grid. The rim tells the state: cyan on your target (the game's selection highlight is
	faded, its shown state read), the game's aggro colour while the member has aggro (the game's
	own aggro highlight stays too), else soft gold. The raid container's border and the groups'
	backgrounds are faded; the raid manager's background is our box.

	What the game does with them (read from this client's Blizzard_UnitFrame (Shared) and
	Blizzard_CompactRaidFrames, the Camelot build loads the Mainline family files):
	  * every member goes through the global CompactUnitFrame_SetUpFrame(frame, setupFunc)
	    (CompactPartyFrame's RefreshMembers, CompactRaidGroup_InitializeForGroup, the container's
	    GetUnitFrame): followed. Nameplates use the same code but never that function; they are
	    still filtered out (by name, and by a unit starting with "nameplate")
	  * CompactUnitFrameTemplate: background (BACKGROUND, an atlas tinted by
	    UpdateHealthColor's SetVertexColor: its alpha holds), healthBar (useParentLevel, its fill
	    an atlas set in XML only, put on BORDER by the setup), powerBar (its fill an atlas, a
	    background atlas), name / statusText (ARTWORK; statusText's height set again by every
	    setup with SetFontHeight, which keeps our font file), aggroHighlight (ARTWORK, shown /
	    tinted by CompactUnitFrame_UpdateAggroHighlight), selectionHighlight (OVERLAY, shown /
	    hidden by CompactUnitFrame_UpdateSelectionHighlight): both followed to paint our rim
	  * the members touch (no gap), the health bar is 1 px inside the frame: our box reaches
	    OUT px past the frame so the bar's square corners stay inside the rounded rim; two
	    neighbours' rims meet as one line
	  * the groups (CompactRaidGroupN, CompactPartyFrame) have a borderFrame with one Background
	    atlas, CompactRaidFrameContainer a borderFrame of RaidBorder-* files: shown / hidden by
	    the game, their textures faded (alpha 0 holds). CompactRaidFrameManager's Background is
	    an atlas the game swaps (SetAtlas keeps its alpha)
	  * the old-style party frames (PartyMemberFrame, raid-style party frames off) are left as
	    the game draws them: masked bars, portrait art swapped by UpdateArt per vehicle / style;
	    not a simple restyle

	Taint: looks only. Our textures are made on the game's frames but kept in our own weak table;
	hooks are hooksecurefunc only; nothing of the game's is shown, hidden, moved, sized or
	scripted, no field is written. Making our textures waits for the end of combat (a member set
	up in a fight is dressed then); in combat only setters run (textures, colours, fonts, alpha 0
	on the game's art). Values the game may keep secret (the unit, font sizes, the aggro colour)
	are checked with canaccessvalue before any test; health and names are never read.
--]]

local _, F = ...
local T = F.Theme
local Kit = F.SkinKit

F.AddStrings({
	OPT_SKIN_GROUPFRAMES = "Party and raid frames in ForeverUI's look",
	OPT_SKIN_GROUPFRAMES_TIP = "The raid-style party and raid frames: each member in a dark rounded box with a thin gold rim (cyan on your target, the aggro colour when it has aggro), a clean health bar in the class colours, a thin power bar and sharp names. The raid border and manager are toned down. The old-style party frames stay the game's.",
}, {
	OPT_SKIN_GROUPFRAMES = "Quadros de grupo e raide no visual do ForeverUI",
	OPT_SKIN_GROUPFRAMES_TIP = "Os quadros de grupo no estilo de raide e os de raide: cada membro numa caixa escura arredondada com filete dourado fino (ciano no seu alvo, a cor de ameaça quando tem a ameaça), barra de vida limpa nas cores de classe, barra de poder fina e nomes nítidos. A borda e o gerenciador de raide ficam mais discretos. Os quadros de grupo antigos continuam como no jogo.",
})

local GroupFrames = {}
local parts = setmetatable({}, {__mode = "k"}) -- a member frame (or a group / manager) -> what we drew on it
local pending = setmetatable({}, {__mode = "k"}) -- members set up in combat, dressed after it

local OUT = 1 -- our box past the frame (the health bar is 1 px inside it: its corners clear the rim's)
local BODY_FONT = T.font.Body:GetFont()
local NAME_SIZE = 10 -- when the game's size cannot be read (GameFontHighlightSmall)

-- the game's names of the raid-style members (CompactPartyFrameMember1, CompactPartyFramePet1,
-- CompactRaidGroup1Member1, CompactRaidFrame1)
local MEMBER_NAMES = {"^CompactPartyFrameMember%d+$", "^CompactPartyFramePet%d+$",
	"^CompactRaidGroup%d+Member%d+$", "^CompactRaidFrame%d+$"}


--[[ Pieces ]]--

local function Usable(value)
	return Kit.IsFrame(value)
end

local function Fade(region)
	if Usable(region) and region.SetAlpha then region:SetAlpha(0) end
end

local Readable = F.Readable -- (value when it can be read, else nil)

-- a raid-style party or raid member (never a nameplate)
local function IsMember(frame)
	if not (Usable(frame) and Usable(frame.healthBar)) then return false end
	local unit = Readable(frame.unit)
	if type(unit) == "string" and unit:sub(1, 9) == "nameplate" then return false end
	local name = frame.GetName and Readable(frame:GetName())
	if type(name) ~= "string" then return false end
	for _, pattern in ipairs(MEMBER_NAMES) do
		if name:find(pattern) then return true end
	end
	return false
end

-- our font at the text's own size: no outline, a full shadow, whole pixels
local function Sharp(text, fallback)
	if not (Usable(text) and text.SetFont and BODY_FONT) then return end
	local _, size = text:GetFont()
	size = Readable(size)
	if type(size) ~= "number" or size <= 0 then size = fallback or NAME_SIZE end
	T.SharpText(text, BODY_FONT, size)
end

-- our rounded fill in a bar's colour as the game left it (setters only: safe in combat)
local function PaintFill(bar, round)
	if round and Usable(bar) then Kit.PaintRoundFill(round, bar:GetStatusBarColor()) end
end


--[[ A member ]]--

-- the rim: cyan on the target, the game's aggro colour, else soft gold
local function PaintRim(frame)
	local refs = parts[frame]
	if not refs then return end
	local selection, aggro = frame.selectionHighlight, frame.aggroHighlight
	if Usable(selection) and selection:IsShown() then
		refs.rim:SetVertexColor(T.RGBA("accent"))
	elseif Usable(aggro) and aggro:IsShown() then
		local r, g, b = aggro:GetVertexColor()
		r, g, b = Readable(r), Readable(g), Readable(b)
		if type(r) == "number" and type(g) == "number" and type(b) == "number" then
			refs.rim:SetVertexColor(r, g, b, 1)
		else
			refs.rim:SetVertexColor(T.RGBA("danger"))
		end
	else
		refs.rim:SetVertexColor(T.RGBA("rimSoft"))
	end
end

-- setters only (safe in combat): fills, the game's art faded, fonts, the rim
local function Paint(frame)
	local refs = parts[frame]
	if not refs then return end
	PaintFill(frame.healthBar, refs.health)
	local power = frame.powerBar
	if Usable(power) then
		PaintFill(power, refs.power)
		Fade(power.background)
	end
	Fade(frame.background)
	Fade(frame.selectionHighlight)
	Sharp(frame.name)
	Sharp(frame.statusText)
	if Usable(frame.statusText) then frame.statusText:SetTextColor(T.RGBA("textMuted")) end
	PaintRim(frame)
end

-- a group's (or the container's) border art faded, once
local function DressGroup(group)
	if not Usable(group) or parts[group] then return end
	parts[group] = true
	Kit.FadeRegions(group.borderFrame)
end

-- our box (fill, rim, a gold rim under the mouse) and the bar's soft light; out of combat
local function Dress(frame)
	if parts[frame] then return end
	local healthBar = frame.healthBar
	local refs = {}
	local fill = Kit.Sliced(frame, "fill", "BACKGROUND", -8, "track")
	refs.rim = Kit.Sliced(frame, "rim", "OVERLAY", 7, "rimSoft")
	local hover = Kit.Sliced(frame, "rim", "HIGHLIGHT", 7, "rimStrong")
	for _, texture in ipairs({fill, refs.rim, hover}) do
		texture:SetPoint("TOPLEFT", frame, "TOPLEFT", -OUT, OUT)
		texture:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", OUT, -OUT)
	end
	-- our rounded fills over the game's (under the heal predictions: BORDER 5); anchored here,
	-- out of combat: the game's fill texture is the XML's, never another
	refs.health = Kit.RoundFill(healthBar, "BORDER", 1)
	Kit.RoundFillOn(refs.health, healthBar:GetStatusBarTexture())
	local power = frame.powerBar
	if Usable(power) and power.GetStatusBarTexture then
		refs.power = Kit.RoundFill(power, "BORDER", 1)
		Kit.RoundFillOn(refs.power, power:GetStatusBarTexture())
	end
	-- the role icon: ours while the game shows a tank / healer / damage atlas (synced after
	-- CompactUnitFrame_UpdateRoleIcon: the game sets it through the metatable, no hook on it)
	if Usable(frame.roleIcon) then refs.role = Kit.SwapIcon(frame.roleIcon, true) end
	parts[frame] = refs
	F.Call(DressGroup, frame:GetParent())
	Paint(frame)
end

local function DressPending()
	for frame in pairs(pending) do
		pending[frame] = nil
		if not parts[frame] then F.Call(Dress, frame) end
	end
end

local queued = false
local function Queue(frame)
	pending[frame] = true
	if queued then return end
	queued = true
	Kit.OutOfCombat(function()
		queued = false
		DressPending()
	end)
end

local function Take(frame)
	if not IsMember(frame) then return end
	if parts[frame] then
		Paint(frame)
	elseif InCombatLockdown() then
		Queue(frame)
	else
		Dress(frame)
	end
end

-- after CompactUnitFrame_SetUpFrame(frame, setupFunc, ...)
local function AfterSetUp(frame)
	F.Call(Take, frame)
end

-- after CompactUnitFrame_UpdateRoleIcon(frame)
local function AfterRoleIcon(frame)
	local refs = parts[frame]
	if type(refs) == "table" and refs.role then F.Call(Kit.SyncIcon, frame.roleIcon) end
end

-- after CompactUnitFrame_UpdateHealthColor / _UpdatePowerColor(frame): our fills in the colour
-- the game just set (repainted only when it changes)
local function AfterHealthColor(frame)
	local refs = parts[frame]
	if type(refs) == "table" then PaintFill(frame.healthBar, refs.health) end
end
local function AfterPowerColor(frame)
	local refs = parts[frame]
	if type(refs) == "table" then PaintFill(frame.powerBar, refs.power) end
end

-- after CompactUnitFrame_UpdateSelectionHighlight / _UpdateAggroHighlight(frame)
local function AfterHighlight(frame)
	if parts[frame] then F.Call(PaintRim, frame) end
end


--[[ The raid container and manager ]]--

local function DressManager()
	local manager = _G.CompactRaidFrameManager
	if not Usable(manager) or parts[manager] then return end
	parts[manager] = true
	Fade(manager.Background)
	Kit.Sliced(manager, "fill", "BACKGROUND", -8, "window"):SetAllPoints(manager)
	Kit.Sliced(manager, "rim", "BORDER", -8, "rim"):SetAllPoints(manager)
end

local function DressRaid()
	DressGroup(_G.CompactRaidFrameContainer)
	F.Call(DressManager)
end


--[[ Setup ]]--

local function EachArray(list)
	if type(list) ~= "table" then return end
	for _, frame in ipairs(list) do AfterSetUp(frame) end
end

-- the members already set up before our hook
local function DressExisting()
	local party = _G.CompactPartyFrame
	if Usable(party) then
		EachArray(party.memberUnitFrames)
		EachArray(party.petUnitFrames)
	end
	for i = 1, 8 do
		local group = _G["CompactRaidGroup" .. i]
		if Usable(group) then EachArray(group.memberUnitFrames) end
	end
	local i = 1
	while _G["CompactRaidFrame" .. i] do
		AfterSetUp(_G["CompactRaidFrame" .. i])
		i = i + 1
	end
end

local hooked = false
local function Hook()
	if hooked or type(_G.CompactUnitFrame_SetUpFrame) ~= "function" then return end
	hooked = true
	hooksecurefunc("CompactUnitFrame_SetUpFrame", AfterSetUp)
	if type(_G.CompactUnitFrame_UpdateSelectionHighlight) == "function" then
		hooksecurefunc("CompactUnitFrame_UpdateSelectionHighlight", AfterHighlight)
	end
	if type(_G.CompactUnitFrame_UpdateAggroHighlight) == "function" then
		hooksecurefunc("CompactUnitFrame_UpdateAggroHighlight", AfterHighlight)
	end
	if type(_G.CompactUnitFrame_UpdateRoleIcon) == "function" then
		hooksecurefunc("CompactUnitFrame_UpdateRoleIcon", AfterRoleIcon)
	end
	if type(_G.CompactUnitFrame_UpdateHealthColor) == "function" then
		hooksecurefunc("CompactUnitFrame_UpdateHealthColor", AfterHealthColor)
	end
	if type(_G.CompactUnitFrame_UpdatePowerColor) == "function" then
		hooksecurefunc("CompactUnitFrame_UpdatePowerColor", AfterPowerColor)
	end
	DressExisting()
end

function GroupFrames.Apply()
	if type(_G.CompactUnitFrame_SetUpFrame) == "function" then
		F.Call(Hook)
	else
		Kit.WhenLoaded("Blizzard_UnitFrame", Hook)
	end
	Kit.WhenLoaded("Blizzard_CompactRaidFrames", function()
		if hooked then F.Call(DressExisting) end
		Kit.OutOfCombat(DressRaid)
	end)
end

F.Skins:Register("groupframes", GroupFrames)
