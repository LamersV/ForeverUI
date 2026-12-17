# Revisão 01: Fundação (FUND) · 16/12/2026

Escopo: `Core/*.lua`, `Theme/*.lua`, `Widgets/*.lua`, `Settings/*.lua`, `Layout/*.lua`. Comparado com o núcleo do EllesmereUI, só como fonte de ideias.

## 1. Resumo

A fundação está sólida e acima da do EllesmereUI em dois pontos:
- **As opções são declarativas.** O registro de linhas dá busca, "Restaurar", perfis e o painel do HUD sem criar frames. O EllesmereUI monta cada página por código e precisa de uma pré-construção escondida para a busca funcionar (`EllesmereUIOptions`, `buildPage` + `_prebuilding`).
- **O núcleo é enxuto.** Um despachante só, com perfil por handler. `NextFrame` e `After` juntam pedidos repetidos e os frames deles ficam ocultos quando não há nada a fazer.

O Modo de Edição tem risco de taint baixo, conferido no código do cliente (detalhes no ponto 4).

O maior risco não é taint: é desempenho e coerência. O `Layout/Fade.lua` trabalha mesmo desligado (o padrão) e, quando ligado, mantém um `OnUpdate` rodando o tempo todo. Os estados e a API dos widgets também divergem do que o `DESIGN.md` promete.

### Os quatro pontos pedidos

1. **API e estados dos widgets: quase coerentes.**
   - O estilo `control` não tem `pressed`: ao segurar o clique numa caixa de marcar, num menu suspenso ou numa amostra de cor, o filete apaga (FUND-02).
   - Abas e navegação lateral usam `Select`/`onSelect` em vez de `SetValue`/`onChange`, e o grupo de opções não tem `IsEnabled` (FUND-07).
2. **Tokens: não cobrem tudo.** Há cerca de 60 números literais nos widgets. Alguns se repetem com o mesmo sentido (14 = tamanho do glifo, 20 = altura de uma linha de texto, 180 = largura padrão de campo) e muitos não são múltiplos de 4 (FUND-08).
3. **Despachante e temporizadores: sem custo nem vazamento relevante hoje.**
   - Erros não são engolidos: o `securecallfunction` reporta o erro e o próximo handler roda.
   - `F:RegisterUnitEvent` cria um frame por chamada e não tem como desregistrar. Hoje cada parte o chama uma vez só, então não há vazamento, mas obriga o esmaecer a escutar mesmo desligado (FUND-03).
   - Um handler desregistrado durante um evento ainda recebe esse mesmo evento (`Core/Core.lua:209-211`): é a cópia na escrita. É raro e fica só registrado aqui.
   - O tratador de erros do início (`Core/Errors.lua`) nunca repassa o erro adiante (FUND-13, plausível).
4. **Modo de Edição: taint baixo, arraste aceitável.**
   - Taint: a única chamada ao jogo é `ClearSelectedSystem`. Neste cliente ela passa por `CreateSecureDelegate` fora de combate (`temp/jogo/.../editmodemanager.lua:762-768`), e nós só chamamos fora de combate.
   - Os ganchos usam `hooksecurefunc`/`HookScript`. Só movemos quadros nossos (os 10 `HUD:Register` conferidos), e nada roda em combate.
   - Arraste: o `OnUpdate` existe só durante o arraste e os alvos são lidos uma vez, no início. Ainda assim, cria 5 a 6 tabelas por quadro e reancora as linhas-guia a cada quadro (FUND-15).

## 2. Achados

| ID | Grav. | Tipo | Onde | Problema (verificado) | Correção | Aplicar já? | Testar no jogo |
|---|---|---|---|---|---|---|---|
| FUND-01 | média | bug | `Settings/Panel.lua:507-518`, `:641-642` | Depois que a janela de opções é criada (mesmo fechada), todo início de combate chama `UI.CloseConfirm()`. Isso cancela **qualquer** diálogo do addon e chama o `onCancel` dele: desvincular tudo do HUD, importar perfil, nome de marcador do mapa, confirmações de Macros e de Correio. O comportamento muda conforme o jogador abriu `/foui` ou não na sessão. | Dar um dono ao diálogo: `UI.Confirm{owner = "settings"}` em Panel e Profiles. `UI.CloseConfirm(owner)` só fecha se `dialog.opts.owner == owner`. Panel chama isso só com `window:IsShown()`. | sim | Abrir `/foui` e fechar. Abrir "Desvincular tudo" (barra do HUD), entrar em combate: o diálogo continua. Com uma pergunta das opções aberta, ela fecha. |
| FUND-02 | média | visual/bug | `Theme/Skin.lua:50-58`, `Widgets/Base.lua:67-74` | Os estilos `control`, `row` e `selected` não têm `pressed`, e `SetState` cai em `normal`. Ao pressionar uma caixa desmarcada, um menu suspenso (`Dropdown.lua:113`) ou uma amostra de cor (`Color.lua:71`), o filete passa de `edgeHover` para `edge`, ou seja, apaga no clique. É o oposto dos botões, que acendem com `rimStrong`. | Acrescentar `pressed = {"control", "edgeHover"}` em `control`, `pressed = {"goldSoft", "none"}` em `row` e `pressed = {"accentSoft", "none"}` em `selected`. | sim | `/foui ui`: segurar o clique numa caixa desmarcada, no menu e na cor. O filete não apaga. |
| FUND-03 | média | desempenho | `Layout/Fade.lua:336-347`, `:352-355`, padrão `:89`; `Core/Core.lua:259-278` | O esmaecer vem **desligado** por padrão, mas o `Start` registra no login, para o jogador, UNIT_HEALTH, MAXHEALTH, POWER_UPDATE, MAXPOWER e 4 eventos de conjuração. Cada evento faz um `NextFrame`, reinicia o `After("Fade:quiet")` e roda o ramo "desligado" do `Evaluate`. Com energia ou mana subindo são cerca de 10 por segundo, para uma função desligada. `F:RegisterUnitEvent` não tem como desregistrar. | Rápido: em `Changed` e no wrapper dos eventos de unidade, `if not db.enabled then return end` (o `Apply` da opção continua chamando `Later`). Melhor: `F:RegisterUnitEvent` devolve o frame (ou existe um `F:UnregisterUnitEvent`), e o Fade registra só quando ligado. | sim (o retorno rápido) | Esmaecer desligado, `/foui cpu rec`, gastar e regenerar energia por 1 min: nada do Fade na lista. |
| FUND-04 | média | desempenho | `Layout/Fade.lua:259-282`, `:174-198` | Com o HUD esmaecido e o mouse ligado (padrão), o `OnUpdate` roda **todo quadro o tempo todo fora de combate**. A cada quadro lê `GetAlpha()` de cerca de 15 quadros, mesmo parados. A cada 0,2 s o `SetGoals` refaz as listas: cada `area.frames()` cria uma tabela nova e é chamado duas vezes por área (`EachFrame` e `MouseOver`). É `OnUpdate` permanente, contra a regra 5 do DESIGN. | Mostrar o driver só enquanto um alfa desliza (`not moving`: esconder). Conferir o mouse com `C_Timer.NewTicker(MOUSE_EVERY)` ligado ao esmaecer e cancelado ao voltar ao cheio (ou com `F:Every`, ideia 1). Guardar a lista de cada área por avaliação. | sim | Esmaecer ligado, parado: `/foui cpu` mostra "agora" perto de 0. O mouse sobre as barras traz o HUD de volta em até 0,2 s. |
| FUND-05 | média | reuso/desempenho | `Settings/Registry.lua:357-378`, `:399-402`; `Core/Core.lua:63-72` | `S.Fold` é uma segunda tabela de acentos, contra a tabela do ARQUITETURA ("F.Fold, nunca outra tabela"). Ela tem letras que o `F.Fold` não tem: è ì ò ù ä ë ï ö î û ñ. Além disso, `S:Search` dobra de novo dica, palavras-chave, seção e página de **cada linha a cada tecla** (a busca não espera: `Panel.lua:549`). | Completar a tabela do `F.Fold` com essas letras. `S.Fold` passa a ser "tirar códigos de cor e textura + `F.Fold`". Guardar `row.fuiExtra` como já se guarda `row.fuiFolded`. | sim | Buscar "mascara", "máscara" e "esmaecer" nas opções. Digitar rápido sem engasgo. |
| FUND-06 | média | reuso/visual | `Settings/Panel.lua:158-195` | O cabeçalho de seção das opções copia o `UI.Header` (`Widgets/Layout.lua:27`). O "Redefinir" dele é um `UI.Button` "ghost" com a fonte trocada para Small e a largura recalculada à mão (`:171-176`), em vez de `UI.Link` (`Widgets/Button.lua:156`). Resultado: texto branco, enquanto todo outro link "Redefinir"/"Marcar todos" é cinza e fica branco com o mouse. | `UI.Header(parent, row.label, width)` + `UI.Link(header, {text = L.RESET_SECTION, onClick = ...})` com a dica. `reset:SetEnabled(changed)` continua valendo, porque o Link é um `UI.Button`. | sim | `/foui`, uma seção com valor alterado: "Redefinir" cinza, branco com o mouse, apagado quando nada mudou. |
| FUND-07 | média | arquitetura | `Widgets/Tabs.lua:30-37`, `:92-99`; `Widgets/Check.lua:154-191`; `Settings/Panel.lua:111-117`, `:130-137`; `Widgets/Button.lua:80`; `Widgets/Slider.lua:155-159` | A API diverge do `DESIGN.md:121-126`:<br>• `Tabs`/`SideNav` usam `Select`/`GetSelected`/`onSelect` e não têm `SetEnabled`;<br>• `RadioGroup` não tem `IsEnabled` nem `SetLabel`;<br>• os "holders" de escolha e de texto das opções não têm `IsEnabled` (o de texto, nem `GetValue`);<br>• `UI.Button` chama `onClick` direto, enquanto o resto passa por `F.Call`;<br>• o Slider confirma a cada soltar do mouse, **mesmo sem mudar**, e o `S:Set` roda `apply` e "Changed" de novo. | Apelidos `SetValue = Select` e `GetValue = GetSelected`; aceitar `onChange` como sinônimo de `onSelect`; `UI.Mixin` no RadioGroup; `IsEnabled` e `GetValue` nos holders; `F.Call` no `onClick`; o Slider confirma só se o valor mudou desde o `OnMouseDown`. | sim (tudo aditivo) | `/foui ui`: as três abas. Clicar no polegar sem arrastar não mostra "(commit)" na linha de baixo. |
| FUND-08 | média | visual | Widgets (lista ao lado) | Números literais nos widgets (cerca de 60), muitos fora da grade de 4:<br>• `Button.lua:25` (80), `:71` (12), `:142` (16)<br>• `Check.lua:25` (18), `:56`/`:125` (20)<br>• `Input.lua:51` (180), `:61-69` (14, 6, 4, 18, 12, −3, 22)<br>• `Slider.lua:21-22` (14, 56), `:80` (18), `:89` (20), `:107` (4)<br>• `Dropdown.lua:61` (180), `:80-87` (14, −6, −4)<br>• `Tabs.lua:62` (2), `:104` (180), `:106` (+2), `:113`/`:116` (6, 22), `:126-128` (5, 2)<br>• `Layout.lua:29`, `:83` (20), `:103` (200×8), `:125` (18/4/4), `:156` (12), `:170-172` (14, 8)<br>• `List.lua:41-42`, `:71`, `:94`, `:119-123`, `:193`, `:278`<br>• `Window.lua:90-96`, `:155` (18), `:167` (−40), `:171-173` (22, 14, −5)<br>• `Dialog.lua:27` (360), `:62-63` (120), `:134` (20) | Novos tokens com o **mesmo valor**: `T.size.glyph` (14), `T.size.glyphSmall` (10/12), `T.size.textLine` (20), `T.size.field` (180), `T.size.buttonMin` (80), `T.size.close` (22), `T.size.dialog` (360), `T.size.stroke` (2: sublinhado da aba, barra da navegação, trilho da rolagem). Arredondar 3, 5 e 6 para a grade fica para depois. | sim (tokens com o mesmo valor); não (arredondar muda o visual) | `/foui ui` igual a antes, nas três abas. |
| FUND-09 | baixa | bug/arquitetura | `Theme/Skin.lua:209`, `:224`; `Blizzard/LootRolls.lua:84` | `Skin.Shadow` grava `frame.fuiShadow` e `Skin.Window` grava `fuiFill`/`fuiRim`, contra o cabeçalho do arquivo (`:4-6`: só `Box`/`SetState` gravam). O `LootRolls` chama `Skin.Shadow(card)` no `GroupLootFrame` **do jogo**, o que grava um campo num frame do jogo. | `Skin.Shadow` só devolve a textura. Os dois leitores (`Bestiary/PlayerGear.lua:293`, `Blizzard/DamageMeter.lua:113`) guardam o retorno. | sim | Rolagem de saque com sombra, opacidade do medidor de dano, gaveta "Equipamento". |
| FUND-10 | baixa | visual | `Widgets/Window.lua:42`, `:97-100` (e `Map/MapZoom.lua:372-374`) | A alça de redimensionar é a arte do jogo (`UI-ChatIM-SizeGrabber`). Só a textura Normal é tingida de dourado; Highlight e Pushed aparecem no cinza e branco do jogo. | Um `grip` pintado em `Theme/Media` (`tools/make_ui_media.py`), desenhado com `Skin.HoverGlyph(grip, "grip", 16, "rimSoft", "rimStrong")`. | não (arte nova, reiniciar o jogo) | Redimensionar bolsas e opções. |
| FUND-11 | baixa | visual | `Settings/Profiles.lua:299`, `Settings/Panel.lua:588` | Dois botões principais na mesma janela: "Salvar perfil" (primary) e o "Recarregar" do rodapé (primary) aparecem juntos na página Perfis quando há recarga pendente. Fere a regra 1 do DESIGN. | "Salvar perfil" no estilo padrão; o principal da janela é o do rodapé. | sim | Perfis com recarga pendente: só um botão dourado. |
| FUND-12 | baixa | legibilidade | `Theme/Fonts.lua:9`, `:26`; `docs/DESIGN.md:66` | O código usa 14 no `Title` ("um tamanho em toda parte") e o DESIGN diz 16. | Corrigir o DESIGN para 14. | sim | (só documento) |
| FUND-13 | baixa | bug (plausível) | `Core/Errors.lua:22-41` | O tratador do início nunca repassa o erro, então nada aparece até o Grabber assumir. Se o Grabber não carregar (carga parcial depois de uma atualização, o caso que `Core/Core.lua:606-635` avisa), todo erro da interface, inclusive da Blizzard e de outros addons, fica numa lista de 50 e depois some em silêncio na sessão. | No `PLAYER_LOGIN`, se `F.earlyErrors` ainda existir, `seterrorhandler(early.previous)` e repassar os guardados a ele. | sim | (difícil de reproduzir; conferir que `/foui debug` continua igual) |
| FUND-14 | baixa | bug (plausível) | `Core/Debug.lua:95-96` | Compara `x == nil` antes de `F.IsSecret(x)`. Com `UnitPosition` secreto a comparação dá erro, pela própria regra do núcleo (`Core/Core.lua:42-43`). | `F.IsSecret(x) and "secret" or (x == nil and ... or "readable")`. | sim | `/foui debug` dentro e fora de masmorra. |
| FUND-15 | baixa | desempenho | `Layout/EditMode.lua:509-519`, `:337-342`, `:348-378`; `Layout/Snap.lua:71-78`, `:160` | A cada quadro de arraste são criadas tabelas: `RectOf`, as opções do `Snap.Find`, `Screen()`, até 2 `best` e o `link`. O `ShowGuides` reancora as duas linhas e converte a espessura a cada quadro. | Ler tela, alcance e espaço uma vez no `Targets` (início do arraste). Reusar uma tabela de retângulo. Reancorar as guias só quando `lineX`/`lineY` mudarem. | sim | Arrastar uma caixa do HUD com `/foui cpu rec`: guias iguais, menos memória. |
| FUND-16 | baixa | legibilidade | `Core/Character.lua:319-337`; `Map/DungeonRun.lua:269` | O comentário diz "toda chave igual ao GUID e toda reivindicação". O `Purge` tira **todo valor** igual ao GUID em qualquer nível. Por exemplo, o `char` de cada run em `map.dungeonHistory`: as runs ficam sem dono. | Decidir: só as chaves + `legacyClaims` (e ajustar o comentário), ou apagar as runs do personagem esquecido. | não (decisão) | Esquecer um personagem em Perfis > Personagens e abrir o Histórico de masmorras. |

## 3. Consistência visual (só o que destoa)

- **`UI.Window`:**
  - alça de redimensionar com arte do jogo (FUND-10);
  - ícone do título 18 e botão fechar 22/14, literais (FUND-08).
- **Janela de opções:**
  - "Redefinir" da seção em branco, não como link (FUND-06);
  - dois botões principais na página Perfis (FUND-11);
  - a capa de combate cobre só a página, a busca e a navegação continuam vivas (de propósito);
  - o brilho do resultado da busca usa deslocamentos literais (`Panel.lua:395-399`: −48, −6, +4, −2).
- **`UI.Confirm`:** `danger` pinta só o texto de vermelho, sobre o botão dourado (`Dialog.lua:154`). Falta um estilo `danger` no `Skin.styles` (fundo vermelho escuro).
- **Caixas, menu e cor:** pressionar apaga o filete (FUND-02). A amostra de cor desligada não escurece (`Color.lua:23-28`: só o rótulo muda).
- **Abas (`UI.Tabs`):** sem estado pressionado nem desligado. A navegação lateral também não tem pressionado.
- **Painel de opções do HUD** (`EditMode.lua:750-808`): título vazio até a primeira escolha (`title = ""`); não fecha com Esc (sem `name`, de propósito); "Reverter" e "Restaurar posição" empilhados na largura toda, coerentes com o jogo.
- **Galeria (`/foui ui`):**
  - ícones do jogo na navegação lateral de exemplo (`Gallery.lua:243-246`, `Interface\Icons\...`): trocar pelos de `Media/Micro`;
  - textos numa tabela local `G`, em vez de `F.AddStrings`.
- **Página em Opções > AddOns** (`Settings/Bridge.lua:26-47`): tamanhos literais (48, 520, 220, −4).

## 4. Ideias do EllesmereUI (só ideias, nada de código)

1. **Relógio compartilhado que se desliga sozinho.**
   - Onde: `EllesmereUI_Ticker.lua`, `EllesmereUI.Tick.Add/Remove/NewDriver`.
   - O que é: inscritos por chave, idempotentes; o frame só roda enquanto há inscritos.
   - Valor: tira os `OnUpdate` montados à mão (o do Fade, FUND-04) e deixa uma receita única para "a cada N s enquanto X".
   - Esforço: baixo.
   - Como faríamos: `F:Every(chave, intervalo, func)` e `F:StopEvery(chave)` no mesmo frame do `F:After`, que já guarda o próximo prazo.
2. **Desfazer a sessão inteira do HUD.**
   - Onde: `EUI_UnlockMode_Session.lua`, `SnapshotPositions` / `RevertPositions` / `CommitPositions`.
   - Valor: hoje só o último "Organizar" se desfaz. O jogador que experimentou e não gostou volta tudo num clique.
   - Esforço: baixo a médio.
   - Como faríamos: no `HUD:Refresh` que liga as caixas, guardar o retângulo de cada uma e uma cópia de `hud.links`. Um botão "Desfazer tudo" na barra aplica `MoveBy` com as diferenças e devolve os vínculos.
3. **Realçar o alvo do encaixe durante o arraste.**
   - Onde: `EUI_UnlockMode_Tools.lua`, `ShowSnapHighlight` / `GetOrCreateSnapBorder`.
   - Valor: os vínculos são invisíveis até soltar (só a dica conta). Ver a qual quadro a caixa vai se grudar evita vínculos sem querer.
   - Esforço: baixo.
   - Como faríamos: no `OnDragUpdate`, o `Find` já devolve `link`. Pintar a caixa alvo com o kit "selected", ou uma borda sobre o `BlizzRect` do quadro do jogo, e limpar no `Drop`.
4. **Filtrar as caixas do HUD pelo nome.**
   - Onde: `EUI_UnlockMode_Filter.lua`, `UM.BuildFilter`, `FilterKeeps`.
   - Valor: com mais de 10 caixas sobrepostas, achar uma é difícil.
   - Esforço: baixo.
   - Como faríamos: um `UI.SearchBox` na barra do HUD; `Wanted(entry)` também exige `F.Fold(Name(entry)):find(busca, 1, true)`.
5. **Diálogo com dono.**
   - Onde: `EllesmereUI_Popups.lua`: `ShowConfirmPopup` devolve um identificador e `CloseConfirmPopup(handle)` fecha só o próprio.
   - Valor: corrige FUND-01 pela raiz; nenhuma parte fecha a pergunta de outra.
   - Esforço: baixo.
   - Como faríamos: `UI.Confirm` devolve `opts`, que serve de identificador, e `UI.CloseConfirm(opts or owner)` compara antes de fechar.
