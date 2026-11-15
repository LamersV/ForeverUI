# Revisão de Código — ForeverMap

**Data:** 2026-11-13
**Escopo revisado:** todo o código Lua do addon na branch `feat/own-map` (cerca de 8,1 mil linhas): mapa próprio, minimapa próprio, serviços, áreas de missão, pinos, missões, raros, opções, textos, `toc`, README e, por cima, as ferramentas em Python. Os arquivos `Data\*.lua` gerados foram vistos só pelo custo de carga. A revisão de 06/11 (`docs/code-review-2026-11-06.md`) cobriu a versão de 3,6 mil linhas e as correções dela continuam no lugar.
**Stack:** Lua (API de addons do WoW, motor retail no cliente WoW Forever, Interface 16001); Python para gerar os dados.
**Limite:** nada foi executado nem medido no jogo. Os achados vêm da leitura do código; os marcados "a verificar" dependem do comportamento do cliente.

## Resumo executivo

O código está saudável para um addon pessoal deste tamanho.
- O que roda por quadro só roda com o mapa aberto ou com o jogador andando.
- Os dados grandes são carregados sob demanda.
- Não sobrou nada da remoção das cores das áreas no código, e todas as 205 chaves de texto são usadas.

Não há nenhum problema crítico.

Os pontos que mais pesam são de desempenho nos recursos novos:
- **Minimapa próprio:** reposiciona todos os quadrados a cada quadro enquanto você anda.
- **Mapa próprio:** refaz o layout de todos os pinos a cada quadro do arrasto, sem necessidade.
- **Raros:** escutam o registro de combate o tempo todo.
- **Serviços:** voltam a perguntar ao servidor, sem fim, por NPCs que ele nunca responde.

Há também alguns bugs de estado pequenos, quase todos causados pela ordem de liga/desliga das opções: pinos velhos ao reabrir o mapa, áreas que não reaparecem e opções que ficam cinza quando não deveriam.

A recomendação de topo é atacar os quatro pontos de desempenho e os bugs de opções numa rodada só, e em seguida juntar as migrações de configuração num lugar só, apagando as chaves velhas do arquivo salvo.

## Panorama por severidade

| Severidade | Quantidade |
|------------|-----------|
| 🔴 Crítico | 0 |
| 🟠 Alto    | 0 |
| 🟡 Médio   | 11 |
| 🟢 Baixo   | 17 |

## Achados

### 🟡 [M-01] Minimapa próprio reposiciona todos os quadrados a cada quadro

- **Local:** `OwnMinimap.lua:131-142` (`Draw`)
- **Categoria:** Performance
- **Problema:** enquanto você anda, cada quadrado (até 9) recebe, por quadro, `ClearAllPoints`, `SetPoint`, `SetSize`, `SetRotation` e `Show`. O índice de cada quadrado depende da ordem linha/coluna. Por isso, quando entra uma linha nova, quase todos recebem `SetTexture` de novo.
- **Impacto:** dezenas de chamadas de API por quadro, o tempo todo em que se anda com o minimapa próprio ligado.
- **Correção sugerida:**
  - Chamar `SetSize` só quando o zoom mudar, `SetRotation` só quando a direção mudar e `Show` só no que estava escondido.
  - Guardar os quadrados por chave (`row * 100 + col`), para não trocar textura.
  - Com o minimapa sem girar, ancorar os quadrados num frame "origem" e mover só ele: uma chamada `SetPoint` por quadro.

### 🟡 [M-02] Mapa próprio refaz o layout dos pinos a cada quadro ao arrastar

- **Local:** `OwnMap.lua:89-107` (`Place`), chamado em `OwnMap.lua:461` (arrastar) e `:472` (seguir)
- **Categoria:** Performance
- **Problema:** `Place()` sempre chama `ns.Pins:Layout()` e `OwnMap:UpdateUnits()`. Ao arrastar ou seguir o personagem, só a posição muda, não a escala. Os pinos, a seta e o grupo são filhos do canvas e já se movem junto com ele.
- **Impacto:** o layout inteiro roda a cada quadro do arrasto sem necessidade: escala, posição, arte e o anel de cada pino.
- **Correção sugerida:** guardar a última escala desenhada e só chamar `Layout` e `UpdateUnits` quando `scale ~= laidScale`.

### 🟡 [M-03] Raros escutam o registro de combate o tempo todo

- **Local:** `Rares.lua:241-247` e `:273`
- **Categoria:** Performance
- **Problema:** com a opção de raros ligada, `COMBAT_LOG_EVENT_UNFILTERED` fica registrado o tempo todo. Cada evento de combate chama `CombatLogGetCurrentEventInfo()` só para checar `UNIT_DIED`.
- **Impacto:** custo constante em todo combate, quando quase nunca há um raro vivo na lista.
- **Correção sugerida:** registrar o evento só enquanto houver um raro vivo em `seen`, recalculando isso em `Changed()`.

### 🟡 [M-04] Serviços perguntam ao servidor sem fim por NPCs que nunca respondem

- **Local:** `Services.lua:84-87` (`AskPending`) e `:99-101` (`Want`)
- **Categoria:** Performance / Confiabilidade
- **Problema:** depois de 5 tentativas, o NPC sai de `pending`. Na próxima reconstrução, `Want` o coloca de volta na fila, porque ele não está nem em `npcNames` nem em `pending`. Um ID do QuestieDB que não existe no Forever é perguntado de novo a cada reconstrução dos pinos.
- **Impacto:** consultas ao servidor repetidas sem resultado, a cada troca de zona, mudança de rastreamento ou abertura de mapa.
- **Correção sugerida:** manter um conjunto `failed[npc] = true` na sessão. `Want` ignora quem está nele, e `AskPending` marca o NPC ao desistir.

### 🟡 [M-05] Pinos do mapa próprio ficam velhos quando algo muda com o mapa fechado

- **Local:** `OwnMap.lua:489-493` (`Refresh`); `Pins.lua:477-481` (OnShow)
- **Categoria:** Bug
- **Problema:** `Refresh()` só agenda `ns.Pins:Refresh()` com o mapa aberto e não marca nada como pendente quando ele está fechado. Ao reabrir no mesmo mapa, o OnShow só atualiza se algo estiver marcado como pendente.
- **Impacto:** depois de um `/way` ou de uma mudança nos pontos de interesse com o mapa fechado, o mapa reabre com o destino ou os pontos antigos.
- **Correção sugerida:** `if not active then return end; if map:IsShown() then ns:Defer(...) else ns.Pins:Refresh() end`. Com o mapa fechado, `Pins:Refresh` já só marca a atualização como pendente.
- **Junto:** cada `QUEST_LOG_UPDATE` refaz todos os provedores. Compare uma chave das missões do mapa (questID + concluída) antes de atualizar.

### 🟡 [M-06] Opção das áreas de missão fica presa ao mapa próprio

- **Local:** `Settings.lua:326`
- **Categoria:** Bug de opções
- **Problema:** a caixa `questAreas` tem `parent = own` (o mapa próprio), mas também vale para o minimapa próprio (`OwnMinimap.lua:320`).
- **Impacto:** com o mapa próprio desligado e o minimapa próprio ligado, a caixa e a intensidade ficam cinza e não dá para mexer nelas.
- **Correção sugerida:** tirar o `parent`, ou repetir a caixa na página do minimapa.

### 🟡 [M-07] Serviços do minimapa dependem de "ícones no minimapa" sem avisar

- **Local:** `Minimap.lua:1410` (`ns.db.miniPins and ZoneMap()`); `Settings.lua:359`
- **Categoria:** Bug de opções
- **Problema:** os serviços passam pelo coletor de pinos do minimapa, que não roda com `miniPins` desligado. Mas a opção `ownMinimapServices` aparece como filha do minimapa próprio.
- **Impacto:** com os ícones do minimapa desligados, os serviços somem sem explicação.
- **Correção sugerida:** coletar os serviços mesmo com `miniPins` desligado, ou deixar a opção dependente de `miniPins`.

### 🟡 [M-08] Missão recém-entregue pode reaparecer como disponível (a verificar)

- **Local:** `Quests.lua:98-100` (`IsDone`) e `:502-505`
- **Categoria:** Bug
- **Problema:** o recálculo após `QUEST_TURNED_IN` usa `IsQuestFlaggedCompleted`, que em clientes da Blizzard às vezes só fica verdadeiro um pouco depois do evento.
- **Impacto:** o "!" da missão entregue volta no NPC, ou a continuação dela não aparece, até a próxima mudança.
- **Correção sugerida:** guardar `turnedIn[questID] = true` no evento e fazer `IsDone` retornar `turnedIn[id] or IsQuestFlaggedCompleted(id)`.

### 🟡 [M-09] Pinos pintados do jogo refeitos duas vezes por quadro no zoom (a verificar)

- **Local:** `GamePins.lua:137`, `:169-173`, `:68-99`
- **Categoria:** Performance
- **Problema:** `ApplyCurrentScale` (chamado pelo jogo a cada mudança de escala) e o gancho `Resize` chamam `Restyle` para os mesmos pinos. Cada `Restyle` passa por `FadeGame`, que cria tabelas (`{pin:GetRegions()}`, `{pin:GetChildren()}`) e uma closure. Isso continua com o mapa próprio ligado, em pinos de um canvas escondido.
- **Impacto:** lixo e trabalho a cada quadro do zoom no mapa do jogo.
- **Correção sugerida:**
  - Ficar com só um dos dois ganchos.
  - Ter um caminho "só tamanho", que não passe por `FadeGame` quando o pino já está apagado.
  - Sair cedo quando `ns.OwnMap:IsActive()`.

### 🟡 [M-10] Configurações velhas e migrações espalhadas

- **Local:**
  - Core: `Core.lua:165-186`.
  - Migrações: `Coords.lua:158-168`, `Minimap.lua:1536-1539`, `Quests.lua:374-379`.
  - Padrões: `Core.lua:120` e `:132`.
- **Categoria:** Manutenibilidade / Bug
- **Problema:**
  - `Merge` só acrescenta chaves. Por isso o arquivo salvo guarda chaves mortas: `questAreaColor`, `questAreaByLevel`, `miniZone`, além das marcas `*Checked`/`*Reset`.
  - As migrações de "uma vez só" estão espalhadas em quatro arquivos, cada uma com a sua marca.
  - A de `Coords.lua:166` desliga `coordsMap` também numa instalação nova, então o padrão `coordsMap = true` nunca vale.
  - `mapExtraH` só é gravado (`MapZoom.lua:545` e `:591`), nunca lido.
- **Impacto:** padrões que mentem, arquivo salvo crescendo e migrações difíceis de seguir.
- **Correção sugerida:**
  - Criar `ns.db.dbVersion` em Core, com migrações numeradas e uma lista de chaves obsoletas a apagar.
  - Pôr `coordsMap = false` direto no padrão.
  - Remover `mapExtraH`.

### 🟡 [M-11] Camadas do minimapa próprio sobre a borda (a verificar)

- **Local:** `OwnMinimap.lua:383`, `:387`, `:403`; `Minimap.lua:204`
- **Categoria:** Bug visual
- **Problema:**
  - `content` herda o nível Minimap+2, o mesmo da borda (`mapBorder`, Minimap+2).
  - As áreas ficam em +3, acima da borda.
  - A borda entra uns 11 px no mapa, então as áreas pintam por cima dela e os quadrados empatam com ela.
  - O comentário da linha 381 diz "under its border (+2)".
- **Impacto:** a moldura pode sumir por baixo das áreas de missão ou dos quadrados.
- **Correção sugerida:** `content` no mesmo nível de `view` (+1), áreas em +2 e a borda em +3. O `KeepAbove` continua em +4.

### 🟢 [B-01] `Core.lua` não protege os módulos uns dos outros nos eventos

- **Local:** `Core.lua:26-31`
- **Categoria:** Confiabilidade
- **Problema:** o `OnEvent` chama cada handler sem `pcall`, ao contrário de `ns:Fire` (linhas 55-58). Um erro num módulo impede os seguintes de receber o mesmo evento.
- **Correção sugerida:** `pcall` + `geterrorhandler()`, como em `Fire`.

### 🟢 [B-02] `/way 45.2,33.1` dá erro, e um terceiro número vira mapa

- **Local:** `Core.lua:322-336`
- **Categoria:** Bug
- **Problema:** toda vírgula entre dígitos é tratada como decimal. Com três ou mais números, o primeiro sempre vira o ID do mapa.
- **Correção sugerida:**
  - Converter a vírgula só quando não houver ponto no texto.
  - Aceitar o ID do mapa só como inteiro no começo.
  - Ignorar números depois das coordenadas.

### 🟢 [B-03] Tooltip das áreas e dos pinos refeito 20 vezes por segundo com o cursor parado

- **Local:** `QuestAreas.lua:83-107` via `OwnMap.lua:287-292`; `Minimap.lua:1351`; `Services.lua:188`
- **Categoria:** Performance
- **Problema:** com o mouse parado, o tooltip é montado de novo a cada 50 ms. No caso dos serviços, `Ask` ainda pergunta ao servidor enquanto o nome não chega.
- **Correção sugerida:** guardar o que está mostrado e sair cedo se for o mesmo. Em `Tooltip`, usar `Want` no lugar de `Ask`.

### 🟢 [B-04] Áreas redesenhadas duas vezes a cada subzona no minimapa

- **Local:** `OwnMinimap.lua:306-312`, `:331-334`, `:469-476`
- **Categoria:** Performance
- **Problema:** cada `ZONE_CHANGED` refaz `LoadAreas`, que zera o tamanho guardado, e redesenha. No quadro seguinte, o tamanho "mudou" e redesenha de novo, mesmo na mesma zona.
- **Correção sugerida:** se o mapa da zona não mudou, sair sem zerar o tamanho e sem redesenhar.

### 🟢 [B-05] Áreas do minimapa não reaparecem ao religar a opção

- **Local:** `OwnMinimap.lua:320-336`, `:466-468`
- **Categoria:** Bug
- **Problema:** `QuestAreasChanged` só redesenha. O quadro, escondido quando a opção estava desligada, só volta a aparecer quando você anda.
- **Correção sugerida:** fazer `last.x = nil` no handler, para reposicionar no próximo quadro.

### 🟢 [B-06] Áreas vazam nos cantos do minimapa redondo

- **Local:** `OwnMinimap.lua:400-405`
- **Categoria:** Bug visual
- **Problema:** o quadro de áreas não aceita máscara, e com `miniSquare` desligado só a `view` retangular o corta.
- **Correção sugerida:** esconder as áreas quando o minimapa for redondo.

### 🟢 [B-07] Mudar o tamanho dos ícones não muda os do minimapa até recarregar a tela

- **Local:** `Minimap.lua:1129`, `:1315`; `Settings.lua:275`
- **Categoria:** Bug
- **Problema:** `MiniMap.pinScale` só é recalculado em `PlaceCorners`, e o controle de tamanho só chama `ns.Pins:Layout()`.
- **Correção sugerida:** guardar só a escala do Modo de Edição e calcular `ns.db.pinScale * iconScale` em `UpdatePins`. Fazer o controle também chamar `ns.Minimap:UpdatePins(true)`.

### 🟢 [B-08] "Botões só com o mouse em cima" quase não faz nada no minimapa quadrado

- **Local:** `Minimap.lua:229`, `:272`, `:1016-1018`; Locale `OPT_MINI_CLUTTER_TIP`
- **Categoria:** Bug / Texto
- **Problema:** no modo quadrado, os botões do jogo foram trocados pelos nossos, e os nossos não entram na lista de esconder. Resultado: a opção só esconde o botão de addons.
- **Correção sugerida:** chamar `AddHover` nos botões dos cantos que são nossos, ou reescrever a opção.

### 🟢 [B-09] Nível das zonas reaparece com o texto velho

- **Local:** `ZoneLevels.lua:121-127`, `:165-172`
- **Categoria:** Bug
- **Problema:** `Refresh` faz `lastKey = nil`. Numa zona sem níveis, a chave nova também é `nil`, `Update` sai antes de `bar:Hide()` e a barra antiga volta.
- **Correção sugerida:** `lastKey = false` em `Refresh`.

### 🟢 [B-10] Zoom do mapa próprio volta para um ponto fora do limite

- **Local:** `OwnMap.lua:380-385`
- **Categoria:** Bug de UX
- **Problema:** `Zoom` muda só o alvo. O centro desejado continua fora do limite, que só é aplicado ao desenhar.
- **Impacto:** ao afastar e aproximar de novo, a vista desliza de volta para o ponto antigo.
- **Correção sugerida:** no começo de `Zoom`, `wantX, wantY = Clamp(wantX, wantY, CurrentScale())`.

### 🟢 [B-11] Mapa próprio monta a arte duas vezes ao abrir

- **Local:** `OwnMap.lua:709-724`, `:764-769`, `:782-784`
- **Categoria:** Performance
- **Problema:** ao abrir, o jogo troca o mapa (gancho, `LoadMap`) e depois vem o OnShow com `LoadMap(true)`. `MAP_EXPLORATION_UPDATED` também refaz todos os quadrados, quando só as áreas exploradas mudaram.
- **Correção sugerida:** marcar `exploredDirty` e, no OnShow e no evento, chamar só `LoadExplored()`.

### 🟢 [B-12] Valores secretos tratados de forma desigual (a verificar)

- **Local:**
  - `OwnMap.lua:346-347` (classe);
  - `OwnMap.lua:593-595` (`y` do ponto de interesse);
  - `GamePins.lua:54`;
  - `OwnMinimap.lua:182`, `:347-348`;
  - `Minimap.lua:1319` (`instance`).
- **Categoria:** Robustez
- **Problema:** alguns pontos testam `issecret` e outros não.
- **Correção sugerida:** testar nos pontos acima. O de `OwnMinimap.lua:348` roda a cada quadro.

### 🟢 [B-13] Coletor de missões refaz o trabalho três vezes por NPC

- **Local:** `Quests.lua:391-397`
- **Categoria:** Performance
- **Problema:** `Collect` percorre os NPCs em três passadas e chama `TurnIns` e `Pending` (que criam tabelas novas) em cada uma.
- **Correção sugerida:** calcular uma vez por NPC, guardar em três listas e emitir na ordem.

### 🟢 [B-14] Reconstruções e tabelas desnecessárias no minimapa

- **Local:** `OwnMinimap.lua:86`, `:179`, `:187`; `Services.lua:229-231`
- **Categoria:** Performance
- **Problema:**
  - Cada mudança de cobertura e cada `MINIMAP_UPDATE_TRACKING` reconstroem todos os pinos, mesmo com os serviços desligados.
  - O grupo monta `"raid"..i` e lê a classe por quadro enquanto você anda.
- **Correção sugerida:**
  - Condicionar as reconstruções a `ownMinimapServices`.
  - Usar tabelas fixas de unidades e guardar a cor em `GROUP_ROSTER_UPDATE`.

### 🟢 [B-15] Código sem uso

- **Local e o que fazer:**
  - **Resto de teste:** `/fmap brilho` e `MiniMap.BlobTest` (`Core.lua:374-375`, `Minimap.lua:1141-1165`) foram um teste das áreas de missão. Apagar.
  - **Funções que nada chama:** `Pins:GetMapID` (`Pins.lua:360`), `Pins:GetHost` (`Pins.lua:376`) e `MiniMap:GetCoordsText`, que sempre devolve `nil`, junto com o ramo de `Coords.lua:101-102` que o usa. Apagar.
  - **Funções repetidas:** `MapZoom.lua` tem `Rebuild` (`:96`) e `Refit` (`:468`) idênticas. Manter uma.
  - **Local sem uso:** `floor` em `OwnMap.lua:39`. Apagar.
  - **Página de opções:** `pages` e o parâmetro `page` de `ns:OpenSettings` (`Settings.lua:17`, `:401`, `:407`) nunca são usados. Remover, ou passar a usar.
  - **Testes sempre verdadeiros:** `if ns.MapZoom.RefreshButtons` (`OwnMap.lua:744`), `if OwnMinimap.LoadAreas` e `if ns.Arrow.ApplyMinimap` (`OwnMinimap.lua:83`, `:85`). Virar chamadas diretas, declarando `LoadAreas` antes de `Cover`.
- **Categoria:** Manutenibilidade

### 🟢 [B-16] Lógica repetida entre arquivos

- **Local:**
  - **Minimapa e minimapa próprio:**
    - tabela de zoom (`Minimap.lua:1229`, `OwnMinimap.lua:28`);
    - mapa da zona (`Minimap.lua:1361`, `OwnMinimap.lua:281`);
    - projeção e teste de forma (`Minimap.lua:1321-1331`, `OwnMinimap.lua:106-113`, `:166-171`);
    - CVar de girar, escutado em `Arrow.lua:118`, `Minimap.lua:1464` e `OwnMinimap.lua:487`.
  - **Retângulo do mapa:** `WorldRect` (`OwnMinimap.lua:291`) repete `ns.MapRect` (`Core.lua:213`), que já guarda o resultado.
  - **Mapa e mapa próprio:** constantes de zoom e `Clamp` (`OwnMap.lua:27-30` e `:81`, `MapZoom.lua:25-28` e `:167`); "missão rastreada" e "é cidade" (`OwnMap.lua:516` e `:566-583`, `GamePins.lua:26` e `:41-57`).
- **Categoria:** Manutenibilidade
- **Correção sugerida:**
  - Exportar de `Minimap.lua` `OUTDOOR`, `ZoneMap`, `Project`, `Inside` e o estado de girar.
  - Usar `ns.MapRect` no lugar de `WorldRect`.
  - Criar `ns.SuperTrackedQuest()` e `ns.IsTownPOI(info)` em Core.

### 🟢 [B-17] Textos e documentação desatualizados

- **Local:**
  - **README:** `README.md:42` cita opções com "*", que não existem mais. `README.md:18` não diz que a entrega em cinza vem desligada.
  - **Ajuda:** `L.HELP` (`Locale.lua:4` e `:223`) não lista `/fmap pinos` nem `/fmap botoes`.
  - **Opção de missões:** `OPT_QUESTS_DESC` não cita reputação e magias.
  - **Crédito:** `DATA_CREDIT` (`Locale.lua:163` e `:378`) credita só o MapUtils; falta o QuestieDB (GPL-3.0), de onde vêm os serviços.
  - **Botões de mouse em cima:** o cabeçalho de `Minimap.lua:5-6` está velho (ver B-08).
- **Categoria:** Documentação
- **Correção sugerida:** atualizar os textos.

### Fora da lista

- **Conflito com o OpenMap:** o mapa próprio ignora o OpenMap (`OwnMap.lua:747-750`). O achado deixa de valer porque você vai remover o OpenMap.
- **Missões rastreadas no minimapa próprio:** não aparece a seta de borda delas. É um pedido seu, tratado à parte.
- **Ferramentas em Python:** problemas de robustez pequenos.
  - `present.py` só funciona rodando de dentro de `tools\game`.
  - `minimap_tiles.py` e `convert_questie.py` não tratam um arquivo ou um nome ausente.
  - `lualit.py` não decodifica escapes decimais e tem uma variável sem uso.
- **Carga dos dados de missão:** `Data\QuestGivers.lua` (~480 KB) é compilado no login mesmo quando nunca é usado. Movê-lo para um addon carregado sob demanda só compensa se o tempo de login incomodar.

## Observações positivas

- **Trabalho sob demanda:** o trabalho por quadro roda só com o mapa aberto ou com o personagem andando, sempre com limite de frequência. Os dados grandes só viram tabela na primeira vez em que são usados.
- **Sem lixo do que foi removido:** as 205 chaves de texto existem em inglês e português e todas são usadas. Não sobrou nada das cores das áreas.
- **Matemática do minimapa conferida:** rotação, linha e coluna dos quadrados e posição das áreas batem entre si e com os dados.
- **Comentários úteis:** explicam o porquê das decisões, inclusive o que foi tentado e abandonado, como as cores das áreas.

## Recomendações priorizadas

1. **Desempenho:**
   - M-01: quadrados do minimapa.
   - M-02: layout ao arrastar.
   - M-03: registro de combate dos raros.
   - M-04: perguntas ao servidor dos serviços.
   - B-03: tooltips refeitos sem mudança.
2. **Bugs de opções e de estado:**
   - M-05: pinos velhos ao reabrir.
   - M-06 e M-07: opções presas.
   - B-05: áreas que não reaparecem.
   - B-07: tamanho dos ícones no minimapa.
   - B-09: nível das zonas.
   - B-10: zoom fora do limite.
3. **Configurações:** `dbVersion` com migrações numeradas, limpeza das chaves velhas, padrão de `coordsMap` e remoção de `mapExtraH` (M-10).
4. **Robustez:**
   - B-01: `pcall` nos eventos.
   - B-02: `/way`.
   - M-08: missão recém-entregue (confirmar no jogo).
   - B-12: valores secretos.
5. **Limpeza:**
   - B-15: código sem uso.
   - B-16: lógica repetida.
   - B-17: textos.
6. **A conferir no jogo antes de mexer:**
   - M-09: pinos pintados do jogo no zoom.
   - M-11: camadas sobre a borda.
   - B-08: botões com o mouse em cima.

## Status (aplicado no mesmo dia)

Tudo acima foi aplicado, menos o que ficou fora da lista: o conflito com o OpenMap (removido) e mover `Data\QuestGivers.lua` para um addon carregado sob demanda. Nada foi testado no jogo; sintaxe e textos conferidos.

- **Desempenho:**
  - M-01: os quadrados do minimapa ficam guardados por posição; a cada quadro eles só se movem.
  - M-02: o layout só é refeito quando a escala muda.
  - M-03: o registro de combate só é lido com um raro vivo no mapa.
  - M-04: um NPC que o servidor não responde não é perguntado de novo na mesma sessão.
  - M-09: os pinos pintados do jogo só mudam de tamanho no zoom e ficam parados com o mapa próprio ligado.
  - B-03: os tooltips não são refeitos sem mudança.
  - B-04: as áreas da mesma zona não são redesenhadas.
  - B-11: o mapa monta a arte uma vez só ao abrir e refaz só as áreas exploradas.
  - B-13: o coletor de missões passa uma vez por NPC.
  - B-14: as unidades do grupo vêm de tabelas fixas, e o rastreamento só reconstrói os pinos quando os serviços estão ligados.
- **Bugs:**
  - M-05: os pinos ficam marcados para atualizar com o mapa fechado, e o registro de missões só atualiza quando as missões do mapa mudam.
  - M-06: as áreas de missão saíram de baixo do mapa próprio nas opções.
  - M-07: os serviços aparecem no minimapa mesmo com os ícones do minimapa desligados.
  - M-08: uma missão entregue é lembrada na hora.
  - M-11: a borda do minimapa fica acima dos quadrados e das áreas.
  - B-02: `/way 45.2,33.1` funciona, e o ID do mapa só é aceito quando passa de 100.
  - B-05: as áreas reaparecem ao religar a opção.
  - B-06: as áreas não aparecem no minimapa redondo.
  - B-07: o tamanho dos ícones vale na hora também no minimapa.
  - B-08: os botões dos cantos e da barra entram na opção de mostrar só com o mouse em cima.
  - B-09: o nível das zonas não volta com o texto velho.
  - B-10: o zoom do mapa próprio parte de onde a vista está.
  - B-12: os valores secretos são testados nos pontos listados.
  - **Pedido junto:** o "?" das missões concluídas aparece no minimapa próprio, que cobria o do jogo.
- **Configurações (M-10):**
  - Migrações num lugar só (`Core.lua`, `db.version`), com a lista de chaves obsoletas apagadas do arquivo salvo.
  - `coordsMap = false` direto no padrão.
  - `mapExtraH` removido.
- **Robustez (B-01):** cada handler de evento roda em `pcall`.
- **Limpeza:**
  - **B-15:**
    - saíram `/fmap brilho`, `Pins:GetMapID`, `Pins:GetHost`, `GetCoordsText` e o `Refit` duplicado;
    - os testes sempre verdadeiros viraram chamadas diretas;
    - a página do mapa passou a ser aberta por "Mais opções..." do filtro.
  - **B-16:** compartilhados entre os arquivos:
    - em `Core.lua`: constantes de zoom, `ns.SuperTrackedQuest`, `ns.IsTownPOI` e `ns.PARTY_ICON`;
    - em `Minimap.lua`: `OUTDOOR`, `ZoneMap` e `IsRotating`;
    - `ns.MapRect` no minimapa próprio.
  - **B-17:**
    - textos da ajuda, da opção de missões e da opção dos botões;
    - o crédito do QuestieDB;
    - o README.
  - **Opções:** as entregas em cinza e as repetíveis ficam cinza quando a opção principal está desligada.
- **Ferramentas:**
  - `lualit.py` decodifica escapes decimais.
  - `present.py` roda de qualquer pasta.
  - `minimap_tiles.py` e `convert_questie.py` avisam sobre arquivo ou nome ausente.
- **Dados:** `Data\QuestGivers.lua` regerado do MapUtils 1.6.9, atualizado hoje.
