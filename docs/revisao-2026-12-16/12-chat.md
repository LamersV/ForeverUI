# Barra lateral do chat: implementação e revisão da área (16/12/2026)

Não testado no jogo. Nada commitado.

## 1. O que mudou

| Arquivo:linha | Mudança |
|---|---|
| `Hub/ChatSidebar.lua` (novo, 397 linhas) | Módulo `ChatSidebar`: coluna à esquerda da caixa do ChatFrame1, filha do `GeneralDockManager`, caixa da família (`ChatSkin.Style(bar, nil, ChatFrame1)`), botões fantasma 20 px com ícones pintados: Amigos (+ número), Copiar, Atalhos, Opções. `OnlineCount` :97, `FriendsTooltip` :140, `TakeMenu` :252 (adoção do `ChatFrameMenuButton`), `Place` :315, `Build` :329, `HasMenu` :374, `OnLogin` :386. Strings por `F.AddStrings` (`CHAT_SIDEBAR_*`, `OPT_CHAT_SIDEBAR*`) |
| `Hub/ChatFrames.lua:483` | `OnLogin` chama `F.Call(ns.ChatSidebar.Build, ns.ChatSidebar)` antes de `SetupAll` (que esconde a coluna do jogo) |
| `Hub/ChatFrames.lua:505` | O laço `SIDE_BUTTONS` pula o `ChatFrameMenuButton` quando a barra lateral o tomou; comentário :335-339 atualizado |
| `Hub/Chat.lua:116` | `Chat:Copy(chatFrame)` exposto (reusa `CopyChat`) |
| `Hub/Core.lua:116, :130` | `chat.copyButton = false`; `chat.sidebar = true` |
| `Hub/Options.lua:214` | Página Chat > Visual: caixa "Barra lateral (amigos, copiar, atalhos, opções)", `reload = true` (texto em `F.L`) |
| `Launcher/Launcher.lua:150` | `Tooltip(owner, spec, hint, anchor)`: âncora opcional |
| `Launcher/Launcher.lua:314-333` | `Launcher:ToggleOptions()`, `Launcher:OpenMenu(owner)`, `Launcher:OptionsTooltip(owner, anchor)` (título + versão + `COMPARTMENT_HINT`, sem "Arrastar"), `OnSidebar()` |
| `Launcher/Launcher.lua:386-389` | Uma vez (`launcher.sidebar`), com a barra lateral ligada, o botão de opções do minimapa vem escondido (instalação nova também) |
| `Settings/General.lua:59` | Padrão da página: `launcher = {hide = true}` |
| `!ForeverUI.toc:181` | `Hub\ChatSidebar.lua` depois de `Hub\ChatSkin.lua` |
| `.luacheckrc:65-66` | `ChatFrameMenuButton`, `QuickJoinToastButton` (os dois existem neste cliente: `floatingchatframe.xml:723`, `floatingchatframe.lua:379/415`) |
| `tools/make_tool_icons.py:204, :227` | Ícone provisório `copy` (duas folhas de pergaminho) → `Hub/Media/copy.tga` (novo) |
| `temp/prompts/icons/83-chat-copy.md` (novo) | Prompt do ícone definitivo |

## 2. Decisões e porquês

- **Como garanti a ordem da adoção do `ChatFrameMenuButton`.** Os `OnLogin` do Hub rodam na ordem de criação dos módulos (= TOC: `ChatFrames` 175 vem antes de `ChatSidebar` 181), então não confiei nela: o `ChatFrames:OnLogin` chama `ChatSidebar:Build()` na primeira linha, antes de `SetupAll` → `HideSideButtons` pôr o `ChatFrame1ButtonFrame` no hiddenParent e antes do laço `SIDE_BUTTONS`. O `Build` do próprio `ChatSidebar:OnLogin` não faz nada se já construiu; se o `ChatFrames` falhasse, ele rodaria depois do esconderijo e o `IsVisible()` daria false (não adota: seguro). Nenhum outro arquivo mexe na coluna do chat (busca por `buttonFrame`/`ChatFrameMenuButton`).
- **Regra visível → visível.** Logo antes do `SetParent`, `TakeMenu` exige `ChatFrameMenuButton:IsVisible()` e `slot:IsVisible()`. Se algum falhar, o espaço é escondido ali mesmo, no login, e a coluna segue sem ele. Depois do login nada mostra ou esconde a barra nem o espaço (opção com /reload; o fade do HUD só mexe no alpha).
- **Pai da barra: o `GeneralDockManager`**, não o ChatFrame1. O ChatFrame1 é escondido quando outra aba do dock é selecionada, e o `ChatTabs` faz isso por código do addon: o botão adotado receberia um `OnShow` disparado por nós. O jogo nunca esconde o dock (só o reparenta para janelas de tela cheia, levando a barra junto), e o addon não mexe nele nem no UIParent (busca). Bônus: o menu de atalhos funciona com qualquer aba selecionada (no EllesmereUI ele apaga fora da aba Geral).
- **O botão do jogo por cima do nosso:** `SetAllPoints(slot)`, estrato do espaço e nível +2. As texturas dele (normal, pressionada, realce, desligada) vão a alpha 0, e não o botão: a dica de idioma novo (`HelpTip`, filha dele) continua visível. Nenhum campo gravado nele. O nosso visual responde a `HookScript` OnEnter/OnLeave/OnMouseDown/OnMouseUp; a dica é "Atalhos do chat".
- **Botões de 20 px (`T.size.controlSmall`) com ícone de 16**, coluna de 24 px: o chat padrão fica a 32 px da borda da tela, e 28 px de coluna sairia da tela. Mais `SetClampedToScreen`. Afastamento de 2 px e borda interna de 2 px: as constantes da família (`ChatSkin`, `ChatBar`).
- **Amigos:** `C_FriendList.GetNumOnlineFriends()` + o 2º retorno de `BNGetNumFriends()` com o Battle.net conectado (reusa `F.Friends.BNetOn`), tudo por `F.ReadableNumber`. Eventos conferidos em `friendlistdocumentation.lua`: `FRIENDLIST_UPDATE`, `BN_FRIEND_ACCOUNT_ONLINE/OFFLINE`, `BN_FRIEND_LIST_SIZE_CHANGED`, `BN_CONNECTED/DISCONNECTED`, mais `PLAYER_ENTERING_WORLD`, coalescidos por `ns:Defer`. Deixei de fora `BN_FRIEND_INFO_CHANGED`: ele dispara a cada mudança de presença, e a contagem não muda com isso. A dica lê na hora do mouse. Clique: `F.Friends:Toggle()`, ou `ToggleFriendsFrame()` com a parte desligada.
- **Copiar:** `FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK)` (a aba selecionada do dock). O `SELECTED_CHAT_FRAME` muda com o clique em qualquer aba, inclusive de janela solta (`floatingchatframe.lua:1726`).
- **Botão de opções do minimapa:** o `F.saved.launcher` não passa por `MergeDefaults`/`Strip`, então mudar o padrão não chegaria a quem já tem o dado salvo. Por isso a migração única com a marca `launcher.sidebar`. O padrão da página Geral passou a `hide = true`. **MINI-03 conferido:** o botão da barra lateral é um frame novo, sem nome global, filho da barra (não do `Minimap`). Ligar e desligar o do minimapa sem /reload já realinha o besouro: `Launcher:SetShown` → `Relayout` → `PlaceCorners` recalcula o deslocamento por `launcher:IsShown()`, e os ganchos OnShow/OnHide do `SquareButton` chamam o `Align`. Nada mudou em `Map/Minimap/Buttons.lua`: os comentários das linhas 7-8 e 504-507 continuam valendo.
- **Ícones:** Amigos = `Media/Tabs/social_friends`, Atalhos = `Media/Tabs/guild_chat` (o balão), Opções = `Hub/Media/icon` (a mochila), sem tinta (as cores pintadas). Copiar = `Hub/Media/copy.tga`, provisório.
- **Esconder botões desligado:** a barra fica à esquerda da coluna do jogo, com o topo alinhado à caixa, sem sobrepor.

## 3. O que ficou de fora e dúvidas

- **Risco principal:** se o ChatFrame1 ainda não estiver visível no `PLAYER_LOGIN` (o `UPDATE_CHAT_WINDOWS` que o mostra chegar depois), o botão Atalhos nunca aparece (R64-14 confere). Alternativa, não feita porque mexe na regra: adotar num `HookScript("OnShow")` do botão (depois do OnShow do jogo, de visível para visível) e adiar o `HideSideButtons` do ChatFrame1 até lá.
- O filete acompanha o fade do chat. O mouse sobre a própria barra, que fica fora do retângulo do chat, não acende o chat: o `FCF_OnUpdate` só olha o chat, o botão social e a coluna do jogo. Segui o pedido ("acompanha o fade do chat").
- Escondido o botão social, somem junto as notificações de "entrar rápido" (grupos de amigos), que são filhas dele. As notificações do Battle.net continuam (`ChatAlertFrame`).
- Fade do HUD em alpha 0: a barra (como a barra de canais hoje) continua clicável, invisível.
- `tools/import_icon_sheets.py` precisa da entrada `COPY` para importar o 83 (o arquivo não estava na minha lista; está no prompt).
- O "Restaurar" da página Geral esconde o botão do minimapa mesmo com a barra lateral desligada (o padrão é fixo).
- `ClassColor` da barra repete o `ClassFile` local de `Friends/Core.lua:293-302` (veja CHAT-09).

## 4. Roteiro de teste

R64-10 pede **reiniciar o jogo** (arquivo novo no TOC e `Hub/Media/copy.tga`); os outros vêm depois dele.

| Nº | Onde | O que conferir | ⬜ |
|---|---|---|---|
| R64-10 | Login (reiniciar o jogo) | Coluna à esquerda da caixa do chat, topo alinhado, 4 botões: Amigos com o número, Copiar, Atalhos (balão), Opções (mochila). Filete dourado suave que acende com o mouse sobre o chat; com o fade do HUD, some junto com o chat | ⬜ |
| R64-11 | Amigos | O número = amigos online (jogo + Battle.net) e muda quando alguém entra ou sai. Dica: "Amigos", "N online", até 10 nomes (jogo: cor da classe e zona; Battle.net: conta e personagem), "e mais N". O clique abre a nossa janela de amigos; com a parte Amigos desligada, a do jogo | ⬜ |
| R64-12 | Botão social | O balão social do jogo sumiu; o aviso de amigo entrando (Battle.net) continua aparecendo | ⬜ |
| R64-13 | Copiar | Abre a janela de copiar com as linhas da aba selecionada (Geral e outra aba do dock). O botãozinho de copiar em cada janela não aparece mais; a opção "Botão de copiar nas janelas de chat" ainda o liga | ⬜ |
| R64-14 | Atalhos | O botão aparece (se **não** aparecer, avise: o chat não estava visível no login). O clique abre o menu do jogo (Dizer /s, Grupo /p... Idioma); Grupo abre a caixa em Grupo; o mouse acende a caixa e mostra "Atalhos do chat"; funciona com outra aba selecionada | ⬜ |
| R64-15 | Atalhos + combate | Depois de usar o menu (Dizer, Idioma), entrar em combate e usar uma macro com /cast: sem "ação bloqueada"; `/foui taint` limpo | ⬜ |
| R64-16 | Opções | O clique abre e fecha as opções. O clique direito abre o menu com todas as janelas (sem "Esconder"). Dica: título, versão e "Clique: opções · Clique direito: menu..." | ⬜ |
| R64-17 | Minimapa | O botão de opções do minimapa veio escondido, e o besouro fica no canto. Em Opções > Geral, ligar e desligar sem /reload: o besouro desce e sobe junto | ⬜ |
| R64-18 | Opção | Chat > "Barra lateral" desligada + /reload: como antes (botão social de volta, botão do menu escondido com "Esconder botões"). Religar + /reload volta | ⬜ |
| R64-19 | Esconder botões desligado | "Esconder os botões" desligado + /reload: a barra fica à esquerda da coluna do jogo, sem sobrepor, e o menu de atalhos sai da coluna (está na barra) | ⬜ |

## 5. Verificações

- `tools\bin\luacheck.exe . -q`: **0 warnings / 0 errors** em 270 arquivos (com as mudanças em curso do agente das bolsas).
- `python -I tools/check_strings.py`: **1522 keys, 0 defined twice**.
- Revisão do próprio diff: nenhum campo gravado em frame do jogo; nada protegido; o `Build` vai por `F.Call` (um erro ali não interrompe o `ChatFrames:OnLogin`); nenhuma chamada de gestão do dock; valores do jogo por `F.Readable*`; arquivos em CRLF.

---

# Revisão da área: Hub/Chat*.lua e Launcher/Launcher.lua (HEAD) × EllesmereUIChat

## 1. Resumo

O chat está maduro: família visual única (`ChatSkin.Style`), cuidados de taint documentados (`TransformMessages` em vez de trocar `AddMessage`, nada abre a caixa num canal pela barra), valores secretos tratados em toda leitura, gancho por quadro (`FCFDock_UpdateTabs`) já barato. **Maior risco:** a gestão do dock por código do addon (`ChatTabs`: criar, selecionar e fechar janelas). O EllesmereUI mediu com taintLog que isso contamina `dock.selected` e quebra a criação segura das janelas de sussurro. O segundo é o `FixWhisper`, que define o tipo da caixa por código, o mesmo mecanismo que a nota da `ChatBar` evita.

## 2. Achados

| ID | Gravidade | Tipo | Arquivo:linha | Problema (verificado) | Correção | Aplicar já? | Testar no jogo |
|---|---|---|---|---|---|---|---|
| CHAT-01 | alta | bug (taint, PLAUSÍVEL) | `Hub/ChatTabs.lua:284-290`, `:317`, `:344` (via `ChatBar.lua:76-80`) | `Open`/`Close` chamam `FCFDock_SelectWindow`, `FCF_OpenNewWindow` e `FCF_Close` por código do addon (clique na barra de canais). O cabeçalho de `EllesmereUIChat_Tabs.lua` registra, medido com taintLog: o `FCFDock_SelectWindow` inseguro contamina `dock.selected`/`isDirty`; a cadeia segura que cria a janela de sussurro (`FCF_DockUpdate` → `FCFDock_UpdateTabs` → `UpdateHeader`) lê esses campos e dá erro com valores secretos. Com "Esconder botões" desligado, isso ainda mostra o ChatFrame1 e o botão do menu do chat por código nosso (OnShow → idioma) | Não gerir o dock por Lua: criar a aba e deixar a seleção para o clique do jogador na aba real (ou outro fluxo do próprio jogo). Pede decisão | não | Abrir uma aba pela barra; depois, numa masmorra, receber um sussurro que abre janela temporária: capturador de erros e `/foui taint` |
| CHAT-02 | bug | bug | `Hub/Chat.lua:313-316` | `IsMe` compara `Ambiguate(author, "short")`, que neste servidor é "Nome Sobrenome" (`ChatNames.lua:7-10, 30-32`), com `UnitName("player")`, só o primeiro nome (`:249`). Nunca é igual, então as próprias falas com uma palavra realçada são realçadas e tocam o som | Comparar o GUID da linha (12º argumento do filtro: `select(10, ...)` no `Filter`) com `UnitGUID("player")` legível | sim | Palavra "tanque": digitada por você em /s não realça nem toca; dita por outro realça e toca |
| CHAT-03 | alta | bug (taint, PLAUSÍVEL) | `Hub/ChatFrames.lua:296-311` | `FixWhisper` chama `SetTellTarget`/`SetChatType`/`SetText`/`UpdateHeader` num gancho de `OnTextChanged`: o tipo da caixa definido por código do addon, o que `ChatBar.lua:41-42` diz bloquear macros em combate. O tipo "sussurro" fica preso depois | Pede decisão: só reescrever o texto para o jogo resolver sozinho, ou avisar em vez de definir o tipo; no mínimo, não deixar o tipo preso | não | "/w João Silva oi" e enviar; depois, em combate, uma macro com /cast: sem "ação bloqueada"; `/foui taint` |
| CHAT-04 | média | visual | `Hub/Chat.lua:121` | O botão de copiar de cada janela usa ícone do jogo (`UI-GuildButton-PublicNote-Up`) | Usar o pintado `Hub/Media/copy` (desta rodada) | sim | Ligar "Botão de copiar nas janelas" e ver o ícone |
| CHAT-05 | baixa | visual | `Hub/Chat.lua:154`, `:218`, `:310` | Cor literal no link (`|cff4fc3f7`) e no realce (`|cffff9a1f`); som por `PlaySound` fora do `T.Play` | `T.Hex("accent")` / `T.Hex("warning")`; som por `T.Play` (um token no canal "Master", se ele for necessário) | sim (cores), não (som) | Cores do link e do realce no chat |
| CHAT-06 | baixa | desempenho | `Hub/ChatTabs.lua:108-119` (`Push` :79-91) | `Capture` cria uma tabela de 5 campos por linha guardada, em toda janela (300 por janela) | Reusar as tabelas do anel (sobrescrever os campos) | sim | `/foui mem` com chat movimentado |
| CHAT-07 | baixa | desempenho | `Hub/ChatSkin.lua:668` | Uma função nova a cada mudança real de tamanho (a cada quadro enquanto o chat é redimensionado) | Função nomeada no arquivo | sim | Redimensionar o chat; `/foui mem` |
| CHAT-08 | baixa | visual | `Launcher/Launcher.lua:224`, `:245` | Contador com a fonte do jogo `NumberFontNormalSmall` e tinta de "pressionado" 0.7 literal | `T.Text(button, "Number")` e um token | sim | Botões do minimapa redondo com contagem |
| CHAT-09 | baixa | reuso | `Hub/ChatSidebar.lua:120-132` (novo) | `ClassColor` repete `ClassFile` (local) + `ns.ClassColor` de `Friends/Core.lua:279-302` | Expor `F.Friends.ClassFile` (ou um utilitário do Core) e usar nos dois | sim | Cores na dica de amigos |

## 3. Consistência visual (só o que destoa)

- **Botão de copiar em cada janela:** ícone do jogo (CHAT-04).
- **Janela Copiar** (`Chat.lua:30-70`): folgas literais (6 px da barra de rolagem, `SetTextInsets(2...)`); de resto segue `UI.Window` com medalhão.
- **Texto do chat:** link e realce com cor literal (CHAT-05).
- **Botões do minimapa redondo** (`Launcher.lua:199-227`): arte do jogo no fundo, na borda e no realce (de propósito, o padrão dos botões de minimapa redondo), e a fonte do jogo no contador (CHAT-08). No minimapa quadrado o `SquareButton` já deixa no nosso visual.
- **Barra de canais, abas, caixa de digitação:** nada destoa.

## 4. Ideias do EllesmereUI

| Ideia | Onde (arquivo, função) | Valor | Esforço | Como faríamos |
|---|---|---|---|---|
| Botão Guilda na barra lateral, com quantos estão online e a mensagem do dia na dica | `EUI_Chat_Skin.lua` (bloco do contador da guilda, eventos `gcEvents`); `ECHAT.SIDEBAR_CHAIN_REFS.showGuild` em `EUI_Chat_SidebarIcons.lua` | Ver quem está on sem abrir janela | pequeno | Mais um `Button` em `ChatSidebar.Build` com o ícone `Media/Tabs/guild_roster`, contagem por `GUILD_ROSTER_UPDATE` coalescida, clique na nossa janela de guilda (`/foui guild`) |
| Nunca gerir o dock por Lua: abas "fantasma" sobre a faixa real, seleção só pelo clique do jogador | Cabeçalho de `EllesmereUIChat_Tabs.lua` | Base para corrigir CHAT-01 | médio | O `ChatTabs` cria a janela pelo fluxo do jogo e deixa a seleção para a aba real; a barra de canais só aponta a aba |
| Desligar o clique das peças quando o chat some de todo | `EUI_Chat_Visibility.lua` ("mouse passthrough at full hide"); nota em `ECHAT.ApplySidebarIcons` (alpha 0 ainda pega clique) | A barra de canais e a lateral não pegam cliques invisíveis com o fade do HUD em 0 | médio | No `Layout/Fade.lua`, em alpha 0: `SetMouseClickEnabled(false)` nos nossos botões (sem `Hide`, pela regra da barra lateral); o botão do jogo adotado fica sob o nosso espaço, a decidir |
