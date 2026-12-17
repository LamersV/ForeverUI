# 02 — Kit e skins do HUD (prefixo KIT)

Revisão de 16/12/2026, código em `HEAD` (660ba2e). Só leitura.

## 1. Resumo

- **Estado bom.** O Kit (`Blizzard/Window.lua`) cobre quase tudo. As skins do HUD guardam o que desenham em tabelas fracas e nenhuma grava campo em frame do jogo. Os `SetScript` da seção são todos em frames nossos (cover, watcher, keyring, events). Os ganchos das placas, das auras, das barras de lançamento e dos botões passam por `Kit.Safe`.
- **Maior risco (KIT-01, taint):** `Panel(SpellFlyout)` grava `ignoreInLayout` em texturas nossas que são regiões do `SpellFlyout` (`SecureFrameTemplate, ResizeLayoutFrame`). O `Layout()` seguro do jogo lê esse campo a cada abertura do menu de magias, aberto pelo botão seguro. É exatamente a regra do CLAUDE.md.
- **Ponto 1 (ganchos):** ainda há ganchos quentes sem `Kit.Safe` (KIT-05): o fundo das dicas, a cor de vida dos quadros compactos, o pip das barras de bônus e o preenchimento arredondado do `Theme/Bars.lua`.
- **Ponto 2 (receitas):** as cópias voltaram principalmente no `WorldMap.lua` (KIT-03), mais o `Card` do `SettingsPanel` e o `Body` do `DamageMeter` (KIT-04).
- **Ponto 3 (custo):**
  - nenhum `OnUpdate` permanente;
  - as auras escrevem o texto só quando ele muda;
  - o cover das barras de status confere a cada 3 s;
  - o custo está nas placas: o recolorido completo a cada `UNIT_THREAT_LIST_UPDATE` (KIT-02) e as auras repintadas várias vezes por `UNIT_AURA` (KIT-06).

## 2. Achados

| ID | Grav. | Tipo | Onde | Problema (verificado) | Correção | Aplicar já? | Testar no jogo |
|---|---|---|---|---|---|---|---|
| KIT-01 | bug | bug (taint) | `Blizzard/ActionBars.lua:148`, `:160-165`, `:451`; `Blizzard/Window.lua:546-554` | O `SlicedTexture` grava `texture.ignoreInLayout = true`. O `Panel(flyout)` põe duas dessas texturas no próprio `SpellFlyout`, que é `SecureFrameTemplate, ResizeLayoutFrame` (`spellflyout.xml:69`). O `Toggle` é chamado pelo botão seguro (`securetemplates.lua:354/384`) e chega ao `UpdateLayout` → `Layout()` (`spellflyout.lua:427`). O `AddLayoutChildren` lê `region.ignoreInLayout` em cada região (`layoutframe.lua:37`): essa leitura de valor gravado pelo addon contamina o resto do `Toggle` (`SetSize`, `TogglePopup` num frame protegido). Em combate: `ADDON_ACTION_BLOCKED` e o menu não abre ou fica do tamanho errado. No `Kit.GlassBox` a mesma linha nunca é lida (os donos são botões) e o comentário de `:546` está errado | Tirar o painel de dentro do `SpellFlyout`: fill e rim num frame nosso irmão dele (a ideia do `Kit.Body(flyout, nil, true)`: `SetAllPoints`, strata e nível logo abaixo, mostrado e escondido por `HookScript` `OnShow`/`OnHide`, nível retomado a cada `OnShow`). Apagar `ignoreInLayout` em `ActionBars.lua:148` e `Window.lua:554`, e corrigir o comentário | sim | Em combate, abrir menus de magias (portais, pets, formas), com 1 e com N botões e nas 4 direções: nada no `/foui taint`, o fundo cobre os botões. Arquivo só alterado: `/reload` |
| KIT-02 | média | desempenho | `Blizzard/Nameplates.lua:633-641`, `:438-444`, `:657-662` | Todo `UNIT_THREAT_LIST_UPDATE` (muitos por segundo por inimigo em grupo) chama `PaintPlate(plate, true)`. O `Recolor` zera o cache (`refs.color = nil`) e relê a reação: cerca de 20 chamadas de API, mais `SetStatusBarColor`, `PaintRoundFill` e o nome, por evento e por placa. `UNIT_THREAT_SITUATION_UPDATE`/`UNIT_FLAGS` do `"player"` refazem todas as placas. Nada é agrupado | (1) Num evento de ameaça, recolorir só quando `OnThreatList(unit)` mudar (guardar `refs.onList`); fora disso, só o filete. (2) Marcar a placa num conjunto fraco e pintar uma vez por quadro (`F:NextFrame("nameplates", Flush)`) | sim | Puxar 5+ inimigos em grupo: `/foui cpu` antes e depois. Os filetes continuam vermelho/laranja/amarelo, e o inimigo neutro fica hostil ao puxar |
| KIT-03 | média | reuso | `Blizzard/WorldMap.lua:147`, `:166-223`, `:300-375`, `:613-648`, `:332-337`, `:848-869` | Cópias locais de receitas do Kit: `FadeArt`/`Fade` (`Kit.FadeRegions`/`Kit.Fade`), `Glyph` (`Kit.Glyph`), `StyleTitle` (`Kit.Title`), `DressTitleButton`/`PaintTitleButton` e `TITLE_BUTTON/ICON/RIGHT` (`Kit.TitleButton`, `Kit.TITLE_RIGHT`), `DressSearch` (`Kit.SearchBox`), o suporte do medalhão montado à mão (`Kit.MedallionHolder(over, {lift = 2})`) e `DressQuestTab`/`PaintQuestTab`, que fazem o mesmo que `Kit.LargeSideTab`/`Kit.PaintSideTab` | Já: `DressQuestTab` → `Kit.LargeSideTab(tab, ícone)`; também `Glyph`, `Fade`, `StyleTitle` e o suporte do medalhão. Depois: dar ao `Kit.TitleButton` um estado desligado e ao `Kit.SearchBox` `opts.hover`/`opts.disabled`, e apagar as cópias | parcial (abas, glifo, título e medalhão: sim; botões do título e busca: não) | Mapa: fechar, maximizar e restaurar, as abas laterais do registro, a busca (desligada com o registro vazio) |
| KIT-04 | baixa | reuso | `Blizzard/SettingsPanel.lua:69-74`; `Blizzard/DamageMeter.lua:118-133` | `Card` local = `Skin.Panel(body, {region = r, outset = CARD_OUT, layer = "ARTWORK", sublevel = 0, rimLayer = "ARTWORK", rimSublevel = 1})`. A ARQUITETURA diz que o `Skin.Panel` substituiu os `Card`. O `Body` local do medidor repete o `Kit.Body` (frame, `Skin.Window`, linha do título) só para ficar um nível abaixo e sem mouse | `Card` → `Skin.Panel` com essas opções. `Body` → `Kit.Body` com uma opção nova (`below`), ou deixar e comentar o porquê | sim (Card); não (Body) | Opções do jogo: cartões da lista e das opções. Medidor: corpo e transparência do Modo de Edição |
| KIT-05 | média | bug (ganchos) | `Blizzard/Tooltips.lua:223`; `Blizzard/GroupFrames.lua:467-472`; `Blizzard/TimerBars.lua:204`, `:287`; `Blizzard/TotemBar.lua:158`, `:180`, `:183`; `Blizzard/VehicleLeave.lua:81-82`; `Blizzard/HudBars.lua:179`, `:195`, `:269-270`; `Theme/Bars.lua:115-117`; `Theme/Bars.lua:55`, `Blizzard/Window.lua:182` | Ganchos quentes sem `Kit.Safe`/`F.Call`: o fundo de toda dica, a cor de vida e de poder de todo quadro compacto (as placas incluídas), o pip das barras de bônus (a cada quadro, do `OnUpdate` delas), o `HoldFill`/`SyncFillShown` de todo preenchimento arredondado (placas, lançamento, grupo). Um erro nosso interrompe a chamada do jogo. `HoldFill` e `HoldAtZero` ainda comparam `alpha ~= 0` sem `F.IsSecret` (o núcleo diz que comparar valor secreto dá erro; o `HoldSwapped` de `Window.lua:848` confere). PLAUSÍVEL quanto ao alpha secreto | Embrulhar com `Kit.Safe` (no Theme, `F.Call` dentro da função) e conferir `F.IsSecret(alpha)` antes de comparar | sim | Nada visível. Usar dicas, raide, barras de bônus e totens: `/foui debug` sem erros |
| KIT-06 | baixa | desempenho | `Blizzard/Nameplates.lua:325-328`, `:348-355` | Cada `RefreshList(listFrame, auraList)` (uma por lista: bônus, penalidades, controle) repinta todos os itens do pool, que o `SetAura` já tinha pintado: até 4 pinturas por item a cada `UNIT_AURA`. PLAUSÍVEL quanto à assinatura (vem do cabeçalho; o código das placas não foi extraído) | Em `DressAuras`, vestir os novos e pintar só os da lista do 2º argumento | sim | Placas com várias auras: as cores dos filetes continuam certas |
| KIT-07 | baixa | bug | `Blizzard/BagBar.lua:566-569` | A linha de ouro da dica da mochila depende de `_G.GetCoinTextureString`, que este cliente não tem (`Window.lua:1402-1403`): a linha nunca aparece. PLAUSÍVEL | Usar `Kit.Coins(money)` (`C_CurrencyInfo.GetCoinTextureString`) | sim | Passar o mouse na mochila: aparece a linha de ouro com as moedas |
| KIT-08 | baixa | visual | `Blizzard/StatusBars.lua:428`; `Blizzard/TimerBars.lua:195`, `:303`; `Blizzard/DamageMeter.lua:87`; `Blizzard/ObjectiveTracker.lua:78`; `Blizzard/Auras.lua:69`; `Blizzard/WorldMap.lua:236`; `Blizzard/BagBar.lua:518`, `:553`, `:568`, `:576` | Cores literais: textos cinza 0,9/0,92/0,82 em vez de `text`/`textMuted`; `TRACK` do medidor = o token `track` com alpha 0,92; roxo do encantamento; branco e 0,8 nas dicas | `T.RGBA("text")`, `T.RGBA("track", 0.92)`, `T.RGBA("textMuted")`; o roxo como token novo (`enchant`). As cores de dado (XP, reputação, totens, golpe) podem ficar, já que estão documentadas como dado | sim (menos o token novo) | Barras de XP e de espelho, medidor, rastreador: o texto com o mesmo tom |
| KIT-09 | baixa | visual | `Blizzard/DamageMeter.lua:83`, `:285`; `Blizzard/WorldMap.lua:655-666` | A engrenagem do medidor é o atlas do jogo `questlog-icon-setting`, e a do registro de missões é o ícone do jogo dessaturado. A regra pede ícones pintados | Um glifo `cog` em `tools/make_ui_media.py` (`Theme/Media`), usado com `Kit.Glyph` nos dois | não (arte nova, reiniciar o jogo) | As duas engrenagens no visual dos outros glifos |
| KIT-10 | baixa | arquitetura | `Blizzard/CastBars.lua:250`; `Blizzard/TimerBars.lua:323` | Barra de lançamento, de golpe e de espelho esperam o fim do combate (`Kit.OutOfCombat`) sem serem protegidas. A regra (`Kit.MustWait`, CLAUDE.md) diz que só janela protegida espera: depois de um `/reload` em combate elas ficam no visual do jogo até o combate acabar | Vestir já (como Popups e GameMenu); só o que mexe em frame protegido espera | sim | `/reload` em combate: a barra de lançamento já vem no nosso visual |

## 3. Consistência visual (só o que destoa)

- **Mapa-múndi:**
  - os botões do título e a busca usam as cópias de KIT-03, com estados (desligado, mouse em cima) que o Kit não tem: nas outras janelas a busca desligada não fica cinza;
  - a engrenagem é a do jogo;
  - a dica do botão do registro usa branco literal.
- **Medidor de dano:**
  - a engrenagem é um atlas do jogo;
  - o trilho usa cor literal (KIT-08).
- **Opções do jogo:**
  - a barra ciano da categoria fica a 3 px de cima e de baixo, e a do `UI.SideNav` a 5 px (diferença pequena entre a nossa janela de opções e a do jogo);
  - o `Card` é local.
- **Rastreador de objetivos:**
  - o filete do cabeçalho é `rim` (forte), e o `Kit.ListHeader` usa `rimSoft`;
  - os objetivos usam cinza literal.
- **Barras de status, de espelho e de bônus:** o texto é cinza literal (0,9/0,92), não o token `text`.
- **Auras:** o encantamento de arma usa roxo literal, fora dos tokens.
- Dicas, menus, menu do jogo, diálogos, botões de ação, bolsas, micromenu, placas e quadros de grupo: nada destoa.

## 4. Ideias do EllesmereUI (só ideias, nada copiado)

1. **Menu de magias sem regiões nossas dentro dele.**
   - Onde: `EllesmereUIActionBars/EUI_ActionBars_Flyout.lua`, `OnBlizzardFlyoutShow` (`HookScript` `OnShow`).
   - O que faz: apaga as peças do `Background` (inclusive o `Background.BorderArt` do layout 12.2) e veste só os botões; nada é criado no `SpellFlyout`.
   - Valor: resolve KIT-01 sem mudar o visual.
   - Esforço: pequeno.
   - Como faríamos: o painel num irmão (`Kit.Body(flyout, nil, true)`) e `Kit.Fade` também no `BorderArt`, se ele existir.
2. **Placas "sujas" pintadas uma vez.**
   - Onde: `EllesmereUINameplates/EUI_Nameplates_Plate.lua`, `NameplateFrame:RefreshTargetTexts` e o flusher `ns._npTgtFlush`.
   - O que faz: marca a placa e um único frame, visível só enquanto há marcas, repinta no máximo a cada 0,2 s por placa.
   - Ele registra no mesmo arquivo que `UNIT_TARGET` não chega para toda unidade de placa neste cliente. O filete "luta com alguém do grupo" (`ThreatColor` lê `unit.."target"`) pode atrasar fora dos eventos de ameaça.
   - Valor: KIT-02.
   - Esforço: pequeno.
   - Como faríamos: um conjunto fraco mais `F:NextFrame`, recolorindo só quando o estado da lista de ameaça muda.
3. **Cor do objetivo pelo progresso.**
   - Onde: `EllesmereUIQuestTracker/EllesmereUIQuestTracker_Forever.lua` (`OBJ_STOPS`, cores de começo/meio/fim, som ao completar).
   - Valor: ler o progresso de longe.
   - Esforço: médio.
   - Como faríamos: no `DressModule` do `ObjectiveTracker.lua`, cada linha "3/8" pintada de `danger` → `warning` → `success` (tokens, nunca literais) e `T.Play("notice")` na missão completa.
4. **Eventos por placa.**
   - Onde: `EllesmereUINameplates/EUI_Nameplates_Plate.lua` (por volta da linha 990: `RegisterUnitEvent` de vida, nome e lista de ameaça por placa).
   - Valor: o nosso frame global recebe `UNIT_TARGET` de toda unidade do raide.
   - Esforço: médio.
   - Como faríamos: frente à ideia 2, só se o `/foui cpu` ainda mostrar custo depois do agrupamento.
