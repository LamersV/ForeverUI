# Revisão 05: quadros de unidade, procurar grupo e bestiário (UGB)

Revisão de 16/12/2026, feita na versão `HEAD` (`660ba2e`). Só leitura: nada foi alterado no repositório.

## 1. Resumo

- **Quadros de unidade:** a parte mais sólida da seção.
  - O combate está bem tratado: nada seguro muda em luta (`UF.Protected`), os quadros do jogo ficam estacionados sem gravar campos neles, e o `/reload` em combate espera a luta acabar.
  - Os valores secretos vão direto para os widgets.
  - Os riscos estão no **alcance**: o `UnitInRange` deste cliente é sempre secreto (`SecretReturns = true`, `unitdocumentation.lua:1700-1703`). O esmaecer dos quadros de grupo nunca funciona, e o do alvo/foco compara um secreto com `nil`.
  - O custo por evento é alto em dois pontos: o `UNIT_AURA` reconstrói tudo a cada evento, e o `UNIT_HEALTH`/`UNIT_POWER_FREQUENT` recalculam a cor a cada tique.
- **Procurar grupo:** **não existe parse de mensagens do chat.** A parte usa só a lista do jogo (`C_LFGList`) mais o registro de sussurros (`CHAT_MSG_WHISPER`, só em memória, até 200 entradas).
  - O risco são as tabelas inteiras do `C_LFGList`, que vêm secretas no "chat lockdown" e são indexadas sem guarda.
  - A janela foge do padrão das janelas novas: guarda a posição num formato próprio, usa ícones do jogo e um trilho de navegação à esquerda.
- **Bestiário:** a janela segue o padrão (`UI.Window`, medalhão, marcadores à direita, `UI.List`). O maior risco da seção está aqui: `ForeverUIDB.bestiaryNpcs` cresce sem limite. Hoje são 891 NPCs e 236 KB, a **metade** dos 462 KB do arquivo salvo.

## 2. Achados

| ID | Grav. | Tipo | Onde | Problema (verificado) | Correção | Aplicar já? | Testar no jogo |
|---|---|---|---|---|---|---|---|
| UGB-01 | bug (PLAUSÍVEL) | bug | `UnitFrames/Extras.lua:465` (chamadas em 488 e 508) | `Fade(f, inRange, secret)` faz `if secret ~= nil` justamente com o valor secreto. Chega ali o `UnitInRange` (sempre secreto) quando o alvo ou o foco é do grupo, e o `C_Spell.IsSpellInRange` secreto em instância. Pela regra do próprio projeto (`Core/Core.lua:42-43`, `Bestiary/PlayerGear.lua:374`: "nem com nil"), isso é erro, e o ticker roda a cada 0,2 s. R6-13 e R8-07 ainda estão ⬜ | Separar em dois caminhos: `Fade(f, inRange)` para o legível e `FadeSecret(f, value)` só com `pcall(f.SetAlphaFromBoolean, ...)`, sem comparar. As duas chamadas passam a usar `FadeSecret` | sim | Alcance ligado, alvo num membro do grupo, afastar mais de 40 m: o quadro esmaece e o BugSack fica vazio. Repetir com um inimigo numa masmorra |
| UGB-02 | bug | bug | `UnitFrames/Party.lua:299-303` (e o `OnUpdate` em 365-370 e 402) | `far = canaccess(checked) and canaccess(inRange) and ...` sempre dá falso, porque os dois retornos são sempre secretos. O cabeçalho promete "a member out of range is faded", mas isso nunca acontece | `pcall(f.SetAlphaFromBoolean, f, UnitInRange(unit), 1, FAR_ALPHA)`, acionado por `RegisterUnitEvent("UNIT_IN_RANGE_UPDATE", unit)` (o evento existe: `unitdocumentation.lua:4331`) e no `UpdateAll`. Tirar o `OnUpdate` permanente | sim | Grupo, um membro longe: o quadro dele fica translúcido; ao voltar, fica opaco |
| UGB-03 | alta | desempenho | `UnitFrames/Auras.lua:387-395` (e `SortAuras` em 339-355) | Cada `UNIT_AURA` do alvo ou do foco roda `SortAuras` e depois `UpdateAllAuras`, que reconstrói o contêiner inteiro, mesmo com a assinatura igual. O `SortAuras` lê as duas listas (uma tabela por aura, `sort`, `concat`, `{"HELPFUL","HARMFUL"}` novo). Na masmorra, `ReadMine` desiste cedo, mas a reconstrução continua a cada evento, e o próprio contêiner já segue o `UNIT_AURA` | `SortAuras` devolve se trocou algum filtro, e só nesse caso roda o `UpdateAllAuras`. Com um `updateInfo` legível (`SecretWhenAurasRestricted`) que traga só `updatedAuraInstanceIDs`, pular o `SortAuras` | sim | Chefe com muitas penalidades: `/foui cpu` mostra menos tempo; uma penalidade sua recém-lançada continua no tamanho "seus" |
| UGB-04 | média | desempenho | `UnitFrames/Elements.lua:296-320` e `351-372`, `Core.lua:663-671`, `UF.Opt` em `Core.lua:348-361` | Cada tique de `UNIT_HEALTH` ou `UNIT_POWER_FREQUENT` recalcula a cor (`UnitIsPlayer`, `UnitIsConnected`, `UnitClass` com `C_ClassColor`, ou `UnitIsTapDenied` com `UnitSelectionType` e `UnitReaction`). Também roda `IsDead` 2× (no `OnEvent` e no `UpdateHealth`), `IsOffline` 2×, 3 `pcall` da cura prevista e cerca de 6 `string.find` em `UF.Opt` (`"^party%d"`, `"^boss%d"` a cada leitura). A cor só muda com `UNIT_FACTION`, `FLAGS`, `CONNECTION`, `DISPLAYPOWER` ou unidade nova | Guardar a cor em `f` (calculada no `UpdateAll` e nesses eventos), deixar no tique só valores e textos, passar `dead` do `OnEvent` para o `UpdateHealth`, e resolver a chave de opção uma vez (`f.fuiOptKey`) | não (refatoração média do laço quente) | Cores de classe, reação, cinza de tapped e offline continuam certas ao trocar de alvo e quando o PvP liga |
| UGB-05 | alta | dados | `Bestiary/Core.lua:420-451` e `499-502` (tabela em 223) | `bestiaryNpcs` não tem limite. Entra todo NPC não amistoso visto pela placa de nome, pelo mouse ou como alvo. Medido no arquivo do usuário: 891 NPCs ocupam 236 KB (cerca de 265 B cada), metade do `ForeverUIDB` (462 KB), que é lido em todo login e gravado em todo `/reload`. Cada entrada guarda `cl` (a classe do NPC, quase sempre `"WARRIOR"`), o tipo como texto localizado e um `last`. Inclui 31 bichos e totens | Limitar (por exemplo, 3000 pelo `last`, poupando elites e raros), não guardar bicho, totem e "trivial", guardar a chave do tipo (`ns.TypeKey`) e `cl` só quando ajudar. Opcional: SavedVariables próprio (mexe no TOC) | não (decisão do usuário) | Tamanho do arquivo depois de um login; busca, filtro de tipo e "Visto N×" continuam |
| UGB-06 | média | desempenho | `Bestiary/Core.lua:420-451` (evento em 501) | `NAME_PLATE_UNIT_ADDED` roda o `Record` completo (cerca de 12 chamadas de API) mesmo para um GUID já registrado na sessão, sempre ligado, inclusive com a janela fechada. O `seenGUIDs` cresce a sessão inteira | Na placa de nome com `seenGUIDs[guid]`, sair logo depois de `UnitGUID` (só `last`/`z` mudariam) | sim | NPC novo ainda entra; "Visto N×" sobe uma vez por aparição |
| UGB-07 | média | desempenho | `Bestiary/Window.lua:1042-1046`, `1052-1068`, `774-830` | Com a janela aberta num NPC ao vivo, qualquer evento de unidade dele (em luta, vários `UNIT_HEALTH` por segundo) refaz a visão geral inteira uma vez por quadro: ficha, auras (até 80 `pcall` com tabela nova), conjuração e o empilhamento. Os eventos também ficam registrados sem filtro de unidade | Separar por evento: vida e poder → `RefreshHealth`; `UNIT_AURA` → `RefreshAuras` e reempilhar; conjuração → `RefreshCast`; ameaça → a célula. Registrar com `F:RegisterUnitEvent(..., current.unit)` e trocar quando `current.unit` mudar | sim | Lutar com a janela aberta: vida, auras e conjuração atualizam; `/foui cpu` cai |
| UGB-08 | média (PLAUSÍVEL) | bug | `Groups/Data.lua:451-453`, `464-466`, `484-487`, `597-613`; `Groups/UI/List.lua:180-191` e `227-230` | `GetSearchResultInfo`, `GetSearchResultPlayerInfo` e `GetSearchResultLeaderInfo` são `SecretInChatMessagingLockdown` (`lfglistinfodocumentation.lua:394-432`), mas as tabelas inteiras são indexadas sem `canaccesstable` ou `IsSecret`. Só `counts` tem a guarda (`List.lua:226`). No bloqueio, `info.age` ou `member.classFilename` quebram a montagem da lista | Um `ReadableTable(t)` local (`IsSecret` mais `canaccesstable`, como em `List.lua:226`) aplicado uma vez por resultado. Ilegível vai para o balde `unknown` (linha só com o nome, via `SetText`) | sim | Numa masmorra, abrir a janela e buscar: sem erro |
| UGB-09 | média | reuso | `Groups/UI/Window.lua:44-76`, `130-135`, `162-163` | A posição fica num formato próprio (deslocamento do centro em `ns.db.window`), com `Place` em todo `OnShow` e `FrameUtil.UpdateScaleForFit`, que muda a escala da janela. A arquitetura proíbe "formato próprio": o `UI.Window` já faz isso com `store`/`key` (`F.SavePoint`) | `UI.Window{store = ns.db, key = "window", resizable = true, ...}`, migrar `x`/`y` uma vez e tirar `SaveGeometry`/`Place` | não (migra dados salvos) | Mover e redimensionar, depois `/reload`: mesmo lugar e tamanho |
| UGB-10 | média | visual | `Groups/UI/Window.lua:25-29` e `93-101`; `List.lua:28-30`; `WhisperLog.lua:144`; `Filters.lua:456-458` | Ícones do jogo na nossa interface: os `INV_SideTab_*` do trilho, os atlas `friends-icon-tab-*` (guilda e amigo), `transmog-icon-chat` (pedir para entrar) e `OptionsIcon-Brown` (engrenagem dessaturada) | Ícones pintados, com prompts em `temp/prompts/icons/NN-*.md` (criar listagem, procurar, quem, guilda, amigo, sussurrar) e o `Skin.Glyph` do tema para a engrenagem | não (arte) | Conferência visual |
| UGB-11 | baixa | visual | `Groups/Core.lua:74-76`; `Groups/UI/Filters.lua:678-681` | `ns.PlayClick` toca `PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)`, fora de `T.Play`, em todas as ações das linhas. O contador de sussurros não lidos fica dourado: é estado, então seria ciano | `T.Play("click")` e `T.RGBA("accent")` no contador | sim | Clicar em Convidar ou Pedir: o som igual ao das outras janelas; o contador em ciano |
| UGB-12 | baixa | desempenho | `UnitFrames/Extras.lua:571-582` | O ticker de alcance roda 5×/s com alvo ou foco mesmo com "Apagar fora de alcance" desligado nos dois | `Watch()` também confere `UF.Opt("target"/"focus", "rangeFade")` e roda de novo no `apply` da opção | sim | Opção desligada: `/foui cpu rec` não lista o alcance |
| UGB-13 | baixa | arquitetura | `Groups/UI/Filters.lua:482-484` e `726` | Depois da primeira abertura, `GROUP_ROSTER_UPDATE`, `PARTY_LEADER_CHANGED` e `PLAYER_ROLES_ASSIGNED` continuam com a janela fechada. A mensagem "Availability" também roda `SelectDefaultCategory`, que chama `Categories()` 2× e um `GetActivityInfoTable` por atividade | Só com `panel:IsVisible()`, com um "stale" e a atualização no `OnShow` (o `OnShow` já refaz a categoria) | sim | Entrar e sair de grupo com a janela fechada, abrir: o "Verificar funções" está certo |
| UGB-14 | baixa | reuso / legibilidade | `Bestiary/Core.lua:256-266` (usos em `Window.lua:923`, `959`, `1217`); `Bestiary/Window.lua:5` | `ns.Fold` é cópia local, com tabela menor que a do `F.Fold` (falta ü, Â, Ã, Õ, Ê, Ô); a arquitetura pede migrar. O cabeçalho ainda cita a página "Weaknesses", que saiu em 24/11 | `ns.Fold = F.Fold` e corrigir o comentário | sim | Buscar "pantano" e achar "Pântano" |
| UGB-15 | baixa | legibilidade | `Bestiary/Core.lua:317-323` × `UnitFrames/Elements.lua:187-202` | O bestiário chama a reação 3 (inamistoso) de "Hostil" (vermelho), e o quadro de unidade pinta a mesma criatura de amarelo (decisão documentada: ela não ataca à vista) | `ns.Reaction` segue a regra do `UF.ReactionColor` (`UnitSelectionType` e `<= 2` hostil) | sim | Uma criatura inamistosa: mesma cor no quadro e na etiqueta |
| UGB-16 | baixa | reuso | `Bestiary/Window.lua:1093-1126` (igual em `Guild/Window.lua:1052`, `Friends/Window.lua:816`, `Mailbox/Window.lua:86`, `Vendor/Window.lua:85`) | A coluna de marcadores da borda direita é montada à mão em cada janela própria, com as mesmas cerca de 30 linhas (`SIDE_TAB_*`, `Kit.SideTabBox`, `PaintTabBox`, `T.Play("tab")`) | Uma receita `Kit.OwnSideTabs(frame, specs, onSelect)` em `Blizzard/Window.lua` | não (mexe em 6 janelas) | As abas de todas as janelas iguais |

## 3. Consistência visual (só o que destoa)

- **Quadros de unidade:**
  - Tamanhos de fonte literais: 10 na barra de lançamento (`CastBar.lua:97`, `104`) e os de `UF.SIZES`. As cores próprias são uma decisão documentada.
  - A mana do druida repete a cor de `MANA` à mão (`Extras.lua:200` × `Elements.lua:59`).
  - A página de opções usa o ícone do jogo `INV_Misc_Head_Human_01` (`Settings.lua:149`), enquanto as páginas das janelas novas usam o pintado.
- **Quadros de grupo:** no padrão. O filete fica ciano no seu alvo (estado) e vermelho com aggro.
- **Janela Procurar grupo:**
  - A navegação é um trilho à esquerda (`UI.SideNav`) com ícones do jogo; as janelas de 13/12 usam marcadores na borda direita.
  - O spinner é o `LoadingSpinnerTemplate` do jogo, com "Buscando..." em fonte `Title`; as outras janelas avisam o carregamento em `Small`/`Note`.
  - Espaços fora dos múltiplos de 4: `SECTION_GAP = 10` (`Filters.lua:26`), `sm/2 + 2 = 6` (`Window.lua:141`) e 6 entre os menus (`Filters.lua:444`, `453`). `ROW = 26` repete `T.size.row`.
  - O som do jogo e o contador dourado estão em UGB-11.
- **Aba Sussurros:** os ícones de guilda e amigo são atlas do jogo (`WhisperLog.lua:144`).
- **Inspecionar/Bestiário:**
  - É a única janela com controles na barra de título ("Seguir o alvo" e a etiqueta "Ao vivo").
  - Constantes fora dos múltiplos de 4: `SCROLL_GAP 6`, `CONTROL 22`, `TAG_H 18` e o `+ 2` entre as auras (`Window.lua:679`).
  - O ponto de interrogação do jogo para ícone escondido é aceitável: ícones de aura e de magia são do jogo.
- **Gaveta Equipamento** (`PlayerGear.lua:299-304`): o título é montado à mão (`Label` "Title" mais um filete). Não existe receita de gaveta no sistema, e o `Map/FlightList.lua` tem a sua: candidata a `UI.Drawer`.

## 4. Ideias do EllesmereUI (só ideias, sem código)

1. **Alcance do grupo por evento e à prova de segredo.**
   - Onde: `EUI_RaidFrames_Events.lua` (ramo `UNIT_IN_RANGE_UPDATE`, cerca da linha 501), `EUI_RaidFrames_Visibility.lua` (`UpdateButtonRange`, `ApplyRangeAlphaSecret`) e `EUI_RaidFrames_PetFrames.lua` (`PF.ApplyRange`: o primeiro retorno do `UnitInRange` vai direto para `SetAlphaFromBoolean`).
   - Valor: conserta UGB-02 e tira o `OnUpdate`.
   - Esforço: pequeno, em `Party.lua`.
2. **Ícone de função que funciona com identidade secreta.**
   - Onde: o `EUI_RaidFrames_Update.lua` usa o `UnitFrameUtil.GetUnitRoleIconDisplayInfo` do cliente (`blizzard_unitframe/shared/unitframeutil.lua:484-487`), com textura própria e `SetAlphaFromBoolean`.
   - Valor: hoje `Party.lua:194-202` esconde a função quando `UnitGroupRolesAssigned` vem secreto.
   - Como faríamos: os nossos `role_*` de `Media/GroupFinder` no `textureMap`.
   - Esforço: pequeno.
3. **Eventos por elemento.**
   - Onde: a tabela elemento → eventos no topo de `EUI_UnitFrames_Engine.lua`, em que a vida escuta `UNIT_HEALTH`, `MAXHEALTH`, `CONNECTION` e `FACTION` e cada elemento se atualiza sozinho.
   - Valor: a base para UGB-04 (cor só nos eventos de cor, valores no tique).
   - Esforço: médio.
4. **Medidor de ameaça do grupo.**
   - Onde: `EllesmereUIForeverEssentials_ThreatMeter.lua` com `_ThreatData.lua`.
   - O que é: uma barra por membro no alvo ou no foco, em ordem, com uma linha de "puxa aggro" e um som de aviso.
   - Valor: hoje só mostramos o seu % (`Extras.lua`, `UF.UpdateThreatBadge`).
   - Como faríamos: uma caixa do HUD (`F.HUD`) com `Bars.Track`/`RoundFill` e `UnitDetailedThreatSituation(membro, alvo)`, que pode vir secreto e então passa como está para `SetValue`.
   - Esforço: grande.
5. **Atualizações de resultado juntadas num quadro.**
   - Onde: `EUI_GroupFinder_Forever.lua`, com a tabela `dirty` e o frame `flusher`: um redesenho por quadro, e um id secreto nunca vira chave.
   - Valor: o nosso `List.lua:432-437` faz um `ForEachFrame` por `LFG_LIST_SEARCH_RESULT_UPDATED` (uma vez por resultado depois de cada busca).
   - Esforço: pequeno.

**Já temos:** a zona do jogador solo (`_LFGZones.lua` ↔ `List.lua:141-159`) e o filtro de idiomas (`_LFGLanguages.lua` ↔ `Data.lua:164-198`). A lição útil do `_LFGZones.lua` é a checagem da tabela inteira (`issecretvalue` mais `canaccesstable`), que é a correção de UGB-08.
