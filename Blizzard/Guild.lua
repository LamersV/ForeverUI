--[[
	ForeverUI - Guild: the game's Guild & Communities window in our look (see Blizzard/Core.lua for the rules)

	One window like ours (Blizzard/Window.lua): dark body, thin gold rim, a line under the title,
	our close and maximize / minimize buttons; the portrait (guild tabard or community avatar)
	in our medallion in the top left corner (the gold-rimmed rounded square, our mask on it);
	the side tabs as one column of bookmarks on our body's right edge, glued together (Kit.SideTabBox;
	the selected one cyan; our painted icons); the community list, the chat, the member list
	and the guild info / news / benefits / play settings panes in our cards; the community list's
	buttons as our row boxes (cyan when selected, a gold rim under the mouse), the member and news
	rows with our gold hover band; the dropdowns, the buttons (invite, guild control, log...), the
	chat input, the "show offline" check box and every scroll bar in our boxes; the "no guild"
	panel (the finder's DisabledFrame) as our card with our painted icon, title and text centred
	in it; the list's "join or create a community" button with our plus in our disc. What
	everything does stays the game's; the tabard, the avatars, the dialogs (member details, guild
	log, text edit, avatar picker, settings, the finder's search and cards, invitations) stay as
	they are.

	What this client's code is (Blizzard_Communities, load on demand, build 1.60.1):
	  * CommunitiesFrame (ButtonFrameTemplateMinimizable < ButtonFrameTemplate: NineSlice, Bg,
	    TopTileStreaks, PortraitContainer, TitleContainer.TitleText (SetTitle once in OnLoad),
	    CloseButton, Inset = CommunitiesFrameInset (Bg, NineSlice; shown / hidden by
	    SetDisplayMode)); MaximizeMinimizeFrame (MaximizeButton / MinimizeButton, left of the
	    close button; its callbacks resize the window, move the chat and the stream dropdown and
	    show / hide PortraitOverlay and Chat.InsetFrame)
	  * PortraitOverlay (setAllPoints, frame level 300): Portrait (60 x 60 at TOPLEFT -5, 8,
	    masked round), TabardBackground / TabardEmblem / TabardBorder (the guild's, shown by
	    UpdatePortrait; SetLargeGuildTabardTextures sets their files)
	  * the side tabs ChatTab, RosterTab, GuildBenefitsTab, GuildInfoTab,
	    GuildPreferredPlaySettingsTab (CommunitiesFrameTabTemplate < RightSideTabTemplate, a
	    CheckButton, 32 wide; iconTexture a key value; the first at the window's TOPRIGHT, 36 down,
	    each next 20 below the one above). UpdateCommunitiesTabs (from OnShow, SetDisplayMode and
	    OnClubSelected) shows / hides them, anchors GuildInfoTab under RosterTab again when the
	    benefits are off, and calls SetChecked on each: followed
	  * CommunitiesList (useParentLevel): Bg, TopFiligree, BottomFiligree, FilligreeOverlay
	    (corners and bars, level 100), InsetFrame (level 200: NineSlice), ScrollBox of
	    CommunitiesListEntryTemplate buttons (Background / Selection: file or atlas set by Init,
	    Selection SetShown by Init; HighlightTexture; NewCommunityFlash flashed by UIFrameFlash:
	    left alone), ScrollBar
	  * Chat (CommunitiesChatTemplate): MessageFrame, ScrollBar (strata HIGH), JumpToUnreadButton,
	    InsetFrame (NineSlice; hidden while minimized). ChatEditBox (level 1200): Left / Right / Mid
	  * MemberList: InsetFrame (level 100), ScrollBar (its Background), WatermarkFrame (kept),
	    ShowOfflineButton (UICheckButtonTemplate), ColumnDisplay (the roster's headers: its art,
	    column buttons from LayoutColumns: followed), ScrollBox of CommunitiesMemberListEntryTemplate
	    buttons (NormalTexture, HighlightTexture, ProfessionHeader's Left / Middle / Right)
	  * GuildDetailsFrame: InsetBorder* textures, Info (its art: background, headers, bars;
	    MOTDScrollFrame / DetailsFrame: ScrollFrameTemplate), News (background, Header, ScrollBox,
	    ScrollBar). GuildBenefitsFrame: Perks / Rewards (backgrounds, scroll bars).
	    GuildPreferredPlaySettingsFrame: LocaleDropdown / DatacenterDropdown and their apply buttons
	  * dropdowns: StreamDropdown, CommunitiesListDropdown, Guild / CommunityMemberListDropdown
	    (WowStyle1DropdownTemplate: Background and Arrow atlases set again on each state, alpha
	    holds), AddToChatButton (WowStyle1ArrowDropdownTemplate); buttons: InviteButton,
	    GuildLogButton, CommunitiesControlFrame's three (UIPanelButtonTemplate: Left / Middle /
	    Right, files set again on each state, alpha holds)
	  * GuildFinderFrame / CommunityFinderFrame (ClubFinderGuildAndCommunityFrameTemplate, shown by
	    the GUILD_FINDER / COMMUNITY_FINDER display modes: the first is what a character with no
	    guild sees). UpdateEnabledState (from OnShow) shows OptionsList, InsetFrame and the two
	    finder tabs when C_ClubFinder.IsEnabled(), else DisabledFrame (InsetFrameTemplate: Bg,
	    NineSlice, an unkeyed BACKGROUND texture "communities-widebackground" (the blurry
	    picture); Title (Game30Font "GUILD" at TOP 0, -55) and Description (500 x 500 at CENTER
	    0, 30, COMMUNITIES_GUILD_FINDER_DESCRIPTION: two paragraphs)). Camelot has the finder off:
	    DisabledFrame is the "no guild" screen. Its art faded; our card from the community list's
	    top right to the list's bottom (the game's frame starts 40 lower and runs 4 past the
	    window's right); our painted icon, the title and the text laid out as one block in it
	    (again after UpdateEnabledState and on the panel's OnShow / OnSizeChanged). Only points,
	    fonts and widths of its own regions: nothing the game reads back.
	  * the list's SetAddCommunity entry (Init: Icon atlas "communities-icon-addgroupplus", green
	    name): the atlas faded while the entry shows it, our disc, ring and plus in its place

	Size: the whole window scaled by the guildScale option (ApplyScale; default 115%): the game sets
	its size and its parts' points again on every maximize / display mode, and the roster's
	columns have fixed widths, so a scale grows everything together without fighting that.

	Geometry (out of combat only, never on a protected frame): Kit.SideTabBox makes each side tab
	44 high, and each shown tab after the first is anchored 2 under the shown one above it (the
	game chains them 20 apart), again after every UpdateCommunitiesTabs (which may anchor
	GuildInfoTab back under RosterTab); one that runs in combat is followed once combat ends.
	A point is not a Lua value: the game's code reading the tabs stays untainted.

	Taint: only looks otherwise: our textures are made on the game's frames (and small frames of
	ours under the panels) but kept in Blizzard/Window.lua's weak table; art is faded with alpha 0;
	hooks are hooksecurefunc only (UpdateCommunitiesTabs, UpdatePortrait, each side tab's
	SetChecked / OnClick, each list entry's Init, ColumnDisplay's LayoutColumns, the chat input's
	focus globals, each scroll box's Update, the finders' UpdateEnabledState) or HookScript (the
	chat input's focus, the "no guild" panel's OnShow / OnSizeChanged); no script, attribute or
	visibility of the game's is touched. The first pass waits for the end of combat.
--]]

local _, F = ...
local T = F.Theme
local Skin = T.Skin
local Kit = F.SkinKit
local IsFrame, Fade, FadeRegions, Sliced = Kit.IsFrame, Kit.Fade, Kit.FadeRegions, Kit.Sliced

F.AddStrings({
	OPT_SKIN_GUILD = "Guild & Communities window in ForeverUI's look",
	OPT_SKIN_GUILD_TIP = "The game's Guild & Communities window like ForeverUI's windows: dark body, side tabs as bookmarks, the community list, chat, member list and guild info in our boxes, the buttons, dropdowns and scroll bars like ours. The guild emblem and the dialogs stay the game's.",
	OPT_SKIN_GUILD_SCALE = "Guild window size",
	OPT_SKIN_GUILD_SCALE_TIP = "The whole window, its texts, rows and spacing, larger or smaller (the game's: 100%). Applied out of combat.",
}, {
	OPT_SKIN_GUILD = "Guilda e comunidades no visual do ForeverUI",
	OPT_SKIN_GUILD_TIP = "A janela de guilda e comunidades do jogo como as janelas do ForeverUI: fundo escuro, abas laterais como marcadores, a lista de comunidades, o chat, a lista de membros e as informações da guilda nas nossas caixas, os botões, menus e barras de rolagem como os nossos. O brasão da guilda e as caixas de diálogo continuam do jogo.",
	OPT_SKIN_GUILD_SCALE = "Tamanho da janela da guilda",
	OPT_SKIN_GUILD_SCALE_TIP = "A janela inteira, com os textos, as linhas e os espaços, maior ou menor (a do jogo: 100%). Aplicado fora de combate.",
})

local Guild = {}
local parts = Kit.parts
local window -- CommunitiesFrame
local dressed = false

local TITLE_H = 22 -- the title bar (the game's Bg starts 21 down, the community list 23)
local PAD = 5 -- the guild info and news cards past their content (top and sides)
local TAB_GAP = 2 -- between two bookmarks (the game chains its tabs 20 apart)
local TAB_KEYS = {"ChatTab", "RosterTab", "GuildBenefitsTab", "GuildInfoTab", "GuildPreferredPlaySettingsTab"}
-- our painted icon per tab (keys of the window, Kit.SetTabIcon); a tab not listed keeps a copy
-- of the game's
local TAB_ICONS = {
	ChatTab = "guild_chat",
	RosterTab = "guild_roster",
	GuildBenefitsTab = "guild_benefits",
	GuildInfoTab = "guild_info",
	GuildPreferredPlaySettingsTab = "guild_playstyle",
}
-- our painted guild icon in the medallion, in place of the guild's emblem and the community's
-- avatar (both held at alpha 0: the game only shows / hides them and sets their files)
local MEDAL_ICON = "Media/Micro/micro_guild"
local EDIT_H, EDIT_OUT = 24, -2 -- the chat input's box (32 high in the game: 8 in from the chat's card)
-- Breathing room in the full window (the game's numbers in brackets): the community list
-- LIST_LEFT in from our body's left (-1) and LIST_TOP under the title line (-23), as wide (171);
-- the chat CHAT_RIGHT from the member list (-32: its scroll bar ran into the members' card) and
-- CHAT_BOTTOM up (28), its card CHAT_CARD_BOTTOM past the inset (0), so the input sits inside it
local LIST_LEFT, LIST_TOP, LIST_WIDTH = 6, -31, 166
local CHAT_RIGHT, CHAT_BOTTOM, CHAT_CARD_BOTTOM = -42, 38, 10
local ROW_INSET_X, ROW_INSET_Y = 4, 3 -- a community button's box inside its 68 px
-- The list's "join or create a community" entry: the game's green plus (30 x 30 at TOPLEFT 17,
-- -18: its centre 32, -33) as our disc and ring of ADD_DISC px with our plus of ADD_PLUS
local ADD_ATLAS = "communities-icon-addgroupplus"
local ADD_X, ADD_Y, ADD_DISC, ADD_PLUS = 32, -33, 30, 14
-- The "no guild" panel: our card PANEL_GAP right of the community list, from its top to its
-- bottom (29 up), PANEL_RIGHT in from the window's right; in it one block (our icon NOTE_ICON
-- px, the title at NOTE_TITLE_SIZE, a short gold line NOTE_LINE wide, the text at
-- NOTE_TEXT_SIZE, at most NOTE_TEXT_W wide and NOTE_MARGIN in from the card's sides), centred
-- and NOTE_LIFT above the centre (a block at the exact centre reads low)
local PANEL_GAP, PANEL_RIGHT, PANEL_BOTTOM = 8, 6, 29
local NOTE_ICON, NOTE_ICON_NAME = 64, "guild_roster"
local NOTE_TITLE_SIZE, NOTE_TEXT_SIZE, NOTE_TEXT_W, NOTE_MARGIN = 22, 13, 440, 40
local NOTE_LINE, NOTE_SPACING, NOTE_LIFT = 96, 3, 12
local NOTE_GAP_ICON, NOTE_GAP_TITLE, NOTE_GAP_LINE = 14, 10, 14

-- The window glyphs, 1-pixel segments {x, y, width, height} from the bottom left of 12 x 12
-- (as Blizzard/SpellBook.lua's).
local MAXIMIZE = {{0, 0, 12, 1}, {0, 11, 12, 1}, {0, 10, 12, 1}, {0, 0, 1, 12}, {11, 0, 1, 12}}
local RESTORE = {
	{0, 0, 9, 1}, {0, 8, 9, 1}, {0, 0, 1, 9}, {8, 0, 1, 9},
	{3, 11, 9, 1}, {11, 3, 1, 9}, {3, 9, 1, 2}, {9, 3, 2, 1},
}


--[[ Pieces ]]--

-- our card (surface fill, neutral rim) as textures on frame, inset from its edges
local function Card(frame, left, top, right, bottom)
	local fill = Sliced(frame, "fill", "BACKGROUND", -8, "surface")
	fill:SetPoint("TOPLEFT", frame, "TOPLEFT", left or 0, -(top or 0))
	fill:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -(right or 0), bottom or 0)
	Sliced(frame, "rim", "BORDER", -8, "edge"):SetAllPoints(fill)
	return fill
end

-- Our card on a frame of ours (child of parent, at level, over region's rect): for the panes
-- whose own level is the window's (a texture of theirs would tie with our body) or whose inset
-- frame lies over their rows. A child under its parent's level is fine for a plain frame.
local function CardBehind(parent, region, level)
	if not (IsFrame(parent) and IsFrame(region)) or parts[region] then return end
	local holder = CreateFrame("Frame", nil, parent)
	holder:SetAllPoints(region)
	holder:SetFrameLevel(math.max(0, level))
	Card(holder)
	parts[region] = holder
	return holder
end

-- An inset frame (InsetFrameTemplate): its marble and its nine-slice out of sight.
local function FadeInset(inset)
	if not IsFrame(inset) then return end
	FadeRegions(inset)
	Fade(inset.NineSlice)
end

-- A line of ours on owner under region (a header strip of the game's, faded).
local function LineUnder(owner, region)
	if not (IsFrame(owner) and IsFrame(region)) then return end
	local line = Skin.Line(owner, "rimSoft", false, "BORDER")
	line:SetPoint("BOTTOMLEFT", region, "BOTTOMLEFT", T.space.sm, 0)
	line:SetPoint("BOTTOMRIGHT", region, "BOTTOMRIGHT", -T.space.sm, 0)
end

-- our button box (raised fill, soft gold rim, gold rim on hover) over a button's own rect
local ButtonBox = Kit.ButtonBox

-- UIPanelButtonTemplate (and its dynamic-resize kin): its three pieces faded, our button box.
local DressPanelButton = Kit.PanelButton

-- WowStyle1DropdownTemplate / WowStyle1ArrowDropdownTemplate: the background and arrow atlases
-- faded (set again on each state: alpha holds), our control box with our chevron (on the right,
-- or centred on an arrow-only one).
local DressDropdown = Kit.Dropdown

-- A row's gold band under the mouse (HIGHLIGHT: the rows are buttons), its own highlight faded.
local function HoverBand(row)
	Fade(row.GetHighlightTexture and row:GetHighlightTexture())
	Sliced(row, "fill", "HIGHLIGHT", 0, "goldSoft"):SetAllPoints(row)
end


--[[ Window: body, title, title buttons, portrait ]]--

local function DressTitleButtons()
	Kit.TitleButton(window.CloseButton or _G.CommunitiesFrameCloseButton, Kit.TITLE_RIGHT, "close")
	local sizer = window.MaximizeMinimizeFrame
	if IsFrame(sizer) then
		-- (the frame sits right against the close button, whose box starts 1 in: ours 4 apart)
		Kit.TitleButton(sizer.MaximizeButton, 3, MAXIMIZE)
		Kit.TitleButton(sizer.MinimizeButton, 3, RESTORE)
	end
end

-- The tabard's own ring (a file the game sets again with the tabard): ours instead.
local function FadeTabardRing()
	local overlay = window.PortraitOverlay
	if IsFrame(overlay) then Fade(overlay.TabardBorder) end
end

-- The portrait as the windows' medallion (Kit.MedallionArt: the rounded square in the corner),
-- as textures of PortraitOverlay (they go with it: hidden while minimized), with our painted
-- guild icon; the game's avatar and tabard pieces faded under it.
local function DressPortrait()
	local overlay = window.PortraitOverlay
	if not IsFrame(overlay) or parts[overlay] then return end
	local plate, rim, icon = Kit.MedallionArt(overlay, overlay, window)
	plate:SetDrawLayer("BACKGROUND", -8)
	rim:SetDrawLayer("OVERLAY", 7)
	icon:SetDrawLayer("OVERLAY", 6)
	parts[overlay] = rim
	for _, key in ipairs({"Portrait", "TabardBackground", "TabardEmblem"}) do Fade(overlay[key]) end
	Kit.MedallionIcon(icon, MEDAL_ICON)
	FadeTabardRing()
	if type(window.UpdatePortrait) == "function" then
		hooksecurefunc(window, "UpdatePortrait", function() F.Call(FadeTabardRing) end)
	end
end

local function DressWindow()
	Kit.Body(window, TITLE_H)
	Kit.FadePortraitFrame(window)
	FadeInset(window.Inset or _G.CommunitiesFrameInset)
	Kit.Title(window)
	F.Call(DressTitleButtons)
	F.Call(DressPortrait)
end


--[[ Side tabs ]]--

local function Tabs()
	local list = {}
	for _, key in ipairs(TAB_KEYS) do
		local tab = window[key]
		if IsFrame(tab) then list[#list + 1] = tab end
	end
	return list
end

-- Our copy of the tab's icon: its iconTexture (a key value of the XML), else the game's icon
-- (not over our painted one).
local function SyncTabIcon(tab)
	local box = parts[tab]
	if not (type(box) == "table" and box.icon) or box.custom then return end
	local file = tab.iconTexture
	if type(file) == "string" or type(file) == "number" then
		box.icon:SetTexture(file)
		box.icon:SetTexCoord(Kit.CROP, 1 - Kit.CROP, Kit.CROP, 1 - Kit.CROP)
	else
		Kit.CopyIcon(box.icon, IsFrame(tab.Icon) and tab.Icon or tab:GetNormalTexture())
	end
end

local function PaintTab(tab)
	local box = parts[tab]
	if not (type(box) == "table" and box.side) then return end
	Kit.PaintTabBox(box, tab:GetChecked() and true or false)
end

local function DressTab(tab)
	if parts[tab] or type(tab.GetChecked) ~= "function" then return end
	-- RightSideTabTemplate's art has no key (a BORDER texture, SpellBook-SkillLineTab, 64 x 64 at
	-- -3, 11: the slanted corner left of the tab): every texture of the tab faded but the
	-- disabled shade over the icon (IconOverlay)
	for _, region in ipairs({tab:GetRegions()}) do
		if region ~= tab.IconOverlay and region.IsObjectType and region:IsObjectType("Texture") then Fade(region) end
	end
	Fade(tab.Background)
	Fade(tab.Icon)
	Fade(tab:GetNormalTexture())
	Fade(tab:GetPushedTexture())
	Fade(tab:GetHighlightTexture())
	Fade(tab:GetCheckedTexture())
	Fade(tab:GetDisabledTexture())
	-- (the tabs start at the window's right edge, where our body's rim is)
	parts[tab] = Kit.SideTabBox(tab, 0, true)
	for key, name in pairs(TAB_ICONS) do
		if window[key] == tab then Kit.SetTabIcon(parts[tab], name) end
	end
	SyncTabIcon(tab)
	hooksecurefunc(tab, "SetChecked", PaintTab)
	-- (a click on the shown tab toggles its checked state without SetChecked)
	if type(tab.OnClick) == "function" then
		hooksecurefunc(tab, "OnClick", function(self) F.Call(PaintTab, self) end)
	end
	PaintTab(tab)
end

-- Each shown tab after the first 2 under the shown one above it (out of combat; once combat
-- ends when asked in combat).
local function GlueTabs()
	if F:InCombat() then
		F:RunOutOfCombat("guild-glue", GlueTabs)
		return
	end
	local above
	for _, tab in ipairs(Tabs()) do
		if tab:IsShown() and not tab:IsProtected() then
			if above then tab:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -TAB_GAP) end
			above = tab
		end
	end
end

local function DressTabs()
	for _, tab in ipairs(Tabs()) do F.Call(DressTab, tab) end
	GlueTabs()
	if type(window.UpdateCommunitiesTabs) == "function" then
		hooksecurefunc(window, "UpdateCommunitiesTabs", function()
			F.Call(GlueTabs)
			for _, tab in ipairs(Tabs()) do F.Call(PaintTab, tab) end
		end)
	end
end


--[[ Community list ]]--

-- the community button's box in the game's selection (its Selection texture, faded, shown by Init)
local function PaintEntry(row)
	local box = parts[row]
	if not (type(box) == "table" and box.wash) then return end
	Fade(row.Background) -- (its file or atlas set again by Init: faded again to be sure)
	Fade(row.Selection)
	local selected = IsFrame(row.Selection) and row.Selection:IsShown() and true or false
	box.wash:SetShown(selected)
	box.rim:SetVertexColor(T.RGBA(selected and "accent" or "edge"))
	-- the "join or create a community" entry: our plus in our disc over the game's (a reused
	-- entry that now shows an avatar gets its icon back)
	local icon = row.Icon
	local add = IsFrame(icon) and icon.GetAtlas and icon:GetAtlas() == ADD_ATLAS or false
	if add then
		icon:SetAlpha(0)
		box.iconFaded = true
	elseif box.iconFaded and IsFrame(icon) then
		icon:SetAlpha(1)
		box.iconFaded = nil
	end
	for _, piece in ipairs(box.add) do piece:SetShown(add) end
end

-- our disc, ring and plus where the game's green plus is (hidden until PaintEntry shows them)
local function AddPieces(row)
	local disc = row:CreateTexture(nil, "ARTWORK", nil, 1)
	disc:SetTexture(T.Texture("dot"))
	disc:SetSize(ADD_DISC * 32 / 26, ADD_DISC * 32 / 26)
	disc:SetPoint("CENTER", row, "TOPLEFT", ADD_X, ADD_Y)
	disc:SetVertexColor(T.RGBA("control"))
	local ring = row:CreateTexture(nil, "ARTWORK", nil, 2)
	ring:SetTexture(T.Texture("ring"))
	ring:SetSize(ADD_DISC * 32 / 25, ADD_DISC * 32 / 25)
	ring:SetPoint("CENTER", disc, "CENTER")
	ring:SetVertexColor(T.RGBA("success"))
	local plus = Kit.Glyph(row, "plus", ADD_PLUS, "ARTWORK", 3, "success")
	plus:SetPoint("CENTER", disc, "CENTER")
	local pieces = {disc, ring, plus}
	for _, piece in ipairs(pieces) do piece:Hide() end
	return pieces
end

local function DressEntry(row)
	if parts[row] then PaintEntry(row) return end
	if not (IsFrame(row.Background) and IsFrame(row.Selection)) then return end
	Fade(row:GetHighlightTexture())
	local fill = Sliced(row, "fill", "BACKGROUND", -8, "surface")
	fill:SetPoint("TOPLEFT", row, "TOPLEFT", ROW_INSET_X, -ROW_INSET_Y)
	fill:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -ROW_INSET_X, ROW_INSET_Y)
	local wash = Sliced(row, "fill", "BACKGROUND", -7, "accentSoft")
	wash:SetAllPoints(fill)
	wash:Hide()
	local rim = Sliced(row, "rim", "BORDER", -8, "edge")
	rim:SetAllPoints(fill)
	Sliced(row, "rim", "HIGHLIGHT", 0, "rimStrong"):SetAllPoints(fill)
	parts[row] = {wash = wash, rim = rim, add = AddPieces(row)}
	if type(row.Init) == "function" then hooksecurefunc(row, "Init", PaintEntry) end
	PaintEntry(row)
end

local function DressList(list)
	if not IsFrame(list) then return end
	FadeRegions(list) -- Bg, TopFiligree, BottomFiligree
	FadeRegions(list.FilligreeOverlay) -- the corners and the gold bars
	FadeInset(list.InsetFrame)
	-- (the list takes the window's level, its ScrollBox one above: our card as the ScrollBox's own
	-- textures, over the inset's rect, so it lies over our body and under the rows for sure)
	local scroll, region = list.ScrollBox, IsFrame(list.InsetFrame) and list.InsetFrame or list
	if IsFrame(scroll) and not parts[region] then
		local fill = Sliced(scroll, "fill", "BACKGROUND", -8, "surface")
		fill:SetAllPoints(region)
		Sliced(scroll, "rim", "BORDER", -8, "edge"):SetAllPoints(fill)
		parts[region] = fill
	end
	F.Call(Kit.ScrollBar, list.ScrollBar)
	Kit.EachElement(list.ScrollBox, DressEntry)
end


--[[ Chat ]]--

local function PaintEdit(box)
	local refs = parts[box]
	if not (type(refs) == "table" and refs.rim) then return end
	refs.rim:SetVertexColor(T.RGBA(box:HasFocus() and "accent" or "edge"))
end

local function DressEditBox(box)
	if not IsFrame(box) or parts[box] then return end
	Fade(box.Left)
	Fade(box.Right)
	Fade(box.Mid)
	local fill = Sliced(box, "fill", "BACKGROUND", -8, "control")
	fill:SetPoint("LEFT", box, "LEFT", -EDIT_OUT, 0)
	fill:SetPoint("RIGHT", box, "RIGHT", EDIT_OUT, 0)
	fill:SetHeight(EDIT_H)
	local rim = Sliced(box, "rim", "BORDER", -8, "edge")
	rim:SetAllPoints(fill)
	parts[box] = {fill = fill, rim = rim}
	-- (its own scripts: the XML binds CommunitiesChatEditBox_OnFocusGained and
	-- EditBox_ClearHighlight by value, so hooks on those globals never ran)
	local function Repaint() F.Call(PaintEdit, box) end
	box:HookScript("OnEditFocusGained", Repaint)
	box:HookScript("OnEditFocusLost", Repaint)
	PaintEdit(box)
end

local function DressChat(chat)
	if not IsFrame(chat) then return end
	local inset = chat.InsetFrame
	if IsFrame(inset) then
		FadeInset(inset)
		-- (on a frame inside the inset, so it hides with it while minimized; at the chat's
		-- level, under the messages)
		local holder = CardBehind(inset, inset, chat:GetFrameLevel())
		if holder then holder:SetPoint("BOTTOMRIGHT", inset, "BOTTOMRIGHT", 0, -CHAT_CARD_BOTTOM) end
	end
	F.Call(Kit.ScrollBar, chat.ScrollBar)
	F.Call(DressPanelButton, _G.JumpToUnreadButton)
end


--[[ Member list ]]--

local function DressProfessionHeader(header)
	if not IsFrame(header) or parts[header] then return end
	Fade(header.Left)
	Fade(header.Middle)
	Fade(header.Right)
	local fill = Sliced(header, "fill", "BACKGROUND", -8, "raised")
	fill:SetPoint("TOPLEFT", header, "TOPLEFT", 2, -1)
	fill:SetPoint("BOTTOMRIGHT", header, "BOTTOMRIGHT", -2, 1)
	Sliced(header, "rim", "BORDER", -8, "rimSoft"):SetAllPoints(fill)
	Sliced(header, "rim", "HIGHLIGHT", 0, "rimStrong"):SetAllPoints(fill)
	parts[header] = fill
end

local function DressMember(row)
	if parts[row] then return end
	parts[row] = true
	Fade(row:GetNormalTexture()) -- the dark stripe
	HoverBand(row)
	F.Call(Kit.SwapIcon, row.Class) -- the class circle: our painted class icon
	F.Call(DressProfessionHeader, row.ProfessionHeader)
end

-- the roster's column headers (buttons from a pool, laid out again by LayoutColumns)
local function DressColumns(display)
	FadeRegions(display) -- its background, streaks and inset border pieces
	for _, button in ipairs({display:GetChildren()}) do
		if IsFrame(button) and button:IsObjectType("Button") and not parts[button] then
			Fade(button.Left)
			Fade(button.Middle)
			Fade(button.Right)
			Fade(button:GetHighlightTexture())
			parts[button] = ButtonBox(button, "surface", "edge")
		end
	end
end

local function DressMemberList(members)
	if not IsFrame(members) then return end
	local inset = members.InsetFrame
	if IsFrame(inset) then
		FadeInset(inset)
		-- (the inset sits at level 100, over the rows: our card on a frame at the list's level)
		CardBehind(members, inset, members:GetFrameLevel())
	end
	F.Call(Kit.ScrollBar, members.ScrollBar)
	F.Call(Kit.Check, members.ShowOfflineButton)
	local display = members.ColumnDisplay
	if IsFrame(display) then
		F.Call(DressColumns, display)
		if type(display.LayoutColumns) == "function" then
			hooksecurefunc(display, "LayoutColumns", function() F.Call(DressColumns, display) end)
		end
	end
	Kit.EachElement(members.ScrollBox, DressMember)
end


--[[ Guild info, news, benefits, play settings ]]--

local function DressNewsRow(row)
	if parts[row] then return end
	parts[row] = true
	HoverBand(row)
end

local function DressInfo(info)
	if not IsFrame(info) or parts[info] then return end
	parts[info] = true
	FadeRegions(info) -- the background, the header strips, the bars, the challenges' back
	-- (where the game's background was, 1 in, to 14 past its right; PAD more on the top and the
	-- sides, so the headers and the text are not glued to our rim)
	Card(info, 1 - PAD, -PAD, -12 - PAD, -1)
	LineUnder(info, info.Header1)
	LineUnder(info, info.Header2)
	local name = info.GetName and info:GetName()
	LineUnder(info, name and _G[name .. "Header3"])
	for _, scroll in ipairs({info.MOTDScrollFrame, info.DetailsFrame}) do
		if IsFrame(scroll) then F.Call(Kit.ScrollBar, scroll.ScrollBar) end
	end
end

local function DressNews(news)
	if not IsFrame(news) or parts[news] then return end
	parts[news] = true
	FadeRegions(news) -- the background and the header strip
	Card(news, 4 - PAD, -PAD, 12 - PAD, -1)
	LineUnder(news, news.Header)
	-- the filters link (right of the header, as long as the language makes it: in Portuguese it
	-- ran over the header's own text) a size smaller
	local link = IsFrame(news.SetFiltersButton) and news.SetFiltersButton:GetFontString()
	if IsFrame(link) then
		local path, size, flags = link:GetFont()
		if path and type(size) == "number" then link:SetFont(path, math.max(8, size - 2), flags or "") end
	end
	F.Call(Kit.ScrollBar, news.ScrollBar)
	Kit.EachElement(news.ScrollBox, DressNewsRow)
end

local function DressDetails(details)
	if not IsFrame(details) then return end
	FadeRegions(details) -- the inset border pieces between the two panes
	F.Call(DressInfo, details.Info)
	F.Call(DressNews, details.News)
end

local function DressBenefits(benefits)
	if not IsFrame(benefits) then return end
	FadeRegions(benefits) -- the inset border pieces
	for _, pane in ipairs({benefits.Perks, benefits.Rewards}) do
		if IsFrame(pane) and not parts[pane] then
			parts[pane] = true
			FadeRegions(pane) -- its background
			Card(pane)
			F.Call(Kit.ScrollBar, pane.ScrollBar)
		end
	end
end

local function DressPlaySettings(settings)
	if not IsFrame(settings) or parts[settings] then return end
	parts[settings] = true
	Card(settings)
	F.Call(DressDropdown, settings.LocaleDropdown)
	F.Call(DressDropdown, settings.DatacenterDropdown)
	F.Call(DressPanelButton, settings.LocaleApplyButton)
	F.Call(DressPanelButton, settings.DatacenterApplyButton)
end


--[[ The "no guild" panel (the finders' DisabledFrame) ]]--

-- The block (icon, title, line, text) laid out again: the text as wide as the card allows, its
-- height its own (SetHeight(0)), the block centred in our card and lifted a little.
local function ArrangeNote(panel)
	local refs = parts[panel]
	if not (type(refs) == "table" and refs.fill) then return end
	local title, text = panel.Title, panel.Description
	if not (IsFrame(title) and IsFrame(text)) then return end
	local width = refs.fill:GetWidth() or 0
	local textW = NOTE_TEXT_W
	if width > 0 then textW = math.max(120, math.min(NOTE_TEXT_W, width - 2 * NOTE_MARGIN)) end
	text:SetWidth(textW)
	text:SetHeight(0)
	local titleH = title:GetStringHeight() or 0
	local textH = text:GetStringHeight() or 0
	local block = NOTE_ICON + NOTE_GAP_ICON + titleH + NOTE_GAP_TITLE + 1 + NOTE_GAP_LINE + textH
	refs.icon:ClearAllPoints()
	refs.icon:SetPoint("TOP", refs.fill, "CENTER", 0, math.floor(block / 2 + NOTE_LIFT + 0.5))
	title:ClearAllPoints()
	title:SetPoint("TOP", refs.icon, "BOTTOM", 0, -NOTE_GAP_ICON)
	refs.line:ClearAllPoints()
	refs.line:SetPoint("TOP", title, "BOTTOM", 0, -NOTE_GAP_TITLE)
	text:ClearAllPoints()
	text:SetPoint("TOP", refs.line, "BOTTOM", 0, -NOTE_GAP_LINE)
end

local function DressNote(finder)
	if not IsFrame(finder) then return end
	local panel = finder.DisabledFrame
	if not IsFrame(panel) or parts[panel] then return end
	local list = window.CommunitiesList
	FadeInset(panel) -- Bg, NineSlice and the blurry picture (an unkeyed texture)
	-- our card beside the community list, as tall as it (the panel's own rect starts 40 lower)
	local fill = Sliced(panel, "fill", "BACKGROUND", -8, "surface")
	fill:SetPoint("TOPLEFT", list, "TOPRIGHT", PANEL_GAP, 0)
	fill:SetPoint("BOTTOMRIGHT", window, "BOTTOMRIGHT", -PANEL_RIGHT, PANEL_BOTTOM)
	Sliced(panel, "rim", "BORDER", -8, "edge"):SetAllPoints(fill)
	local icon = panel:CreateTexture(nil, "ARTWORK")
	icon:SetTexture(F.media .. "Media\\Tabs\\" .. NOTE_ICON_NAME)
	icon:SetSize(NOTE_ICON, NOTE_ICON)
	local line = Skin.Line(panel, "rimSoft", false, "ARTWORK")
	line:SetWidth(NOTE_LINE)
	parts[panel] = {fill = fill, icon = icon, line = line}

	local title, text = panel.Title, panel.Description
	if IsFrame(title) and title:IsObjectType("FontString") then
		local path, _, flags = T.font.Title:GetFont()
		if path then title:SetFont(path, NOTE_TITLE_SIZE, flags or "") end
		title:SetTextColor(T.RGBA("title"))
		Kit.Shadowed(title)
	end
	if IsFrame(text) and text:IsObjectType("FontString") then
		local path, _, flags = T.font.Body:GetFont()
		if path then text:SetFont(path, NOTE_TEXT_SIZE, flags or "") end
		text:SetTextColor(T.RGBA("text"))
		Kit.Shadowed(text)
		text:SetJustifyH("CENTER")
		text:SetJustifyV("TOP")
		if text.SetSpacing then text:SetSpacing(NOTE_SPACING) end
	end

	local function Arrange() F.Call(ArrangeNote, panel) end
	Arrange()
	panel:HookScript("OnShow", Arrange)
	panel:HookScript("OnSizeChanged", Arrange)
	if type(finder.UpdateEnabledState) == "function" then
		hooksecurefunc(finder, "UpdateEnabledState", Arrange)
	end
end


--[[ Controls ]]--

local function DressControls()
	for _, key in ipairs({"StreamDropdown", "CommunitiesListDropdown", "GuildMemberListDropdown",
		"CommunityMemberListDropdown"}) do
		F.Call(DressDropdown, window[key])
	end
	F.Call(DressDropdown, window.AddToChatButton, true)
	F.Call(DressPanelButton, window.InviteButton)
	F.Call(DressPanelButton, window.GuildLogButton)
	local control = window.CommunitiesControlFrame
	if IsFrame(control) then
		F.Call(DressPanelButton, control.CommunitiesSettingsButton)
		F.Call(DressPanelButton, control.GuildControlButton)
		F.Call(DressPanelButton, control.GuildRecruitmentButton)
	end
	F.Call(DressEditBox, window.ChatEditBox)
end


--[[ Layout ]]--

-- The full window's breathing room (see LIST_LEFT...): the community list once (only its XML
-- places it), the chat again after each maximize (OnMaximize sets its points). Minimized, the
-- game's own. Out of combat (once combat ends when asked in combat).
local function Layout()
	if F:InCombat() then
		F:RunOutOfCombat("guild-layout", Layout)
		return
	end
	local modes = _G.COMMUNITIES_FRAME_DISPLAY_MODES
	if type(window.GetDisplayMode) == "function" and type(modes) == "table" and window:GetDisplayMode() == modes.MINIMIZED then
		return
	end
	local list, chat, members = window.CommunitiesList, window.Chat, window.MemberList
	if list:IsProtected() or chat:IsProtected() then return end
	list:ClearAllPoints()
	list:SetPoint("TOPLEFT", window, "TOPLEFT", LIST_LEFT, LIST_TOP)
	list:SetPoint("BOTTOMRIGHT", window, "BOTTOMLEFT", LIST_LEFT + LIST_WIDTH, 29)
	chat:SetPoint("BOTTOMRIGHT", members, "BOTTOMLEFT", CHAT_RIGHT, CHAT_BOTTOM)
end

-- The whole window scaled (the guildScale option, Blizzard/Core.lua): its texts, rows and
-- spacing grow together, so the game's own layout (sizes set again on every maximize and display
-- mode, the roster's fixed columns) stays whole. Out of combat.
local function ApplyScale()
	if F:InCombat() then
		F:RunOutOfCombat("guild-scale", ApplyScale)
		return
	end
	if window:IsProtected() then return end
	local scale = tonumber(F.Skins:DB().guildScale) or 1
	window:SetScale(math.max(0.5, math.min(scale, 2)))
end

local function SetupLayout()
	ApplyScale()
	Layout()
	local sizer = window.MaximizeMinimizeFrame
	if IsFrame(sizer) and type(sizer.Maximize) == "function" then
		hooksecurefunc(sizer, "Maximize", function() F.Call(Layout) end)
	end
	if type(window.SetDisplayMode) == "function" then
		hooksecurefunc(window, "SetDisplayMode", function() F.Call(Layout) end)
	end
end


--[[ Setup ]]--

local function Setup()
	if dressed then return end
	local frame = _G.CommunitiesFrame
	-- not the frame we know (its side tabs, list, chat and member list): nothing is touched
	if not (IsFrame(frame) and IsFrame(frame.ChatTab) and IsFrame(frame.CommunitiesList)
		and IsFrame(frame.Chat) and IsFrame(frame.MemberList) and frame.TitleContainer) then
		return
	end
	if Kit.MustWait(frame) then -- (only a protected window waits out combat: Kit.MustWait)
		F:RegisterEventOnce("PLAYER_REGEN_ENABLED", function() F.Call(Setup) end)
		return
	end
	dressed = true
	window = frame

	-- (each part on its own: one that fails leaves the others dressed)
	F.Call(DressWindow)
	F.Call(DressTabs)
	F.Call(DressList, frame.CommunitiesList)
	F.Call(DressChat, frame.Chat)
	F.Call(DressMemberList, frame.MemberList)
	F.Call(DressControls)
	F.Call(DressDetails, frame.GuildDetailsFrame)
	F.Call(DressBenefits, frame.GuildBenefitsFrame)
	F.Call(DressPlaySettings, frame.GuildPreferredPlaySettingsFrame)
	F.Call(DressNote, frame.GuildFinderFrame)
	F.Call(DressNote, frame.CommunityFinderFrame)
	F.Call(SetupLayout)
end

function Guild.Refresh()
	if window then F.Call(ApplyScale) end
end

function Guild.Apply()
	Kit.WhenLoaded("Blizzard_Communities", function() F.Call(Setup) end)
end

F.Skins:Register("guild", Guild)
