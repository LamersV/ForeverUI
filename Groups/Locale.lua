--[[
	ForeverUI - Groups: the strings more than one file reads. Each file keeps its own strings with
	F.AddStrings (they all go to F.L, and ns.L is F.L).
--]]

local _, F = ...

F.AddStrings({
	-- general
	UNREAD_WHISPERS = "%d new whisper(s) in the log",
	FINDER_COMBAT = "The group finder could not be loaded in combat. Try again after the fight.",
	-- list
	LEVEL_ABBR = "Lvl",
	INVITE = "Invite",
	-- whispers
	WHISPERS = "Whispers",
	-- settings
	SET_UNREAD = "Show unread whispers on the minimap button",
}, {
	UNREAD_WHISPERS = "%d sussurro(s) novo(s) no registro",
	FINDER_COMBAT = "O localizador de grupos não pôde ser carregado em combate. Tente de novo depois da luta.",
	LEVEL_ABBR = "Nv",
	INVITE = "Convidar",
	WHISPERS = "Sussurros",
	SET_UNREAD = "Mostrar sussurros não lidos no botão do minimapa",
})

BINDING_NAME_FOREVERGROUPS_TOGGLE = GetLocale() == "ptBR" and "Abrir ou fechar o procurar grupo" or "Open or close the group finder"
