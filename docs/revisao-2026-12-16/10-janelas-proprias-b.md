# Revisão 10B: janelas próprias, parte B (JANB): Crafting, Trainer, Vendor, Auction

Revisado em 16/12/2026 sobre o `HEAD` (`660ba2e`). Nada foi editado no repositório.

## 1. Resumo

As quatro janelas estão bem escritas. Cada uma usa `UI.Window`, `UI.List`, `UI.SearchBox`, `Kit.SideTabBox` e `UI.Confirm`, e lê os valores do jogo por `F.Readable*`. Os eventos só ficam registrados com a janela aberta. Crafting, Trainer e Vendor seguem o padrão de 14/12; Auction está parada (`enabled = false`).

O maior risco é o **combate e o clique na visão geral das profissões**: os botões seguros invisíveis ficam na camada DIALOG, acima de qualquer outra janela. Um clique sobre outra janela que esteja por cima da visão geral lança a magia da profissão.

Em seguida vêm duas coisas:
- a compra em lote do vendedor, que dispara até 10 compras no mesmo quadro;
- a duplicação entre as 8 janelas próprias: tomar a janela do jogo, escala, link "Janela do jogo", abas laterais, seleção de linha, barras e quantidade. Isso pede receitas comuns.

## 2. Achados

| ID | Grav. | Tipo | Onde | Problema (verificado) | Correção | Aplicar já? | Testar no jogo |
|---|---|---|---|---|---|---|---|
| JANB-01 | bug | bug/combate | `Crafting/Overview.lua:84-87`, `:128-153` | O `holder` dos botões seguros é filho do UIParent, na camada **DIALOG**, e cobre a tela toda. Os botões ficam sobre os lugares das magias nos cartões. Toda `UI.Window` é **HIGH** (`Widgets/Window.lua:121`). Assim, com a visão geral aberta, outra janela por cima (bolsas, mapa, guilda) recebe por baixo esses botões invisíveis: o clique ali lança Fundir, Pesca, Desencantar..., e aparecem o realce dourado e a dica da magia | Fora de combate, prender cada botão ao próprio `slot` (`SetParent(slot)`, `SetAllPoints`, nível do slot + 2). No `Release` (`PLAYER_REGEN_DISABLED`, antes do bloqueio), fazer `Hide` + `SetParent(holder)` + `ClearAllPoints`. O `holder` só serve no combate e pode ficar na camada HIGH | sim (local) | Visão geral aberta, bolsas ou mapa por cima dos cartões: o clique não lança. Mover a janela e entrar em combate com ela aberta: ela continua movendo e fechando, e as magias voltam depois do combate |
| JANB-02 | média (PLAUSÍVEL) | bug | `Vendor/Core.lua:162`, `:379-390` | O `BuyNow` manda até `CHUNKS = 10` chamadas `BuyMerchantItem` num laço só, sem esperar resposta e sem ver o espaço nas bolsas. O `Try` só pega erro de Lua, não a recusa do servidor. O EllesmereUI registra que este servidor descarta pedidos acima do limite (`EllesmereUIQoL.lua` 1123-1127), e o nosso próprio `SellJunk` espaça 8 itens a cada 0,25 s (`Hub/Bags/Merchant.lua:43`). Resultado: compra menos que o pedido, sem aviso, ou enche o chat de "bolsas cheias" | Fila como o `Run` do Crafting: uma compra por vez, a próxima no `BAG_UPDATE_DELAYED` depois de conferir a contagem, parar no `UI_ERROR_MESSAGE`, "Comprando 3/10" na barra do rodapé e um resumo no chat. Limitar o `MaxQuantity` às casas livres × pilha do item | sim (local) | Comprar 10 lotes de flechas ou reagentes com as bolsas quase cheias: compra o que cabe e avisa |
| JANB-03 | média | desempenho (PLAUSÍVEL bug) | `Vendor/Window.lua:195-196`, `Vendor/Core.lua:259-262`, `:280-324` | Com a janela aberta, **qualquer** `GET_ITEM_INFO_RECEIVED` do jogo (links do chat, dicas, outros addons) e cada `CURRENCY_DISPLAY_UPDATE` relê o estoque inteiro. A releitura recria todas as entradas e perde o cache de busca (`fold`). Um item que nunca carrega faz o `C_Item.GetItemInfo` pedir de novo e o evento voltar: a releitura vira um laço a cada 0,15 s | Copiar o `awaited` do Crafting (`Crafting/Window.lua:157-167`, `:982-991`): guardar os itemIDs do estoque sem dados na última leitura e reler só quando um deles chega com `success`. Tirar o evento quando o conjunto esvazia | sim | Vendedor com itens ainda não carregados: os nomes aparecem. `/foui cpu` com a janela aberta parada não mostra releituras |
| JANB-04 | baixa | bug | `Vendor/Core.lua:352-376`, `Vendor/Buy.lua:68-74` | O `MaxQuantity` só limita por custos em **itens**: custo em moeda (`cost.currency`) é ignorado. O `CanBuy` fica verdadeiro e "Comprar" acende com o preço já pintado de vermelho pelo `Affordable`. O jogador confirma e o servidor recusa | Levar o `Affordable` para o Core e exigir `CanAffordMerchantItem(index) ~= false` no `CanBuy`. Limitar os lotes pela quantidade da moeda (`C_CurrencyInfo`) | sim | Item pago em marcas sem as marcas: botão desligado, dica "Não dá para comprar" |
| JANB-05 | alta (decisão) | arquitetura/desempenho | `Auction/Core.lua:203`, toc (linhas 309-315 do HEAD), `auctionhousedocumentation.lua` (854, 1081, 885, 866, 62) | A janela parada carrega todo login: cerca de 113 KB de código (Window, Buy, Sell, Mine e a tomada no Core) e 128 textos em dois idiomas. Também ficam os ganchos `OnShow`/`OnHide`/`SetScale`/`SetPostItem` e um link oculto na `AuctionHouseFrame`. Eventos: só `AUCTION_HOUSE_SHOW`/`CLOSED`, então a CPU é desprezível; o custo é memória e carga. Além disso, `StartCommoditiesPurchase`, `PostItem`, `PostCommodity` e `CancelAuction` têm `HasRestrictions` como a `PlaceBid` (bloqueada no R50). R50-01 e R50-03 continuam sem teste (`FUNCIONALIDADES.md:1592-1594`): comprar mercadoria, vender e cancelar pela nossa janela provavelmente também são bloqueados. A Buy tem **dois** botões primários (`Auction/Buy.lua:577`, `:666`) | Recomendação: tirar Window/Buy/Sell/Mine e a tomada do TOC (ficam no git, como os addons antigos). Separar `Prices` e `Prune` num `Auction/Prices.lua` pequeno, que fica com o `Tooltip.lua` e as opções de dica e venda. **Não** migrar o "estacionar" do Auction para `Kit.Conceal` (item de `PENDENCIAS.md`) enquanto ela estiver parada | não | Depois: dica "Leilão: X" e linha "Visto:" na venda do jogo continuam |
| JANB-06 | alta | reuso | `Trainer/Core.lua:385-477`, `Vendor/Core.lua:461-549` (e o `Conceal` próprio de `Mailbox/Core.lua`) | A "janela de sessão com NPC" está repetida linha a linha: `passthrough`/`switching`, `GameFrame`, `AtX`, `KeepConcealed`, `Take` com `C_Timer.After(0)`, ganchos `OnShow`/`OnHide`, `Closed` (`HideUIPanel` ou `CloseX`), `OpenGameWindow`, `TakeBack` e o evento `X_CLOSED` | Receita `Kit.StandIn(nomeDoFrame, {enabled, open, close, isShown, closeFunc, closedEvent, onTake, onRelease})` em `Blizzard/Window.lua`, que devolve `AtX`/`OpenGameWindow`/`TakeBack`/`KeepConcealed`. Trainer, Vendor e Mailbox passam a declarar só o que difere: filtros do treinador e pet | não | R52, R53 e Correio inteiros |
| JANB-07 | média | arquitetura | `Crafting/Core.lua:716-907` (ganchos globais em `:902-906`) | O "estacionar" próprio é o item pendente de `PENDENCIAS.md`. São quatro peças: alpha 0 + escala 0,001, refeito por 4 `hooksecurefunc` **globais** (`ShowUIPanel`, `HideUIPanel`, `UpdateUIPanelPositions`, `UpdateScaleForFitForOpenPanels`) que rodam em todo painel do jogo pela sessão inteira; dois quadros de espera pelo mover do Hub; `Hold`; os relógios do `TakeBook`. É o trecho mais frágil da seção | Migrar para `Kit.Conceal`/`Kit.Reveal` e chamar `Kit.Conceal` de novo depois de cada `Book:Read` e 1 a 2 quadros depois da abertura (a página do jogo cria as linhas e os espaços de reagente do esquema). Saem os ganchos globais, o `Shrink` e o `oldScale` | não (testar no jogo) | R49 e o roteiro das profissões: abrir, trocar de profissão, Esc, "Janela do jogo", combate |
| JANB-08 | média | reuso | `ApplyScale` em `Crafting/Window.lua:912`, `Trainer/Window.lua:439`, `Vendor/Window.lua:215`, `Auction/Window.lua:229` (e Guild, Friends, Macros, Mailbox); link "Janela do jogo" em `Crafting/Window.lua:273`, `Trainer/Window.lua:313`, `Vendor/Window.lua:59`, `Auction/Window.lua:61`; abas laterais em `Crafting/Window.lua:884-907`, `Vendor/Window.lua:80-103`, `Auction/Window.lua:201-224` | O mesmo andaime está copiado em 8 janelas: escala limitada a 0,7 a 1,5, link no título com dica e título encurtado, coluna de abas laterais com `Kit.SideTabBox` + `PaintTabBox` + som, `ResetWindow`, e a página de opções (ligar, tamanho, voltar ao lugar). O Crafting já diverge: −GAP no título contra −PAD nas outras | Em `UI.Window`: `opts.scale` (leitor do `db`) + `window:ApplyScale()`, e `opts.titleLink = {text, tip, onClick}`. `Kit.SideTabs(frame, specs, onSelect)` devolve as abas e `Select(key)`. Um `S:WindowOptions(P, ...)` para as três linhas comuns | não (8 janelas) | Galeria `/foui ui` e uma janela de cada |
| JANB-09 | média | reuso/visual | seleção: `Crafting/Window.lua:404`, `Trainer/Window.lua:190`, `Vendor/Buy.lua:169`, `Auction/Window.lua:119` (e Guild, Friends, Macros, Mailbox); cabeçalhos: `Crafting/Window.lua:388`, `Trainer/Window.lua:169`, `Friends/Window.lua:176-193` | A linha `row.sel = Skin.Sliced(row, "fill", "BACKGROUND", -5, "accentSoft")` está repetida 8 vezes, enquanto o estilo `selected` já existe em `Theme/Skin.lua:57`. Os cabeçalhos de grupo têm 3 visuais: Crafting com +/− dourado e contagem à direita, Trainer com +/− cinza e contagem no texto, Friends só com o título pequeno, sem +/− | `UI.List`: `opts.selected(data)` (pinta pelo estilo `selected`) e um tipo de linha `header` (glifo, título, contagem, valor à direita, recolher) desenhado pelo próprio `UI.List` | não | Listas das 8 janelas |
| JANB-10 | média | reuso/visual | `Crafting/Window.lua:285-302`, `:759-773`, `Crafting/Overview.lua:245-257`, `Trainer/Window.lua:331-344` | Quatro barras montadas à mão (StatusBar + `Bars.Track` + `RoundFill` + rótulo), com o texto ora "Number" ora "Small". Existe `UI.ProgressBar` (`Widgets/Layout.lua:100-120`), mas sem texto e com `Skin.Box("control")` no lugar do trilho de `Bars.Track` | Dar a `UI.ProgressBar` `opts.text` (fonte Number) e o trilho de `Bars.Track` (filete `rimSoft`, como pede o DESIGN), e trocar as 4 barras | não (widget) | Barra de perícia, progresso "Fabricando", cartões, perícia no treinador |
| JANB-11 | baixa | reuso | `Crafting/Window.lua:740-753`, `Vendor/Buy.lua:272-295` | O mesmo controle de quantidade ("−", caixa numérica, "+", "Máx") está escrito duas vezes, com passos e larguras diferentes | `UI.Quantity(pai, {step, max(), onChange})` em `Widgets/` | não | Quantidade nas duas janelas |
| JANB-12 | baixa | reuso | `Crafting/Core.lua:259-270`, `:452`, `Crafting/Window.lua:786` | O `ns.Fold` próprio sobrou: falta o "ü" e a checagem de valor secreto que o `F.Fold` tem (`Core/Core.lua:69-72`) | Apagar o `ACCENTS` e o `ns.Fold` locais e usar `F.Fold` nas duas chamadas | sim | Busca "pocao" acha "Poção" |
| JANB-13 | baixa | reuso | `Try` em `Trainer/Core.lua:171`, `Vendor/Core.lua:199` (e Friends, Guild, Macros, Mailbox); `QualityRGB` em `Vendor/Buy.lua:52`, `Vendor/Buyback.lua:25`, `Crafting/Window.lua:144` (e `ns.QualityHex` no Auction); `SmallTitle` em `Crafting/Window.lua:86` (e Friends, Guild) | Ajudantes pequenos copiados entre arquivos e partes | `F.Try(func, mensagem, ...)` no núcleo; `T.QualityRGB(qualidade)` no tema; fonte `SmallTitle` em `T.font`. Dentro do Vendor, Buyback usar o `QualityRGB` de Buy (já) | sim (dentro do Vendor) / não (entre partes) | — |
| JANB-14 | baixa | visual | `Trainer/Window.lua:372-377`, `Vendor/Buy.lua:180`, `Vendor/Buyback.lua:70` | Cores literais: na dica de "Treinar tudo", 0.8 / 1 / 0.7, e o vermelho de "não pode usar" (0.9, 0.25, 0.25) | `T.RGBA("textMuted")`, `T.RGBA("text")` e `T.RGBA("danger")` | sim | Dica de "Treinar tudo"; item que não pode usar |
| JANB-15 | baixa | legibilidade | `Crafting/Core.lua:16-37`, `:133` | O cabeçalho do Crafting não acompanha o código em dois pontos. Primeiro, diz que, com a página Profissões do jogo aberta, "a nossa fecha e a do jogo volta", mas o `TakeBook` mostra a nossa visão geral. Segundo, diz que, fechada, só roda o `TRADE_SKILL_SHOW`, mas também ficam o `TRADE_SKILL_DATA_SOURCE_CHANGED` (`:915`), `PLAYER_REGEN_*` (Overview) e os 4 ganchos globais. Já o `CRF_SET_ENABLED_TIP` em inglês diz que a visão geral abre na do jogo, e o ptBR diz o contrário | Reescrever os dois parágrafos e o texto em inglês | sim | — |
| JANB-16 | baixa | desempenho | `Trainer/Core.lua:227-242`, `:256`, `Trainer/Window.lua:355` | Cada leitura chama `Training.Build()` (o plano inteiro da classe), mesmo num treinador de profissão. O `PaintFoot` relê todos os serviços por `Training.Learnable()` a cada `PLAYER_MONEY`, embora o `Book.list` já tenha tipo, custo e profissão | Pular `ClassSpells()` quando `C_Trainer.GetTrainerType() == Enum.TrainerType.Tradeskills`. Somar o "Treinar tudo" do rodapé a partir do `Book.list` (o clique continua no `Training.TrainAll`) | sim | Treinador de profissão e de classe: grupos e total iguais |

Conferido e sem problema:
- `CraftRecipe`, `OpenTradeSkill`, `BuyTrainerService` e `BuyMerchantItem` não têm restrição neste cliente.
- A pergunta de profissão nova do treinador segue o `showDialog` do jogo.
- O `UI.List` mantém a rolagem no `SetData`.
- O clique seguro com "AnyUp" e "AnyDown" lança uma vez só (`securetemplates.lua:810-811`).
- O `GET_ITEM_INFO_RECEIVED` do Crafting só fica registrado enquanto espera um nome.

## 3. Consistência visual (só o que destoa)

- **Profissões (Crafting):**
  - O +/− dos grupos é dourado, e no Treinador é cinza.
  - As linhas têm 20 px; o token `row` é 26, e o Nível usa 36.
  - Os filtros ficam empilhados sob a busca; no Vendedor ficam ao lado dela.
  - O ícone da aba "Subir nível" (`spell_training`) é o mesmo do medalhão do Treinador.
  - As 4 barras não usam `UI.ProgressBar` (JANB-10).
  - Shift ou Ctrl+clique no "Subir nível" põe na lista sem som.
- **Treinador:**
  - O cabeçalho de grupo traz a contagem dentro do texto, e no Crafting ela fica à direita.
  - A dica de "Treinar tudo" tem cores literais.
  - As linhas têm 38 px, e no Vendedor 40.
  - "Aprender" não toca som.
- **Vendedor:**
  - Tem dois rodapés empilhados: o da página (item, quantidade, total, Comprar) e o da janela (dinheiro, lixo, consertar).
  - O vermelho de "não pode usar" é literal.
  - O medalhão repete o ícone da aba Comprar.
  - O clique direito, que compra na hora, não toca som.
  - A cor de qualidade está copiada entre Buy e Buyback.
- **Casa de leilões (parada):**
  - Tem dois botões primários na página Comprar.
  - O dinheiro aparece num chip no título; Treinador e Vendedor o mostram como texto no rodapé.
  - O recorte do ícone é literal, 0.08 (`Auction/Window.lua:95`), no lugar de `Skin.CROP`.
  - O medalhão é provisório, igual à aba Comprar (prompt 79).
- **Família inteira:**
  - Treinador e Vendedor usam linhas de duas linhas sem cabeçalho de colunas.
  - Guild, Friends e Auction usam `UI.Columns` com ordenação.
  - Vale decidir um padrão para as listas de compra e aprendizado.

## 4. Ideias do EllesmereUI (só ideias; nada copiado)

1. **Compra em fila com relatório.** Fica em `EllesmereUIForeverEssentials_Restock.lua` (`Plan`, `Next`, `Step`, `Finish`/`Report`): uma compra por `BAG_UPDATE_DELAYED`, conferindo o que chegou; para no `UI_ERROR_MESSAGE` e diz no fim o que comprou e quanto gastou.
   - Valor: a compra de vários lotes no Vendedor fica confiável (JANB-02).
   - Esforço: pequeno.
   - Como faríamos: um `Run` como o do Crafting, com barra de progresso no rodapé da página e resumo com `F:Print`.
2. **Trocar postos nas barras depois de treinar.** Fica em `EllesmereUIForeverEssentials_Uprank.lua` (`Check`, `SwapSlot`, `UprankPending`): o posto novo substitui os antigos nas barras, fora de combate e com o cursor vazio, e avisa no chat.
   - Valor: alto num cliente com postos.
   - Esforço: médio.
   - Como faríamos: um link "Atualizar barras (N)" no rodapé do Treinador depois do "Treinar tudo", com `F:RunOutOfCombat`, `GetActionInfo`, `PickupSpell` e `PlaceAction`. As 180 casas só são percorridas quando um posto subiu.
3. **Conserto pela guilda com complemento.** Fica em `EllesmereUIQoL.lua`, por volta das linhas 1241-1330 e 1413-1432: `RepairAllItems(true)` deixa o servidor dividir a conta, e um vigia completa com o dinheiro próprio o que o limite diário da guilda não pagou.
   - Valor: o botão "Guilda" do Vendedor não deixa itens sem conserto.
   - Esforço: pequeno, em `Hub/Bags/Merchant.lua:RepairNow` (fora desta seção).
4. **Espaço nas bolsas.** Fica em `EllesmereUIForeverEssentials_JunkItems.lua` (`CountBagSlots`, `onlyLowBagSpace`, `Select`): mostra as casas livres e os lixos mais baratos quando falta espaço.
   - Valor: "Livres: N" no rodapé do Vendedor e o `MaxQuantity` limitado pelo espaço.
   - Esforço: pequeno.
5. **Venda de lixo conferida.** Fica em `EllesmereUIQoL.lua` (`SellJunk`/`Pass`, linhas 1123-1238): reconta depois de cada passada, espera mais a cada tentativa sem efeito e diz quantos não venderam.
   - Valor: o botão "Vender lixo (N)" mostra o resultado real.
   - Esforço: pequeno, no `Hub/Bags/Merchant.lua` (fora desta seção).
