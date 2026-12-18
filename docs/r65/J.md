# R65-J: Crafting e Trainer nas receitas; preços do leilão no guia de profissão

Agente J. Nada aqui foi testado no jogo. `tools\bin\luacheck.exe . -q`: 0 warnings / 0 errors (282 arquivos, a árvore
toda no fim). `python -I tools/check_strings.py`: 1654 chaves, 0 "defined twice".

## 1. O que mudou

### Tarefa 1: Trainer nas receitas

| Arquivo:linha | Mudança |
|---|---|
| `Trainer/Core.lua:388-423` | A tomada virou `Kit.StandIn("ClassTrainerFrame", {session = true, addon, enabled, accept = não é ajudante, away = TRN_NOT_AT_TRAINER, closeSession = CloseTrainer, closedEvent = "TRAINER_CLOSED", onTake = ShowEveryService, onHide = RestoreFilters, onGive = RestoreFilters})`, o exemplo do `A.md`. `ns.AtTrainer/KeepConcealed/Closed/OpenGameWindow/TakeBack` chamam o `stand`. Saíram `passthrough`, `switching`, `GameFrame`, `Take`, `Hook`, o `TRAINER_CLOSED` próprio e o `ns:On("Loaded")` (o `stand` engancha no carregamento, por `Kit.WhenLoaded`) |
| `Trainer/Core.lua` (Learn) | `Try` local → `F.Try(BuyTrainerService, nil, index)` |
| `Trainer/Core.lua` (textos) | Saíram `TRN_GAME_WINDOW`, `TRN_FAILED`, `TRN_SET_SCALE`, `TRN_SET_SCALE_TIP` e `TRN_SET_RESET` (ficou o `TRN_GAME_WINDOW_TIP`) |
| `Trainer/Window.lua:409-420` | `UI.Window{scale, titleLink}`; `ns.ApplyScale` = `frame:ApplyScale()`; `UI.List{headers = true, selected = IsSelected}` |
| `Trainer/Window.lua:140-153` | Cabeçalho do grupo = `{header, group, text = L[LABELS], count, right = moedas do total, folded}`; o ramo de cabeçalho do `UpdateRow`, o `PlaceTexts`, o `row.glyph` e o `row.sel` saíram; as células ficam em `body` (`BuildRow(row, body)`) |
| `Trainer/Window.lua:165` | `SetEmptyText` |
| `Trainer/Window.lua:298-303` | A barra de perícia é `UI.ProgressBar{text = true, height = BAR_H + 4}`: o trilho é dela e some com ela (a pendência do trilho) |
| `Trainer/Settings.lua` | `S:WindowOptions` |

Ficam como eram: os filtros do jogo ligados enquanto a nossa está aberta (pelo `onTake`) e devolvidos antes do
`Reveal` (`onGive`) ou depois de fechar (`onHide`), "Treinar tudo" (`Training.TrainAll`), a pergunta antes de aprender
uma profissão nova e o treinador de ajudante com a janela do jogo.

### Tarefa 1: Crafting nas receitas

| Arquivo:linha | Mudança |
|---|---|
| `Crafting/Window.lua:833-838` | `UI.Window{scale, titleLink}` (o link é `L.WIN_GAME_WINDOW`), `ns.ApplyScale` = `frame:ApplyScale()` |
| `Crafting/Window.lua:817-823` | Abas `overview` e `level` por `Kit.OwnSideTabs` (onSelect = `ShowTab(key, true)`); `PaintTabs` = `frame.Tabs:Paint(key)` + `Kit.PaintTabBox` das profissões |
| `Crafting/Window.lua:198-207` | As abas de profissão são `Kit.OwnSideTab(frame, {onClick = OpenTab})` com `OnEnter` próprio; o `FillTabs` continua as encadeando entre `byKey.overview` e `byKey.level` |
| `Crafting/Window.lua:268-279` | Barra de perícia: `UI.ProgressBar{text = true}`, com a mesma geometria e a dica de "treinar" |
| `Crafting/Window.lua:325-347, 352-397` | Cabeçalho da categoria = `{header, cat, text, right = #grupo, folded}`; `headers = true`, `selected = IsSelected`, as células em `body`; saíram o ramo de cabeçalho do `UpdateRow`, o `row.glyph`, o `row.right` e o `row.sel`. `SetEmptyText` |
| `Crafting/Window.lua:136-143` | `QualityColor` usa `T.QualityRGB` e continua devolvendo `nil` quando não sabe (agora também com valor secreto) |
| `Crafting/Window.lua:680` | "Reagentes" com a fonte `SmallTitle` (o `SmallTitle()` local saiu) |
| `Crafting/Window.lua:527-546, 690-707` | Quantidade: `UI.Quantity{width = 44, digits = 3, max = MostCrafts, maxText = L.WIN_MAX, maxTip = L.CRF_MAX_TIP}`. `R.qty` saiu: `D.qty:GetValue()` em Fabricar e em Adicionar à lista; `D.qty:SetValue(1, true)` ao escolher a receita; o `UpdateButtons` mostra ou esconde o controle inteiro (encantamento) e o mantém dentro do que as bolsas permitem. "Fabricando 3/10" é `UI.ProgressBar{text = true, font = "Small"}` com o texto na cor `text`; o trilho some com a barra (a pendência do trilho) |
| `Crafting/Overview.lua:252-256, 306-312` | A barra dos cartões é `UI.ProgressBar{text = true}`; o cartão sem profissão não mostra mais o trilho vazio |
| `Crafting/Level.lua:119` | `SetEmptyText` |
| `Crafting/Core.lua:627` | `ns.Craft`: `pcall` + `CRF_FAILED` → `F.Try(craft, nil, e.id, count)` (a mesma frase) |
| `Crafting/Core.lua` (textos) | Saíram `CRF_GAME_WINDOW`, `CRF_FAILED`, `CRF_MAX` (→ `WIN_MAX`, mesma frase), `CRF_SET_SCALE`, `CRF_SET_SCALE_TIP`, `CRF_SET_RESET` e `CRF_LEVEL_COST` (tarefa 2) |
| `Crafting/Settings.lua` | `S:WindowOptions` (o "desligar" continua passando para a janela do jogo) |

Preservado: "Fabricando 3/10", Fabricar tudo, reagentes bolsas/banco, a chance de ponto em 3 barras, Shift+clique,
categorias dobráveis (a busca mostra tudo), a página Profissões com os botões seguros (`Overview.lua` não mudou
nisso) e a página Subir nível.

### JANB-07: parado e reportado (o estacionar de hoje ficou)

O caso de parada previsto no pedido aconteceu: o `Kit.Conceal` não segura a `ProfessionsFrame` sem o gerenciador
de painéis a reposicionar ou fechar. Evidência no código do jogo (`temp/jogo/codigo/addons`):

1. A `ProfessionsFrame` é painel `area = "left"`, `pushable = 1`, `checkFit = 1`, com largura 750
   (`professionsFrameWidthOverride`, `blizzard_professions/camelot/blizzard_professionsframe.lua:1`) e `xoffset = 35`
   (`blizzard_professions/blizzard_professionsregistration.lua:1-13`).
2. O gerenciador mede cada painel por `GetUIPanelWidth = largura × frame:GetScale()`
   (`blizzard_uiparentpanelmanager/shared/uiparentpanelmanager.lua:977-980`). Escondida pelo `Kit.Conceal` (alpha 0,
   escala inteira), ela continua ocupando cerca de 785 px no lugar "left". Com a escala 0,001 de hoje, ocupa cerca de 1 px.
3. Um painel aberto por cima da nossa (personagem C, grimório) vai para o lugar "center" quando a da esquerda é
   empurrável (`:386-398`). `UpdateUIPanelPositions` o põe em `CENTER_OFFSET = esquerda + 785` (`:633-646`),
   depois de um vão invisível.
4. Se ele não couber ali (`CanShowCenterUIPanel`, `:1027-1031`; numa tela 16:9 com escala de interface 1, cerca de
   785 + 384 > ~1165), `UpdateUIPanelPositions` **esconde o painel da esquerda** (`:700-706`, `self:HideUIPanel(frame)`).
   O `OnHide` dela chama `C_TradeSkillUI.CloseTradeSkill()` (`blizzard_professions/blizzard_professionsframe.lua:545`):
   a profissão fecha e a nossa janela vai junto.

Com o estacionar de hoje nada disso acontece. Por isso o `Crafting/Core.lua` manteve a tomada como era: `Park`,
`Shrink`, `oldScale` e os 4 `hooksecurefunc` globais. A explicação ficou no cabeçalho do arquivo
(`Crafting/Core.lua:26-31`), para a próxima rodada não repetir o teste.

Descartado: o `Kit.StandIn` com sessão mais a escala 0,001 por cima (`onTake`/`onGive`). Os ganchos globais e o
`Shrink` continuariam, e o objetivo do JANB-07 era justamente tirá-los. O resultado ficaria mais complexo, sem teste.

Se um dia valer a pena: dar ao `Kit.StandIn` um `spec.conceal`/`spec.reveal` (o estacionar no lugar do
`Kit.Conceal`). Isso é mudança de receita compartilhada e não foi feita. Mesmo assim, o `Hold`, o `TakeBook` e a
troca de profissão continuariam do Crafting.

**Risco nas outras janelas** (o mesmo mecanismo, fora do meu escopo): `MailFrame`, `ClassTrainerFrame` e
`MerchantFrame` escondidas pelo `Kit.Conceal` também ocupam a largura inteira no lugar "left". São mais estreitas (cerca
de 340 a 400 px), então o vão é menor e o fechamento forçado é mais raro, mas é possível com outro painel largo aberto
por cima.

### Tarefa 2: preços do leilão no guia de profissão

**Modelo** (`Hub/Professions/Data.lua:305-378`):

- `Prof:SeenPrice(itemID)` → preço, dias, origem. O preço pago num vendedor tem prioridade; senão vale o menor preço
  visto na casa de leilões, por `F.Auction.Prices.Last`. Devolve `nil` quando não há nenhum dos dois. Não precisei
  de acessor novo no `Auction/Core.lua`: o `Prices.Last` já servia.
- `Prof:GetValue` passa a ser "preço visto, senão o preço de venda". A ordem do guia muda só quando há preço visto.
  Sem preço, é a ordem de antes, como pedido.
- `Prof:SeenCost(reagentes, vezes, consulta)` → soma dos preços vistos e quantos reagentes estão sem preço.
- `Prof:PriceText(total, semPreço)` → "1g 20s", "≥ 1g 20s" ou "?".
- `Prof:SeenText(dias, origem)` → "vendedor", "visto hoje" ou "visto há 2 d" (`F.Ago(dias × 24)`). Zero dia vira
  "visto hoje": o preço é guardado por dia, então o "< 1 h" do `F.Ago` mentiria.

**Guia** (`Hub/Professions/Guide.lua:78-182`):

- O `Collect` guarda em cada sugestão `cost` (uma fabricação pelo preço visto), `unseen` e `chance`.
- O `perPoint` continua sendo a chave da ordem (a estimativa).
- Os preços ficam num cache por leitura (`seen`), para não ler a string do leilão a cada reagente.
- `Guide:CostTexts(entry)` devolve o custo por fabricação e por ponto esperado (custo / chance que o guia já sabia).
- `Guide:AddCostLines(tooltip, entry)` escreve na dica o custo por fabricação, o custo por ponto e cada reagente
  ("2 x Linho" → "20s (visto há 2 d)", ou "?"), mais uma nota quando há "?".
- No painel ao lado da janela do jogo, a linha ganha "x / ponto" à direita do nome (`:240-248`), e a dica passa a ser
  a do `AddCostLines` (`:220`).
- O "Custo estimado por ponto" (`PROF_GUIDE_COST`) não é mais mostrado.

**Subir nível** (`Crafting/Level.lua`):

- À direita de cada linha: o custo de uma fabricação (`SmallText`, na linha do nome) e "x / ponto" (`Small`, na
  linha de baixo).
- A dica é a do guia, por `ns.AddCostLines`/`ns.CostTexts` (`Crafting/Core.lua:658-670`).

**Lista de compras** (`Hub/Professions/Shopping.lua`):

- A janela passa de 250 para 290 de largura.
- Nova coluna `row.Price` à direita da contagem: para cada material que falta, o preço do que falta (`?` em cinza
  quando não há preço).
- Linha "Total a comprar" no pé, com a soma de todos os que faltam, inclusive os além da última linha. Leva "≥"
  quando algum não tem preço e some quando nada falta.
- A dica de um material ganha "Preço: 10s cada (visto há 2 d)" e "A comprar: 7 → 70s", ou "?" com a nota.
- A dica do total explica de onde vêm os preços.
- Na casa de leilões, a lista se refaz 0,6 s depois de cada rajada de resultados de busca (`:512-518`). Os eventos
  só disparam lá. Assim o "?" vira preço logo depois da busca.

**Textos novos** (`F.AddStrings`, chaves únicas):

- `PROF_PRICE_MIN`, `_UNSEEN`, `_VENDOR`, `_TODAY`, `_AGO`, `_NOTE` (Data.lua);
- `PROF_PRICE_CRAFT`, `_POINT`, `_PER_POINT`, `_ITEM` (Guide.lua);
- `PROF_LIST_TOTAL`, `_PRICE`, `_EACH`, `_TO_BUY` (Shopping.lua).

Nos arquivos do Hub elas são lidas por `F.L` (`local FL = F.L`), porque o `ns.L` do Hub é outra tabela. O
`Hub/Locale.lua` não foi tocado.

## 2. Diferenças visíveis

1. **Treinador:**
   - os cabeçalhos dos grupos ganham o visual do `UI.List`: +/− dourado a 8 px (antes cinza), o total em moedas à
     direita em `Small` e o filete dourado no pé;
   - a linha selecionada é só ciano, também sob o mouse;
   - numa classe, não sobra mais o trilho vazio sob a busca;
   - com a barra à vista, a lista se alinha à busca (antes ficava 2 px à direita) e o vão sob a barra cresce 2 px.
2. **Profissões, receitas:**
   - os cabeçalhos das categorias têm +/− a 8 px (antes 4) e o filete dourado no pé, que é novo;
   - a receita selecionada é o estilo `selected` (ciano), no lugar do preenchimento `accentSoft`.
3. **Profissões, outras partes:**
   - o título para a 12 px do "Janela do jogo" (antes 8);
   - sem fabricação em curso, não sobra mais o trilho vazio acima de Fabricar;
   - o cartão "Nenhuma profissão" fica sem trilho.
4. **Subir nível:** duas linhas de custo à direita no lugar de uma estimativa. Sem preço visto, mostra "?".
5. **Lista de compras:** mais larga, com a coluna de preço e o total.
6. **Painel do guia (janela do jogo):** "x / ponto" à direita do nome, que agora corta em uma linha.

## 3. Roteiro de teste no jogo

| R65-J-01 | Treinador de classe | Falar com ele: a nossa abre; sob a busca não há barra nem trilho vazio | ⬜ |
| R65-J-02 | Treinador de profissão | Barra "Perícia: x / y" com trilho escuro e filete; no máximo, laranja | ⬜ |
| R65-J-03 | Treinador | Cabeçalhos dos grupos dourados com +/−, "(n)", total em moedas à direita e filete; clique dobra/abre; com busca não dobram | ⬜ |
| R65-J-04 | Treinador | Mouse no cabeçalho "Ensinadas por missão": a dica dele | ⬜ |
| R65-J-05 | Treinador | Clique numa habilidade: linha ciano (sob o mouse também); Aprender aprende; profissão nova pergunta antes | ⬜ |
| R65-J-06 | Treinador | "Treinar tudo (total)" compra o disponível como antes | ⬜ |
| R65-J-07 | Treinador | "Janela do jogo": a do jogo aparece com os filtros que o jogador deixou; `/foui trainer` volta a nossa com todos os filtros | ⬜ |
| R65-J-08 | Treinador | X da nossa encerra a conversa (falar de novo reabre); afastar-se fecha a nossa | ⬜ |
| R65-J-09 | Treinador de ajudante | Abre a janela do jogo | ⬜ |
| R65-J-10 | Opções > Jogo > Treinador e Fabricação | Mesmas linhas; "Tamanho da janela" muda ao arrastar; "Voltar a janela..." recoloca; desligar com a nossa aberta passa para a do jogo | ⬜ |
| R65-J-11 | Profissões | Abrir uma profissão: a nossa abre (a do jogo some como antes); "Janela do jogo" no título, dica igual | ⬜ |
| R65-J-12 | Profissões | Com a nossa aberta, abrir o personagem (C): ele abre no lugar de sempre e a profissão não fecha (o estacionar ficou) | ⬜ |
| R65-J-13 | Profissões > marcadores | Profissões, cada profissão e Subir nível: clique troca a página; o da página (ou da profissão aberta) fica ciano | ⬜ |
| R65-J-14 | Profissões > Receitas | Categorias com +/−, contagem à direita e filete no pé; clique dobra; a busca mostra todas | ⬜ |
| R65-J-15 | Profissões > Receitas | Clique numa receita: linha ciano; a quantidade volta a 1; − / + / Máx (Máx = o que as bolsas permitem; digitar mais limita) | ⬜ |
| R65-J-16 | Profissões > Receitas | "Adicionar à lista de compras" usa a quantidade escolhida | ⬜ |
| R65-J-17 | Profissões > Receitas | Fabricar 3: "Fabricando 1 / 3"... com trilho; "Pronto: 3" e depois a barra some com o trilho | ⬜ |
| R65-J-18 | Profissões > Receitas | Receita de encantamento: sem o controle de quantidade nem "Fabricar tudo"; a nota aparece | ⬜ |
| R65-J-19 | Profissões > Profissões | Cartões com a barra de perícia como antes; cartão vazio sem trilho; magias por clique e arrasto funcionam (também depois de um combate) | ⬜ |
| R65-J-20 | Profissões > Subir nível | Cada linha: custo de uma fabricação à direita do nome e "x / ponto" embaixo; sem preço visto "?", com parte vista "≥ ..." | ⬜ |
| R65-J-21 | Profissões > Subir nível | Dica da linha: Custo por fabricação, Custo por ponto e cada reagente "2 x Nome" com preço e "(vendedor)", "(visto hoje)", "(visto há 2 d)" ou "?" | ⬜ |
| R65-J-22 | Casa de leilões → Subir nível | Buscar um reagente no leilão: depois o "?" dele vira preço; sem nenhum preço visto, a ordem das sugestões é a de antes | ⬜ |
| R65-J-23 | Painel do guia (opção desligada ou "Janela do jogo") | "x / ponto" à direita do nome; dica igual à do R65-J-21 | ⬜ |
| R65-J-24 | Lista de compras | Mais larga; cada material que falta tem o preço do que falta (ou "?" cinza); "Total a comprar" no pé ("≥" se falta algum preço); sem nada faltando, o total some | ⬜ |
| R65-J-25 | Lista de compras | Dica de um material: "Preço: X cada (visto há N d)" e "A comprar: n → total"; sem preço: "?" e a nota | ⬜ |
| R65-J-26 | Lista de compras + casa de leilões | Buscar um material da lista: em cerca de 1 s o preço aparece na lista | ⬜ |
| R65-J-27 | Qualquer um acima | O sinal "≥" aparece como sinal (não quadrado nem vazio) | ⬜ |

Só `/reload` (nenhum arquivo novo).

## 4. Arquivos novos e TOC

Nenhum arquivo novo do addon e nenhuma entrada nova no TOC. Só este relatório.

## 5. APIs do cliente e fatos

- **Nenhum `read_globals` novo.**
- **Eventos usados pela lista de compras:** `AUCTION_HOUSE_BROWSE_RESULTS_UPDATED`, `COMMODITY_SEARCH_RESULTS_UPDATED`
  e `ITEM_SEARCH_RESULTS_UPDATED`. O `Auction/Tooltip.lua` já usa os três.
- **Fontes deste cliente** (a tabela `cmap` lida dos arquivos no CASC com `tools/game/casc.py`, script em
  `scratchpad`):
  - `Fonts/FRIZQT__.TTF` tem "≥" (U+2265), "—" e "·", mas **não tem "→" (U+2192)**;
  - `Fonts/ARIALN.TTF` tem os quatro;
  - o `GLOW_DEBUG_OBJECT` (`Hub/Glow/Glow.lua:62`) usa "→". No chat (Arial Narrow) aparece; numa fonte Friz,
    sumiria.
- **Gerenciador de painéis:** mede pela largura vezes a escala, e esconde o painel da esquerda quando o do centro não
  cabe (seção 1, JANB-07).

## 6. Pendências, riscos e pedidos fora do escopo

- **JANB-07 continua pendente** (seção 1), com a evidência. A pendência "estacionar do Crafting" em `PENDENCIAS.md`
  deve ficar, com a nota.
- **Fora do escopo (pedido):** apagar `PROF_GUIDE_COST` do `Hub/Locale.lua` (en e ptBR), que ficou sem uso.
- **Risco:** o vão e o fechamento forçado do gerenciador de painéis valem também para Correio, Treinador e Vendedor
  (seção 1). É comportamento de antes desta rodada, mas pode explicar uma janela "que fecha sozinha" ao abrir o
  personagem.
- **Risco:** a lista de compras ficou 40 px mais larga. Se a coluna de preço apertar nomes longos, dá para voltar a
  270.
- O preço visto é o menor das buscas do jogador, não a média do mercado. A nota da dica diz isso.

## 7. Maquetes desatualizadas (`docs/interfaces/`)

- `profissoes.html`:
  - Subir nível: duas linhas de custo à direita e a dica com reagentes e preços (o marcador 4, "Custo por ponto:
    estimado...", mudou);
  - Receitas: cabeçalho de categoria com filete e +/− a 8 px, e seleção ciano;
  - o título a 12 px do link;
  - sem trilho vazio acima de Fabricar.
- `profissoes-guia.html`:
  - a linha do painel ganha "x / ponto";
  - a dica troca "Custo estimado por ponto" (linha 124) pelas linhas novas;
  - a lista de compras com `WIDTH 290` (comentário da linha 35), a coluna de preço e a linha "Total a comprar".
- `treinador.html`:
  - cabeçalhos dourados a 8 px, com o total em `Small` e o filete;
  - seleção ciano;
  - sem trilho vazio numa classe.
