# Revisão 03-A: skins de janelas do jogo (WINA), 16/12/2026

Escopo: `Blizzard/Dialogue/*.lua`, `Blizzard/Training/Core.lua`, `Tab.lua`, `All.lua`, `Blizzard/SpellBook.lua`, `Talents.lua`, `Legacy.lua`, `Calendar.lua`. Referência: `EllesmereUIBlizzardSkin` e `EllesmereUIForeverEssentials` (só ideias).

## 1. Resumo

A seção é madura e cuidadosa com taint. As skins usam só `hooksecurefunc`, guardam o estado em `Kit.parts` e mexem na geometria fora de combate.

A conversa chama apenas APIs não protegidas (`AcceptQuest`, `CompleteQuest`, `GetQuestReward`, `C_GossipInfo.*`, `DeclineQuest`, `CloseQuest`). Dos frames do jogo, ela só desliga e religa eventos, e a lista religada bate com a do cliente (`questframe.lua:10-19`). O risco de taint é baixo: o código do jogo só roda pelo nosso caminho em dois pontos raros no Camelot, o gossip temático (`Gossip.lua:643-648`) e o popup de JxJ (`Quest.lua:1087`).

As páginas do grimório não têm nada protegido (arrastar usa `PickupSpellBookItem`) e funcionam em combate.

Os maiores riscos estão no uso e no padrão:
- a aba do livro fica sem resposta enquanto a nossa página está aberta (WINA-01);
- Talents, Legacy e SpellBook repetem o que o Kit já tem (nós de talento, botões, setas, medalhão);
- o Legado desenha barras fora do `T.Bars`;
- a conversa tem três desenhos de barra e tokens próprios fora do Theme.

## 2. Achados

| ID | Grav. | Tipo | Onde | Problema (verificado) | Correção | Aplicar já? | Testar no jogo |
|---|---|---|---|---|---|---|---|
| WINA-01 | bug | bug (uso) | `Blizzard/Training/Tab.lua:442-450`, `Blizzard/SpellBook.lua:346-347` | Com "O que treinar" ou "Todas as magias" aberta, as abas do livro aparecem como não selecionadas. A aba que o jogo mantém selecionada, porém, continua desativada (`blizzard_sharedxml/.../tabsystemtemplates.lua:67`: `SetEnabled(not isSelected ...)`). Clicar nela não faz nada, e ela nem acende sob o mouse. Só outra aba, ou a nossa de novo, volta ao livro. | Em `SetOpen`, enquanto houver `openKey`, pôr um botão nosso transparente (filho do `book`, um nível acima) sobre a aba com `isSelected` (só leitura). O `OnClick` dele chama `SetOpen(nil)` e `T.Play("tab")`. O botão some quando `openKey` volta a nil. Nada é gravado na aba do jogo. | sim | Abrir "O que treinar" e clicar na aba do livro que estava ativa: deve voltar ao livro. Repetir em combate. |
| WINA-02 | alta | visual, reuso | `Blizzard/Legacy.lua:120-122, 252-321` | As barras do Legado (trilha, pontos, objetivos) são uma cópia própria. O gradiente usa 0,25/0,25 e brilho 0,18, contra 0,12/0,3/0,1 do `T.Bars`. A largura sai de `GetValue`/`GetMinMaxValues`, com um frame `sizer` e ganchos em `SetValue`. Resultado: ficam diferentes de todas as outras barras do addon e leem o valor, quando o `T.Bars` só usa âncoras (seguro com valor secreto). | Trocar por `Bars.Track(bar, bar, BAR_OUTSET)`, `refs = Bars.RoundFill(bar)`, `Bars.RoundFillOn(refs, bar:GetStatusBarTexture())` e `Bars.PaintRoundFill(refs, T.RGBA("accent"))`. Apagar `SizeBar`, `Pill`, o `sizer`, os ganchos e as constantes. | sim | Legado: trilha (barra vazia, parcial e cheia), pontos e objetivos dos desafios. O visual deve ficar igual ao da barra de XP. |
| WINA-03 | média | reuso | `Blizzard/Talents.lua:331-423` e `Blizzard/Legacy.lua:491-587` | `NodeColour`, `PaintNode`, `CropNode`, `IsSquareNode`, `DressNode` e `DressNodes` estão copiados quase linha a linha. O Legado só acrescenta `FadeSpendBox` e o cuidado com atlas no corte. Uma correção numa cópia não chega à outra. | Criar a receita `Kit.TalentNode(button, opts)` (e `Kit.TalentNodes(panel)`) em `Blizzard/Window.lua`, com `opts.spendBoxAtlas`. As duas skins passam a só chamá-la. | sim | Talentos e árvore do Legado: filete por estado (bloqueado, disponível, comprado, máximo), número do grau na caixinha, ícone recortado. |
| WINA-04 | média | reuso | `Blizzard/Talents.lua:275-298`, `Blizzard/Legacy.lua:445-471` | `DressButton` e `PaintButton` locais refazem `Kit.StyledButton` (`Blizzard/Window.lua:1163-1180`): peças apagadas, caixa, filete dourado sob o mouse e cinza depois de `Enable`, `Disable` ou `SetEnabled`. | Usar `Kit.StyledButton(button)` nas duas. Levar para `PaintStyledButton` o "só repinta quando muda" do Legado (o `UpdateConfigButtonsState` dele roda a cada quadro). | sim (decidir se "Aplicar" vira `"primary"`, por ser a ação principal da janela) | Botão Aplicar dos talentos e do Legado: cinza sem mudanças, normal com mudanças, filete sob o mouse. |
| WINA-05 | média | reuso, visual | `Blizzard/SpellBook.lua:576-601` | `DressPageButton` e `PaintPaging` refazem `Kit.PageButton` e `Kit.PaintPageButton` (`Window.lua:1128-1146`, os do Calendário). A cópia do grimório acinzenta a caixa quando desativada; a do Kit só acinzenta a seta. Por isso as setas do grimório e as do calendário ficam diferentes. | Levar a pintura da caixa (estilo `button`, normal ou disabled) para `Kit.PaintPageButton` e usar `Kit.PageButton(button, dir, PAGE_BUTTON)` no grimório. | sim | Setas do grimório e do calendário na primeira e na última página. |
| WINA-06 | média | reuso | `Blizzard/SpellBook.lua:155, 191-201, 307`; `Blizzard/Talents.lua:140, 227-238, 538-540` | O medalhão da `PlayerSpellsFrame` (holder e ícone do livro ou dos talentos) e o gancho em `SetTab` estão nas duas skins. Com as duas ligadas, `PaintMedallion` roda duas vezes a cada troca. | Deixar uma função só, por exemplo `Kit.PlayerSpellsMedallion(window)` em `Window.lua`, com um único gancho. | sim | Alternar grimório e talentos com cada skin sozinha e com as duas juntas: o ícone do medalhão deve estar certo. |
| WINA-07 | média | visual, reuso | `Blizzard/Dialogue/Core.lua:376-399, 789-812`; `Quest.lua:622-697`; `Book.lua:131-144` | A conversa tem três desenhos de barra. As reputações (do NPC e da recompensa) são texturas lisas feitas à mão (`edge`/`track` com preenchimento chapado). A tradução do livro é uma `StatusBar` com `fill`, caixa `card` e `OnUpdate` próprios. Só a entrega (`Quest.lua:900`) usa `UI.ProgressBar`. | Usar `UI.ProgressBar` na reputação do cabeçalho e na tradução (`SetMinMax` + `SetValue`). Na reputação da recompensa, `UI.ProgressBar` com prévia do ganho: estender o widget com `opts.preview` (um segundo `Bars.RoundFill`, mais claro). | sim no cabeçalho e no livro; a prévia é uma pequena extensão | NPC com facção (barra no cartão), missão que dá reputação de facção maior, livro em outro idioma. |
| WINA-08 | média | visual | `Blizzard/Training/Tab.lua:114-168, 209-216, 369-378` comparado com `Blizzard/Training/All.lua:260-328, 380-383` | As duas páginas nossas, no mesmo cartão do livro, destoam em quatro pontos (lista abaixo). Além disso, o `Tab.lua` monta o ScrollBox à mão em vez de usar `UI.ScrollBox` + `UI.SetScrollView`. | Passar o `Tab.lua` para `UI.ScrollBox`/`UI.SetScrollView` (visão com duas alturas). Criar um construtor de cabeçalho e de linha comum às duas páginas (`Skin.Panel`, `Skin.IconBox`, `Skin.RowHover`; mesma altura; cabeçalho recolhível com contagem). Atualizar `docs/interfaces/grimorio.html`. | não (redesenho das duas páginas) | As duas abas, uma depois da outra: mesma linha, cabeçalho, rolagem e lista vazia. |
| WINA-09 | média | visual (busca) | `Blizzard/Training/All.lua:349-355`; `Tab.lua:501-506` | Com "Todas as magias" aberta aparecem duas buscas: a do livro (22 px, na fila das abas) e a nossa (24 px, na linha do título). Digitar na do livro fecha a nossa página. | Com a página `all` aberta, a busca do livro passa a filtrar a nossa lista. O `HookScript("OnTextChanged")` já existe: para `all`, em vez de fechar a página, ele lê `GetText()` e aplica `F.Fold`. A nossa caixa sai. A do jogo não pode ser escondida. | não (decisão) | Buscar com a página aberta. |
| WINA-10 | média | arquitetura, visual | `Blizzard/Dialogue/Core.lua:145-164, 167-172, 181-198`; `Quest.lua:126, 466`; `SpellBook.lua:164-165`; `Talents.lua:145`; `Legacy.lua:135`; `Calendar.lua:88` | A conversa cria tokens fora do Theme (detalhes na lista abaixo). As outras skins também fixam tamanhos com `SetFont(path, N)`: 18, 14 e 12 no grimório, 13 nos nós de talento e no calendário. | Fontes em `Theme/Fonts.lua` (`Reading`, `ReadingTitle`, `Caps`, `KeyCap` e um `PageTitle` de 18 para os cabeçalhos do grimório). Estilos em `Theme/Skin.lua`. Cores de tipo e de dificuldade em `T.color`, usadas também no `LevelText` de `Tab.lua:194-199`, que hoje pinta com as cores do jogo. `danger` no ícone inutilizável. | não (nomes e valores dos tokens novos) | Conversa, livro e grimório sem mudança visível. |
| WINA-11 | média | reuso | `Blizzard/Dialogue/Quest.lua:701-771` e `Hub/Quests.lua:261-320` | `MarkChoices` e `UpgradeText` copiam `CheckRewards`: mesmo cálculo de preço × quantidade, melhoria por `Upgrade.Compare`, 3 tentativas de 0,4 s. Com a nossa janela, os dois rodam em cada `QUEST_COMPLETE`; o do Hub marca os botões escondidos do jogo e imprime no chat. | Uma função só, por exemplo `F.Hub.BestChoices(done)` em `Hub/Quests.lua`, que devolve os índices de valor e de melhoria e o texto. Os dois a usam. | sim | Missão com 2 ou mais escolhas: moeda e "+N%" no cartão certo, linha no chat uma vez só. |
| WINA-12 | média | reuso | `Gossip.lua:599-605` e `Quest.lua:1022-1027`; `Quest.lua:149-156` e `Gossip.lua:212-226`; `Quest.lua:119` e `Gossip.lua:55`; `Quest.lua:1191-1198` e `Gossip.lua:524-556`; `Core.lua:491-499, 1106-1117` e `Book.lua:146-168, 247-258`; `Core.lua:1145` e `Book.lua:266` | Regras repetidas entre as páginas (lista abaixo). | No `Core.lua`: `D.MoneyCare(cost)`, `D.Difficulty(level, questID, trivial)`, `D.FOREVER_FIRST_QUEST`, `D.Open(kind, unit, keep)` guardando e repondo a rolagem e parando o fade, e `D.Keyboard(window, onKey)` para as duas janelas. | sim | NPC com missões de níveis variados (mesma cor na lista e no cabeçalho), opção de gossip com custo, livro com setas e Espaço. |
| WINA-13 | média | bug (decisão) | `Blizzard/Dialogue/Quest.lua:1022-1027, 1136-1141` | Entregar uma missão que cobra dinheiro paga na hora quando o valor fica abaixo de 500 g e de 5% do que o jogador tem; a única proteção é a espera de 0,3 s do Espaço. O jogo sempre pergunta (`questframe.lua:161-165`, `CONFIRM_COMPLETE_EXPENSIVE_QUEST`). | Com `GetQuestMoneyToGet() > 0` na página de recompensa, o primeiro clique ou Espaço troca o botão para "Pagar X e concluir", como na confirmação do gossip (`Gossip.lua:586-611`). Outra saída é `UI.Confirm`. | não (decisão do usuário) | Missão que cobra ouro: um Espaço só não paga. |
| WINA-14 | baixa | legibilidade | `Blizzard/Dialogue/Quest.lua:1038-1046` | O comentário diz que `DeclineQuest` não aparece no código deste cliente, mas aparece (`blizzard_staticpopup_game/gamedialogdefs.lua:531, 549`). O ramo `D.Close()` não roda nunca. | Corrigir o comentário e manter a guarda. | sim | Nada a testar. |
| WINA-15 | baixa | desempenho | `Blizzard/Training/Core.lua:329-343`; `All.lua:393-404` | `Changed()` roda direto a cada `PLAYER_MONEY`, `UPDATE_FACTION`, `SPELLS_CHANGED` e `LEARNED_SPELL_IN_TAB`. Com "O que treinar" ou o treinador abertos, cada evento de uma rajada refaz `Training.Build` inteiro. Os eventos ficam registrados mesmo com tudo fechado. | Juntar as chamadas de `Changed()` num `C_Timer.After(0.2)`, como o `OnSpellData` já faz. Registrar os eventos de `All.lua` só com a página visível (marcar `dirty` no `OnHide`). | sim | Aprender várias magias no treinador com a página aberta: a lista atualiza uma vez. |
| WINA-16 | baixa | visual | `Blizzard/Training/Tab.lua:475`; `Tab.lua:213, 227, 262-271, 297, 385`; `Dialogue/Spoken.lua:142, 223` | Som tocado direto (`PlaySound(SOUNDKIT.IG_CHARACTER_INFO_TAB)`) e cores literais: cinza hex `999999`, `1, 0.82, 0.38`, `0.6, 0.6, 0.6`, `1, 0.3, 0.3`, `1, 0.82, 0`. | `T.Play("tab")` (é o mesmo som); `T.Paint("textMuted", ...)` e `T.RGBA("textMuted" / "gold" / "danger" / "title")`. | sim | Som ao clicar nas nossas abas; dica de uma magia. |
| WINA-17 | baixa | visual | `Blizzard/Dialogue/Core.lua:135, 233`; `Quest.lua:427` | Ícones de interface do jogo na nossa janela: o cadeado do LFG na nota do rodapé, o livro do diário como retrato reserva e a moeda de ouro na marca de maior preço. | Ícones pintados (prompt em `temp/prompts/icons/`) ou `Skin.Glyph`. | não (precisa de arte) | Nada a testar por enquanto. |
| WINA-18 | baixa | bug (combate, PLAUSÍVEL) | `Blizzard/Training/Tab.lua:432-439` | `FitSearch` sai em combate e ninguém tenta de novo. Se o livro abrir ou mudar de tamanho em combate, a busca do jogo fica sob a nossa última aba até a próxima mudança. | `F:RunOutOfCombat("ForeverUI.Training.FitSearch", FitSearch)` no lugar do `return`. | sim | Abrir o grimório em combate e sair do combate: a busca não cobre a aba "Todas as magias". |
| WINA-19 | baixa | legibilidade | `Blizzard/Dialogue/Core.lua` (1219 linhas), `Quest.lua` (1314) | O `Core.lua` junta fontes, cores, janela, cabeçalho, rodapé, teclas, eventos e a troca das janelas do jogo, com cerca de 25 variáveis locais de estado. O `Quest.lua` tem cerca de 600 linhas só de cartões de recompensa (275-874). | Separar `Dialogue/Window.lua` (linhas 216-998 do Core) e `Dialogue/Rewards.lua` (linhas 275-874 do Quest). Juntar o estado da página (`kind`, `unit`, `fromGossip`, `serial`, `openedAt`) numa tabela só. | não (arquivos novos: entrar no TOC e reiniciar o jogo) | Roteiro inteiro da conversa. |

**Detalhes de WINA-08.** As duas páginas destoam em:
- linhas: 40 px em cartão (`surface` + `edge`, caixa de ícone sem realce) contra 36 px no estilo do `UI.List`;
- cabeçalho: fonte Heading com contagem, total e filete, contra o nome em Body dourado, sem filete;
- barra de rolagem: `Kit.ScrollBar` contra `UI.SkinScrollBar`;
- lista vazia: aviso na linha de totais contra aviso centrado.

**Detalhes de WINA-10.** Tokens criados pela conversa fora do Theme:
- quatro fontes com tamanho literal (14, 18, 12 e 11) e `Fonts\ARIALN.TTF`, gravadas em `T.font` por um arquivo da camada Blizzard;
- dois estilos novos em `Skin.styles`;
- nove cores literais em `D.color` (lendária, raide, masmorra, as dificuldades e a fala);
- `XP_HEX` e o vermelho `(0.9, 0, 0)`.

**Detalhes de WINA-12.** Regras repetidas entre as páginas da conversa:
- "soma cara" (500 g ou 5%), com esperas diferentes: 4 ou 1 s no gossip, 2 ou 0 s na missão;
- dificuldade da missão calculada por dois algoritmos diferentes;
- o ID da primeira missão do Forever;
- a rolagem guardada na reconstrução, lendo `D.content:GetParent()`;
- o teclado fora de combate;
- o `Valid(event)`.

## 3. Consistência visual (só o que destoa)

- **Conversa** (`Dialogue/Core.lua`, `Gossip.lua`, `Quest.lua`):
  - fontes e cores próprias (WINA-10) e três barras (WINA-07);
  - ciano nos números de tecla (`Gossip.lua:300`) e nas etiquetas "Nova" e "Diária" (`Core.lua:182`, `Quest.lua:234`): é ciano como categoria, não como estado;
  - linhas do gossip e cartões de recompensa sem som de clique (só os `UI.Button` do rodapé tocam);
  - ícones do jogo (WINA-17).
- **Livro** (`Book.lua`):
  - `PAD = 12` literal (`Book.lua:36`), que deveria ser `T.space.md`;
  - título do item em `DialogueTitle` 18 no corpo, com a barra de título vazia;
  - barra de tradução própria (WINA-07).
- **Grimório** (`SpellBook.lua`):
  - cabeçalho de página com 18 px e filete (`SpellBook.lua:164, 402-423`), enquanto as nossas páginas usam o título `Title` de 16 px sem filete (`Tab.lua:352-358`, `All.lua:344`);
  - setas de página próprias (WINA-05).
- **O que treinar / Todas as magias**:
  - linhas, cabeçalhos, rolagem e lista vazia diferentes entre si (WINA-08);
  - duas buscas, de 22 e de 24 px (WINA-09);
  - som e cinza literais (WINA-16).
- **Talentos**:
  - "Aplicar" como botão comum, embora seja a ação principal (WINA-04);
  - dourado como estado nos nós (grau comprado = `gold`, `Talents.lua:341`): segue a convenção do jogo, mas contraria "dourado = estrutura" e pede decisão.
- **Legado**:
  - barras com outro gradiente (WINA-02);
  - dourado como estado em "conquistado" (`Legacy.lua:342`) e em "concluído" (`Legacy.lua:723`).
- **Calendário**:
  - número do dia com tamanho literal 13 (`Calendar.lua:88`) e véu preto literal (`Calendar.lua:283`);
  - setas de página do Kit, que diferem das do grimório (WINA-05).

## 4. Ideias do EllesmereUI (só ideias, nenhum código copiado)

1. **Grau antigo nas barras.**
   - Onde: `EllesmereUIForeverEssentials_Uprank.lua` (`ReadPlayerTop`, `Diff`, `SwapSlot`, `Flush`).
   - O que faz: ao aprender um grau novo, troca os graus menores nas barras e avisa no chat. Guarda o maior grau por personagem e por ajudante.
   - Valor: alto num servidor com graus.
   - Esforço: baixo para marcar "Grau antigo na barra" em "Todas as magias" (já temos `MarkBest` e `OnBars` em `All.lua`); médio para trocar sozinho (fora de combate, via `F:RunOutOfCombat`, com opção própria).
2. **Filtros do grimório nas CVars do jogo.**
   - Onde: `EllesmereUIForeverEssentials_ClassicSpellbook.lua` (`ReadLines`, `Option`, `OptionsMenu`), que usa `ShowAllSpellRanks` e `spellBookHidePassives`.
   - Para nós: "Só o grau mais alto" e "Sem passivas" (`All.lua`) seguiriam as mesmas CVars do menu de opções do livro, numa fonte só (hoje `spellsBestOnly` é nosso).
   - Esforço: baixo (`GetCVarBool`/`SetCVar` nos `UI.Check`).
3. **Eventos só com a página aberta, e recarga nos ícones.**
   - Onde: o mesmo arquivo. `BookShown`/`BookHidden` registram `SPELL_UPDATE_COOLDOWN` só com o livro visível; `PaintCooldowns` mostra a recarga.
   - Para nós: aplicar o padrão em `All.lua` e `Training/Core.lua` (WINA-15) e mostrar a recarga nos ícones de "Todas as magias" com um `CreateFrame("Cooldown")` nosso.
   - Esforço: baixo a médio.
4. **Melhor recompensa esperando o item.**
   - Onde: `EllesmereUIForeverEssentials_QuestRewards.lua` (`WaitForItems` com `GET_ITEM_INFO_RECEIVED`; `Update` marca na janela, no registro e no mapa).
   - Para nós: trocar as 3 tentativas de 0,4 s (`Quest.lua:757-761`, `Hub/Quests.lua:296-299`) por esperar o evento, e marcar também nos detalhes do registro de missões.
   - Esforço: baixo, junto com WINA-11.
5. **Grimório que funciona em combate.**
   - Onde: `EllesmereUIForeverEssentials_ClassicSpellbook.lua` (cabeçalho e `NewSpellButton`: janela protegida, páginas viradas por trechos restritos, busca feita em combate aplicada no fim da luta).
   - Para nós: as linhas de "Todas as magias" virariam botões seguros nossos (`type = "spell"`), montados e filtrados fora de combate, com a busca guardada para `PLAYER_REGEN_ENABLED`.
   - Valor: lançar magias da lista inteira.
   - Esforço: alto, com cuidado de taint (esses botões não podem ler nada do `F.SkinKit`).
