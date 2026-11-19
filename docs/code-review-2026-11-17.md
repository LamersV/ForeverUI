# Revisão de Código — ForeverUI, módulo Mapa

**Data:** 2026-11-17

**Escopo revisado:**
- **Lidos por inteiro:**
  - `Map/Core.lua`, `Map/Pins.lua`, `Map/OwnMap.lua` (incluindo a troca do marcador de entrega do DungeonJournal, ainda sem commit);
  - `Map/OwnMinimap.lua`, `Map/QuestAreas.lua`, `Map/Quests.lua`, `Map/Minimap/Pins.lua`, `Map/GamePins.lua`.
- **Lidos em partes:**
  - `Map/QuestLog.lua`, `Map/MapZoom.lua` (tamanho da janela), `Map/Rares.lua` (eventos e log de combate);
  - `Map/Services.lua`, `Map/Markers.lua` (overlay de colocação), `Map/Coords.lua`, `Map/ZoneLevels.lua`, `Map/Arrow.lua`;
  - `Map/Minimap/Core.lua` (watcher de menu), `Map/Minimap/Buttons.lua` (coleta de botões), `Map/Minimap/Zoom.lua` (rastreamento).
- **Ficaram de fora:**
  - `Death.lua`, `Points.lua`, `Convergences.lua`, `Directions.lua`, `Waypoint.lua`, `MapFilter.lua`, `MapFrame.lua`, `Settings.lua`, `Locale.lua`, `Minimap/Info.lua`;
  - os dados gerados (`Map/Data/`, ~680 KB).

**Stack:** Lua 5.1 (WoW, cliente Forever/Camelot 1.60.1), API do jogo com valores secretos (12.x), sem bibliotecas externas.

**Método:** todos os achados vêm da leitura do código. Nada foi medido no jogo. Onde o efeito depende do comportamento do cliente, o achado está marcado como **a verificar**.

## Resumo executivo

O módulo está em bom estado para o tamanho que tem (~11 mil linhas de Lua).

- **Contaminação (taint):** a disciplina é exemplar e documentada. Nada do nosso código muda o mapa, o zoom ou o canvas do jogo. Isso evita o `ADDON_ACTION_BLOCKED` em combate, o problema mais caro desse tipo de addon.
- **Valores secretos:** checados de forma consistente em todo leitor.
- **Caminhos quentes:** quase sempre bem cuidados. Há caches (`MapRect`, `ChildRect`, `worldCache`), pré-seleção dos pinos próximos no minimapa, agrupamento por grade em vez de O(n²) e chaves para não redesenhar o que não mudou.

Não encontrei bug crítico nem de impacto alto comprovado. Os riscos reais são de **custo por quadro em momentos específicos** e de **fragilidade em dois mecanismos de contorno**.

- **Custo por quadro:**
  - Durante o deslizar do zoom do nosso mapa, cada quadro refaz o layout de todos os pinos, consulta a missão selecionada por pino e redesenha todas as áreas de missão.
  - Cada `QUEST_LOG_UPDATE` é tratado seis vezes no módulo, duas delas sem adiamento e com o mapa fechado.
- **Mecanismos de contorno frágeis:**
  - A adoção de frames de outros addons (DungeonJournal) tem uma janela de corrida na detecção de frames novos e só funciona para o mapa que o jogo mostra.
  - A "posse" dos dados de áreas de missão do jogo (`SetMapForQuestPOIs`) muda um estado global que outros leitores usam.

**Recomendação principal:** baratear o deslizar do zoom (M-01). É o único ponto em que o módulo faz trabalho pesado repetido por quadro durante a interação, justamente quando o usuário mais percebe engasgos.

## Panorama por severidade

| Severidade | Quantidade |
|------------|-----------|
| 🔴 Crítico | 0 |
| 🟠 Alto    | 0 |
| 🟡 Médio   | 7 |
| 🟢 Baixo   | 7 |

## Achados

### 🟡 [M-01] Zoom do nosso mapa refaz o layout dos pinos e redesenha as áreas a cada quadro

- **Local:**
  - `Map/OwnMap.lua:112-122` (`Place`) e `Map/OwnMap.lua:683-690` (`OnUpdate`);
  - `Map/Pins.lua:421-457` (`Layout`) e `Map/Pins.lua:460-488` (`UpdateWaypoint`);
  - `Map/QuestAreas.lua:292-375` (`Draw`).
- **Categoria:** Performance.
- **Problema:**
  - **Gatilho:** enquanto o zoom desliza (`zoom ~= target`), a escala do canvas muda a cada quadro. A cada mudança, `Place` chama `ns.Pins:Layout()`.
  - **O que o `Layout` faz:** refaz o agrupamento (`AddGroup`, `MergePass`, até 8 `PushRound`). Depois chama `ShowPin` para cada pino: `SetFrameLevel`, `SetScale`, `ClearAllPoints`, `SetPoint` e `PinArt` com `ShowRing`, que lê `GetWidth`. No fim chama `UpdateWaypoint`.
  - **O que o `UpdateWaypoint` faz:** percorre **toda entrada de todo pino** e chama `provider:IsTracked(entry)`. Para missões, isso faz duas consultas (`C_SuperTrack.GetSuperTrackedQuestID` e `QuestLog:PointedQuest`) por entrada, por quadro. Num continente são centenas de entradas.
  - **Áreas de missão:** no mesmo quadro, `areasDirty` dispara `QuestAreas:Draw`. Como o tamanho em tela mudou, a chave muda. Então ele faz `Clear` e um `DrawBlob` por missão, cria 3 tabelas (`stats`, `given`, `keyParts`) e formata uma linha de log com `string.format`.
- **Impacto:**
  - Em continentes cheios ou com muitas missões no diário, o deslizar de ~0,3–0,5 s faz dezenas de layouts completos e redesenhos de polígonos do motor. É o candidato mais provável a microengasgos no zoom pela roda.
  - Também gera lixo para o coletor a cada quadro.
- **Correção sugerida:**
  - Durante o deslizar, só reposicionar. O canvas já escala os pinos, e `PlaceMark`/`ShowPin` poderiam só compensar a escala.
  - Deixar agrupamento, `UpdateWaypoint` e áreas para quando `zoom == target`, ou limitar a ~10 Hz.
  - Em `UpdateWaypoint`, ler a missão selecionada e a apontada **uma vez** por chamada e comparar por `entry.questID`, sem chamar `IsTracked` por entrada.
  - Em `QuestAreas:Draw`, não registrar `Log` quando a única diferença é o tamanho.

```lua
-- Pins.lua, UpdateWaypoint: o estado global lido uma vez
local selected = ns.SuperTrackedQuest()
local pointed = ns.QuestLog and ns.QuestLog:PointedQuest()
-- ... e, por entrada: tracked = entry.questID and (entry.questID == selected or entry.questID == pointed)
```

### 🟡 [M-02] `QUEST_LOG_UPDATE` tratado seis vezes, dois deles sem adiamento e com o mapa fechado

- **Local:**
  - `Map/OwnMap.lua:885` (`SelectedMoved`) e `Map/OwnMap.lua:1232-1250` (`questKey`);
  - `Map/Quests.lua:501`, `Map/QuestAreas.lua:462`, `Map/GamePins.lua:205`.
- **Categoria:** Performance.
- **Problema:**
  - Esse evento chega em rajadas: cada saque e cada objetivo, várias vezes por segundo em combate.
  - Os dois handlers do `OwnMap.lua` rodam síncronos a cada disparo:
    - `SelectedMoved` sobe do mapa do personagem até a zona (`GetBestMapForUnit` + `GetMapInfo` em laço), chama `GetQuestsOnMap(zona)` e monta uma string.
    - O handler de `questKey` chama `GetQuestsOnMap(mapID)` + `IsComplete` por missão e um `table.concat`. A guarda é só `active and mapID`, e `mapID` continua definido com o mapa fechado. Então roda o tempo todo, mesmo com o mapa fechado.
  - `Quests.lua` também relê o diário inteiro a cada disparo (`ReadLog`).
- **Impacto:** trabalho e lixo repetidos durante combate e saque. Isoladamente é pouco, mas se soma ao resto do addon no momento mais sensível.
- **Correção sugerida:**
  - Juntar os dois handlers do `OwnMap.lua` num só, adiado (`ns:Defer("ownMapQuests", fn, 0.2)`).
  - Com o mapa fechado, só marcar sujo e calcular a chave no `OnShow`.
  - Avaliar o mesmo adiamento para o `ReadLog` de `Quests.lua`. A chave de comparação já existe, falta coalescer a rajada.

### 🟡 [M-03] Detecção de frames novos de outros addons pode perder um frame (corrida na contagem)

- **Local:** `Map/OwnMap.lua:604-617` (`FindForeign`), `Map/OwnMap.lua:561-601` (`Adopt`).
- **Categoria:** Bug.
- **Problema:**
  - `FindForeign` só procura frames quando `gameCanvas:GetNumChildren()` muda, e grava `childCount = count` **antes** do laço.
  - Dentro do laço, `Adopt` move frames para o nosso canvas (`SetParent(canvas)`), o que **diminui** a contagem do canvas do jogo. O ramo "não cabe no nosso mapa" devolve frames, o que a **aumenta**.
  - Exemplo: se no intervalo seguinte (0,05 s) um frame novo nasce enquanto outro saiu, a contagem volta exatamente a `childCount`. O frame novo **não é visto** e fica no canvas escondido do jogo até a contagem mudar de novo.
- **Impacto:** marcadores do DungeonJournal (ou de outro addon) que às vezes não aparecem no nosso mapa até reabrir ou trocar de mapa. Os relatos de marcador sumindo podem ter essa origem (**a verificar** no jogo).
- **Correção sugerida:** gravar a contagem **depois** do laço e manter a contagem coerente quando `Adopt` move um frame. Ou trocar a contagem por um conjunto (`hooked[child]`) varrido a cada N segundos.

```lua
local function FindForeign()
	local count = gameCanvas:GetNumChildren()
	if count == childCount then return end
	for _, child in ipairs({gameCanvas:GetChildren()}) do ... end
	childCount = gameCanvas:GetNumChildren() -- (depois das adoções feitas no laço)
end
```

### 🟡 [M-04] Pinos de outros addons só aparecem para o mapa que o jogo mostra

- **Local:** `Map/OwnMap.lua:504-516` (`OnOurMap`), `Map/OwnMap.lua:1034-1058` (`LoadMap`).
- **Categoria:** Funcionalidade (limitação de projeto).
- **Problema:**
  - O DungeonJournal e outros addons desenham para `WorldMapFrame:GetMapID()`. O nosso mapa navega sozinho e, por causa do taint, nunca muda o mapa do jogo.
  - Resultado: ao clicar numa zona no nosso mapa, o mapa do jogo continua na zona onde abriu. Os marcadores da zona nova nunca são criados.
  - O caso inverso também falha: o jogo num continente e o nosso numa zona (`OnOurMap` recusa "de um mapa maior para dentro do nosso").
- **Impacto:** o usuário vê marcadores numa zona e não em outra, sem explicação. Parece bug.
- **Correção sugerida:**
  - Não há correção segura: mudar o mapa do jogo traz de volta o problema de taint, que é pior.
  - Documentar no teste e na ajuda.
  - Opcional: uma dica discreta no nosso mapa ("marcadores de outros addons: só no mapa em que o jogo abriu") quando houver frames adotados e `map:GetMapID() ~= mapID`.

### 🟡 [M-05] As áreas de missão mudam um estado global do jogo (`SetMapForQuestPOIs`)

- **Local:** `Map/QuestAreas.lua:187-233` (`KeepHome`, `DataFor`) e `Map/QuestAreas.lua:498-520` (pós-hook do sync).
- **Categoria:** Confiabilidade / Arquitetura.
- **Problema:**
  - Com o mapa fechado, o módulo aponta os dados de áreas de missão do jogo para a **nossa** zona e reaponta logo depois de cada sincronização do próprio jogo.
  - O próprio arquivo registra que `GetQuestsOnMap` passa a responder pelo mapa "segurado".
  - Todo outro leitor desse estado é afetado: o jogo, outros addons e o nosso próprio `QuestWorld` (`OwnMinimap.lua:455-483`), que sobe pelos mapas pais chamando `GetQuestsOnMap(pai)`.
  - A heurística de "rajada" (`BURST = 4` por segundo, `REST = 15` s) admite que é um cabo de guerra com o jogo.
- **Impacto (a verificar):**
  - Numa subzona (cidade ou caverna), o jogo seguraria a subzona e nós forçamos a zona.
  - Outro addon que leia `GetQuestsOnMap` para outro mapa com o mapa fechado pode receber lista vazia.
  - A seta de borda do minimapa para a missão selecionada pode depender dessa ordem.
- **Correção sugerida:**
  - Medir com `/foui map areas log` em uso real: quantas reapontagens por minuto e se há períodos em "descanso".
  - Considerar apontar só no momento de desenhar (`DataFor`), sem reapontar depois de cada sync do jogo.
  - Em `QuestWorld`, cair direto em `C_QuestLog.GetNextWaypoint` quando o mapa segurado não for o consultado.

### 🟡 [M-06] Adoção reaplica pai, nível e escala a cada `SetPoint` do dono (a cada 0,05 s por marcador)

- **Local:** `Map/OwnMap.lua:552-559` (`Move`), chamado por `Map/OwnMap.lua:599`.
- **Categoria:** Performance.
- **Problema:**
  - O DungeonJournal reancora seus marcadores a cada 0,05 s. Cada reancoragem passa pelo hook e por `Move`.
  - `Move` sempre chama `SetParent(canvas)`, `SetFrameLevel`, `SetScale`, `ClearAllPoints` e `SetPoint`.
  - `SetParent` e `SetScale` invalidam o layout do frame e dos filhos mesmo quando nada mudou.
- **Impacto:** custo constante proporcional ao número de marcadores enquanto o mapa está aberto. Pequeno com poucos marcadores, cresce com rotas longas do DungeonJournal.
- **Correção sugerida:** só reaplicar o que mudou.

```lua
local function Move(frame, point, scale, x, y)
	if frame:GetParent() ~= canvas then
		local level = frame:GetFrameLevel()
		frame:SetParent(canvas)
		frame:SetFrameLevel(level)
	end
	if math.abs(frame:GetScale() - scale) > 1e-4 then frame:SetScale(scale) end
	frame:ClearAllPoints()
	frame:SetPoint(point, canvas, "TOPLEFT", x, y)
end
```

### 🟡 [M-07] Log de diagnóstico formatado no caminho quente, contra o próprio contrato

- **Local:** `Map/QuestAreas.lua:66-73` (contrato: "written only on events (never per frame)") versus `Map/QuestAreas.lua:372-373` e `Map/QuestAreas.lua:347-348`.
- **Categoria:** Performance / Manutenibilidade.
- **Problema:** `Draw` registra uma linha formatada a cada desenho. Durante o zoom (M-01), isso acontece a cada quadro, e o anel de 80 linhas fica cheio de "draw f1 map … px", o que esconde os eventos que o log existe para mostrar.
- **Impacto:** lixo por quadro e um diagnóstico (`/foui map areas log`) menos útil justamente quando é necessário.
- **Correção sugerida:** registrar só quando muda o mapa ou o conjunto de missões, não quando muda só o tamanho em tela.

### 🟢 [B-01] `table.concat` com buraco quando um questID vem secreto

- **Local:** `Map/OwnMap.lua:1237-1244`.
- **Categoria:** Bug (borda).
- **Problema:** `parts[i] = ...` só é preenchido quando `questID` não é secreto. Um buraco no meio faz o `table.concat(parts, ",")` lançar "invalid value (at index i) in table for 'concat'".
- **Impacto:** erro Lua no handler (o núcleo isola o erro em pcall), só se o cliente devolver um questID secreto. Improvável fora de instância.
- **Correção sugerida:** `parts[#parts + 1] = ...` em vez de `parts[i]`.

### 🟢 [B-02] Comentário desatualizado sobre como os frames adotados são posicionados

- **Local:** `Map/OwnMap.lua:494-495`.
- **Categoria:** Manutenibilidade.
- **Problema:** o comentário diz "on ours when the two maps differ, through the world position". O código atual (`OnOurMap`, 504-516) usa os retângulos dos mapas e recusa de propósito a posição no mundo. Quem ler o cabeçalho vai entender o contrário do que o código faz.
- **Correção sugerida:** reescrever a frase conforme o comentário de `OnOurMap`.

### 🟢 [B-03] `KeepAbove` sobe o nível de frames alheios e nunca devolve

- **Local:** `Map/OwnMinimap.lua:68-83`.
- **Categoria:** Confiabilidade.
- **Problema:** filhos do `Minimap` e do `MinimapContainer` (de outros addons inclusive) recebem `SetFrameLevel(level + 3)` e ficam assim mesmo com o nosso minimapa desligado.
- **Impacto:** baixo. Pode inverter a ordem entre frames de outros addons no minimapa.
- **Correção sugerida:** guardar o nível original (`ns.Own(child).level`) e devolvê-lo em `Cover(false)` / `Apply` desligado.

### 🟢 [B-04] Refresh duplicado ao ligar o nosso mapa

- **Local:** `Map/OwnMap.lua:1168-1169` (`SetHost` → `Pins:Refresh`, depois `LoadMap(true)` → `ShownMapChanged` → `Pins:Refresh`).
- **Categoria:** Performance (pontual).
- **Problema:** o primeiro refresh coleta para o mapa antigo ou nil (`mapID = nil` logo antes) e é descartado em seguida.
- **Correção sugerida:** `SetHost` aceitar um parâmetro para não atualizar, ou atualizar só depois de `LoadMap`.

### 🟢 [B-05] Migração antiga executada a cada `Apply`

- **Local:** `Map/QuestLog.lua:113-125` (`GiveBackContrast`), chamada em `Map/QuestLog.lua:508`.
- **Categoria:** Manutenibilidade.
- **Problema:** é uma correção única de versão antiga ("An earlier version turned on…"), mas mora fora do mecanismo de migrações de `Map/Core.lua:126-145`.
- **Correção sugerida:** mover para `MIGRATIONS` (versão 3) e apagar daqui.

### 🟢 [B-06] Pinos do minimapa só da zona atual

- **Local:** `Map/Minimap/Pins.lua:338-369` (`RebuildPins` coleta só `ZoneMap()`).
- **Categoria:** Funcionalidade (limitação).
- **Problema:** perto da divisa, NPCs de missão, serviços e marcadores da zona vizinha não aparecem no minimapa até atravessar a divisa, embora estejam dentro do alcance mostrado.
- **Correção sugerida:** opcional. Coletar também as zonas irmãs que o retângulo do minimapa toca (`C_Map.GetMapInfoAtPosition` no pai), com o mesmo cache.

### 🟢 [B-07] Coleta de botões de addons por heurística de nome e tamanho

- **Local:** `Map/Minimap/Buttons.lua:38-45` (`IsAddonButton`).
- **Categoria:** Confiabilidade (a verificar).
- **Problema:** qualquer `Button` nomeado, filho do `Minimap` ou do `MinimapBackdrop`, entre 20 e 48 px e sem "Pin"/"MiniMap" no nome, é escondido na gaveta. Um botão funcional de outro addon que não seja botão de minimapa (um widget de coordenadas clicável, por exemplo) seria engolido.
- **Correção sugerida:** exigir também um sinal de botão de minimapa: `LibDBIcon`, um ícone circular ou o padrão de nome `"LibDBIcon10_"` / `"*MinimapButton"`. Ou manter uma lista de exceções configurável.

## Observações positivas

- **Disciplina de taint documentada e respeitada.** O nosso código nunca muda mapa, zoom, escala ou canvas do jogo (`Map/Core.lua:312-317`, `Map/MapZoom.lua:59-66`). O canvas do jogo só é escondido e mostrado com o mapa fechado (`Map/OwnMap.lua:1145-1149`). Isso explica por que o mapa não causa bloqueios em combate.
- **Valores secretos tratados em todo leitor**, com saída alternativa (por exemplo, a seta do jogo quando a direção é secreta em `Map/Arrow.lua:44-53`; o minimapa do jogo de volta quando a posição é secreta).
- **Caminhos quentes bem pensados no minimapa:**
  - os pinos próximos são pré-selecionados a cada 50 jardas (`Map/Minimap/Pins.lua:214-232`);
  - nada é refeito parado (`last.*`);
  - os quadrados do nosso minimapa reaproveitam texturas e só giram ou redimensionam quando muda o zoom ou a direção (`Map/OwnMinimap.lua:131-185`).
- **Efeitos colaterais desfeitos ao sair.** O rastreamento do jogo desligado pelo nosso minimapa volta como o jogador quer ao deslogar (`Map/Minimap/Zoom.lua:331-348`), então o addon removido não deixa o jogo diferente.

## Recomendações priorizadas

1. **M-01:**
   - deslizar do zoom só reposiciona;
   - agrupamento, seleção e áreas quando o zoom assenta;
   - `UpdateWaypoint` lê a seleção uma vez por chamada.
2. **M-03:** gravar `childCount` depois das adoções (correção de uma linha que fecha a corrida).
3. **M-06:** `Move` só reaplica pai e escala quando mudaram.
4. **M-02:** juntar os dois handlers de `QUEST_LOG_UPDATE` do `OwnMap.lua` num só, adiado e inerte com o mapa fechado. Avaliar o mesmo para `Quests.lua`.
5. **M-07:** tirar o `Log` do desenho por tamanho.
6. **M-05:** medir o cabo de guerra das áreas com `/foui map areas log` numa sessão real (cidade, caverna, combate). Decidir se a reapontagem depois de cada sync é necessária ou se basta apontar ao desenhar.
7. **M-04:** documentar a limitação dos marcadores de outros addons (teste em `docs/FUNCIONALIDADES.md` e, se quiser, uma dica no mapa).
8. **B-01 a B-07:** correções pontuais quando tocar nesses arquivos. B-01 e B-02 são de uma linha.
9. **Próxima revisão:** cobrir os arquivos que ficaram de fora (`Death.lua`, `Points.lua`, `Convergences.lua`, `Directions.lua`, `MapFrame.lua`, `Minimap/Info.lua`) e medir M-01 com `/foui cpu rec` durante um zoom num continente.

## Correções aplicadas (2026-11-17, mesmo dia)

Todas confirmadas no código e com luacheck limpo. Nenhuma foi testada no jogo ainda: os testes estão em `docs/FUNCIONALIDADES.md` (R8-52 a R8-54).

- **M-01 (feito, com uma ressalva):**
  - Durante o deslizar, `Place` chama `Pins:Rescale()`. Só reaplica escala e ponto dos pinos já mostrados, com a posição guardada em `ShowPin`. Sem agrupamento e sem `UpdateWaypoint`.
  - `Pins:Layout()` roda quando o zoom assenta. Isso inclui o caso em que o deslizar volta à escala anterior (bandeira `rescaled`).
  - `UpdateWaypoint` e o minimapa passam um contexto por passada, e `Quests:IsTracked` lê a missão selecionada e a apontada uma vez por passada, não por entrada.
  - `QuestAreas:Draw` reaproveita a tabela de estatísticas e não monta mais a tabela temporária das listas.
  - **Ressalva:** as áreas **continuam** sendo redesenhadas a cada quadro do deslizar. O que o frame desenha não acompanha a escala dele, então pular quadros deixaria as áreas descoladas do mapa. Se `/foui cpu rec` ainda apontar custo aqui, a alternativa é esconder as áreas durante o deslizar.
- **M-02 (feito):**
  - Os dois handlers de `QUEST_LOG_UPDATE` do `OwnMap.lua` viraram um só (`QuestLogSettled`), 0,2 s depois do **primeiro** evento da rajada. Os seguintes não adiam, porque `ns:Defer` reagenda a cada chamada e um fluxo contínuo de combate adiaria para sempre.
  - Com o mapa fechado, não calcula a chave: só marca os pinos para coletar ao abrir.
  - `Quests.lua` (`ReadLog`) recebeu o mesmo agrupamento.
  - `QuestAreas.lua` e `GamePins.lua` já eram adiados ou só com o mapa aberto.
- **M-03 (feito):**
  - A contagem `childCount` agora acompanha os frames que nós tiramos ou devolvemos ao canvas do jogo (`Move`, ramo de devolução em `Adopt`) e é retomada depois da varredura.
  - Só gravar depois do laço não bastava: a adoção também acontece pelo hook de `SetPoint`, fora de `FindForeign`.
- **M-04 (feito, dentro do limite):**
  - A limitação continua: mudar o mapa do jogo traria o taint de volta.
  - O nosso mapa agora mostra, embaixo no meio, acima da barra de coordenadas, "Marcadores de outros addons só aparecem em <zona>, o mapa em que o jogo abriu". A linha aparece quando o nosso mapa mostra outro mapa e há um frame de outro addon visível, ancorado pelo centro no canvas escondido do jogo.
  - Checado a cada 0,5 s com o mapa aberto (`UpdateForeignHint`).
- **M-05 (parcial; o resto depende de medição):**
  - Confirmado no código do jogo (`QuestLogMixin:Refresh` e `:UpdatePOIs`): todo chamador de `SyncQuestSystemWithCurrentMap` chama `QuestMapUpdateAllQuests()` logo em seguida.
  - O nosso `Rebuild()` dentro do pós-hook do sync era, portanto, um segundo rebuild completo do jogo a cada evento de missão com o mapa fechado. Saiu (`KeepHome(true)`).
  - `/foui map areas` agora mostra a taxa de reapontagens por minuto.
  - Decidir se a reapontagem depois de cada sync é necessária depende dessa medição numa sessão real.
- **M-06 (feito):** `Move` só chama `SetParent`/`SetFrameLevel` quando o pai mudou e `SetScale` quando a escala mudou.
- **M-07 (feito):** `Draw` só registra no log quando muda o mapa ou o conjunto de missões (`drawnQuests`), não quando muda só o tamanho.
- **B-01 (feito junto com o M-02):** `parts[#parts + 1]`, sem buraco no `table.concat`.
- **B-02 (feito):** o comentário do cabeçalho da adoção agora descreve `OnOurMap` e a dica.
- **B-03 a B-07:** não tocados.
