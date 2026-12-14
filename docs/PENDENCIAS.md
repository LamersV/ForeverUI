# Pendências do ForeverUI

Lista única do que ficou para depois, juntada em 01/12/2026 a partir de `hub/MELHORIAS.md` (que ficou como histórico), das análises (`ANALISE-*.md`) e da análise de funcionalidades de 01/12. O que já foi feito não está aqui: o inventário e os roteiros de teste ficam em `FUNCIONALIDADES.md`.

Ao fazer um item, tire-o daqui e registre no roteiro de teste da rodada. Ao decidir não fazer, mova para "Descartado" com o motivo.

## Em espera (decisão do usuário)

Não retomar sem pedido.

| Item | Origem | Observação |
|---|---|---|
| Roteiro de teste dentro do jogo (`/foui teste`): marcar ✅/❌ no jogo e um script leva o resultado para `FUNCIONALIDADES.md` | Análise de 01/12 (item 1); `ANALISE-DAYLIGHTUI.md` seção 3 | Hoje o documento tem 847 itens ⬜ e só 2 ✅, inclusive itens já aprovados no jogo (R26) |
| Seção 5 do FlareUI, menos os dois itens feitos em 01/12 | `ANALISE-FLAREUI.md` | Feitos: receitas já conhecidas em cinza (parte do 5.1.10) e XP das missões na barra (5.2.6) |
| Mapa contínuo, minimapa dentro do mapa da masmorra, barras de ação próprias, lançador único, menu radial | `CLAUDE.md` | Cancelados ou fora do escopo |

## Pequenas (um arquivo, uma rodada)

| Item | Onde ficaria | Origem |
|---|---|---|
| **Diário de níveis**: data, tempo jogado e zona de cada nível; "tempo por nível" na linha de XP | `Hub/Experience.lua` | Análise de 01/12 (2.F) |
| **Facção acompanhada automática**: ao ganhar reputação, a facção vira a da barra (conferir a API em `reputationinfodocumentation.lua`) | `Blizzard/StatusBars.lua` ou `Hub/Automation.lua` | Análise de 01/12 (2.H); `hub/MELHORIAS.md` 12 |
| **Anti-spam no Comércio e no Geral**: esconder a mesma mensagem repetida por alguns segundos (filtro de mensagem, como o saque compacto; linhas secretas passam) | `Hub/Chat.lua` | Análise de 01/12 (2.I); `hub/MELHORIAS.md` 6 e 12 |
| **Espaços livres no ícone de cada bolsa**, na barra de bolsas | `Hub/Bags/Container.lua`, `Blizzard/BagBar.lua` | `hub/MELHORIAS.md` 7 e 12 |
| **Juntar os espaços vazios** num só espaço com o número de livres | `Hub/Bags/Container.lua` | `hub/MELHORIAS.md` 7 |
| **Buscas salvas** nas bolsas, e busca pelo texto da dica (mais pesada) | `Hub/Bags/Search.lua` | `hub/MELHORIAS.md` 2 e 7 |
| **Teclas de atalho**: banco offline, janela de erros, aba Personagens | `Bindings.xml` | `hub/MELHORIAS.md` 2 e 12 |
| **Pesca**: contador da sessão (peixes por hora, o que pescou por zona) | `Hub/Fishing.lua` | `hub/MELHORIAS.md` 12 |
| **Pular a conversa de serviço**: quando o NPC só oferece um serviço (vendedor, voo, banco, treinador) | `Blizzard/Dialogue/Gossip.lua` | `ANALISE-DAYLIGHTUI.md` 2.4; FlareUI 5.1.2 (em espera) |
| **Pular cinemáticas** (Shift segura) | `Hub/Automation.lua` | `ANALISE-DAYLIGHTUI.md` 2.5 |
| **Preencher "DELETE"** ao destruir um item bom (o jogador ainda aperta o botão) | `Blizzard/Popups.lua` | `ANALISE-DAYLIGHTUI.md` 2.6; FlareUI 5.1.4 (em espera) |
| **Cardumes na coleta**: só se o jogo disser que a linha caiu num cardume (ver a origem do saque ao pescar num cardume) | `Map/Gathering.lua` | Rodada de 01/12 (R37-06) |
| **Receitas comuns nas janelas antigas**: trocar os `ns.Fold` de Guild, Friends, Mailbox, Crafting e Bestiary por `F.Fold`, e o `Conceal`/`Park` de Mailbox, Auction e Crafting por `Kit.Conceal`/`Kit.Reveal` (receitas de 14/12) | os arquivos citados | `ARQUITETURA.md` seção 2 |


## Médias

| Item | Onde ficaria | Origem |
|---|---|---|
| **Mover janelas**: modo "destravar" que destaca as janelas que podem ser movidas, cadeado para restaurar, mover fora da lista com Alt (cuidado com as protegidas) | `Hub/Mover/` | `hub/MELHORIAS.md` 3 e 12 |
| **Bolsas: juntar meias pilhas** ao abrir, e **mandar o resultado da busca** para o correio, o banco, a troca ou o vendedor (um item por vez, espaçado, nunca em combate) | `Hub/Bags/` | `ANALISE-DAYLIGHTUI.md` 2.10 |
| **Marcador do destino no mundo no nosso visual** (`C_Navigation.GetFrame()`, conferir se existe no cliente), com distância e estados | `Map/Waypoint.lua` | `ANALISE-DAYLIGHTUI.md` 3 |
| **Perfil por personagem**: hoje as opções são da conta, com perfis nomeados para trocar à mão | `Settings/Profiles.lua` | `hub/MELHORIAS.md` 5 e 12 |
| **Voo: gaveta de destinos** ao lado do mapa de voo (busca, tempo somado dos trechos, custo, favoritos, clique voa) | `Map/FlightList.lua` | `PLANO-JANELAS.md` 4 |
| **Grimório: aba "Todas"**: todas as magias numa lista com busca e filtros ("fora das barras"), arrastar e linkar, sem clique para lançar | `Blizzard/Training/` ou arquivo novo ao lado | `PLANO-JANELAS.md` 5a |

## Grandes (planejar à parte)

| Item | Origem |
|---|---|
| **Preços do leilão**: lembrar o que você busca, mostrar na dica e usar o custo real no guia de profissão e na lista de compras (o leilão é o moderno; conferir a API no jogo) | Análise de 01/12 (2.J); `hub/MELHORIAS.md` 12 |
| **Bolsas por categoria** (Consumíveis, Materiais, Equipamento, Missão, Lixo) | `hub/MELHORIAS.md` 7 e 12 |
| **Construções de talentos com nome** e o texto de carregamento do jogo | `ANALISE-DAYLIGHTUI.md` 3 |
| **Medidor de dano próprio** sobre `C_DamageMeter` (secreto em combate, legível depois) | `ANALISE-DAYLIGHTUI.md` 3 |
| **Janela própria do vendedor**: lista com busca, filtros (posso usar, receita conhecida, melhoria), quantidade, recompra; a `MerchantFrame` fica aberta e invisível | `PLANO-JANELAS.md` 2 |
| **Janela própria de macros**: editor maior, busca por nome e texto, busca de ícone, "fora das barras", copiar entre conta e personagem | `PLANO-JANELAS.md` 3 |
| **Grimório em janela própria** (só o livro), apenas se a aba "Todas" não bastar | `PLANO-JANELAS.md` 5b |

## Descartado

| Item | Motivo |
|---|---|
| Aceitar e entregar missões sozinho | Pedido do usuário (`hub/MELHORIAS.md` 8) |
| Clique duplo para pescar como em outros addons | Feito do nosso jeito em `Hub/Fishing.lua` (duplo clique direito) |
| Banco da guilda no visual das bolsas | O clássico não tem banco da guilda |
| Mais idiomas além de inglês e português | Addon interno de um usuário só |
| Travar espaços na organização | A organização do jogo só ignora bolsas inteiras, não itens; a trava de item (R37-09) cobre a venda e o desencante |
| Onde fazer cada missão, raros e coleta do QuestieDB | Sem QuestieDB, decisão do usuário (`ANALISE-MAPWISE.md`); a coleta passou a ser aprendida (R37-06) |
| Rotas a pé e de voo do MapWise | Enorme e de manutenção cara; `Map/Directions.lua` cobre o essencial |
| Janelas próprias de talentos, coleções, transmog, calendário e saque | Análise de 13/12 (`PLANO-JANELAS.md`, fim): muito trabalho ou ganho pequeno sobre as skins |
