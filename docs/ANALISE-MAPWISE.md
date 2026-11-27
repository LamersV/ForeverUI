# Análise do MapWise (3.0.11): mapa e minimapa

26/11/2026. O MapWise (MaeX78) é feito para este mesmo cliente (`## Interface: 16001`, `X-WoW-Flavor: Forever`). Ele tem cerca de 57,9 mil linhas de Lua (8,4 MB), 31 MB de TGA e 720 BLP de masmorras: 190 MB no total. O nosso `Map/` tem cerca de 13,9 mil linhas, sem contar `Map/Data/`.

O foco desta análise é o mapa e o minimapa: áreas de missão, ícones, zonas e pinos. Li por inteiro estes arquivos dele: `NativeMap`, `Map`, `Minimap`, `Providers`, `QuestPlaces`, `QuestPresentation`, `QuestMapClick`, `PaperAtlasQuests`, `PinGuard`, `IconAppearance`, `MapLabels`, `RareLocations`, `Reveal`, `Integration` (início) e `Explore` (zoom, seguir, zona da missão). Do resto, li os trechos. As APIs citadas foram conferidas nos arquivos do cliente extraídos com `tools/game/casc.py`:

- `Blizzard_APIDocumentationGenerated/MinimapDocumentation.lua`, `QuestLogDocumentation.lua` e `MapDocumentation.lua`;
- `Blizzard_SharedMapDataProviders/QuestBlobDataProvider.lua`.

O que está marcado como **(suposição)** não foi conferido no jogo.

## Resumo

1. **Só ideias.** O MapWise não tem licença própria, e cada arquivo e cada função levam um carimbo `--[[MapWise / MaeX78 | MWP1:<id>:<hash>]]`, uma impressão digital para rastrear cópias. Vale a mesma regra do DaylightUI: nada de código, arte ou textos dele. Os dados de terceiros que ele embute (QuestieDB, OpenMap, ClassicDungeonMaps, CMaNGOS) vêm da fonte original, nunca da cópia dele.
2. **A arquitetura é a oposta da nossa.** O MapWise vive dentro do `WorldMapFrame`: pilota a câmera do jogo, grava campos nos pinos e nas tabelas do jogo e troca métodos dos pinos. Boa parte do código dele existe para conviver com isso: `PinGuard`, `PvPGuard`, as esperas de combate e o `QuestDetailLayout`, que redimensiona o painel de missões do jogo. Nós desenhamos o nosso mapa por cima do dele. **Mantenha a nossa escolha** (seção 5).
3. **Ele está à frente nos dados de lugares.** Lê o QuestieDB em tempo de execução: onde ficam os objetivos de cada missão, rotas de patrulha, ervas, minérios, cardumes, todos os pontos de cada raro e o saque dele. É aqui que estão as melhores ideias (seção 2).
4. **Duas falhas reais no nosso código apareceram na comparação** (seção 1):
   - no nosso mapa, a missão selecionada perde o ponto de passagem para outra zona, que o mapa do jogo mostra;
   - os pinos do minimapa param na fronteira da zona e não se agrupam.
5. **Nas áreas de missão, o nosso é melhor.** Ele desenha as áreas das zonas vizinhas lendo `GetQuestsOnMap` de outro mapa sem apontar os dados. Pelo nosso teste de 18/11, o jogo responde com as missões do mapa guardado. Dele só vem uma ideia: `IsInsideQuestBlob` (2.5).
6. **Este cliente tem APIs que não usamos:**
   - `C_Minimap.GetViewRadius`, `C_Minimap.GetUiMapID` e `C_Minimap.IsInsideQuestBlob`, mais o evento `PLAYER_INSIDE_QUEST_BLOB_STATE_CHANGED`;
   - `C_QuestLog.GetNextWaypointForMap`, `GetNextWaypointText` e `GetDistanceSqToQuest`.

## Aplicado em 27/11/2026 (roteiro R23 em `FUNCIONALIDADES.md`)

**Decisão do usuário:** nada do QuestieDB, nem lido em tempo de execução nem convertido; ele e o MapWise serão desinstalados. Por isso, 2.1, 2.2, 2.3 e a busca da seção 4 ficam **descartados**. O foco é a arquitetura do nosso mapa e do nosso minimapa.

| Item | Onde ficou |
|---|---|
| 1.1 Ponto de passagem | `Map/QuestAreas.lua` (`WaypointOn`: lido direto quando os dados do jogo estão no mapa; senão, no mesmo snapshot do `QuestsOn`, que agora guarda o passo da missão selecionada). `Map/OwnMap.lua`: selo da missão no passo (`SelectedStep`) no mapa e no minimapa; a chave do `QuestLogSettled` e do `SelectedSpot` inclui o passo; `SUPER_TRACKING_CHANGED` refaz os pinos |
| 2.6 Tooltip | `Map/OwnMap.lua` (`Quests:Tooltip`): `GetNextWaypointText` no selo do passo e os itens de saque que faltam (`GetQuestLogItemDrop`) |
| 1.2 Zonas vizinhas | `Map/Minimap/Pins.lua` (`Neighbors`, `CollectZone`): as zonas do mesmo continente a menos do alcance máximo do minimapa (~810 jardas), calculadas uma vez por zona. Os provedores recebem `context.neighbor` (documentado em `Map/Pins.lua`): corpo e direções ficam de fora, e os objetivos e entregas das vizinhas não leem os dados de missão do jogo (`Map/Quests.lua`, `MiniQuests`). Um lugar da vizinha no mesmo ponto de um já incluído não entra de novo |
| 1.3 Agrupamento no minimapa | `Map/Minimap/Pins.lua` (`UpdatePins`): os lugares de um mesmo provedor que se agrupam (`cluster` ou `clusterKey`) a menos de 0,8 pino viram um pino com o número; o tooltip lista todos. Só repinta quando muda o que o pino mostra |
| 1.4 `GetViewRadius` | `Map/Minimap/Pins.lua` (`GameDiameter`, `LiveDiameter`): a resposta do jogo é usada quando fica a até um quinto da tabela, senão vale a tabela. As razões do ping (`Minimap/Zoom.lua`, `OwnMinimap.lua`) usam `GameDiameter`. Diagnóstico: `/foui map raio` |
| 2.5 Dentro da área | `Map/QuestAreas.lua`: `PLAYER_INSIDE_QUEST_BLOB_STATE_CHANGED` + leitura inicial por `IsInsideQuestBlob`. As missões em cuja área você está entram no foco (o foco agora é uma lista e um conjunto, sem limite de dois). Som `notice` (`Theme/Tokens.lua`), por opção, no máximo um a cada 5 s |
| 2.7 Opacidade | `pinAlpha` (mapa) e `miniPinAlpha` (minimapa), em `Map/Settings.lua` |
| 2.8 Último zoom | `Map/OwnMap.lua`: ao fechar numa zona ou cidade onde você está, guarda o zoom (`mapLastZoom`); ao abrir com o mapa inteiro, volta a esse zoom em volta de você (`mapOpenZoom`, ligada por padrão) |
| 3 Pinos à vista | `Map/Pins.lua`: o layout monta "lugares" (`slots`); só os da vista mais meia vista em volta recebem pino (`Place`). Um arrasto ou o seguir só refaz quando a vista sai dessa área (`Pins:Pan`, chamado pelo `Place` do `OwnMap`); o zoom deslizando (`Rescale`) refaz a cada quadro. O mapa do jogo continua com todos (ele se move sem avisar). `ShowPin` só repinta quando muda o que o pino mostra |
| 2.4 Nível de pesca | `Map/ZoneLevels.lua` (`FISHING`, `FISHING_AREAS`): a tabela do próprio Forever, passada pelo usuário (mínimo e "sem fugas" por zona, inclusive Zephras e Riverglades). As subzonas com faixa própria (Ilha Jaguero, Baía das Tempestades, Garra de Hetaera, Caverna de Barbascama, Lago Jademir) vão por ID da AreaTable, com o nome que o jogo dá. A cor segue a perícia de Pesca do personagem. Opção `zoneFishing` |

## 1. Falhas no nosso código (resolver primeiro)

### 1.1 Nosso mapa perde o ponto de passagem da missão selecionada

- **O que o jogo faz.** `questdataprovider.lua:145-153`: para a missão selecionada (ou a dos detalhes abertos), o jogo pede `C_QuestLog.GetNextWaypointForMap(questID, mapID)`. Quando o objetivo fica em outra zona, ele põe um pino no ponto de passagem (o mestre de voo, o barco, a saída da zona). O tooltip desse pino diz o que fazer (`GetNextWaypointText`, linha 249).
- **O que nós fazemos.** `Map/OwnMap.lua:932-969` (`QuestsShown` e `Quests:Collect`) lê só `QuestAreas.QuestsOn`, ou seja, `GetQuestsOnMap`. Com o nosso mapa ligado, o mapa do jogo fica escondido, e esse pino some. **É uma perda em relação ao mapa do jogo.**
- **Cenário.** Missão selecionada em Westfall, jogador em Elwynn, mapa aberto em Elwynn. O mapa do jogo mostra o caminho para a fronteira; o nosso não mostra nada.
- **Correção:**
  - em `Quests:Collect`, se a missão selecionada não está na lista, pedir `GetNextWaypointForMap(selecionada, id)` e adicionar uma entrada com `waypoint = true`;
  - no `Quests:Tooltip`, acrescentar `GetNextWaypointText` quando a entrada for um ponto de passagem;
  - o mesmo no `MiniQuests` do minimapa. O nosso `OwnMinimap.lua:503` já usa `GetNextWaypoint`, mas só para a seta.
- **Esforço:** pequeno. É o item de maior valor por linha de código.

### 1.2 Os pinos do minimapa param na fronteira da zona

- **Onde.** `Map/Minimap/Pins.lua:340-371` (`RebuildPins`) junta os candidatos só de `ZoneMap()`, a zona onde você está. Os candidatos já ficam em coordenadas do mundo (`WorldPos`), então mostrar os de outra zona não exige nenhuma conta nova.
- **Cenário.** Perto da fronteira de Elwynn com Westfall, o mestre de voo ou a entrada da masmorra do outro lado não aparecem no minimapa. Só aparecem depois do `ZONE_CHANGED_NEW_AREA`.
- **No MapWise.** `Minimap.lua` guarda os pontos em células de 512 jardas no espaço do mundo e consulta só as células em volta: "including across zone borders".
- **Correção:**
  - junte também as zonas vizinhas: as do mesmo continente cujo retângulo no mundo fica a menos de ~600 jardas do retângulo da zona atual. Calcule isso uma vez por zona e guarde;
  - o filtro `NEAR_MARGIN` que já existe continua limitando o trabalho por quadro;
  - o custo extra fica só no `RebuildPins`, que já é adiado e só roda quando a zona muda.

### 1.3 Pinos do minimapa sem agrupamento

- **Onde.** `Map/Minimap/Pins.lua:237-283`: um pino por candidato, e `pin.list` com uma entrada só. Numa cidade, os pinos de estalajadeiro, banqueiro, correio e instrutores se sobrepõem. Só o de cima recebe o mouse, e o tooltip mostra um lugar só.
- **No MapWise.** Agrupa por células de 18 px na tela, com um número de quantos lugares há e o tooltip com os outros nomes.
- **Correção:**
  - aplique ao minimapa a mesma regra do mapa (`Pins.lua`, `NearGroup`/`AddGroup`), só sobre os candidatos próximos;
  - para não refazer os grupos a cada quadro andando, agrupe quando o conjunto de visíveis mudar ou a cada ~0,25 s. Entre um agrupamento e outro, só mova os grupos;
  - o tooltip passa a listar `pin.list` inteiro, como no mapa.

### 1.4 A escala do minimapa vem de uma tabela fixa

- **Onde.** `Map/Minimap/Pins.lua:22-60`: `OUTDOOR`/`INDOOR` em jardas (valores do Classic) e a lista `UNDERGROUND` (Undercity), feita à mão depois que os pinos apareceram a dois terços da distância.
- **O cliente tem `C_Minimap.GetViewRadius()`** (retorna jardas, `MinimapDocumentation.lua`). O MapWise usa essa função em todas as projeções do minimapa (`Minimap.lua:141`, `MinimapRoute.lua:299`). Há também `C_Minimap.GetUiMapID()`, o mapa que o minimapa está mostrando.
- **Correção:** nos zooms do jogo, usar `2 * GetViewRadius()` e deixar a tabela como reserva. Os nossos zooms além do jogo (`EXTRA_OUT`) continuam nossos. Assim, outros lugares subterrâneos que o jogo desenha em escala de interior passam a dar certo sem uma lista.
- **Teste (suposição: os valores batem):** `/dump C_Minimap.GetViewRadius()` em cada zoom, ao ar livre, dentro de uma construção e em Undercity, comparado com `Diameter()/2`.

## 2. Funcionalidades recomendadas

### 2.1 Onde fazer cada missão (descartado em 27/11: sem QuestieDB)

- **No MapWise** (`QuestPlaces.lua`, `QuestData.lua:92`):
  - com uma missão selecionada no registro, uma barra "Pegar / Objetivos / Entregar / Tudo" marca no mapa os lugares conhecidos de cada fase;
  - os objetivos são os pontos de nascimento dos NPCs, os objetos e as fontes de cada item pedido;
  - mostra também as rotas de patrulha dos NPCs-alvo (campo `waypoints` do QuestieDB), desenhadas como linhas;
  - quando a missão começa por um item, avisa;
  - quando o banco não tem o lugar, usa o ponto do jogo (`GetNextWaypoint`).
- **Para nós:**
  - completa as áreas do jogo nas missões sem área (suposição: há muitas no Forever. Conte com `/foui map areas` quantas missões do registro ficam com "−");
  - dá o alvo exato quando a área é grande;
  - mostra o caminho de NPCs que andam.
- **Fonte.** O QuestieDB 1.1.6 (versão Forever) está instalado e expõe `_G.LibQuestieDB`:
  - `RequireContract`, `flavor.name == "Forever"`, `Npc/Object/Item/Quest.Get(id, campo)` e `GetAllIds`;
  - os dados ficam nos metadados do TOC (modo "baked"), lidos sob demanda, com pouca memória.
  - Lido em tempo de execução, **nada do GPL entra no nosso repositório**, que é público.
- **Decisão sua:** ler o QuestieDB em tempo de execução (dependência opcional, `OptionalDeps`, recurso desligado sem ele) ou converter como fizemos com `Map/Data/Services.lua`. **Recomendo em tempo de execução:** sempre atualizado, sem arquivo gerado.
- **Desenho.** Um provedor novo, `Map/QuestPlaces.lua`, com os nossos pinos e os nossos ícones pintados (início, objetivo, entrega). A barra de fases fica no `QuestLog.lua`, ao lado dos detalhes. Para as rotas, use `CreateLine` no canvas do nosso mapa, com recorte pela janela visível (a ideia do recorte Liang-Barsky).
- **Esforço:** médio. Precisa de uma camada `ns.QuestieDB` com `pcall` e conferência do contrato.

### 2.2 Raros do banco de dados, com todos os pontos (descartado em 27/11: sem QuestieDB)

- **No MapWise** (`RareLocations.lua`, `Providers.lua:127-233`):
  - raros (`rank` 2 ou 4) com todos os pontos de nascimento conhecidos e um símbolo só no mapa;
  - com o mouse em cima, os outros pontos aparecem como sinais apagados;
  - mostra o saque próprio do raro: itens verdes ou melhores que só ele derruba (armas, armaduras, receitas, sem fonte de missão, vendedor ou objeto).
- **Para nós.** Junte isso ao `Map/Rares.lua`, que hoje só conhece os raros que o personagem já viu. O símbolo do banco vira "visto há X" quando houver avistamento.
- **Desempenho.** A busca do saque varre todos os itens do banco: rode numa corrotina com orçamento por quadro (~1,5 ms, como o `DemandData:Checkpoint` dele), só depois que o mapa abrir e fora de combate. **Nunca no login.**

### 2.3 Coleta: ervas, minérios e cardumes (descartado em 27/11: sem QuestieDB)

- **No MapWise:** os pontos do QuestieDB por zona, com um botão para cada recurso no mapa e no minimapa. As várias versões de objeto de uma mesma erva viram um destino só (`HerbRecord`).
- **Para nós:**
  - filtrar pelo nível da profissão do personagem (o `Quests.lua` já lê as profissões);
  - decidir como convive com o `ownMinimapTracking`: hoje, com a magia de rastrear ligada, o minimapa volta a ser o do jogo. Sugestão: no minimapa, os pontos do banco só aparecem com o rastreamento do jogo desligado. No mapa, sempre que o botão estiver ligado.
- **Esforço:** médio. Depende de 2.1, por causa da camada `ns.QuestieDB`.

### 2.4 Nível de pesca da zona (feito em 27/11, com a tabela do Forever)

- O `MapLabels.lua` dele soma ao nome da zona sob o cursor "Missões 10–20 · Pesca 25–120": o nível mínimo de pesca da zona mais 95.
- Para nós, uma linha a mais no `Map/ZoneLevels.lua`. A fonte dos números acabou sendo a tabela do próprio Forever, passada pelo usuário: os números do Classic (LibTouristClassicEra, que o MapWise cita) não valem aqui.
- **Esforço:** pequeno.

### 2.5 "Você está na área da missão"

- O cliente tem `C_Minimap.IsInsideQuestBlob(questID)` e o evento `PLAYER_INSIDE_QUEST_BLOB_STATE_CHANGED(questID, isInside)`.
- **Uso:** ao entrar na área, a área no minimapa fica mais forte, a missão é marcada no rastreador e toca um som discreto (por opção).
- **Esforço:** pequeno. **Suposição:** o evento chega no Forever. Teste com `/etrace`.

### 2.6 Tooltip do pino de missão completo

- O tooltip do pino de missão do jogo (`questdataprovider.lua:248-262`) mostra o texto do ponto de passagem (`GetNextWaypointText`) e os itens que caem (`GetNumQuestItemDrops`/`GetQuestLogItemDrop`).
- O nosso (`OwnMap.lua:991`) mostra só os objetivos. Junte essas duas linhas. É o mesmo trabalho de 1.1.

### 2.7 Opacidade dos ícones

- O MapWise tem tamanho e opacidade separados para o mapa e para o minimapa (`IconAppearance.lua`). Nós temos o tamanho (`pinScale`, `miniPinScale`), não a opacidade.
- Duas opções de `P:Slider` em `Map/Settings.lua`. **Esforço:** pequeno.

### 2.8 Abrir o mapa no zoom de antes, centrado em você

- O MapWise lembra o zoom relativo ao fechar (`mapOpenZoom`) e, ao abrir, centra no jogador nesse zoom (`Explore.lua`, `FocusPlayerOnOpen`).
- O nosso abre com o mapa inteiro, e o botão do centro aproxima. Pode virar uma opção "Abrir no último zoom". **Esforço:** pequeno, em `OwnMap.lua` (`target`, `follow`).

## 3. Desempenho

### O que vale adotar

- **Recorte pela área visível no mapa.**
  - Hoje, `Map/Pins.lua:423-459` (`Layout`) e `Pins:Rescale` (a cada quadro de um zoom deslizando) fazem `SetPoint` e `SetScale` em **todos** os pinos do mapa, inclusive os fora da vista. Com 4× de zoom num continente, quase todos estão fora.
  - O MapWise consulta uma grade de 16×16 células e só posiciona o que está visível.
  - **Correção:** o agrupamento continua sobre tudo, porque os grupos precisam ser estáveis. `ShowPin` e `Rescale` passam a cuidar só do que cai na vista mais uma margem de um pino. O `OwnMap` já sabe a vista (`wantX`, `wantY`, `zoom`).
  - Meça com `/foui cpu` antes e depois.
- **Não repintar o que não mudou.** `ShowPin` (`Pins.lua:402`) chama `PinArt`, `SetDesaturated`, `SetVertexColor` e `SetFrameLevel` em todo layout. Guarde a entrada que o pino mostra e pule quando for a mesma, como o minimapa já faz (`Minimap/Pins.lua:255`).
- **Corrotina com orçamento por quadro para tudo que vier do QuestieDB** (2.1 a 2.3). O MapWise nunca indexa as posições do mundo no quadro em que o mapa abre.

### O que não adotar

- **`OnUpdate` permanentes.**
  - O minimapa dele roda a 20 Hz sempre (`Minimap.lua:209`), mesmo sem nada para mostrar.
  - O `QuestPresentation` roda a 4 Hz para sempre (`timer`, linha 629).
  - Os nossos já são espaçados ou só existem enquanto precisam.
- **Tudo carregado no login.** São 8,4 MB de Lua, incluindo 17 mil linhas de estradas (`RouteRoadData.lua`). Os nossos 480 KB de missões esperam o login assentar e o fim do combate (`Quests.lua:51`).

## 4. Valem, mas são grandes (planejar à parte)

- **Busca no mapa** (`ClassicSearch`, `NativeIndex`): lugares, NPCs, itens e missões, com os resultados marcados no mapa e no minimapa. Depende de 2.1: **descartada** com ele em 27/11.
- **Rotas a pé e de voo** (`RoutePlanner`, `RouteNavigation`, `RouteRoadData`): grafo de estradas traçado à mão sobre os quadrados do minimapa, custo de voo pelo `TaxiPath` e seta no minimapa. É enorme e de manutenção cara. O nosso `Directions.lua` já cobre o essencial. **Não recomendo.**

## 5. O que não copiar (riscos que o MapWise corre)

- **Grava nos frames do jogo:**
  - `PinGuard.lua` troca `SetPassThroughButtons`/`SetPropagateMouseClicks` em cada pino do jogo;
  - `QuestMapClick.lua:144-149` substitui `pin.OnMouseClickAction`;
  - `MapLabels.lua` escreve `row.name` e `label.dirty` nas tabelas do rótulo de área do jogo;
  - `QuestPresentation.lua` muda âncoras, tamanhos, recorte, `FrameStrata` e `FrameLevel` de toda a árvore de detalhes da missão.
  - É exatamente o que a nossa regra "nunca grave campos num frame do jogo" evita. O próprio autor admite o efeito: "leaves addon-written fields on the native map, so Blizzard's own call is blocked when the map opens in combat".
- **Ícones de item do jogo para categorias** (`INV_Misc_Herb_02`, `INV_Misc_Key_04`...). A nossa regra é usar ícones pintados.
- **Áreas de missão das zonas vizinhas** (`PaperAtlasQuests.lua:207`): `GetQuestsOnMap(outra zona)` sem apontar os dados. Pelo nosso teste de 18/11, a resposta vem com as missões do mapa guardado. (Suposição: as zonas vizinhas dele mostram áreas erradas ou vazias.)
- **Agrupamento por grade fixa de 24 px** (`Map.lua:160`): dois pinos a 1 px de distância, um de cada lado da linha da grade, ficam separados. Também tem um teto de 160 pinos com "aproxime para ver mais". O nosso junta e afasta (`Pins.lua:212-391`) e não tem teto.
- **Sem ptBR.** Os idiomas dele são deDE, enUS, frFR, esES e ruRU.

## 6. Fatos do cliente conferidos nesta análise

- **`C_Minimap`** (`MinimapDocumentation.lua`):
  - `GetViewRadius` (jardas), `GetUiMapID`;
  - `IsInsideQuestBlob(questID)`, com o evento `PLAYER_INSIDE_QUEST_BLOB_STATE_CHANGED(questID, isInside)`;
  - `IsRotateMinimapIgnored`/`SetIgnoreRotateMinimap`, `Get/SetDrawGroundTextures`, `ShouldUseHybridMinimap`, `GetPOITextureCoords`;
  - `SetMinimapInsetInfo`/`ClearMinimapInsetInfo`, `GetNumQuestPOIWorldEffects`.
- **`C_QuestLog`** (`QuestLogDocumentation.lua`): `GetNextWaypoint`, `GetNextWaypointForMap`, `GetNextWaypointText`, `GetDistanceSqToQuest`, `GetQuestAdditionalHighlights`, `GetMapForQuestPOIs`/`SetMapForQuestPOIs`.
- **`C_Map.GetMapLevels`:** `MayReturnNothing` e `SecretArguments = "AllowedWhenUntainted"`. O `ZoneLevels.lua` já trata o retorno vazio. Sob taint, a chamada pode falhar: o `pcall` que já existe cobre.
- **`QuestBlobPinMixin:OnMapChanged`** chama `self:SetMapID(mapID)` no próprio widget (`QuestBlobDataProvider.lua`). É o mesmo que fazemos em `QuestAreas.lua:349`. O widget continua desenhando a partir dos dados globais (nosso teste de 17/11).
- **`UpdateMouseOverTooltip`** devolve o ID da missão no Forever, e não o índice do registro (comentário em `PaperAtlasQuests.lua:283`). Bate com o nosso `QuestAreas.lua:466`.
- **QuestieDB 1.1.6 (Forever):** `_G.LibQuestieDB`, contrato 4, modo "baked" (dados nos metadados do TOC), `flavor.name == "Forever"`.
- **Zonas próprias do Forever** citadas nos dados dele: Riverglades (2548) e Zephras (2521). A nossa tabela de níveis (`ZoneLevels.lua:17`) só tem as zonas clássicas. Confira se `C_Map.GetMapLevels` responde para elas.

## O que já fazemos melhor (manter)

- **Mapa próprio por cima do do jogo:** não suja nada do jogo e não precisa esperar o fim do combate. O MapWise precisa de `PinGuard`, `PvPGuard` e esperas.
- **Áreas de missão com modelo de dados documentado:** mapa de casa, snapshot, retenção, eco, e o teste `/foui map areas`.
- **Agrupamento do mapa:** junta e afasta, sem teto.
- **Ícones pintados, tokens do tema e ptBR.**
- **Dados de missão carregados tarde;** os dele carregam todos no login.
- **Ferramentas que ele não tem:** mapa da masmorra próprio, painel da run, tempo de voo, mapa sem névoa, Spoken Places e "Mapa 3D".

## Ordem sugerida

Feita em 27/11/2026, menos os itens que dependiam do QuestieDB (descartados). Veja "Aplicado em 27/11/2026" no início.
