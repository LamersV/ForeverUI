# R65-K: textos num padrão só (HUB-06)

Não testado no jogo. Nenhum arquivo novo, nenhuma entrada nova no TOC: basta `/reload`.

## Como `ns.L` e `F.L` se relacionavam (antes)

- `F.L` = a tabela de `Core/Locale.lua` mais tudo o que os `F.AddStrings(english, portuguese)` gravam (erro
  "defined twice" no jogo quando uma chave repete).
- Hub, Map e Groups tinham cada um uma tabela **separada** (`<Parte>/Locale.lua`: `local L = {...}`, `pt` por cima,
  `ns.L = L`), sem metatabela nem fallback para `F.L`. As outras partes (Bestiary, Guild, Crafting...) já faziam
  `ns.L = F.L`. O agente D fez o Brilho assim: `Hub/Glow/Locale.lua` apagado, chaves `GLOW_*` por `F.AddStrings`,
  arquivos com `local L = F.L`.
- Resultado: um arquivo do Hub com `local L = ns.L` não via as chaves de `F.AddStrings`, e vice-versa.

## 1. Verificador (`tools/check_strings.py`, reescrito)

Lê com um lexer Lua pequeno (comentários e strings fora) as tabelas de `Core/Locale.lua`, todos os `F.AddStrings`
(inglês e português) e as tabelas próprias de uma parte (arquivo com `ns.L = L`; sem ele, `ns.L` da parte é `F.L`).
Resolve cada leitura `L.X`, `ns.L.X`, `F.L.X`, `F.<Parte>.L.X`, `L["X"]` e apelidos (`local FL = F.L`,
`local hub = F.Hub.L`) para a tabela certa.

- **Erros (saída 1):** chave definida duas vezes (entre arquivos de `F.L` ou na mesma tabela); lida e não definida;
  **lida durante a carga, antes do arquivo que a define** (ordem do TOC, leituras fora de função); `L` lido num
  arquivo em que `L` não é tabela de textos.
- **Avisos:** inglês sem português; português sem inglês.
- **Informação (com contagem):** leituras com chave calculada (`L[nome]`, `L["PREFIXO_" .. x]`; prefixo/sufixo
  literal marca as chaves que casam como "talvez usadas"); chaves nunca lidas por tabela.
- `--all` lista tudo; `--json arquivo` grava o que achou. Última linha mantém o formato
  `N keys, 0 defined twice, 0 read and not defined`.

### Linha de base (antes de mudar qualquer coisa)

Arquivo: `docs/r65/K-linha-de-base.txt` (gerado com a 1ª versão; os números abaixo são os da versão final rodada
sobre a árvore de antes).

| Item | Antes |
|---|---|
| Tabelas | F.L 1.707 chaves (104 tabelas), Hub.L 615, Map.L 290, Groups.L 109 = **2.721** |
| Definida duas vezes | 0 |
| **Lida e não definida** | **4**: `CHATBAR_TAB_MENU` (`Hub/ChatBar.lua:77`), `CHATTABS_NOT_SHOWN`, `CHATTABS_POINT`, `CHATTABS_POINT_CLOSE` (`Hub/ChatTabs.lua`) |
| Lida na carga antes de definida | 0 |
| Inglês sem português | 3 (`ERROR_COUNTER`, `ERROR_INDEX`, `FREE_SLOTS`: textos iguais nas duas línguas, de propósito) |
| Português sem inglês | 0 |
| Leituras calculadas | 78 |
| Nunca lidas | F 25 (4 são as do bug acima), Hub 14, Map 5, Groups 2 |

**Bug real achado:** `ChatBar.lua` e `ChatTabs.lua` declaram essas 4 chaves com `F.AddStrings` (vão para `F.L`)
mas leem por `ns.L` (a tabela do Hub): `nil`. A dica do botão de canal perdia a linha do menu da aba, e
`L.CHATTABS_NOT_SHOWN:format(...)` / `L.CHATTABS_POINT_CLOSE:format(...)` davam erro de Lua ao abrir/fechar uma aba
pelo menu de abas. Corrigido pelo `ns.L = F.L` (abaixo).

### Resultado final

Arquivo: `docs/r65/K-final.txt`. **2.695 chaves, todas em `F.L` (166 tabelas inglesas); 0 definidas duas vezes;
0 lidas e não definidas; 0 lidas na carga antes da definição; 0 `L` sem tabela;** 3 inglês sem português (as mesmas);
0 português sem inglês; 78 leituras calculadas. Nunca lidas: 18, todas fora do meu escopo (lista no fim).
`luacheck . -q`: 0 warnings / 0 errors em 287 arquivos.

**Conferência por script:** antes de cada parte, um retrato de cada chave (texto inglês e texto final no cliente
ptBR); depois, o mesmo retrato de `F.L`. Hub 615, Map 290, Groups 109: todas iguais, exceto as apagadas de propósito.
As de `F.L` de antes também iguais (a única diferença foi `SPB_CMD`, do agente do grimório, mudada por ele).
Scripts em `docs/r65/K-scripts/` (`migrate.py`, `users.py`, `snap.py`, `compare.py`, `onetable.py`, `collide.py`).

## 2-3. O que foi movido para onde

Regra: chave lida por **um** arquivo da parte vai para o `F.AddStrings` desse arquivo (somada ao que já existia, ou
um bloco novo logo depois do `local L = ns.L` / `local ns = F.<Parte>`); lida por **mais de um** arquivo (ou só de
fora da parte, como `Settings/General.lua` e `Launcher/Launcher.lua`, que leem `F.Hub.L`/`F.Map.L`/`F.Groups.L`)
fica no **`<Parte>/Locale.lua`**, agora também um `F.AddStrings`. "Usuários" = leituras diretas + o nome da chave
citado (string) num arquivo que lê a tabela + prefixos de leitura calculada + `_ONE` do `ns:Plural`. Cada parte faz
`ns.L = F.L` no seu `Core.lua`, logo depois do `NewDomain` (`Hub/Core.lua:10`, `Map/Core.lua:11`,
`Groups/Core.lua:17`), então `local L = ns.L`, `F.Hub.L` etc. continuam valendo.

### Hub (615 chaves)

- **Apagadas (mortas, 14):** `GEN_INTRO`, `GEN_MODULES`, `GEN_ON`, `GEN_OFF`, `GEN_OPEN`, `GEN_SHORTCUTS`,
  `OPT_MINIMAP`, `PAGE_INTERFACE`, `PROF_GUIDE_COST`, `RELOAD_NEEDED`, e 4 restos do ForeverHub que nenhum arquivo do
  Hub lia e que `Core/Locale.lua` já tem: `COMMANDS`, `RELOAD`, `RELOAD_TIP` (textos iguais) e `CMD_MINIMAP` (o
  Launcher lê o do Core, "botões do minimapa").
- **Para `Core/Locale.lua` (2):** `CLEAR` e `SEARCH` (o Groups tem as mesmas, textos iguais): seção "words more
  than one part uses". Saíram de `Hub/Errors/Window.lua` e `Hub/Bags/Container.lua`.
- **Comum, `Hub/Locale.lua` (29 chaves, 76 linhas):** `BANK`, `TOTAL`, `MODULE_BAGS/MOVER/ERRORS`, `BOE`,
  `CV_MANAGED`, `CV_MISSING`, `OPT_RESTOCK`, `JUNK_HINT`, `RESTOCK_HELP`, `XP_HINT`, `PERF_HINT`, `CHAT_COPY`,
  `CHAT_HISTORY_END`, `CHAT_ABBR_*` (6), `SECTION_SPARKLES`, `OPT_SPARKLE_QUEST(_TIP)`, `OPT_QUEST_MOBS(_TIP)`,
  `SEC_DISENCHANT`, `SEC_REMINDERS`, `GEN_COMMANDS` (este e `MODULE_BAGS`: só `Settings/General.lua` lê).
- **Nos arquivos (570):** `Options.lua` 201, `CVars.lua` 77, `Bags/Container.lua` 56 (somadas ao bloco que já
  havia), `Errors/Window.lua` 29, `Professions/Shopping.lua` 20, `Bags/Merchant.lua` 19, `Performance.lua` 19,
  `ChatTabs.lua` 14, `Experience.lua` 13, `Bags/Restock.lua` 12, `Reminders.lua` 11, `Professions/Guide.lua` 10,
  `ChatTerms.lua` 10, `Tooltips.lua` 8, `Gold.lua` 7, `Professions/Tooltip.lua` 7, `Core.lua` 5, `Bags/Tooltip.lua` 5,
  `ChatFrames.lua` 5, `Disenchant.lua` 5, `Mail.lua` 5, `Durability.lua` 4, `QuestGlow.lua` 4, `BagExtras.lua` 4,
  `Chat.lua` 3, `Quests.lua` 3, `Mover/Mover.lua` 2, `Errors/Grabber.lua` 2, `ActionBars.lua` 2, `ChatBar.lua` 2,
  `ItemSlots.lua` 2, `Bags/BankInfo.lua` 1, `Glow/Glow.lua` 1 (`CMD_GLOW`), `Sparkles.lua` 1, `Automation.lua` 1.

### Map (290 chaves)

- **Apagadas (5):** `GEN_INTRO`, `RELOAD_NEEDED`, `RELOAD`, `RELOAD_TIP`, `SEC_COMMANDS` (o `Settings/General.lua`
  lê o do Core, "Comandos e teclas"). Mais 2 mortas de `F.AddStrings` do mapa: `FLT_FLY_TIP` (`FlightList.lua`) e
  `HISTORY_TITLE` (`DungeonTracker.lua`).
- **Comum, `Map/Locale.lua` (29 chaves, 72 linhas):** `HELP`, `WAY_HELP`, `DATA_CREDIT` (lidas pelo
  `Settings/General.lua`), `WAY_INVALID`, `DUNGEON_ENTRANCE`, `DRAG_MAP`, os `OPT_*` do filtro do mapa (lidos por
  `MapFilter.lua` e `Settings.lua`), `DETAIL_ALWAYS_TIP`, `MARKERS`, `OWN_MAP`, `SEC_SERVICES`, `FILTER_TITLE`,
  `FILTER_TIP`, `MINI_TRACKING`, `MINI_PIN_HINT`, `RARE_MINUTES`, `RARE_HOURS`.
- **Nos arquivos (256):** `Settings.lua` 112, `DungeonMap.lua` 22, `Markers.lua` 18, `Rares.lua` 16, `MapZoom.lua` 13,
  `Services.lua` 11, `Points.lua` 10, `Minimap/Info.lua` 8, `OwnMapPins.lua` 6, `QuestLog.lua` 5, e 1 a 4 em
  `OwnMap`, `Minimap/Core`, `Pins`, `Quests`, `Death`, `MapFilter`, `Core` (somadas ao bloco que havia), `Convergences`,
  `Coords`, `OwnMinimap`, `Minimap/Zoom`, `Minimap/Buttons`, `Directions`, `ZoneLevels`, `OwnMapForeign`.

### Groups (109 chaves)

- **Apagadas (2):** `MINIMAP_HINT`, `SET_MINIMAP`. **Para o Core:** `CLEAR`, `SEARCH`.
- **Comum, `Groups/Locale.lua` (6 + o `BINDING_NAME_FOREVERGROUPS_TOGGLE`, 28 linhas):** `UNREAD_WHISPERS` (só o
  Launcher lê), `FINDER_COMBAT`, `LEVEL_ABBR`, `INVITE`, `WHISPERS`, `SET_UNREAD`.
- **Nos arquivos (99):** `UI/Filters.lua` 42, `Settings.lua` 27, `UI/List.lua` 13, `UI/Window.lua` 9,
  `UI/WhisperLog.lua` 4, `Data.lua` 3, `Core.lua` 1.

### Core (passo 4)

- `WIN_FAILED` e `WIN_AGO_*` (de `F.Try` e `F.Ago`) saíram de `Widgets/Base.lua` e foram para `Core/Locale.lua`
  (seção "the core's F.Try and F.Ago"). `Core/Locale.lua` carrega logo depois de `Core/Core.lua`, e `F.Ago`/`F.Try`
  só são chamadas em tempo de jogo (janelas de Amigos, Guilda, Correio, Vendedor, Macros, Fabricação, Treinador): o
  verificador confirma que ninguém as lê na carga. Os nomes das chaves ficaram (`WIN_*`) para não mexer em código.
  Comentários atualizados em `Core/Core.lua` (F.Ago, RegisterCommand) e `Widgets/Base.lua`.
- `PAGE_MAP` (morta) saiu de `Core/Locale.lua`. Cabeçalho de `Core/Locale.lua` descreve o padrão novo.

### Arrumações de leitura (mesma tabela, sem mudar texto)

- Onde o arquivo tem `local L` no topo, `F.L.X` / `ns.L.X` viraram `L.X`: `Hub/Options.lua` (44, agora lê uma tabela
  só), `Bags/Container.lua` 6, `Glow/Window.lua` 4, `ChatSidebar.lua`, `Errors/Window.lua`, `Glow/Glow.lua`,
  `Map/Settings.lua` 19, `Map/DungeonMap.lua` 4, `Map/OwnMap.lua`, `Groups/Settings.lua`.
- Apelidos removidos: `local FL = F.L` (`Professions/Guide.lua`, `Shopping.lua`), `local ML = ns.L`
  (`Map/Gathering.lua`). Comentários "(F.AddStrings writes there; the Hub's own table is ns.L)" removidos
  (`Characters`, `DeathLog`, `Encounters`, `Ledger`, `Map/DungeonTracker`, `FlightTimer`, `Gathering`: agora
  `local L = ns.L`).
- Linha em branco depois de cada `})` de bloco de textos nos arquivos das três partes (estética).

## Decisões e alternativas descartadas

- **Comum no `<Parte>/Locale.lua`** (pedido) em vez de "no primeiro arquivo que usa": deixa claro onde mora o que é
  compartilhado. Palavras de mais de uma parte (`CLEAR`, `SEARCH`) no `Core/Locale.lua`, para o Groups não depender
  de um arquivo do Hub.
- **Nenhuma chave renomeada:** as únicas colisões com `F.L` eram restos mortos ou textos iguais.
- Os comentários de seção do antigo `Locale.lua` foram junto (ex.: "-- automation" sobre as chaves do correio): mostram
  de onde vieram; os comentários em português da tabela `pt` não foram copiados.
- **`Map/Locale.lua` é arquivo compartilhado** (regra 2: só Edit). Reescrevi por script, como o pedido manda
  ("por script, não à mão"), com trava: o script relê cada arquivo antes de gravar e não grava nada se algum mudou
  desde a leitura. Ninguém mais o editava. Quem for pôr chave nova do mapa: no arquivo que a usa; só a comum no
  `Map/Locale.lua` (agora um `F.AddStrings`).
- Não mexi em `Settings/General.lua` nem no `Launcher` (fora do escopo): `F.Hub.L`, `F.Map.L`, `F.Groups.L` são o
  próprio `F.L` e continuam funcionando.

## Roteiro de teste no jogo

| R65-K-01 | `/reload` (cliente ptBR) | Nenhum erro de Lua ao carregar (em especial "string X defined twice") | ⬜ |
| R65-K-02 | Opções > páginas do Hub (Bolsas, Vendedor, Personagem, Chat, Dicas, Tela/Brilho, Janelas, Profissões, Gráficos e câmera) | Nenhum rótulo vazio, chave crua (`OPT_...`) ou em inglês | ⬜ |
| R65-K-03 | Opções > Mapa, Minimapa, Procurar grupo e Geral | Idem; em Geral, a lista de módulos e as notas de comandos (/foui, mapa, /way) em português | ⬜ |
| R65-K-04 | Barra de canais do chat: mouse num botão de canal que já tem aba | A dica mostra "Clique direito: o menu da própria aba (renomear, fechar...)" (antes faltava) | ⬜ |
| R65-K-05 | Botão "+" das abas do chat: marcar uma aba e depois desmarcar | A aba é apontada com "Clique nesta aba para ler" e depois "Clique direito nesta aba: ..."; sem erro de Lua (antes dava erro) | ⬜ |
| R65-K-06 | Bolsas e banco | Busca ("Buscar"), contadores, tipos de bolsa, menus e "Vender lixo" no vendedor em português | ⬜ |
| R65-K-07 | Mapa e minimapa | Dicas dos pinos (masmorra, voo, raro, marcador), botão de filtro, bússola N/L/S/O, menu de rastreamento em português | ⬜ |
| R65-K-08 | `/foui groups` | Filtros, lista, sussurros, "Limpar" e "Buscar" em português | ⬜ |
| R65-K-09 | `/foui`, `/foui map`, `/way 999`, `/foui errors` | Lista de comandos, ajuda do mapa, uso do /way e janela de erros em português | ⬜ |
| R65-K-10 | Janela de Amigos ou Guilda | "visto há 3 d" e afins (F.Ago) aparecem como antes | ⬜ |

## Pendências, riscos e pedidos fora do escopo

- **Docs (coordenador):** `.claude/CLAUDE.md` linhas 110-116 ("Cada parte tem sua tabela (`F.Hub.L`, `F.Map.L`...)")
  passa a: todas as strings em `F.L`; cada arquivo declara as suas com `F.AddStrings` no topo; as de mais de um
  arquivo de uma parte em `<Parte>/Locale.lua`, as de várias partes em `Core/Locale.lua`; `ns.L` de toda parte é
  `F.L`. Linha 68: o `check_strings.py` precisa dar **0 em todas as seções ERROR** (definida duas vezes, lida e não
  definida, lida na carga antes de definida). `docs/PENDENCIAS.md:37` ("Strings num padrão só"): feito, sai.
  `docs/revisao-2026-12-16/06-hub.md` HUB-06: resolvido.
- `tools/html/l10n.py` (fora do escopo) continua funcionando; o exemplo `--file Hub/Locale.lua` agora lista só as 29
  comuns (use o arquivo do módulo).
- **Chaves nunca lidas fora do meu escopo (18, não apaguei):** `BES_GEAR_ILVL` (Bestiary/PlayerGear),
  `CRF_SHOWING` (Crafting/Core), `DLG_GOSSIP_CHOSEN`, `DLG_KEY_CHOICE`, `DLG_KEY_CHOOSE` (Blizzard/Dialogue),
  `MAC_NAME`, `MAC_NEW`, `MAC_ON_BARS` (Macros/Core), `VND_STACK` (Vendor/Core), e 9 `UF_*` de `UnitFrames/Core.lua`
  (`UF_OPT_FOCUS_OWN(_TIP)`, `UF_OPT_PARTY_COLOR(_TIP)`, `UF_PARTY_COLOR_CLASS/GREEN/SAME`, `UF_SEC_FOCUS`,
  `UF_SEC_TARGET`). Podem ser de trabalho em andamento de outros agentes.
- O verificador não acompanha leituras calculadas de chaves que só aparecem em dados (ex.: `L[info.label]`): elas
  contam como "usadas" pelo nome citado. Se alguém montar o nome da chave em tempo de execução sem citar o nome nem o
  prefixo, uma chave pode aparecer como "nunca lida" sem estar morta.
- Maquetes de `docs/interfaces/`: nenhuma desatualizada (nenhum texto mudou).
- APIs do cliente novas: nenhuma.
