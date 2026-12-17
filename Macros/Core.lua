--[[
	ForeverUI - Macros: our own macro window, in place of the game's (docs/PLANO-JANELAS.md 3,
	docs/interfaces/macros.html).

	Files:
	  Core.lua      this one: the domain, its strings and saved data, the macros read (once per
	                burst of UPDATE_MACROS while open), which ones are on the action bars, saving,
	                new, delete, move between the account and the character, the icons a picker
	                offers, taking the game's window over, the command
	  Window.lua    the window: the list (search, "not on the bars"), the editor, the icon picker
	  Settings.lua  the options page (Game > Macros)

	Macros (the game's legacy API, as Blizzard_MacroUI uses it): GetNumMacros, GetMacroInfo,
	CreateMacro, EditMacro, DeleteMacro, PickupMacro. Account macros are indices 1 to
	MAX_ACCOUNT_MACROS (120), the character's from 121 (30 of them); the game keeps each set
	sorted by name, so an index moves when a name changes (EditMacro and CreateMacro answer the
	new one). Creating, editing and deleting are refused in combat: the window says so and only
	reads then (a drag to the bars still works).

	"On the bars": an action slot holding a macro answers GetActionInfo "macro" (on this client
	with the #showtooltip spell's ID, not the macro's index: CLAUDE.md) and GetActionText the
	macro's name; so a macro counts as on the bars when a macro slot carries its name.

	Taking the game's window over (as Guild/ and Friends/ do; it holds no session): MacroFrame
	shows (/macro, the game menu's Macros, ShowMacroFrame) and the option is on: it goes again the
	next frame (HideUIPanel) and ours opens. "Game window" (title bar, /foui macros game) opens the
	game's, left alone until it closes.

	Performance: closed, nothing runs but a hook on MacroFrame's OnShow (once Blizzard_MacroUI
	loads). Open, the macros are read once per burst of UPDATE_MACROS / ACTIONBAR_SLOT_CHANGED.
--]]

local _, F = ...
local ns = F:NewDomain("Macros", {defer = "timer"})
ns.L = F.L
local L = ns.L

local type, ipairs, pcall = type, ipairs, pcall
local ReadableText, ReadableNumber, Readable = F.ReadableText, F.ReadableNumber, F.Readable

F.AddStrings({
	MAC_CMD = "your macro window: every macro in one list, a larger editor, search, icons by name, \"not on the bars\"; /foui macros game opens the game's",
	MAC_TITLE = "Macros",
	MAC_GAME_WINDOW = "Game window",
	MAC_GAME_WINDOW_TIP = "The game's macro window as it is (dressed by the skin, if on). /foui macros brings this one back.",
	MAC_SEARCH = "Name or text",
	MAC_F_OFFBAR = "Not on the bars",
	MAC_F_OFFBAR_TIP = "Only the macros no action bar slot holds.",
	MAC_ACCOUNT = "Account",
	MAC_CHARACTER = "Character",
	MAC_COUNT = "%d / %d",
	MAC_NEW = "New",
	MAC_NEW_ACCOUNT = "New account macro",
	MAC_NEW_CHARACTER = "New character macro",
	MAC_NEW_NAME = "New macro",
	MAC_FULL = "No room left: %d macros at most.",
	MAC_ON_BARS = "On the bars",
	MAC_OFF_BARS = "Not on the bars",
	MAC_EMPTY = "No macros yet: New makes one.",
	MAC_NO_MATCH = "No macro matches.",
	MAC_PICK = "Select a macro, or make a new one.",
	MAC_NAME = "Name",
	MAC_TEXT_HINT = "/cast Spell, /use Item... one command a line",
	MAC_CHARS = "%d / %d",
	MAC_SAVE = "Save",
	MAC_SAVE_TIP = "Keeps the name, the icon and the text (Enter in the name does it too).",
	MAC_REVERT = "Undo",
	MAC_REVERT_TIP = "Back to the macro as it was saved.",
	MAC_DELETE = "Delete",
	MAC_DELETE_Q = "Delete the macro %s?",
	MAC_TO_CHARACTER = "Move to the character",
	MAC_TO_ACCOUNT = "Move to the account",
	MAC_MOVE_TIP = "The macro goes to the other list (the bars that hold it keep it only if its name stays the same: put it back on them if it goes).",
	MAC_ICON = "Icon",
	MAC_ICON_TIP = "Click: choose another icon. The question mark follows the spell of #showtooltip.",
	MAC_ICON_SEARCH = "Spell, item or icon name",
	MAC_ICON_HINT = "Your spells and items match by name; the game's icons by their file name.",
	MAC_ICON_BACK = "Back to the text",
	MAC_DRAG = "Drag the icon or the row to an action bar.",
	MAC_COMBAT = "Not in combat: the game refuses to change macros now.",
	MAC_UNSAVED = "Not saved",
	MAC_FAILED = "The game did not allow it now.",
	MAC_PAGE = "Macros",
	MAC_SET_DESC = "ForeverUI's own macro window, in place of the game's: every macro of the account and of the character in one list, search by name or text, the macros not on any bar, a larger editor with the count, icons by name, move between the account and the character.",
	MAC_SET_ENABLED = "Our macro window",
	MAC_SET_ENABLED_TIP = "/macro and the game menu open ForeverUI's window. Off: the game's window (dressed by the skin, if on).",
	MAC_SET_SCALE = "Window size",
	MAC_SET_SCALE_TIP = "The whole window, texts and rows included, larger or smaller.",
	MAC_SET_RESET = "Reset the window's place and size",
}, {
	MAC_CMD = "a sua janela de macros: todas as macros numa lista, editor maior, busca, ícones pelo nome, \"fora das barras\"; /foui macros game abre a do jogo",
	MAC_TITLE = "Macros",
	MAC_GAME_WINDOW = "Janela do jogo",
	MAC_GAME_WINDOW_TIP = "A janela de macros do jogo como ela é (com a skin, se ligada). /foui macros volta para esta.",
	MAC_SEARCH = "Nome ou texto",
	MAC_F_OFFBAR = "Fora das barras",
	MAC_F_OFFBAR_TIP = "Só as macros que nenhum espaço das barras de ação tem.",
	MAC_ACCOUNT = "Conta",
	MAC_CHARACTER = "Personagem",
	MAC_COUNT = "%d / %d",
	MAC_NEW = "Nova",
	MAC_NEW_ACCOUNT = "Nova macro da conta",
	MAC_NEW_CHARACTER = "Nova macro do personagem",
	MAC_NEW_NAME = "Nova macro",
	MAC_FULL = "Sem espaço: no máximo %d macros.",
	MAC_ON_BARS = "Nas barras",
	MAC_OFF_BARS = "Fora das barras",
	MAC_EMPTY = "Nenhuma macro ainda: Nova cria uma.",
	MAC_NO_MATCH = "Nenhuma macro com essa busca.",
	MAC_PICK = "Selecione uma macro, ou crie uma nova.",
	MAC_NAME = "Nome",
	MAC_TEXT_HINT = "/lançar Magia, /usar Item... um comando por linha",
	MAC_CHARS = "%d / %d",
	MAC_SAVE = "Salvar",
	MAC_SAVE_TIP = "Guarda o nome, o ícone e o texto (Enter no nome também).",
	MAC_REVERT = "Desfazer",
	MAC_REVERT_TIP = "Volta à macro como estava salva.",
	MAC_DELETE = "Apagar",
	MAC_DELETE_Q = "Apagar a macro %s?",
	MAC_TO_CHARACTER = "Mover para o personagem",
	MAC_TO_ACCOUNT = "Mover para a conta",
	MAC_MOVE_TIP = "A macro vai para a outra lista (as barras que a têm só a mantêm se o nome continuar o mesmo: ponha de novo se ela sumir).",
	MAC_ICON = "Ícone",
	MAC_ICON_TIP = "Clique: escolhe outro ícone. O ponto de interrogação segue a magia do #showtooltip.",
	MAC_ICON_SEARCH = "Magia, item ou nome do ícone",
	MAC_ICON_HINT = "As suas magias e itens aparecem pelo nome; os ícones do jogo, pelo nome do arquivo.",
	MAC_ICON_BACK = "Voltar ao texto",
	MAC_DRAG = "Arraste o ícone ou a linha para uma barra de ações.",
	MAC_COMBAT = "Fora de combate: o jogo não deixa mudar macros agora.",
	MAC_UNSAVED = "Não salva",
	MAC_FAILED = "O jogo não deixou agora.",
	MAC_PAGE = "Macros",
	MAC_SET_DESC = "A janela de macros própria do ForeverUI, no lugar da do jogo: todas as macros da conta e do personagem numa lista, busca pelo nome ou pelo texto, as macros fora das barras, um editor maior com a contagem, ícones pelo nome, mover entre a conta e o personagem.",
	MAC_SET_ENABLED = "Nossa janela de macros",
	MAC_SET_ENABLED_TIP = "/macro e o menu do jogo abrem a janela do ForeverUI. Desligado: a janela do jogo (com a skin, se ligada).",
	MAC_SET_SCALE = "Tamanho da janela",
	MAC_SET_SCALE_TIP = "A janela inteira, com textos e linhas, maior ou menor.",
	MAC_SET_RESET = "Voltar a janela ao lugar e tamanho iniciais",
})

-- our painted icon (the window's medallion, the options page): the macro skin's
ns.icon = "Media/Tabs/macro"

local consts = Constants and Constants.MacroConsts
ns.MAX_ACCOUNT = consts and consts.MAX_ACCOUNT_MACROS or 120
ns.MAX_CHARACTER = consts and consts.MAX_CHARACTER_MACROS or 30
ns.MAX_TEXT = 255 -- a macro's text (the game's editor: MaxLetters 255)
ns.MAX_NAME = 16 -- a macro's name (the game's popup: MaxLetters 16)
ns.QUESTION = 134400 -- the question mark: the icon follows #showtooltip

local READ_DELAY = 0.1
local ACTION_SLOTS = 180 -- every action slot the bars can hold


--[[ Saved data ]]--

ns.defaults = {
	enabled = true, -- our window in place of the game's
	scale = 1,
	positions = {},
	offBars = false, -- the list's filter
}

ns:OnLoad(function()
	local saved = F.saved
	saved.macros = F.MergeDefaults(type(saved.macros) == "table" and saved.macros or {}, ns.defaults)
	ns.db = saved.macros
	ns:Fire("Loaded")
end)

F.Settings:On("Reset", function()
	if ns.db then F.MergeDefaults(ns.db, ns.defaults) end
end)


--[[ Small helpers ]]--

-- a change of the game's: refused in combat (a line in the chat), false when it failed
local function Try(func, ...)
	if InCombatLockdown() then
		F:Print(L.MAC_COMBAT)
		return false
	end
	if type(func) ~= "function" then return false end
	local ok, result = pcall(func, ...)
	if not ok then
		F:Print(L.MAC_FAILED)
		return false
	end
	return true, result
end

function ns.InCombat()
	return InCombatLockdown() and true or false
end


--[[ The macros ]]--

-- Book.list: every macro, the account's then the character's (tables made again on each read):
--   index, name, icon, body, character (bool), onBars (bool), fold (the search, built when needed)
-- Book.account, Book.character: how many of each.
local Book = {list = {}, account = 0, character = 0, version = 0}
ns.Book = Book

-- the names the action bars' macro slots carry
local function NamesOnBars()
	local names = {}
	local text = C_ActionBar and C_ActionBar.GetActionText
	if not (GetActionInfo and text) then return names end
	for slot = 1, ACTION_SLOTS do
		local kind = GetActionInfo(slot)
		if kind == "macro" then
			local name = ReadableText(text(slot))
			if name then names[name] = true end
		end
	end
	return names
end

function Book:Read()
	local list = {}
	local account, character = GetNumMacros()
	account, character = ReadableNumber(account) or 0, ReadableNumber(character) or 0
	local onBars = NamesOnBars()
	local function Add(index, isCharacter)
		local name, icon, body = GetMacroInfo(index)
		name = ReadableText(name)
		if not name then return end
		list[#list + 1] = {index = index, name = name, icon = Readable(icon) or ns.QUESTION,
			body = ReadableText(body) or "", character = isCharacter, onBars = onBars[name] == true}
	end
	for i = 1, account do Add(i, false) end
	for i = 1, character do Add(ns.MAX_ACCOUNT + i, true) end
	self.list, self.account, self.character = list, account, character
	self.version = self.version + 1
	ns:Fire("Macros")
end

function ns.ReadSoon()
	ns:Defer("read", function() F.Call(Book.Read, Book) end, READ_DELAY)
end

-- the same macro (its name, text and set): found again after the indices moved
function ns.FindLike(entry)
	if not entry then return nil end
	for _, other in ipairs(Book.list) do
		if other.character == entry.character and other.name == entry.name and other.body == entry.body then return other end
	end
end

function ns.Find(index)
	for _, entry in ipairs(Book.list) do
		if entry.index == index then return entry end
	end
end

-- the folded text a search looks in: the name and the text
function ns.SearchText(entry)
	if not entry.fold then entry.fold = F.Fold(entry.name .. "\n" .. entry.body) end
	return entry.fold
end


--[[ Changes (each from a click; refused in combat) ]]--

-- the macro's new index (EditMacro answers it: the set is sorted by name), or nil
function ns.Save(entry, name, icon, body)
	if not entry then return nil end
	name = (name or ""):match("^%s*(.-)%s*$")
	if name == "" then name = entry.name end
	local ok, index = Try(EditMacro, entry.index, name, icon or entry.icon, body or "")
	if not ok then return nil end
	ns.ReadSoon()
	return ReadableNumber(index) or entry.index
end

-- a new empty macro in the account's set or the character's: its index, or nil
function ns.New(character)
	local count = character and Book.character or Book.account
	local top = character and ns.MAX_CHARACTER or ns.MAX_ACCOUNT
	if count >= top then
		F:Print(L.MAC_FULL:format(top))
		return nil
	end
	local ok, index = Try(CreateMacro, L.MAC_NEW_NAME, ns.QUESTION, "", character and true or nil)
	if not ok then return nil end
	ns.ReadSoon()
	return ReadableNumber(index)
end

function ns.Delete(entry, onDone)
	if not entry then return end
	F.UI.Confirm({text = L.MAC_DELETE_Q:format(entry.name), accept = L.MAC_DELETE, danger = true,
		onAccept = function()
			local now = ns.Find(entry.index)
			if now and now.name == entry.name and Try(DeleteMacro, entry.index) then
				ns.ReadSoon()
				if onDone then onDone() end
			end
		end})
end

-- To the other set (the account's or the character's): made there (with name, icon and body:
-- what the editor holds, saved or not), then deleted here. Its new index, or nil.
function ns.Move(entry, name, icon, body)
	if not entry then return nil end
	name = (name or ""):match("^%s*(.-)%s*$")
	if name == "" then name = entry.name end
	local toCharacter = not entry.character
	local count = toCharacter and Book.character or Book.account
	local top = toCharacter and ns.MAX_CHARACTER or ns.MAX_ACCOUNT
	if count >= top then
		F:Print(L.MAC_FULL:format(top))
		return nil
	end
	local ok, index = Try(CreateMacro, name, icon or entry.icon, body or entry.body, toCharacter and true or nil)
	if not ok then return nil end
	-- (the other set's indices are not this one's: entry.index still names the old macro)
	Try(DeleteMacro, entry.index)
	ns.ReadSoon()
	return ReadableNumber(index)
end

function ns.Pickup(entry)
	if entry and PickupMacro then PickupMacro(entry.index) end
end


--[[ Icons for the picker ]]--

-- while the picker shows (ns.ReleaseIcons when it goes): the game's IconDataProviderMixin (the
-- same icons as its picker), the list made of it and the folded file names of those that have one
local provider, allIcons, namedIcons

-- every icon the game's picker offers (the question mark first), made once while the picker shows
function ns.AllIcons()
	if allIcons then return allIcons end
	if not provider and CreateAndInitFromMixin and IconDataProviderMixin and IconDataProviderExtraType then
		local ok, made = pcall(CreateAndInitFromMixin, IconDataProviderMixin, IconDataProviderExtraType.Spellbook)
		if ok then provider = made end
	end
	local icons = {ns.QUESTION}
	if not provider then return icons end
	local seen = {[ns.QUESTION] = true}
	for i = 2, provider:GetNumIcons() do
		local icon = provider:GetIconByIndex(i)
		if icon and not seen[icon] then
			seen[icon] = true
			icons[#icons + 1] = icon
		end
	end
	allIcons = icons
	return icons
end

-- {icon, folded file name} of the game's icons given by name (the others are file IDs), in the
-- list's order: folded once while the picker shows
local function NamedIcons()
	if namedIcons then return namedIcons end
	local named = {}
	for _, icon in ipairs(ns.AllIcons()) do
		if type(icon) == "string" then named[#named + 1] = {icon, F.Fold((icon:gsub("^.*\\", "")))} end
	end
	if allIcons then namedIcons = named end
	return named
end

function ns.ReleaseIcons()
	allIcons, namedIcons = nil, nil
	if provider then
		pcall(provider.Release, provider)
		provider = nil
	end
end

-- the player's spells (the spellbook) whose name holds query: their icons
local function SpellIcons(query, out, seen)
	local book = C_SpellBook
	local bank = Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
	if not (book and book.GetNumSpellBookSkillLines and book.GetSpellBookSkillLineInfo and book.GetSpellBookItemInfo and bank) then return end
	for line = 1, book.GetNumSpellBookSkillLines() or 0 do
		local info = book.GetSpellBookSkillLineInfo(line)
		if info and info.itemIndexOffset and info.numSpellBookItems then
			for slot = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
				local item = book.GetSpellBookItemInfo(slot, bank)
				local name, icon = item and ReadableText(item.name), item and Readable(item.iconID)
				if name and icon and not seen[icon] and F.Fold(name):find(query, 1, true) then
					seen[icon] = true
					out[#out + 1] = icon
				end
			end
		end
	end
end

-- the items in the bags and worn whose name holds query: their icons
local function ItemIcons(query, out, seen)
	local container = C_Container
	local function Try1(link)
		if not (link and C_Item and C_Item.GetItemInfo) then return end
		local name, _, _, _, _, _, _, _, _, icon = C_Item.GetItemInfo(link)
		name, icon = ReadableText(name), Readable(icon)
		if name and icon and not seen[icon] and F.Fold(name):find(query, 1, true) then
			seen[icon] = true
			out[#out + 1] = icon
		end
	end
	if container and container.GetContainerNumSlots and container.GetContainerItemLink then
		for bag = 0, NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4 do
			for slot = 1, container.GetContainerNumSlots(bag) or 0 do
				Try1(ReadableText(container.GetContainerItemLink(bag, slot)))
			end
		end
	end
	for slot = 1, 19 do Try1(ReadableText(GetInventoryItemLink("player", slot))) end
end

-- The icons for a search (folded): spells and items by name, then the game's icons whose file
-- name holds it (those it gives as names; the others are file IDs, no name to search).
function ns.IconsFor(query)
	if not query or query == "" then return ns.AllIcons() end
	local out, seen = {}, {}
	SpellIcons(query, out, seen)
	ItemIcons(query, out, seen)
	for _, each in ipairs(NamedIcons()) do
		local icon = each[1]
		if not seen[icon] and each[2]:find(query, 1, true) then
			seen[icon] = true
			out[#out + 1] = icon
		end
	end
	return out
end

-- what EditMacro / CreateMacro take: a file ID, or a name without the folder
function ns.IconForSaving(icon)
	if type(icon) == "string" then return (icon:gsub("^[Ii][Nn][Tt][Ee][Rr][Ff][Aa][Cc][Ee]\\[Ii][Cc][Oo][Nn][Ss]\\", "")) end
	return icon
end


--[[ Taking the game's window over ]]--

local passthrough = false -- the game's window was asked for (Game window): left alone until it closes
local pending = false

local function Take(frame)
	if pending or passthrough or not (ns.db and ns.db.enabled) then return end
	pending = true
	frame:SetAlpha(0) -- (hidden the next frame: the panel manager is busy showing it now)
	C_Timer.After(0, function()
		pending = false
		if frame:IsShown() and HideUIPanel then pcall(HideUIPanel, frame) end
		frame:SetAlpha(1)
		ns:Open()
	end)
end

local function Hook()
	local frame = _G.MacroFrame
	if not F.IsFrame(frame) then return end
	frame:HookScript("OnShow", function(self) F.Call(Take, self) end)
	frame:HookScript("OnHide", function() passthrough = false end)
end

-- The game's window as it is, until it closes.
function ns.OpenGameWindow()
	passthrough = true
	if ns.IsShown and ns.IsShown() then ns:Close() end
	if ShowMacroFrame then
		ShowMacroFrame()
	end
	local frame = _G.MacroFrame
	if not (F.IsFrame(frame) and frame:IsShown()) then passthrough = false end
end

ns:On("Loaded", function()
	F.SkinKit.WhenLoaded("Blizzard_MacroUI", Hook)
end)


--[[ The command ]]--

-- (ns:Open, ns:Close, ns:Toggle and ns.IsShown are the window's: Window.lua)

ns:RegisterCommand("macros", function(rest)
	rest = (rest or ""):lower():match("^%s*(.-)%s*$")
	if rest == "game" or rest == "jogo" then
		ns.OpenGameWindow()
	else
		ns:Toggle()
	end
end, function() return L.MAC_CMD end)
