# R65-Z: costuras feitas pelo coordenador (fase 1)

- `Map/DungeonMap.lua` (QuestsChanged): `MarkDirty(WorldObjects)` em vez de todos (pedido do B).
- `Map/Directions.lua`: `MarkDirty(Directions)` no `DYNAMIC_GOSSIP_POI_UPDATED` (pedido do B).
- Nome do lugar no destino (pedido do C): `provider:Name(entry)` em Masmorras, Voos (`Points.lua`), Raros
  (`Rares.lua`) e Marcadores (`Markers.lua`); `Pins.lua` (OnClick) e `Minimap/Pins.lua` passam o nome
  (`provider:Name` ou `entry.name`); o bestiário passa o nome do NPC (`ShowSpot(spot, name)`);
  `/way 45 33 Nome` usa o texto depois dos números como nome (`Map/Core.lua`), ajuda e uso atualizados
  (`WAY_USAGE`, `WAY_HELP`, `HELP` com `destino`).
- `Map/MapFrame.lua` (`ApplyGameFade`): o `mapFade` do jogo passa pelo `CVars:Hold("mapfade")` do Hub; o
  `mapFadeTurnedOff` antigo vira sobra (`Leftover`). `Map/QuestLog.lua` não muda (só devolve uma vez o valor
  de uma versão antiga).

- `Spellbook/Core.lua`: `/foui spells game|talents` não abre mais a janela do jogo por código (as magias dela
  poderiam ser bloqueadas); só explica que os links da barra de título (botões seguros) e as teclas do jogo fazem isso.
- `Crafting/Window.lua:60`: o comentário não cita mais o prompt 77 (sem uso).
- Achados do V1 aplicados: V1-02 (`Kit.StandIn` sem sessão não toma em combate: a do jogo fica, a nossa fecha),
  V1-03 (`refuse` das Macros em combate), V1-04 (o `onTake` do correio não chama `HideUIPanel` em combate),
  V1-05 (`UI.ScrollArea`: a barra some e volta com a área). V1-07 só anotado.
- Achados do V2 aplicados: V2-01 (`Meter/Core.lua`: o `damageMeterEnabled` passa pelo `CVars:Hold("meter")`, volta em
  todo logout; o `gameCVar` antigo vira sobra), V2-02 (`CVars:ReadAtStartup`: a CVar do brilho de missão, lida só ao
  abrir o jogo, não é devolvida no logout, como antes do R65), V2-03 (`Map/Death.lua`: morrer/reviver também solta
  os cemitérios guardados), V2-05 (`/way Vila 42 65` dá o nome "Vila"). V2-04 o próprio V2 corrigiu.
- CHAT-09 (pedido do A): `Hub/ChatSidebar.lua` usa `F.ClassColor(nome, "text")` no lugar da cópia local.

Pendências novas (para `PENDENCIAS.md`):
- **Janela do jogo escondida ainda ocupa lugar no gerenciador de painéis** (`Kit.Conceal` só zera o alfa):
  `MailFrame`, `ClassTrainerFrame` e `MerchantFrame` escondidas seguem como painel "left" em escala inteira;
  um painel aberto depois (personagem, grimório do jogo) vai para depois desse vão. Só aparece se a nossa
  janela foi movida para outro lugar. As Profissões não migraram para o `Kit.Conceal` por isso (JANB-07 parado,
  evidência em `docs/r65/J.md` e no cabeçalho de `Crafting/Core.lua`: o gerenciador mede largura × escala e,
  sem lugar, esconde o painel da esquerda, o que fecharia a profissão).

- **Arte do jogo ainda sem prompt** (achado do L): moeda nas bolsas (`Hub/Bags/Item.lua:179`, pode usar a moeda
  da 57-b), coroa de líder e ícone de combate dos quadros (`UnitFrames/Elements.lua:458`, `:538`), humor do
  ajudante (`Hub/Reminders.lua:363`).
- CLAUDE.md: o ícone do Mapa 3D já foi importado (`cbea110`), não é mais provisório.

Roteiro:
| R65-Z-01 | Mapa, clique num pino | Clicar numa masmorra, num voo, num raro e num marcador seu: o marcador no mundo mostra o nome do lugar (não o da zona) | ⬜ |
| R65-Z-02 | `/way 45 33 Veio de cobre` | O marcador no mundo mostra "Veio de cobre"; `/way 45 33` sem nome mostra o nome da zona; `/way` errado mostra o uso com `[nome]` | ⬜ |
| R65-Z-03 | Bestiário, "visto em" | Clicar num lugar onde o NPC foi visto: o mapa abre com o destino e o marcador no mundo mostra o nome do NPC | ⬜ |
| R65-Z-06 | Em combate: J (guilda), O (amigos), `/macro` | A janela do jogo abre e fica (o jogo não deixa escondê-la em combate); a nossa fecha se estava aberta; sem linha vermelha. Fora de combate, a nossa abre como antes (V1-02) | ⬜ |
| R65-Z-07 | Macros, "Janela do jogo" em combate | Só a linha de erro do jogo ("não em combate"); nada muda. Fora de combate abre a do jogo (V1-03) | ⬜ |
| R65-Z-08 | Correio com uma carta aberta na janela do jogo, entrar em combate e `/foui mail` | Sem linha vermelha; a carta do jogo fica atrás da nossa até o combate acabar (V1-04) | ⬜ |
| R65-Z-09 | Guilda > Guilda com informações longas (que rolam), "Editar" | Só a barra de rolagem do editor; "Cancelar" ou "Salvar": a barra das informações volta se o texto ainda rola (V1-05; a correção é no `UI.ScrollArea`, vale para toda área que se esconde) | ⬜ |
| R65-Z-10 | Medidor ligado com "Esconder o medidor do jogo", sair do jogo, desligar o ForeverUI na lista de addons e entrar | O medidor do jogo está de volta como você tinha (V2-01) | ⬜ |
| R65-Z-11 | Brilho dos itens de missão ligado, **reiniciar o jogo** (não `/reload`) | Os itens de missão continuam brilhando depois de reabrir o jogo (V2-02) | ⬜ |
| R65-Z-12 | Campo de batalha, morrer | Os cemitérios do campo aparecem no mapa e no minimapa (V2-03) | ⬜ |
| R65-Z-13 | `/way Veio de cobre 45 33` | O destino se chama "Veio de cobre" (o texto antes dos números também vale) | ⬜ |
| R65-Z-05 | `/foui spells jogo` e `/foui spells talentos` | Só uma linha no chat explicando os links da barra de título; nada abre. `/foui spells` abre e fecha a nossa janela | ⬜ |
| R65-Z-04 | Mapa > esmaecer ao andar | Ligado: `/dump GetCVar("mapFade")` dá "0". Desligar a opção: volta ao valor de antes. Sair do jogo com a opção ligada e entrar com o addon desligado: o `mapFade` é o seu | ⬜ |
