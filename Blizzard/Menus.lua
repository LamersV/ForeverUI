--[[
	ForeverUI - Menus: the game's menus in our look (see Blizzard/Core.lua for the rules)

	The modern menu system (Blizzard_Menu: the menus a DropdownButton opens, UI.Dropdown's
	included, and MenuUtil.CreateContextMenu's right-click menus) draws each menu's background
	as textures its style attaches to the menu frame every time the menu is built
	(MenuStyle1Mixin: the "common-dropdown-bg" atlas; MenuStyle2Mixin: "common-dropdown-c-bg").
	Here those textures go to alpha 0 and our box (dark fill, thin gold rim, soft shadow) sits
	under the entries, on a frame of our own made once per menu frame. The entries (text,
	checks, radios, highlights, arrows, titles, dividers) stay the game's.

	How the game builds a menu (Blizzard_Menu/Menu.lua, MenuManagerMixin:AcquireMenu): the
	menu frame comes from a pool, and SecureGenerate does Mixin(frame, style) then
	frame:Generate(). The style is copied into the frame on every acquire, so a
	hooksecurefunc on the style mixin's Generate reaches every menu built after it, submenus
	and reused frames included.

	When it runs (nothing of the menu system is called but GetManager/GetOpenMenu and the
	style getters, all read-only):
	  * after a style builds its art (MenuStyle1Mixin / MenuStyle2Mixin and the default style
	    getters of MenuVariants): every menu built after login
	  * after the menu manager opens a root menu (OpenMenu / OpenContextMenu on the manager
	    proxy): the open root menu, whatever its style
	Each name is checked before use; a missing one only means fewer menus in our look.

	Our box frame shows only while its menu is dressed: it hides itself when the menu closes
	(a pooled menu frame can come back with a style we did not dress) and is shown again by
	the next Dress; on show it takes the menu's frame level (the game sets that level after
	Generate, just before showing the menu), so the entries (20 levels up) draw over it.

	Taint: only hooksecurefunc on the manager proxy and on the style mixins (the game's
	functions run first, untouched); no field or table of the game's is written (our boxes are
	kept in our own weak table, never on the menu), no menu description is changed (no
	menu-acquired callbacks: those would run our code inside the game's menu building),
	nothing of the game's is shown, hidden, moved or scripted. A menu frame carries the
	compositor's metatable (Blizzard_Menu/Compositor.lua): reading a field set on the frame
	copies it into the compositor's table, so from here only methods are called on it, never
	fields read. Old-style menus (UIDropDownMenu, DropDownList1...) are not dressed.
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin

local Menus = {}

local boxes = setmetatable({}, {__mode = "k"}) -- menu frame -> our box frame

local function IsFrame(value)
	return type(value) == "table" and type(value.IsObjectType) == "function"
		and not (value.IsForbidden and value:IsForbidden()) and value:IsObjectType("Frame")
end

-- The style's art to alpha 0: the textures it attached to the menu itself (the entries are
-- in child frames, and the menu cannot make regions of its own but through its style).
local function HideArt(menu)
	for _, region in ipairs({menu:GetRegions()}) do
		if region:IsObjectType("Texture") then
			region:SetAlpha(0)
		end
	end
end

-- (our own frame's scripts)
local function BoxOnShow(box)
	local menu = box:GetParent()
	if menu then box:SetFrameLevel(menu:GetFrameLevel()) end
end

local function BoxOnHide(box)
	box:Hide()
end

-- Our box, once per menu frame: on a child of our own at the menu's level (the entries,
-- its other children, draw over it). It takes no mouse.
local function CreateBox(menu)
	local box = CreateFrame("Frame", nil, menu)
	box:SetAllPoints(menu)
	Skin.Shadow(box, 0.6)
	local fill, rim = Skin.Box(box, "card")
	fill:SetVertexColor(T.RGBA("window"))
	rim:SetVertexColor(T.RGBA("rim"))
	box:SetScript("OnShow", BoxOnShow)
	box:SetScript("OnHide", BoxOnHide)
	boxes[menu] = box
	return box
end

local function Dress(menu)
	if not IsFrame(menu) then return end
	local box = boxes[menu] or CreateBox(menu)
	box:SetFrameLevel(menu:GetFrameLevel())
	box:Show()
	HideArt(menu)
end

local function SafeDress(menu)
	F.Call(Dress, menu)
end

-- after a style's Generate(self): self is the menu being built
local function AfterGenerate(self)
	SafeDress(self)
end

-- after the manager opened a menu: the root menu it now holds
local function AfterOpen(manager)
	if type(manager) == "table" and type(manager.GetOpenMenu) == "function" then
		SafeDress(manager:GetOpenMenu())
	end
end

-- Menu.GetManager() is a proxy table (plain table, metatable without __newindex), and the
-- game's code calls OpenMenu / OpenContextMenu on it.
local function HookManager()
	local manager = Menu and type(Menu.GetManager) == "function" and Menu.GetManager()
	if type(manager) ~= "table" then return end
	for _, method in ipairs({"OpenMenu", "OpenContextMenu"}) do
		if type(manager[method]) == "function" then
			hooksecurefunc(manager, method, AfterOpen)
		end
	end
end

-- The style mixins, hooked on the mixin table: every menu acquired after login gets the
-- hooked Generate (see the header).
local function HookStyles()
	local hooked = {}
	local function Hook(mixin)
		if type(mixin) == "table" and not hooked[mixin] and type(mixin.Generate) == "function" then
			hooked[mixin] = true
			hooksecurefunc(mixin, "Generate", AfterGenerate)
		end
	end
	Hook(_G.MenuStyle1Mixin)
	Hook(_G.MenuStyle2Mixin)
	local variants = _G.MenuVariants
	if type(variants) == "table" then
		for _, getter in ipairs({"GetDefaultMenuMixin", "GetDefaultContextMenuMixin"}) do
			if type(variants[getter]) == "function" then
				local ok, mixin = pcall(variants[getter]) -- (the base file's version raises)
				if ok then Hook(mixin) end
			end
		end
	end
end

function Menus.Apply()
	HookStyles()
	HookManager()
end

F.Skins:Register("menus", Menus)
