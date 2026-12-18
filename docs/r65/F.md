# R65, agente F: janela de conversa (`Blizzard/Dialogue/`)

Itens: WINA-19 (dividir), WINA-10 (fontes e cores no Theme), WINA-11 (uma função da melhor recompensa),
WINA-17 (ícones do jogo). **Não testado no jogo.** `luacheck`: 0/0 nos meus arquivos (o total dá 2 avisos em
`Hub/ChatTabs.lua`, de outro agente: `FCF_Tab_OnClick` e `CLOSE_CHAT_WINDOW` fora do `read_globals`).
`check_strings`: 0 "defined twice".

A rodada foi interrompida pelo limite de uso antes do script da divisão. Na retomada conferi `git status`/`git diff`:
nenhum arquivo meu tinha sido criado ou alterado pela metade (as mudanças pendentes eram de outros agentes).

## 1. WINA-19: divisão (feita primeiro, só movimento de código)

Feita por script (`split_dialogue.py`, no scratchpad), que corta as versões do HEAD por faixa de linhas, com as
trocas de ligação conferidas uma a uma (cada troca exige achar o texto exatamente uma vez).

| Arquivo | Linhas | O que tem |
|---|---|---|
| `Blizzard/Dialogue/Core.lua` | 1281 → 376 | API (comentário), textos, `D`, layout comum (`D.GAP`, `D.BAR`, `D.FOOTER_H`, `D.ui`), estilos, `D.db`, cores, regras (`D.FOREVER_FIRST_QUEST`, `D.MoneyCare`, `D.Difficulty`), `D.Keyboard`, `D.On`, eventos, tomada das janelas do jogo (`D.Valid`, `D.SetActive`), registro da skin |
| `Blizzard/Dialogue/Window.lua` (novo) | 346 | janela, área da página e o que as páginas põem nela (`D.Paragraph`, `D.Quote`, `D.Section`, `D.Bullet`, `D.Place`, `D.Pool`/`D.Get`), `D.Open`, `D.Finish`, `D.Pressing`, `D.Close`, `D.OnHidden`, `D.HideSoon`, `D.HideQuietly` (novo, `:341`) |
| `Blizzard/Dialogue/Header.lua` (novo) | 343 | faixa, barra de título (`TitleMode`), etiquetas (`D.NewChip`, `D.PaintChip`), cabeçalho de missão e de NPC (`D.SetStripe`, `D.SetHeader`), `D.Portrait`, `D.BuildHeader` (`:162`) |
| `Blizzard/Dialogue/Footer.lua` (novo) | 277 | caixas de tecla, botões, nota, teclas (`D.SetButtons`, `D.SetNote`, `D.HandleKey`...), `D.BuildFooter` (`:85`), `D.ResetFooter` (`:266`), `D.StopTicker` (`:275`) |
| `Blizzard/Dialogue/Rewards.lua` (novo) | 631 | cartões de recompensa, moedas compactas, magias, reputação, marcas da melhor escolha, a seção Recompensas (`D.QuestRewards(page, complete)` `:533`), `D.PaintReward`, `D.MarkChoices`, `D.CancelMarks`, `D.IconBox`, `D.QualityRGB`; os textos das recompensas foram para o `F.AddStrings` dele |
| `Blizzard/Dialogue/Quest.lua` | 1318 → 684 | cabeçalho (etiquetas), cartões de entrega, botões (o "Pagar X e concluir" do R64 intacto), páginas, refazer a página, eventos |

Ligações que a divisão pediu (o resto é cópia literal):
- `Window.lua` `Build` (`:45`) pede as partes na mesma ordem de antes: `D.BuildHeader(window)` (faixa, rosto, cabeçalho),
  `D.BuildFooter(root)`, depois o corpo. `D.ui.body`/`D.ui.area` são as duas peças que outros arquivos leem
  (`D.SetHeader` ancora o corpo; o Espaço rola a área).
- `D.Open` chama `D.ResetFooter(keep)` (teclas, nota, contagem dos botões e a espera do Espaço, que antes eram locais do
  Core); `D.OnHidden` chama `D.StopTicker()`.
- Os eventos do Core usam `D.HideSoon()`/`D.HideQuietly()` no lugar das locais `window`/`quietHide`.
- `Quest.lua` lê `D.IconBox`/`D.QualityRGB` (do `Rewards.lua`, carregado antes) e chama `D.QuestRewards(page, ...)`,
  `D.PaintReward`, `D.MarkChoices`, `D.CancelMarks()`.

Preservado do R64: `D.MoneyCare` (`Core.lua:180`), `D.Difficulty` (`:194`), `D.Keyboard` (`:229`), `D.Valid` (`:308`),
`DLG_QUEST_PAY` e a página de recompensa que sempre pergunta (`Quest.lua:501-513`).

Não feito (de propósito): "juntar o estado da página numa tabela só" (proposta do WINA-19). A tarefa pedia movimento sem
mudar comportamento; o estado agora fica com o dono (`serial` na janela, `openedAt` no rodapé). Fica para depois, se quiser.

## 2. WINA-10: fontes e cores no Theme

- `Theme/Fonts.lua:41-44` (+ doc `:18-21`, laço `:94`): `Reading` 14 `text` (4 px entre linhas), `ReadingTitle` 18
  `title` (3 px), `Caps` 12 `rim`, `KeyCap` 11 `textMuted` (Arial Narrow). A tabela ganhou um 5º campo opcional
  (espaço entre linhas). Os nomes não colidem com o `SmallTitle` do agente A (entrei depois dele, na mesma tabela).
- `Theme/Tokens.lua`: `speech` (`:53`), `xp` (`:54`, o `XP_HEX` |cffc9a0ff), `legendary`/`raid`/`dungeon` (`:67-69`),
  `diffTrivial`/`diffNormal`/`diffHard`/`diffVeryHard` (`:71-74`) e o mapa `T.difficulty` (`:79`: faixa → token; "easy"
  reaproveita `success`, que tem o mesmo valor). Reaproveitados os iguais: `new`=`accent`, `pvp`=`danger`, `elite`/
  `available`=`gold`, `ready`=`success`, `progress`=`textMuted`.
- `Blizzard/Dialogue/Core.lua:159` `D.color` virou nome → token (mais `T.difficulty`); `D.RGB` (`:166`) lê nome, token
  ou tabela. Nenhuma página mudou de chamada.
- Fontes renomeadas nos usos: `Window.lua`, `Header.lua`, `Footer.lua`, `Gossip.lua` (3), `Book.lua` (2).
- `Rewards.lua:605` XP por `T.Paint("xp", ...)`; `:262` ícone inutilizável por `T.RGBA("danger")` (como pede a revisão e
  como as bolsas fazem).
- `docs/DESIGN.md`: linhas novas na tabela de cores e na de fontes.

Mudança de visual possível (pequena):
- as 4 fontes agora são famílias (`NewFont` do Theme, como todas) em vez de `CreateFont` simples: o latim fica igual e
  nomes em cirílico/coreano/chinês passam a aparecer;
- risco: o `SetSpacing` numa família (a API diz que a família é um `SimpleFont`, que tem `SetSpacing`), confira o
  espaço entre linhas;
- o vermelho do item inutilizável fica mais claro (`danger` #F2545C no lugar de 0.9, 0, 0).

## 3. WINA-11: uma função da melhor recompensa

`F.Hub.Quests:BestChoices(done, valid)` em `Hub/Quests.lua:280` (com `UpgradeScore`, `:261`).
- **Por que ali:** é só dado (links, preço, `ns.Upgrade:Compare`), sem frame nem Kit. O Hub não sabe da conversa; a
  conversa a lê em tempo de execução, como o `Blizzard/StatusBars.lua` já lê `F.Hub.Quests:ReadyXP()`. Antes a conversa
  já dependia do `F.Hub.Upgrade`. Nenhuma camada nova.
- **Uso:** `done(best)` uma vez (nil com menos de 2 escolhas): `{count, links, value, price, upgrade, upgradeText}`.
  `valid()` encerra as novas tentativas (3, de 0,4 s, como antes), e cada chamador tem a sua rodada, então o Hub e a
  conversa não se cancelam.
- Hub: `CheckRewards` (`:322`) marca os botões do jogo e imprime a linha no chat. A conversa: `MarkChoices`
  (`Rewards.lua:502`) põe a moeda e o "+N%" nos cartões.

Diferenças pequenas no Hub, que agora segue a regra da conversa:
- escolhas de moeda ficam de fora (antes contavam como "faltando" e geravam 3 tentativas inúteis, 1,2 s de atraso);
- a pilha vale no mínimo 1;
- só os botões vencedores ganham a marca (antes criava texturas em todos os botões de escolha do jogo);
- o `Compare` roda uma vez por item (antes, até 3).

## 4. WINA-17: ícones pintados

- Cadeado da nota do rodapé: `Footer.lua:22`, o cadeado pintado das bolsas (`Hub/Media/lock.tga`). Continua dessaturado e
  tingido de `warning`.
- Retrato reserva (NPC sem rosto): `Header.lua:28`, o livro pintado `Media/Dialogue/book.tga`. Fica dentro da máscara
  redonda: os cantos podem ser cortados, como no livro do jogo.
- Moeda do maior preço:
  - desenho provisório novo `Media/Dialogue/coin.tga` (`tools/make_tool_icons.py`, `coin()` `:246`, pasta própria
    `:287`), usado em `Rewards.lua:223`;
  - o Hub também usa (`Hub/Quests.lua:233`, a marca nos botões da janela do jogo).
- Prompt do definitivo: `temp/prompts/icons/57-dialogue-icons.md`, seção "Complemento (R65)". A folha 57 já foi gerada,
  por isso pedi uma 2ª folha 2×2, `57-dialogue-b.png`, só com a moeda.
- O cadeado e o livro já existiam pintados e não precisam de arte.

## Roteiro de teste no jogo

Arquivos novos: **reiniciar o jogo** (um `/reload` não acha os arquivos novos).

| R65-F-01 | Conversa (gossip) | Falar com um NPC de várias opções: janela, cabeçalho com retrato e reputação, opções numeradas e rodapé iguais a antes; 1-9 e Esc funcionam | ⬜ |
| R65-F-02 | Conversa, missão | Aceitar uma missão pela lista do NPC: abre a página da missão (faixa e etiquetas coloridas como antes), Espaço aceita, a janela some e volta à lista | ⬜ |
| R65-F-03 | Conversa, texto | A fala do NPC (texto morno, barra dourada) e os objetivos (losango) com o mesmo espaço entre linhas de antes; títulos de seção em maiúsculas douradas | ⬜ |
| R65-F-04 | Conversa, entrega | Missão em andamento: botão Continuar travado, a nota com o cadeado (agora o cadeado pintado, laranja) e o motivo | ⬜ |
| R65-F-05 | Conversa, recompensa | Missão com 2 ou mais escolhas: moeda pintada no cartão de maior preço e "+N%" no de melhor melhoria; Tab e 1-9 escolhem | ⬜ |
| R65-F-06 | Chat | Na mesma entrega: a linha "valor/melhoria" do Hub aparece **uma vez** no chat | ⬜ |
| R65-F-07 | Janela do jogo (skin da conversa desligada) | Entregar missão com escolhas: a moeda pintada no botão de maior preço e o "+N%" no de melhoria | ⬜ |
| R65-F-08 | Conversa, recompensa | Missão que cobra ouro: o 1º Espaço só troca o botão para "Pagar X e concluir"; o 2º paga (R64 intacto) | ⬜ |
| R65-F-09 | Conversa, recompensas | XP em roxo claro na linha "Você receberá"; item que não pode usar com o ícone em vermelho (um pouco mais claro que antes) | ⬜ |
| R65-F-10 | Conversa, objeto | Missão de um quadro de avisos ou de um item: o retrato reserva é o livro pintado | ⬜ |
| R65-F-11 | Livro | Ler um livro ou uma carta: título e texto na mesma fonte e espaço de antes; setas e Espaço viram a página | ⬜ |
| R65-F-12 | Masmorra | Com "Usar a janela do jogo em masmorras", entrar numa masmorra: volta a janela do jogo; sair: volta a nossa | ⬜ |
| R65-F-13 | Conversa → serviço | Escolher "treinar"/"comprar" num NPC: a conversa some sem fechar a janela do serviço | ⬜ |

## Arquivos novos e TOC

- Novos:
  - `Blizzard/Dialogue/Window.lua`, `Header.lua`, `Footer.lua` (no TOC depois do `Core.lua`);
  - `Blizzard/Dialogue/Rewards.lua` (no TOC antes do `Quest.lua`);
  - `Media/Dialogue/coin.tga`.
- Ordem no TOC: Core, Window, Header, Footer, Gossip, Rewards, Quest, Book, Spoken. O `Rewards.lua` precisa vir antes do
  `Quest.lua`: o `Quest.lua` lê `D.IconBox` ao carregar.

## APIs do cliente

Nenhuma API nova. `GetQuestItemInfoLootType` já estava no `read_globals`; o Hub passa a usá-la. `SetSpacing` em família de
fonte: a documentação do cliente (`fontdocumentation.lua`) diz que `CreateFontFamily` devolve `SimpleFont`, que tem
`SetSpacing` (`simplefontapidocumentation.lua`).

## Pedidos fora do meu escopo

1. `Theme/Skin.lua`: mover `Skin.styles.dialogueCard` e `dialogueCardMuted` (hoje em `Blizzard/Dialogue/Core.lua`, só
   com nomes de tokens, sem valor literal) para o `Skin.styles`. Nome sugerido: `cardRow` / `cardRowMuted`. Quando
   mover, apago as duas definições do Core e troco o nome em `Gossip.lua:269, 334`.
2. `tools/import_icon_sheets.py`: para a folha 57-b, acrescentar
   `DIALOGUE_B = folder("../Media/Dialogue", ["coin"]) + [None] * 3` e `("arte/icones/57-dialogue-b.png", 2, 2, DIALOGUE_B)`
   em `SHEETS`.
3. `Blizzard/Training/Tab.lua:194-199` (agente do grimório): o `LevelText` pode pintar com `T.RGBA(T.difficulty[faixa])`
   (a faixa pode sair do `F.Dialogue.Difficulty`), como pede o WINA-10.
4. Outro agente criou `T.QualityRGB` (`Theme/Tokens.lua`), igual ao `QualityRGB` do `Rewards.lua`. Não troquei para não
   depender de trabalho em andamento. Quando estiver firme: `local QualityRGB = T.QualityRGB` no `Rewards.lua`.

## Pendências e riscos

- O espaço entre linhas das fontes de leitura agora vem de famílias (R65-F-03 e R65-F-11 conferem).
- WINA-16 na parte da conversa (`Spoken.lua:142, 223`: `1, 1, 1` literal no `AddDoubleLine`) não feito; o item não
  era meu. Detalhe: `T.RGBA` devolve 4 valores e não serve direto ali.
- Ideia 4 do EllesmereUI (esperar o `GET_ITEM_INFO_RECEIVED` no lugar das 3 tentativas): não feita. Agora o lugar é um
  só, o `Quests:BestChoices`.
- Ciano das etiquetas "Nova"/"Diária" e dos números de tecla (seção 3 da revisão): não mexi.

## Maquetes desatualizadas

`docs/interfaces/dialogo.html`:
- a moeda da marca de maior preço ainda é a do jogo (`img/game/ui-goldicon.png`, linhas 240 e 316). Deve virar
  `Media/Dialogue/coin` (precisa do PNG em `img/Media/Dialogue/coin.png`, por `tools/html/assets.py`);
- as referências de código citam `Core.lua:395-411` e outras linhas do Core e do `Quest.lua`. Agora estão em
  `Header.lua` (`TitleMode`), `Window.lua`, `Footer.lua` e `Rewards.lua` (os cartões; `CELL_H` etc.). O rodapé da
  página (linha 128) deve listar os arquivos novos;
- o cadeado da nota do rodapé, se aparecer na maquete, passa a ser o cadeado pintado das bolsas.
