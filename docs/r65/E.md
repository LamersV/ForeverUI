# R65: agente E (relatório)

Itens: CHAT-01, CHAT-03, UGB-04, UGB-09, UGB-10, BAG-07 e BAG-08. Nada foi testado no jogo.

Verificação final (depois do ajuste do CHAT-01):
- `tools\bin\luacheck.exe . -q`: 0 warnings / 0 errors em 282 arquivos.
- `python -I tools/check_strings.py`: 1669 chaves, 0 "defined twice".
- Os arquivos que editei continuam todos com CRLF.

---

## 1. CHAT-01: a barra de canais clica a aba real por um botão seguro (FEITO, ajuste do coordenador)

**Decisão do coordenador (17/12):** só apontar a aba tirava a função de abrir com um clique, perda demais
para uma suspeita ainda não testada. Por isso o clique numa aba que já existe vem de um botão seguro
sobreposto, no mesmo espírito da compra do banco do R64.

**`Hub/ChatBar.lua`** (entrou no escopo):
- **Bloco "The click" (:188-287).** Para cada letra da barra cujo canal tem aba, há um
  `SecureActionButtonTemplate` invisível sobre a letra, com `type = "click"`, `clickbutton` = a aba real
  (`ChatTabs:TabButton`) e `useOnKeyDown = false` (o clique vale ao soltar, seja qual for o
  `ActionButtonUseKeyDown`).
  - **Os botões:**
    - O esquerdo seleciona a aba.
    - Com a aba além da largura do dock, o próprio jogo rola até ela (`FCFDock_UpdateTabs`, depois
      `FCFDock_ScrollToSelectedTab`, em `floatingchatframe.lua:2420-2435`). Por isso o `clickbutton` é
      sempre a aba, e não o botão de transbordo: um clique só.
    - O direito abre o menu da própria aba (renomear, fechar). Ganhou uma linha na dica:
      `CHATBAR_TAB_MENU`, por `F.AddStrings`.
  - **Nada nosso roda no clique:** nenhum `OnClick`, `PreClick`, gancho ou `:Click()`. Entram só
    `HookScript` de `OnEnter`/`OnLeave`, para o realce e a dica da letra embaixo (`fuiHover` e `UI.Refresh`,
    como na compra do banco).
- **Onde os botões seguros moram.** Ficam num suporte nosso em `UIParent` (`ForeverHubChatBarClicks`),
  posicionados em `UIParent` pelo retângulo da letra, convertido de escala e lido fora de combate. Nunca
  são filhos da barra nem ficam ancorados nela.
  - **Por quê:** um quadro protegido torna protegidos os pais e os quadros em que se ancora. A API do
    cliente confirma: `IsProtected` devolve `isProtectedExplicitly` e existe `IsAnchoringRestricted`
    (`simplescriptregionapidocumentation.lua:400` e `:540-552`).
  - A barra é filha do `GeneralDockManager` do jogo. Um botão seguro filho dela tornaria a barra e o dock
    protegidos, e o fade, o layout e o esconder deles passariam a ser bloqueados em combate. Do jeito que
    ficou, a barra, as letras e o dock continuam livres.
- **Combate:**
  - `SyncClicks` (:240-279) troca o atributo, o lugar (`SetPoint`/`SetSize`) e a visibilidade (`Show`/`Hide`)
    só fora de combate. Em combate, enfileira em `F:RunOutOfCombat("hub:chatbar:clicks")`.
  - O próprio `Layout` da barra (:289-) também espera o fim do combate (`hub:chatbar:layout`), para as
    letras e os botões seguros nunca se separarem. Custo: entrar num grupo em combate só mostra a letra
    "G" depois do combate.
- **Quando os botões seguros se refazem:**
  - depois de cada `Layout` (inclui o redimensionar do chat pela `ChatSkin`);
  - no `OnShow`/`OnHide` da barra;
  - pelos ganchos (`hooksecurefunc`, só leem) em `FCF_OpenNewWindow`, `FCF_Close`, `FCF_SetWindowName`,
    `FCF_DockFrame`, `FCF_UnDockFrame` e `FCF_SavePositionAndDimensions` (o arrastar do chat);
  - em `EditMode.Exit`, `UI_SCALE_CHANGED` e `DISPLAY_SIZE_CHANGED`.
  - Tudo coalescido no quadro seguinte (`ns:Defer("chat-bar-clicks")`).
- **Canal sem aba:** não há botão seguro. O clique na letra (nosso) cria a aba com `FCF_OpenNewWindow`, como
  antes. Logo depois, `ChatTabs:Open` chama `ChatBar:SyncClicks()` e o botão seguro vem para a letra
  (fora de combate).

**`Hub/ChatTabs.lua`:**
- **Cabeçalho (:13-23)** atualizado.
- **`ChatTabs:TabButton(place)` (:423-428):** a aba real mostrada do canal, ou nil.
- **`ChatTabs:Open`:** depois de criar, chama `ns.ChatBar:SyncClicks()`. Com a aba existente, só aponta
  (`Point`, :315-366: brilho e filete cianos nossos sobre a aba, com "Clique nesta aba para ler", por 4 s).
  Isso agora é só para os casos especiais:
  - o clique pelo menu "+" das abas;
  - a aba não mostrada;
  - um clique em combate antes de o botão seguro ficar pronto.
- **`ChatTabs:Close` (:430-):** sem `FCF_Close`, como antes. Aponta a aba com "Clique direito nesta aba:
  Fechar janela" (`CLOSE_CHAT_WINDOW`). O clique direito na letra da barra também abre esse menu.
- **Saiu o `Select`** (o `FCFDock_SelectWindow`/`frame:Show()` por código nosso).

**Conferido no cliente** (`temp/jogo/codigo/addons`):
- `SecureActionButtonTemplate` (`blizzard_framexml/securetemplates.xml:4`) tem `OnClick` igual a
  `SecureActionButton_OnClick`. O `type = "click"` passa por `SECURE_ACTIONS.click`
  (`securetemplates.lua:557-564`): `delegate = SecureButton_GetModifiedAttribute(self, "clickbutton", button)`,
  e depois `delegate:Click(button)` se não houver `HasAccessConstraints`/`ScriptedInput` proibido.
- `useOnKeyDown` vem de `SecureActionButton_ShouldUseOnKeyDown` (:791-800).
- O `OnClick` da aba (`floatingchatframe.xml:378-381`) é `FCF_Tab_OnClick(self, button)` mais o som.
- **`SetAlpha` é permitido em quadro protegido:** não tem `IsProtectedFunction`
  (`simpleregionapidocumentation.lua:123-126`).
- **São protegidos (`IsProtectedFunction = true`):**
  - `Show`, `Hide`, `SetShown`, `SetFrameLevel`, `SetFrameStrata`, `SetScale` (`simpleframeapidocumentation.lua`);
  - `SetPoint`, `ClearAllPoints`, `SetSize`, `SetWidth`, `SetHeight` (`simplescriptregionresizingapidocumentation.lua`);
  - `EnableMouse`, `SetParent` (`simplescriptregionapidocumentation.lua`).
  - Por isso tudo isso fica fora de combate nos botões seguros.
- **O fade do HUD** (`ChatSkin` FadeParts e `Layout/Fade.lua`) só faz `SetAlpha` no `GeneralDockManager`,
  que não é ancestral dos botões seguros. Nada passa a ser bloqueado.

**O que fica:**
- **Criar a aba ainda é código nosso (`FCF_OpenNewWindow`), uma vez por canal na vida da aba.** Esse
  caminho já seleciona e mexe em `DOCKED_CHAT_FRAMES`. O espaço da aba nova fica contaminado até o próximo
  `/reload` ou login. Evidência: `FCF_OpenNewWindow` (`floatingchatframe.lua:706-756`) chama
  `FCF_DockFrame(frame, n, true)` (:1626-1640). O diálogo `NAME_CHAT` aberto por nós leria `dialog.which`
  contaminado (`staticpopup.lua:405`, `:695-699`).
- **Em combate:**
  - Se a aba for fechada pelo menu dela, o botão seguro continua sobre a letra até o fim do combate. O
    clique cairia numa aba fechada: o `FCF_Tab_OnClick` de uma janela solta só a marca como
    `SELECTED_CHAT_FRAME`. Raro.
  - Se o chat for arrastado, os botões seguros ficam no lugar antigo até o fim do combate.
- **Com o HUD esmaecido a 0:** os botões seguros continuam pegando o clique, como as letras de hoje
  (pendência antiga do fade).

## 2. CHAT-03: o FixWhisper (SEM MUDANÇA: decisão do coordenador)

**Decisão do coordenador (17/12):** fica como está. A proposta de mandar com `SendChatMessage` no Enter
tira o cabeçalho "Sussurrar para..." e arrisca mandar a mensagem duas vezes ou para outro canal. Ela só
será aplicada se o teste **R64-93** mostrar contaminação de verdade.

`Hub/ChatFrames.lua` **não foi alterado**. Registro da evidência que levou à decisão:
- **Reescrever o texto não tira o nosso código do caminho.** Um `editBox:SetText(...)` dentro do nosso
  gancho dispara na hora o `OnTextChanged` do jogo, e com ele `ParseText(0)` (`chatframeeditbox.lua:486-487`),
  `HandleChatType`, `ProcessChatType` e por fim `SetTellTarget`/`SetChatType`/`SetText`/`UpdateHeader`
  (:153-160). Tudo dentro da execução do addon: a mesma contaminação de hoje.
- **A função pública do jogo faz o mesmo.** `ChatFrameUtil.SendTell`/`SendTellWithMessage`
  (`chatframeutil.lua:367-386`) são `SetText("/w nome texto")` mais `editBox:ParseText(0)`.
- **O analisador do jogo é que falha com nome acentuado.** `ExtractTellTarget` (`chatframeeditbox.lua:73-122`)
  decide pelo `C_AutoComplete.GetAutoCompleteResults`, e tirar o acento muda o nome.
- **Proposta registrada, só se o R64-93 mostrar contaminação:** mandar no Enter com
  `C_ChatInfo.SendChatMessage(msg, "WHISPER", nil, nome)` (`chatinfodocumentation.lua:564`, `HasRestrictions`).

## 3. UGB-04: a cor dos quadros só nos eventos de cor (FEITO)

- **`UnitFrames/Elements.lua:303-318`.** Duas funções novas, `UF.UpdateHealthColor(f)` e
  `UF.UpdatePowerColor(f)`. Saiu o `SetStatusBarColor` de `UF.UpdateHealth` e de `UF.UpdatePower`. Cada
  `SetStatusBarColor` também repinta o preenchimento redondo (`Layout.lua`, gancho em `NewBar`), então o
  laço de vida ficou mais leve.
- **`UnitFrames/Core.lua`, onde a cor é pintada agora:**
  - `UF.UpdateAll` (:617-618): unidade nova, redesenho e Relayout;
  - `UNIT_DISPLAYPOWER` (:689-692): cor da energia;
  - `UNIT_FACTION` / `UNIT_CONNECTION` / `UNIT_FLAGS` (:712-717): reação, tapped, PvP e offline;
  - `Poll` do alvo do alvo e do alvo do foco (:827-833), que não recebem evento de unidade: na hora quando
    o GUID mostra unidade nova, senão uma vez por segundo. Antes era a cada 0,2 s.
- **`UnitFrames/Party.lua`.** `UpdateColors(f)` novo (:238-244), chamado em `UpdateAll` (roster, `OnShow`,
  redesenho pelo `UF.UpdateAllFrames` embrulhado), em `UNIT_DISPLAYPOWER` e em `UNIT_CONNECTION`/`UNIT_FLAGS`.
- **Não feito**, o resto do achado: `dead` passado do `OnEvent` ao `UpdateHealth`, `UF.Opt` com chave
  resolvida uma vez, `pcall` da cura prevista. O pedido era só a cor.
- **Risco:** se uma mudança de reação de criatura vier sem `UNIT_FACTION`/`UNIT_FLAGS`, a cor só se acerta
  na próxima troca de alvo. Antes, o tique de vida corrigia. O oUF e o FlareUI usam `UNIT_FACTION` para
  reação e tapped.

## 4. UGB-09: a posição da janela do procurar grupo pelo UI.Window (FEITO)

- **`Groups/UI/Window.lua:44-56`.** Saíram `SaveGeometry` e `Place`: o formato próprio, o `Place` em todo
  `OnShow` e o `FrameUtil.UpdateScaleForFit`, que mudava a escala da janela. `ns:ResetWindow` usa
  `window:ResetPosition()` (lugar e tamanho padrão). Com a janela ainda não aberta, ele apaga `ns.db.window`.
- **`Groups/UI/Window.lua:109-111`.** `UI.Window{..., store = ns.db, key = "window", point = {"TOP", 0, -116}}`,
  com o mesmo lugar padrão de antes. O `UI.Window` salva ao arrastar e ao redimensionar (`F.SavePoint` com tamanho).
- **`Groups/Core.lua:67-82` (`MigrateWindow`, uma vez, antes do `MergeDefaults`).**
  `{x, y, width, height}` (o deslocamento do centro em unidades do UIParent) vira
  `{"CENTER", "CENTER", x, y, width, height}`, o mesmo centro e o mesmo tamanho. O formato velho sem `x`/`y`
  sai, e a janela volta ao padrão. O padrão `window = {}` virou `nil` em `ns.defaults`.
- **"Restaurar"** (`Groups/Settings.lua:62`, `/foui groups reset` em `Groups/Core.lua`) continua chamando
  `ns:ResetWindow`: nada mudou em `Settings.lua`.
- **Risco:** sem o `UpdateScaleForFit`, uma tela muito baixa vê a janela inteira (1000×~650) só pelo
  `SetClampedToScreen`. O `UI.Window` desta rodada ganhou `opts.scale` (outro agente), que não usei.

## 5. UGB-10: ícones do procurar grupo (FEITO, provisório)

Todos os ícones novos são pintados e já existiam no addon:
- **Trilho, `Groups/UI/Window.lua:25-30`.** `Media/Tabs/lfg_listing`, `lfg_browse` e `lfg_who`, os mesmos que a
  skin dá ao procurar grupo do jogo (`Blizzard/GroupFinder.lua:192`), no lugar dos `INV_SideTab_*`. Saiu o
  recorte de borda, e o tamanho 20 virou `T.size.controlSmall`.
- **`Groups/UI/List.lua:29-34`.** O guilda virou `Media/Micro/micro_guild` e o amigo
  `Media/Tabs/social_friends` (no lugar dos atlas `friends-icon-tab-*`). O "Pedir para entrar" virou
  `Media/Dialogue/gossip_talk` (no lugar de `transmog-icon-chat`), num `ns.ActionButton` sem `atlas`.
  `ns.RELATION_ICON` é compartilhado com `WhisperLog.lua:144`.
- **`Groups/UI/Filters.lua:457`.** A engrenagem virou o glifo do tema `cog` (saiu o `OptionsIcon-Brown`
  dessaturado).
- **Prompt do definitivo:** `temp/prompts/icons/85-groupfinder-marks.md` (escudo da guilda, amigos e balão
  com "+"). O 84 já era de outro agente (`84-edge-arrow.md`). O prompt 62 é dos papéis e não cobre estas marcas.
- **Ressalva visual:** o `UI.IconButton` pinta o ícone com "text" ou "textMuted" (`IconOnState`), então o
  balão colorido fica levemente tingido e cinza quando desligado.

## 6. BAG-07: a barra de bolsas (FEITO)

- A mochila, o banco e o chaveiro já estavam pintados (`PAINTED_BAG`, de rodada anterior). Faltava o espaço
  vazio, que usava a arte do jogo `UI-PaperDoll-Slot-Bag`.
- **`Hub/Bags/Container.lua:1363-1368` e `:1485-1496`.** O espaço vazio mostra `Media/Bags/bag_backpack` em
  cinza, com alpha 0,5 (`EMPTY_ALPHA`, o mesmo do `Kit.EmptySlotIcon` dos espaços vazios do personagem), sem
  recorte. A bolsa escondida continua com cinza e 0,4.
- **`Blizzard/BagBar.lua`:** sem mudança. Já usa `bag_backpack` e `bag_keyring`, e os espaços dobrados do jogo
  são da `HudBars.lua`, fora do escopo.
- **Prompt do definitivo:** `temp/prompts/icons/86-bag-slot-empty.md` (saco vazio, `Media/Bags/bag_empty`).

## 7. BAG-08: as marcas de missão nas bolsas (FEITO)

- **`Hub/Bags/Item.lua:157-161`.** Brilho e moldura de missão pelo tema: `Skin.Glow(button, "title", T.space.xs)`,
  um halo atrás do espaço, e `Skin.Sliced(button, "rim", "OVERLAY", 2, "title")` em todo o botão. Saíram
  `UI-ActionButton-Border` e `WhiteIconFrame`.
- **Mudança de visual:**
  - o halo agora fica atrás do espaço (BACKGROUND, só aparece em volta). Antes era um anel ADD por cima do ícone;
  - o filete do tema é mais fino que o `WhiteIconFrame`.
  - Precisa de conferência visual: se ficar discreto demais, dá para engrossar com um segundo filete ou
    subir o alpha do halo.
- O brilho de item novo (`bags-glow-white` / `UI-ActionButton-Border`, :188-196) e a moeda de lixo
  (`coin-gold`) continuam arte do jogo. Estão fora do pedido ("só as marcas de missão").

---

## Roteiro de teste no jogo

| ID | Onde | O que fazer e o que esperar | Estado |
|---|---|---|---|
| R65-E-01 | Chat, barra de canais | Clique numa letra de um canal que ainda não tem aba: a aba é criada e selecionada, já com as linhas recentes (como antes) | ⬜ |
| R65-E-02 | Chat, barra de canais | Com outra aba selecionada, um clique na letra de um canal que já tem aba: a aba dele é selecionada na hora (um clique, sem brilho) | ⬜ |
| R65-E-03 | Chat, barra de canais, em combate | Em combate, clique na letra de um canal que já tem aba: a aba é selecionada; nenhum "ação bloqueada" no capturador | ⬜ |
| R65-E-04 | Chat, muitas abas | Com a aba do canal além da largura do dock (">>"), clique na letra: a aba é selecionada e o dock rola até ela | ⬜ |
| R65-E-05 | Chat, taint | Depois de R65-E-02 a R65-E-04, `/foui taint`: vazio (nenhuma linha do ChatTabs ou da ChatBar) | ⬜ |
| R65-E-06 | Quadros de unidade, alvo | Troque entre jogador (cor de classe), criatura hostil, neutra e amiga: cores certas na hora da troca | ⬜ |
| R65-E-07 | Quadros de unidade, alvo | Mire um mob que outro jogador já bateu (tapped): barra cinza; e um jogador que ligou o PvP: a cor muda sem trocar de alvo | ⬜ |
| R65-E-08 | Quadros de unidade, druida | Troque de forma (urso/gato): a cor da barra de energia acompanha a forma | ⬜ |
| R65-E-09 | Quadros de unidade, alvo do alvo | Troque o alvo do seu alvo: a cor do quadro do alvo do alvo acompanha em até ~1 s | ⬜ |
| R65-E-10 | Quadros de grupo | Membro que desconecta: barra cinza; ao voltar, cor de classe. Opções > Quadros > cor de classe do grupo liga/desliga e repinta na hora | ⬜ |
| R65-E-11 | Procurar grupo (`/foui groups`) | Primeira abertura depois da mudança: a janela abre no mesmo lugar e no mesmo tamanho de antes (migração) | ⬜ |
| R65-E-12 | Procurar grupo | Mover e redimensionar a janela, `/reload`, abrir: mesmo lugar e tamanho | ⬜ |
| R65-E-13 | Opções > Procurar grupo | "Restaurar janela": a janela volta ao alto da tela, no tamanho padrão (aberta ou fechada) | ⬜ |
| R65-E-14 | Procurar grupo, trilho | Os três ícones do trilho são os pintados (criar anúncio, procurar, quem), iguais às abas da janela do jogo | ⬜ |
| R65-E-15 | Procurar grupo, lista | Um líder da guilda e um amigo nos resultados e nos sussurros: marcas pintadas (guilda, amigos) com a dica certa; botão "Pedir para entrar" com o balão pintado; engrenagem do tema nos filtros | ⬜ |
| R65-E-16 | Bolsas, barra de bolsas | Com um espaço de bolsa vazio: mochila pintada em cinza e meio transparente; bolsas equipadas com o ícone delas | ⬜ |
| R65-E-17 | Bolsas | Item de missão: filete amarelo no espaço e halo suave em volta; item que começa missão: o "!" continua | ⬜ |
| R65-E-18 | Chat, barra de canais | Clique direito na letra de um canal com aba: abre o menu da própria aba (renomear, fechar...); a dica da letra mostra a linha do clique direito | ⬜ |
| R65-E-19 | Chat, menu "+" das abas | Desmarque um canal com aba: a aba não fecha; ela é apontada com "Clique direito nesta aba: Fechar janela"; fechar pelo menu da aba funciona e, depois, a letra volta a criar a aba | ⬜ |
| R65-E-20 | Chat, masmorra | Após `/reload` (abas já existentes), entre numa masmorra, selecione uma aba pela barra e receba um sussurro que abre janela temporária: nenhum erro no capturador; `/foui taint` vazio | ⬜ |
| R65-E-21 | Chat, mover | Arraste o chat (ou mova pelo Modo de Edição) e redimensione: o clique nas letras continua no lugar certo (realce e dica na letra sob o mouse) | ⬜ |
| R65-E-22 | Chat, fade do HUD | Com o fade do chat ligado, entre em combate e deixe o chat esmaecer: nenhum "ação bloqueada"; ao passar o mouse, as letras voltam e o clique seleciona a aba | ⬜ |

## Arquivos novos e TOC

- Nenhum `.lua` e nenhum `.tga` novos. Nenhuma entrada nova no TOC. Basta `/reload`.
- Prompts novos (fora do jogo): `temp/prompts/icons/85-groupfinder-marks.md` e `temp/prompts/icons/86-bag-slot-empty.md`.

## APIs e fatos do cliente

- **`.luacheckrc` `read_globals`.** Entraram `FCF_Tab_OnClick` (`floatingchatframe.lua:1697`, chamado por nome no
  XML `floatingchatframe.xml:379`, então o `hooksecurefunc` global pega) e `CLOSE_CHAT_WINDOW` (string do
  jogo, `floatingchatframe.lua:622`).
- **Fato: criar uma janela de chat sempre seleciona.** `FCF_OpenNewWindow` sempre chama
  `FCF_DockFrame(frame, n, true)`, que faz `FCFDock_SelectWindow`. Não existe criação sem seleção.
- **Fato: diálogo do jogo aberto por addon fica contaminado.** `StaticPopup_Show` chamado pelo addon
  contamina `dialog.which`. O `OnAccept` de um diálogo do jogo aberto por nós roda como código do addon.
- **Fato: reescrever a caixa de chat também contamina.** O `SetText` numa caixa de chat dispara o
  `OnTextChanged` do jogo (`ParseText`) dentro da execução de quem chamou. Reescrever o texto pelo addon
  define o tipo da caixa como código do addon.
- **Fato: existe "clique" seguro de qualquer botão.** O `SECURE_ACTIONS.click` existe neste cliente
  (`securetemplates.lua:557-564`): um `SecureActionButtonTemplate` com `type = "click"` e `clickbutton`
  clica qualquer botão sem `HasAccessConstraints`. Usado agora na barra de canais.
- **Fato: o que é protegido em quadro protegido.** `SetAlpha` não é protegido
  (`simpleregionapidocumentation.lua:123`). São protegidos `Show`/`Hide`/`SetShown`/`SetFrameLevel`/
  `SetFrameStrata` (`simpleframeapidocumentation.lua`), `SetPoint`/`ClearAllPoints`/`SetSize`
  (`simplescriptregionresizingapidocumentation.lua`), `EnableMouse` e `SetParent`.
- **Fato: a proteção se espalha.** Um quadro com filho protegido ou com quadro protegido ancorado nele também
  fica protegido (`IsProtected` devolve `isProtectedExplicitly`; existe `IsAnchoringRestricted`). Um botão
  seguro nunca vai como filho de uma peça nossa que mexemos em combate, nem de um quadro do jogo.
- **Fato: o dock rola até a aba selecionada** (`FCFDock_ScrollToSelectedTab`). Clicar numa aba além da
  largura do dock a mostra.
- **Nenhuma API nova no `.luacheckrc` no ajuste:** `EventRegistry`, `hooksecurefunc` e `UIParent` já estavam lá.

## Pendências, riscos e mudanças fora do escopo

- **CHAT-01:** criar a aba continua por código nosso (`FCF_OpenNewWindow`), uma vez por canal. Os riscos
  em combate (aba fechada ou chat arrastado em combate, HUD esmaecido) estão no item 1.
- **CHAT-03 (decisão do coordenador):** sem mudança. O `SendChatMessage` no Enter só entra se o R64-93
  mostrar contaminação de verdade.
- **UGB-04:** o resto do achado (dead, `UF.Opt`, `pcall`) fica para outra rodada.
- **BAG-08:** conferir no jogo a força do filete e do halo. O brilho de item novo e a moeda continuam do jogo
  (possível BAG novo).
- **UGB-10 e BAG-07:** trocar pelos definitivos quando as folhas 85 e 86 existirem (instruções nos prompts).
- **Mudança opcional fora do escopo:** o texto de `CHAT_BAR_TAB` em `Hub/Locale.lua` ("Clique: abrir uma aba
  só deste canal") continua certo. Se quiser, troque por "Clique: abrir (ou mostrar) a aba só deste canal".

## Maquetes de `docs/interfaces/` desatualizadas

- **Página do procurar grupo:** ícones do trilho (agora os `lfg_*` pintados), marcas de guilda e amigo, balão
  do "Pedir para entrar" e a engrenagem do tema.
- **Página das bolsas:** espaço de bolsa vazio (mochila cinza) e a moldura de missão (filete amarelo e halo).
- **Página do chat**, se mostrar a barra de canais:
  - a dica da letra ganhou a linha do clique direito (menu da aba);
  - o apontador ciano sobre a aba, só nos casos especiais.
