--[[
	ForeverUI - Hub: the strings more than one file reads. Each file keeps its own strings with
	F.AddStrings (they all go to F.L, and ns.L is F.L).
--]]

local _, F = ...

F.AddStrings({
	-- bags
	BANK = "Bank",
	TOTAL = "Total",
	-- options
	MODULE_BAGS = "Bags",
	MODULE_MOVER = "Frame mover",
	MODULE_ERRORS = "Error catcher",
	BOE = "BoE",
	-- graphics and camera
	CV_MANAGED = "managed by ForeverUI",
	CV_MISSING = "|cffff6060Not available in this client.|r",
	-- merchant
	OPT_RESTOCK = "Restock items automatically at merchants",
	JUNK_HINT = "Alt+click an item in the bags to mark it as junk (or to keep a gray item).",
	RESTOCK_HELP = "Edit the list in its window (|cffffd200/foui restock|r), or type |cffffd200/foui restock|r, Shift+click the item and add the amount (e.g. 200). Amount 0 removes it.",
	-- progress
	XP_HINT = "Drag to move · Right-click to restart the counting",
	-- performance
	PERF_HINT = "Drag to move · Right-click: reset average and lowest · Shift-click: free unused memory",
	-- chat
	CHAT_COPY = "Copy chat",
	CHAT_HISTORY_END = "— earlier messages —",
	CHAT_ABBR_SAY = "S",
	CHAT_ABBR_YELL = "Y",
	CHAT_ABBR_PARTY = "P",
	CHAT_ABBR_RAID = "R",
	CHAT_ABBR_GUILD = "G",
	CHAT_ABBR_INSTANCE = "I",
	-- automation
	SECTION_SPARKLES = "Object glow",
	OPT_SPARKLE_QUEST = "Sparkle on quest items",
	OPT_QUEST_MOBS = "Beacon on creatures a quest still needs",
	OPT_QUEST_MOBS_TIP = "On every nameplate on the screen at once: creatures with an objective of your quests not yet done. Needs nameplates on (V key). Dim when someone else tagged the creature.",
	SEC_DISENCHANT = "Disenchanting",
	SEC_REMINDERS = "Reminders",
	GEN_COMMANDS = "|cffffd200/foui|r lists the commands: |cffffd200/foui bank|r (the bank anywhere), |cffffd200/foui errors|r, |cffffd200/foui junk|r, |cffffd200/foui gold|r, |cffffd200/foui perf|r, |cffffd200/foui glow|r (object glow) and |cffffd200/foui reset|r.",
	OPT_SPARKLE_QUEST_TIP = "The game's own sparkle, switched on again after graphics presets. Switching it off takes effect after restarting the game.",
}, {
	BANK = "Banco",
	TOTAL = "Total",
	MODULE_BAGS = "Bolsas",
	MODULE_MOVER = "Mover janelas",
	MODULE_ERRORS = "Capturador de erros",
	BOE = "BoE",
	CV_MANAGED = "gerenciado pelo ForeverUI",
	CV_MISSING = "|cffff6060Não existe neste cliente.|r",
	OPT_RESTOCK = "Reabastecer itens automaticamente nos mercadores",
	JUNK_HINT = "Alt+clique num item das bolsas para marcá-lo como lixo (ou para guardar um item cinza).",
	RESTOCK_HELP = "Edite a lista na janela dela (|cffffd200/foui restock|r), ou digite |cffffd200/foui restock|r, Shift+clique no item e coloque a quantidade (ex.: 200). Quantidade 0 remove.",
	XP_HINT = "Arraste para mover · Clique direito para recomeçar a contagem",
	PERF_HINT = "Arraste para mover · Clique direito: zerar média e mínimo · Shift+clique: liberar memória sem uso",
	CHAT_COPY = "Copiar chat",
	CHAT_HISTORY_END = "— mensagens anteriores —",
	CHAT_ABBR_SAY = "D",
	CHAT_ABBR_YELL = "Gt",
	CHAT_ABBR_PARTY = "Gr",
	CHAT_ABBR_RAID = "R",
	CHAT_ABBR_GUILD = "Gu",
	CHAT_ABBR_INSTANCE = "I",
	SECTION_SPARKLES = "Brilho dos objetos",
	OPT_SPARKLE_QUEST = "Brilho nos itens de missão",
	OPT_QUEST_MOBS = "Farol nas criaturas que uma missão ainda precisa",
	OPT_QUEST_MOBS_TIP = "Em todas as placas de nome da tela ao mesmo tempo: criaturas com um objetivo das suas missões ainda não concluído. Precisa das placas de nome ligadas (tecla V). Mais fraco quando outro jogador marcou a criatura.",
	SEC_DISENCHANT = "Desencantar",
	SEC_REMINDERS = "Lembretes",
	GEN_COMMANDS = "|cffffd200/foui|r lista os comandos: |cffffd200/foui bank|r (o banco em qualquer lugar), |cffffd200/foui errors|r, |cffffd200/foui junk|r, |cffffd200/foui gold|r, |cffffd200/foui perf|r, |cffffd200/foui glow|r (brilho dos objetos) e |cffffd200/foui reset|r.",
	OPT_SPARKLE_QUEST_TIP = "O brilho do próprio jogo, ligado de novo depois dos presets gráficos. Desligar só vale depois de reiniciar o jogo.",
})
