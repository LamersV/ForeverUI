--[[
	ForeverUI - SettingsPanel: the game's Options window in our look (see Blizzard/Core.lua for the rules)

	  * the window: our dark body with the thin gold rim (the game's frame, background and inner
	    frame art faded), the title in our font and colour, our close box; a dark card under the
	    category list and another under the settings; the Game / AddOns tabs as our boxes (the
	    selected one cyan); the search box ours; Close and Apply (the main one) in our buttons
	  * the category list: the section headers in our heading font over a soft gold rule (their
	    art faded); each category with a soft gold wash under the mouse and, selected, a cyan
	    wash with a cyan bar at its start (the game's hover / active art faded); our scroll bar
	  * the settings: the page title in our font over our rule, Defaults in our button; each
	    row the list shows (pooled and initialized again as it scrolls: Kit.EachElement):
	    section titles in our heading font, labels in our body font, the hover wash gold,
	    check boxes, sliders (our track, cyan fill and round thumb, our arrows), dropdowns with
	    their arrows, buttons, the expandable sections and the key binding buttons in our boxes
	The colour swatches, the tutorial button and the "new" labels stay the game's. Another
	addon's page (a canvas, ours included: Settings/Bridge.lua) is left as it draws itself.

	What this client's code is (Blizzard_Settings_Shared, loaded with the interface):
	SettingsPanel (SettingsFrameTemplate: Bg, NineSlice with the title Text, ClosePanelButton;
	an Options_InnerFrame texture of its own), GameTab / AddOnsTab (MinimalTabTemplate: Left,
	Middle, Right atlases swapped by UpdateAtlas, OnSelected), CloseButton / ApplyButton
	(UIPanelButtonTemplate), SearchBox (SearchBoxTemplate), CategoryList (ScrollBox, ScrollBar;
	headers: Background, Label; buttons: Texture (active / hover atlas), Label, Toggle,
	UpdateStateInternal(selected)), Container.SettingsList (Header: Title, a divider texture,
	DefaultsButton; ScrollBox, ScrollBar; rows: SettingsListElementTemplate's Text and
	Tooltip.HoverBackground plus Checkbox (SettingsCheckboxTemplate), SliderWithSteppers
	(MinimalSliderWithSteppersTemplate: Slider with Left / Middle / Right and Thumb, Back,
	Forward, Labels), Control (dropdown with steppers: Dropdown, DecrementButton,
	IncrementButton), Button; SettingsExpandableSectionTemplate's Button (Left, Right, a
	middle, Text); KeyBindingFrameBindingTemplate's Label and Button1 / Button2
	(UIMenuButtonStretchTemplate, SelectedHighlight while a key is awaited)).

	Taint: as every skin, only looks: our textures are made on the game's frames (kept in our
	own weak table), art at alpha 0, fonts set; hooks are hooksecurefunc only (the list's Update,
	the tabs' OnSelected, the category buttons' UpdateStateInternal, the sliders' and steppers'
	SetEnabled) and Kit's. No size, anchor or script of the game's is changed.
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local Kit = F.SkinKit
local IsFrame = F.IsFrame

F.AddStrings({
	OPT_SKIN_SETTINGS = "Options window in ForeverUI's look",
	OPT_SKIN_SETTINGS_TIP = "The game's Options window (Game and AddOns) like ForeverUI's windows: dark body, our category list, check boxes, sliders, dropdowns, buttons and scroll bars.",
}, {
	OPT_SKIN_SETTINGS = "Janela de Opções no visual do ForeverUI",
	OPT_SKIN_SETTINGS_TIP = "A janela de Opções do jogo (Jogo e AddOns) como as janelas do ForeverUI: fundo escuro, nossa lista de categorias, caixas de marcar, controles deslizantes, listas, botões e barras de rolagem.",
})

local SettingsSkin = {}
local dressed = setmetatable({}, {__mode = "k"}) -- a game frame -> our parts (dressed once)

local TITLE_H = 24 -- the line under the title (the tabs start 27 down)
local CARD_OUT = 4 -- the cards past the category list and the settings
local SEARCH_H = 22
local STEPPER = 20 -- a dropdown's arrow buttons
local SLIDER_ARROW = 10
local KNOB = T.size.slider -- the slider's round thumb
local SELECT_BAR = 2 -- the selected category's cyan bar


--[[ Window ]]--

-- A dark card of ours on the body, out past region.
local function Card(body, region)
	local fill = Skin.Sliced(body, "fill", "ARTWORK", 0, "surface")
	fill:SetPoint("TOPLEFT", region, "TOPLEFT", -CARD_OUT, CARD_OUT)
	fill:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", CARD_OUT, -CARD_OUT)
	Skin.Sliced(body, "rim", "ARTWORK", 1, "edge"):SetAllPoints(fill)
end

local function PaintTab(tab, selected)
	Kit.PaintTopTab(tab, selected)
end

local function DressTab(tab)
	if not IsFrame(tab) or dressed[tab] then return end
	dressed[tab] = true
	Kit.TopTab(tab)
	if type(tab.OnSelected) == "function" then
		hooksecurefunc(tab, "OnSelected", function(self, selected) F.Call(PaintTab, self, selected) end)
	end
	PaintTab(tab, tab.IsSelected and tab:IsSelected())
end


--[[ Category list ]]--

local function DressHeader(header)
	Kit.Fade(header.Background)
	Kit.Font(header.Label, "Heading", "title")
	if dressed[header] then return end
	local rule = Skin.Line(header, "rimSoft", false, "BORDER")
	rule:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", T.space.sm, 2)
	rule:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", -T.space.sm, 2)
	dressed[header] = rule
end

local function PaintCategory(button, selected)
	local refs = dressed[button]
	if type(refs) ~= "table" then return end
	refs.wash:SetShown(selected and true or false)
	refs.bar:SetShown(selected and true or false)
end

local function DressCategory(button)
	Kit.Fade(button.Texture)
	if dressed[button] then return end
	local wash = Skin.Sliced(button, "fill", "BACKGROUND", 1, "accentSoft")
	wash:SetPoint("TOPLEFT", button, "TOPLEFT", T.space.xs, 0)
	wash:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 0, 0)
	local bar = button:CreateTexture(nil, "BACKGROUND", nil, 2)
	bar:SetColorTexture(T.RGBA("accent"))
	bar:SetWidth(SELECT_BAR)
	bar:SetPoint("TOPLEFT", wash, "TOPLEFT", 0, -3)
	bar:SetPoint("BOTTOMLEFT", wash, "BOTTOMLEFT", 0, 3)
	Skin.Sliced(button, "fill", "HIGHLIGHT", 0, "goldSoft"):SetAllPoints(wash)
	dressed[button] = {wash = wash, bar = bar}
	if type(button.UpdateStateInternal) == "function" then
		hooksecurefunc(button, "UpdateStateInternal", function(self, selected) F.Call(PaintCategory, self, selected) end)
	end
	-- (now: the game's active art is what shows the selection)
	local texture = button.Texture
	local selected = IsFrame(texture) and texture:IsShown() and texture.GetAtlas and texture:GetAtlas() == "Options_List_Active"
	PaintCategory(button, selected)
end

local function DressCategoryRow(frame)
	if IsFrame(frame.Background) and IsFrame(frame.Label) then
		DressHeader(frame)
	elseif IsFrame(frame.Texture) and IsFrame(frame.Label) then
		DressCategory(frame)
	end
end


--[[ Settings rows ]]--

local function Gold(hover)
	if IsFrame(hover) and not dressed[hover] then
		dressed[hover] = true
		hover:SetColorTexture(T.RGBA("goldSoft"))
	end
end

-- a little arrow of ours (the slider's Back / Forward): the game's art faded, a chevron muted
-- at rest and bright under the mouse
local function Arrow(button, direction)
	if not IsFrame(button) or dressed[button] then return end
	dressed[button] = true
	Kit.FadeRegions(button)
	for _, layer in ipairs({"OVERLAY", "HIGHLIGHT"}) do
		local glyph = Skin.Glyph(button, "chevron", SLIDER_ARROW, layer, 1, layer == "OVERLAY" and "textMuted" or "text")
		glyph:SetPoint("CENTER")
		Kit.PointChevron(glyph, direction)
	end
end

local function PaintSlider(slider)
	local refs = dressed[slider]
	if type(refs) ~= "table" then return end
	local on = slider:IsEnabled()
	refs.fill:SetColorTexture(T.RGBA(on and "accent" or "line"))
	refs.knob:SetVertexColor(T.RGBA(on and "text" or "textDisabled"))
end

-- MinimalSliderWithSteppersTemplate: our track, a cyan fill up to the thumb and our round
-- thumb on the game's (held at alpha 0: it still takes the drag), our arrows, our number font.
local function DressSlider(holder)
	local slider = holder.Slider
	if not IsFrame(slider) then return end
	if not dressed[slider] then
		Kit.Fade(slider.Left)
		Kit.Fade(slider.Middle)
		Kit.Fade(slider.Right)
		local thumb = slider.Thumb or (slider.GetThumbTexture and slider:GetThumbTexture())
		Kit.Hold(thumb)
		local track = slider:CreateTexture(nil, "BACKGROUND", nil, 1)
		track:SetColorTexture(T.RGBA("edge"))
		track:SetHeight(T.size.sliderTrack)
		track:SetPoint("LEFT", slider, "LEFT", KNOB / 2, 0)
		track:SetPoint("RIGHT", slider, "RIGHT", -KNOB / 2, 0)
		local fill = slider:CreateTexture(nil, "ARTWORK", nil, 1)
		fill:SetHeight(T.size.sliderTrack)
		fill:SetPoint("LEFT", track, "LEFT")
		local knob = slider:CreateTexture(nil, "OVERLAY", nil, 1)
		knob:SetTexture(T.Texture("dot"))
		knob:SetSize(KNOB, KNOB)
		if IsFrame(thumb) then
			fill:SetPoint("RIGHT", thumb, "CENTER")
			knob:SetPoint("CENTER", thumb, "CENTER")
		else
			fill:SetPoint("RIGHT", track, "RIGHT")
			knob:SetPoint("CENTER", slider, "CENTER")
		end
		dressed[slider] = {fill = fill, knob = knob}
		for _, method in ipairs({"SetEnabled", "Enable", "Disable"}) do
			if type(slider[method]) == "function" then
				hooksecurefunc(slider, method, function(self) F.Call(PaintSlider, self) end)
			end
		end
		Arrow(holder.Back, "left")
		Arrow(holder.Forward, "right")
	end
	PaintSlider(slider)
	if type(holder.Labels) == "table" then
		for _, label in ipairs(holder.Labels) do Kit.Font(label, "Number", nil, true) end
	end
end

local function Stepper(button, direction)
	if not IsFrame(button) or dressed[button] then return end
	dressed[button] = true
	Kit.PageButton(button, direction, STEPPER)
	for _, method in ipairs({"SetEnabled", "Enable", "Disable"}) do
		if type(button[method]) == "function" then
			hooksecurefunc(button, method, function(self) F.Call(Kit.PaintPageButton, self) end)
		end
	end
	Kit.PaintPageButton(button)
end

-- a dropdown with its steppers (SettingsDropdownWithButtonsTemplate)
local function DressDropdown(control)
	local dropdown = control.Dropdown
	if IsFrame(dropdown) and not dressed[dropdown] then
		dressed[dropdown] = true
		Kit.FadeRegions(dropdown)
		F.Call(Kit.Dropdown, dropdown)
	end
	if IsFrame(dropdown) and IsFrame(dropdown.Text) then Kit.Font(dropdown.Text, "Body", nil, true) end
	Stepper(control.DecrementButton, "left")
	Stepper(control.IncrementButton, "right")
end

-- a key binding button (UIMenuButtonStretchTemplate): its art faded (not the highlight shown
-- while it waits for a key), our control box
local function DressBinding(button)
	if not IsFrame(button) then return end
	if not dressed[button] then
		dressed[button] = true
		for _, region in ipairs({button:GetRegions()}) do
			if region:IsObjectType("Texture") and region ~= button.SelectedHighlight then region:SetAlpha(0) end
		end
		Kit.ButtonBox(button, "control", "edge")
	end
	local text = button.Text or (button.GetFontString and button:GetFontString())
	Kit.Font(text, "Body", nil, true)
end

-- an expandable section's bar (its art faded, our raised box, its text as a heading)
local function DressExpander(button)
	if not dressed[button] then
		dressed[button] = true
		Kit.FadeRegions(button)
		Kit.ButtonBox(button, "raised", "rimSoft")
	end
	Kit.Font(button.Text, "Heading", "title", true)
end

-- One row of the settings list (again after each of the list's updates: the rows are pooled).
local function DressRow(frame)
	-- a section title (no label of its own)
	if IsFrame(frame.Title) and not IsFrame(frame.Text) then
		Kit.Font(frame.Title, "Heading", "title", true)
		if not dressed[frame] then
			local rule = Skin.Line(frame, "rimSoft", false, "BORDER")
			rule:SetPoint("BOTTOMLEFT", frame.Title, "BOTTOMLEFT", 0, -T.space.xs)
			rule:SetPoint("RIGHT", frame, "RIGHT", -T.space.lg, 0)
			dressed[frame] = rule
		end
		return
	end
	if IsFrame(frame.Text) and frame.Text:IsObjectType("FontString") then Kit.Font(frame.Text, "Body", nil, true) end
	if IsFrame(frame.Label) and frame.Label:IsObjectType("FontString") then Kit.Font(frame.Label, "Body", nil, true) end
	if IsFrame(frame.Tooltip) then Gold(frame.Tooltip.HoverBackground) end
	local check = frame.Checkbox
	if IsFrame(check) then
		Gold(check.HoverBackground)
		F.Call(Kit.Check, check)
	end
	if IsFrame(frame.SliderWithSteppers) then F.Call(DressSlider, frame.SliderWithSteppers) end
	if IsFrame(frame.Control) and IsFrame(frame.Control.Dropdown) then F.Call(DressDropdown, frame.Control) end
	local button = frame.Button
	if IsFrame(button) then
		if button.Left and button.Middle and button.Right then
			F.Call(Kit.StyledButton, button, "button")
		elseif button.Left and button.Right then
			F.Call(DressExpander, button)
		end
	end
	if type(frame.Buttons) == "table" then
		for _, binding in ipairs(frame.Buttons) do F.Call(DressBinding, binding) end
	end
end


--[[ Setup ]]--

local function Setup()
	local panel = _G.SettingsPanel
	if not IsFrame(panel) or dressed[panel] then return end
	dressed[panel] = true

	local body = Kit.Body(panel, TITLE_H)
	Kit.FadeRegions(panel) -- (its Options_InnerFrame art)
	Kit.Fade(panel.Bg)
	local nine = panel.NineSlice
	if IsFrame(nine) then
		Kit.FadeRegions(nine) -- (its art; the title is a font string of it and stays)
		if IsFrame(nine.Text) then
			Kit.Font(nine.Text, "Title", "title")
			Kit.Shadowed(nine.Text)
		end
	end
	Kit.TitleButton(panel.ClosePanelButton, Kit.TITLE_RIGHT, "close")
	F.Call(Kit.StyledButton, panel.CloseButton, "button")
	F.Call(Kit.StyledButton, panel.ApplyButton, "primary")
	F.Call(Kit.SearchBox, panel.SearchBox, SEARCH_H)
	DressTab(panel.GameTab)
	DressTab(panel.AddOnsTab)

	local categories = panel.CategoryList
	if IsFrame(categories) then
		Card(body, categories)
		F.Call(Kit.ScrollBar, categories.ScrollBar)
		Kit.EachElement(categories.ScrollBox, DressCategoryRow)
	end

	local container = panel.Container
	local list = IsFrame(container) and container.SettingsList
	if IsFrame(container) then Card(body, container) end
	if IsFrame(list) then
		local header = list.Header
		if IsFrame(header) then
			Kit.FadeRegions(header) -- (the divider)
			Kit.Font(header.Title, "Title", "title", true)
			local rule = Skin.Line(header, "rimSoft", false, "BORDER")
			rule:SetPoint("BOTTOMLEFT", header, "BOTTOMLEFT", T.space.xs, 0)
			rule:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", -T.space.lg, 0)
			F.Call(Kit.StyledButton, header.DefaultsButton, "button")
		end
		F.Call(Kit.ScrollBar, list.ScrollBar)
		Kit.EachElement(list.ScrollBox, DressRow)
	end
end

function SettingsSkin.Apply()
	local function Go()
		if Kit.MustWait(_G.SettingsPanel) then
			Kit.OutOfCombat(Setup)
		else
			Setup()
		end
	end
	if IsFrame(_G.SettingsPanel) then
		Go()
	else
		Kit.WhenLoaded("Blizzard_Settings_Shared", Go)
	end
end

F.Skins:Register("settings", SettingsSkin)
