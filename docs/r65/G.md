# R65, agente G: grimório em janela própria (5b) e WINA-08

Não testado no jogo. Arquivos novos: **reiniciar o jogo**.

## 1. Pesquisa (a 5b é viável)

Código do jogo lido em `temp/jogo/codigo/addons/blizzard_playerspells` (já estava) e extraído agora com `tools/game/casc.py`:
`blizzard_flyout/` (toc, `flyout.lua`, `flyout.xml`), `blizzard_micromenu/blizzard_micromenu.toc`,
`blizzard_micromenu/camelot/mainmenubarmicrobuttonsoverrides.lua`, `camelot/mainmenubarmicromenu.xml`,
`mainline/mainmenubarmicrobuttons.xml`.

- **Como o livro abre:** tudo passa pelo `PlayerSpellsUtil` (`blizzard_framexmlutil/mainline/playerspellsutil.lua`, é o
  `[Family]` deste cliente): `TogglePlayerSpellsFrame(FrameTabs.SpellBook)` (micro botão `SpellbookMicroButton`),
  `ToggleSpellBookFrame` (tecla), `OpenToSpellBookTabAtSpell` (alerta de magia nova no micro botão), sempre
  `TrySetTab` e depois `ShowUIPanel(PlayerSpellsFrame)`. No Camelot o livro e os talentos são a mesma janela sem abas
  entre eles (`IsTabSystemAvailable` = false): P e N trocam com `SetTab` (com a janela já aberta não há `OnShow`).
  Micro botões do Camelot: `SpellbookMicroButton` e `TalentMicroButton` (`PlayerSpellsMicroButtonMixin`).
- **Protegido?** Nada no `Blizzard_PlayerSpells` é seguro/protegido. Mas o gerenciador de painéis recusa
  `ShowUIPanel`/`HideUIPanel` vindos de addon em combate (`CheckProtectedFunctionsAllowed`: `InCombatLockdown() and
  not issecure()`, `uiparentpanelmanager.lua:854`). Por isso: **em combate o livro do jogo abre** (a nossa não toma).
- **Lançar:** o livro do jogo lança com `C_SpellBook.CastSpellBookItem` (protegida) lendo `slotIndex`/`spellBank` que
  o `Init` grava. Aberto por código nosso, esses campos ficariam contaminados e o clique nas magias do livro seria
  bloqueado. Por isso "Janela do jogo" e "Talentos" clicam os micro botões do jogo por um botão seguro nosso
  (`type = "click"`): quem abre é o código do jogo.
- **Flyout (`type = "flyout"`):** o `SECURE_ACTIONS.flyout` chama `SpellFlyout:Toggle`, que exige no botão os métodos
  do `FlyoutButtonMixin` (`GetPopupDirection`, `TogglePopup`) e um `popup` gravado por nós (campo contaminado lido no
  caminho seguro). **Descartado.** Caminho seguro usado: o grupo vira uma linha e as magias conhecidas dele
  (`C_Flyout.GetFlyoutInfo`/`GetFlyoutSlotInfo`) viram linhas logo abaixo, cada uma lançada por `type = "spell"`.
- **Automático do ajudante:** `C_SpellBook.ToggleSpellBookItemAutoCast` não serve (código nosso). Caminho seguro: o
  comando seguro do próprio jogo `/petautocasttoggle Nome` (`blizzard_chatframebase/mainline/slashcommandsoverrides.lua:21`,
  `C_Spell.ToggleSpellAutoCast`) num `type2 = "macro"` / `macrotext2` (clique direito).

## 2. O que mudou

### Novos
- `Spellbook/Core.lua` (domínio `F.Spellbook`, `ForeverUIDB.spellbook`, `/foui spells [game|talents]`):
  - `:151` `Kit.StandIn("PlayerSpellsFrame", ...)` sem sessão, `toggle` (P alterna): `accept` = livro à vista, fora de
    combate e sem pedido de "Janela do jogo"; `declined` fecha a nossa quando a do jogo fica à vista (talentos, livro
    em combate, pedido); `onHook` engancha `SetTab` (talentos → P); `onHide` limpa o pedido.
  - `:181-200` "Janela do jogo" e "Talentos" sem botão seguro (comando, combate): `PlayerSpellsUtil`, recusados em
    combate com `ERR_NOT_IN_COMBAT` (como a guilda). `ns.WantGame`/`ns.GameAsked`: o `PreClick`/`PostClick` do botão
    seguro.
  - `:203` `ns.SetEnabled`: desligar fecha a nossa e veste o livro na hora (`F.SpellBookSkin.DressBook`).
  - `:216` gancho em `PlayerSpellsUtil.OpenToSpellBookTabAtSpell`: a magia do alerta fica selecionada e rolada.
  - `:111` `F.SpellBookSkin.ownWindow`: a skin pergunta se o livro é nosso.
- `Spellbook/Cast.lua`: botões seguros (`SecureActionButtonTemplate`). `Cast.Arm` (`:116`): um por linha que lança,
  filho das células da linha (`row.fuiBody`: some sob cabeçalho), só fora de combate; `type = "spell"` (ID; do
  ajudante, nome), `type2`/`macrotext2` para o automático; sem modificador nos atributos (shift-clique não lança e o
  `PostClick` põe o link); arrastar, dica e realce da linha são nossos. `Cast.Clicker`/`PlaceClickers` (`:167`/`:190`):
  os dois links do título (`type = "click"`, `clickbutton` = micro botão), link cinza quando o micro botão está
  desligado. `PLAYER_REGEN_DISABLED`: todos escondidos e devolvidos a um suporte em `UIParent` (padrão
  `Crafting/Overview.lua`); `PLAYER_REGEN_ENABLED`: de volta (`ns:Fire("Rearm")`). Os dois eventos só se registram
  depois do primeiro botão criado.
- `Spellbook/Window.lua`: `UI.Window{scale, titleLink}` 760 × 560 redimensionável, medalhão `Media/Micro/micro_spellbook`;
  link "Talentos" à esquerda do "Janela do jogo" (`:86`); `Kit.OwnSideTabs` Magias (`char_skills`, provisório, prompt
  81 já existe) e O que treinar (`spell_training`); as páginas são as mesmas do livro (`Training.NewSpellsPage` com
  `ownSearch`, `onRow = Cast.Arm`, `hint`; `Training.NewTrainingPage` com `ownSearch`).
- `Spellbook/Settings.lua`: Jogo > Grimório (ordem 34), `S:WindowOptions` (Nossa janela, Tamanho, Voltar).
- `Blizzard/Training/Rows.lua` (WINA-08): a lista única das duas páginas. `Training.NewList` (`UI.List{headers}` +
  `UI.Columns` + `cols:Head`), `PaintName` (ícone em `Skin.IconBox`, nome + grau), `SetCell`, `Header`, `Query`
  (busca dobrada, ignora as sugestões do livro: corrige a sugestão "Fora das barras" esvaziando a lista).

### Alterados
- `Blizzard/Training/Tab.lua`: reescrito. `Training.NewTrainingPage(frame, opts)` (`:196`) usa a lista comum (linha
  de 32, colunas Magia/Nível/Preço/Requer, cabeçalhos do `UI.List` que dobram, aviso centrado, `SetEmptyText`), o
  nível pintado por `T.difficulty` (faixa do `F.Dialogue.Difficulty`, `:142`), busca (do livro ou própria). A parte
  do livro (abas, capa, `FitSearch`, `Attach`) ficou igual; `AddBookPage` sem `refresh`/`dirty` (as páginas se
  atualizam sozinhas no `OnShow`); `Training.PageChanged` saiu (só o `All.lua` usava). A página de treino agora aceita a
  busca do livro (antes, digitar a fechava).
- `Blizzard/Training/All.lua`: reescrito. `Training.NewSpellsPage(frame, opts)` (`:385`), mesma lista; colunas
  Magia/Nível/Custo/Recarga/marca; filtro "Mostrar" (Todas, Ativas, Passivas, Novas, Fora das barras) + "Só o grau
  mais alto", guardados por casa (livro: `F.Skins:DB()` `spellsShow`/`spellsBestOnly`; janela: `ForeverUIDB.spellbook`);
  recarga restante (1 s enquanto a página aparece); flyouts expandidos; automático do ajudante na marca; "Nova" =
  conhecida e ausente da lista `ForeverUICharDB.spellsSeen` (gravada quando a página fecha; na primeira vez nada é
  novo). `Training.CastSpec` (`:366`). Os filtros antigos "Fora das barras"/"Sem passivas" viraram o "Mostrar".
- `Blizzard/SpellBook.lua`: `Setup` (`:658`) veste só a moldura (corpo, título, medalhão, botões) quando a nossa
  está ligada; o resto foi para `DressBookParts` (`:625`), chamado também por `SpellBook.DressBook` (`:683`) ao
  desligar a nossa. `F.SpellBookSkin = SpellBook` (`:693`). Cabeçalho explica.
- `Blizzard/Training/Core.lua:336`: escuta também `LEARNED_SPELL_IN_SKILL_LINE` (o evento deste cliente).
- `Blizzard/Talents.lua`: **nada**. A alternância é toda do `StandIn` (o `declined` fecha a nossa quando os talentos
  aparecem; o gancho em `SetTab` toma o livro quando P troca a janela dos talentos para o livro).
- Compartilhados: `!ForeverUI.toc` (`Blizzard\Training\Rows.lua` antes do `Tab.lua`; seção `Spellbook\` depois de
  `Macros\`), `.luacheckrc` (`C_Flyout`, `PlayerSpellsUtil`).

### Decisões e alternativas descartadas
- Em combate a nossa não toma (o `HideUIPanel` seria recusado); se estava aberta, fecha (um livro por vez).
- Botões seguros filhos das linhas fora de combate (seguem rolagem e recorte) em vez de soltos no `UIParent` como o
  `ChatBar` (teriam de ser recolocados a cada rolagem/movimento).
- Colunas (`cols:Head`) em vez das duas linhas do 5a: a mesma linha serve no livro estreito (somem Recarga, depois
  Custo) e na janela larga.
- "Recarga" = o tempo que falta, não a recarga base: `GetSpellBaseCooldown` não está na documentação deste cliente.
- "Novas" por fotografia da lista ao fechar (sem evento com a janela fechada); alternativa por evento descartada.

## 3. Roteiro de teste no jogo

| R65-G-01 | Reiniciar o jogo | Arquivos novos (Spellbook/, Training/Rows.lua): carrega sem erro | ⬜ |
| R65-G-02 | Grimório | P abre a nossa janela "Grimório" (medalhão do grimório, marcadores Magias e O que treinar); a do jogo não pisca | ⬜ |
| R65-G-03 | Grimório | P de novo fecha; o botão do grimório no micromenu também alterna | ⬜ |
| R65-G-04 | Magias | Seções por linha (classe, Geral, profissões, Ajudante) com contagem; colunas Magia/Nível/Custo/Recarga e a marca; clique no cabeçalho dobra | ⬜ |
| R65-G-05 | Magias | Busca sem acento acha pelo nome ou grau; Mostrar (Ativas, Passivas, Novas, Fora das barras) e Só o grau mais alto filtram e ficam ao reabrir | ⬜ |
| R65-G-06 | Magias | Clique numa magia lança; shift+clique põe o link no chat sem lançar; arrastar põe na barra | ⬜ |
| R65-G-07 | Magias (com ajudante) | Clique numa magia do Ajudante lança; clique direito liga/desliga o automático (marca Automático/Manual troca) | ⬜ |
| R65-G-08 | Magias (classe com grupo de magias) | A linha do grupo diz "N magias" e as magias dele vêm abaixo, recuadas; clique numa lança | ⬜ |
| R65-G-09 | Magias | Lançar uma magia com recarga: a coluna Recarga conta (1:23, 45 s) e esvazia no fim | ⬜ |
| R65-G-10 | Magias | Aprender magia no treinador e abrir: ela tem "Nova" (ciano) e aparece em Mostrar > Novas; fechar e abrir: não é mais nova | ⬜ |
| R65-G-11 | Combate | Janela aberta ao entrar em combate: a dica diz que só mostra; clique não lança; a janela move, rola e fecha (Esc e X) sem "Ação bloqueada" | ⬜ |
| R65-G-12 | Combate | Ao sair do combate o clique volta a lançar | ⬜ |
| R65-G-13 | Combate | P em combate abre o grimório do jogo; se a nossa estava aberta, fecha | ⬜ |
| R65-G-14 | Barra de título | "Talentos" abre os talentos do jogo e fecha a nossa; P nos talentos volta para a nossa | ⬜ |
| R65-G-15 | Barra de título | Sem ponto de talento ainda (antes do nível 10): "Talentos" fica cinza | ⬜ |
| R65-G-16 | Barra de título | "Janela do jogo" abre o livro do jogo (páginas sem a nossa skin, moldura nossa); clique numa magia dele lança sem "Ação bloqueada"; fechar e P: a nossa | ⬜ |
| R65-G-17 | O que treinar | Grupos, Nível na cor da dificuldade, Preço (vermelho sem dinheiro), Requer; busca; cabeçalho dobra; "Já aprendidas" começa fechado | ⬜ |
| R65-G-18 | Opções > Jogo > Grimório | Desligar "Nossa janela do grimório": a nossa fecha; P abre o livro do jogo já vestido, com "O que treinar" e "Todas as magias" | ⬜ |
| R65-G-19 | Livro do jogo (nossa desligada) | As duas páginas nossas com a mesma linha, cabeçalho, rolagem e aviso de lista vazia (WINA-08); a busca do livro filtra as duas | ⬜ |
| R65-G-20 | Livro do jogo (nossa desligada) | A sugestão "Fora das barras" da busca do livro não esvazia as nossas páginas | ⬜ |
| R65-G-21 | Opções > Jogo > Grimório | Tamanho da janela muda a escala; "Voltar a janela" a recoloca | ⬜ |
| R65-G-22 | Chat | `/foui spells` alterna a nossa janela; `/foui spells jogo` e `/foui spells talentos` só explicam no chat que os links da barra de título (e as teclas do jogo) abrem essas janelas; nada abre por comando | ⬜ |
| R65-G-23 | Micromenu | Alerta de magia nova (troca de especialização) clicado: a nossa abre com a magia selecionada (ciano) e rolada até ela | ⬜ |

## 4. Arquivos novos e TOC (reiniciar o jogo)

`Blizzard\Training\Rows.lua` (depois de `Data\TrainerFactions.lua`), `Spellbook\Core.lua`, `Spellbook\Cast.lua`,
`Spellbook\Window.lua`, `Spellbook\Settings.lua` (seção nova depois de `Macros\`). Nenhum ícone novo.

## 5. APIs e fatos do cliente

- Confirmadas (documentação em `blizzard_apidocumentationgenerated`): `C_Flyout.GetFlyoutInfo`/`GetFlyoutSlotInfo`
  (devolvem tabela), `C_SpellBook.GetSpellBookItemAutoCast`, `GetSpellBookItemCooldown`, `GetSpellBookItemLink`,
  `C_Spell.GetSpellCooldown`, `PickupSpell`, `GetSpellLevelLearned`, evento `LEARNED_SPELL_IN_SKILL_LINE`.
  `PlayerSpellsUtil` em `blizzard_framexmlutil/mainline/playerspellsutil.lua`; `SECURE_ACTIONS.spell/click/macro`
  em `blizzard_framexml/securetemplates.lua`. Em `read_globals`: `C_Flyout`, `PlayerSpellsUtil`.
- **Fato:** o evento deste cliente é `LEARNED_SPELL_IN_SKILL_LINE`; o `LEARNED_SPELL_IN_TAB` que a 5a escutava não
  existe aqui (o `pcall` engolia). Agora escuta os dois.
- **Fato:** `ShowUIPanel`/`HideUIPanel` de código de addon em combate são recusados com a mensagem de ação bloqueada
  (`CheckProtectedFunctionsAllowed`). Vale para todas as janelas próprias que tomam uma do jogo (guilda e macros
  também chamam `HideUIPanel` no quadro seguinte: em combate dariam a mensagem; a guilda só recusa o "Janela do jogo").
- **Fato:** o `type = "flyout"` dos botões seguros precisa do `FlyoutButtonMixin` no botão (Blizzard_Flyout).
- `GetSpellBaseCooldown` não aparece na documentação nem no código extraído: não usado.

## 6. De fora, impossível ou risco

- **Impossível pelo caminho seguro:** abrir o popup de flyout do jogo a partir da nossa linha (resolvido expandindo as
  magias); mostrar a recarga base.
- Com a nossa ligada, o livro do jogo ("Janela do jogo", P em combate) aparece com as páginas do jogo (pergaminho)
  dentro da nossa moldura: é o "encolher" pedido. Religar a nossa depois de desligá-la deixa o livro vestido até /reload.
- `/foui spells game` (sem botão seguro) abre o livro por código nosso: **as magias clicadas nesse livro podem dar
  "Ação bloqueada"** até ele ser aberto de novo pelo jogo (P). O link da barra de título não tem esse problema.
- O micro botão do grimório não fica "pressionado" com a nossa aberta (ele olha só o `PlayerSpellsFrame`).
- Botões seguros filhos das linhas: a janela, a lista e as linhas ficam protegidas **fora** de combate (mover, fechar e
  rolar continuam livres fora de combate); dependem do `PLAYER_REGEN_DISABLED` chegar antes do bloqueio (mesmo padrão
  do `Crafting/Overview.lua`). Risco a conferir em R65-G-11.
- `CastSpellByName` para as magias do ajudante (nome sem grau: o jogo usa o grau mais alto).
- Os eventos de combate do `Cast.lua` ficam registrados depois da primeira abertura (custam nada).

## 7. Pedidos fora do escopo

- `docs/PLANO-JANELAS.md`: tabela, 5b = "feito em 17/12 (`Spellbook/`, R65-G)"; seção 5b com o resumo da seção 1.
- `docs/ARQUITETURA.md` seção 2, linha nova: "lançar uma magia por clique numa janela própria | botão seguro nosso
  filho da linha fora de combate, devolvido ao `UIParent` no `PLAYER_REGEN_DISABLED` (`Spellbook/Cast.lua`,
  `Crafting/Overview.lua`); abrir uma janela do jogo que lança magias: `type = "click"` no micro botão | `ShowUIPanel`
  ou `PlayerSpellsUtil` de código nosso".
- `.claude/CLAUDE.md`: linha da tabela para `Spellbook/` e o fato `LEARNED_SPELL_IN_SKILL_LINE`/`CheckProtectedFunctionsAllowed`.
- `docs/FUNCIONALIDADES.md`: roteiro acima; comando `/foui spells`.

## 8. Maquetes desatualizadas

- `docs/interfaces/grimorio.html`: falta a cena "Nossa janela" (título com Talentos e Janela do jogo, marcadores
  Magias/O que treinar, toolbar busca + Mostrar + Só o grau mais alto, colunas); as cenas "O que treinar" e "Todas as
  magias" no livro mudaram (linha de 32 com colunas e faixa de nomes, cabeçalhos do `UI.List`, "Mostrar" no lugar
  das duas caixas).

## 9. Verificação

`tools\bin\luacheck.exe . -q`: 0 warnings / 0 errors (287 arquivos). `python -I tools/check_strings.py`: 0 defined
twice (os "read and not defined" restantes são de `Hub/ChatBar.lua`, `Hub/ChatTabs.lua` e `Groups/Data.lua`, de
outros agentes).
