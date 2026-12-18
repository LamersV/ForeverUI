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
| **Juntar os espaços vazios** também na visão por bolsa (na visão por tipo já é assim desde R64) | `Hub/Bags/Container.lua` | `hub/MELHORIAS.md` 7 |
| **Buscas salvas** nas bolsas, e busca pelo texto da dica (mais pesada) | `Hub/Bags/Search.lua` | `hub/MELHORIAS.md` 2 e 7 |
| **Teclas de atalho**: banco offline, janela de erros, aba Personagens | `Bindings.xml` | `hub/MELHORIAS.md` 2 e 12 |
| **Pular a conversa de serviço**: quando o NPC só oferece um serviço (vendedor, voo, banco, treinador) | `Blizzard/Dialogue/Gossip.lua` | `ANALISE-DAYLIGHTUI.md` 2.4; FlareUI 5.1.2 (em espera) |
| **Pular cinemáticas** (Shift segura) | `Hub/Automation.lua` | `ANALISE-DAYLIGHTUI.md` 2.5 |
| **Preencher "DELETE"** ao destruir um item bom (o jogador ainda aperta o botão) | `Blizzard/Popups.lua` | `ANALISE-DAYLIGHTUI.md` 2.6; FlareUI 5.1.4 (em espera) |
| **Cardumes na coleta**: só se o jogo disser que a linha caiu num cardume (ver a origem do saque ao pescar num cardume) | `Map/Gathering.lua` | Rodada de 01/12 (R37-06) |
| **Janela do jogo escondida ainda ocupa lugar no gerenciador de painéis**: o `Kit.Conceal` só zera o alfa, então `MailFrame`, `ClassTrainerFrame` e `MerchantFrame` seguem como painel "left" em escala inteira, e um painel aberto depois (personagem, grimório do jogo) vai para depois desse vão (só se nota com a nossa janela movida para outro lugar). Por isso as Profissões **não** migraram para o `Kit.Conceal` (JANB-07 parado no R65): o gerenciador mede largura × escala e, sem lugar, esconde o painel da esquerda, o que fecharia a profissão. Evidência em `docs/r65/J.md` e no cabeçalho de `Crafting/Core.lua` | `Blizzard/Window.lua` (`Kit.Conceal`), `Crafting/Core.lua` | JANB-07; R65 |
| **Reposição automática** manda várias compras no mesmo quadro (o vendedor já usa fila desde R64) | `Hub/Bags/Merchant.lua` (`PlanPurchase`) | Revisão de 16/12 (fix-10) |
| **`/w Nome Sobrenome` com acento (CHAT-03), só se o R64-93 acusar contaminação**: a correção define o tipo da caixa por código, e qualquer reescrita do texto passa pelo mesmo analisador do jogo. A única saída limpa é mandar no Enter com `C_ChatInfo.SendChatMessage` (perde o cabeçalho "Sussurrar para..."). A criação de uma aba nova pela barra de canais (CHAT-01) também segue por código nosso, uma vez por canal; a seleção já é por clique seguro desde o R65 | `Hub/ChatFrames.lua`, `Hub/ChatTabs.lua` | `revisao-2026-12-16/12-chat.md`; `docs/r65/E.md` |
| **Brilho**: o motor dormir fora de combate (`Paused()`) e a normalização de nomes própria (HUB-10) | `Hub/Glow/` | HUB-09, HUB-10; R65 |
| **Maquete das opções** (`docs/interfaces/opcoes.html`): a navegação inteira está velha (grupos antigos, faltam páginas, nada do R65); refazer numa rodada própria | `docs/interfaces/opcoes.html` | R65 (`docs/r65/M1.md`) |
| **Minimapa em campo de batalha**: o motor único para em toda instância (`IsInInstance`), campos de batalha inclusive. Conferir no jogo se lá o `UnitPosition` funciona; se sim, parar só em masmorra e raide | `Map/Minimap/Core.lua` (`ns.Engine`) | R65 (`docs/r65/V2.md`) |
| **`UI.Quantity` com opção de lote inteiro** (tira o `SetQty` do vendedor) | `Widgets/`, `Vendor/` | R65 (`docs/r65/I.md`) |
| **18 chaves de texto que ninguém lê** fora de Hub, Map e Groups (lista em `docs/r65/K.md`; `python -I tools/check_strings.py --all`): conferir e apagar | vários | R65 (HUB-06) |
| **Arte definitiva a gerar** (o usuário): a lista por prioridade está em `temp/prompts/icons/PENDENTES.md` (12 folhas: 83, 84, 82, 57-b, 85, 76, 75, 81, 78, 86, 73, 79; todas já no `SHEETS` do importador). Desde o R65 nada do que elas cobrem usa arte do jogo: há provisórios pintados | `temp/prompts/icons/` | R65 (`docs/r65/L.md`) |
| **Arte do jogo ainda sem prompt**: moeda nas bolsas (`Hub/Bags/Item.lua`, pode usar a moeda da 57-b), coroa de líder e ícone de combate dos quadros (`UnitFrames/Elements.lua`), humor do ajudante (`Hub/Reminders.lua`) | vários | R65 (`docs/r65/L.md`) |


## Médias

| Item | Onde ficaria | Origem |
|---|---|---|
| **Mover janelas**: modo "destravar" que destaca as janelas que podem ser movidas, cadeado para restaurar, mover fora da lista com Alt (cuidado com as protegidas) | `Hub/Mover/` | `hub/MELHORIAS.md` 3 e 12 |
| **Bolsas: juntar meias pilhas** ao abrir, e **mandar o resultado da busca** para o correio, o banco, a troca ou o vendedor (um item por vez, espaçado, nunca em combate) | `Hub/Bags/` | `ANALISE-DAYLIGHTUI.md` 2.10 |
| **Perfil por personagem**: hoje as opções são da conta, com perfis nomeados para trocar à mão | `Settings/Profiles.lua` | `hub/MELHORIAS.md` 5 e 12 |
| **Ouro do dia num registro só** (o Ledger; o `gold.days` sai) | `Hub/Gold.lua`, `Hub/Ledger.lua` | HUB-08 |
| **Ajudantes repetidos fora das janelas próprias** (cor de classe, "há N dias", `pcall` com aviso): migrar para `F.ClassColor`/`F.Ago`/`F.Try` onde o `A.md` listou (Bestiary, Hub, Map, Groups, Settings) | vários | R65 (`docs/r65/A.md` seção 4) |

## Grandes (planejar à parte)

| Item | Origem |
|---|---|
| **Ideias do EllesmereUI** (lista por valor em `ANALISE-ELLESMEREUI.md` 6; o marcador do `/way` no mundo saiu no R65): nível e durabilidade nos espaços do personagem, grau antigo nas barras, destinatários do correio pela guilda e pelos amigos, "Recentes" e "atribuir categoria" nas bolsas, ações rápidas nas bolsas | `ANALISE-ELLESMEREUI.md` 6 |
| **Construções de talentos com nome** e o texto de carregamento do jogo | `ANALISE-DAYLIGHTUI.md` 3 |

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
