# Análise do DaylightUI (2.2.4) e o que o ForeverUI pode aprender

23/11/2026. O DaylightUI é uma suíte de 13 addons (núcleo + 12 módulos), feita para este mesmo cliente (`## Interface: 16001`), com cerca de 271 mil linhas de Lua. O ForeverUI tem cerca de 87 mil. A leitura foi pelos cabeçalhos de todos os arquivos e por trechos pontuais. Os itens marcados com **(suposição)** não foram conferidos no jogo nem no código do cliente.

## Resumo

1. **A licença proíbe reaproveitar código, arte, textos e layouts** do DaylightUI em outro addon ("Reuse its code, art or layouts in another addon or project"). O `AGENTS.md` dele também pede que agentes não ajudem a copiar. Daqui só saem **ideias e fatos do cliente**, sempre reimplementados do zero no nosso padrão. Os dados gerados por ele (`MapPinsData.lua`, `MapRevealData.lua`, `FlightPaths.lua`, `SkillUps.lua`) também não entram. Eles vêm das tabelas do jogo, e nós geramos os nossos a partir de `temp/jogo/db2` com as nossas ferramentas.
2. **Ele cobre mais áreas, e nós vamos mais fundo nas nossas.** O DaylightUI troca janelas do jogo por janelas próprias (personagem, grimório, profissões, correio, social, procurar grupo, NPC) e tem medidor de dano, placas de nome, barras de ação e bolsas. O ForeverUI ganha no mapa, no minimapa, nas masmorras, no bestiário e no procurar grupo pelo chat.
3. **O achado mais valioso não é uma funcionalidade.** São os fatos do cliente Forever que o autor aprendeu testando, e dois deles contradizem o nosso código: o registro de combate fechado (seção 1.1) e o sussurro para nomes com acento (seção 1.2).

## Aplicado em 24/11/2026 (roteiro R16 em `FUNCIONALIDADES.md`)

| Item | Decisão e onde ficou |
|---|---|
| 1.1 Registro de combate | Confirmado pelo usuário: as fraquezas sempre vinham zeradas. A aba Fraquezas, o `Bestiary/Learn.lua` e a leitura do registro nos raros (`Map/Rares.lua`) saíram. A morte do raro fica pela vida dele e pelas vinhetas. Os campos antigos das entradas do bestiário são apagados uma vez |
| 1.2 Sussurro com acento | `Hub/ChatFrames.lua` (`FixWhisper`): só age em nome de duas palavras com letra fora do inglês, com os métodos da própria caixa |
| 1.3 Auras privadas | **Sem problema.** Extraído o código do cliente: os quadros de grupo antigos (`PartyMemberFrame`, que estacionamos) não têm âncoras de auras privadas; só os estilo raide (`CompactUnitFrame`) têm, e esses só vestimos |
| 1.4 Dados salvos | `mapExport` apagado (`Core/Data.lua`); no logout, os valores iguais ao padrão saem do arquivo (`Core/Core.lua`, `Strip`, com `__index` nos padrões para quem ainda ler depois); "Esquecer" personagem em Opções > Perfis (`Core/Character.lua`, `F:ForgetChar`) |
| 2.1 Mapa sem névoa | `Map/OwnMap.lua` + `Map/Data/MapOverlays.lua` (gerado por `tools/game/map_overlays.py`) |
| 2.2 Tempo de voo | `Map/FlightTimer.lua` + `Map/Data/FlightTimes.lua` (gerado por `tools/game/taxi_times.py`) |
| 2.7 Manter rastreamento | `Hub/Tracking.lua` |
| 2.8 Registro da morte | `Hub/DeathLog.lua`. O jogo já tem o resumo no diálogo de morte; o nosso guarda as mortes da sessão e abre por um link no chat |
| 2.9 Rolagens de saque | `Blizzard/LootRolls.lua` (skin + caixa no Modo de Edição) |
| 2.11 Enter confirma | `Hub/PopupKeys.lua` (botão seguro + ligação temporária fora de combate) |
| 2.12 Pescar | `Hub/Fishing.lua`, com **duplo** clique direito: um clique simples e girar a câmera continuam do jogo. A Blizzard não proíbe: é um clique do jogador para uma magia, pelo botão seguro, como uma tecla de atalho (`docs/hub/REGRAS-BLIZZARD.md`) |
| 2.13 Livro-caixa | `Hub/Ledger.lua`, `/foui ledger` |
| 4 Animações sem OnUpdate | Nossos `OnUpdate` já eram quase todos espaçados ou só enquanto precisam. Trocados: a barra de conjuração do bestiário agora é conduzida pelo jogo (`SetTimerDuration`) e o esmaecer do mapa ao andar só verifica enquanto o personagem anda |
| 4 Bolsa preparada | `Hub/Bags/Container.lua` (`MarkStale` / `Prepare`): a mochila se monta fechada, 2 ms por quadro, fora de combate |
| 4 Esmaecer único | `Layout/Fade.lua`: uma regra para todas as áreas, página própria em Interface; desligado por padrão |

Não aplicados nesta rodada: 2.3 a 2.6 (aceitar missões, pular conversa, cinemáticas, "DELETE"), 2.10 (bolsas: juntar pilhas, travar, mandar a busca) e a seção 3.

## 1. Riscos no nosso código que o DaylightUI revela (resolver primeiro)

### 1.1 O registro de combate pode não existir neste cliente

- **O que ele diz:** "on Forever the combat log is closed" (`Dots.lua`, `DamageText.lua`, `UnitFrames/Swing.lua`). O cronômetro de golpe e os DoTs dele foram refeitos sem o registro.
- **O que depende disso no nosso código:**
  - `Bestiary/Learn.lua:246`: as fraquezas aprendidas em combate (R14-09, ainda não testado);
  - `Map/Rares.lua:94`: a morte do raro (RARE-03, ainda não testado).
  - Os dois só conferem se `CombatLogGetCurrentEventInfo` existe. Se a função existe e o evento nunca chega, as duas funções morrem em silêncio.
- **Teste:** lutar com `/etrace` filtrado em `COMBAT_LOG`, ou criar um `/foui log test` que conta os eventos por 10 s.
- **Se confirmar, a alternativa é `UNIT_COMBAT`.** Ele chega para `target`, `focus` e as placas. Segundo o DaylightUI, a quantidade é secreta no Forever, mas a ação (`WOUND`, `MISS`, `RESIST`, `IMMUNE`...), o sinal e a escola chegam legíveis.
  - O bestiário continua contando golpes por escola e marcando "imune" e "resistiu". Perde o "maior golpe" e o percentual resistido parcial.
  - Os raros já têm a segunda fonte (a vida do raro). Basta tirar a dependência do registro.

### 1.2 Sussurro para nome com acento e sobrenome

- **O que ele diz:** `/w João Silva oi` nunca vira sussurro no Forever quando o nome tem letra fora do inglês (`Chat/Tell.lua`). O jogo testa o autocompletar e, se nada casar, vai cortando palavras do fim (`ExtractTellTarget`).
- **Por que pesa para nós:** os personagens têm sobrenome e o público é ptBR, onde acento é comum. Hoje não fazemos nada aqui.
- **Correção (nossa):** ao digitar espaço depois de `/w Nome Sobrenome ` com letra acentuada, montar o sussurro com os próprios métodos da caixa do jogo. Fica no `Hub/ChatFrames.lua`, que já escuta a caixa por causa do `chat.arrows`.

### 1.3 Auras privadas no grupo (suposição)

- Auras privadas são debuffs de chefe que só o cliente desenha, numa âncora emprestada (`C_UnitAuras.AddPrivateAuraAnchor`). No código do jogo, `blizzard_unitframe/shared/compactunitframe.lua` registra essas âncoras.
- Nós estacionamos o `PartyFrame` (`UnitFrames/Party.lua:457`). Se os quadros de grupo antigos também levam âncoras, os debuffs privados dos membros do grupo somem com os nossos quadros.
- **Conferir:** extrair o código do `PartyMemberFrame` deste cliente (`tools/game/casc.py`). Se levar âncoras, os nossos botões de grupo precisam registrar as deles.

### 1.4 Dados salvos: lixo e padrões que nunca mudam

- `ForeverUIDB` tem 244 KB:
  - `hub.chatHistory`: 84 KB;
  - `mapExport`: 30 KB;
  - `hub.realms`: 30 KB;
  - `bestiaryNpcs`: 23 KB;
  - `map.npcNames`: 20 KB.
- **`mapExport` é lixo.** Nenhum arquivo e nenhum commit o citam: sobrou de uma ferramenta antiga. Apagar na migração.
- **`F.MergeDefaults` grava todos os padrões no arquivo salvo** (`Core/Core.lua:433`). Isso tem dois efeitos:
  - um padrão alterado no código nunca chega a quem já logou;
  - o arquivo cresce com valores que ninguém escolheu.
  - O DaylightUI tira do arquivo, no logout, os valores iguais ao padrão (`DB.lua`). Proposta: fazer o mesmo no `PLAYER_LOGOUT`, só para as tabelas de opções (nunca para histórico, bestiário ou raros).
- **Personagem apagado ou renomeado fica para sempre** no histórico do chat, no ouro e nas bolsas. O DaylightUI tem "esquecer personagem" (`Alts.lua`). Vale um botão em Opções > Perfis.

## 2. Funcionalidades recomendadas (bom valor, esforço pequeno ou médio)

| # | Ideia | O que o DaylightUI faz | Como faríamos | Esforço |
|---|---|---|---|---|
| 2.1 | **Mapa sem névoa** | Mostra as áreas não exploradas escurecidas (`MapReveal.lua`) | Gerador nosso a partir de `WorldMapOverlay`/`WorldMapOverlayTile` em `temp/jogo/db2`, no padrão de `tools/game/`; desenho no `Map/OwnMap.lua` com opção de brilho | Médio |
| 2.2 | **Tempo de voo** | Faixa com destino, paradas e tempo restante; usa o tempo do seu último voo naquela rota, senão a soma das tabelas do jogo (`Flight.lua`) | Gerar os tempos de `TaxiPath`/`TaxiPathNode` (30 jardas/s); aprender o tempo real por rota na conta; mostrar no nosso visual | Médio |
| 2.3 | **Aceitar e entregar missões sozinho** | Shift, combate e missão que custa dinheiro deixam o NPC em paz (`QoL/Quests.lua`) | Dentro de `Blizzard/Dialogue/Quest.lua`; nunca escolher recompensa quando houver escolha | Pequeno |
| 2.4 | **Pular a conversa de serviço** | Quando o NPC só oferece um serviço (vendedor, voo, banco, treinador), aperta o botão sozinho (`Gossip.lua`) | `Blizzard/Dialogue/Gossip.lua:654` já trata o caso do `selectOptionWhenOnlyOption`; estender ao "só um serviço" | Pequeno |
| 2.5 | **Pular cinemáticas** (Shift segura) | `Cinematics.lua` | Uma opção em Comodidades | Pequeno |
| 2.6 | **Preencher "DELETE"** ao destruir item bom | O jogador ainda aperta o botão (`Delete.lua`) | Gancho no diálogo, já que temos as skins de diálogo | Pequeno |
| 2.7 | **Manter o rastreamento** (Achar Ervas, Achar Minérios) depois de morrer ou de uma tela de carregamento | Desligar à mão fica valendo (`Tracking.lua`) | Junto do `Map/Minimap/Zoom.lua`, que já mexe no rastreamento | Pequeno |
| 2.8 | **Registro da morte** | Os últimos golpes antes de morrer, com quem bateu, quanto e a vida que sobrou. Por ID de recapitulação, `C_DeathRecap` nunca é secreto (`DeathLog.lua`) | Uma janela `UI.Window` aberta por um link no chat ao morrer | Pequeno/médio |
| 2.9 | **Rolagens de saque no nosso visual e móveis** | Cartões de rolagem e alças de mover para janelas que o jogo posiciona por código protegido: a posição é reaplicada depois que o jogo arruma (`Rolls/`, `GameMovers.lua`) | Skin nova em `Blizzard/` com `F.SkinKit`; mover por posição reaplicada, nunca `SetPoint` com gancho | Pequeno/médio |
| 2.10 | **Bolsas: juntar pilhas, travar itens, mandar a busca** | Junta meias pilhas ao abrir (`Stack.lua`); item travado não é vendido nem desencantado (`Guard.lua`); um botão manda os itens da busca para o correio, o banco, a troca ou o vendedor (`Move.lua`) | Em `Hub/Bags/`; travar com Alt+clique direito; sempre um item por vez, espaçado, e nunca em combate | Médio |
| 2.11 | **Enter confirma o diálogo** (StaticPopup) | Fora de combate, um botão seguro ligado ao Enter clica o primeiro botão (`Npc/Popups.lua`) | Ao lado da skin de diálogos (`Blizzard/Popups.lua`) | Pequeno |
| 2.12 | **Pescar com clique direito** | Com vara equipada, um clique rápido no mundo lança Pesca; segurar ainda gira a câmera (`Fishing.lua`) | Ligação temporária no `GLOBAL_MOUSE_DOWN` para um botão seguro. Parte de um clique do jogador, então cabe em `docs/hub/REGRAS-BLIZZARD.md` | Médio |
| 2.13 | **Livro-caixa de ouro** | Ganho e gasto por dia no correio e no leilão, só ouvindo os eventos do cliente (`Mail/Ledger.lua`) | Uma página nova junto do `Hub/Gold.lua` | Médio |

## 3. Valem, mas são grandes (planejar à parte)

- **Cronômetro de golpe** no quadro do jogador: o DaylightUI o faz sem registro de combate, pelos eventos de ataque (`Swing.lua`). Útil para guerreiro, caçador e quem tanka.
- **Construções de talentos com nome** e o texto de carregamento do jogo (`Book/Builds.lua`, `LoadoutString.lua`). Só vale se o usuário trocar de talentos com frequência.
- **Medidor de dano próprio** sobre `C_DamageMeter`. Hoje só vestimos o do jogo (`Blizzard/DamageMeter.lua`). Os números ficam secretos em combate e legíveis depois. Vale só se o do jogo incomodar.
- **Marcador do destino no mundo no nosso visual.** O `/way` já usa o ponto do jogo (`Map/Waypoint.lua`, `C_Map.SetUserWaypoint`). O DaylightUI desenha por cima do quadro que o cliente mantém (`C_Navigation.GetFrame()`, em `Quests/Nav.lua`), com distância e estados visível, oculto e fora da tela.
- **Roteiro de teste dentro do jogo.** Não é uma funcionalidade dele, mas a ideia vem do `/dui test` (`TestBox.lua`) e do `/dui bug` (`BugReport.lua`). Uma página `/foui teste` listaria os itens do roteiro atual (R15...), gerados de `docs/FUNCIONALIDADES.md` por um script. O usuário marcaria ✅ ou ❌ no jogo, e outro script levaria o resultado salvo de volta ao documento. Isso tira a ida e volta manual de cada rodada.

## 4. Técnicas para copiar a ideia (sem copiar código)

- **Efeito contínuo por `AnimationGroup`, não por `OnUpdate`.** As barras animadas dele rodam sem nenhum Lua por quadro (`BarFx.lua`). Candidatos nossos, que hoje usam `OnUpdate`:
  - `Hub/Glow/Effects.lua` (5 usos);
  - `Bestiary/Window.lua` (7);
  - `UnitFrames/CastBar.lua` (7).
- **Preparar a bolsa fechada.** Depois do login, e quando algo muda com a bolsa fechada, o layout e os itens são montados aos poucos, alguns milissegundos por quadro ocioso e fora de combate. Abrir a bolsa só completa o que falta (`Bags/Prep.lua`).
- **Um motor de esmaecer só.** Cada área se registra uma vez, e as regras ficam iguais em toda a interface: quando esmaecer, opacidade, voltar com o mouse por cima, atraso. Só mexe em alpha (`Fade.lua`). Hoje cada parte nossa decide sozinha.
- **Janelas que não se sobrepõem.** A janela nova fica no lugar, as outras deslizam para o lado e voltam quando ela fecha. Funciona também para janelas arrastadas (`Windows/Room.lua`).
- **Prévia ao vivo nas opções.** Uma faixa no topo da página desenha o quadro e muda junto com a opção. Clicar numa parte da prévia leva à opção dela (`Options/SampleStrip.lua`). Combina com a nossa galeria `/foui ui`.
- **Modo de teste com caixas por parte.** Com `/dui test`, uma caixinha por amostra (alvo, grupo, auras) esconde a que estiver atrapalhando (`TestBox.lua`).

## 5. Descartadas

| O quê | Por quê |
|---|---|
| Guia de instalação, tour, notas de versão no jogo, doadores, API de plugins, seis idiomas | Addon interno de um usuário só |
| Barras de ação, placas de nome próprias e controle (gamepad) | Barras estão fora do escopo (CLAUDE.md); placas e controle não foram pedidos |
| Rastreador de missões próprio | Ele mata o rastreador do jogo antes de iniciar (`Quests/Blizzard.lua`): é invasivo e arriscado. Mantemos a skin |
| Janelas próprias no lugar das do jogo (personagem, grimório, profissões, correio, social) | A regra nossa é vestir a janela do jogo (`Blizzard/`). Trocar exige estacionar o frame do jogo e consultar `IsShown` a cada quadro (`Windows/Follow.lua`), um custo permanente |
| Tela de AFK, fogueira, faixas de nível, de zona e de reputação, anel no cursor, efeitos nas barras | Cosmético; nenhum pedido |
| Fontes extras e LibSharedMedia | O `DESIGN.md` fixa Friz Quadrata e Arial Narrow |
| Sons próprios | Usamos `T.Play` com os sons do jogo |
| Minimapa do jogo quadrado | Já decidido na análise do FlareUI |
| Integração com o OpenMap contínuo | Mapa contínuo cancelado |

## 6. Fatos do cliente que o DaylightUI documenta

Nenhum foi conferido por nós. Confirmar no jogo antes de passar para o `CLAUDE.md`.

| Fato | Onde ele diz |
|---|---|
| O registro de combate é fechado para addons | `Dots.lua`, `DamageText.lua` |
| `UNIT_COMBAT`: a quantidade é secreta, mas a ação, o sinal e a escola chegam legíveis | `Dots.lua` |
| Tudo o que `C_CombatText.GetCurrentEventInfo` devolve é secreto, mesmo fora de combate | `CombatText/Kinds.lua` |
| `C_DeathRecap` por ID de recapitulação nunca é secreto | `DeathLog.lua` |
| O medidor de dano (`C_DamageMeter`) fica legível depois do combate | `Dots.lua`, `Summary.lua` |
| Nomes, notas e líderes do procurar grupo voltam secretos durante o bloqueio do chat | `Lfg/Data.lua` |
| O remetente de todo sussurro do Battle.net é secreto, e os filtros de mensagem pulam linhas com parte secreta | `Chat/Whisper.lua` |
| `/w` com nome de duas palavras e letra acentuada não vira sussurro | `Chat/Tell.lua` |
| A caixa do chat não recupera o histórico com as setas sozinhas | `Chat/Recall.lua` (já temos `chat.arrows`) |
| Balões de fala não podem ser tocados dentro de instâncias | `Chat/Bubbles.lua` |
| Há um bug em que placas de nome e balões param de desenhar até o `/reload` | `WorldWatch.lua` |
| `C_Map.GetMapLevels` não devolve nada | `Skins/MapLevels.lua` (já temos `Map/ZoneLevels.lua`) |
| Receitas não aprendidas ficam escondidas (`GetDefaultShowUnlearned` = falso) | `Craft/Data.lua` |
| A patente de JxJ é o renome da facção principal 2800, com limite semanal | `Character/Pages/PvP.lua` |
| Os pontos de Legado são o nível de renome da facção de Legado | `Legacy/Data.lua` |
| `DAMAGE_TEXT_FONT` só é lido no login | `DamageText.lua` |
| A âncora de auras privadas em modo contêiner só funciona com os quadros da Blizzard | `PrivateAuras.lua` |

## O que o ForeverUI já faz melhor (manter)

- **Mapa e minimapa próprios**, com masmorras desenhadas por andar, "Mapa 3D", pinos de MapUtils e Questie, raros, `/way` com seta. O DaylightUI só pinta pinos e revela a névoa no mapa do jogo.
- **Bestiário e Inspecionar NPC**: não existe nada parecido nele.
- **Procurar grupo pelo chat** e o registro de sussurros. O dele só lê `C_LFGList`.
- **Um addon só**, com camadas e tokens. Ele são 13 addons com dependência entre si.
- **Exportar e importar perfil, buscar nas opções, achar contaminação (`/foui taint`), medir CPU (`/foui cpu`)**: estamos no mesmo nível.

## Ordem sugerida

1. **Teste do registro de combate (1.1).** Decide se o bestiário e os raros precisam ser refeitos.
2. **Sussurro com acento (1.2) e limpeza dos dados salvos (1.4).** Pequenos e com efeito direto.
3. **Comodidades pequenas:** 2.3 a 2.7 e 2.11, numa rodada só, no `Hub/Automation.lua` e no `Blizzard/Dialogue/`.
4. **Mapa sem névoa (2.1) e tempo de voo (2.2).** As duas usam o pipeline de `tools/game/` que já existe.
5. **Auras privadas (1.3)**, depois de extrair o código do quadro de grupo.
