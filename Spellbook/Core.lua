--[[
	ForeverUI - Spellbook: our own spellbook window, in place of the game's book
	(docs/PLANO-JANELAS.md 5b, docs/interfaces/grimorio.html).

	Files:
	  Core.lua      this one: the domain, its strings and saved data, taking the game's book over,
	                "Game window" and "Talents", the spell the game asks to show, the command
	  Cast.lua      our secure buttons: a click on a row casts its spell (and the title bar's two
	                links click the game's micro buttons), out of combat only
	  Window.lua    the window: the pages "Spells" (every spell, Blizzard/Training/All.lua) and
	                "What to train" (Blizzard/Training/Tab.lua), the same pages the game's book
	                shows on our tabs when this window is off
	  Settings.lua  the options page (Game > Spellbook)

	The game's book (Blizzard_PlayerSpells, Camelot): PlayerSpellsFrame holds the book and the
	talents (no tabs between them on this client: IsTabSystemAvailable is false; P and the
	spellbook micro button open the book, N and the talents button the talents, each through
	PlayerSpellsUtil: TogglePlayerSpellsFrame / ToggleSpellBookFrame / OpenToSpellBookTabAtSpell,
	that is TrySetTab then ShowUIPanel). It is a UI panel, nothing in it is protected; but the
	panel manager refuses ShowUIPanel / HideUIPanel from an addon's code in combat
	(CheckProtectedFunctionsAllowed: InCombatLockdown and not issecure).

	Taking over (Kit.StandIn without a session, as Guild/ and Macros/): the game's window shows
	with its book (its OnShow; or SetTab to the book while it shows the talents: no OnShow then),
	out of combat and the option on: it is made invisible at once, hidden the next frame and ours
	opens; opened again while ours is open, ours closes (P still toggles). In combat the game's
	book stays (hiding it is refused then): ours closes if it was open. The game's window showing
	its talents (N, our "Talents") closes ours too: the two books never show together, as in the
	game, where they are one window. "Game window" opens the game's book as it is (dressed by
	Blizzard/SpellBook.lua's frame only: with this window on, the skin leaves the book's pages to
	the game) and leaves it alone until it closes.

	"Game window" and "Talents" are the game's own micro buttons clicked by a secure button of ours
	over each link (Cast.lua, type "click"): the game's code opens its window, so the spells cast
	from the game's book keep working (opened from our code, the book's spells would be set up
	under our taint, and C_SpellBook.CastSpellBookItem, protected, would be refused). Without those
	buttons (another addon, in combat: the links' own click), PlayerSpellsUtil is called, refused
	in combat with the game's own error line.

	A spell the game asks to show (PlayerSpellsUtil.OpenToSpellBookTabAtSpell: a new spell's alert
	on the micro button) is selected and scrolled to in ours.

	Performance: closed, nothing runs but the hooks on the game's window (once Blizzard_PlayerSpells
	loads). Open, the pages listen to their events (Blizzard/Training/All.lua).
--]]

local _, F = ...
local ns = F:NewDomain("Spellbook", {defer = "timer"})
ns.L = F.L
local L = ns.L
local T = F.Theme
local Kit = F.SkinKit

local type, pcall = type, pcall

F.AddStrings({
	SPB_CMD = "your spellbook window: every spell in one list, a click casts, what to train",
	SPB_CMD_LINKS = "The game's spellbook and the talents open by the links on the window's title bar (or the game's keys): opened from a command, the spells cast from them could be blocked.",
	SPB_TITLE = "Spellbook",
	SPB_GAME_WINDOW_TIP = "The game's spellbook as it is (its pages, the glyphs). P opens this one again once it closes.",
	SPB_TALENTS = "Talents",
	SPB_TALENTS_TIP = "The game's talents window (the talents stay the game's). P comes back to this one.",
	SPB_TAB_SPELLS = "Spells",
	SPB_SPELLS_TITLE = "Spells",
	SPB_HINT_CAST = "Click: cast. Drag to an action bar. Shift-click: link in the chat.",
	SPB_HINT_PET = "Right-click: the pet casts it by itself, or not (autocast).",
	SPB_HINT_COMBAT = "In combat this window only reads: cast from your bars, or the game's spellbook (P).",
	SPB_PAGE = "Spellbook",
	SPB_SET_DESC = "ForeverUI's own spellbook window, in place of the game's book: every spell in one list (search, the new ones, the ones not on the bars), a click casts it, and what to learn from your trainer. The talents stay the game's.",
	SPB_SET_ENABLED = "Our spellbook window",
	SPB_SET_ENABLED_TIP = "P and the spellbook button open ForeverUI's window (in combat, the game's). Off: the game's spellbook (with the skin, if on) and our two pages on it.",
}, {
	SPB_CMD = "a sua janela do grimório: todas as magias numa lista, clique lança, o que treinar",
	SPB_CMD_LINKS = "O grimório do jogo e os talentos abrem pelos links na barra de título da janela (ou pelas teclas do jogo): abertos por um comando, as magias lançadas deles poderiam ser bloqueadas.",
	SPB_TITLE = "Grimório",
	SPB_GAME_WINDOW_TIP = "O grimório do jogo como ele é (as páginas dele, os glifos). P abre esta de novo depois que ele fecha.",
	SPB_TALENTS = "Talentos",
	SPB_TALENTS_TIP = "A janela de talentos do jogo (os talentos continuam do jogo). P volta para esta.",
	SPB_TAB_SPELLS = "Magias",
	SPB_SPELLS_TITLE = "Magias",
	SPB_HINT_CAST = "Clique: lança. Arraste para uma barra de ações. Shift+clique: link no chat.",
	SPB_HINT_PET = "Clique direito: o ajudante lança sozinho ou não (automático).",
	SPB_HINT_COMBAT = "Em combate esta janela só mostra: lance pelas barras, ou pelo grimório do jogo (P).",
	SPB_PAGE = "Grimório",
	SPB_SET_DESC = "A janela do grimório própria do ForeverUI, no lugar do livro do jogo: todas as magias numa lista (busca, as novas, as fora das barras), clique para lançar e o que aprender no treinador. Os talentos continuam do jogo.",
	SPB_SET_ENABLED = "Nossa janela do grimório",
	SPB_SET_ENABLED_TIP = "P e o botão do grimório abrem a janela do ForeverUI (em combate, a do jogo). Desligado: o grimório do jogo (com a skin, se ligada) e as nossas duas páginas nele.",
})

-- our painted icon (the window's medallion, the options page): the micro menu's spellbook
ns.icon = "Media/Micro/micro_spellbook"


--[[ Saved data ]]--

ns.defaults = {
	enabled = true, -- our window in place of the game's book
	scale = 1,
	positions = {},
	tab = "spells", -- the last page: spells or training
	spellsShow = "all", -- the spells page's Show (Blizzard/Training/All.lua)
	spellsBestOnly = false,
}

ns:OnLoad(function()
	local saved = F.saved
	saved.spellbook = F.MergeDefaults(type(saved.spellbook) == "table" and saved.spellbook or {}, ns.defaults)
	ns.db = saved.spellbook
	ns:Fire("Loaded")
end)

F.Settings:On("Reset", function()
	if ns.db then F.MergeDefaults(ns.db, ns.defaults) end
end)

-- The skin of the game's window dresses only its frame (and the talents) while the book is ours.
if F.SpellBookSkin then
	F.SpellBookSkin.ownWindow = function() return ns.db == nil or ns.db.enabled end
end


--[[ Taking the game's book over ]]--

-- the game's window shows its book (not the talents)
local function BookShown(frame)
	local util = PlayerSpellsUtil
	if util and util.FrameTabs and type(frame.IsFrameTabActive) == "function" then
		local ok, active = pcall(frame.IsFrameTabActive, frame, util.FrameTabs.SpellBook)
		if ok then return active and true or false end
	end
	local book = frame.SpellBookFrame
	return F.IsFrame(book) and book:IsShown() or false
end

-- A click of ours that would open the game's window, refused in combat with the game's own error
-- line (the panel manager refuses it then). True when refused.
local function Refused()
	if not InCombatLockdown() then return false end
	local text = ERR_NOT_IN_COMBAT or L.WIN_FAILED
	if UIErrorsFrame then
		local r, g, b = T.RGBA("danger")
		UIErrorsFrame:AddMessage(text, r, g, b)
	else
		F:Print(text)
	end
	return true
end

-- the game's book asked for by "Game window" (its secure click, Cast.lua): left to the game until
-- it closes
local wantGame = false

local stand = Kit.StandIn("PlayerSpellsFrame", {
	addon = "Blizzard_PlayerSpells",
	enabled = function() return ns.db ~= nil and ns.db.enabled end,
	-- (in combat the game's stays: hiding it from our code is refused then)
	accept = function(frame) return not wantGame and not InCombatLockdown() and BookShown(frame) end,
	-- the game's shows its talents, or its book in combat or asked for: ours closes
	declined = function(frame)
		if frame:IsShown() and ns.IsShown and ns.IsShown() then ns:Close() end
	end,
	open = function() ns:Open() end,
	close = function() ns:Close() end,
	isShown = function() return ns.IsShown ~= nil and ns.IsShown() end,
	toggle = true,
	refuse = Refused,
	showGame = function()
		local util = PlayerSpellsUtil
		if util and util.OpenToSpellBookTab then pcall(util.OpenToSpellBookTab) end
	end,
	onHide = function() wantGame = false end,
	onHook = function(frame, self)
		-- (the talents shown, then P: the same window turns to its book, with no OnShow)
		if type(frame.SetTab) == "function" then
			hooksecurefunc(frame, "SetTab", function(shown)
				if shown:IsShown() then self:Take(shown) end
			end)
		end
	end,
})

-- "Game window" without its secure button (the command, combat): the game's book from our code
function ns.OpenGameWindow()
	stand:OpenGameWindow()
end

-- "Game window" by its secure button: before the click (the game's code then opens its book)...
function ns.WantGame()
	wantGame = true
end

-- ...and after it: nothing opened (the micro button off, quick keybind mode): back to normal
function ns.GameAsked()
	if not stand:IsUp() then wantGame = false end
end

-- "Talents" without its secure button
function ns.OpenTalents()
	if Refused() then return end
	local util = PlayerSpellsUtil
	if util and util.OpenToClassTalentsTab then pcall(util.OpenToClassTalentsTab) end
end

-- the option turned on or off: ours closes; the skin may dress the game's book now
function ns.SetEnabled(on)
	if not on then
		ns:Close()
		local skin = F.SpellBookSkin
		if skin and skin.DressBook then F.Call(skin.DressBook) end
	end
end


--[[ The spell the game asks to show ]]--

-- (a new spell's alert on the micro button: OpenToSpellBookTabAtSpell; ours shows it once open)
if PlayerSpellsUtil and type(PlayerSpellsUtil.OpenToSpellBookTabAtSpell) == "function" then
	hooksecurefunc(PlayerSpellsUtil, "OpenToSpellBookTabAtSpell", function(spellID)
		if type(spellID) ~= "number" or F.IsSecret(spellID) or not (ns.db and ns.db.enabled) or InCombatLockdown() then return end
		ns.focus = spellID
		ns:Fire("Focus")
	end)
end


--[[ The command ]]--

-- (ns:Open, ns:Close, ns:Toggle and ns.IsShown are the window's: Window.lua)

ns:RegisterCommand("spells", function(rest)
	rest = (rest or ""):lower():match("^%s*(.-)%s*$")
	-- (the game's book and the talents only by the game's own code: the secure links, the game's keys)
	if rest == "game" or rest == "jogo" or rest == "talents" or rest == "talentos" then
		F:Print(L.SPB_CMD_LINKS)
	else
		ns:Toggle()
	end
end, function() return L.SPB_CMD end)
