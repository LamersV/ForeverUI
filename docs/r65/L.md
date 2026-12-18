# R65, agente L: arte que falta gerar + dois acertos da conversa

Não testado no jogo. Verificação: `tools\bin\luacheck.exe . -q` = 0 warnings / 0 errors (287 arquivos);
`python -I tools/check_strings.py` = 0 defined twice. O importador não foi rodado (nenhuma folha nova existe);
as entradas novas foram conferidas por script (tamanho da lista = colunas x linhas, sem nome repetido).

## Tarefa 1: folhas 73-86 e 57-b no importador, prompts conferidos, PENDENTES.md

### `tools/import_icon_sheets.py`
- `:176-221`: 14 constantes novas (DIALOGUE_B, MAILBOX, SOCIAL_IGNORED, SOCIAL_BNET, CRAFTING_RECIPES,
  CRAFTING_LEVELUP, AUCTION_HOUSE, AUCTION_PRICE, SPELLBOOK_ALL, BYTYPE, COPY, EDGE_ARROW, GROUPMARKS, BAGEMPTY),
  com o comentário de onde vem cada uma.
- `:262-275`: as 14 linhas em `SHEETS`, depois da 72, na ordem dos números.

| Folha | Grade | Saída | Hoje no código |
|---|---|---|---|
| 57-dialogue-b | 2x2 | `Media/Dialogue/coin` | existe (provisório de `make_tool_icons.py`), `Rewards.lua:209`, `Hub/Quests.lua:233` |
| 73-mailbox | 2x1 | `Media/Micro/micro_mail`, `Media/Tabs/mail_takeall` | novo; `Mailbox/Core.lua:263` usa `mail_inbox` |
| 75-social-ignored | 2x2 | `Media/Tabs/social_ignored` | novo; `Friends/Window.lua:63` usa `social_quickjoin` |
| 76-social-bnet | 2x2 | `Media/Tabs/social_bnet` | novo; `Friends/Window.lua:55` usa `social_friends` |
| 77-crafting-recipes | 1x1 | `Media/Tabs/crafting_recipes` | **sem uso** (ver abaixo) |
| 78-crafting-levelup | 1x1 | `Media/Tabs/crafting_levelup` | novo; `Crafting/Window.lua:64` usa `spell_training` |
| 79-auction-house | 1x1 | `Media/Micro/micro_auction` | novo; `Auction/Core.lua:66` usa `auction_buy` |
| 80-auction-price | 1x1 | `Media/Tabs/auction_price` | **sem uso** (ver abaixo) |
| 81-spellbook-all | 1x1 | `Media/Tabs/spellbook_all` | novo; `Blizzard/Training/All.lua:117` usa `char_skills` |
| 82-bags-bytype | 1x1 | `Hub/Media/bytype` | existe (provisório), `Hub/Bags/Container.lua:916` |
| 83-chat-copy | 2x2 | `Hub/Media/copy` | existe (provisório), `Hub/ChatSidebar.lua:84`, `Hub/Chat.lua:127` |
| 84-edge-arrow | 2x2 | `Map/Media/Pins/edge_arrow` | existe (provisório), `Map/OwnMinimap.lua:39`, `Map/WorldMarker.lua:52` |
| 85-groupfinder-marks | 2x2 | `Media/GroupFinder/mark_guild`, `mark_friend`, `ask_join` | novos; `Groups/UI/List.lua:32-33` usa emprestados |
| 86-bag-slot-empty | 1x1 | `Media/Bags/bag_empty` | novo; `Hub/Bags/Container.lua:1366` usa `bag_backpack` |

Os caminhos dos 4 provisórios batem com o código (o import grava por cima, `/reload`). Os outros 10 arquivos são
novos: depois do import, o código precisa apontar para eles (cada prompt diz onde) e o jogo precisa ser reiniciado.

### Prompts corrigidos (`temp/prompts/icons/`)
- **77-crafting-recipes**: contradizia o código. A página Receitas não tem mais marcador próprio (um por profissão,
  `FillTabs` em `Crafting/Window.lua:221`); o `prof_overview` da tabela `TABS` é o ícone certo da visão geral, não
  provisório. Marcado "SEM USO HOJE: NÃO GERE"; a linha no `SHEETS` fica para um uso futuro.
- **78-crafting-levelup**: a regra de leitura citava a "outra página" (o livro de receitas da 77) e as profissões no
  topo; agora descreve a coluna real (Profissões, um marcador por profissão, Subir nível por último).
- **79-auction-house**: contradizia o código (falava da janela de leilões própria, que saiu em 16/12). Agora: só o
  ícone da página de opções Jogo > Casa de leilões, a 16 px, prioridade baixa; destino decidido
  `Media/Micro/micro_auction` (o prompt dizia "por exemplo"). Faltavam READABILITY, QUALITY CHECK e o "depois de
  gerar": acrescentados.
- **80-auction-price**: incompleto (sem arquivo de destino) e citava `Auction/Buy.lua`/`Sell.lua`, que não existem
  mais. Destino decidido `Media/Tabs/auction_price` (junto dos ícones de leilão); marcado "SEM USO HOJE: NÃO GERE";
  acrescentadas READABILITY, QUALITY CHECK e o "depois de gerar".
- **73-mailbox**: descrevia o `mail_send` como "envelope com seta"; ele é um envelope com asinhas ciano (prompt 45).
  Corrigido nas duas partes (português e inglês).
- **75-social-ignored** e **76-social-bnet**: não diziam o que fazer depois de gerar (nome, import, a troca no
  `Friends/Window.lua`); acrescentado.
- Todos (57-b, 73, 75, 76, 78, 81-86): "acrescente a folha no `import_icon_sheets.py`" virou "a folha já está no
  `SHEETS` desde a R65", com grade e saída.
- Não existe prompt 74 (nada no disco cita "74-").

### Prompts antigos (50 a 72)
Todos têm `.png` em `temp/arte/icones/` e todos os `.tga` de saída existem e são mais novos que a folha (conferido
por script sobre o `SHEETS`). Os ícones são usados no código (conferido por Grep: bolsas, cemitério/corpo, vendedor,
missões, espaços do equipamento, leilão, treino, conversa, procurar grupo, especializações, social, marcas de grupo,
medalhão social, Mapa 3D, bestiário, livro-caixa, macro, cadeado, páginas do personagem). Nenhum ainda provisório.

### `temp/prompts/icons/PENDENTES.md` (novo, para o usuário)
12 folhas em ordem de prioridade (provisórios sempre na tela primeiro: 83, 84, 82, 57-b; depois os emprestados com
sentido errado ou repetido: 85, 76, 75, 81, 78, 86, 73, 79), cada uma com prompt, nome do `.png`, grade, onde
aparece, o que é hoje e o que fazer depois; 77 e 80 em "não gere"; o comando único
`python -I tools/import_icon_sheets.py temp` e o lembrete `/reload` (provisórios) / reiniciar o jogo (arquivos novos).

## Tarefa 2: estilos dos cartões e cor da qualidade

- `Theme/Skin.lua:63-67`: estilos novos `cardRow` e `cardRowMuted` em `Skin.styles`, junto de `card` (nome sugerido
  pelo agente F, `F.md:131`; genérico porque o Theme não conhece a conversa). Mesmos tokens de antes:
  `cardRow` = surface/edge, hover e pressed com edgeHover; `cardRowMuted` = control/line no normal.
- `Blizzard/Dialogue/Core.lua`: saíram as duas definições `Skin.styles.dialogueCard*` (uma parte escrevendo na tabela
  do Theme) e o `local Skin`, que ficou sem uso.
- `Blizzard/Dialogue/Gossip.lua:269, 334`: `cardRow` / `cardRowMuted`.
- `Blizzard/Dialogue/Rewards.lua`: saiu o `QualityRGB` local e o `D.QualityRGB`; `:252` chama `T.QualityRGB`;
  cabeçalho `:12-13` atualizado.
- `Blizzard/Dialogue/Quest.lua:101, 288`: lia `D.QualityRGB`; agora `T.QualityRGB`.
- Resultado igual: o `T.QualityRGB` é o mesmo código, com dois detalhes. Ele confere `issecretvalue` antes de comparar
  (o antigo daria erro com qualidade secreta) e devolve 3 valores sem qualidade (o antigo devolvia 4, com o alfa de
  `text`). Os dois chamadores só leem `r, g, b`.
- `docs/DESIGN.md:144` (compartilhado, Edit): linha dos estilos `cardRow`/`cardRowMuted`.

### Roteiro de teste

| R65-L-01 | Conversa com um NPC de várias opções | As opções aparecem como cartões escuros de filete fino; com o mouse em cima, fundo e filete acendem como antes | ⬜ |
| R65-L-02 | Conversa, opção já escolhida (ex.: voltar a um NPC de missão em andamento) | A opção escolhida fica mais apagada (fundo de campo, filete fraco) e acende com o mouse, como antes | ⬜ |
| R65-L-03 | Janela de missão com recompensas à escolha (verde/azul/roxo) | O filete de cada cartão de recompensa tem a cor da qualidade do item, como antes | ⬜ |
| R65-L-04 | Entregar missão que pede itens | O cartão do item pedido tem o filete na cor da qualidade, como antes | ⬜ |

Só `/reload` (nenhum arquivo novo do jogo nesta parte).

## Arquivos novos / TOC
- Nenhum arquivo lido pelo jogo; nada no TOC.
- Novo fora do git: `temp/prompts/icons/PENDENTES.md` e este relatório.

## APIs / fatos do cliente
Nenhuma API nova.

## Fora do escopo (pedidos e observações)
1. `Crafting/Window.lua:60`: o comentário "(provisional: temp/prompts/icons/77-*, 78-*)" está velho para o 77 (o
   `prof_overview` da visão geral é o ícone certo); deveria citar só o 78 na linha `level`.
2. `.claude/CLAUDE.md` (seção Mapa): diz que o ícone do "Mapa 3D" é provisório (prompt 66). A folha
   `66-map3d.png` foi gerada e importada em 22/11 (commit `cbea110`, 7 min depois da folha).
3. Depois que o usuário gerar as folhas, as trocas de caminho (uma linha cada): `Mailbox/Core.lua:263`,
   `Friends/Window.lua:55` e `:63`, `Crafting/Window.lua:64`, `Auction/Core.lua:66`,
   `Blizzard/Training/All.lua:117`, `Groups/UI/List.lua:32-33`, `Hub/Bags/Container.lua:1366`.
4. Arte do jogo que ainda sobra na nossa interface, sem prompt (varredura rápida, não pedida): `Hub/Bags/Item.lua:179`
   (moeda `coin-gold`: poderia usar `Media/Dialogue/coin`, a mesma da 57-b), `UnitFrames/Elements.lua:458` (coroa de
   líder do jogo, embora exista `Media/Classes/group_leader`, usada no `Party.lua:205`) e `:538` (ícone de combate),
   `Hub/Reminders.lua:363` (humor do ajudante). Candidatos a uma próxima rodada.

## Maquetes
Nenhuma página de `docs/interfaces/` mudou de aparência (Tarefa 2 sem mudança visual).
