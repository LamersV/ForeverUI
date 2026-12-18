--[[
	Options of the Hub part (bags, merchant, character, chat, tooltips, screen and glow,
	windows, professions, graphics and camera), declared for the options window
	(Settings/Registry.lua explains the rows; Settings/Panel.lua draws them).

	Every option of the old pages is here, with the same saved key and the same effect.
--]]

local _, F = ...
local ns = F.Hub
local L = ns.L

F.AddStrings({
	-- mover
	MOVER_HINT = "Drag to move · Ctrl+Wheel to scale · Shift+Right-click to reset",
	-- options
	MODULE_BAGS_DESC = "Combined inventory and bank windows, search, sorting and items of other characters.",
	MODULE_MOVER_DESC = "Move and scale Blizzard windows.",
	MODULE_ERRORS_DESC = "Collects Lua errors silently and shows them in a window.",
	OPT_BAG_COLUMNS = "Inventory columns",
	OPT_BANK_COLUMNS = "Bank columns",
	OPT_ITEM_SCALE = "Window scale",
	OPT_SPACING = "Item spacing",
	OPT_REVERSE = "Reverse bag order",
	OPT_QUALITY = "Quality borders",
	OPT_JUNK = "Highlight junk",
	OPT_QUEST = "Highlight quest items",
	OPT_TIPCOUNTS = "Item counts of all characters in tooltips",
	OPT_SPLIT_BAGS = "Group bags by type",
	OPT_UNUSABLE = "Unusable items in red",
	OPT_NEW_GLOW = "Glow on new items",
	OPT_ITEM_LEVEL = "Item level on gear",
	OPT_BOE = "Mark BoE items (bind when equipped)",
	OPT_LOW_SPACE = "Warn when free slots reach",
	OPT_UPGRADE = "Upgrade % over equipped gear",
	OPT_UPGRADE_DESC = "Shows on gear in your bags how much better (green) or worse (red) it is than what you wear in the same slot. Also shown in the item tooltip, with the talent tree it follows. The enchant of what you wear counts: you lose it in the swap.",
	OPT_UPGRADE_ONLY = "Show only upgrades",
	OPT_UPGRADE_MODE = "Compare by",
	OPT_UPGRADE_STATS = "Class and talent stats (estimate)",
	OPT_UPGRADE_LEVEL = "Item level",
	OPT_TIP_ITEM_LEVEL = "Item level on gear tooltips",
	OPT_TIP_ITEM_LEVEL_TIP = "Every item has a level; on gear it tells how strong the piece is. Not shown on bags, shirts, tabards and ammo, where it means nothing.",
	OPT_COLOR_BAGS = "Color profession bag slots",
	OPT_MOVER_SAVE = "Remember positions",
	OPT_MOVER_SAVE_OFF = "Until closed",
	OPT_MOVER_SAVE_SESSION = "Until logout",
	OPT_MOVER_SAVE_ALWAYS = "Always",
	OPT_MOVER_MODIFIER = "Modifier to drag",
	OPT_MOVER_SCALING = "Ctrl + mouse wheel scales windows",
	OPT_MOVER_HOLD = "Open windows stay put",
	OPT_MOVER_HOLD_TIP = "The game pushes an open window aside (or shrinks it) when another one opens, and puts it back when that one closes. With this on, a window stays where and how big it opened until you close it.",
	OPT_MOVER_RESET = "Reset all positions",
	MOD_NONE = "None",
	OPT_ERR_CHAT = "Announce new errors in chat",
	OPT_ERR_SOUND = "Play a sound on new errors",
	OPT_ERR_POPUP = "Open the error window automatically",
	OPT_ERR_SUPPRESS = "Hide Blizzard's \"AddOn blocked\" popups (they are logged instead)",
	OPT_ERR_OPEN = "Open error window",
	-- graphics and camera
	GRAPHICS_DESC = "Only values you change here are managed. They are applied at every login and again when the game's graphics presets overwrite them.",
	CV_DEFAULT = "Default",
	CV_DEFAULT_TIP = "Stop managing this value and restore the game default.",
	CV_CLAMPED = "|cffff9040The game limited it to %s.|r",
	CV_COMBAT = "Applied after combat.",
	-- graphics: sections, captions and performance values
	CAMERA_DESC = "Only values you change here are managed. They are applied again at every login.",
	CV_APPLY_SUGGESTED = "Apply suggested values",
	CV_APPLY_SUGGESTED_TIP = "Sets every value of this section that has a suggestion (shown in blue under it). The frame limit depends on your monitor and is left alone.",
	CV_SUGGESTED = "Suggested: %s",
	CV_COST_CPU = "CPU",
	CV_COST_GPU = "GPU",
	CV_COST_BOTH = "CPU + GPU",
	-- merchant
	SECTION_MERCHANT = "Merchant",
	OPT_SELL_JUNK = "\"Sell junk\" button in the bags",
	LOCK_HINT = "Alt+right-click an item in the bags to lock it: never sold as junk nor marked to disenchant (a padlock shows on it).",
	RESTOCK_OPEN = "Edit the restock list",
	-- equipment
	SECTION_EQUIPMENT = "Equipment",
	OPT_DURABILITY_SHOW = "Durability on the character window",
	OPT_DURABILITY_WARN = "Warn when an item's durability is low",
	OPT_DURABILITY_THRESHOLD = "Warn at",
	OPT_REPAIR_COST = "Repair cost, also away from a merchant",
	OPT_REPAIR_COST_TIP = "Of each damaged item in its tooltip, of everything in the tooltip of the bags' money and in the low durability warning. A merchant's reputation discount is not counted.",
	OPT_TIP_QUEST_ITEM = "Quests that ask for the item",
	OPT_TIP_QUEST_ITEM_TIP = "Under the tooltip of an item a quest in your log asks for: the quest and the progress (3/8), in green once done.",
	OPT_CHAT_COMPACT_LOOT = "Compact loot lines",
	OPT_CHAT_COMPACT_LOOT_TIP = "\"You receive loot: [Linen Cloth]x3.\" becomes \"+ [Linen Cloth] x3\", and the same for money and for what the group loots.",
	-- progress
	OPT_XP_SHOW = "Experience line (XP per hour, time to level)",
	OPT_XP_RESET_POSITION = "Reset experience line position",
	-- performance
	SECTION_PERFORMANCE = "Performance",
	OPT_PERF_SHOW = "Performance line (always visible)",
	OPT_PERF_FPS = "Frames per second",
	OPT_PERF_LATENCY = "Latency",
	OPT_PERF_MEMORY = "Interface memory",
	OPT_PERF_CLOCK = "Clock",
	OPT_PERF_RESET_POSITION = "Reset performance line position",
	-- action bars
	SECTION_ACTIONBARS = "Action bars",
	OPT_MANA_COST = "Mana cost on the action buttons (blue)",
	OPT_MANA_COST_DESC = "Also for macros, following the spell the macro would cast now.",
	OPT_ATTACK_FLASH = "Auto-attack flash on Attack, Shoot and Auto Shot macros",
	OPT_ATTACK_FLASH_DESC = "A macro showing Attack (#showtooltip Attack), Shoot (wand, bow, gun), Throw or Auto Shot blinks red like the spell's own button while it repeats. The game only does it for the spell itself.",
	-- professions
	OPT_PROF_SHOPPING = "Shopping list",
	OPT_PROF_GUIDE = "Suggestions to level the skill",
	OPT_PROF_TOOLTIP = "Recipes that use a material, in its tooltip",
	OPT_PROF_SKINNING = "Skinning skill needed, in beast tooltips",
	OPT_PROF_RESET_POSITION = "Reset shopping list position",
	PROF_NOTE = "Recipes are read when the profession window is opened: open each profession once.",
	-- gold
	OPT_GOLD_SHOW = "Gold of the session and of the day in the money tooltip",
	GOLD_HINT = "Hover the gold at the bottom of the bags, or type /foui gold.",
	-- tooltips
	SECTION_TOOLTIPS = "Tooltips",
	OPT_TIP_IDS = "Item and spell IDs",
	OPT_TIP_UNIT_PRICE = "Sell price of the whole stack and of each unit",
	OPT_TIP_TARGET = "Target of the unit under the mouse",
	OPT_TIP_ANCHOR = "Where tooltips appear",
	OPT_TIP_ANCHOR_TIP = "Fixed: in the game's corner, as usual. Next to the mouse: they follow the cursor (the world, unit frames, panels, chat links, the map). Tooltips of a button stay beside that button.",
	TIP_ANCHOR_DEFAULT = "Fixed (like the game)",
	TIP_ANCHOR_CURSOR = "Next to the mouse",
	-- chat
	OPT_CHAT_COPY = "Copy button on chat windows",
	OPT_CHAT_URLS = "Web addresses in chat become links to copy",
	OPT_CHAT_TOOLTIPS = "Tooltip when the mouse is over a link",
	OPT_CHAT_ITEMINFO = "Icon, item level and upgrade next to item links",
	OPT_CHAT_SHORT = "Short channel names ([T], [G], [P])",
	OPT_CHAT_PLAYERINFO = "Class icon and level before the name of who speaks",
	OPT_CHAT_HIGHLIGHT = "Highlight your name and the words below",
	OPT_CHAT_KEYWORDS = "Words (separated by commas):",
	OPT_CHAT_SOUND = "Play a sound when something is highlighted",
	OPT_CHAT_HISTORY = "Keep the chat and what you typed after /reload and login",
	OPT_CHAT_ARROWS = "Arrow keys bring back what you typed (no Alt)",
	OPT_CHAT_INVITE = "Alt+click on a name invites to the group",
	OPT_CHAT_BUTTONS = "Hide the buttons beside the chat",
	OPT_CHAT_BAR = "Channel bar (click: a tab with only that channel)",
	OPT_CHAT_BAR_TIP = "A click on a letter opens a chat tab with only that channel.",
	OPT_CHAT_FILTER = "Tab button on the chat (a tab for only one channel)",
	OPT_CHAT_SKIN = "Chat look: dark strips with a thin golden border",
	OPT_CHAT_SKIN_TIP = "Tabs on one strip split by thin lines, the windows and the edit box in the same box; the edit box border takes the color of the channel being typed to.",
	OPT_CHAT_TERMS = "WoW terms become links with their meaning (LFM, LoS, RFC...)",
	OPT_CHAT_TERMS_TIP = "Mouse over shows the meaning; a click keeps it open. Dungeon names come from the game.",
	-- disenchanting
	OPT_TIP_DISENCHANT = "Disenchant results in the item tooltip",
	OPT_TIP_DISENCHANT_MOD = "Show disenchanting",
	MOD_ALWAYS = "Always",
	OPT_DE_MARK = "Icon on gear worth disenchanting",
	OPT_DE_MARK_TIP = "In the bags, on gear you can disenchant that is not an upgrade.",
	OPT_DE_MARK_ALWAYS = "...also without Enchanting",
	-- merchant: automatic
	OPT_AUTO_SELL = "Sell junk automatically at merchants",
	OPT_AUTO_REPAIR = "Repair automatically at merchants",
	OPT_GUILD_REPAIR = "Use guild funds first, when allowed",
	OPT_KNOWN_GRAY = "Grey out what you already know",
	OPT_KNOWN_GRAY_TIP = "In the vendor window, recipes, books and anything else this character already knows (\"Already known\") show with a grey icon and name.",
	MERCHANT_SHIFT_HINT = "Hold Shift while opening the merchant to skip selling, repairing and restocking.",
	-- automation
	SECTION_QUEST_GLOW = "Quest beacon",
	OPT_QUEST_STYLE = "Look",
	OPT_QUEST_STYLE_TIP = "Nameplate icon: a small quest icon right of the nameplate's level, with the progress. Beacon: the light on the body, the mark above the name and the beam (the color, size, intensity and beam options are for it). Objects keep their glow either way.",
	OPT_QUEST_STYLE_ICON = "Nameplate icon",
	OPT_QUEST_STYLE_BEACON = "Beacon of light",
	OPT_QUEST_PROGRESS = "Progress beside the quest mark (3/8)",
	OPT_QUEST_HALO = "Soft light around a quest creature's nameplate",
	OPT_QUEST_HALO_TIP = "Icon style: a soft glow in the quest colour around the plate of a creature a quest needs (with ForeverUI's nameplates).",
	OPT_QUEST_HALO_ALPHA = "Light strength",
	OPT_QUEST_BEAM = "Beam of light rising from the mark (seen from afar)",
	OPT_QUEST_COLOR = "Beacon color",
	OPT_QUEST_SCALE = "Beacon size",
	OPT_QUEST_INTENSITY = "Light intensity",
	GLOW_COLOR_GOLD = "Gold",
	GLOW_COLOR_GREEN = "Green",
	GLOW_COLOR_BLUE = "Blue",
	GLOW_COLOR_PURPLE = "Purple",
	GLOW_COLOR_RED = "Red",
	QUEST_GLOW_HINT = "The light rides the nameplate: an aura on the body and the mark above the name. Type /foui glow quest with a target to see what its tooltip says.",
	OPT_QUEST_LEVELS = "Quest level before the name (tracker and quest log)",
	OPT_READY_XP = "XP of the quests ready to hand in",
	OPT_BEST_REWARD = "Mark the best quest reward",
	OPT_MAIL_RECIPIENTS = "Recipient list",
	OPT_OPEN_BOXES = "Button to open boxes, clams and sacks",
	OPT_AMMO = "Ammo and soul shards in the footer",
	OPT_SLOT_LEVELS = "Item level on the character and inspect slots",
	OPT_AVG_ITEM_LEVEL = "Average item level in the character and inspect windows",
	OPT_BUFF_REMINDERS = "Remind me of my missing or ending class buffs",
	OPT_PET_REMINDERS = "Remind me to call, revive or feed my pet",
	REMINDERS_HINT = "Reminders show above the middle of the screen, only out of combat. A click casts; Shift+drag moves them.",
	PAGE_BAGS = "Bags and bank",
	PAGE_MERCHANT = "Merchant, loot and mail",
	PAGE_CHARACTER = "Character and quests",
	PAGE_CHAT = "Chat",
	PAGE_TOOLTIPS = "Tooltips",
	PAGE_WINDOWS = "Windows and errors",
	PAGE_PROFESSIONS = "Professions",
	PAGE_GRAPHICS = "Graphics",
	PAGE_CAMERA = "Camera and gameplay",
	SEC_LOOK = "Look",
	SEC_MARKS = "Item marks",
	SEC_COMPARE = "Compared with what you wear",
	SEC_EXTRAS = "Extras",
	SEC_LOOT = "Loot and automation",
	SEC_MAIL = "Mail",
	SEC_XP = "Experience",
	SEC_QUESTS = "Quests",
	SEC_CHAT_READ = "Reading and links",
	SEC_CHAT_HIGHLIGHT = "Highlight",
	SEC_CHAT_COMFORT = "Conveniences",
	SEC_CHAT_LOOK = "Look",
	ENABLE_BAGS = "Use ForeverUI's bags",
	ENABLE_MOVER = "Move the Blizzard windows",
	ENABLE_DISENCHANT = "Help with disenchanting (bag icon and tooltip lines)",
	ENABLE_ERRORS = "Catch Lua errors",
	ENABLE_SPARKLES = "Light up objects and quest items",
	TIP_ELSEWHERE = "Other tooltip lines live with their subject: item counts and disenchanting under Bags and bank, recipes and Skinning under Professions.",
	OPT_HIDE_ERRORS_TIP = "The ones that matter stay: bags full, item limit and the like.",
	OPT_OPEN_BOXES_TIP = "In the bag footer. Opens one per click.",
	OPT_AMMO_TIP = "Only with a bow, gun or crossbow equipped (ammo) and on warlocks (shards).",
	OPT_AMMO_WARN = "Warn when ammo or soul shards run low",
	OPT_BEST_REWARD_TIP = "The most valuable at a vendor and the biggest upgrade, on the reward buttons and in the chat.",
	OPT_MAIL_RECIPIENTS_TIP = "Your characters on this realm and the latest recipients, beside the recipient box. The last one is filled in.",
	OPT_READY_XP_TIP = "On the experience line: how much you would gain handing in the quests already done.",
	OPT_PROF_SHOPPING_TIP = "Its own window, a button at merchants and \"Add to list\" on recipes.",
	OPT_PROF_GUIDE_TIP = "Beside the profession window.",
	OPT_FASTER_LOOT = "Faster loot (with auto loot on)",
	OPT_LOOT_LIMIT = "Warn when a loot stack goes over the item's limit",
	OPT_AUTO_RES = "Accept resurrections (not from someone in combat)",
	OPT_HIDE_ERRORS = "Hide red error messages",
}, {
	MOVER_HINT = "Arraste para mover · Ctrl+Roda para escala · Shift+Clique direito para restaurar",
	MODULE_BAGS_DESC = "Inventário e banco unificados, busca, organização e itens de outros personagens.",
	MODULE_MOVER_DESC = "Mova e redimensione as janelas da Blizzard.",
	MODULE_ERRORS_DESC = "Coleta erros de Lua em silêncio e os mostra numa janela.",
	OPT_BAG_COLUMNS = "Colunas do inventário",
	OPT_BANK_COLUMNS = "Colunas do banco",
	OPT_ITEM_SCALE = "Escala da janela",
	OPT_SPACING = "Espaço entre itens",
	OPT_REVERSE = "Inverter ordem das bolsas",
	OPT_QUALITY = "Bordas de qualidade",
	OPT_JUNK = "Destacar itens de lixo",
	OPT_QUEST = "Destacar itens de missão",
	OPT_TIPCOUNTS = "Quantidade dos itens em todos os personagens nas dicas",
	OPT_SPLIT_BAGS = "Separar bolsas por tipo",
	OPT_UNUSABLE = "Itens inutilizáveis em vermelho",
	OPT_NEW_GLOW = "Brilho em itens novos",
	OPT_ITEM_LEVEL = "Nível do item nos equipamentos",
	OPT_BOE = "Marcar itens BoE (vincula ao equipar)",
	OPT_LOW_SPACE = "Alerta quando os espaços livres chegarem a",
	OPT_UPGRADE = "% de melhoria sobre o equipado",
	OPT_UPGRADE_DESC = "Mostra nos equipamentos das bolsas o quanto são melhores (verde) ou piores (vermelho) que o que você usa no mesmo espaço. Também aparece na dica do item, com a árvore de talentos usada. O encantamento do que você usa conta: ele se perde na troca.",
	OPT_UPGRADE_ONLY = "Mostrar só melhorias",
	OPT_UPGRADE_MODE = "Comparar por",
	OPT_UPGRADE_STATS = "Atributos da classe e dos talentos (estimativa)",
	OPT_UPGRADE_LEVEL = "Nível do item",
	OPT_TIP_ITEM_LEVEL = "Nível do item na dica dos equipamentos",
	OPT_TIP_ITEM_LEVEL_TIP = "Todo item tem um nível; nos equipamentos ele diz o quanto a peça é forte. Não aparece em bolsas, camisas, tabardos e munição, onde não significa nada.",
	OPT_COLOR_BAGS = "Colorir espaços das bolsas de profissão",
	OPT_MOVER_SAVE = "Lembrar posições",
	OPT_MOVER_SAVE_OFF = "Até fechar",
	OPT_MOVER_SAVE_SESSION = "Até sair do jogo",
	OPT_MOVER_SAVE_ALWAYS = "Sempre",
	OPT_MOVER_MODIFIER = "Tecla para arrastar",
	OPT_MOVER_SCALING = "Ctrl + roda do mouse muda a escala",
	OPT_MOVER_HOLD = "Janelas abertas ficam onde estão",
	OPT_MOVER_HOLD_TIP = "O jogo empurra uma janela aberta para o lado (ou a encolhe) quando outra abre, e a devolve quando essa fecha. Ligado, a janela fica onde e do tamanho que abriu até você fechá-la.",
	OPT_MOVER_RESET = "Restaurar todas as posições",
	MOD_NONE = "Nenhuma",
	OPT_ERR_CHAT = "Avisar novos erros no chat",
	OPT_ERR_SOUND = "Tocar um som em novos erros",
	OPT_ERR_POPUP = "Abrir a janela de erros automaticamente",
	OPT_ERR_SUPPRESS = "Ocultar os avisos \"AddOn bloqueado\" da Blizzard (são registrados)",
	OPT_ERR_OPEN = "Abrir janela de erros",
	GRAPHICS_DESC = "Só os valores que você mudar aqui são gerenciados. Eles são aplicados a cada login e de novo quando as predefinições gráficas do jogo os alteram.",
	CV_DEFAULT = "Padrão",
	CV_DEFAULT_TIP = "Para de gerenciar este valor e volta ao padrão do jogo.",
	CV_CLAMPED = "|cffff9040O jogo limitou a %s.|r",
	CV_COMBAT = "Será aplicado depois do combate.",
	CAMERA_DESC = "Só os valores que você mudar aqui são gerenciados. Eles são aplicados de novo a cada login.",
	CV_APPLY_SUGGESTED = "Aplicar valores sugeridos",
	CV_APPLY_SUGGESTED_TIP = "Ajusta todos os valores desta seção que têm sugestão (em azul, abaixo de cada um). O limite de FPS depende do seu monitor e não é alterado.",
	CV_SUGGESTED = "Sugerido: %s",
	CV_COST_CPU = "CPU",
	CV_COST_GPU = "GPU",
	CV_COST_BOTH = "CPU + GPU",
	SECTION_MERCHANT = "Mercador",
	OPT_SELL_JUNK = "Botão \"Vender lixo\" nas bolsas",
	LOCK_HINT = "Alt+clique direito num item das bolsas para travá-lo: nunca é vendido como lixo nem marcado para desencantar (um cadeado aparece nele).",
	RESTOCK_OPEN = "Editar a lista de reabastecimento",
	SECTION_EQUIPMENT = "Equipamento",
	OPT_DURABILITY_SHOW = "Durabilidade na janela do personagem",
	OPT_DURABILITY_WARN = "Avisar quando a durabilidade de um item estiver baixa",
	OPT_DURABILITY_THRESHOLD = "Avisar em",
	OPT_REPAIR_COST = "Custo de reparo, também longe do mercador",
	OPT_REPAIR_COST_TIP = "De cada item danificado na dica dele, de tudo na dica do ouro das bolsas e no aviso de durabilidade baixa. O desconto de reputação do mercador não entra na conta.",
	OPT_TIP_QUEST_ITEM = "Missões que pedem o item",
	OPT_TIP_QUEST_ITEM_TIP = "Na dica de um item que uma missão do seu registro pede: a missão e o progresso (3/8), em verde quando concluído.",
	OPT_CHAT_COMPACT_LOOT = "Linhas de saque compactas",
	OPT_CHAT_COMPACT_LOOT_TIP = "\"Você recebe saque: [Tecido de Linho]x3.\" vira \"+ [Tecido de Linho] x3\", e o mesmo para dinheiro e para o que o grupo saqueia.",
	OPT_XP_SHOW = "Linha de experiência (XP por hora, tempo até o nível)",
	OPT_XP_RESET_POSITION = "Restaurar posição da linha de XP",
	SECTION_PERFORMANCE = "Desempenho",
	OPT_PERF_SHOW = "Linha de desempenho (sempre visível)",
	OPT_PERF_FPS = "Quadros por segundo (FPS)",
	OPT_PERF_LATENCY = "Latência",
	OPT_PERF_MEMORY = "Memória da interface",
	OPT_PERF_CLOCK = "Relógio",
	OPT_PERF_RESET_POSITION = "Restaurar posição da linha de desempenho",
	SECTION_ACTIONBARS = "Barras de ações",
	OPT_MANA_COST = "Custo de mana nos botões de ação (azul)",
	OPT_MANA_COST_DESC = "Também em macros, seguindo a magia que a macro lançaria agora.",
	OPT_ATTACK_FLASH = "Piscar o ataque automático nas macros (Ataque, Atirar, Tiro automático)",
	OPT_ATTACK_FLASH_DESC = "Uma macro que mostra o Ataque (#showtooltip Ataque), Atirar (varinha, arco, arma de fogo), Arremessar ou Tiro automático pisca em vermelho como o botão da própria habilidade enquanto ela se repete. O jogo só faz isso na habilidade.",
	OPT_PROF_SHOPPING = "Lista de compras",
	OPT_PROF_GUIDE = "Sugestões para subir a perícia",
	OPT_PROF_TOOLTIP = "Receitas que usam um material, na dica dele",
	OPT_PROF_SKINNING = "Perícia de Esfolamento necessária, na dica das feras",
	OPT_PROF_RESET_POSITION = "Restaurar posição da lista de compras",
	PROF_NOTE = "As receitas são lidas ao abrir a janela da profissão: abra cada profissão uma vez.",
	OPT_GOLD_SHOW = "Ouro da sessão e do dia na dica do ouro",
	GOLD_HINT = "Passe o mouse no ouro do rodapé das bolsas, ou digite /foui gold.",
	SECTION_TOOLTIPS = "Dicas",
	OPT_TIP_IDS = "ID do item e do feitiço",
	OPT_TIP_UNIT_PRICE = "Preço de venda da pilha inteira e de cada unidade",
	OPT_TIP_TARGET = "Alvo da unidade sob o mouse",
	OPT_TIP_ANCHOR = "Onde as dicas aparecem",
	OPT_TIP_ANCHOR_TIP = "Fixas: no canto do jogo, como sempre. Junto ao mouse: seguem o cursor (no mundo, nos quadros de unidade, nos painéis, nos links do chat, no mapa). A dica de um botão continua ao lado dele.",
	TIP_ANCHOR_DEFAULT = "Fixas (como o jogo)",
	TIP_ANCHOR_CURSOR = "Junto ao mouse",
	OPT_CHAT_COPY = "Botão de copiar nas janelas de chat",
	OPT_CHAT_URLS = "Endereços da web no chat viram links para copiar",
	OPT_CHAT_TOOLTIPS = "Dica ao passar o mouse em links",
	OPT_CHAT_ITEMINFO = "Ícone, nível e melhoria ao lado dos links de itens",
	OPT_CHAT_SHORT = "Canais abreviados ([C], [Gu], [Gr])",
	OPT_CHAT_PLAYERINFO = "Ícone da classe e nível antes do nome de quem fala",
	OPT_CHAT_HIGHLIGHT = "Destacar seu nome e as palavras abaixo",
	OPT_CHAT_KEYWORDS = "Palavras (separadas por vírgula):",
	OPT_CHAT_SOUND = "Tocar um som quando algo for destacado",
	OPT_CHAT_HISTORY = "Guardar o chat e o que você digitou entre /reload e logins",
	OPT_CHAT_ARROWS = "Setas trazem de volta o que você digitou (sem Alt)",
	OPT_CHAT_INVITE = "Alt+clique no nome convida para o grupo",
	OPT_CHAT_BUTTONS = "Esconder os botões ao lado do chat",
	OPT_CHAT_BAR = "Barra de canais (clique: uma aba só daquele canal)",
	OPT_CHAT_BAR_TIP = "Um clique numa letra abre uma aba do chat só com aquele canal.",
	OPT_CHAT_FILTER = "Botão de abas no chat (uma aba só de um canal)",
	OPT_CHAT_SKIN = "Visual do chat: faixas escuras com borda dourada fina",
	OPT_CHAT_SKIN_TIP = "Abas numa faixa só, separadas por linhas finas, e as janelas e a caixa de digitar na mesma caixa; a borda da caixa de digitar fica da cor do canal em que você vai falar.",
	OPT_CHAT_TERMS = "Termos do WoW viram links com o significado (LFM, LoS, RFC...)",
	OPT_CHAT_TERMS_TIP = "Passar o mouse mostra o significado; clicar deixa aberto. Os nomes das masmorras vêm do jogo.",
	OPT_TIP_DISENCHANT = "Resultados de desencantar na dica do item",
	OPT_TIP_DISENCHANT_MOD = "Mostrar desencantamento",
	MOD_ALWAYS = "Sempre",
	OPT_DE_MARK = "Ícone em equipamentos para desencantar",
	OPT_DE_MARK_TIP = "Nas bolsas, nos equipamentos que você pode desencantar e que não são melhoria.",
	OPT_DE_MARK_ALWAYS = "...mesmo sem Encantamento",
	OPT_AUTO_SELL = "Vender lixo automaticamente nos mercadores",
	OPT_AUTO_REPAIR = "Reparar automaticamente nos mercadores",
	OPT_GUILD_REPAIR = "Usar primeiro os fundos da guilda, quando permitido",
	OPT_KNOWN_GRAY = "Deixar em cinza o que você já conhece",
	OPT_KNOWN_GRAY_TIP = "Na janela do vendedor, receitas, livros e tudo o que este personagem já conhece (\"Já conhecido\") aparecem com o ícone e o nome em cinza.",
	MERCHANT_SHIFT_HINT = "Segure Shift ao abrir o mercador para não vender, reparar nem reabastecer.",
	SECTION_QUEST_GLOW = "Farol de missão",
	OPT_QUEST_STYLE = "Visual",
	OPT_QUEST_STYLE_TIP = "Ícone na placa: um pequeno ícone de missão à direita do nível da placa de nome, com o progresso. Farol: a luz no corpo, a marca acima do nome e o feixe (as opções de cor, tamanho, intensidade e feixe são dele). Os objetos continuam com o brilho nos dois casos.",
	OPT_QUEST_STYLE_ICON = "Ícone na placa",
	OPT_QUEST_STYLE_BEACON = "Farol de luz",
	OPT_QUEST_PROGRESS = "Progresso ao lado da marca de missão (3/8)",
	OPT_QUEST_HALO = "Brilho suave em volta da placa de criatura de missão",
	OPT_QUEST_HALO_TIP = "Estilo ícone: um brilho suave na cor da missão em volta da placa de uma criatura que uma missão precisa (com as placas do ForeverUI).",
	OPT_QUEST_HALO_ALPHA = "Força do brilho",
	OPT_QUEST_BEAM = "Feixe de luz subindo da marca (visto de longe)",
	OPT_QUEST_COLOR = "Cor do farol",
	OPT_QUEST_SCALE = "Tamanho do farol",
	OPT_QUEST_INTENSITY = "Intensidade da luz",
	GLOW_COLOR_GOLD = "Dourado",
	GLOW_COLOR_GREEN = "Verde",
	GLOW_COLOR_BLUE = "Azul",
	GLOW_COLOR_PURPLE = "Roxo",
	GLOW_COLOR_RED = "Vermelho",
	QUEST_GLOW_HINT = "A luz acompanha a placa de nome: uma aura no corpo e a marca acima do nome. Digite /foui glow quest com um alvo para ver o que a dica dele diz.",
	OPT_QUEST_LEVELS = "Nível da missão antes do nome (rastreador e registro)",
	OPT_READY_XP = "XP das missões prontas",
	OPT_BEST_REWARD = "Marcar a melhor recompensa",
	OPT_MAIL_RECIPIENTS = "Lista de destinatários",
	OPT_OPEN_BOXES = "Botão para abrir caixas, mariscos e sacos",
	OPT_AMMO = "Munição e fragmentos de alma no rodapé",
	OPT_SLOT_LEVELS = "Nível do item nos espaços do personagem e de inspecionar",
	OPT_AVG_ITEM_LEVEL = "Nível de item médio nas janelas do personagem e de inspecionar",
	OPT_BUFF_REMINDERS = "Lembrar dos buffs da minha classe que faltam ou estão acabando",
	OPT_PET_REMINDERS = "Lembrar de chamar, reviver ou alimentar o ajudante",
	REMINDERS_HINT = "Os lembretes aparecem acima do meio da tela, só fora de combate. Clique lança; Shift+arrastar move.",
	PAGE_BAGS = "Bolsas e banco",
	PAGE_MERCHANT = "Vendedor, saque e correio",
	PAGE_CHARACTER = "Personagem e missões",
	PAGE_CHAT = "Chat",
	PAGE_TOOLTIPS = "Dicas",
	PAGE_WINDOWS = "Janelas e erros",
	PAGE_PROFESSIONS = "Profissões",
	PAGE_GRAPHICS = "Gráficos",
	PAGE_CAMERA = "Câmera e jogo",
	SEC_LOOK = "Aparência",
	SEC_MARKS = "Marcas nos itens",
	SEC_COMPARE = "Comparação com o que você usa",
	SEC_EXTRAS = "Extras",
	SEC_LOOT = "Saque e automação",
	SEC_MAIL = "Correio",
	SEC_XP = "Experiência",
	SEC_QUESTS = "Missões",
	SEC_CHAT_READ = "Leitura e links",
	SEC_CHAT_HIGHLIGHT = "Destaque",
	SEC_CHAT_COMFORT = "Comodidades",
	SEC_CHAT_LOOK = "Visual",
	ENABLE_BAGS = "Usar as bolsas do ForeverUI",
	ENABLE_MOVER = "Mover as janelas da Blizzard",
	ENABLE_DISENCHANT = "Ajuda para desencantar (ícone nas bolsas e linhas na dica)",
	ENABLE_ERRORS = "Capturar erros de Lua",
	ENABLE_SPARKLES = "Iluminar objetos e itens de missão",
	TIP_ELSEWHERE = "Outras linhas das dicas ficam junto do assunto: quantidades e desencantar em Bolsas e banco, receitas e Esfolamento em Profissões.",
	OPT_HIDE_ERRORS_TIP = "As importantes continuam: bolsa cheia, limite do item e afins.",
	OPT_OPEN_BOXES_TIP = "No rodapé das bolsas. Abre um por clique.",
	OPT_AMMO_TIP = "Só com arco, arma de fogo ou besta equipado (munição) e no bruxo (fragmentos).",
	OPT_AMMO_WARN = "Avisar quando a munição ou os fragmentos estiverem acabando",
	OPT_BEST_REWARD_TIP = "A mais valiosa no vendedor e a maior melhoria, nos botões das recompensas e no chat.",
	OPT_MAIL_RECIPIENTS_TIP = "Seus personagens do reino e os últimos destinatários, ao lado do campo. O último já vem preenchido.",
	OPT_READY_XP_TIP = "Na linha de experiência: quanto você sobe entregando as missões já completas.",
	OPT_PROF_SHOPPING_TIP = "Janela própria, botão no vendedor e \"Adicionar à lista\" nas receitas.",
	OPT_PROF_GUIDE_TIP = "Ao lado da janela da profissão.",
	OPT_FASTER_LOOT = "Saque mais rápido (com o saque automático ligado)",
	OPT_LOOT_LIMIT = "Avisar quando uma pilha do saque passa do limite do item",
	OPT_AUTO_RES = "Aceitar ressurreições (exceto de quem está em combate)",
	OPT_HIDE_ERRORS = "Esconder mensagens de erro vermelhas",
})

local S = F.Settings
local T = F.Theme
local UI = F.UI

ns.Options = true -- (the load check looks for it)

local ICONS = "Interface\\Icons\\"

local function Page(key, title, icon, order, group)
	return {key = key, title = title, icon = ICONS .. icon, order = order, group = group or "interface",
		domain = "hub", db = function() return ns.db end, defaults = ns.defaults}
end

local function Modifiers(none)
	return {
		{"NONE", none},
		{"SHIFT", SHIFT_KEY_TEXT or "Shift"},
		{"CTRL", CTRL_KEY_TEXT or "Ctrl"},
		{"ALT", ALT_KEY_TEXT or "Alt"},
	}
end

local function BagsApply()
	if ns.Bags.active then ns.Bags:ApplySettings() end
end


--[[ Bags and bank ]]--

S:AddPage(Page("bags", L.PAGE_BAGS, "INV_Misc_Bag_08", 10), function(P)
	local function ApplyUpgrade()
		ns.Upgrade:Reset(true)
		BagsApply()
	end
	local module = P:Check{"modules.bags", L.ENABLE_BAGS, tip = L.MODULE_BAGS_DESC, reload = true}

	P:Section(L.SEC_LOOK)
	P:Check{"bags.byType.inventory", L.BYTYPE_OPT_INVENTORY, tip = L.BYTYPE_OPT_TIP, half = true, parent = module, apply = BagsApply}
	P:Check{"bags.byType.bank", L.BYTYPE_OPT_BANK, tip = L.BYTYPE_OPT_TIP, half = true, parent = module, apply = BagsApply}
	P:Slider{"bags.columns", L.OPT_BAG_COLUMNS, 6, 24, 1, half = true, parent = module, apply = BagsApply}
	P:Slider{"bags.bankColumns", L.OPT_BANK_COLUMNS, 6, 30, 1, half = true, parent = module, apply = BagsApply}
	P:Slider{"bags.itemScale", L.OPT_ITEM_SCALE, 0.5, 1.5, 0.05, format = "%.2f", half = true, parent = module, apply = BagsApply}
	P:Slider{"bags.spacing", L.OPT_SPACING, 0, 8, 1, half = true, parent = module, apply = BagsApply}
	P:Slider{"bags.lowSpace", L.OPT_LOW_SPACE, 0, 10, 1, half = true, parent = module, apply = BagsApply}
	P:Check{"bags.reverseBags", L.OPT_REVERSE, half = true, parent = module, apply = BagsApply}
	P:Check{"bags.splitBags", L.OPT_SPLIT_BAGS, half = true, parent = module, apply = BagsApply}
	P:Check{"bags.colorBags", L.OPT_COLOR_BAGS, half = true, parent = module, apply = BagsApply}

	P:Section(L.SEC_MARKS)
	for _, entry in ipairs({
		{"qualityBorder", L.OPT_QUALITY}, {"itemLevel", L.OPT_ITEM_LEVEL}, {"junkIcon", L.OPT_JUNK},
		{"questIcon", L.OPT_QUEST}, {"unusable", L.OPT_UNUSABLE}, {"newGlow", L.OPT_NEW_GLOW}, {"boe", L.OPT_BOE},
	}) do
		P:Check{"bags." .. entry[1], entry[2], half = true, parent = module, apply = BagsApply}
	end
	P:Note(L.JUNK_HINT)
	P:Note(L.LOCK_HINT)

	P:Section(L.SEC_COMPARE)
	local upgrade = P:Check{"bags.upgrade", L.OPT_UPGRADE, tip = L.OPT_UPGRADE_DESC, parent = module, apply = ApplyUpgrade}
	P:Check{"bags.upgradeOnly", L.OPT_UPGRADE_ONLY, parent = upgrade, apply = ApplyUpgrade}
	P:Choice{"bags.upgradeMode", L.OPT_UPGRADE_MODE, {
		{"stats", L.OPT_UPGRADE_STATS},
		{"level", L.OPT_UPGRADE_LEVEL},
	}, parent = upgrade, apply = ApplyUpgrade, width = 240}

	-- everything about disenchanting together: the bag icon and the tooltip lines
	P:Section(L.SEC_DISENCHANT)
	local disenchant = P:Check{"modules.disenchant", L.ENABLE_DISENCHANT, apply = BagsApply}
	local mark = P:Check{"bags.disenchantMark", L.OPT_DE_MARK, tip = L.OPT_DE_MARK_TIP, parent = disenchant, apply = BagsApply}
	P:Check{"bags.disenchantMarkAlways", L.OPT_DE_MARK_ALWAYS, parent = mark, apply = BagsApply}
	local deTip = P:Check{"tooltip.disenchant", L.OPT_TIP_DISENCHANT, parent = disenchant}
	P:Choice{"tooltip.disenchantModifier", L.OPT_TIP_DISENCHANT_MOD, Modifiers(L.MOD_ALWAYS), parent = deTip}

	P:Section(L.SEC_EXTRAS)
	local function Extras() ns.BagExtras:Refresh() end
	P:Check{"bags.tooltipCounts", L.OPT_TIPCOUNTS, parent = module, apply = BagsApply}
	P:Check{"qol.openBoxes", L.OPT_OPEN_BOXES, tip = L.OPT_OPEN_BOXES_TIP, parent = module, apply = Extras}
	P:Check{"qol.ammo", L.OPT_AMMO, tip = L.OPT_AMMO_TIP, apply = Extras}
	P:Check{"qol.ammoWarn", L.OPT_AMMO_WARN, apply = Extras}
end)


--[[ Merchant, loot and mail ]]--

S:AddPage(Page("merchant", L.PAGE_MERCHANT, "INV_Misc_Coin_01", 20), function(P)
	P:Section(L.SECTION_MERCHANT)
	P:Check{"bags.sellJunkButton", L.OPT_SELL_JUNK, tip = L.JUNK_HINT, apply = BagsApply}
	P:Check{"merchant.autoSell", L.OPT_AUTO_SELL}
	local repair = P:Check{"merchant.autoRepair", L.OPT_AUTO_REPAIR}
	P:Check{"merchant.guildRepair", L.OPT_GUILD_REPAIR, parent = repair}
	P:Check{"merchant.knownGray", L.OPT_KNOWN_GRAY, tip = L.OPT_KNOWN_GRAY_TIP}
	local restock = P:Check{"merchant.restockEnabled", L.OPT_RESTOCK}
	-- (the window also with the automatic restock off: its "Buy now" button still works)
	P:Button{L.RESTOCK_OPEN, onClick = function() ns.Restock:Open() end}
	P:Note{L.RESTOCK_HELP, parent = restock}
	P:Note(L.MERCHANT_SHIFT_HINT)

	P:Section(L.SEC_LOOT)
	P:Check{"automation.fasterLoot", L.OPT_FASTER_LOOT}
	P:Check{"automation.lootLimit", L.OPT_LOOT_LIMIT}
	P:Check{"automation.autoRes", L.OPT_AUTO_RES}
	P:Check{"automation.hideErrors", L.OPT_HIDE_ERRORS, tip = L.OPT_HIDE_ERRORS_TIP,
		apply = function() ns.Automation:RefreshErrors() end}
	P:Check{"automation.keepTracking", L.OPT_KEEP_TRACKING, tip = L.OPT_KEEP_TRACKING_TIP}
	P:Check{"automation.popupEnter", L.OPT_POPUP_ENTER, tip = L.OPT_POPUP_ENTER_TIP,
		apply = function() ns.PopupKeys:Refresh() end}
	P:Check{"automation.deathLog", L.OPT_DEATH_LOG, tip = L.OPT_DEATH_LOG_TIP}
	P:Check{"automation.deathRecap", L.OPT_DEATH_RECAP, tip = L.OPT_DEATH_RECAP_TIP}

	P:Section(L.SEC_FISHING)
	local fishing = P:Check{"automation.fishing", L.OPT_FISHING, tip = L.OPT_FISHING_TIP}
	P:Check{"automation.fishingLure", L.OPT_FISHING_LURE, tip = L.OPT_FISHING_LURE_TIP, parent = fishing}
	P:Note(L.FISHING_KEY_NOTE)
	P:Check{"automation.fishingLine", L.OPT_FISHING_LINE, tip = L.OPT_FISHING_LINE_TIP}
	local counter = P:Check{"automation.fishingCounter", L.OPT_FISHING_COUNTER, tip = L.OPT_FISHING_COUNTER_TIP,
		apply = function() ns.Fishing:RefreshCounter() end}
	P:Button{L.FISHING_COUNTER_RESET, parent = counter, onClick = function() ns.Fishing:ResetSession() end}
	local function Sound() ns.FishingSoundRefresh() end
	local sound = P:Check{"automation.fishingSound", L.OPT_FISHING_SOUND, tip = L.OPT_FISHING_SOUND_TIP,
		apply = Sound}
	P:Slider{"automation.fishingMaster", L.OPT_FISHING_MASTER, 0, 1, 0.05, percent = true, parent = sound,
		apply = Sound}
	P:Slider{"automation.fishingMusic", L.OPT_FISHING_MUSIC, 0, 1, 0.05, percent = true, parent = sound,
		apply = Sound}
	P:Slider{"automation.fishingAmbience", L.OPT_FISHING_AMBIENCE, 0, 1, 0.05, percent = true, parent = sound,
		apply = Sound}
	P:Slider{"automation.fishingEffects", L.OPT_FISHING_EFFECTS, 0, 1, 0.05, percent = true, parent = sound,
		apply = Sound}

	P:Section(L.SEC_MAIL)
	local function Mail() ns.Mail:Refresh() end
	P:Check{"qol.mailRecipients", L.OPT_MAIL_RECIPIENTS, tip = L.OPT_MAIL_RECIPIENTS_TIP, apply = Mail}
end)


--[[ Character and quests ]]--

S:AddPage(Page("character", L.PAGE_CHARACTER, "INV_Chest_Plate01", 30), function(P)
	P:Section(L.SECTION_EQUIPMENT)
	P:Check{"qol.slotLevels", L.OPT_SLOT_LEVELS, apply = function() ns.ItemSlots:Refresh() end}
	P:Check{"qol.avgItemLevel", L.OPT_AVG_ITEM_LEVEL, apply = function() ns.ItemSlots:Refresh() end}
	local function Durability() ns.Durability:Refresh() end
	P:Check{"durability.show", L.OPT_DURABILITY_SHOW, apply = Durability}
	local warn = P:Check{"durability.warn", L.OPT_DURABILITY_WARN, apply = Durability}
	P:Slider{"durability.threshold", L.OPT_DURABILITY_THRESHOLD, 5, 50, 5, format = "%d%%", parent = warn}
	P:Check{"durability.repairCost", L.OPT_REPAIR_COST, tip = L.OPT_REPAIR_COST_TIP}

	P:Section(L.SEC_XP)
	local xp = P:Check{"xp.show", L.OPT_XP_SHOW, tip = L.XP_HINT, apply = function() ns.Experience:Refresh() end}
	P:Check{"qol.readyXP", L.OPT_READY_XP, tip = L.OPT_READY_XP_TIP, parent = xp,
		apply = function() ns.Experience:UpdateText() end}
	P:Button{L.OPT_XP_RESET_POSITION, parent = xp, onClick = function() ns.Experience:ResetPosition() end}

	P:Section(L.SEC_QUESTS)
	P:Check{"qol.questLevels", L.OPT_QUEST_LEVELS, apply = function() ns.Quests:Refresh() end}
	P:Check{"qol.bestReward", L.OPT_BEST_REWARD, tip = L.OPT_BEST_REWARD_TIP}

	P:Section(L.SEC_CHARS)
	P:Button{L.CHARS_OPEN, onClick = function() ns.Characters:Open() end}
	P:Check{"qol.cooldownAlerts", L.OPT_CD_ALERTS, tip = L.OPT_CD_ALERTS_TIP,
		apply = function() ns.Characters:CheckReady() end}

	P:Section(L.SEC_PVP)
	P:Button{L.PVP_OPEN, onClick = function() ns.Encounters:Open() end}
	P:Check{"qol.pvpEncounters", L.OPT_PVP, tip = L.OPT_PVP_TIP}

	P:Section(L.SEC_REMINDERS, {note = L.REMINDERS_HINT})
	local function Reminders() ns.Reminders:Refresh() end
	P:Check{"qol.buffReminders", L.OPT_BUFF_REMINDERS, apply = Reminders}
	P:Check{"qol.petReminders", L.OPT_PET_REMINDERS, apply = Reminders}
end)


--[[ Chat ]]--

S:AddPage(Page("chat", L.PAGE_CHAT, "INV_Letter_15", 40), function(P)
	P:Section(L.SEC_CHAT_READ)
	P:Check{"chat.copyButton", L.OPT_CHAT_COPY, apply = function() ns.Chat:Refresh() end}
	P:Check{"chat.urls", L.OPT_CHAT_URLS}
	P:Check{"chat.tooltips", L.OPT_CHAT_TOOLTIPS}
	P:Check{"chat.itemInfo", L.OPT_CHAT_ITEMINFO}
	P:Check{"chat.terms", L.OPT_CHAT_TERMS, tip = L.OPT_CHAT_TERMS_TIP}
	P:Check{"chat.filterButton", L.OPT_CHAT_FILTER, tip = L.OPT_CHAT_BAR_TIP, apply = function() ns.ChatTabs:Refresh() end}
	P:Check{"chat.shortChannels", L.OPT_CHAT_SHORT}
	P:Check{"chat.playerInfo", L.OPT_CHAT_PLAYERINFO}

	P:Section(L.SEC_CHAT_HIGHLIGHT)
	local highlight = P:Check{"chat.highlight", L.OPT_CHAT_HIGHLIGHT}
	-- words to highlight, besides the character's name
	P:Input{"chat.keywords", L.OPT_CHAT_KEYWORDS, parent = highlight, maxLetters = 200, width = 360,
		apply = function() ns.Chat:UpdateKeywords() end}
	P:Check{"chat.highlightSound", L.OPT_CHAT_SOUND, parent = highlight}

	P:Section(L.SEC_CHAT_COMFORT)
	P:Check{"chat.history", L.OPT_CHAT_HISTORY}
	P:Check{"chat.arrows", L.OPT_CHAT_ARROWS, apply = function() ns.ChatFrames:Refresh() end}
	P:Check{"chat.altInvite", L.OPT_CHAT_INVITE}
	P:Check{"chat.compactLoot", L.OPT_CHAT_COMPACT_LOOT, tip = L.OPT_CHAT_COMPACT_LOOT_TIP}
	P:Check{"chat.channelBar", L.OPT_CHAT_BAR, tip = L.OPT_CHAT_BAR_TIP, apply = function() ns.ChatBar:Refresh() end}

	P:Section(L.SEC_CHAT_LOOK)
	P:Check{"chat.hideButtons", L.OPT_CHAT_BUTTONS, reload = true}
	P:Check{"chat.skin", L.OPT_CHAT_SKIN, tip = L.OPT_CHAT_SKIN_TIP, reload = true}
	P:Check{"chat.sidebar", L.OPT_CHAT_SIDEBAR, tip = L.OPT_CHAT_SIDEBAR_TIP, reload = true}
end)


--[[ Tooltips ]]--

S:AddPage(Page("tooltips", L.PAGE_TOOLTIPS, "INV_Misc_QuestionMark", 50), function(P)
	P:Section(L.SECTION_TOOLTIPS)
	P:Choice{"tooltip.anchor", L.OPT_TIP_ANCHOR, {
		{"default", L.TIP_ANCHOR_DEFAULT},
		{"cursor", L.TIP_ANCHOR_CURSOR},
	}, tip = L.OPT_TIP_ANCHOR_TIP, width = 240}
	P:Check{"tooltip.itemLevel", L.OPT_TIP_ITEM_LEVEL, tip = L.OPT_TIP_ITEM_LEVEL_TIP}
	P:Check{"tooltip.ids", L.OPT_TIP_IDS}
	P:Check{"tooltip.unitPrice", L.OPT_TIP_UNIT_PRICE}
	P:Check{"tooltip.targetOfTarget", L.OPT_TIP_TARGET}
	P:Check{"tooltip.questItem", L.OPT_TIP_QUEST_ITEM, tip = L.OPT_TIP_QUEST_ITEM_TIP}
	P:Check{"gold.show", L.OPT_GOLD_SHOW, tip = L.GOLD_HINT}
	P:Button{L.LEDGER_OPEN, onClick = function() ns.Ledger:Open() end}
	P:Note(L.TIP_ELSEWHERE)
end)


--[[ Screen and glow (was "Interface") ]]--

S:AddPage(Page("interface", L.PAGE_SCREEN, "INV_Misc_Gear_01", 60), function(P)
	local perf, sparkles = "performance.", "sparkles."
	P:Section(L.SECTION_PERFORMANCE)
	local function Perf() ns.Performance:Refresh() end
	local show = P:Check{perf .. "show", L.OPT_PERF_SHOW, tip = L.PERF_HINT, apply = Perf}
	P:Check{perf .. "fps", L.OPT_PERF_FPS, half = true, parent = show, apply = Perf}
	P:Check{perf .. "latency", L.OPT_PERF_LATENCY, half = true, parent = show, apply = Perf}
	P:Check{perf .. "memory", L.OPT_PERF_MEMORY, half = true, parent = show, apply = Perf}
	P:Check{perf .. "clock", L.OPT_PERF_CLOCK, half = true, parent = show, apply = Perf}
	P:Button{L.OPT_PERF_RESET_POSITION, parent = show, onClick = function() ns.Performance:ResetPosition() end}

	P:Section(L.SECTION_ACTIONBARS)
	P:Check{"actionbars.manaCost", L.OPT_MANA_COST, tip = L.OPT_MANA_COST_DESC,
		apply = function() ns.ActionBars:Refresh() end}
	P:Check{"actionbars.attackFlash", L.OPT_ATTACK_FLASH, tip = L.OPT_ATTACK_FLASH_DESC,
		apply = function() ns.ActionBars:Refresh() end}

	P:Section(L.SECTION_SPARKLES)
	local function Beacon() ns.QuestGlow:Refresh() end
	local module = P:Check{"modules.sparkles", L.ENABLE_SPARKLES,
		apply = function() ns.Sparkles:Refresh(); Beacon() end}
	P:Note{L.GLOW_SECTION_HINT, parent = module}
	P:Button{L.GLOW_OPEN, parent = module, tip = L.GLOW_OPEN_TIP, onClick = function()
		-- (its own window, with the preview: ours steps aside)
		S:Close()
		ns.GlowWindow:Open()
	end}
	P:Check{sparkles .. "questLoot", L.OPT_SPARKLE_QUEST, tip = L.OPT_SPARKLE_QUEST_TIP, parent = module,
		apply = function(value) ns.Sparkles:SetQuestLoot(value) end}

	P:Section(L.SECTION_QUEST_GLOW)
	P:Check{sparkles .. "questMobs", L.OPT_QUEST_MOBS, tip = L.OPT_QUEST_MOBS_TIP, parent = module, apply = Beacon}
	P:Choice{sparkles .. "questStyle", L.OPT_QUEST_STYLE, {{"icon", L.OPT_QUEST_STYLE_ICON}, {"beacon", L.OPT_QUEST_STYLE_BEACON}},
		tip = L.OPT_QUEST_STYLE_TIP, parent = module, apply = Beacon}
	P:Check{sparkles .. "questProgress", L.OPT_QUEST_PROGRESS, parent = module, apply = Beacon}
	local halo = P:Check{sparkles .. "questHalo", L.OPT_QUEST_HALO, tip = L.OPT_QUEST_HALO_TIP, parent = module, apply = Beacon}
	P:Slider{sparkles .. "questHaloAlpha", L.OPT_QUEST_HALO_ALPHA, 10, 100, 10, format = "%d%%", half = true,
		parent = halo, apply = Beacon}
	P:Check{sparkles .. "questBeam", L.OPT_QUEST_BEAM, parent = module, apply = Beacon}
	local colors = {}
	for _, color in ipairs(ns.QuestGlow.COLORS) do
		colors[#colors + 1] = {color[1], L["GLOW_COLOR_" .. color[1]:upper()]}
	end
	P:Choice{sparkles .. "questColor", L.OPT_QUEST_COLOR, colors, parent = module, apply = Beacon}
	P:Slider{sparkles .. "questScale", L.OPT_QUEST_SCALE, 60, 160, 10, format = "%d%%", half = true, parent = module, apply = Beacon}
	P:Slider{sparkles .. "questIntensity", L.OPT_QUEST_INTENSITY, 10, 100, 10, format = "%d%%", half = true, parent = module, apply = Beacon}
	P:Note{L.QUEST_GLOW_HINT, parent = module}
end)


--[[ Windows and errors ]]--

S:AddPage(Page("windows", L.PAGE_WINDOWS, "INV_Misc_Spyglass_02", 70), function(P)
	P:Section(L.MODULE_MOVER)
	local mover = P:Check{"modules.mover", L.ENABLE_MOVER, tip = L.MODULE_MOVER_DESC, reload = true}
	P:Note{L.MOVER_HINT, parent = mover}
	P:Choice{"mover.save", L.OPT_MOVER_SAVE, {
		{"off", L.OPT_MOVER_SAVE_OFF},
		{"session", L.OPT_MOVER_SAVE_SESSION},
		{"always", L.OPT_MOVER_SAVE_ALWAYS},
	}, parent = mover, apply = function(value) ns.Mover:SetSaveMode(value) end}
	P:Choice{"mover.modifier", L.OPT_MOVER_MODIFIER, Modifiers(L.MOD_NONE), parent = mover}
	P:Check{"mover.scaling", L.OPT_MOVER_SCALING, reload = true, parent = mover}
	P:Check{"mover.hold", L.OPT_MOVER_HOLD, tip = L.OPT_MOVER_HOLD_TIP, parent = mover}
	P:Button{L.OPT_MOVER_RESET, parent = mover, onClick = function()
		if ns.Mover.active then ns.Mover:ResetAll() end
	end}

	P:Section(L.MODULE_ERRORS)
	local errors = P:Check{"modules.errors", L.ENABLE_ERRORS, tip = L.MODULE_ERRORS_DESC, reload = true}
	P:Check{"errors.chat", L.OPT_ERR_CHAT, parent = errors}
	P:Check{"errors.sound", L.OPT_ERR_SOUND, parent = errors}
	P:Check{"errors.popup", L.OPT_ERR_POPUP, parent = errors}
	P:Check{"errors.suppressBlizzard", L.OPT_ERR_SUPPRESS, reload = true, parent = errors}
	P:Button{L.OPT_ERR_OPEN, parent = errors, onClick = function()
		if ns.Errors:IsActive() and ns.db.modules.errors then ns.ErrorWindow:Open() end
	end}
end)


--[[ Professions ]]--

S:AddPage(Page("professions", L.PAGE_PROFESSIONS, "Trade_BlackSmithing", 80), function(P)
	P:Section(L.PAGE_PROFESSIONS, {note = L.PROF_NOTE})
	local shopping = P:Check{"professions.shopping", L.OPT_PROF_SHOPPING, tip = L.OPT_PROF_SHOPPING_TIP,
		apply = function() ns.Shopping:Refresh() end}
	P:Button{L.OPT_PROF_RESET_POSITION, parent = shopping, onClick = function() ns.Shopping:ResetPosition() end}
	P:Check{"professions.guide", L.OPT_PROF_GUIDE, tip = L.OPT_PROF_GUIDE_TIP,
		apply = function() ns.ProfessionGuide:Refresh() end}
	P:Check{"professions.tooltip", L.OPT_PROF_TOOLTIP}
	P:Check{"professions.skinning", L.OPT_PROF_SKINNING}
end)


--[[ Graphics and camera: console variables (CVars.lua) ]]--

local COST_COLOR = {cpu = "warning", gpu = "accent", both = "gold"}
local INDENT_LEGEND = 26 -- the legend under the control, in line with a check box's text

-- What a value does, then what it costs and the suggested value.
local function Legend(info)
	local CVars = ns.CVars
	local text = L[info.desc]
	if info.impact then
		local line = T.Paint(COST_COLOR[info.cost] or "text", L["CV_COST_" .. info.cost:upper()]) .. "  " .. L[info.impact]
		if info.suggest ~= nil then
			line = line .. "  " .. T.Paint("accent", L.CV_SUGGESTED:format(CVars:Format(info, info.suggest)))
		end
		text = text .. "\n" .. line
	end
	return text
end

-- One console variable: its control, a "Default" button, what the game kept and the legend.
local function CVarRow(info)
	return function(parent, width)
		local CVars = ns.CVars
		local name = info.name
		local exists = CVars:Exists(name)
		local frame = CreateFrame("Frame", nil, parent)
		local control, status
		local tip = {L[info.label], T.Paint("textMuted", "/console " .. name)}

		local function Status(requested)
			if not status then return end
			if not CVars:Exists(name) then
				status:SetText(L.CV_MISSING)
				return
			end
			local current = CVars:Get(name)
			if requested and InCombatLockdown() then
				status:SetText(L.CV_COMBAT)
			elseif requested and current and math.abs(current - requested) > info.step / 2 then
				status:SetText(L.CV_CLAMPED:format(CVars:Format(info, current)))
			else
				local default = CVars:GetDefault(name)
				local text = default and (L.CV_DEFAULT .. ": " .. CVars:Format(info, default)) or ""
				if CVars:IsManaged(name) then text = text .. "  " .. T.Paint("accent", L.CV_MANAGED) end
				status:SetText(text)
			end
		end

		if info.bool then
			control = UI.Check(frame, {label = L[info.label], tooltip = tip,
				onChange = function(value) CVars:Set(name, value and 1 or 0) end})
		else
			control = UI.Slider(frame, {label = L[info.label], min = info.min, max = info.max, step = info.step,
				width = 340, tooltip = tip, format = function(value) return CVars:Format(info, value) end,
				onCommit = function(value)
					CVars:Set(name, value)
					Status(value) -- (says so when the game kept another value)
				end})
		end
		control:SetPoint("TOPLEFT")
		local default = UI.Button(frame, {text = L.CV_DEFAULT, style = "ghost", tooltip = L.CV_DEFAULT_TIP,
			onClick = function()
				CVars:Reset(name)
				frame:Refresh()
			end})
		default:SetPoint("BOTTOMLEFT", control, "BOTTOMRIGHT", T.space.md, info.bool and -2 or -4)
		if not info.bool then
			status = UI.Label(frame, nil, "Small")
			status:SetPoint("LEFT", default, "RIGHT", T.space.md, 0)
			status:SetPoint("RIGHT", frame, "RIGHT")
			status:SetJustifyH("LEFT")
		end
		local legend = UI.Note(frame, Legend(info), width - INDENT_LEGEND)
		legend:SetPoint("TOPLEFT", control, "BOTTOMLEFT", INDENT_LEGEND, -T.space.xs)
		frame:SetSize(width, control:GetHeight() + T.space.xs + legend:GetHeight())

		function frame:Refresh()
			local value = CVars:Get(name)
			if info.bool then
				control:SetValue(value == 1, true)
			else
				control:SetValue(value or info.min, true)
			end
			Status()
		end
		if not exists then
			control:SetEnabled(false)
			default:SetEnabled(false)
		end
		frame:Refresh()
		return frame
	end
end

local function CVarPage(P, page)
	local CVars = ns.CVars
	for _, group in ipairs(CVars.groups) do
		if group.page == page then
			P:Section(L[group.title], {note = group.note and L[group.note] or nil})
			if group.key == "perf" then
				P:Button{L.CV_APPLY_SUGGESTED, tip = L.CV_APPLY_SUGGESTED_TIP, onClick = function()
					CVars:ApplySuggested()
					S:RefreshShown()
				end}
			end
			for _, info in ipairs(CVars.list) do
				if info.group == group.key then
					P:Custom{label = L[info.label], keywords = info.name .. " " .. L[info.desc], build = CVarRow(info)}
				end
			end
		end
	end
end

local graphics = Page("graphics", L.PAGE_GRAPHICS, "Spell_Holy_MindVision", 10, "game")
graphics.desc = L.GRAPHICS_DESC
S:AddPage(graphics, function(P) CVarPage(P, "graphics") end)

local camera = Page("camera", L.PAGE_CAMERA, "INV_Misc_Eye_01", 20, "game")
camera.desc = L.CAMERA_DESC
S:AddPage(camera, function(P) CVarPage(P, "camera") end)


-- Opens the options, on a page when given ("bags", "chat"...).
function ns:OpenOptions(page)
	F:OpenOptions(page)
end
