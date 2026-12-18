# R65 — Agente B: mapa-múndi próprio (MAPA-12, MAPA-04, MAPA-08)

Nada disto foi testado no jogo. Verificação: `tools\bin\luacheck.exe . -q` dá 0 warnings e 0 errors nos meus
arquivos. No total são 9 warnings, todos em arquivos de outros agentes (abaixo). `python -I tools/check_strings.py`
dá 1677 chaves e 0 "defined twice". Nenhuma string nova.

A ordem pedida foi seguida: primeiro a divisão, depois as duas mudanças.

## 1. MAPA-12: `Map/OwnMap.lua` dividido (só movimento de código)

O arquivo tinha 1.911 linhas e agora são cinco. O corte foi feito por script, por faixas de linhas do original.
Depois, uma comparação linha a linha mostrou que só mudaram as referências entre arquivos (listadas abaixo).

| Arquivo | Linhas | Conteúdo |
|---|---|---|
| `Map/OwnMap.lua` (núcleo) | 876 | Geometria (`Place`, `ViewRect`, `Replace`), áreas de missão (`DrawAreas`), cursor, rótulo sob o cursor (`AreaAt`, `ShowLabel`, `UpdateHover`), personagem e grupo, zoom/arrastar/seguir/clique, `OnUpdate`, `Create`, `OpenZoom`, `LoadMap`, `Switch`, `Apply`, `Toggle`, `Setup`, `MAP_EXPLORATION_UPDATED`, `PLAYER_LEVEL_UP`, Login |
| `Map/OwnMapArt.lua` (novo) | 334 | Ladrilhos, peças exploradas, mapa sem névoa, cores de nível, realce sob o cursor, áreas por hover, luz da história |
| `Map/OwnMapForeign.lua` (novo) | 253 | Quadros de outros addons levados ao nosso mapa (`Adopt`, `FindForeign`, `ReleaseForeign`) e a linha "marcadores em X" |
| `Map/OwnMapPins.lua` (novo) | 476 | Os quatro provedores (Quests → **`LogQuests`**, `MiniQuests`, `POIs`, `Waypoint`), `SelectedMoved`, `QuestLogSettled` e os eventos deles |
| `Map/OwnMapCrumbs.lua` (novo) | 184 | As nossas migalhas (e o menu novo, seção 3) |

- **Estado compartilhado:** `ns.OwnMapState` (`S`), o mesmo padrão de `ns.MinimapState`.
  - O núcleo publica os quadros (`S.view`, `S.canvas`, `S.art`, `S.highlight`), o mapa do jogo (`S.map`,
    `S.scroll`, `S.gameCanvas`), `S.hover` e `S.Size`.
  - As partes publicam suas funções (`S.LoadArt`, `S.LoadExplored`, `S.LightStory`, `S.LightStoryAt`,
    `S.UpdateHighlight`, `S.UpdateHoverOverlays`, `S.AreaLevel`, `S.LevelInColor`, `S.CreateForeignHint`,
    `S.ForeignTick`, `S.FindForeign`, `S.ReleaseForeign`).
  - `mapID` e `active` são lidos por `OwnMap:MapID()` e `OwnMap:IsActive()`.
  - A API pública de `ns.OwnMap` não mudou. `ForeignFrames` agora fica em `OwnMapForeign.lua`.
- **Mudanças pequenas no caminho:**
  - `lastHighlight = nil; highlight:Hide()` virou `S.UpdateHighlight(nil)`, que é o mesmo código.
  - O `foreignWait` do `OnUpdate` virou `S.ForeignTick(elapsed)`.
  - A criação do cartão da linha de marcadores virou `S.CreateForeignHint(top)`, chamado no mesmo ponto do `Create`.
- **Ordem dos provedores preservada:** `OwnMapPins.lua` entra logo depois do núcleo, antes de `Map\Quests.lua`.
  - O `provider.index` dá a chave dos agrupamentos, por isso a ordem importa.
- **TOC** (`!ForeverUI.toc`): depois de `Map\OwnMap.lua` entraram `Map\OwnMapArt.lua`, `Map\OwnMapForeign.lua`,
  `Map\OwnMapPins.lua` e `Map\OwnMapCrumbs.lua`. **Quatro arquivos novos: é preciso reiniciar o jogo.**
- Também mudou um comentário em `Map/Pins.lua` (`trackContext`: "see LogQuests:IsTracked, OwnMapPins.lua").

## 2. MAPA-04: entradas dos provedores estáticos guardadas por mapa

**`Map/Pins.lua`**
- `Pins:Remember(provider, [variant])` (~724) envolve o `Collect` do provedor. As entradas de um mapa são feitas
  uma vez e devolvidas iguais (as mesmas tabelas) aqui e no minimapa.
  - `variant(provider, mapID, info, context)` separa as entradas de um mesmo mapa (lado, rastreio...). Se ela
    devolver `nil`, nada é guardado.
  - Se o `Collect` devolver `false`, aquele mapa é "ao vivo" e também não é guardado.
  - Limite: `KEEP_MAPS = 16` mapas por provedor; acima disso, tudo é solto.
  - **A interface dos provedores não mudou.** O `Map/Minimap/Pins.lua` continua chamando `provider:Collect`.
  - O `AddCandidate` do minimapa grava `provider`, `wmap`, `wx` e `wy` na entrada. Com tabelas guardadas isso
    continua certo: `wmap` só é preenchido quando falta, com o mesmo mapa da chave, e é o mesmo valor que
    `Target()` usaria.
  - Nenhum outro addon registra provedores. Os pinos do DungeonJournal são quadros adotados (`OwnMapForeign`),
    não provedores. Não houve motivo para parar.
- `Pins:MarkDirty([provider])` (~756): com provedor, solta só a memória dele; sem provedor (mudança de opção),
  solta a de todos. O resto do comportamento é o mesmo (`PinsDirty`, refresh em 0,2 s).
- `Pins:RefreshProvider(provider)` (~677): recoleta só um provedor, mantém as outras entradas, roda
  `DropYielding()` e faz o `Layout`.
  - Vale só para provedor com `yieldToEntries`. Para os outros vira um `Refresh` inteiro, porque uma entrada que
    cede lugar e foi descartada só volta com a coleta toda.
  - `DropYielding`, `yieldToEntries` e o anel só no pino mais próximo (`UpdateWaypoint`, `NEAR`) estão intactos.
  - O laço de coleta virou `CollectFrom` (~645), usado pelos dois caminhos.

**`Map/OwnMapPins.lua`**
- `WaypointChanged` chama `RefreshWaypoint` (~407), que coleta só o `Waypoint` com `Pins:RefreshProvider`.
- Continua havendo um único adiamento `"ownMapPins"` de 0,3 s (`RunRefresh`/`QueueRefresh`, ~26-41). Se um
  refresh inteiro também estiver pendente, ele ganha. Antes, cada mudança de destino recoletava tudo.

**Provedores guardados e o que invalida cada um**

| Provedor | Onde | Variante | Solto por |
|---|---|---|---|
| Masmorras, Píeres | `Points.lua:124, 181` | — | opções (`MarkDirty()`) |
| Mestres de voo | `Points.lua:257` | lado | `ReadKnownFlights` → `MarkDirty(Flights)` (`:292`) |
| Cemitérios | `Death.lua:107` | — | opções. A lista do próprio jogo (campos de batalha) devolve `false`: lida a cada vez |
| Convergências | `Convergences.lua:104` | lado | opções |
| Serviços (minimapa) | `Services.lua:217` | lado + tipos rastreados (`TrackedServiceKeys`) | a variante muda sozinha com o rastreio |
| Serviços (mapa) | `Services.lua:253` | lado | opções (`svc_*`, `mapServices`) |
| Coleta | `Gathering.lua:261` | "só os meus": tipos que o personagem coleta | lugar aprendido, limpar e as caixas da aba → `MarkDirty(Provider)` |
| Quem dá missão | `Quests.lua:518` | entregas que o jogo marca: `"n"` na zona vizinha, senão os questIDs de `QuestsOn(mapID)` | todos os `MarkDirty(Quests)` do arquivo (carga, combate, `Reset`, log, `Changed`) |

- **Não guardados** (dinâmicos ou pequenos): Corpo/MiniCorpo, Raros, Marcadores, Direções, `LogQuests`,
  `MiniQuests`, `POIs`, `Waypoint` e `WorldObjects` (DungeonMap).
- Esses agora soltam só a própria memória, para não derrubar a dos estáticos:
  - Raros: `Rares.lua:103`, `Provider` declarado antes de `Changed`;
  - Marcadores: `Markers.lua:74`, idem;
  - Morte: `Death.lua:202`, `MarkDirty(Corpse)`.
- Descartei guardar também os Marcadores: a lista é curta e o escopo (conta ou personagem) muda.

## 3. MAPA-08: menu das zonas irmãs nas migalhas (`Map/OwnMapCrumbs.lua`)

Uma migalha cujo mapa tem irmãos ganha uma seta no fim, como nas migalhas do jogo.
- **Visual:** chevron do tema apontando para baixo atrás de um filete `rimSoft`. É uma `UI.IconButton` "ghost" de
  `T.size.controlSmall`, e a migalha fica mais larga nessa medida (`ARROW_W`, linha 28; rótulo centrado na parte da
  esquerda, em `CrumbOnState`).
- **Clique na seta** (`OpenSiblings`, linha 82): abre `MenuUtil.CreateContextMenu`, a receita de menu do addon,
  vestida por `Blizzard/Menus.lua`.
  - Título: o nome do mapa pai.
  - Os irmãos aparecem em ordem alfabética sem acento (`F.Fold`), cada um como `CreateRadio`, com o mapa da
    migalha marcado.
  - O clique abre o mapa no nosso (`OwnMap:ShowMap`) e fecha o menu.
- **Quais irmãos** (`Siblings`, linha 44): os filhos diretos do pai (`C_Map.GetMapChildrenInfo(pai)`) filtrados
  por `C_Map.IsMapValidForNavBarDropdown`; sem essa API, os do mesmo `mapType`. A lista é lida uma vez por pai.
  - A seta só aparece com dois irmãos ou mais, incluindo a própria migalha.
- A migalha atual continua desligada (estilo `selected`), mas a seta dela funciona, como no jogo.
- O clique na migalha não mudou: abre aquele mapa.

## 4. Roteiro de teste no jogo (reiniciar o jogo: arquivos novos)

| ID | Onde | O que fazer e o que esperar | |
|---|---|---|---|
| R65-B-01 | Mapa próprio | Reiniciar o jogo e abrir o mapa: arte, névoa, cores de nível, rótulo sob o cursor e marcas do grupo como antes; nenhum erro em `/foui debug` | ⬜ |
| R65-B-02 | Mapa próprio, zona com Spoken Places | Passar o mouse numa área com história: nome em ciano, luz na peça e dica; o clique abre a história | ⬜ |
| R65-B-03 | Mapa próprio + DungeonJournal | Marcadores do DJ no mapa próprio; navegar para outra zona: a linha "marcadores em X" acima da linha de níveis | ⬜ |
| R65-B-04 | Mapa próprio | Missões do registro: selecionar e rastrear com Shift+clique no distintivo; o passo da missão selecionada em outro mapa continua aparecendo | ⬜ |
| R65-B-05 | Mapa próprio, continente com muita coleta | Abrir, dar zoom e trocar de zona e voltar: os mesmos pinos (masmorras, píeres, voos, cemitérios, coleta, quem dá missão) de antes; menos pico em `/foui cpu` | ⬜ |
| R65-B-06 | Mapa próprio | Ctrl+clique para marcar um destino: o anel aparece no pino mais próximo e o pino extra do destino só onde não há pino; desmarcar some | ⬜ |
| R65-B-07 | Coleta | Colher uma erva com o mapa aberto na zona: o pino novo aparece (a memória da coleta é solta) | ⬜ |
| R65-B-08 | Quem dá missão | Aceitar, completar e entregar uma missão: os "!"/"?" do mapa e do minimapa mudam como antes | ⬜ |
| R65-B-09 | Opções do mapa / filtro | Desligar e religar Masmorras, Serviços (um tipo), "Só os meus" da coleta: os pinos somem e voltam na hora | ⬜ |
| R65-B-10 | Minimapa | Mudar o rastreio de um serviço (ferreiro, estalajadeiro): o pino do minimapa aparece e some | ⬜ |
| R65-B-11 | Mestre de voo | Falar com um mestre de voo novo: o voo cinza do mapa vira colorido | ⬜ |
| R65-B-12 | Migalhas do mapa próprio | Numa zona: a migalha da zona e a do continente têm a seta; a seta abre a lista dos irmãos com o atual marcado; escolher um abre a zona no nosso mapa | ⬜ |
| R65-B-13 | Migalhas | Mapa de cidade e mapa-múndi: seta só onde há irmãos; o texto continua centrado e as migalhas não se sobrepõem | ⬜ |

## 5. APIs do cliente

- `C_Map.IsMapValidForNavBarDropdown(uiMapID)`: confirmada em
  `temp/jogo/codigo/addons/blizzard_apidocumentationgenerated/mapdocumentation.lua:548`. Uso com `pcall` e caminho
  alternativo.
- `C_Map` já está em `read_globals`, então o `.luacheckrc` não mudou.
- O `WorldMapNavBar` do jogo não foi extraído (só `navigationbar.lua`, que monta o menu com `listFunc`). O filtro
  pelo `IsMapValidForNavBarDropdown` segue a API documentada.

## 6. Pendências, riscos e pedidos fora do escopo

- **Risco (MAPA-04):** a variante de "quem dá missão" usa os questIDs que o jogo mostra no mapa.
  - Se as entregas marcadas pelo jogo mudarem sem nenhum evento que chame `MarkDirty(Quests)` e sem mudar essa
    lista, o "?" duplicado pode ficar até o próximo evento de missão.
  - Coberto pelo roteiro R65-B-08.
- **Fora do escopo (só observação):** `Map/Directions.lua` (`DYNAMIC_GOSSIP_POI_UPDATED`) e `Map/DungeonMap.lua:1010`
  chamam `Pins:MarkDirty()` sem provedor, o que solta a memória de todos.
  - Funciona, mas pode passar o provedor (`Pins:MarkDirty(Directions)`, `ns.Pins:MarkDirty(WorldObjects)`).
  - `Map/Settings.lua` e `Map/MapFilter.lua` também chamam sem provedor. Para opções isso está certo.
- **CVars gravados direto (não migrei, como pedido):**
  - `Map/MapFrame.lua:56` e `:61`: `C_CVar.SetCVar("mapFade", "0"/"1")` em `MapFrame:ApplyGameFade`;
  - `Map/QuestLog.lua:119`: `SetCVar("QuestTextContrast", was)` em `GiveBackContrast`.
- **Warnings do luacheck em arquivos de outros agentes:**
  - `Map/WorldMarker.lua`: `C_Navigation` indefinido (7×);
  - `Widgets/Input.lua:163`: `strlenutf8` indefinido (2×).
- Outros agentes também mexem em `Map/Minimap/Pins.lua`. O `AddCandidate` continua igual, o que conferi.
- **Maquete desatualizada:** `docs/interfaces/mapa-mundi.html`, comentário das linhas 23-26 e a fileira `.crumbs`.
  - Hoje diz que só as migalhas do jogo vestidas têm a seta do menu "na atual" e cita "OwnMap.lua, CRUMB_*".
  - Agora as nossas também têm a seta em toda migalha com irmãos, em `Map/OwnMapCrumbs.lua`. Vale incluir um
    marcador para o menu de irmãos.
- `docs/revisao-2026-12-16/07-mapa.md`: MAPA-04, MAPA-08 (menu) e MAPA-12 aplicados. O visual das migalhas já
  estava feito antes desta rodada.
