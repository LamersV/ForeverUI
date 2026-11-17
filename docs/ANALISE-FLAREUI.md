# Análise do FlareUI (6.10.1) e o que o ForeverUI pode aprender

17/11/2026. O FlareUI tem código MIT, mas a arte dele não pode ser reaproveitada. Ele foi lido em três frentes: interfaces, mapa e minimapa, infraestrutura e desempenho. As referências `arquivo:linha` são das versões lidas neste dia. Itens marcados com **(suposição)** não foram conferidos no jogo nem no código do cliente.

## Resumo

1. **O FlareUI não refaz as janelas da Blizzard.** Ele só recolore algumas, põe sobreposições em outras e deixa mover. Não há truque dele para vestir janelas em combate. O que vale copiar é o hábito de decidir **frame a frame** se é preciso esperar o combate acabar.
2. **O minimapa dele é o do jogo.** Ele usa máscara quadrada e tira o anel das áreas (`Modules/Minimap.lua:329-336`). As áreas de missão aparecem nativamente. Ele não faz nada contra os pontinhos antigos do minimapa.
3. **O núcleo do ForeverUI já é tão bom quanto o do FlareUI ou melhor.** Isso vale para o despacho de eventos, os timers agrupados por chave, a fila única de combate, o estado em tabelas fracas, uma textura fatiada por caixa e as opções criadas só quando abertas. O ponto fraco que apareceu foi o mover de janelas, já corrigido abaixo.

## Já aplicado nesta rodada

| O quê | Onde |
|---|---|
| O mover não toca mais nas janelas de sistema nem nos frames que o Modo de Edição posiciona: `EditModeManagerFrame`, `GameMenuFrame`, `SettingsPanel`, `HelpFrame`, `ChatConfigFrame`, `StaticPopup1`, `LootFrame` e qualquer frame com `.system`. É a mesma lista que o FlareUI usa neste cliente (`Modules/Tweaks.lua:48-52`). Movê-los pelo addon contamina o Modo de Edição (taint). Isso também evita que o registro automático por `ShowUIPanel`, feito hoje, pegue o `EditModeManagerFrame`. | `Hub/Mover/Mover.lua` (`EXCLUDED`) |
| Registro e teste das áreas de missão: `/foui map areas log` (últimos 80 eventos) e `/foui map areas test` (diz se o quadro do jogo guarda o desenho ou desenha ao vivo). | `Map/QuestAreas.lua`, `Map/OwnMinimap.lua` |

**Efeito para o jogador:** o menu do jogo, as opções, a ajuda, a configuração do chat e a janela de saque deixam de ser arrastáveis pelo nosso mover. A janela de saque continua móvel pelo Modo de Edição do jogo.

## 1. Áreas de missão no minimapa (o que falta decidir)

A correção certa depende de dois resultados no jogo: `/foui map areas test` e o `log` tirado quando as áreas sumirem.

**Caminho A: usar o minimapa do jogo nos zooms do próprio jogo** (é o que o FlareUI faz).
- Nosso minimapa só cobriria o do jogo além do zoom mais aberto (`MiniMap:IsZoomedOutMore()`, `Map/Minimap/Pins.lua:89`). Nos outros zooms as áreas seriam nativas, inclusive com o minimapa girando ou redondo, e com a dica do próprio jogo.
- Os pontinhos antigos que são tipos de rastreamento (correio, ferreiro, estalajadeiro…) já são desligados por `ApplyOwnTracking` (`Map/Minimap/Zoom.lua:270-329`). Basta estender isso a todos os tipos que redesenhamos.
- **Risco:** o que não é tipo de rastreamento continuaria aparecendo (**suposição**: "!" e "?" de quem dá missão, pontos de objetivo, membros do grupo). Antes de decidir, é preciso olhar em jogo com `C_Minimap.GetTrackingInfo`.
- **Precisaria junto:**
  - Recolocar a máscara quadrada sempre que o jogo a trocar. O FlareUI faz isso porque o skin do Forever devolve a máscara redonda quando `rotateMinimap` muda (`Minimap.lua:1120-1152`).
  - Quadrar também o `HybridMinimap` (`Minimap.lua:213-218`).

**Caminho B: manter o minimapa próprio e desenhar diferente.**
- Desenhar as áreas uma vez por zona, num tamanho fixo, e acompanhar o zoom com `SetScale` em vez de `SetSize` (hoje cada degrau de zoom redesenha tudo).
- **Suposição a testar:** no zoom mais próximo o quadro das áreas tem o tamanho da zona inteira em pixels (pode passar de 6000 px). Isso pode estar acima do que o `QuestPOIFrame` consegue desenhar. Se as áreas somem mais com o minimapa bem aproximado, a causa é essa.
- Se o teste mostrar que o quadro desenha ao vivo, o caminho B ainda exige manter os dados do jogo apontados para a zona enquanto o mapa-múndi estiver fechado.

**Nos dois casos:**
- Com o minimapa girando ou redondo, hoje as nossas áreas nunca aparecem (`OwnMinimap.lua`, `PlaceAreas`). Nesses modos, usar o minimapa do jogo resolve.
- **Custo por quadro:** o nosso `OnUpdate` do minimapa lê posição, direção, lugar fechado, subsolo, fantasma e rastreamento a cada quadro, e `Minimap/Pins.lua` lê a posição de novo. O FlareUI não faz trabalho por quadro no minimapa. Proposta: um laço só, que lê a posição uma vez e decide cobrir ou não por eventos (`ZONE_CHANGED_INDOORS`, `PLAYER_UNGHOST`, `MINIMAP_UPDATE_TRACKING`).

## 2. Janelas (skins da Blizzard)

| # | Proposta | Hoje no ForeverUI | No FlareUI | Ganho | Risco |
|---|---|---|---|---|---|
| 2.1 | Esperar o combate só para o que é protegido: texturas, transparência, fontes e ganchos aplicados na hora; só `SetPoint`/`SetSize` de frame protegido vão para `F:RunOutOfCombat` | 22 skins esperam o fim do combate inteiro (ex.: `Character.lua:659`, `SpellBook.lua:647`) | `InCombatLockdown() and frame:IsProtected()` por frame (`Tweaks.lua:68-70`, `Bags.lua:513`) | **/reload em combate não deixa mais as janelas no visual antigo** (o caso de hoje) | Médio: conferir em jogo que vestir regiões de um frame protegido em combate é permitido (**suposição**) |
| 2.2 | Um `Kit.Setup{frame, dress, hooks, layout}` no lugar das 22 cópias; os ganchos instalados já no carregamento | O gancho de `SpellBookItemMixin.OnLoad` só entra depois do combate (`SpellBook.lua:677`): feitiços criados durante a luta ficam sem visual | Ganchos no Init, só o trabalho adiado (`ActionBars.lua:1785`) | Menos bugs de cópia | Baixo |
| 2.3 | Listas com rolagem: vestir cada linha uma vez por `ScrollUtil.AddAcquiredFrameCallback` | `Kit.EachElement` (`Window.lua:1500`) percorre todas as linhas a cada passo de rolagem (20 usos) | `JunkDelete.lua:110` (prova que a API existe no cliente) | Rolagem bem mais leve | Baixo |
| 2.4 | Linhas de 1 px que sobrevivem à troca de escala (`PixelUtil` com mínimo de 1 px, reaplicado em `UI_SCALE_CHANGED`) | `Skin.Line` ajusta uma vez só (56 usos) | `Core.lua:172-200` | Linhas nítidas depois de mudar a escala da interface | Baixo |
| 2.5 | Dica: conferir `IsForbidden` antes de vestir | `Tooltips.lua:161-178` não confere | `SafeToTouch` (`Tooltips.lua:78-84`) | Evita erro em dicas proibidas | Nenhum |
| 2.6 | Fontes como família (`CreateFontFamily`, uma fonte por alfabeto) | `CreateFont` + um arquivo só (`Theme/Fonts.lua:22-46`) | `Core.lua:1203-1282` | Nomes em cirílico, coreano ou chinês deixam de aparecer como quadradinhos (**suposição**, não visto) | Baixo |
| 2.7 | Ceder a vez quando outro addon cuida do mesmo frame (`module.conflicts`) | Todos os skins ligados aplicam sem conferir (`Blizzard/Core.lua:107`) | Listas de addons de bolsa e de placas (`Bags.lua:30-57`, `Tweaks.lua:1440`) | Menos briga com outros addons | Baixo |
| 2.8 | Botões de item da bolsa: se forem protegidos em combate, criar todos antes e adiar o rearranjo | Criados sob demanda (`Hub/Bags/Item.lua:404`), rearranjo sem trava de combate | Criados antes, nunca em combate (`Bags.lua:156-175`) | ~~Evita "ação bloqueada" ao abrir a bolsa em combate~~ | **Descartado (17/11):** `/dump ForeverHubItem1:IsProtected()` em combate deu `false, false`. O `ContainerFrameItemButtonTemplate` deste cliente não é protegido, então criar e rearranjar botões em combate é permitido |

## 3. Mover de janelas (além do já aplicado)

- **Roda do mouse:** hoje fica ligada o tempo todo nas janelas registradas (`Mover.lua`, `EnableMouseWheel(true)`). Isso bloqueia o zoom da câmera sobre qualquer janela aberta. O FlareUI só liga a roda enquanto o Ctrl está apertado (`Tweaks.lua:255-275`).
- **Reposicionar sem brigar:** usar `SetPointBase`/`SetScaleBase` quando existirem e agrupar o reposicionamento num gancho de `UpdateUIPanelPositions` + `F:NextFrame`, em vez de reagir a cada `SetPoint` (`Tweaks.lua:102-108`). O resultado é menos reentrada com o ajuste de escala do jogo.
- **Interface de controle (gamepad):** desligar o mover nesse modo. O FlareUI desliga porque ali ele causava taint e travamentos (`Tweaks.lua:498-520`).

## 4. Desempenho e diagnóstico

| # | Proposta | Onde |
|---|---|---|
| 4.1 | `/foui taint`: ler com `issecurevariable` os campos de `EditModeManagerFrame`, `UIPanelWindows`, `PlayerSpellsFrame` e registrar `ADDON_ACTION_BLOCKED` (modelo: `TaintWatch.lua`) | novo |
| 4.2 | `/foui cpu start\|stop` com tempo por função (`debugprofilestop`), nos moldes de `Perf.lua`/`PerfTrace.lua` | `Core/Profiler.lua`, `Core/Core.lua` |
| 4.3 | `F:RegisterUnitEvent`. Hoje são globais: `UNIT_FLAGS` (`Hub/QuestGlow.lua:698`, dispara para cada placa e membro de raide), `UNIT_QUEST_LOG_CHANGED` (`Hub/Bags/Data.lua:675`) e `UNIT_LEVEL` (`Hub/ChatNames.lua:211`) | `Core/Core.lua` |
| 4.4 | O temporizador de alcance de 0,2 s roda a sessão inteira, mesmo sem alvo nem foco | `UnitFrames/Extras.lua:597` |
| 4.5 | Dados de treino montam tabelas das outras classes, que viram lixo no login (~75 KB) | `Blizzard/Training/Core.lua:35`, `Data/*.lua`, `tools/convert_whatstraining.py` |
| 4.6 | Os tratadores de `ADDON_LOADED` do próprio addon ficam registrados a sessão toda | `Core/Data.lua:106`, `Core/Character.lua:201`, `Hub/Core.lua:156`, `Map/Core.lua:146`, `Groups/Core.lua:59` |
| 4.7 | Medir primeiro: os 558 KB de `Map/Data/QuestGivers.lua` podem ocupar memória mesmo sem uso (**suposição**) | `Map/Data/` |

Correção ao relatório de interfaces: ele sugeria um registro salvo de erros. **Já existe.** O módulo de erros grava `errorLog` nos SavedVariables, foi de lá que saíram os erros lidos hoje.

## O que o ForeverUI já faz melhor (manter)

- Estado em tabelas fracas. O FlareUI grava campos `FlareUI_*` nos frames da Blizzard.
- Uma textura fatiada por caixa, contra 95 usos de `BackdropTemplate` no FlareUI.
- Timers agrupados por chave e uma fila única de combate.
- Varredura das bolsas agrupada com marcadores de sujeira.
- Métodos `*Base` já usados nos frames do Modo de Edição (`UnitFrames/Core.lua:277, 350`).
- O rastreador de missões é reskin só com `hooksecurefunc`. O FlareUI substitui o rastreador inteiro e precisa "estacionar" o da Blizzard com escala 0,001 para não contaminar.
