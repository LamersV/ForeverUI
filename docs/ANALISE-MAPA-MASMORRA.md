# Mapa interativo dentro da masmorra: análise e plano

Análise de 22/11/2026. Pedido: dentro de uma masmorra, um mapa interativo que mostre onde estamos.

## 0. Resultado (22/11/2026)

- **Teste em Uldaman (instância 70), fora e dentro de combate:** `UnitPosition` devolve `nil` (não secreto: simplesmente não há), `C_Map.GetBestMapForUnit` também `nil`; subzona normal ("Salão dos Guardiões"), `IsIndoors` verdadeiro, minimapa com 6 níveis de zoom. **Rota B descartada; seguimos A + C.**
- **Decisões:** (1) sempre a nossa versão, com os chefes no nosso mapa; (2) arte desenhada, permitindo a "real" (o minimapa grande); (3) só ao abrir o mapa.
- **Revisão do usuário (22/11):** o minimapa fica no lugar dele, não dentro do mapa; no lugar do "minimapa grande", um **mapa 3D** da masmorra inteira: as imagens do minimapa das salas (`WMOMinimapTexture`) montadas como no gerador do OpenMap (`tools/game/dungeon_real.py`, `Map/Data/DungeonReal.lua`, BLP de 256 cores, 32 MB). Sai para 29 das 34 masmorras; as 5 mais novas do Forever têm o WDT criptografado no cliente.
- **Feito:** `Map/DungeonMap.lua` e `Map/Data/DungeonMaps.lua` (gerado por `tools/convert_dungeons.py` a partir do OpenMap, MIT, e da DungeonJournal). A tabela de encontros do cliente (`DungeonEncounter.db2`) é criptografada; os IDs vêm da DungeonJournal. Testes: R13 em `docs/FUNCIONALIDADES.md`.

## 1. Veredito

É viável. Mas o cliente do Forever não dá o caminho fácil, e **uma pergunta só o jogo responde: `UnitPosition` funciona dentro da instância?** Um teste de 2 minutos (seção 3) decide qual das rotas da seção 4 seguimos:

| Resultado do teste | Rota | O que o jogador vê |
|---|---|---|
| Posição normal (número) | **B: mapa completo com seta** | A masmorra inteira no nosso mapa (zoom, arrastar, andares), a seta do jogador e do grupo, os chefes |
| Posição secreta, mas aceita em `SetPoint` | B, com a seta desenhada pelo widget | O mesmo, sem cálculo sobre a posição (andar escolhido por subzona) |
| Sem posição (nil, ou secreta e recusada) | **A: minimapa grande** + mapa estático | O minimapa do jogo ampliado dentro da janela do mapa (o motor desenha a seta), ao lado do mapa da masmorra com os chefes |

## 2. O que encontrei

### O cliente

- **Não existe mapa de masmorra no cliente.** Li as tabelas do próprio jogo com `tools/game` (`uimap.db2`, `uimapassignment.db2`):
  - `UiMap` tem 60 mapas: 51 zonas, 4 continentes, 1 mundo e 4 avulsos. **Nenhum do tipo masmorra.**
  - `UiMapAssignment` liga ao mapa só os dois continentes, três campos de batalha (30, 489, 529) e dois mapas próprios do Forever (2991, 2997).
  - Conclusão: dentro da masmorra, `C_Map.GetBestMapForUnit` e `C_Map.GetPlayerMapPosition` não têm onde pôr o jogador. A única fonte de posição possível é `UnitPosition` (coordenadas do mundo dentro da instância).
- **A arte existe.** As texturas dos mapas de masmorra da Blizzard (`Interface\WorldMap\<Nome>\<Nome><andar>_1..12`, 4 x 3 blocos, 1002 x 668 visíveis) estão instaladas. A DungeonJournal e o OpenMap as usam.
- **O minimapa do jogo funciona dentro da masmorra**: o motor desenha o mapa do prédio (WMO) e a seta, sem precisar de API. Raio máximo em ambiente fechado: 300 jardas de largura (zoom 0, `INDOOR` em `Map/Minimap/Pins.lua`).
- **Valores secretos:** `docs/LEVANTAMENTO-NOVA-UI.md` (R2) já registra que, em instância e em combate, o cliente devolve valores secretos. A posição pode ser um deles: o teste responde.

### DungeonJournal (`ForeverDungeonJournal`)

- `FDJ.DUNGEON_MAPS` (`Core/Journal.lua:167`), exposto em `_G.ForeverDungeonJournal_NS`, cobre **34 masmorras**:
  - 25 clássicas com a arte da Blizzard (`tiles = "Interface\\WorldMap\\Gnomeregan\\Gnomeregan1_"`, `uiMapID = 226`...) e remendos;
  - 9 do Forever com arte própria em TGA: Hall of Thanes, Ruins of Lordaeron, Dalaran, Drowned City, Blackmaw Hold, Krol'dok, Alcaz Prison, Shaper's Terrace, Excavation Site.
- Cada uma traz andares, a entrada e os **chefes em coordenadas da arte** (0-1).
- **Não mostra o jogador dentro da masmorra.** Toda leitura de posição dela é de fora (`SpotLearn` e `ScarletWing` saem se `IsInInstance()`). A ala do Monastério Escarlate é deduzida pela subzona e pelos bichos mortos, não pela posição. Isso sugere que a posição lá dentro não ajuda (ou nunca foi tentada).

### OpenMap

- Mapas de masmorra (`Map/Dungeons.lua`, 2.565 linhas) com andares, chefes, missões e saque. **Também sem seta do jogador dentro.**
- O próprio código diz: *"the map opened inside a dungeon the client has no map of (WoW Forever: none of them)"*.
- Três fontes de arte:
  - `DungeonMaps`: a da Blizzard;
  - `DungeonDrawn`: desenhada por jogadores;
  - `DungeonMinimap`: **montada a partir das imagens do minimapa do jogo**, com `yards = {leste, sul, largura}`, isto é, já em coordenadas do mundo. O gerador (`tools/map-dungeons/minimap.py`) não vem no addon instalado; o repositório é MIT.

## 3. Fase 0: o teste no jogo (antes de qualquer código)

Dentro de uma masmorra (ex.: Minas Mortas), colar uma linha por vez no chat, **fora de combate e depois em combate**:

```
/run local ok,y,x,z,i=pcall(UnitPosition,"player") local S=issecretvalue and issecretvalue(y) print("pos",ok,type(y),S) if not S then print(y,x,z,i) end
/run print("mapa",C_Map.GetBestMapForUnit("player"),"sub",GetSubZoneText(),"fechado",IsIndoors(),"zoom",Minimap:GetZoom(),Minimap:GetZoomLevels())
/run local y,x=UnitPosition("player") local f=CreateFrame("Frame") print("SetPoint",pcall(f.SetPoint,f,"CENTER",UIParent,"CENTER",x or 0,y or 0))
```

Andar alguns metros e repetir a 1ª linha: os números mudam? A 3ª linha só importa se a 1ª disser que é secreto (`S = true`).

Me mandar a saída das linhas (print da tela basta).

## 4. As rotas

### Rota B: mapa completo com seta (se houver posição)

O nosso mapa (`Map/OwnMap.lua`) já tem zoom, arrastar, pinos, seta e grupo. Dentro da masmorra, ele passa a mostrar **um mapa virtual da masmorra** em vez de um mapa do jogo.

**Arte e calibração** (o ponto caro). Para pôr a seta, cada andar precisa de um retângulo no mundo (como `ns.MapRect` das zonas):

1. **25 masmorras clássicas (arte da Blizzard).** Os retângulos vêm das tabelas públicas `UiMapAssignment` de um cliente Classic que tenha esses mapas com o desenho pré-Cataclysm (Wrath Classic, 3.4). Os `uiMapID` são os mesmos que a DungeonJournal já usa (226, 227...). Ferramenta nova em `tools/game` gera `Map/Data/Dungeons*.lua` com: arte, andares, retângulo e faixa de altura de cada andar.
   - **Risco:** Minas Mortas e Presa Negra mudaram no Cataclysm. Conferir no teste se a seta cai no lugar; se não, usar a fonte 2.
2. **Masmorras do Forever (e conferência das clássicas).** Montar o mapa a partir das imagens do minimapa do próprio jogo: elas estão nos arquivos deste cliente e já vêm em coordenadas do mundo. Estender `tools/game` (WDT da instância → posição do WMO → blocos do minimapa do WMO), como o OpenMap fez, usando o gerador MIT dele como referência. É exato e cobre qualquer masmorra, mas tem o visual "minimapa", não pergaminho.
3. **Calibração à mão**, para a arte TGA da DungeonJournal: comando `/foui dg calibrar`. Ficar em dois pontos e clicar no mapa onde está. Dá o retângulo daquela arte.

**Andar:** escolhido pela altura (`z`, 3º valor de `UnitPosition`) contra a faixa de cada andar, como o jogo faz nas outras versões. Se não houver `z`, pela subzona (`GetSubZoneText`). Setas de andar e lista na barra do mapa.

**Sobre o mapa:**
- os chefes, da DungeonJournal, quando ela está instalada (mesma arte, mesmas coordenadas 0-1);
- a entrada;
- o grupo;
- os marcadores próprios (`Markers.lua`), que já são por mapa.

Chefe morto fica cinza: `ENCOUNTER_END` / `BOSS_KILL`, ou o RunLog da DungeonJournal.

**Mudanças no código:**
- `Map/OwnMap.lua` hoje lê tudo do `C_Map` (camadas de arte, explorado, realce, `GetMapInfoAtPosition`). Separar a **fonte do mapa** (arte, tamanho, retângulo, filhos) para aceitar o mapa virtual. Essa é a maior mudança.
- `Map/Core.lua` (`ns.PlayerPosition`, `ns.MapRect`): aceitar o retângulo do mapa virtual.
- `Map/DungeonMap.lua` (novo): entrar e sair da instância, escolher masmorra e andar, chefes, mortos.
- Navegação: na masmorra, o mapa abre nela. Clique direito / "subir" vai para a zona da entrada.

**Tamanho:** 3 rodadas.
1. Ferramenta e dados das clássicas, mapa virtual no `OwnMap`, seta.
2. Andares, chefes, grupo e mortos.
3. Masmorras do Forever (fonte 2 ou 3) e ajustes.

### Rota A: minimapa grande (se não houver posição)

Sem posição, nenhum addon sabe onde o jogador está. **Mas o motor sabe e desenha no minimapa.** Com o mapa aberto dentro da masmorra, o `Minimap` do jogo é emprestado para dentro da janela do mapa, grande, e devolvido ao fechar. É a técnica do FarmHud, usada há anos: a seta, o grupo e o desenho do prédio são do jogo, sempre certos.

- **Ao lado:** o mapa inteiro da masmorra, estático, com chefes e mortos, da arte da Blizzard ou da DungeonJournal. Mais a subzona ("Você está em: Enseada Couraçada").
- **Interativo:** zoom pela roda (os 6 níveis do jogo), clique no minimapa faz o "ping" do jogo, chefes clicáveis com dica.
- **Limites:**
  - mostra no máximo ~300 jardas em volta, não a masmorra inteira;
  - não arrasta (sempre centrado no jogador);
  - gira se a opção de girar estiver ligada;
  - o minimapa some do canto enquanto o mapa está aberto.
- **Riscos:**
  - nosso visual do minimapa (`Map/Minimap/*`: máscara quadrada, tamanho, ganchos de `SetMaskTexture`) precisa aceitar o empréstimo;
  - o Modo de Edição e o `MinimapCluster` não podem reposicioná-lo durante o empréstimo;
  - conferir em combate.
- **Tamanho:** 1 rodada.

### Rota C: só o mapa estático (mínimo)

O mapa da masmorra no nosso mapa, com chefes, mortos e a subzona, sem seta. É a base comum das duas rotas acima, então não se perde nada começando por ela.

## 5. Ordem proposta

1. **Fase 0:** o teste da seção 3 (você, no jogo).
2. **Fase 1, comum às rotas:**
   - a ferramenta lista as masmorras e a arte de cada andar (Blizzard e, com a DungeonJournal, a dela);
   - o nosso mapa ganha o "mapa virtual";
   - dentro da instância, abre o mapa da masmorra com andares, chefes da DungeonJournal, mortos e subzona.
   - Isso já é a rota C.
3. **Fase 2:** conforme o teste.
   - B: calibração das clássicas pelas tabelas públicas, seta, andar pela altura.
   - A: o minimapa grande dentro da janela.
4. **Fase 3** (só na rota B): masmorras do Forever, pelas imagens do minimapa ou pela calibração à mão.

## 6. Decisões suas

1. Com a DungeonJournal instalada, usar os **chefes e a arte dela** (ela é a fonte mais cuidada para o Forever)? Ou só o que o nosso addon gerar? Sem ela, os chefes ficam sem posição.
2. Na rota B, para as masmorras do Forever: visual **minimapa** (exato, automático) ou a **arte desenhada** da DungeonJournal com calibração à mão (mais bonita, um passo por masmorra)?
3. O mapa abre sozinho na masmorra ao entrar nela, ou só se você abrir o mapa lá dentro (como o OpenMap)?
