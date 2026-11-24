--[[
	ForeverUI - Spoken Places: its "História do Lugar" panel in our look (see Blizzard/Core.lua for the rules)

	Spoken Places (MIT, by rusty) tells a place's story in a panel beside the world map
	(SpokenPlacesPanel, UI/MapPanel.lua): DefaultPanelFlatTemplate round the quest log's parchment,
	its frame and filigree, and a side tab on the map's edge that unfolds it again.

	Here: our window (dark body, thin gold rim, our title and close button), the quest log's frame
	gone, and the page on our dark body instead of the parchment. The page has a dark look of its
	own, the one Spoken draws in EllesmereUI's look (Azeroth's Compendium's Page:Darken: no
	parchment, light words, links in an accent colour); it is asked for with our colours, the
	links in our cyan. Its picture or 3D model, its Play / Report / Compendium buttons and
	everything the panel does stay Spoken's. The side tab as our bookmark, its icon kept.

	The panel is built by Spoken after login (SetupMapPanel), so it is looked for when the world
	map opens, until found. None of these frames is protected.
--]]

local _, F = ...
local T = F.Theme
local Kit = F.SkinKit
local IsFrame, Fade = Kit.IsFrame, Kit.Fade

F.AddStrings({
	OPT_SKIN_SPOKENPLACES = "Spoken Places' story panel in ForeverUI's look",
	OPT_SKIN_SPOKENPLACES_TIP = "The \"place's story\" panel of the Spoken Places addon like ForeverUI's windows: dark body, light words, links in cyan. Its picture, voice and buttons stay Spoken's.",
}, {
	OPT_SKIN_SPOKENPLACES = "Painel de história do Spoken Places no visual do ForeverUI",
	OPT_SKIN_SPOKENPLACES_TIP = "O painel \"História do Lugar\" do addon Spoken Places como as janelas do ForeverUI: fundo escuro, letras claras, links em ciano. A imagem, a voz e os botões continuam do Spoken.",
})

local SpokenPlacesSkin = {}
local TITLE_H = 24 -- DefaultPanelFlatTemplate's title bar (the page starts 25 down)

local dressed = false

-- What Spoken's Page:Darken asks of a "skin": the accent for links and a button look.
local DARK = {
	GetAccentColor = function()
		local r, g, b = T.RGBA("accent")
		return r, g, b
	end,
	Button = function(button)
		if IsFrame(button) then F.Call(Kit.PanelButton, button) end
	end,
	WhiteButtonLabel = function() end,
}

local function DressToggle()
	local toggle = _G.SpokenPlacesPanelToggle
	if not IsFrame(toggle) or Kit.parts[toggle] or not toggle.Icon then return end
	local file = toggle.Icon:GetTexture()
	local box = Kit.LargeSideTab(toggle)
	if box and box.icon and file then
		box.icon:SetTexture(file)
		box.icon:SetTexCoord(Kit.CROP, 1 - Kit.CROP, Kit.CROP, 1 - Kit.CROP)
	end
end

local function Dress()
	if dressed then return true end
	local places = _G.SpokenPlaces
	local panel = type(places) == "table" and places.panel
	if not IsFrame(panel) then return false end
	dressed = true

	if panel.templated then
		F.Call(Kit.Body, panel, TITLE_H)
		F.Call(Kit.FadePortraitFrame, panel)
		F.Call(Kit.Title, panel)
		if IsFrame(panel.close) then F.Call(Kit.TitleButton, panel.close, Kit.TITLE_RIGHT, "close") end
	else
		-- (the old dialog box, on a client without the template)
		if panel.SetBackdrop then panel:SetBackdrop(nil) end
		F.Call(Kit.Body, panel)
	end
	if IsFrame(panel.rim) then panel.rim:SetAlpha(0) end -- the quest log's frame and filigree

	-- the page: Spoken's own dark look, then its text fades in our body's colour
	local page = panel.page and panel.page.page
	if type(page) == "table" and type(page.Darken) == "function" then
		local ok = pcall(page.Darken, page, DARK)
		if ok and page.body and page.body.SetFadeColors then
			local r, g, b = T.RGBA("window")
			pcall(page.body.SetFadeColors, page.body, {r, g, b}, {r, g, b})
		end
		if ok and page.title then
			Kit.Font(page.title, "Title", "title", true)
			Kit.Shadowed(page.title)
		end
		if ok and page.line then page.line:SetColorTexture(T.RGBA("rimSoft")) end
	end
	Fade(panel.page and panel.page.backplate)
	F.Call(DressToggle)
	return true
end

function SpokenPlacesSkin.Apply()
	Kit.WhenLoaded("Spoken_Places", function()
		if Dress() then return end
		-- (built by Spoken after login: looked for as the map opens, until found)
		WorldMapFrame:HookScript("OnShow", function()
			if not dressed then F:NextFrame("SpokenPlacesSkin", function() F.Call(Dress) end) end
		end)
		F:RegisterEventOnce("PLAYER_ENTERING_WORLD", function()
			C_Timer.After(2, function() F.Call(Dress) end)
		end)
	end)
end

F.Skins:Register("spokenplaces", SpokenPlacesSkin)
