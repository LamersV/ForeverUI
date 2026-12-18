# R65-I: Correio, Macros e Vendedor nas receitas comuns (refatoração)

Agente I. Nada aqui foi testado no jogo. `luacheck . -q`: 0 warnings / 0 errors nos meus 13 arquivos (a árvore
toda deu 1 warning, em `Crafting/Window.lua:393`, de outro agente: ver seção 7). `check_strings.py`: 1641 chaves,
0 "defined twice".

Nenhuma receita compartilhada foi mexida (`Widgets/`, `Blizzard/Window.lua`, `Settings/`, `Core/`, `Theme/`, TOC,
`.luacheckrc`): todas couberam como estão. Só `/reload` (nenhum arquivo novo).

## 1. O que mudou, janela por janela

### Correio (`Mailbox/`)

| Onde | Antes | Agora |
|---|---|---|
| `Core.lua:759-822` | `passthrough`/`switching`, `Take`, `Hook` (no `Loaded`), `Closed`, `OpenGameWindow`, `TakeBack`, `AtMailbox` à mão | `F.SkinKit.StandIn("MailFrame", {addon = "Blizzard_MailFrame", session = true, away = L.MBX_NOT_AT_MAILBOX, closeSession` (CloseMail só sem `MailFrame`), `onTake` (esconde a `OpenMailFrame` à vista), `onHide = Run:Stop("closed")`, `onGive = SendShowing(SendMailFrame à vista)})`. `ns.Closed` = `Run:Stop("closed"); ns.SendShowing(false); stand:Closed()`; `ns.AtMailbox/OpenGameWindow/TakeBack` = `stand:*`. Sem `closedEvent` (o `MAIL_CLOSED` continua só com a janela aberta, `Window.lua:109`) |
| `Core.lua:311` | `Try` com `pcall` e `MBX_FAILED` | `F.Try(func, nil, ...)` |
| `Window.lua:57-74` | link "Janela do jogo" à mão (`BuildHeader`), marcadores laterais à mão, `ns.tab` | `UI.Window{scale, titleLink = {L.WIN_GAME_WINDOW, L.MBX_GAME_WINDOW_TIP}}` (`:130-131`); `Kit.OwnSideTabs(frame, specs, ns.ShowTab)` e `frame.Tabs:Paint(key)`; `ns.ApplyScale` = `frame:ApplyScale()`; `ns.tab` saiu (ninguém lia) |
| `Inbox.lua:106` | `R.list.fuiEmpty:SetText` | `R.list:SetEmptyText` |
| `Inbox.lua:181, 510` | textura `row.sel` (`accentSoft`) | `selected = IsSelected` (mesma regra: remetente, assunto e índice da cópia `R.sel`) |
| `Inbox.lua:407`, `Send.lua:352` | "Anexos" em `Small` + `SetTextColor(title)` | fonte `SmallTitle` |
| `Send.lua:359-377` | `EditBox` multilinha à mão num `Skin.Box(card, "card")`, placeholder próprio | `UI.TextArea{box = "card", inset = GAP, placeholder = L.MBX_BODY, maxLetters = 500}`; por cima: `area.edit` com `OnTabPressed` (vai ao ouro) e `OnMouseUp` (item no cursor anexa), `area` com `OnMouseUp = Drop` (no lugar do da receita: anexa ou dá o foco) e `OnReceiveDrag`. `S.body` é a área: `SetValue("")`, `GetValue()`, `SetFocus()` |
| `Settings.lua` | 4 linhas copiadas | `S:WindowOptions(P, {enabled, rows = "summary", apply, reset})` |

### Macros (`Macros/`)

| Onde | Antes | Agora |
|---|---|---|
| `Core.lua:427-444` | `Take`/`Hook`/`OpenGameWindow` à mão, gancho no `Loaded` | `F.SkinKit.StandIn("MacroFrame", {addon = "Blizzard_MacroUI", showGame = ShowMacroFrame})`, sem `toggle` (a nossa sempre abre, como antes) |
| `Core.lua:168-174` | `Try` com `pcall` e `MAC_FAILED` | recusa em combate (`MAC_COMBAT`) e depois `return F.Try(func, nil, ...)` (devolve `true, índice`, como antes) |
| `Window.lua:513-525` | link à mão, `SetScale` limitado | `UI.Window{scale, titleLink}`; o `onClick` do link faz `SaveIfChanged` antes, como antes |
| `Window.lua:77-147` | cabeçalho "Conta"/"Personagem" desenhado no `UpdateRow` (ramo `item.header`), `row.sel` | `{header = true, text, right = "n / 120"}` com `headers = true` (resolve o JANA-07: sem realce, sem clique, sem arrastar); as células em `body`, ancoradas uma vez no `BuildRow`; o `UpdateRow` só preenche; `selected = IsSelected`; `SetEmptyText` |
| `Window.lua:320-332` | `EditBox` à mão num `Skin.Box(card, "control")`, placeholder e contador próprios, `OnEditFocus*` → `PaintEditor` | `UI.TextArea{box = "control", inset = GAP, placeholder = L.MAC_TEXT_HINT, maxLetters = 255, count = true, onChange}`; `E.card` = a área (o seletor de ícones continua `SetAllPoints(E.card)` e a esconde), `E.count = card.count` (a cor âmbar em 255 continua no `PaintEditor`, `:234`); `LoadEditor` usa `E.card:SetValue(E.body)` |
| `Settings.lua` | 3 linhas copiadas | `S:WindowOptions` |

### Vendedor (`Vendor/`)

| Onde | Antes | Agora |
|---|---|---|
| `Core.lua:655-699` | `Take`/`Hook`/`Closed`/`OpenGameWindow`/`TakeBack`/`KeepConcealed`/`AtMerchant` e o `MERCHANT_CLOSED` à mão | `Kit.StandIn("MerchantFrame", {addon = "Blizzard_UIPanels_Game", session = true, away = L.VND_NOT_AT_MERCHANT, closeSession = CloseMerchant, closedEvent = "MERCHANT_CLOSED"})`; `ns.Closed` = `Finish(L.VND_STOP_CLOSED); ForgetAwaited(); stand:Closed()` |
| `Core.lua:216, 542, 553` | `Try` com `VND_FAILED`; a fila também usava `VND_FAILED` | `F.Try(func, nil, ...)`; a fila usa `L.WIN_FAILED` (mesma frase) |
| `Window.lua:57-74, 197-198` | como no correio | `titleLink`, `scale`, `Kit.OwnSideTabs`; `ns.tab` saiu |
| `Buy.lua:56` | `QualityRGB` local | `T.QualityRGB` (`ns.QualityRGB` continua para o `Buyback.lua:22`) |
| `Buy.lua:118, 182, 348` | `fuiEmpty`, `row.sel` | `SetEmptyText`, `selected = IsSelected` |
| `Buy.lua:210-229, 286-302` | − [n] + Máx à mão (4 peças, `R.max` com `VND_MAX`) | `UI.Quantity{width = 52, digits = 4, step = Lot, max = Top, maxText = L.WIN_MAX, maxTip = L.VND_MAX_TIP, onChange}` ancorado pela direita no total. O `SetQty` (lotes inteiros) **ficou**: ver seção 3 |
| `Buy.lua:311-317` | `StatusBar` + `Bars.Track` + `RoundFill` à mão | `UI.ProgressBar{height = 14 + 4, text = true, font = "SmallText"}` (mesma geometria: trilho de 18, barra 2 px para dentro; `SmallText` = o `Small` na cor `text` de antes); `R.progress:SetText` |
| `Settings.lua` | 3 linhas copiadas | `S:WindowOptions` |

### Textos

Saíram 17 chaves (en e ptBR): `MBX_GAME_WINDOW`, `MBX_FAILED`, `MBX_SET_SCALE`, `MBX_SET_SCALE_TIP`, `MBX_SET_RESET`,
`MAC_GAME_WINDOW`, `MAC_FAILED`, `MAC_SET_SCALE`, `MAC_SET_SCALE_TIP`, `MAC_SET_RESET`, `MAC_CHARS` (o "%d / %d" agora é
o da receita), `VND_GAME_WINDOW`, `VND_FAILED`, `VND_MAX`, `VND_SET_SCALE`, `VND_SET_SCALE_TIP`, `VND_SET_RESET`.
Ficam as `*_GAME_WINDOW_TIP`. `MBX_DAYS`/`MBX_HOURS` ficam: são "faltam" (prazo da carta, `ns.Left`), não "há quanto"
(`F.Ago` diz "< 1 h" e a carta diz no mínimo "1 h").

## 2. Diferenças visíveis (só as que a receita unifica)

1. **Linha selecionada sob o mouse** (correio, macros, vendedor): só ciano. Antes, o ciano por cima do dourado do realce.
2. **Macros, cabeçalhos "Conta n / 120" e "Personagem n / 30"**: mesmo lugar (8 px) e cores, agora com o filete dourado
   suave no pé; sem realce dourado, sem clique, sem arrastar (antes acendiam e aceitavam o arrasto, que não fazia nada).
3. **Macros, caixa do texto**: o filete acende ciano com o foco (o estilo `control` da receita; antes ficava sempre
   neutro); o texto rola quando passa da caixa e acompanha o cursor; a área de texto fica ~20 px mais estreita à
   direita (o lugar da barra de rolagem).
4. **Macros, contagem "n / 255"**: agora em letras (`GetNumLetters`, como o editor do jogo:
   `blizzard_macroui.xml:134`), antes em bytes (`#E.body`). Com acentos o número fica menor e bate com o limite da
   caixa (`SetMaxLetters(255)`, letras). O âmbar em 255 continua.
5. **Correio > Enviar, texto da carta**: recuo de 8 px em volta (antes 12 nos lados e 8 em cima/embaixo; a receita tem
   um recuo só), mais o lugar da barra à direita; o texto rola (antes, uma carta de 500 letras podia passar da caixa).
   O cartão não muda com o foco (`card` não tem estado de foco).
6. **Vendedor, "Máx" → "Máx."** (`WIN_MAX`, ptBR; o inglês continua "Max").
7. Sem diferença: a barra da fila do vendedor (já era `Bars.Track`), os "Anexos" (`SmallTitle` = 11 dourado), o link
   "Janela do jogo" e as dicas, as opções (mesmas frases pelas chaves `WIN_*`).

## 3. Decisões e alternativas descartadas

- **Vendedor: `UI.Quantity` sem trocar a regra dos lotes.** A receita só limita de 1 a `max()` e anda de `step` em
  `step`; não arredonda para lote inteiro nem tem mínimo de um lote (digitar 7 num lote de 5 daria 7, e o total
  mostraria 1,4 lote). O `SetQty` do vendedor continua sendo a regra (`onChange` → `SetQty` → `q:SetValue(R.qty, true)`,
  silencioso, sem laço) e o `max` da receita é o mesmo topo de antes (`max(MaxQuantity, lote)`), então o − / + / digitado
  / Máx dão exatamente os números de antes (conferi 0, vazio, 7, acima do máximo, sem dinheiro). Custo: uma chamada a
  mais de `ns.MaxQuantity` por pintura do rodapé (o `Set` da receita relê o topo). Alternativa descartada: um
  `opts.snap`/`lots` no `UI.Quantity` (mexer na receita compartilhada sem necessidade; fica como sugestão, seção 7).
- **`UI.DetailCard` não entrou**: o painel da carta (correio) fica sempre à vista com "Clique numa carta para ler", tem
  texto que rola e a grade de anexos; o editor de macros é um editor; o vendedor não tem ficha. A receita (fechada até
  `Open`, com X, encolhendo a lista) mudaria o comportamento. A lista do A também não a pedia para estas três.
- **Macros: sem `HookScript` de foco para o `PaintEditor`.** O foco só servia para o placeholder, que agora é da receita.
- **Correio: `onTake` esconde a `OpenMailFrame`**: antes só no `TakeBack`; na tomada normal ela não está à vista (sem
  efeito). `onGive` (o `SendShowing`) passa de depois para antes do `Reveal` (sem efeito).
- **Ganchos criados no carregamento do arquivo** (`Kit.StandIn`), não mais no `Loaded`: o `enabled()` lê `ns.db` com
  guarda, como Guild/Friends. A `MerchantFrame` já existe nesse momento (é feita no início).
- O recuo `-(T.size.scrollBar + 6)` do texto da carta aberta (`Inbox.lua:421`) ficou: não há receita para ele (é um
  `UI.ScrollArea` de leitura, não um `UI.TextArea`).

## 4. Roteiro de teste no jogo

| R65-I-01 | Caixa de correio | Abrir: a nossa abre na Caixa de entrada, a do jogo não aparece; Esc fecha (andar de novo até a caixa reabre) | ⬜ |
| R65-I-02 | Correio | Afastar-se da caixa com a nossa aberta: fecha; com "Pegar tudo" em andamento, para e dá o resumo | ⬜ |
| R65-I-03 | Correio | "Janela do jogo" (dica como antes): a nossa fecha e a do jogo volta como era; na aba Enviar dela, o clique direito nas bolsas anexa | ⬜ |
| R65-I-04 | Correio | Com a do jogo aberta e uma carta lida nela, `/foui mail`: a nossa volta e a carta do jogo some | ⬜ |
| R65-I-05 | Correio > Caixa de entrada | Clique numa carta: linha ciano (sob o mouse continua ciano), painel com a carta; busca sem resultado: "Nenhuma carta com essa busca." | ⬜ |
| R65-I-06 | Correio | Marcadores laterais: clique troca a página com som; clique no marcado não faz nada; Responder vai para Enviar com o marcador certo | ⬜ |
| R65-I-07 | Correio > Enviar | Texto: placeholder some com o foco; Tab vai ao ouro; texto longo rola e acompanha o cursor; para em 500 letras | ⬜ |
| R65-I-08 | Correio > Enviar | Com um item no cursor, clicar ou soltar na caixa do texto: o item entra num anexo; sem item, o clique põe o cursor | ⬜ |
| R65-I-09 | Correio > Enviar | Enviar: a carta vai e o texto limpa; Limpar limpa o texto; "Anexos" dourado pequeno como antes | ⬜ |
| R65-I-10 | Opções > Social > Correio | Nossa janela, Resumo no chat, Tamanho da janela (muda ao arrastar), Voltar a janela...; desligar com a nossa aberta passa à do jogo | ⬜ |
| R65-I-11 | `/macro` | A nossa abre, a do jogo não pisca; `/macro` de novo com a nossa aberta: continua aberta | ⬜ |
| R65-I-12 | Macros | Com texto alterado, "Janela do jogo": salva, a nossa fecha, a do jogo abre; fechar a do jogo e `/macro`: a nossa volta | ⬜ |
| R65-I-13 | Macros | Cabeçalhos "Conta n / 120" e "Personagem n / 30": dourados com filete no pé, sem realce, sem clique, sem arrastar | ⬜ |
| R65-I-14 | Macros | Clique numa macro: linha ciano; arrastar a linha ou o ícone para uma barra põe a macro; dica com o texto | ⬜ |
| R65-I-15 | Macros > editor | Contagem "n / 255" (com acentos conta letras, como a do jogo), âmbar em 255, não passa disso; foco acende o filete ciano; Esc sai do texto | ⬜ |
| R65-I-16 | Macros > editor | Texto longo rola; trocar de macro com mudança salva e a seleção segue a macro (o nome muda a ordem); Desfazer volta; em combate o aviso e Salvar desligado | ⬜ |
| R65-I-17 | Macros > ícone | Clique no ícone: a grade toma o lugar do texto (a contagem fica); escolher um ícone volta ao texto como estava | ⬜ |
| R65-I-18 | Opções > Jogo > Macros | Nossa janela, Tamanho da janela, Voltar a janela... | ⬜ |
| R65-I-19 | Vendedor | Falar com um vendedor: a nossa abre em Comprar; clique direito nas bolsas vende; Esc ou afastar-se fecha as duas | ⬜ |
| R65-I-20 | Vendedor | "Janela do jogo": a do jogo volta como era; `/foui vendor` traz a nossa; fechar a conversa (MERCHANT_CLOSED) fecha a nossa | ⬜ |
| R65-I-21 | Vendedor > Comprar | Linha selecionada ciano; busca sem resultado: "Nada com essa busca." | ⬜ |
| R65-I-22 | Vendedor > Comprar | Item em lote de 5: − e + de 5 em 5; digitar 7 vira 5, 0 ou vazio vira 5; "Máx." põe o máximo; o total acompanha | ⬜ |
| R65-I-23 | Vendedor > Comprar | Comprar mais que um lote grande: barra "Comprando 40 / 100" com trilho escuro e filete dourado, texto branco; some no fim; resumo no chat | ⬜ |
| R65-I-24 | Vendedor > Comprar | Item pago com outro item / moeda, ou de 150 de ouro ou mais: pergunta antes; clique direito compra um lote | ⬜ |
| R65-I-25 | Vendedor | Rodapé: Vender lixo, Consertar e Guilda como antes; Recompra compra de volta | ⬜ |
| R65-I-26 | Opções > Jogo > Vendedor | Nossa janela (desligar com a nossa aberta passa à do jogo), Tamanho da janela, Voltar a janela... | ⬜ |

## 5. Arquivos novos e TOC

Nenhum arquivo novo, nenhuma entrada no TOC. Só `/reload`.

## 6. APIs do cliente e fatos

- Nenhuma API nova, nenhum `read_globals` novo.
- Confirmado: o editor de macros do jogo conta **letras** (`MacroFrameText:GetNumLetters()`,
  `temp/jogo/codigo/addons/blizzard_macroui/blizzard_macroui.xml:134`); a nossa contagem antiga contava bytes.

## 7. Pendências, riscos e pedidos fora do escopo

- **Outro agente:** `Crafting/Window.lua:393: unused function 'IsSelected'` (único warning da árvore; não é meu).
- **Sugestão (fora do escopo, não feita):** `UI.Quantity` com uma opção de lote inteiro (`opts.whole = true`: arredonda
  ao `step` mais próximo e o mínimo é um `step`), que apagaria o `SetQty` do vendedor (`Vendor/Buy.lua:210-229`).
- **Risco:** o `UI.TextArea` segue não visto no jogo; aqui ele aparece sempre (texto da carta e das macros), não só em
  "Editar". O `OnMouseUp` da caixa do correio é trocado de propósito (o "soltar item"); o resto do comportamento da
  receita fica.
- **Risco baixo:** o vendedor chama `ns.MaxQuantity` uma vez a mais por pintura do rodapé (lê as bolsas); a pintura só
  vem de eventos e cliques.
- `list.fuiEmpty` não é mais lido por estas três janelas.

## 8. Maquetes desatualizadas (`docs/interfaces/`)

- `correio.html`: linha selecionada sob o mouse só ciano; caixa do texto da carta com recuo de 8 px e barra de rolagem
  quando o texto passa da caixa.
- `macros.html`: cabeçalhos "Conta"/"Personagem" com filete dourado no pé (sem realce); linha selecionada só ciano;
  caixa do texto com filete ciano no foco e o lugar da barra à direita.
- `vendedor.html`: "Máx" → "Máx."; linha selecionada sob o mouse só ciano.
