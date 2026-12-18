# R65, agente C: motor único do minimapa (MINI-04), marcador do destino no mundo, arte do mapa (MINI-11, MINI-07)

Não testado no jogo. Verificação: `tools\bin\luacheck.exe . -q` deu 0 nos meus arquivos (`Map` inteiro: 0/0). Os 2
avisos que sobram são de `Widgets/Input.lua:163` (`strlenutf8`), de outro agente. `python -I tools/check_strings.py`:
1677 chaves, 0 "defined twice".

## 1. MINI-04: um motor só por quadro, parado em instância

**O que já estava feito (R64):** a reordenação em `UpdatePins` e o `rotating` da bússola guardado no `CVAR_UPDATE`.
Faltava o motor único.

**`Map/Minimap/Core.lua:214-316`: `ns.Engine`, seção nova.**
- `Engine.Read(fresh)` (:236) lê uma vez por quadro (cache por `GetTime()`): `UnitPosition`, `GetPlayerFacing`,
  `Minimap:GetZoom()` e `IsIndoors`. Tudo passa por `issecret`: o que não serve vira `nil`. Chamadas forçadas (zoom
  que acabou de mudar) pedem `fresh`.
- `Engine:Add(chave, step, frame)` (:286) e `Engine:Want(chave, on)` (:296).
  - Uma parte roda se for pedida (`Want`) e se o frame dela estiver visível. O motor só olha esse frame com
    `HookScript` `OnShow`/`OnHide`, nos nossos frames.
  - O frame do motor só aparece com alguma parte rodando. Um `OnUpdate` chama as partes na ordem.
- **Parado em instância** (:309, `CheckInstance`): roda no `PLAYER_ENTERING_WORLD` e no `ZONE_CHANGED_NEW_AREA`, com
  `IsInInstance`. Parado, cada parte que estava rodando recebe uma vez uma leitura vazia (`PAUSED`) e sai de cena:
  - o minimapa próprio devolve o do jogo (`why = "instance"` no log);
  - os pinos se escondem;
  - a seta mostra a do jogo;
  - as letras da bússola girando se escondem;
  - o marcador no mundo se esconde.
- **Quem usa o motor:**
  - `Map/Minimap/Pins.lua`:
    - `UpdatePins(force, now)` (:268) usa a leitura do motor e não chama mais `UnitPosition` nem `GetPlayerFacing`;
    - o frame `updater` saiu: agora é `Engine:Add("pins", …, pinLayer)` (:581);
    - `Want("pins", candidatos > 0)` (:555).
  - `Map/OwnMinimap.lua`:
    - o `OnUpdate` virou `Step(now)` (:532), com `Engine:Add("ownMinimap", Step, view)` (:663);
    - o `Diameter` (que pergunta `GetViewRadius` ao jogo) só é calculado quando algo mudou. O teste agora compara
      zoom e `extraOut`, não o diâmetro: antes, `Diameter` rodava em todo quadro, mesmo parado.
  - `Map/Arrow.lua`:
    - `Update(now)` (:47) é parte do motor (:82);
    - um `CVAR_UPDATE` próprio (:85, adiado com `ns:Defer` para depois do handler do `Pins.lua`) cobre a troca de
      "girar minimapa" com o motor parado.
  - Bússola (`Core.lua:416`, `:460`): o frame `turner` com `OnUpdate` saiu. Agora é a parte "compass", pedida só com
    "girar minimapa" ligado.

**Decisão: seta do personagem em instância.** Com o minimapa **sem** girar, a seta pintada dá lugar à do jogo dentro
de instâncias, que o próprio jogo gira (é o que já acontecia quando a direção vinha secreta). Com o minimapa girando,
a nossa fica (aponta sempre para cima, sem custo). Alternativa descartada: um modo "só direção" do motor em
instância. Ele leria `GetPlayerFacing` a cada quadro, e o pedido era o motor parado.

## 2. Marcador do destino no mundo (`Map/WorldMarker.lua`, arquivo novo)

**Pesquisa** (antes de construir):
- `C_Navigation` existe neste cliente. Confirmado em
  `temp/jogo/codigo/addons/blizzard_apidocumentationgenerated/ingamenavigationdocumentation.lua`: `GetFrame`,
  `GetTargetState` (Invalid/Occluded/InRange/Disabled), `HasValidScreenPosition`, `WasClampedToScreen`,
  `GetDistance` e os eventos `NAVIGATION_FRAME_CREATED`, `NAVIGATION_FRAME_DESTROYED` e
  `NAVIGATION_DESTINATION_REACHED`.
- Extraí o `Blizzard_QuestNavigation` do CASC (`interface/addons/blizzard_questnavigation/supertrackedframe.lua`/`.xml`,
  ids 3307187/3307188, só no scratchpad).
  - O `SuperTrackedFrame` do jogo se ancora em `C_Navigation.GetFrame()`.
  - A opacidade dele sai de `GetTargetState`: Invalid dá 0.
  - Com o alvo fora da vista, ele vai para uma elipse e mostra uma seta.
  - Ao chegar, `UserWaypoint` limpa o acompanhamento (`C_SuperTrack.ClearAllSuperTracked`) com a mensagem do jogo.
- Conclusão: o cliente posiciona um quadro no mundo para o alvo acompanhado, e o caminho decidido valeu. A revisão
  (EllesmereUI) diz que no Forever o estado é Invalid, o que deixa o marcador do jogo invisível. **Não conferimos
  isso**: por isso existe o `/foui map destino`.

**Como ficou:**
- O destino continua sendo o waypoint do usuário do jogo (`Waypoint.lua`). O nosso marcador segue o quadro do jogo:
  - ancorado em `CENTER` dele quando está à vista;
  - fora da vista (`WasClampedToScreen`, ou o centro fora da tela), vai para a borda da tela na direção do lugar, com a
    seta pintada girada.
- Visual: o anel ciano do destino (`ns.RING`, descolorido e pintado de `accent`, o mesmo dos mapas), o glifo `dot`, o
  nome (`T.font.Heading`) e a distância (`T.font.Number`). Sem mouse: os cliques chegam ao mundo. Estrato `BACKGROUND`,
  como o do jogo.
- Estados:
  - longe: anel, nome e distância;
  - perto (≤ 40 jd): um anel se expande para fora, repetido por `OnFinished`, e a distância fica em `accent`;
  - chegou (≤ 8 jd, ou o `NAVIGATION_DESTINATION_REACHED`): glifo `check` em `success` e "Chegou" por 3 s, depois
    some. Se o jogo limpar o acompanhamento, o marcador fica congelado onde estava até sumir. Volta a aparecer a 25 jd;
  - fora da tela: na borda, com a seta, só a distância.
- A distância é calculada por nós (posição do motor e posição do waypoint no mundo), em jardas ("%d m" em ptBR).
- O marcador do jogo:
  - enquanto o nosso aparece, ele vai para um frame escondido nosso (`SetParent`): sem gravar campo, sem
    `Show`/`Hide` nele e sem gancho;
  - volta para `UIParent` quando o nosso some ou quando o alvo é uma missão (aí o do jogo fica como o jogo quer).
- Só no mundo aberto: com o motor parado (instância), nada aparece.
- Roda como parte do motor só enquanto há um destino acompanhado.
- Opção `worldMarker`: padrão ligado, em Opções > Mapa > Informações (`Map/Settings.lua:111`). O padrão está em
  `Map/Core.lua:148`.
- Diagnóstico `/foui map destino` (`Map/Core.lua:604`, `WorldMarker:Report`): mostra o quadro, o estado,
  `HasValidScreenPosition`, `WasClampedToScreen`, `GetDistance`, o centro, o acompanhamento e se o do jogo está de lado.

**`Map/Waypoint.lua`:**
- `SetWaypoint`/`ToggleWaypoint` aceitam um `name` opcional (:27, :70).
- `ns:WaypointName()` (:79) devolve esse nome ou o nome do mapa.
- `ns:WaypointWorld()` (:89) devolve a posição no mundo, calculada uma vez por waypoint. O `OwnMinimap` passou a usá-la
  (:316) no lugar da conta dele.
- O clique num pino do minimapa passa `entry.name` quando existe (`Minimap/Pins.lua:203`).

## 3. Arte do mapa

- **MINI-11:** a seta da missão na borda do minimapa próprio virou `Map/Media/Pins/edge_arrow.tga`, provisória
  (`OwnMinimap.lua:39`, `:631`), descolorida e pintada de `title`.
  - O fundo preto literal virou `T.RGBA("track")` (:608), quase preto e opaco.
  - A mesma seta, em `accent`, é a do marcador do mundo fora da tela.
  - Desenho: `tools/make_tool_icons.py edge_arrow`, uma ponta de flecha clara com duas faces e entalhe, apontando
    para cima. O script ganhou pasta por ícone; os do Hub seguem em `Hub/Media`.
  - Prompt definitivo: `temp/prompts/icons/84-edge-arrow.md`.
- **MINI-07** (`DungeonMap.lua`): a caveira do jogo virou a caveira pintada dos marcadores (`Map/Media/Markers/skull`,
  :57). A interrogação do jogo (ícone de item desconhecido) virou `Markers/question` (:261), inteira, sem o corte de
  ícone de item (:414, :978). Os dois são arte definitiva (folha 42-ui-c): não precisaram de prompt.

## Roteiro de teste no jogo

| ID | Onde | O que fazer e o que esperar | ✅/❌ |
|---|---|---|---|
| R65-C-01 | Minimapa, mundo aberto | Andar, girar e dar zoom (roda e além do zoom máximo): o minimapa próprio, os pinos e a seta acompanham sem tremer | ⬜ |
| R65-C-02 | Minimapa, "girar minimapa" ligado | As letras N/L/S/O giram com o personagem; desligar volta as letras ao lugar fixo | ⬜ |
| R65-C-03 | Entrar numa masmorra | O minimapa do jogo aparece, sem os nossos pinos; sem "girar", a seta é a do jogo; nenhum erro | ⬜ |
| R65-C-04 | Masmorra com "girar minimapa" ligado | As letras da bússola somem dentro da instância e voltam ao sair | ⬜ |
| R65-C-05 | Sair da masmorra | O minimapa próprio, os pinos e a seta pintada voltam sozinhos | ⬜ |
| R65-C-06 | `/foui cpu` parado na cidade | O custo do Map por quadro é menor que antes (um `OnUpdate` só no lugar de 3 ou 4) | ⬜ |
| R65-C-07 | `/way 45 50` numa zona aberta | Anel ciano no mundo sobre o lugar, com o nome da zona e "N m" embaixo; os cliques no mundo passam por ele | ⬜ |
| R65-C-08 | Destino marcado, girar a câmera de costas | O anel vai para a borda da tela com a seta ciano apontando para o lugar; só a distância aparece | ⬜ |
| R65-C-09 | Andar até o destino | A 40 m o anel pulsa e a distância fica ciano; a 8 m vira ✓ "Chegou" e some depois de uns 3 s | ⬜ |
| R65-C-10 | Depois de chegar | Afastar-se mais de 25 m faz o marcador voltar (se o destino ainda estiver acompanhado) | ⬜ |
| R65-C-11 | Opções > Mapa > Informações | Desligar "Destino no mundo": o anel some na hora; religar: volta | ⬜ |
| R65-C-12 | `/foui map destino` com um destino | Duas linhas no chat (quadro do jogo, estado, na tela, preso na borda, distância...): **colar o resultado** se o anel não aparecer | ⬜ |
| R65-C-13 | Destino marcado e entrar numa masmorra | Nada no mundo dentro dela; ao sair, o anel volta | ⬜ |
| R65-C-14 | Minimapa próprio, missão acompanhada fora da vista | A seta na borda é a nova (amarela, pintada) e aponta certo | ⬜ |
| R65-C-15 | Mapa da masmorra (abrir o mapa numa masmorra) | Os pinos dos chefes mostram a caveira pintada; um item de missão sem ícone mostra a "?" pintada, inteira | ⬜ |

## Arquivos novos (pedem **reiniciar o jogo**) e TOC

- `Map/WorldMarker.lua`: no TOC depois de `Map\OwnMinimap.lua` (precisa vir depois de `Map\Minimap\Core.lua`, que
  define `ns.Engine`).
- `Map/Media/Pins/edge_arrow.tga` (desenhada por script).
- `temp/prompts/icons/84-edge-arrow.md` (fora do addon).

## APIs e fatos do cliente

- Confirmadas na documentação do cliente: `C_Navigation.GetFrame`, `GetTargetState`, `HasValidScreenPosition`,
  `WasClampedToScreen`, `GetDistance` e os eventos `NAVIGATION_FRAME_CREATED`, `NAVIGATION_FRAME_DESTROYED` e
  `NAVIGATION_DESTINATION_REACHED`.
- `Blizzard_QuestNavigation` (`SuperTrackedFrame`) está no CASC do `wowf`.
- `.luacheckrc`: entraram `C_Navigation` e `SuperTrackedFrame`.
- **Não confirmado** (a conferir no R65-C-12):
  - se o quadro fica no lugar certo neste cliente;
  - se `HasValidScreenPosition` dá verdadeiro com o estado Invalid;
  - se o evento de chegada vem.
- **Risco principal:** se `HasValidScreenPosition` vier sempre falso no Forever, o anel nunca aparece. O conserto é uma
  linha em `WorldMarker.lua` (`Step`: ignorar esse teste). A saída do `/foui map destino` diz qual é o caso.

## Fora do escopo, pendências e riscos

- **Pedido fora do meu escopo** (`tools/import_icon_sheets.py`): ao importar a folha 84, acrescentar
  `EDGE_ARROW = ["Media/Pins/edge_arrow"] + [None] * 3` e `("arte/icones/84-edge-arrow.png", 2, 2, EDGE_ARROW),` em
  `SHEETS`. Está no próprio prompt.
- **Nome do destino:** o `/way` e os pinos do mapa-múndi (`Map/Pins.lua`, de outro agente) não passam nome; aparece o
  nome do mapa.
  - Sugestão para `Map/Pins.lua:188`: `ns:ToggleWaypoint(mapID, x, y, nome)` com o nome da entrada.
  - No `/way` (`Map/Core.lua`, `Way`), o texto depois das coordenadas poderia virar o nome.
- **`L.HELP`** (`Map/Locale.lua:5`/`:306`) não cita `destino` entre os diagnósticos. Não mexi: é uma string longa
  compartilhada.
- O marcador só segue o **waypoint**. Uma missão acompanhada também tem quadro do jogo, e seguir esse quadro seria
  barato. Não foi pedido.
- **MINI-07, o resto:** o realce de linha, o cabeçalho recolhível e os botões "<"/">" do mapa da masmorra não foram
  tocados (o pedido eram os ícones).
- A máscara redonda do minimapa próprio redondo ainda é textura do jogo (`TempPortraitAlphaMask`, `OwnMinimap.lua`).
  Ficou fora do MINI-11.

## Maquetes desatualizadas (`docs/interfaces/`)

- `minimapa.html:95` e `:135`: a seta da borda ainda é `img/game/minimap-questarrow.png`. Agora é a
  `Map/Media/Pins/edge_arrow` amarela.
- `masmorra.html:438-440`: os pinos de chefe usam `img/game/ui-targetingframe-skull.png`. Agora é
  `Map/Media/Markers/skull` (já existe em `img/Map/Media/Markers/skull.png`).
- `navegacao.html`: falta o marcador no mundo (anel, nome, distância, borda com seta, "Chegou").
- `opcoes.html`, página Mapa > Informações: falta a linha "Destino no mundo".
