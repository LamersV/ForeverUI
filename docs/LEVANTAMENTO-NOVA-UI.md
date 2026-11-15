# Levantamento: novo addon de interface para o Forever

Data: 15/11/2026. Análise só de leitura: nenhum arquivo de addon foi alterado.

Objetivo: criar um addon de interface que centralize o ForeverHub, o ForeverMap e o ForeverGroups com um visual único, bonito, funcional e novo, mas parente da interface do WoW. O FlareUI 6.7 serve de referência de técnica e estrutura.

Fontes: leitura completa do núcleo, do painel e dos módulos do FlareUI (cerca de 50 mil linhas sem as traduções), dos três addons (cerca de 33 mil linhas), dos documentos em `docs/` e da configuração dos personagens em `WTF/`. Os pontos críticos foram conferidos direto no código; as linhas citadas são do estado atual.

> **Aviso importante:** nada aqui foi testado dentro do jogo. Tudo o que depende do comportamento do cliente (taint, bloqueios em combate, frames próprios do Forever) precisa ser confirmado no jogo antes de virar regra.

---

## 1. Conclusões principais

1. **Dá para fazer, e a base técnica já existe nos seus addons.** Os três já seguem as regras certas: só ganchos (`hooksecurefunc`, `HookScript`), fila fora de combate no Hub e cuidado com valores secretos. O que falta é **um núcleo comum**. Hoje cada addon tem sua própria versão de widgets, página de opções, botão de minimapa, despachante de eventos, `Defer`, `Print`, dicas e formato de posição.
2. **Arquitetura recomendada: um addon núcleo** (nome provisório **ForeverUI**) com o tema, a biblioteca de widgets, o hub de configurações, o lançador único e os serviços comuns. Os três addons continuam separados e passam a depender dele. Fundir tudo num addon só é pior: perde-se a possibilidade de ligar e desligar cada um e a separação dos SavedVariables.
3. **O FlareUI não deve rodar junto com os seus addons.** Ele briga diretamente com o ForeverMap e o ForeverHub em minimapa, chat, bolsas e dicas, e não reconhece nenhum dos três. Ele serve de **referência de técnica**, não de dependência.
4. **O código do FlareUI pode ser adaptado (MIT), mas a arte não.** `Media/Art`, `Media/Bars` e `Media/Icons` estão excluídas da licença. A identidade visual precisa ser própria: atlases da Blizzard mais texturas geradas por nós.
5. **O maior risco não é técnico, é de escopo.** O FlareUI tem cerca de 50 mil linhas porque refaz quadros de unidade, barras, auras, raide, chat e outros. "Padronizar toda a UI do jogo" precisa ser dividido em fases, começando pelo que já é seu.

---

## 2. Ambiente: o cliente do Forever

**Versão:** `## Interface: 16001`, as regras do Classic num motor moderno (era Midnight). Na prática, o cliente tem as APIs modernas com as restrições novas.

### 2.1 APIs disponíveis (confirmadas pelo uso no código)

| Área | O que existe | Onde se vê |
|---|---|---|
| Edit Mode | `EditModeManagerFrame`, `C_EditMode.*`, `EditModeSystemSelectionTemplate`, magnetismo | `FlareUI/Libs/FlareEditMode/FlareEditMode.lua:281,520-562` |
| Opções | `Settings.RegisterCanvasLayoutCategory` + `RegisterAddOnCategory` | os 3 addons e `FlareUI/Launcher.lua:138` |
| Menus | `MenuUtil`, `DropdownButton`, `WowStyle1/2DropdownTemplate`, `Menu.ModifyMenu` | ForeverGroups, FlareUI |
| Listas | `WowScrollBoxList`, `MinimalScrollBar`, `ScrollBox`/`DataProvider` | `ForeverGroups/UI/Widgets.lua:74` |
| Controles modernos | `MinimalCheckboxTemplate`, `MinimalSliderWithSteppersTemplate`, `SettingsDropdownWithButtonsTemplate`, `SearchBoxTemplate`, `TabSystemTemplate`, `LargeSideTabButtonTemplate`, `PanelResizeButtonTemplate` | Glow do Hub, ForeverGroups, FlareUI |
| Desenho | `NineSliceUtil`, `SetAtlas`, `SetTextureSliceMargins` (nine-slice em textura própria), máscaras, `PixelUtil`, `CreateFontFamily` | FlareUI |
| Lançador | AddonCompartment (campos no TOC e `AddonCompartmentFrame`) | os 4 addons |
| Utilidades | `C_Timer`, `C_EncodingUtil` (CBOR/Deflate/Base64 para exportar perfis), `C_AddOnProfiler` (medir o custo do addon), `EventRegistry`, `CreateUnsecuredObjectPool` | FlareUI |
| Valores secretos | `issecretvalue`, `canaccessvalue`, `canaccessallvalues`, `canaccesstable`, `C_Secrets.ShouldAurasBeSecret`, `C_CurveUtil`, `C_DurationUtil` | FlareUI, os 3 addons |

### 2.2 Restrições e particularidades do Forever

| # | Restrição | Consequência para o novo addon | Fonte |
|---|---|---|---|
| R1 | **`ReloadUI` é protegido.** Um addon não pode recarregar a interface sozinho | O botão "Recarregar" precisa ser um `SecureActionButtonTemplate` com `macrotext="/stopmacro [combat]\n/reload"` sobre o botão visível | `FlareUI/Settings/Panel.lua:2307-2350`, `FlareUI/Core.lua:1917-1926` |
| R2 | **Valores secretos** em instâncias e em combate (no Forever, "quase sempre" para auras). Não se pode comparar, somar, concatenar nem salvar | Exibir só por widgets (`StatusBar:SetValue`, `SetFormattedText`, curvas). Nunca usar como chave de tabela | `FlareUI/Modules/Auras.lua:153-170`, README do Hub |
| R3 | **`UnitName` devolve só o primeiro nome**, porque o Forever tem sobrenomes (`Constants.CharacterNameSeparatorConsts`). A chave de personagem do AceDB pode vir "Unknown" no carregamento | Dados por personagem indexados por **GUID**. Hoje o Hub usa `"Nome-Reino"`, o que é frágil | `FlareUI/Core.lua:2320-2361` |
| R4 | **Bloqueio em combate (combat lockdown):** não se pode criar, mostrar, esconder ou mover frames protegidos nem mudar atributos seguros | Fila central "fora de combate" (o Hub já tem `ns:RunOutOfCombat`). Abrir as opções em combate também é arriscado (só o Map se protege disso) | `!ForeverHub/Core.lua:129-144`, `ForeverMap/Settings.lua:438-456` |
| R5 | **Taint por Edit Mode:** escrever em frames geridos pelo Edit Mode (por exemplo `SetScale`, `SetPoint` no `MinimapCluster`) pode contaminar | Usar os métodos de motor (`SetPointBase`, `SetScaleBase`, `HideBase`) ou só sobrepor frames próprios | `FlareUI/Core.lua:2183-2201` |
| R6 | **Gamepad UI:** `StaticPopup` e botões que rodam código de addon dentro da navegação por controle **travam o cliente** | Diálogos próprios, nunca `StaticPopupDialogs`, se o modo controle for suportado | `FlareUI/Dialog.lua`, `FlareUI/Settings/PadNav.lua:6-8` |
| R7 | Segundo o FlareUI, o registro de taint do jogo quebra pós-ganchos no Forever | Não usar `taintLog` como ferramenta; ter um verificador próprio (como o `TaintWatch` deles). **Não confirmado** | `FlareUI/TaintWatch.lua:5-6` |
| R8 | **Frames próprios do Forever:** `MinimapCluster.DielFrame` (dia/noite), `MinimapContainer.PlayerCoords`, as pontas da `MainActionBar` como sistemas do Edit Mode, LFG "VanillaStyle", `ForeverTrackerHost`/`Companion` | Toda referência a eles com teste de existência (`if X then`) | relatório dos módulos do FlareUI |
| R9 | **Nomes dos frames são os modernos:** `MainActionBar` (não `MainMenuBar`), `ObjectiveTrackerFrame` (não `QuestWatchFrame`), `ContainerFrameCombinedBags`, `MicroMenuContainer`, `StatusTrackingBarManager` | Guias e addons do Classic antigo não servem de referência | idem |
| R10 | **Limites do Lua 5.1:** 200 variáveis locais e 60 upvalues por função (o arquivo inteiro conta como uma função) | Arquivos grandes como os do FlareUI (5 mil linhas) chegam perto. Manter arquivos pequenos e coesos | — |

### 2.3 Regras da Blizzard (resumo; ver [REGRAS-BLIZZARD.md](REGRAS-BLIZZARD.md))

Gratuito, código legível, nada de automação sem clique, nada enviado sem ação do jogador. O novo addon herda as mesmas regras; elas não limitam nenhuma das ideias deste documento.

---

## 3. Como o FlareUI funciona

### 3.1 Estrutura

| Camada | Como é | Avaliação |
|---|---|---|
| Carregamento | `LoadCheck.lua` confere, um quadro depois do login, se todos os arquivos carregaram (útil quando um `/reload` pega uma atualização pela metade) | **Copiar a ideia** |
| Bibliotecas | LibStub, CallbackHandler, AceDB, AceEvent, AceTimer, AceHook, LibSharedMedia e FlareEditMode (uma cópia renomeada da LibEditMode do p3lim). Sem AceAddon/AceConfig/AceGUI | Os seus addons não usam bibliotecas; ver a decisão D5 |
| Módulos | Tabela simples `ns.modules[nome]` com `ShouldLoad()` e `Init()`, cada um num `pcall`. **Não há desligar**: mudar exige recarregar. A ordem de início é indefinida (`pairs`) | O Hub é melhor (ordem do TOC, `xpcall`). Manter o modelo do Hub |
| Dados | AceDB com perfis; perfil por personagem guardado por GUID em `global.characters`; padrões num único bloco de 560 linhas; exportar e importar como `FlareUI1:` + Base64(Deflate(CBOR(diferenças))), com limites de tamanho e checagem de tipos | Copiar o **formato de exportação por diferença** e o GUID |
| Posições | Por layout do Edit Mode (`db.<módulo>.layouts[nomeDoLayout]`), com volta ao layout "casa" | Bom se adotarmos o Edit Mode (decisão D4) |
| Combate | Sem fila central: cerca de 6 ouvintes `PLAYER_REGEN_ENABLED` separados só no núcleo | O Hub já tem fila central; manter |
| Proteção contra taint | Métodos `*Base` do motor; botões seguros com macro; `SecureHandlerWrapScript` para esconder frames protegidos; nunca escrever em tabelas da Blizzard; "estacionar" frames com alpha 0 e escala 0.001 em vez de `Hide`/`SetParent` | **Catálogo valioso de técnicas** |
| Valores secretos | `canaccessvalue` em 243 pontos; barra com faixa [i-1, i] para pontos de combo; `UnitHealthPercent(unit, true, curva)`; `SetDurationText` com curva de cor | Referência para tudo o que mostrar números |
| Medição | `/fui perf` com `C_AddOnProfiler`, picos por faixa (1/5/10/50/100 ms), separando o que acontece em combate | **Copiar**: dá números reais de desempenho |
| Tradução | Metatabela que devolve a chave em inglês quando falta a frase | Os seus três **não têm fallback**: uma chave ausente vira `nil` e erro de formatação. Corrigir no núcleo |

### 3.2 Painel de configurações (a parte mais forte)

- **Janela própria** de 1180×700 com três colunas: navegação (200 px), página e um painel de informação (280 px) que mostra título, descrição, dica e uma **prévia ao vivo**. Também aparece uma página-ponte em Opções > AddOns com o botão "Abrir configuração".
- **Páginas declarativas:** `S:Module{...}` e `S:Row{key, kind, path, parent, tab, section, reload, apply, hidden, disabled}`. O texto vem de um catálogo gerado (`Copy.lua`, cerca de 1000 frases), separado do código.
- **Busca de verdade:** ignora acentos e maiúsculas, usa sinônimos e ranking, mostra a trilha clicável e destaca a linha encontrada em dourado.
- **Prévia sem gravar:** passar o mouse numa opção do menu, arrastar o controle deslizante ou passar sobre um cartão de estilo redesenha a amostra **sem tocar no que está salvo**. O desenho da amostra usa o código real de cada módulo.
- **Recarregar inteligente:** compara com o valor do início da sessão; voltar ao valor original apaga o aviso. O botão é seguro (R1).
- **Reset por seção** com confirmação, selos "NOVO" por versão, apresentação inicial em 10 passos, "Novidades" gerado do changelog e navegação completa por controle.

**Fraquezas, para não repetir:**
- **Visual misturado:** menus e controles deslizantes cinza da Blizzard sem tema ao lado de caixas bronze próprias.
- **Cores duplicadas e divergentes:** `GOLD` definido duas vezes com valores diferentes em `Panel.lua:250` e `:428`; outras paletas em Welcome e RadialEditor.
- **Faltam tipos de linha** para texto, cor e número livre (os controles deslizantes só andam entre valores prontos).
- **Lógica de módulos dentro do código genérico** e código morto.
- **Desempenho:** cada mudança redesenha a página inteira, e o seletor de cores vaza frames.

### 3.3 Linguagem visual do FlareUI

"Bronze quente sobre pedra escura":
- **Fundo e moldura:** fundo `UI-Background-Rock` e moldura `heavybronze-frame-basic`.
- **Cores:** bordas bronze #A67D45/#CC9957, destaques #FABD5C, títulos no amarelo do jogo #FFD100, texto secundário #A3998A.
- **Fonte:** Friz Quadrata em famílias de fonte próprias, sem alterar as fontes da Blizzard.
- **Formas:** cantos arredondados com `RoundRect.tga` como nine-slice e ícones redondos com a máscara `talents-node-circle-mask` e um aro bronze.
- **Grade:** linhas de 36 px, seções de 34 px e recuo de 18 px para opções-filhas.

É bonito e "do WoW", mas a identidade é deles. A nossa deve ser **parente, não cópia** (ver D2).

### 3.4 Módulos: o que eles fazem e com que técnica

- **Substituem com frames próprios:** quadros de unidade, grupo, raide e chefes, barras de recurso, auras, rastreador de missões, barra de XP e janela de rolagem de saque.
- **Reestilizam os frames da Blizzard:** minimapa, bolsas (combinadas), chat, dicas, barras de ação e medidor de dano.

**Técnicas robustas** (vale reaproveitar):
- `*Base` em sistemas do Edit Mode;
- alpha 0 sem mouse em vez de `Hide`;
- botões "proxy" seguros que clicam no botão real da Blizzard (abas do chat, olho da fila);
- `RegisterStateDriver` para visibilidade;
- cabeçalhos seguros (`SecureGroupHeaderTemplate`) para raide.

**Técnicas frágeis** (evitar):
- sobrescrever o `GetMinimapShape` global;
- `OnUpdate` eterno no minimapa (`Minimap.lua:622`);
- re-nivelar todos os filhos do minimapa a cada 2 s;
- adotar botões alheios por heurística de nome e tamanho;
- editar o `historyBuffer` do chat;
- `UnregisterAllEvents()` permanente em `StatusTrackingBarManager` e `ChatFrame2`;
- `GameEvent.UnregisterInternalEvent` global.

---

## 4. Licenças: o que pode ser reaproveitado

| Item | Licença | Pode? |
|---|---|---|
| Código Lua do FlareUI | MIT (c) 2026 Malkkav | **Sim**, mantendo o aviso de copyright e de permissão no arquivo adaptado |
| `Media/Art`, `Media/Bars`, `Media/Icons` do FlareUI | "Não licenciados para reuso" | **Não** |
| `Media/Panel`, `Media/Borders`, `Media/Masks`, `Media/Radial`, `Media/Auras` do FlareUI | Não estão na exclusão, então caem na MIT | Juridicamente sim, mas **recomendo gerar as nossas**, para ter identidade própria |
| FlareEditMode (cópia da LibEditMode modificada) | Licença própria do p3lim: a modificada só pode circular **sem usar o nome** dela; a original pode ser embutida **sem modificação** | Usar a **LibEditMode original, sem alterar**, se formos pelo Edit Mode |
| Fontes do FlareUI | OFL-1.1, Roboto Apache-2.0 | Sim, com o arquivo de licença junto |
| Ace3, LibSharedMedia | BSD-like / LGPL-2.1 | Sim |
| Atlases e texturas do próprio cliente | Uso dentro do jogo | Sim (é o que todo addon faz) |

---

## 5. Estado atual dos seus addons

### 5.1 Quem roda o quê

| Personagem | Addons de interface |
|---|---|
| Bank-Errupt, Bankk-Rupt, Saurokk-Matosh | ForeverHub, ForeverMap, ForeverGroups (+ HighFidelityWorldMap em dois deles) |
| Aldrich-Duskbane, Eintaur-Blackmane | **Bagnon, BlizzMove, BugSack, Leatrix Maps/Plus**, sem os seus addons |
| Leyrin-Crimfeather | quase tudo desligado (só Leatrix Plus) |
| Todos | DialogueUI, Spoken (tem botão próprio no minimapa), ForeverDungeonJournal |

O FlareUI não está ativo em nenhum personagem. O novo addon precisa funcionar **com ou sem** os módulos do Hub (que se desligam quando o Bagnon e outros estão presentes) e conviver com DialogueUI, Spoken, HighFidelityWorldMap, TalentsForeverBook e GearQuestForever.

### 5.2 Código duplicado entre os três (o que o núcleo absorve)

| # | Peça | Situação hoje |
|---|---|---|
| 1 | Página de opções | Hub e Map são quase clones (mesmas constantes `LEFT 16, COLUMN 300, INDENT 28, ROW 28`); o Groups tem uma cópia parcial |
| 2 | Botão do minimapa | Hub e Groups quase idênticos (31×31, ângulo), com detalhes diferentes (cliques, raio, efeito ao pressionar) |
| 3 | Despachante de eventos e mensagens | Três versões. **A do Groups não isola erros**: um handler com erro para todos os seguintes (`ForeverGroups/Core.lua:40-45,67-73`) |
| 4 | `ns:Defer` | Mesmo nome, três comportamentos: próximo quadro (Hub), atraso por `OnUpdate` (Map), `C_Timer` (Groups) |
| 5 | Widgets | Três conjuntos de caixa de marcar, controle deslizante e ciclo; o Hub tem **dois** visuais (opções antigas e janela do Brilho moderna) |
| 6 | Dicas (tooltips) | Cinco auxiliares diferentes |
| 7 | Posição de janelas | Três formatos; o Hub ainda divide entre `db.positions` e `db.bags.positions` |
| 8 | `Print`, tradução, lançador do compartimento, teste de valor secreto | Repetidos com pequenas diferenças |

### 5.3 Inconsistências visíveis ao jogador

| Tema | Hub | Map | Groups |
|---|---|---|---|
| Janela | `ButtonFrameTemplate` (com e sem retrato) | não tem janela, só decora os frames da Blizzard | `PortraitFrameTemplate`, redimensionável, abas laterais |
| Camada (strata) | HIGH | — | padrão |
| Moldura das caixas | dourada #CCA640 (chat) e bege #9E8F75 (Brilho) | dourada (zoom, marcadores) e **cinza** #B8B8B8 (minimapa) | da Blizzard |
| Borda `UI-Tooltip-Border` | tamanho 12/14 | tamanho 8/10/12 | — |
| Fundo de HUD | preto entre 0.45 e 0.5 | preto 0.55 a 0.85 | — |
| Controle deslizante | aplica ao soltar, sem roda do mouse | aplica a cada mudança, com roda | aplica a cada mudança |
| Som de clique | não | sim | sim |
| `/comando` sozinho | abre opções | abre opções | **abre a janela** |
| Clique esquerdo no lançador | **janela de erros** | opções | janela |
| Dica no compartimento | sim | **não** | sim |
| Tecla de atalho | não | não | sim |
| Prefixo no chat | "ForeverHub" todo ciano | "Forever" ciano + "Map" | "Forever" ciano + "Groups" |
| Paleta | 6 vermelhos, 6 cinzas, 4 verdes e 3 laranjas como hex soltos | idem | idem |

Pontos em comum que ajudam: os três usam a cor de marca **ciano #4FC3F7**, cabeçalhos em `GameFontNormalLarge` com uma linha dourada a 25% e só `FontObject`s da Blizzard. Toda a arte é `.tga`, gerada pelo `ForeverMap/tools/import_icon_sheets.py`, que **escreve nas pastas dos outros dois addons**.

### 5.4 Acoplamentos já existentes

- **O Map depende do Hub por variáveis globais:** `_G.ForeverHub:IsModuleActive("mover")` decide quem move o mapa (`ForeverMap/MapFrame.lua:17-20`); `_G.ForeverHub.Chat:OpenCopy`; e ele adota `ForeverHubMinimapButton` e `ForeverGroupsMinimapButton` em cantos fixos do minimapa quadrado (`ForeverMap/Minimap.lua:600-603`).
- **O Hub expõe o namespace inteiro** como `ForeverHub = ns` (`!ForeverHub/Core.lua:7`), sem API documentada.

O núcleo deve substituir esses atalhos por uma **API pública pequena e versionada**.

---

## 6. Mapa de conflitos

### 6.1 FlareUI × seus addons (caso alguém ligue os dois)

| Área | Gravidade | Motivo |
|---|---|---|
| Minimapa | **Alta** | Os dois (FlareUI e ForeverMap) sobrescrevem `GetMinimapShape`, mudam a máscara e a escala do `Minimap`, escondem e reposicionam o `AddonCompartmentFrame` e **recolhem botões de outros addons**. O MinimapBag do FlareUI adotaria `ForeverHubMinimapButton` e `ForeverGroupsMinimapButton`, porque não batem com nenhum padrão de exclusão (`FlareUI/Modules/MinimapBag.lua:29-30,161-182`) |
| Chat | **Alta** | O FlareUI estaciona o `GeneralDockManager` fora da tela, deixa as abas com alpha 0 e reescreve o histórico; o Hub tem pele, abas e barra próprias |
| Dicas | Média | Os dois recolorem o `NineSlice` do `GameTooltip`; vence quem escrever por último |
| Bolsas | Baixa/média | O FlareUI não reconhece as bolsas do Hub e seus ganchos rodam nos frames escondidos |
| XP, rastreador, saque | Média | Barras de XP duplicadas; o rastreador "estacionado" em escala 0.001 afeta quem ancora nele; o FlareUI tira `START_LOOT_ROLL` globalmente |
| Mover janelas | Baixa | O "Move Any Frame" do FlareUI e o mover do Hub reaplicam posições nos mesmos painéis |

**Recomendação:** o novo addon **substitui** o FlareUI. Se o FlareUI estiver ativo, o núcleo avisa e desliga os módulos conflitantes, como o Hub já faz com Bagnon e BugSack.

### 6.2 Entre os seus próprios addons

- **Lançadores:** três comportamentos diferentes (ver 5.3). O núcleo assume um lançador único.
- **Mapa e mover:** a decisão "quem move o `WorldMapFrame`" hoje passa por variável global. Vira um serviço do núcleo.
- **Recolher botões do minimapa:** hoje é do Map. Vai para o núcleo (ou fica no Map, mas por API).
- **Erros:** o Hub trava `seterrorhandler` (`!ForeverHub/Errors/Grabber.lua:179`) e usa o "!" no nome para carregar antes de todos. O núcleo **não pode** instalar outro capturador; o de erros continua no Hub, ou passa a ser do núcleo, se ele carregar primeiro.

### 6.3 Com outros addons instalados

- **Spoken:** tem botão próprio no minimapa, e o recolhedor precisa tratá-lo bem.
- **HighFidelityWorldMap:** também mexe no mapa-múndi.
- **DialogueUI:** substitui as janelas de diálogo e missão; o tema não deve tentar reestilizá-las.
- **Leatrix Plus:** tem várias opções de interface que se sobrepõem (minimapa, chat, mover); detectar e avisar.

---

## 7. Limitações e riscos do projeto

| # | Risco | Prob. | Impacto | Mitigação |
|---|---|---|---|---|
| L1 | **Escopo:** "toda a UI do jogo" vira um FlareUI de 50 mil linhas | Alta | Alto | Fases (seção 9); o núcleo e os três addons primeiro, quadros de unidade e barras só depois |
| L2 | **Sem teste automático dentro do jogo:** eu não consigo rodar o cliente | Certa | Alto | luacheck (já em `tools/bin`), roteiro de teste manual por fase, medição de desempenho no núcleo (como o `/fui perf`), verificador de taint próprio |
| L3 | **Taint** ao reestilizar frames da Blizzard ou do Edit Mode | Média | Alto | Só sobrepor; métodos `*Base`; nada de escrever em tabelas da Blizzard; testar em combate e em instância |
| L4 | **Migração dos SavedVariables** (posições, minimapa, opções) ao mover código para o núcleo | Alta | Médio | Migrações versionadas (o Map já tem um esquema, `ForeverMap/Core.lua:193-211`) e nunca apagar os dados antigos na primeira versão |
| L5 | **Personagens sem os seus addons** (Bagnon e outros) | Certa | Médio | Núcleo independente: cada página aparece só se o addon dela está ativo |
| L6 | **Desempenho:** temas costumam espalhar `OnUpdate` | Média | Médio | Regra: nenhum `OnUpdate` permanente; medir com `C_AddOnProfiler` antes e depois |
| L7 | **Arte própria:** precisamos gerar moldura, nine-slice, ícones de seção e máscaras | Certa | Médio | O pipeline Python que você já tem (`make_glow_media.py`, `import_icon_sheets.py`) mais os atlases do cliente |
| L8 | **Valores secretos** em tudo o que mostra números de unidade, auras ou chat | Alta | Médio | Uma camada única no núcleo (`ns.Readable`), com técnicas de widget do FlareUI |
| L9 | **Modo controle (Gamepad UI)** trava com `StaticPopup` | Baixa (se não for alvo) | Alto (trava) | Diálogos próprios desde o início, mesmo sem suporte completo a controle |
| L10 | A pendência conhecida do Hub (`FCF_OpenNewWindow`) continua | Certa | Baixo | Fora do escopo do tema; manter documentada |

---

## 8. Decisões a tomar (com recomendação)

**Decididas em 15/11/2026:**
- **D1:** em fases, como na seção 9 (opção b agora, c depois).
- **D2:** visual (a): painéis escuros, filete dourado fino, atlases modernos e ciano #4FC3F7 como destaque.
- **D4:** Edit Mode para os elementos de HUD, mover próprio para as janelas.
- **D8:** comando **`/foui`**.
- **D3:** **um addon só** (sem publicação e sempre com os três em uso). Plano em [PLANO-FOREVERUI.md](PLANO-FOREVERUI.md).
- Sem menu radial. Toda funcionalidade existente é mantida, adaptada e evoluída. Bagnon, BlizzMove, BugSack, Leatrix e afins serão removidos e não são considerados (as seções 5.1, 6.3 e L5 ficam só como registro).

| # | Decisão | Opções | Recomendo |
|---|---|---|---|
| **D1** | **Escopo da primeira versão** | (a) só os três addons: tema, janelas, opções, lançador e minimapa; (b) além disso reestilizar a interface da Blizzard que já é tocada (chat, dicas, bolsas, minimapa, mapa); (c) UI completa como o FlareUI (quadros de unidade, barras de ação, auras, raide) | **(b) em fases, deixando (c) para depois**: entrega o "padronizado" visível sem o custo dos quadros de unidade |
| **D2** | **Identidade visual** | (a) inspirada no Dragonflight/Midnight: painéis escuros quase pretos, filete dourado fino, atlases modernos da Blizzard, ciano #4FC3F7 como cor de destaque da marca; (b) bronze e pedra, parecido com o FlareUI; (c) "Classic": pergaminho e molduras de 2004 | **(a)**: é o que os seus addons já sugerem (filete dourado, ciano) e se diferencia do FlareUI |
| **D3** | **Arquitetura** | (a) núcleo + três addons dependentes (`## Dependencies: ForeverUI`); (b) dependência opcional, com cada addon funcionando sozinho; (c) fundir tudo num addon | **(a)**: um só conjunto de widgets e sem duplicar o código antigo. A dependência garante que o núcleo carregue antes, inclusive antes do `!ForeverHub` |
| **D4** | **Posicionamento** | (a) integrar ao Edit Mode da Blizzard (LibEditMode original); (b) mover próprio (o do Hub, estendido) | **(a) para os elementos de HUD** (XP, desempenho, lembretes, barra de chat) e **(b) para as janelas** (bolsas, Groups, erros), que não são HUD |
| **D5** | **Bibliotecas** | (a) nenhuma, seguindo o estilo atual; (b) Ace3 (AceDB e outras) como o FlareUI | **(a), mais a LibEditMode se D4=(a)**: os seus addons já têm o necessário e ficam mais leves |
| **D6** | **Configurações** | (a) janela própria no estilo do FlareUI (3 colunas, busca, prévia ao vivo) mais a página-ponte em Opções > AddOns; (b) continuar só no painel da Blizzard | **(a)**: é o maior ganho de experiência |
| **D7** | **Perfis** | (a) perfis com exportar e importar e escolha por personagem (via GUID); (b) só conta inteira, como hoje | **(a)**, já planejado em `MELHORIAS.md` |
| **D8** | **Nome e prefixo** | ForeverUI (`/fui` está em uso pelo FlareUI) | **ForeverUI** com `/forever`, `/fu` ou `/fui`, a confirmar com você |
| **D9** | **Erros e posição na carga** | O capturador de erros fica no Hub ou vai para o núcleo | Vai para o núcleo **se** D3=(a): é infraestrutura comum e precisa carregar primeiro |
| **D10** | **Suporte ao controle (Gamepad)** | (a) completo como o FlareUI; (b) só não travar | **(b)** agora, (a) depois |

---

## 9. Proposta de fases (depende das decisões)

| Fase | Entrega | Critério de pronto |
|---|---|---|
| **0. Fundação** | Addon núcleo: carregamento com checagem, eventos com isolamento de erro, fila fora de combate, `Defer` único, tradução com fallback, dados com migrações e GUID, API pública versionada, luacheck, medição de desempenho | Os três addons carregam com o núcleo sem mudança visível |
| **1. Sistema de design** | Tokens (cores, fontes, espaçamentos, bordas, sons), arte própria (moldura, nine-slice, ícones), biblioteca de widgets (janela, aba, botão, caixa de marcar, controle deslizante com número livre, menu, cor, texto, lista virtualizada, dica, diálogo seguro) | Uma página de "amostras" com todos os widgets em todos os estados |
| **2. Hub de configurações e lançador** | Janela de opções declarativa com busca e prévia; página-ponte; um botão de minimapa e uma entrada no compartimento para tudo; tecla de atalho; `/comando` padronizado | As páginas dos três addons migradas para o formato declarativo |
| **3. Migrar janelas** | Bolsas, banco, erros, reabastecer, copiar chat, Brilho, janela do Groups e painéis do Map com o novo visual | Mesmas funções de antes, só o visual muda; migração de posições sem perda |
| **4. Reestilizar a interface da Blizzard** | Dicas, chat (unificar com o ChatSkin), minimapa (unificar Map e Hub), menus | Sem taint em combate e instância, medido |
| **5. Expansão (opcional)** | Barras de ação, XP, quadros de unidade e outros, se D1=(c) | — |

---

## 10. O que copiar do FlareUI (lista objetiva)

1. **`LoadCheck`**: avisa quando a instalação está pela metade.
2. **Botão seguro de recarregar** (R1) e diálogos com botões seguros para ações protegidas.
3. **Registro declarativo de opções:** `Row{key, kind, path, parent, reload, apply, disabled}`, com o texto separado do código.
4. **Busca** que ignora acentos, com sinônimos e "pular e destacar".
5. **Prévia sem gravar** e o recarregar comparado com o início da sessão.
6. **Exportação de perfil por diferença** (CBOR + Deflate + Base64), com limites ao importar.
7. **Dados por GUID.**
8. **Técnicas anti-taint:** `*Base`, alpha 0 em vez de `Hide`, botões proxy seguros e `RegisterStateDriver`.
9. **Técnicas para valores secretos** (curvas e `StatusBar`).
10. **Medição** com `C_AddOnProfiler` e o registro de erros por versão.
11. **Ajuste de texto para tradução:** quebra e depois reduz até 0.7, com famílias de fonte próprias.

## 11. O que não copiar

1. Visual misturado (controles da Blizzard sem tema ao lado de caixas próprias).
2. Cores espalhadas e duplicadas. Teremos **um** módulo de tokens.
3. Arquivos gigantes (`Core.lua` com 2.5 mil linhas, `UnitFrames.lua` com 5.5 mil).
4. Módulos sem caminho de desligar; ordem de início indefinida.
5. `OnUpdate` permanentes; varreduras periódicas do minimapa; adoção heurística de botões alheios sem opção de recusar.
6. Sobrescrever funções globais (`GetMinimapShape`), a não ser num lugar só, de propósito e documentado.
7. Namespace inteiro exposto como global.

---

## Anexo A: tokens visuais atuais (ponto de partida para o sistema de design)

| Uso | Seus addons | FlareUI |
|---|---|---|
| Destaque da marca | ciano #4FC3F7 | — |
| Título | amarelo do jogo #FFD100 (`GameFontNormal*`) | #FFD100 |
| Filete e borda fina | dourado #CCA640 a 0.9 | bronze #8C6B3D (repouso), #FABD5C (foco) |
| Moldura de janela | `ButtonFrameTemplate` / `PortraitFrameTemplate` | atlas `heavybronze-frame-basic` |
| Fundo de painel | preto 0.45 a 0.85 | pedra + degradê #161310 → #040404 |
| Texto secundário | cinza 0.75 #BFBFBF | #A3998A |
| Seleção | dourado 1,0.82,0.2 a 0.14 | degradê laranja-bronze + barra de 3 px #FFCC61 |
| Fonte | `FontObject`s da Blizzard | Friz Quadrata em famílias próprias |
| Grade das opções | linha 28, recuo 28, coluna 300 | linha 36, seção 34, recuo 18 |
