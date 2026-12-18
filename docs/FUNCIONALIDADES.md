# Funcionalidades: inventário e roteiro de teste

Esta lista é o contrato de que nada se perde ao juntar o ForeverHub, o ForeverMap e o ForeverGroups no ForeverUI. Ela também é o roteiro de teste no jogo para cada fase: cada linha diz onde está no código, como acionar e o que deve acontecer.

- **Status:** ⬜ não testado · ✅ funciona · ❌ quebrado · ➖ não se aplica nesta fase.
- **Origem:** `Hub/` = `!ForeverHub`, `Map/` = `ForeverMap`, `Groups/` = `ForeverGroups`, sempre com arquivo:linha.
- **Chaves das opções:** `db.` = `ForeverUIDB.hub` (era `ForeverHubDB`), `mapDB.` = `ForeverUIDB.map` (`ForeverMapDB`), `mapChar.` = `ForeverUICharDB.map` (`ForeverMapCharDB`), `fgDB.` = `ForeverUIDB.groups` (`ForeverGroupsDB`), `fgChar.` = `ForeverUICharDB.groups` (`ForeverGroupsCharDB`). Entre parênteses, o padrão e a faixa quando há.
- "(recarregar)" quer dizer que a opção só vale depois de `/reload`.

## Bolsas e banco

| ID | Funcionalidade | Origem (arquivo:linha) | Como acionar | Como testar no jogo | Status |
|---|---|---|---|---|---|
| BAG-01 | Inventário numa janela só, no lugar das bolsas da Blizzard | `Hub/Bags/Container.lua:885`, `Hub/Bags/Blizzard.lua:63` | Tecla B, clique na mochila ou `/foui bags` | Apertar B → abre uma janela com todas as bolsas; apertar de novo → fecha. As bolsas da Blizzard não aparecem | ⬜ |
| BAG-02 | Abre e fecha junto com o jogo (mercador, correio, troca, teclas da barra de bolsas) | `Hub/Bags/Blizzard.lua:50` | Automático | Falar com um mercador → o inventário abre junto; fechar o mercador → fecha | ⬜ |
| BAG-03 | Banco numa janela própria | `Hub/Bags/Container.lua:885`, `Hub/Bags/Blizzard.lua:105` | Falar com um banqueiro | Abrir o banco → abre a janela "Banco" do addon; a da Blizzard fica invisível; fechar o banco → fecha | ⬜ |
| BAG-04 | Banco offline (longe do banqueiro) | `Hub/Bags/Container.lua:1036`, `Hub/Bags/Data.lua:310` | `/foui bank` | Longe do banco → abre o banco com título "(offline)"; os itens só mostram dica, não podem ser usados | ⬜ |
| BAG-05 | Botão para usar a janela de banco da Blizzard | `Hub/Bags/Container.lua:990`, `Hub/Bags/Blizzard.lua:82` | Botão no rodapé do banco | No banco, clicar → abre a janela original da Blizzard | ⬜ |
| BAG-06 | Comprar espaço de bolsa no banco | `Hub/Bags/Container.lua:423`, `:435`, `Hub/Bags/Blizzard.lua:95` | Botão "Comprar espaço" no banco | Passar o mouse → mostra o custo (vermelho sem dinheiro); clicar → explica e abre o banco da Blizzard; comprar → volta para a janela do addon | ⬜ |
| BAG-07 | Depositar reagentes no banco | `Hub/Bags/Container.lua:941`, `:1094` | Ícone de erva na barra do banco ou `/foui deposit` | No banco com tecido/ervas na bolsa → vão para o banco; sem nenhum → mensagem "nada para depositar" | ⬜ |
| BAG-08 | Busca nas bolsas (nome, tipo; `q:` qualidade, `t:` tipo, `lvl:` nível, `!` nega) | `Hub/Bags/Container.lua:910`, `Hub/Bags/Search.lua:5`, `:155` | Caixa de busca no topo | Digitar "linho" → só ele fica aceso; `q:epic`, `lvl:>20`, `!t:armor` também filtram | ⬜ |
| BAG-09 | Organizar itens | `Hub/Bags/Container.lua:934`, `:1063` | Botão da vassoura (inventário e banco) | Clicar → itens reorganizados, com som | ⬜ |
| BAG-10 | Barra de bolsas: mostrar/esconder, esconder uma bolsa, arrastar bolsa | `Hub/Bags/Container.lua:927`, `:836`, `:783`, `:824` · `db.bags.showBagBar`, `db.bags.hiddenBags` | Ícone de bolsa no título | Clicar → aparece a barra; clicar numa bolsa → os espaços dela somem/voltam; arrastar uma bolsa → pega a bolsa | ⬜ |
| BAG-11 | Bolsas de profissão em grupo próprio e com espaços coloridos | `Hub/Bags/Container.lua:133`, `Hub/Bags/Item.lua:63`, `Hub/Bags/Data.lua:164` | Automático | Com aljava/bolsa de ervas → os espaços dela ficam num grupo separado e tingidos | ⬜ |
| BAG-12 | Contador de espaços livres (normais e, em verde, de profissão), vermelho quando pouco, "Bolsas cheias!" | `Hub/Bags/Container.lua:341` | Rodapé | Encher as bolsas → número fica vermelho e, sem espaço, aparece "Bolsas cheias!" | ⬜ |
| BAG-13 | Dinheiro guardado no banco no rodapé | `Hub/Bags/Container.lua:373`, `Hub/Bags/Data.lua:112` | Rodapé do banco | Abrir o banco → aparece o valor guardado (quando o cliente tem) | ⬜ |
| BAG-14 | Ver bolsas e banco de outro personagem | `Hub/Bags/Container.lua:687`, `:667` | Clique no retrato da janela | Clicar → menu com os personagens; escolher um → mostra os itens dele (offline) | ⬜ |
| BAG-15 | Apagar um personagem salvo | `Hub/Bags/Container.lua:719`, `Hub/Bags/Data.lua:329` | Menu do retrato, linha vermelha "Apagar" | Apagar um alt → some do menu e das contagens na dica | ⬜ |
| BAG-16 | Dica do ouro: ouro de cada personagem e total | `Hub/Bags/Container.lua:733` | Mouse no ouro do rodapé | Passar o mouse → lista de personagens com ouro e o total | ⬜ |
| BAG-17 | Moedas no rodapé (as marcadas "Mostrar na mochila") | `Hub/Bags/Container.lua:572`, `Hub/Bags/Data.lua:494` | Automático | Marcar uma moeda na aba de moedas → ela aparece ao lado do ouro com a quantidade | ⬜ |
| BAG-18 | Menu de moedas e atalho para a aba de moedas | `Hub/Bags/Container.lua:476`, `:540`, `Hub/Bags/Data.lua:554` | Clique direito no ouro ou numa moeda; clique esquerdo na moeda | Marcar uma moeda no menu → aparece no rodapé; acima do limite → aviso; clique esquerdo → abre a aba de moedas | ⬜ |
| BAG-19 | Quantos de cada item cada personagem tem, na dica | `Hub/Bags/Tooltip.lua:51` · `db.bags.tooltipCounts` | Mouse num item | Item que um alt também tem → linhas "Nome: bolsas X, banco Y" | ⬜ |
| BAG-20 | Marca de qualidade (borda colorida) | `Hub/Bags/Item.lua:561` · `db.bags.qualityBorder` | Automático | Item verde/azul → borda da cor | ⬜ |
| BAG-21 | Marca de item de missão (moldura dourada) e "!" em item que inicia missão | `Hub/Bags/Item.lua:98`, `:111` · `db.bags.questIcon` | Automático | Item de missão → moldura dourada; item que começa missão → "!" no canto | ⬜ |
| BAG-22 | Marca de lixo (ícone escuro e moeda) | `Hub/Bags/Item.lua:117` · `db.bags.junkIcon` | Automático | Item cinza → moeda dourada no canto | ⬜ |
| BAG-23 | Item inutilizável em vermelho | `Hub/Bags/Item.lua:128`, `:229` · `db.bags.unusable` | Automático | Arma que a classe não usa → ícone avermelhado | ⬜ |
| BAG-24 | Brilho em item novo (some ao passar o mouse) | `Hub/Bags/Item.lua:134`, `:179`, `:339` · `db.bags.newGlow` | Automático | Saquear algo → o espaço pulsa; passar o mouse → para | ⬜ |
| BAG-25 | Nível do item no canto dos equipamentos | `Hub/Bags/Item.lua:152`, `:210` · `db.bags.itemLevel` | Automático | Equipamento → número no canto de cima | ⬜ |
| BAG-26 | "BoE" em equipamento que vincula ao equipar | `Hub/Bags/Item.lua:152`, `:217` · `db.bags.boe` | Automático | Item "vincula ao equipar" → "BoE" no canto de baixo | ⬜ |
| BAG-27 | % de melhoria sobre o equipado | `Hub/Bags/Item.lua:160`, `:264`, `Hub/Upgrade.lua:304` · `db.bags.upgrade` | Automático | Peça melhor que a vestida → "+12%" verde; pior → vermelho; espaço vazio → "novo" | ⬜ |
| BAG-28 | Marca "vale desencantar" (encantadores) | `Hub/Bags/Item.lua:164`, `Hub/Disenchant.lua:280` · `db.bags.disenchantMark` | Automático | Com Encantamento, verde que não é melhoria → ícone de desencantar no canto | ⬜ |
| BAG-29 | Recarga nos itens de uso | `Hub/Bags/Item.lua:484` | Automático | Usar uma poção → o espaço mostra a recarga | ⬜ |
| BAG-30 | Alt+clique marca como lixo (ou guarda um cinza para nunca vender) | `Hub/Bags/Item.lua:347`, `Hub/Bags/Merchant.lua:107` · `db.bags.junkMarked`, `db.bags.junkKeep` | Alt+clique esquerdo num item | Item branco → chat "marcado como lixo" e a moeda aparece; item cinza → "guardado"; de novo desfaz | ⬜ |
| BAG-31 | Itens offline aceitam clique com tecla (Shift linka, Ctrl prova) | `Hub/Bags/Item.lua:506` | Shift+clique no banco offline | Shift+clique → link do item no chat | ⬜ |
| BAG-32 | Dica nos espaços do banco principal e do chaveiro | `Hub/Bags/Item.lua:324`, `Hub/Bags/Data.lua:45` | Mouse | Passar o mouse num item do banco principal ou numa chave → dica normal | ⬜ |
| BAG-33 | Botão de opções na janela | `Hub/Bags/Container.lua:946` | Engrenagem no título | Clicar → abre as opções na página Bolsas | ⬜ |
| BAG-34 | Posição das janelas salva | `Hub/Widgets.lua:33` · `db.bags.positions` | Arrastar pelo título | Mover a janela, `/reload` → abre no mesmo lugar | ⬜ |
| BAG-35 | Botão para abrir caixas, mariscos e sacos, um por clique, com contagem | `Hub/BagExtras.lua:70`, `:56`, `:48` · `db.qol.openBoxes` | Botão no rodapé | Com um marisco → aparece o botão com "1"; clicar abre; com mercador/banco/correio/troca abertos o botão some | ⬜ |
| BAG-36 | Munição equipada e fragmentos de alma no rodapé | `Hub/BagExtras.lua:112`, `:93` · `db.qol.ammo` | Automático | Caçador com arco → número de flechas no rodapé; bruxo → fragmentos | ⬜ |
| BAG-37 | Aviso no chat quando munição/fragmentos acabam | `Hub/BagExtras.lua:101` · `db.qol.ammoWarn`, `db.qol.ammoLow` (200) | Automático | Ficar abaixo de 200 flechas → aviso no chat uma vez | ⬜ |
| BAG-38 | Opção: ligar o módulo de bolsas (recarregar) | `Hub/Options.lua:310` · `db.modules.bags` | Opções > Bolsas | Desligar e recarregar → voltam as bolsas da Blizzard | ⬜ |
| BAG-39 | Opção: colunas do inventário e do banco | `Hub/Options.lua:317`, `:318` · `db.bags.columns` (12, 6-24), `db.bags.bankColumns` (16, 6-30) | Opções > Bolsas | Mudar para 8 → janela fica mais estreita na hora | ⬜ |
| BAG-40 | Opção: tamanho dos itens e espaço entre eles | `Hub/Options.lua:319`, `:320` · `db.bags.itemScale` (1, 0.5-1.5), `db.bags.spacing` (2, 0-8) | Opções > Bolsas | Mudar → ícones maiores/menores e mais/menos espaço | ⬜ |
| BAG-41 | Opção: aviso de pouco espaço | `Hub/Options.lua:321` · `db.bags.lowSpace` (4, 0-10) | Opções > Bolsas | Pôr 10 → contador fica vermelho com 10 livres | ⬜ |
| BAG-42 | Opção: inverter ordem, separar profissão, colorir profissão | `Hub/Options.lua:322-326` · `db.bags.reverseBags`, `db.bags.splitBags`, `db.bags.colorBags` | Opções > Bolsas | Cada uma muda a janela na hora | ⬜ |
| BAG-43 | Opção: marcas (qualidade, nível, lixo, missão, inutilizável, novo, BoE) | `Hub/Options.lua:329-337` · `db.bags.qualityBorder`, `itemLevel`, `junkIcon`, `questIcon`, `unusable`, `newGlow`, `boe` | Opções > Bolsas | Desligar cada uma → a marca some na hora | ⬜ |
| BAG-44 | Opção: comparar com o equipado, só melhorias, modo (atributos ou nível) | `Hub/Options.lua:341-348` · `db.bags.upgrade`, `db.bags.upgradeOnly`, `db.bags.upgradeMode` ("stats") | Opções > Bolsas | "Só melhorias" → somem os números vermelhos; modo "nível" → compara só o nível | ⬜ |
| BAG-45 | Opção: módulo de desencantar, marca na bolsa, marca também sem Encantamento | `Hub/Options.lua:353-355` · `db.modules.disenchant`, `db.bags.disenchantMark`, `db.bags.disenchantMarkAlways` | Opções > Bolsas | "Também sem Encantamento" → a marca aparece num personagem sem a profissão | ⬜ |
| BAG-46 | Opção: contagem na dica, abrir caixas, munição, aviso de munição | `Hub/Options.lua:368-371` · `db.bags.tooltipCounts`, `db.qol.openBoxes`, `db.qol.ammo`, `db.qol.ammoWarn` | Opções > Bolsas | Desligar cada uma → some o item correspondente | ⬜ |

## Vendedor e automações

| ID | Funcionalidade | Origem (arquivo:linha) | Como acionar | Como testar no jogo | Status |
|---|---|---|---|---|---|
| VEND-01 | Vende o lixo ao abrir o mercador, em lotes pequenos | `Hub/Bags/Merchant.lua:309`, `:67` · `db.merchant.autoSell` | Abrir um mercador | Com lixo na bolsa → o lixo é vendido e o chat mostra quantos e o total | ⬜ |
| VEND-02 | Botão "Vender lixo" no rodapé, com o valor na dica | `Hub/Bags/Container.lua:961`, `:447` · `db.bags.sellJunkButton` | Botão no rodapé (só no mercador com lixo) | Desligar a venda automática, abrir mercador → botão aparece; clicar vende | ⬜ |
| VEND-03 | Conserta ao abrir o mercador | `Hub/Bags/Merchant.lua:280`, `:268` · `db.merchant.autoRepair` | Abrir ferreiro | Com armadura gasta → conserta e mostra o custo; sem dinheiro → aviso | ⬜ |
| VEND-04 | Usa o dinheiro da guilda primeiro | `Hub/Bags/Merchant.lua:289` · `db.merchant.guildRepair` | Abrir ferreiro numa guilda que paga | Chat "consertado com o dinheiro da guilda"; sem permissão → usa o seu | ⬜ |
| VEND-05 | Reabastece os itens da lista ao abrir o mercador | `Hub/Bags/Merchant.lua:210`, `:157`, `:184` · `db.merchant.restockEnabled`, `db.merchant.restock` | Abrir mercador que vende o item | Lista "Flecha: 1000" com 400 na bolsa → compra o que falta (em pilhas) e mostra no chat | ⬜ |
| VEND-06 | Ordem: vender, consertar, reabastecer | `Hub/Bags/Merchant.lua:309` | Abrir mercador | O dinheiro do lixo aparece antes do conserto no chat | ⬜ |
| VEND-07 | Shift ao abrir o mercador pula tudo | `Hub/Bags/Merchant.lua:310` | Segurar Shift ao falar com o mercador | Nada é vendido, consertado nem comprado | ⬜ |
| VEND-08 | Janela de reabastecimento: soltar item para adicionar | `Hub/Bags/Restock.lua:169`, `:193` | `/foui restock` ou botão nas opções | Arrastar uma pilha de flechas para o espaço do topo → nova linha com a pilha como quantidade | ⬜ |
| VEND-09 | Quantidade a manter (Enter aplica, 0 remove) e quanto a bolsa tem | `Hub/Bags/Restock.lua:50`, `:110`, `:134` | Caixa de número na linha | Digitar 500 + Enter → salva; digitar 0 → linha some | ⬜ |
| VEND-10 | Botão remover na linha | `Hub/Bags/Restock.lua:85` | Botão X na linha | Clicar → item sai da lista | ⬜ |
| VEND-11 | Liga/desliga o reabastecimento automático pela janela | `Hub/Bags/Restock.lua:226` · `db.merchant.restockEnabled` | Caixa no rodapé da janela | Desmarcar → abrir mercador não compra | ⬜ |
| VEND-12 | "Comprar agora" | `Hub/Bags/Restock.lua:231`, `Hub/Bags/Merchant.lua:232` | Botão no rodapé (no mercador) | Com automático desligado, clicar → compra o que falta; nada faltando → aviso | ⬜ |
| VEND-13 | Opções: vender lixo, botão de lixo, consertar, guilda, reabastecer, abrir janela | `Hub/Options.lua:377-384` · chaves acima | Opções > Vendedor | Cada caixa liga/desliga o passo correspondente | ⬜ |
| VEND-14 | Saque mais rápido (com saque automático) | `Hub/Automation.lua:97` · `db.automation.fasterLoot` | Saquear um corpo | Tudo é pego de uma vez, sem a janela piscar | ⬜ |
| VEND-15 | Aviso de limite de item único no saque | `Hub/Automation.lua:77`, `:42` · `db.automation.lootLimit` | Saquear item "Único (N)" que não cabe | Chat explica quantos tem, o limite e por que ficou | ⬜ |
| VEND-16 | Aceita ressurreição (não de quem está em combate nem em Zul'Gurub) | `Hub/Automation.lua:119` · `db.automation.autoRes` | Receber ressurreição | Morrer, alguém fora de combate ressuscita → aceita sozinho | ⬜ |
| VEND-17 | Esconde os erros vermelhos repetitivos (mantém os importantes) | `Hub/Automation.lua:142`, `:150` · `db.automation.hideErrors` | Automático | Usar habilidade sem fúria → sem texto vermelho; bolsa cheia → aviso continua | ⬜ |

## Mover janelas

| ID | Funcionalidade | Origem (arquivo:linha) | Como acionar | Como testar no jogo | Status |
|---|---|---|---|---|---|
| MOV-01 | Arrastar janelas da Blizzard (lista em FrameList) | `Hub/Mover/Mover.lua:125`, `:192`, `Hub/Mover/FrameList.lua:1` | Arrastar a janela | Abrir o personagem (C) e arrastar → a janela vai junto | ⬜ |
| MOV-02 | Também as janelas que carregam depois (talentos, profissões, leilão...) | `Hub/Mover/Mover.lua:240`, `:269` | Abrir a janela | Abrir Talentos pela primeira vez → também arrasta | ⬜ |
| MOV-03 | Escala com Ctrl+roda | `Hub/Mover/Mover.lua:148` · `db.mover.scaling` (recarregar) | Ctrl+roda sobre a janela | A janela cresce/diminui sem pular do lugar | ⬜ |
| MOV-04 | Shift+clique direito restaura uma janela | `Hub/Mover/Mover.lua:133`, `:105` | Shift+clique direito | Volta para a posição e escala do jogo | ⬜ |
| MOV-05 | Posição mantida mesmo quando o jogo reposiciona | `Hub/Mover/Mover.lua:207`, `:69` | Automático | Mover o Livro de feitiços, abrir outra janela ao lado → não volta | ⬜ |
| MOV-06 | Salvar posições: desligado, na sessão ou sempre | `Hub/Options.lua:550`, `Hub/Mover/Mover.lua:291`, `:93` · `db.mover.save` ("session"), `db.mover.positions` | Opções > Janelas | "Sempre" + `/reload` → janela continua onde estava; "Sessão" → volta ao padrão | ⬜ |
| MOV-07 | Tecla exigida para arrastar | `Hub/Options.lua:556`, `Hub/Mover/Mover.lua:49` · `db.mover.modifier` ("NONE") | Opções > Janelas | Escolher Alt → só arrasta segurando Alt | ⬜ |
| MOV-08 | Restaurar todas as janelas (fora de combate) | `Hub/Options.lua:564`, `Hub/Mover/Mover.lua:277` | Botão nas opções ou `/foui reset` | Todas voltam ao padrão e chat confirma | ⬜ |
| MOV-09 | Opção: ligar o módulo de mover (recarregar) | `Hub/Options.lua:548` · `db.modules.mover` | Opções > Janelas | Desligar + recarregar → janelas não arrastam | ⬜ |

## Erros

| ID | Funcionalidade | Origem (arquivo:linha) | Como acionar | Como testar no jogo | Status |
|---|---|---|---|---|---|
| ERR-01 | Captura em silêncio os erros de Lua, também os de outros addons ao carregar | `Hub/Errors/Grabber.lua:103`, `:176` | Automático | `/foui test` → nenhuma janela vermelha do jogo; erro fica guardado | ⬜ |
| ERR-02 | Erro repetido só soma (x5); pausa quando há erros demais | `Hub/Errors/Grabber.lua:113`, `:135` | Automático | Repetir `/foui test` → contador "x2, x3" na janela | ⬜ |
| ERR-03 | Também ações bloqueadas e avisos de Lua | `Hub/Errors/Grabber.lua:194`, `:198` | Automático | Quando um addon é bloqueado → aparece "[addon] tentou chamar a função protegida..." | ⬜ |
| ERR-04 | Esconde a janela de erros da Blizzard (recarregar) | `Hub/Errors/Grabber.lua:249` · `db.errors.suppressBlizzard` | Opções > Janelas | Com a opção ligada → erro não abre a janela do jogo | ⬜ |
| ERR-05 | Janela de erros | `Hub/Errors/Window.lua:101`, `:279` | `/foui errors`, `/foui bugs`, clique esquerdo no botão do minimapa | Abre a janela com o último erro; de novo fecha | ⬜ |
| ERR-06 | Abas Sessão, Anterior, Todas | `Hub/Errors/Window.lua:106` | Botões no topo | "Anterior" → erros da sessão passada | ⬜ |
| ERR-07 | Filtro por addon, com a contagem de cada um | `Hub/Errors/Window.lua:125`, `Hub/Errors/Grabber.lua:275` | Botão "Addon" | Escolher um addon → só os erros dele | ⬜ |
| ERR-08 | Mostrar variáveis locais | `Hub/Errors/Window.lua:149` · `db.errors.showLocals` | Caixa "Locais" | Marcar → o texto ganha as variáveis | ⬜ |
| ERR-09 | Navegar entre erros | `Hub/Errors/Window.lua:196`, `:202` | Botões < e > | Muda o erro e o "2 / 5" | ⬜ |
| ERR-10 | Copiar um erro e copiar todos | `Hub/Errors/Window.lua:218`, `:229` | Botões "Copiar" e "Copiar todos" | Abre o texto já selecionado; Ctrl+C copia | ⬜ |
| ERR-11 | Ignorar um erro conhecido (some e não volta) | `Hub/Errors/Window.lua:238`, `Hub/Errors/Grabber.lua:303` · `db.errors.ignored` | Botão "Ignorar" | Ignorar o erro do teste, `/foui test` → não é mais guardado | ⬜ |
| ERR-12 | Voltar a pegar os ignorados | `Hub/Errors/Window.lua:331`, `Hub/Errors/Grabber.lua:317` | `/foui errors unignore` | Chat diz quantos; `/foui test` volta a ser guardado | ⬜ |
| ERR-13 | Limpar todos | `Hub/Errors/Window.lua:211` | Botão "Limpar" | Lista fica vazia e chat confirma | ⬜ |
| ERR-14 | Aviso no chat com link `[Erros]` (no máximo 1 a cada 2 s) | `Hub/Errors/Window.lua:290`, `:306`, `:323` · `db.errors.chat` | Automático | `/foui test` → linha no chat; clicar no link → abre o erro | ⬜ |
| ERR-15 | Som ao pegar erro | `Hub/Errors/Window.lua:311` · `db.errors.sound` | Opções > Janelas | Ligar, `/foui test` → toca o som de aviso | ⬜ |
| ERR-16 | Abrir a janela sozinho num erro novo | `Hub/Errors/Window.lua:314` · `db.errors.popup` | Opções > Janelas | Ligar, `/foui test` → janela abre | ⬜ |
| ERR-17 | Erros do carregamento avisados no login | `Hub/Errors/Window.lua:348` | Automático | Com erro ao carregar → chat "N erros nesta sessão - /foui errors" | ⬜ |
| ERR-18 | Opções: ligar o módulo (recarregar) e botão "Abrir janela" | `Hub/Options.lua:569`, `:574` · `db.modules.errors` | Opções > Janelas | Botão abre a janela de erros | ⬜ |

## Chat

| ID | Funcionalidade | Origem (arquivo:linha) | Como acionar | Como testar no jogo | Status |
|---|---|---|---|---|---|
| CHAT-01 | Botão de copiar em cada janela de chat | `Hub/Chat.lua:106`, `:98` · `db.chat.copyButton` | Botão no canto do chat (ou `/foui copychat`) | Clicar → abre o texto do chat, sem cores, pronto para Ctrl+C | ⬜ |
| CHAT-02 | Endereços da web viram links | `Hub/Chat.lua:161`, `:149` · `db.chat.urls` | Automático | Alguém escreve "www.site.com" → link; clicar abre o endereço para copiar | ⬜ |
| CHAT-03 | Dica ao passar o mouse em links (item, feitiço, missão...) | `Hub/ChatFrames.lua:40` · `db.chat.tooltips` | Mouse no link | Passar o mouse num item do chat → dica aparece sem clicar | ⬜ |
| CHAT-04 | Ícone, nível e melhoria ao lado dos links de itens | `Hub/Chat.lua:178`, `:206` · `db.chat.itemInfo` | Automático | Link de arma no chat → ícone antes, "(25)" e "+8%" depois; Shift+clique ainda cola o link | ⬜ |
| CHAT-05 | Termos do WoW viram links com o significado (LFM, LoS, RFC, WTS...) | `Hub/ChatTerms.lua:179`, `:187` · `db.chat.terms` | Mouse no termo | "LFM RFC" → passar o mouse mostra "procura mais" e o nome da masmorra no idioma do jogo | ⬜ |
| CHAT-06 | Clique no termo mantém a explicação aberta; outro clique fecha | `Hub/ChatTerms.lua:227` | Clique no termo | Clicar → janela de link fica; clicar de novo → fecha | ⬜ |
| CHAT-07 | Canais abreviados (`[2. Comércio - Cidade]` vira `[C]`) | `Hub/ChatFrames.lua:107`, `:120` · `db.chat.shortChannels` | Automático | Mensagem no Comércio → aparece `[C]` | ⬜ |
| CHAT-08 | Ícone da classe e nível antes do nome de quem fala | `Hub/ChatNames.lua:63`, `:98` · `db.chat.playerInfo` | Automático | Alguém do grupo fala → ícone da classe e nível antes do nome | ⬜ |
| CHAT-09 | Destaque do seu nome e de palavras escolhidas (laranja) | `Hub/Chat.lua:292`, `:243` · `db.chat.highlight`, `db.chat.keywords` | Opções > Chat (caixa de palavras, separar por vírgula) | Pôr "tanque"; alguém escreve "tanque" → palavra em laranja | ⬜ |
| CHAT-10 | Som do destaque (no máximo 1 a cada 2 s) | `Hub/Chat.lua:303` · `db.chat.highlightSound` | Automático | Seu nome no chat → toca um som | ⬜ |
| CHAT-11 | Últimas linhas voltam depois de `/reload` e login | `Hub/ChatFrames.lua:181`, `:209` · `db.chat.history` (`db.chatHistory`) | Automático | Conversar, `/reload` → as linhas continuam no chat | ⬜ |
| CHAT-12 | O que foi digitado volta (setas) | `Hub/ChatFrames.lua:230`, `:242` · `db.chatTyped` | Automático | Digitar algo, `/reload`, abrir o chat e apertar ↑ → aparece | ⬜ |
| CHAT-13 | Setas ↑ ↓ sem Alt | `Hub/ChatFrames.lua:255`, `:344` · `db.chat.arrows` | Na caixa de digitar | Apertar ↑ → volta a última linha, sem segurar Alt | ⬜ |
| CHAT-14 | Alt+clique no nome convida | `Hub/ChatFrames.lua:268` · `db.chat.altInvite` | Alt+clique num nome | Convite enviado ao jogador | ⬜ |
| CHAT-15 | Saque compacto ("+ [Linho] x3", dinheiro e saque do grupo) | `Hub/ChatLoot.lua:89`, `:59` · `db.chat.compactLoot` | Automático | Saquear 3 linhos → "+ [Linho] x3"; alguém do grupo → "Nome: [item]" | ⬜ |
| CHAT-16 | Barra de canais na linha das abas (só os canais disponíveis) | `Hub/ChatBar.lua:177`, `:22` · `db.chat.channelBar` | Automático | Entrar num grupo → aparece a letra do Grupo; sair → some | ⬜ |
| CHAT-17 | Clique numa letra abre a aba só daquele canal | `Hub/ChatBar.lua:68`, `Hub/ChatTabs.lua:288` | Clique na letra | Clicar "G" → abre aba "Guilda" ao lado de Geral, com o que foi dito | ⬜ |
| CHAT-18 | Botão "+" no chat com menu de canais (marca os que já têm aba) | `Hub/ChatTabs.lua:355`, `:375` · `db.chat.filterButton` | Botão no canto do chat | Escolher "Sussurros" → abre a aba; de novo → seleciona a existente | ⬜ |
| CHAT-19 | A aba nova já vem com as últimas linhas daquele canal | `Hub/ChatTabs.lua:259`, `:107` | Abrir uma aba de canal | A aba "Comércio" já mostra as mensagens recentes do Comércio | ⬜ |
| CHAT-20 | Abas lembradas por personagem e seguem o canal se o número mudar | `Hub/ChatTabs.lua:170`, `:202` · `db.chatTabs` | Automático | Entrar nos canais em outra ordem → a aba continua com o canal certo | ⬜ |
| CHAT-21 | Aviso quando todas as janelas de chat estão em uso | `Hub/ChatTabs.lua:308` | Abrir muitas abas | Chat avisa e nenhuma aba é apagada | ⬜ |
| CHAT-22 | Esconder os botões laterais do chat (recarregar) | `Hub/ChatFrames.lua:286`, `:376` · `db.chat.hideButtons` | Opções > Chat | Ligado → sem botões de menu/canal/voz ao lado do chat | ⬜ |
| CHAT-23 | Visual do chat: abas numa faixa escura, janela e caixa na mesma caixa (recarregar) | `Hub/ChatSkin.lua:86`, `:203`, `:387` · `db.chat.skin` | Opções > Chat | Aba selecionada em dourado, borda dourada fina em volta do chat | ⬜ |
| CHAT-24 | Borda da caixa de digitar na cor do canal | `Hub/ChatSkin.lua:117` | Abrir a caixa de digitar | /g → borda verde; /p → azul | ⬜ |
| CHAT-25 | Janelas de sussurro abertas depois recebem tudo isso | `Hub/ChatFrames.lua:366` | Receber sussurro em janela própria | A nova janela tem botão de copiar, "+" e visual | ⬜ |
| CHAT-26 | Opções de leitura, destaque, comodidades e visual | `Hub/Options.lua:434-482` · chaves `db.chat.*` | Opções > Chat | Cada caixa liga/desliga o item correspondente | ⬜ |

## Missões

| ID | Funcionalidade | Origem (arquivo:linha) | Como acionar | Como testar no jogo | Status |
|---|---|---|---|---|---|
| QST-01 | Nível da missão antes do nome, na cor da dificuldade, no rastreador | `Hub/Quests.lua:45`, `:88` · `db.qol.questLevels` | Automático | Acompanhar uma missão → "[16] Nome" colorido no rastreador | ⬜ |
| QST-02 | O mesmo no registro de missões | `Hub/Quests.lua:58`, `:74` | Abrir o registro (L) | Missões com "[nível]" na cor certa | ⬜ |
| QST-03 | XP das missões prontas ("Prontas +38%") na linha de experiência e na dica | `Hub/Quests.lua:129`, `Hub/Experience.lua:60` · `db.qol.readyXP` | Automático | Completar uma missão → linha de XP mostra "Prontas +X%" | ⬜ |
| QST-04 | Melhor recompensa: moeda na mais valiosa, "+12%" na melhor melhoria, linha no chat | `Hub/Quests.lua:258`, `:223`, `:315` · `db.qol.bestReward` | Entregar missão com escolha | Marcas nos botões de recompensa e resumo no chat | ⬜ |
| QST-05 | Na dica de um item, as missões que o pedem, com o progresso | `Hub/Quests.lua:192`, `:159` · `db.tooltip.questItem` | Mouse num item de missão | Dica mostra "Missão X: 3/8" (verde quando completo) | ⬜ |

## Correio

| ID | Funcionalidade | Origem (arquivo:linha) | Como acionar | Como testar no jogo | Status |
|---|---|---|---|---|---|
| MAIL-01 | "Pegar tudo" na caixa de entrada (se o jogo não tiver o próprio) | `Hub/Mail.lua:105`, `:72` · `db.qol.mailTakeAll` | Botão na caixa de correio | Com várias cartas → pega dinheiro e itens carta por carta | ⬜ |
| MAIL-02 | Pula contra-reembolso e o que não pode pegar (único, limite de ouro) | `Hub/Mail.lua:43`, `:67` | "Pegar tudo" | Carta com contra-reembolso fica; o resto é pego | ⬜ |
| MAIL-03 | Botão ao lado do destinatário com seus personagens e os recentes | `Hub/Mail.lua:159`, `:142`, `:125` · `db.qol.mailRecipients` | Aba Enviar | Clicar → menu com alts da mesma facção e últimos destinatários; escolher preenche | ⬜ |
| MAIL-04 | Último destinatário já preenchido e selecionado | `Hub/Mail.lua:195`, `:224` | Abrir aba Enviar | Nome do último aparece selecionado (digitar troca) | ⬜ |
| MAIL-05 | Opções do correio | `Hub/Options.lua:399`, `:400` | Opções > Vendedor | Desligar → botões somem | ⬜ |

## Personagem

| ID | Funcionalidade | Origem (arquivo:linha) | Como acionar | Como testar no jogo | Status |
|---|---|---|---|---|---|
| CHAR-01 | Nível do item no alto de cada espaço da janela do personagem | `Hub/ItemSlots.lua:72`, `:32` · `db.qol.slotLevels` | Abrir personagem (C) | Cada peça mostra o nível na cor da qualidade | ⬜ |
| CHAR-02 | O mesmo na janela de inspecionar | `Hub/ItemSlots.lua:77` | Inspecionar alguém | Peças do outro com o nível | ⬜ |
| CHAR-03 | Durabilidade (%) embaixo de cada espaço | `Hub/Durability.lua:37` · `db.durability.show` | Abrir personagem | Peça gasta mostra "45%" colorido | ⬜ |
| CHAR-04 | Aviso de durabilidade baixa (uma vez por queda) | `Hub/Durability.lua:128` · `db.durability.warn`, `db.durability.threshold` (20, 5-50) | Automático | Peça abaixo de 20% → aviso laranja no chat com o custo de reparo | ⬜ |
| CHAR-05 | Custo de reparo na dica de cada item danificado | `Hub/Durability.lua:109`, `:75` · `db.durability.repairCost` | Mouse num item gasto | Dica mostra "Reparo: 1g 20s" | ⬜ |
| CHAR-06 | Custo total de reparo na dica do ouro das bolsas | `Hub/Durability.lua:119` | Mouse no ouro | Linha com o custo total, mesmo longe do ferreiro | ⬜ |

## Lembretes

| ID | Funcionalidade | Origem (arquivo:linha) | Como acionar | Como testar no jogo | Status |
|---|---|---|---|---|---|
| REM-01 | Ícone de buff da classe faltando ou acabando (fora de combate) | `Hub/Reminders.lua:126`, `:35` · `db.qol.buffReminders` | Automático | Mago sem Intelecto Arcano → ícone acima do meio da tela, com tempo quando acabando | ⬜ |
| REM-02 | Clique no ícone lança a magia | `Hub/Reminders.lua:242` | Clique | Clicar → lança o buff em você e o ícone some | ⬜ |
| REM-03 | Lembra a variante usada por último (bênção, aura, aspecto, armadura, veneno) | `Hub/Reminders.lua:113`, `:396` | Automático | Paladino usa Bênção de Sabedoria → o lembrete passa a pedir essa | ⬜ |
| REM-04 | Ajudante: chamar, reviver, alimentar (caçador) e invocar o último demônio (bruxo) | `Hub/Reminders.lua:195` · `db.qol.petReminders` | Automático | Caçador sem ajudante → ícone de chamar; morto → reviver | ⬜ |
| REM-05 | Não pede demônio depois de Sacrifício Demoníaco | `Hub/Reminders.lua:186` | Automático | Bruxo sacrifica → nenhum lembrete de demônio | ⬜ |
| REM-06 | Felicidade do ajudante do caçador no quadro do pet | `Hub/Reminders.lua:358`, `:347` | Automático | Ajudante com fome → carinha muda no quadro do pet | ⬜ |
| REM-07 | Somem ao entrar em combate e voltam depois | `Hub/Reminders.lua:415` | Entrar em combate | Ícones somem; sair do combate → voltam | ⬜ |
| REM-08 | Shift+arrastar move os ícones | `Hub/Reminders.lua:258` | Shift+arrastar | Os ícones mudam de lugar | ⬜ |

## Brilho

| ID | Funcionalidade | Origem (arquivo:linha) | Como acionar | Como testar no jogo | Status |
|---|---|---|---|---|---|
| GLOW-01 | Luz no objeto que você vai usar: minério, ervas, missão, baús, boia, corpos com saque e outros | `Hub/Glow/Glow.lua:39`, `:80` · `db.glow.categories` ("outros" desligado) | Chegar perto do objeto | Perto de um veio de cobre → luz laranja sobre ele, com nome e ícone da ação | ⬜ |
| GLOW-02 | Estados: fraca fora de alcance, viva ao alcance, cinza quando o jogo recusa | `Hub/Glow/Effects.lua:5`, `Hub/Glow/Glow.lua:8` | Aproximar e afastar | Longe → fraca; perto → forte; erva acima da perícia → cinza | ⬜ |
| GLOW-03 | Objeto de missão com o progresso (3/8) | `Hub/QuestGlow.lua:111`, `Hub/Glow/Glow.lua:461` · `db.glow.questObjects` | Perto de objeto de missão | Luz dourada com "3/8" | ⬜ |
| GLOW-04 | Boia de pesca, até 60 m enquanto a linha está na água | `Hub/Glow/Glow.lua:30`, `:524`, `:1550` | Pescar | Lançar a linha longe → a boia brilha | ⬜ |
| GLOW-05 | Baús aprendidos pelo saque | `Hub/Glow/Glow.lua:508`, `:1542` · `db.glow.containers` | Saquear um baú | Depois de saquear, baús iguais ganham a cor de baú | ⬜ |
| GLOW-06 | Janela do brilho (páginas Aparência e Ajustes) | `Hub/Glow/Window.lua:643`, `:659` | `/foui glow` ou botão em Opções > Tela e brilho | Abre a janela; as abas no topo (desde a fase 3) trocam a página | ⬜ |
| GLOW-07 | Faixa de tipos: ligar/desligar cada tipo e escolher qual editar | `Hub/Glow/Window.lua:405`, `:682` · `db.glow.categories` | Faixa no topo | Desmarcar "Ervas" → ervas param de brilhar | ⬜ |
| GLOW-08 | Cor de cada tipo (clique escolhe, clique direito volta ao padrão) | `Hub/Glow/Window.lua:368` · `db.glow.colors` | Quadradinho de cor | Mudar a cor do minério → a luz muda na hora | ⬜ |
| GLOW-09 | Prévia 3D do objeto (arrastar gira, clique direito move, roda dá zoom) | `Hub/Glow/Preview.lua:290`, `:297` | Prévia na página Aparência | Arrastar → modelo gira; a luz passa pelos estados em ciclo | ⬜ |
| GLOW-10 | 15 efeitos (Aura, Sutil, Selo, Mira, Vórtice, Fenda, Chama, Tempestade, Feixe, Gêiser, Farol, Órbita, Espírito, Ondas, Faíscas) | `Hub/Glow/Window.lua:325`, `Hub/Glow/Effects.lua:349` · `db.glow.effect` ("aura") | Grade de efeitos | Escolher "Chama" → prévia e objeto real mudam | ⬜ |
| GLOW-11 | Tamanho, intensidade e altura da luz | `Hub/Glow/Window.lua:702-704` · `db.glow.size` (120, 40-300), `db.glow.intensity` (100, 30-150), `db.glow.offsetY` (-45, -200 a 200) | Controles deslizantes | Mudar → a luz muda | ⬜ |
| GLOW-12 | A luz passa atrás do personagem (silhueta) | `Hub/Glow/Window.lua:706` · `db.glow.silhouette` | Caixa | Ficar na frente do objeto → a luz não cobre o personagem | ⬜ |
| GLOW-13 | Some junto com a placa de nome | `Hub/Glow/Window.lua:711` · `db.glow.followAlpha` | Caixa | Objeto atrás de parede → a luz some com a placa | ⬜ |
| GLOW-14 | Nome e ícone acima da luz, tamanho do texto e fonte | `Hub/Glow/Window.lua:713-717`, `:211` · `db.glow.showName`, `showIcon`, `textSize` (100, 60-200), `font` ("game") | Caixas, controle e lista de fontes | Escolher Morpheus → o nome muda de fonte | ⬜ |
| GLOW-15 | Aparência para todos ou só para um tipo; botão "usar a geral" | `Hub/Glow/Window.lua:432`, `:695` · `db.glow.own` | Escolher o tipo na faixa e mudar | Mudar só "Baús" → os outros não mudam; "usar a geral" desfaz | ⬜ |
| GLOW-16 | Alcance | `Hub/Glow/Window.lua:733` · `db.glow.range` (15, 5-15) | Ajustes | Pôr 5 → só brilha bem perto | ⬜ |
| GLOW-17 | Direção (bem à frente, na frente, em volta) | `Hub/Glow/Window.lua:734` · `db.glow.arc` (2, 0-2) | Ajustes | "Bem à frente" → só o que está na frente acende | ⬜ |
| GLOW-18 | Modo exclusivo (o jogo só marca o que brilha; PNJs continuam com a tecla) | `Hub/Glow/Window.lua:736` · `db.glow.exclusive` | Ajustes | Ligado → caixa de correio sem marca, mas a tecla de interagir abre | ⬜ |
| GLOW-19 | Tecla de interagir | `Hub/Glow/Window.lua:471`, `Hub/Glow/Glow.lua:1354` | Botão "Tecla" (clicar e apertar a tecla) | Escolher F → F interage; tecla já usada → pede confirmação; em combate → aviso | ⬜ |
| GLOW-20 | Ignorar objeto pelo nome (botão, contagem; Shift+clique direito limpa) | `Hub/Glow/Window.lua:556`, `Hub/Glow/Glow.lua:1297`, `:1308` · `db.glow.ignored` | Botão "Ignorar alvo" ou `/foui glow ignore` | Mirar um objeto e ignorar → para de brilhar; de novo → volta | ⬜ |
| GLOW-21 | Ligar o brilho; "só a luz" (sem nome/ícone do addon) | `Hub/Glow/Window.lua:741-742` · `db.glow.enabled`, `db.glow.glowOnly` | Ajustes | "Só a luz" → fica a placa do jogo e a luz | ⬜ |
| GLOW-22 | Esconder em combate, em instâncias, quando recusado, sem a profissão | `Hub/Glow/Window.lua:767-770` · `db.glow.hideInCombat`, `hideInInstance`, `hideLocked`, `hideUntrained` (ligado) | Ajustes | Sem Mineração → minério não brilha (padrão) | ⬜ |
| GLOW-23 | Área recortada em volta do personagem (tamanho, altura, mostrar a área) | `Hub/Glow/Window.lua:774-776` · `db.glow.bodyScale` (100, 40-300), `db.glow.bodyShift` (0, -100 a 100) | Ajustes | "Mostrar" → aparece a área; mudar o tamanho → ela acompanha | ⬜ |
| GLOW-24 | Depuração do brilho | `Hub/Glow/Window.lua:750` · `db.glow.debug` | Ajustes ou `/foui glow debug` | Ligado → mensagens de depuração no chat | ⬜ |
| GLOW-25 | Restaurar padrões (pede confirmação) | `Hub/Glow/Window.lua:798` | Botão no rodapé da janela | Clicar 2 vezes → tudo volta ao padrão | ⬜ |
| GLOW-26 | Ajustes do jogo (alvo suave) devolvidos ao desligar e ao sair | `Hub/Glow/Glow.lua:293`, `:1490` · `db.glow.savedCVars` | Desligar o brilho ou sair | Desligar → as opções de alvo suave voltam como estavam | ⬜ |
| GLOW-27 | Brilho do jogo nos itens de missão mantido (mesmo após presets gráficos) | `Hub/Sparkles.lua:32`, `:44` · `db.sparkles.questLoot` | Automático | Trocar o preset gráfico → corpo com item de missão continua brilhando; desligar avisa que precisa reiniciar o jogo | ⬜ |
| GLOW-28 | Farol nas criaturas de missão (aura, estrela, marca) | `Hub/QuestGlow.lua:216`, `:373` · `db.sparkles.questMobs` | Automático | Criatura que a missão precisa → aura e marca de missão sobre ela | ⬜ |
| GLOW-29 | Progresso (3/8) ao lado da marca e feixe de luz | `Hub/QuestGlow.lua:238`, `:289` · `db.sparkles.questProgress`, `db.sparkles.questBeam` | Automático | Desligar o feixe → some a coluna de luz, a marca continua | ⬜ |
| GLOW-30 | Cor, tamanho e intensidade do farol | `Hub/QuestGlow.lua:270`, `Hub/Options.lua:536-541` · `db.sparkles.questColor` ("gold"), `questScale` (100, 60-160), `questIntensity` (50, 10-100) | Opções > Interface | Mudar a cor → o farol muda | ⬜ |
| GLOW-31 | Farol mais fraco quando outro jogador marcou a criatura | `Hub/QuestGlow.lua:369`, `:475` | Automático | Criatura atacada por outro → luz mais fraca | ⬜ |
| GLOW-32 | Opções: módulo de brilhos, botão da janela, brilho de missão, farol | `Hub/Options.lua:518-531`, `Hub/Glow/Window.lua:744-746` · `db.modules.sparkles` | Opções > Interface | Desligar o módulo → nenhuma luz nem farol | ⬜ |

## Informações (XP, durabilidade, desempenho, ouro)

| ID | Funcionalidade | Origem (arquivo:linha) | Como acionar | Como testar no jogo | Status |
|---|---|---|---|---|---|
| INFO-01 | Linha de experiência: nível, %, XP/h, tempo até o nível, descansado | `Hub/Experience.lua:105`, `:45` · `db.xp.show` | Automático | Matar algo → XP/h e tempo aparecem | ⬜ |
| INFO-02 | Dica da linha de experiência | `Hub/Experience.lua:85` | Mouse na linha | Mostra os detalhes, inclusive a XP das missões prontas | ⬜ |
| INFO-03 | Arrastar move; clique direito recomeça a contagem | `Hub/Experience.lua:121`, `:128` · `db.positions.ForeverHubExperience` | Arrastar / clique direito | Clique direito → XP/h zera | ⬜ |
| INFO-04 | Restaurar a posição da linha de XP | `Hub/Options.lua:418`, `Hub/Experience.lua:158` | Opções > Personagem | Volta ao lugar padrão | ⬜ |
| INFO-05 | Some no nível máximo | `Hub/Experience.lua:23` | Automático | Personagem no nível máximo → a linha não aparece | ⬜ |
| INFO-06 | Linha de desempenho: FPS e latência coloridos (pior entre casa e mundo) | `Hub/Performance.lua:299`, `:79` · `db.performance.show` | Automático | A linha mostra "60 fps 45 ms" em verde | ⬜ |
| INFO-07 | Escolher o que mostrar: FPS, latência, memória, relógio | `Hub/Options.lua:503-508` · `db.performance.fps`, `latency`, `memory` (desligado), `clock` (desligado) | Opções > Interface | Ligar o relógio → a hora aparece na linha | ⬜ |
| INFO-08 | Dica: média e mínimo de FPS, tempo por quadro, latência casa/mundo, banda, memória e CPU por addon | `Hub/Performance.lua:222`, `:119`, `:193` | Mouse na linha | Lista dos addons que mais usam memória e CPU | ⬜ |
| INFO-09 | Clique direito zera média e mínimo; Shift+clique libera memória (fora de combate); arrastar move | `Hub/Performance.lua:325-330`, `:287` | Cliques | Shift+clique → chat "liberados X MB"; em combate → aviso | ⬜ |
| INFO-10 | Restaurar a posição da linha de desempenho | `Hub/Options.lua:509`, `Hub/Performance.lua:353` | Opções > Interface | Volta ao lugar padrão | ⬜ |
| INFO-11 | Ouro ganho e gasto na sessão e no dia, saldo e saldo por hora (dica do ouro) | `Hub/Gold.lua:24`, `:61` · `db.gold.show`, `db.gold.days` | Mouse no ouro das bolsas | Vender algo → "Ganho" sobe na dica | ⬜ |
| INFO-12 | Custo de mana em azul nos botões de ação | `Hub/ActionBars.lua:83` · `db.actionbars.manaCost` | Automático | Mago → número azul no canto dos botões | ⬜ |
| INFO-13 | Custo de mana também em macros (segue a magia da macro) | `Hub/ActionBars.lua:34`, `:129` | Automático | Macro com `[mod]` → o número muda ao segurar a tecla | ⬜ |
| INFO-14 | Opções: XP, XP das prontas, ouro, desempenho, custo de mana | `Hub/Options.lua:415-418`, `:493`, `:502-513` | Opções > Personagem / Dicas / Interface | Desligar → a linha some | ⬜ |

## Dicas

| ID | Funcionalidade | Origem (arquivo:linha) | Como acionar | Como testar no jogo | Status |
|---|---|---|---|---|---|
| TIP-01 | Nível do item na dica dos equipamentos | `Hub/Tooltips.lua:35` · `db.tooltip.itemLevel` | Mouse num equipamento | "Nível do item 25" (não em bolsas, camisas, tabardos, munição) | ⬜ |
| TIP-02 | Melhoria na dica, com a árvore de talentos usada | `Hub/Tooltips.lua:55`, `Hub/Upgrade.lua:135` · `db.bags.upgrade` | Mouse num equipamento | "+8% (Proteção)" na dica | ⬜ |
| TIP-03 | ID do item e do feitiço | `Hub/Tooltips.lua:20`, `:83` · `db.tooltip.ids` (desligado) | Mouse | Ligar → "ID do item: 2589" | ⬜ |
| TIP-04 | Preço de venda da pilha e de cada unidade | `Hub/Bags/Tooltip.lua:100`, `:89` · `db.tooltip.unitPrice` | Mouse numa pilha | Pilha de 20 → total e "(1s cada)" | ⬜ |
| TIP-05 | Alvo da unidade sob o mouse | `Hub/Tooltips.lua:87` · `db.tooltip.targetOfTarget` | Mouse num monstro com alvo | Linha "Alvo: Nome" | ⬜ |
| TIP-06 | O que dá ao desencantar (chance e quantidade) em verdes, azuis e roxos | `Hub/Disenchant.lua:255`, `:217` · `db.tooltip.disenchant` | Mouse num verde | Lista de materiais com % | ⬜ |
| TIP-07 | Nos materiais de Encantamento, os níveis de item que os dão | `Hub/Disenchant.lua:233` | Mouse num Pó Estranho | Faixas de nível por qualidade | ⬜ |
| TIP-08 | Perícia exigida colorida (verde pode, vermelho baixa, cinza sem Encantamento) | `Hub/Disenchant.lua:222`, `:114` | Mouse num verde | Linha de perícia na cor certa | ⬜ |
| TIP-09 | Exigir Shift, Ctrl ou Alt para as linhas de desencantar | `Hub/Disenchant.lua:244`, `Hub/Options.lua:357` · `db.tooltip.disenchantModifier` ("NONE") | Opções > Bolsas | Escolher Shift → as linhas só aparecem com Shift | ⬜ |
| TIP-10 | Opções da página Dicas | `Hub/Options.lua:488-493` | Opções > Dicas | Cada caixa liga/desliga a linha | ⬜ |

## Profissões

| ID | Funcionalidade | Origem (arquivo:linha) | Como acionar | Como testar no jogo | Status |
|---|---|---|---|---|---|
| PROF-01 | Receitas lidas ao abrir a janela da profissão (só a própria) e salvas para todos | `Hub/Professions/Data.lua:171` · `db.professions.recipes`, `db.professions.chars` | Abrir a profissão | Abrir Couraria → a dica dos materiais passa a citar as receitas | ⬜ |
| PROF-02 | Guia para subir a perícia ao lado da janela (laranja, amarela, verde; primeiro o que dá para fazer) | `Hub/Professions/Guide.lua:158`, `:238`, `:68` · `db.professions.guide` | Abrir a profissão | Painel ao lado com receitas, quantas dá para fazer ou o que falta; aviso no máximo do nível | ⬜ |
| PROF-03 | Clique abre a receita; Shift põe 1 na lista, Ctrl põe 5 | `Hub/Professions/Guide.lua:100` | Clique numa linha do guia | Ctrl+clique → chat "adicionado x5" | ⬜ |
| PROF-04 | Recolher o guia | `Hub/Professions/Guide.lua:185` · `db.professions.guideCollapsed` | Botão do painel | Recolhe e lembra ao reabrir | ⬜ |
| PROF-05 | Botão "Adicionar à lista" com a quantidade do campo de criar | `Hub/Professions/Guide.lua:323`, `:316` | Botão nos detalhes da receita | Pôr 3 e clicar → receita x3 na lista | ⬜ |
| PROF-06 | Janela da lista de compras (receitas e materiais, tem/precisa, "vendedor", "você fabrica", "banco") | `Hub/Professions/Shopping.lua:173`, `:216` · `db.professions.shopping`, `db.professions.list` | Automático com itens na lista | A janela mostra "Linha 2/6 (vendedor)" | ⬜ |
| PROF-07 | Clique direito na receita tira 1 (Shift tira tudo); Shift+clique no material linka | `Hub/Professions/Shopping.lua:113` | Cliques | Clique direito → a quantidade cai 1 | ⬜ |
| PROF-08 | Limpar a lista (Shift+clique) | `Hub/Professions/Shopping.lua:200` | Botão limpar | Sem Shift → dica de como limpar; com Shift → limpa | ⬜ |
| PROF-09 | Criar uma receita da lista tira uma | `Hub/Professions/Shopping.lua:389` | Criar o item | A lista cai 1; ao zerar → chat "pronto" | ⬜ |
| PROF-10 | Botão no mercador que compra os materiais que faltam | `Hub/Professions/Shopping.lua:315` | Abrir mercador que vende algo da lista | Botão acima do mercador com o custo na dica; clicar compra | ⬜ |
| PROF-11 | Lembra o preço dos materiais nos vendedores | `Hub/Professions/Shopping.lua:366` · `db.professions.vendor` | Abrir mercador | O guia passa a estimar o custo por ponto | ⬜ |
| PROF-12 | Arrastar a janela da lista e restaurar a posição | `Hub/Professions/Shopping.lua:147`, `:299`, `Hub/Options.lua:584` | Arrastar / botão nas opções | Volta ao lugar padrão | ⬜ |
| PROF-13 | Dica dos materiais: receitas (de todos os personagens) que usam e quanto a lista precisa | `Hub/Professions/Tooltip.lua:27` · `db.professions.tooltip` | Mouse num material | "Couraria: Gibão (2)" na cor da dificuldade | ⬜ |
| PROF-14 | Perícia de esfolar na dica das feras e dos corpos esfoláveis | `Hub/Professions/Tooltip.lua:100`, `:74` · `db.professions.skinning` | Mouse numa fera | "Esfolamento 75" colorido pela chance | ⬜ |
| PROF-15 | Opções da página Profissões | `Hub/Options.lua:582-588` | Opções > Profissões | Desligar o guia → o painel some | ⬜ |

## Gráficos e câmera (CVars)

Só os valores mudados aqui ficam guardados em `db.cvars` e são aplicados de novo no login e depois dos presets gráficos.

| ID | Funcionalidade | Origem (arquivo:linha) | Como acionar | Como testar no jogo | Status |
|---|---|---|---|---|---|
| CVAR-01 | Qualidade das sombras (`graphicsShadowQuality`) | `Hub/CVars.lua:44` · `db.cvars.graphicsShadowQuality` | Opções > Gráficos | Mudar → as sombras mudam; `/console graphicsShadowQuality` confirma | ⬜ |
| CVAR-02 | Detalhe dos objetos do cenário (`doodadLodScale`) | `Hub/CVars.lua:46` · `db.cvars.doodadLodScale` | Opções > Gráficos | Mudar → valor aplicado | ⬜ |
| CVAR-03 | Distância em que objetos somem (`lodObjectFadeScale`) | `Hub/CVars.lua:48` · `db.cvars.lodObjectFadeScale` | Opções > Gráficos | Mudar → valor aplicado | ⬜ |
| CVAR-04 | Física (`physicsLevel`) | `Hub/CVars.lua:50` · `db.cvars.physicsLevel` | Opções > Gráficos | Mudar → valor aplicado | ⬜ |
| CVAR-05 | Escala de renderização (`RenderScale`) | `Hub/CVars.lua:52` · `db.cvars.RenderScale` | Opções > Gráficos | Baixar → imagem mais borrada | ⬜ |
| CVAR-06 | FPS máximo (`maxFPS`, com `useMaxFPS`) | `Hub/CVars.lua:54` · `db.cvars.maxFPS` | Opções > Gráficos | Pôr 30 → a linha de desempenho fica em até 30 | ⬜ |
| CVAR-07 | Densidade da grama (`groundEffectDensity`) | `Hub/CVars.lua:58` · `db.cvars.groundEffectDensity` | Opções > Gráficos | Mudar → mais/menos grama | ⬜ |
| CVAR-08 | Distância da grama (`groundEffectDist`) | `Hub/CVars.lua:60` · `db.cvars.groundEffectDist` | Opções > Gráficos | Mudar → grama mais longe | ⬜ |
| CVAR-09 | Suavizar o fim da grama (`groundEffectFade`) | `Hub/CVars.lua:62` · `db.cvars.groundEffectFade` | Opções > Gráficos | Mudar → valor aplicado | ⬜ |
| CVAR-10 | Detalhe do terreno (`terrainLodDist`) | `Hub/CVars.lua:64` · `db.cvars.terrainLodDist` | Opções > Gráficos | Mudar → terreno distante mais detalhado | ⬜ |
| CVAR-11 | Tamanho mínimo dos objetos (`lodObjectCullSize`) | `Hub/CVars.lua:66` · `db.cvars.lodObjectCullSize` | Opções > Gráficos | Mudar → objetos pequenos somem ou aparecem | ⬜ |
| CVAR-12 | Reflexos na água (`reflectionMode`) | `Hub/CVars.lua:68` · `db.cvars.reflectionMode` | Opções > Gráficos | Mudar → os reflexos mudam | ⬜ |
| CVAR-13 | Densidade do clima (`weatherDensity`) | `Hub/CVars.lua:70` · `db.cvars.weatherDensity` | Opções > Gráficos | Mudar → mais/menos chuva | ⬜ |
| CVAR-14 | Nitidez (`ResampleAlwaysSharpen`) | `Hub/CVars.lua:72` · `db.cvars.ResampleAlwaysSharpen` | Opções > Gráficos | Ligar → imagem mais nítida | ⬜ |
| CVAR-15 | Zoom máximo da câmera (`cameraDistanceMaxZoomFactor`, 1-4) | `Hub/CVars.lua:76` · `db.cvars.cameraDistanceMaxZoomFactor` | Opções > Câmera | Pôr 4 → a câmera afasta mais | ⬜ |
| CVAR-16 | Distância das placas de nome (`nameplateMaxDistance`) | `Hub/CVars.lua:77` · `db.cvars.nameplateMaxDistance` | Opções > Câmera | Aumentar → placas aparecem mais longe | ⬜ |
| CVAR-17 | Ação ao apertar a tecla (`ActionButtonUseKeyDown`) | `Hub/CVars.lua:81` · `db.cvars.ActionButtonUseKeyDown` | Opções > Câmera (Jogo) | Marcar → a magia sai ao apertar, não ao soltar | ⬜ |
| CVAR-18 | Números de recarga nos botões (`countdownForCooldowns`) | `Hub/CVars.lua:82` · `db.cvars.countdownForCooldowns` | Opções > Câmera (Jogo) | Marcar → números nas recargas | ⬜ |
| CVAR-19 | Saque automático (`autoLootDefault`) | `Hub/CVars.lua:83` · `db.cvars.autoLootDefault` | Opções > Câmera (Jogo) | Marcar → saque sem janela | ⬜ |
| CVAR-20 | Som com o jogo em segundo plano (`Sound_EnableSoundWhenGameIsInBG`) | `Hub/CVars.lua:84` · `db.cvars.Sound_EnableSoundWhenGameIsInBG` | Opções > Câmera (Jogo) | Marcar e trocar de janela → o som continua | ⬜ |
| CVAR-21 | Botão "Aplicar sugeridos" (desempenho) | `Hub/Options.lua:618` | Opções > Gráficos | Clicar → os controles vão para os valores sugeridos | ⬜ |
| CVAR-22 | Botão "Padrão" em cada valor | `Hub/Options.lua:635`, `:680` | Opções > Gráficos / Câmera | Clicar → volta ao padrão do jogo e deixa de ser gerenciado | ⬜ |
| CVAR-23 | Situação de cada valor: padrão, "gerenciado", "limitado pelo jogo", "em combate", "não existe" | `Hub/Options.lua:650-666` | Mudar um valor | Valor fora do limite → aviso "o jogo limitou para X"; valor que não existe → controle apagado | ⬜ |
| CVAR-24 | Reaplicar depois dos presets gráficos | `Hub/CVars.lua:257`, `:4` | Trocar o preset do jogo | O valor escolhido no addon volta sozinho | ⬜ |

## Mapa-múndi

| ID | Funcionalidade | Origem (arquivo:linha) | Como acionar | Como testar no jogo | Status |
|---|---|---|---|---|---|
| MAP-01 | Mapa fica transparente enquanto anda (opaco com o mouse em cima) | `Map/MapFrame.lua:39`, `:55` · `mapDB.fade`, `mapDB.fadeAlpha` (0.5, 0.1-0.9) | Abrir o mapa (M) e andar | Andar → mapa fica meio transparente; mouse em cima → opaco | ⬜ |
| MAP-02 | Arrastar o mapa pelo título e escala própria (só quando o mover do Hub está desligado) | `Map/MapFrame.lua:17`, `:89`, `:131`, `:137`, `Map/Settings.lua:340-346` · `mapDB.scale` (1, 0.5-1.5) | Arrastar o título; opções do mapa | Com o mover desligado: arrastar move, escala muda, "Restaurar" volta; com o mover ligado: a página só mostra a nota | ⬜ |
| MAP-03 | Mapa próprio desenhado por cima do mapa do jogo | `Map/OwnMap.lua:773`, `:804`, `:678` · `mapDB.ownMap` | Opção, botão junto do zoom ou `/foui map mapa` | Abrir o mapa → mesma arte, mas com zoom suave e pinos no nosso visual | ⬜ |
| MAP-04 | Ligar ou desligar o mapa próprio com o mapa aberto vale ao reabrir | `Map/OwnMap.lua:780` | Trocar com o mapa aberto | Chat avisa para reabrir o mapa | ⬜ |
| MAP-05 | Botão liga/desliga do mapa próprio junto do zoom | `Map/MapZoom.lua:176` · `mapDB.ownMapButton` | Botão no canto do mapa | Clicar → alterna (vale ao reabrir) | ⬜ |
| MAP-06 | Zoom suave com a roda e com os botões + e − | `Map/OwnMap.lua:384`, `:730`, `Map/MapZoom.lua:148`, `:154` · `mapDB.mapMaxZoom` (4, 2-8), `mapDB.mapButtons` | Roda ou botões | Rodar → aproxima até 4x; botões fazem o mesmo | ⬜ |
| MAP-07 | Centralizar no personagem | `Map/MapZoom.lua:163`, `Map/OwnMap.lua:395` | Botão centralizar | Clicar → mapa aproxima e centra em você | ⬜ |
| MAP-08 | Seguir o personagem com zoom | `Map/OwnMap.lua:443` · `mapDB.mapFollow` | Aproximar no mapa onde você está e andar | A vista acompanha; arrastar para de seguir | ⬜ |
| MAP-09 | Arrastar o mapa com zoom | `Map/OwnMap.lua:425`, `:443` | Segurar e arrastar | O mapa desliza | ⬜ |
| MAP-10 | Clique numa zona abre; clique direito volta; Ctrl+clique marca o destino | `Map/OwnMap.lua:412`, `:432` | Cliques no mapa próprio | Clicar em Elwynn no continente → abre a zona; clique direito → volta; Ctrl+clique → seta do jogo aponta ali | ⬜ |
| MAP-11 | Áreas exploradas e destaque da zona sob o cursor | `Map/OwnMap.lua:172`, `:230` | Mouse sobre o continente | A zona sob o cursor fica destacada | ⬜ |
| MAP-12 | Missões do registro no mapa próprio (clique acompanha) | `Map/OwnMap.lua:514`, `:554` | Clique na marca da missão | Clicar → a missão passa a ser a rastreada | ⬜ |
| MAP-13 | Pontos de interesse (capitais) no mapa próprio | `Map/OwnMap.lua:613`, `:631` | Abrir um continente | Capitais com ícone e dica | ⬜ |
| MAP-14 | Destino, personagem (seta pintada) e grupo (disco na cor da classe) no mapa próprio | `Map/OwnMap.lua:652`, `:332`, `:318`, `Map/Core.lua:447` | Automático | Em grupo → colegas como discos coloridos; mouse → nome | ⬜ |
| MAP-15 | A barra de navegação do jogo continua valendo e o mapa próprio a acompanha | `Map/OwnMap.lua:822`, `:826` | Usar a barra do topo do mapa | Escolher outra zona na barra → o mapa próprio troca | ⬜ |
| MAP-16 | Áreas de todas as missões em andamento, com dica dos objetivos | `Map/QuestAreas.lua:94`, `:109`, `:48` · `mapDB.questAreas`, `mapDB.questAreaAlpha` (0.45, 0.15-0.9) | Automático | Zona com missões → manchas azuis; mouse → objetivos | ⬜ |
| MAP-17 | Alça para redimensionar a janela do mapa (mantém o formato) | `Map/MapZoom.lua:322`, `:287`, `:384` · `mapDB.mapResize`, `mapDB.mapExtraW` | Arrastar o canto inferior direito | Mapa cresce; botão "Restaurar tamanho" volta | ⬜ |
| MAP-18 | Zoom e tamanho desligados quando o OpenMap está carregado | `Map/MapZoom.lua:31`, `Map/Settings.lua:362` | Automático | Com OpenMap → página mostra só a nota | ⬜ |
| MAP-19 | Coordenadas do jogador e do cursor no mapa | `Map/Coords.lua:27`, `:63` · `mapDB.coordsMap` (desligado) | Opção | Ligar → linha "Jogador 45,2 33,1 · Cursor ..." no mapa | ⬜ |
| MAP-20 | Nível da zona (sob o cursor ou a aberta), colorido, e o nível de pesca | `Map/ZoneLevels.lua` (`Update`, `Levels`, `FISHING`) · `mapDB.zoneLevels`, `mapDB.zoneFishing` | Mouse no continente | Linha "Floresta de Elwynn (1-10)  Pesca 1-25" na cor da dificuldade (R23-11) | ⬜ |
| MAP-21 | Painel de missões: detalhes na altura toda, fonte padrão, linha com nível, mínimo, zona, XP e "pronta para entregar" | `Map/QuestLog.lua:189`, `:249`, `:56` · `mapDB.questLog` | Abrir missão no painel do mapa | Sob o título aparece "Nível 12 (mín. 8) · Zona · 850 XP" | ⬜ |
| MAP-22 | Lista do painel: faixa verde nas prontas e objetivos feitos (2/3) nas outras | `Map/QuestLog.lua:325`, `:314` | Lista de missões do mapa | Missão pronta com faixa verde; outra com "2/3" | ⬜ |
| MAP-23 | Pontos do jogo com arte pintada (missões "..." e "?" dourado, anel na rastreada, capitais com casa) | `Map/GamePins.lua:94`, `:27`, `:35` · `mapDB.gamePins` | Abrir o mapa do jogo | Missões com ícones pintados em tamanho fixo | ⬜ |
| MAP-24 | Seta pintada do personagem | `Map/Arrow.lua:69`, `:96` · `mapDB.playerArrow` | Automático | Seta própria no minimapa e no mapa próprio; desligar → volta a do jogo | ⬜ |
| MAP-25 | Menu de filtro (lupa): liga/desliga cada tipo de ícone sem abrir as opções | `Map/MapFilter.lua:48`, `:17`, `Map/MapZoom.lua:195` · `mapDB.mapFilterButton` | Botão da lupa | Desmarcar "Entradas" → somem na hora; menu fica aberto | ⬜ |
| MAP-26 | Filtro: submenu de serviços por tipo e "Mais opções" | `Map/MapFilter.lua:62-72` | Lupa > Serviços | Desmarcar "Banqueiro" → some; "Mais opções" abre a página do mapa | ⬜ |
| MAP-27 | Opções da página Mapa-múndi (ícones, informações, janela, mapa próprio, zoom) | `Map/Settings.lua:277-373` | Opções > ForeverMap > Mapa-múndi | Cada caixa e controle muda o mapa | ⬜ |

## Pinos e destinos

| ID | Funcionalidade | Origem (arquivo:linha) | Como acionar | Como testar no jogo | Status |
|---|---|---|---|---|---|
| PIN-01 | Entradas de masmorras e raides com faixa de nível colorida | `Map/Points.lua:83`, `:98`, `Map/Core.lua:460` · `mapDB.dungeons` | Abrir a zona | Ícone na entrada de Minas Mortas; mouse → nome e "(17-26)" | ⬜ |
| PIN-02 | Barcos, zepelins e metrô, com os destinos | `Map/Points.lua:127`, `:136` · `mapDB.piers` | Abrir zona com porto | Ícone do barco; dica lista os destinos | ⬜ |
| PIN-03 | Clique direito no porto abre o mapa do destino | `Map/Points.lua:160` | Clique direito | Abre o mapa do outro lado (no mapa próprio) | ⬜ |
| PIN-04 | Mestres de voo com asa da facção; não descobertos em cinza | `Map/Points.lua:225`, `:251` · `mapDB.flights`, `mapChar.flights`, `mapChar.flightMaps` | Falar com um mestre de voo | Depois → os que você não conhece ficam cinza | ⬜ |
| PIN-05 | Cemitérios (curandeiros espirituais) com o nome no idioma do jogo | `Map/Death.lua:68`, `:87` · `mapDB.graveyards` | Abrir a zona | Cruz azulada; dica com o nome do curandeiro | ⬜ |
| PIN-06 | Lápide no corpo enquanto morto (mapa próprio e minimapa) | `Map/Death.lua:159`, `:188`, `:203` · `mapDB.corpse` | Morrer e soltar o espírito | Lápide onde está o corpo; clicar marca o destino; reviver → some | ⬜ |
| PIN-07 | NPCs com missões que o personagem pode pegar agora | `Map/Quests.lua:389`, `:260`, `:282` · `mapDB.quests` | Abrir a zona | "!" nos NPCs; mouse → lista das missões | ⬜ |
| PIN-08 | Onde entregar as missões concluídas | `Map/Quests.lua:305` · `mapDB.turnins` | Completar uma missão | "?" dourado no NPC de entrega | ⬜ |
| PIN-09 | Em cinza, onde entregar as que estão em andamento | `Map/Quests.lua:338` · `mapDB.turninsPending` (desligado) | Opção | Ligar → "?" cinza nos NPCs de missões não terminadas | ⬜ |
| PIN-10 | Repetíveis em azul (recompensas, reputação, diárias) | `Map/Quests.lua:108`, `:319` · `mapDB.repeatables` | Automático | NPC de entrega de reputação com ícone azul | ⬜ |
| PIN-11 | Dica dos NPCs de missão (missões, níveis) | `Map/Quests.lua:456`, `:444` | Mouse no NPC | Lista com títulos e níveis | ⬜ |
| PIN-12 | Convergências elementais (Horda) e linhas de Ley (Aliança) para Skyborne, ou para todos | `Map/Convergences.lua:22`, `:85`, `:96` · `mapDB.convergences`, `mapDB.convergencesAll` | Personagem Skyborne | Pontos aparecem na zona; "para todos" mostra em qualquer personagem | ⬜ |
| PIN-13 | Serviços das cidades no mapa, por tipo (conserto, comida e reagentes desligados) | `Map/Services.lua:233`, `:218` · `mapDB.mapServices`, `mapDB.svc_innkeeper`, `svc_banker`, `svc_auctioneer`, `svc_mailbox`, `svc_classtrainer`, `svc_professiontrainer`, `svc_stablemaster`, `svc_battlemaster`, `svc_repair`, `svc_food`, `svc_reagents` | Abrir uma cidade | Ícones de estalajadeiro, banco...; ligar "Conserto" → aparecem ferreiros | ⬜ |
| PIN-14 | Nome e título dos NPCs no idioma do jogo, pedidos ao servidor e guardados | `Map/Services.lua:70`, `:123` · `mapDB.npcNames` | Automático | Dica do serviço em português | ⬜ |
| PIN-15 | Indicação dos guardas (estrela no ponto pedido) no mapa e minimapa próprios | `Map/Directions.lua:58`, `:75` | Pedir direção a um guarda | Estrela no banco no mapa próprio; clique marca o destino | ⬜ |
| PIN-16 | Ícones próximos se agrupam com número | `Map/Pins.lua:221`, `:210` | Abrir uma cidade com zoom baixo | Ícones juntos viram um com "3" | ⬜ |
| PIN-17 | Anel de seleção no pino sob o mouse ou no destino | `Map/Pins.lua:96`, `:313` | Mouse no pino | Aparece o anel | ⬜ |
| PIN-18 | Clique num pino marca o destino (de novo tira) | `Map/Pins.lua:160`, `Map/Waypoint.lua:58` | Clique esquerdo | Marca do jogo e seta na tela; clicar de novo → some | ⬜ |
| PIN-19 | Clique direito num pino volta ao mapa de cima (mapa próprio) | `Map/Pins.lua:164` | Clique direito | Sobe para o continente | ⬜ |
| PIN-20 | Tamanho dos pinos no mapa | `Map/Pins.lua:275` · `mapDB.pinScale` (1, 0.6-1.6) | Opções > Mapa-múndi | Mudar → pinos maiores/menores | ⬜ |
| PIN-21 | Destino por coordenadas (vírgula decimal aceita; ID do mapa opcional) | `Map/Core.lua:479`, `:504`, `:548` | `/way 45,2 33,1` ou `/way 1429 45,2 33,1` | Chat confirma; seta do jogo aponta ali | ⬜ |
| PIN-22 | Tirar o destino | `Map/Core.lua:505`, `Map/Waypoint.lua:27` | `/way clear` | O marcador some | ⬜ |
| PIN-23 | Com o TomTom ativo, `/way` fica com ele e o destino é por `/foui map way` | `Map/Core.lua:526`, `:549` | `/foui map way 45 33` | Funciona igual | ⬜ |
| PIN-24 | Marcadores próprios: botão junto do zoom, paleta de ícones, clique coloca (Shift coloca vários, clique direito cancela) | `Map/Markers.lua:313`, `:273`, `:240`, `:214` | Botão de marcadores no mapa | Escolher um ícone e clicar no mapa → marcador aparece | ⬜ |
| PIN-25 | Clique direito no marcador: renomear, trocar ícone, remover | `Map/Markers.lua:111`, `:192`, `:101` | Clique direito no marcador | Renomear → dica mostra o nome novo | ⬜ |
| PIN-26 | Marcadores no continente e no minimapa, para todos os personagens; clique esquerdo marca o destino | `Map/Markers.lua:69`, `:89` · `mapDB.markers` | Automático | Trocar de personagem → marcadores continuam | ⬜ |
| PIN-27 | Mostrar marcadores e apagar todos | `Map/Settings.lua:322-330`, `Map/Markers.lua:136` · `mapDB.markersShown` | Opções > Mapa-múndi | "Apagar todos (N)" → somem e o contador vai a 0 | ⬜ |
| PIN-28 | Destino usa a marca e a seta do próprio jogo (um por vez) | `Map/Waypoint.lua:17` | Marcar dois destinos | O segundo substitui o primeiro | ⬜ |

## Raros

| ID | Funcionalidade | Origem (arquivo:linha) | Como acionar | Como testar no jogo | Status |
|---|---|---|---|---|---|
| RARE-01 | Raros vistos no mapa e no minimapa, vivos ou mortos | `Map/Rares.lua:325`, `:134` · `mapDB.rares`, `mapDB.rareSeen` | Ver um raro | Depois de ver um raro → ícone no mapa onde ele estava | ⬜ |
| RARE-02 | Fontes: vinhetas do jogo (posição exata), placas, alvo e mouse (posição aproximada) | `Map/Rares.lua:205`, `:181` | Automático | Mirar o raro → entra na lista | ⬜ |
| RARE-03 | Morte pela vida do raro (o registro de combate saiu em 24/11: o cliente não o dá) | `Map/Rares.lua:88`, `:174` | Matar o raro | Ícone vira "morto" | ⬜ |
| RARE-04 | Vivos ficam 30 min, mortos 1 h | `Map/Rares.lua:66` | Esperar | Depois do tempo o ícone some | ⬜ |
| RARE-05 | Dica com há quanto tempo foi visto / morto | `Map/Rares.lua:348`, `:107` | Mouse no ícone | "Visto há 5 min" | ⬜ |
| RARE-06 | Aviso na tela e no chat quando um raro vivo aparece | `Map/Rares.lua:117` · `mapDB.raresAlert` | Ver um raro vivo | Texto de aviso no meio da tela e linha no chat | ⬜ |
| RARE-07 | Som do aviso | `Map/Rares.lua:126` · `mapDB.raresSound` | Ver um raro vivo | Toca o som de aviso de raide | ⬜ |
| RARE-08 | Botão "Esquecer raros" nas opções | `Map/Settings.lua:318`, `Map/Rares.lua:306` | Opções > Mapa-múndi | Clicar → ícones de raros somem | ⬜ |
| RARE-09 | Compartilhado entre personagens e mantido no `/reload` | `Map/Rares.lua:16` · `mapDB.rareSeen` | `/reload` ou trocar de personagem | Raro visto continua no mapa | ⬜ |

## Minimapa

Desde a fase 4, `Map/Minimap.lua` virou a pasta `Map/Minimap/` (Core, Pins, Zoom, Buttons, Info): as referências de linha abaixo apontam para o arquivo antigo.

| ID | Funcionalidade | Origem (arquivo:linha) | Como acionar | Como testar no jogo | Status |
|---|---|---|---|---|---|
| MINI-01 | Minimapa quadrado com a borda das janelas do jogo (recarregar) | `Map/Minimap.lua:180` · `mapDB.miniSquare` | Opções > Minimapa | Ligado → minimapa quadrado | ⬜ |
| MINI-02 | Tamanho do minimapa | `Map/Minimap.lua:209` · `mapDB.miniScale` (1, 0.7-1.6) | Opções > Minimapa | Mudar → cresce/diminui | ⬜ |
| MINI-03 | Tamanho dos ícones no minimapa (separado do mapa) | `Map/Minimap.lua:764` · `mapDB.miniPinScale` (0.8, 0.5-1.5) | Opções > Minimapa | Mudar → ícones mudam | ⬜ |
| MINI-04 | Botões dos cantos só com o mouse em cima (recarregar) | `Map/Minimap.lua:263` · `mapDB.miniClutter` (desligado) | Opções > Minimapa | Ligar → botões aparecem só com o mouse no minimapa | ⬜ |
| MINI-05 | Botões de addons saem do minimapa e ficam no menu de addons (mesmo se o addon tentar devolver) (recarregar) | `Map/Minimap.lua:631`, `:618`, `:609` · `mapDB.miniButtons` | Automático | Botões de outros addons somem da borda e aparecem no menu | ⬜ |
| MINI-06 | Botão do menu de addons do jogo, com quantos addons há nele; clicar de novo fecha | `Map/Minimap.lua:680`, `:662`, `:711` | Botão de engrenagens no canto | Clicar → abre o menu; o número mostra quantos | ⬜ |
| MINI-07 | Barra no topo: dia e noite | `Map/Minimap.lua:919` | Automático | Ícone de sol/lua muda com a hora do jogo | ⬜ |
| MINI-08 | Barra no topo: zona (a do jogo, colorida pelo JxJ) | `Map/Minimap.lua:13`, `:1058` | Automático | Nome da zona na barra, cor certa em zona contestada | ⬜ |
| MINI-09 | Hora real e do jogo; clique abre o relógio do jogo | `Map/Minimap.lua:965`, `:980`, `:1047` | Mouse/clique na hora | Dica com as duas horas; clicar abre alarme e cronômetro | ⬜ |
| MINI-10 | Calendário | `Map/Minimap.lua:1021` | Botão do calendário | Clicar → abre o calendário | ⬜ |
| MINI-11 | Botão de rastreamento, com o aviso de correio embaixo | `Map/Minimap.lua:1004`, `:1148` | Botão no canto | Clicar → abre o menu de rastreamento; com carta nova → ícone de correio embaixo | ⬜ |
| MINI-12 | Menu de rastreamento sem opções que não existem no Forever nem nomes repetidos; clicar de novo fecha | `Map/Minimap.lua:548`, `:387`, `:77` | Botão de rastreamento | Menu limpo; segundo clique fecha | ⬜ |
| MINI-13 | Clique direito no minimapa abre o rastreamento | `Map/Minimap.lua:581` · `mapDB.miniTracking` | Clique direito no minimapa | Abre o menu de rastreamento | ⬜ |
| MINI-14 | Zoom com a roda do mouse (botões de zoom escondidos) (recarregar) | `Map/Minimap.lua:300`, `:325` · `mapDB.miniWheel` | Roda sobre o minimapa | Rodar → aproxima/afasta | ⬜ |
| MINI-15 | Zoom volta ao normal depois de alguns segundos | `Map/Minimap.lua:283` · `mapDB.miniZoomReset` (15, 0-60; 0 = nunca) | Dar zoom e esperar | Depois de 15 s volta à vista mais larga | ⬜ |
| MINI-16 | Zoom além do mais largo do jogo (com o minimapa próprio); o ping segue o zoom | `Map/Minimap.lua:1291`, `:1299`, `:316` | Rodar para trás no zoom mínimo | Mostra área maior; clicar → ping no ponto certo | ⬜ |
| MINI-17 | Pinos do mapa por perto (entradas, barcos, voo, NPCs de missão, raros), com clique para marcar o destino | `Map/Minimap.lua:1383`, `:1352`, `:1527` · `mapDB.miniPins` | Andar perto de um NPC de missão | Ícone no minimapa; clicar → destino | ⬜ |
| MINI-18 | Mestres de voo próprios (desliga o rastreamento antigo do jogo por baixo) | `Map/Minimap.lua:462` · `mapDB.miniOwnFlights` | Opções > Minimapa | Ligado → só o nosso ícone de voo | ⬜ |
| MINI-19 | Nome de quem deu ping | `Map/Minimap.lua:1601`, `:1623` · `mapDB.miniPing` | Colega dá ping | Nome dele na cor da classe aparece no ponto | ⬜ |
| MINI-20 | Coordenadas do jogador sob o minimapa | `Map/Coords.lua:87` · `mapDB.coordsMinimap` (desligado) | Opção | Ligar → "45,2 33,1" sob o minimapa | ⬜ |
| MINI-21 | Botões do ForeverHub e do ForeverGroups nos cantos, no mesmo visual | `Map/Minimap.lua:1155`, `:1163`, `:868` | Automático | Besouro no canto de cima e portal no de baixo | ⬜ |
| MINI-22 | Minimapa próprio desenhado por cima do jogo (mesmas imagens, gira com o jogo) | `Map/OwnMinimap.lua:492`, `:567`, `:126` · `mapDB.ownMinimap` | Opção ou `/foui map minimapa` | Ligado → minimapa com nossos ícones e seta | ⬜ |
| MINI-23 | Seta, grupo e destino (na borda quando longe) no minimapa próprio | `Map/OwnMinimap.lua:214`, `:278` | Marcar um destino longe | Marca do destino presa na borda | ⬜ |
| MINI-24 | Seta dourada na borda apontando para o que o jogo rastreia | `Map/OwnMinimap.lua:426`, `:396` | Rastrear uma missão longe | Seta dourada na borda | ⬜ |
| MINI-25 | "?" das missões concluídas do registro no minimapa | `Map/OwnMap.lua:571`, `:575` | Completar uma missão | "?" no NPC de entrega no minimapa | ⬜ |
| MINI-26 | Onda onde deram ping | `Map/OwnMinimap.lua:292` | Dar ping | Onda aparece no ponto | ⬜ |
| MINI-27 | Serviços das cidades no minimapa próprio (só os ligados no rastreamento, do seu lado e da sua classe) | `Map/Services.lua:190`, `:159` · `mapDB.ownMinimapServices` | Entrar numa cidade | Ícone de estalajadeiro no minimapa com o rastreamento ligado | ⬜ |
| MINI-28 | Volta o minimapa do jogo com um rastreamento de magia ligado (ervas, minérios, criaturas) | `Map/OwnMinimap.lua:313` · `mapDB.ownMinimapTracking` | Ligar Encontrar Ervas | O minimapa do jogo volta com os pontos de erva | ⬜ |
| MINI-29 | Volta o minimapa do jogo em lugares fechados, em Undercity, em masmorras, fora dos continentes e como fantasma | `Map/OwnMinimap.lua:60`, `:450` | Entrar numa caverna/masmorra | O minimapa do jogo aparece; ao sair → o próprio volta | ⬜ |
| MINI-30 | Áreas das missões no minimapa próprio (menos quando ele gira) | `Map/OwnMinimap.lua:368`, `:354` | Zona com missões | Manchas azuis no minimapa | ⬜ |
| MINI-31 | Opções da página Minimapa | `Map/Settings.lua:376-405` | Opções > ForeverMap > Minimapa | Cada caixa e controle muda o minimapa | ⬜ |

## Procurar grupo

| ID | Funcionalidade | Origem (arquivo:linha) | Como acionar | Como testar no jogo | Status |
|---|---|---|---|---|---|
| GRP-01 | Janela própria do localizador (usa o `C_LFGList` do jogo); abre também em combate | `Groups/UI/Window.lua:103`, `:193` | `/foui groups`, botão do minimapa, compartimento, tecla de atalho | `/foui groups` → janela abre; de novo → fecha | ⬜ |
| GRP-02 | Mover, redimensionar, Esc fecha, posição e tamanho salvos | `Groups/UI/Window.lua:109`, `:127`, `:129`, `:189`, `:40` · `fgDB.window` | Arrastar e puxar o canto | Mudar tamanho, `/reload` → volta igual; Esc fecha | ⬜ |
| GRP-03 | Restaurar posição e tamanho da janela | `Groups/UI/Window.lua:64`, `Groups/Settings.lua:152` | `/foui groups reset` ou botão nas opções | Janela volta ao centro e tamanho padrão; chat confirma | ⬜ |
| GRP-04 | Categoria (lembrada) | `Groups/UI/Filters.lua:440`, `:118`, `:143` · `fgDB.category` | Lista de categoria | Escolher "Masmorras" → atividades mudam | ⬜ |
| GRP-05 | Atividades (sem nenhuma marcada, busca todas; marcar grupo inteiro) | `Groups/UI/Filters.lua:442`, `:76`, `:64` | Lista de atividades | Marcar 2 → texto "2 selecionadas" | ⬜ |
| GRP-06 | Só atividades do seu nível (opção para todas) | `Groups/Data.lua:57` · `fgDB.showAllLevels` (desligado) | Opções do ForeverGroups | Ligar → aparecem atividades fora do nível | ⬜ |
| GRP-07 | Faixa de nível depois de cada atividade "(17 - 24)" | `Groups/Data.lua:91` · `fgDB.showLevelRanges` | Opções | Desligar → some a faixa | ⬜ |
| GRP-08 | Buscar | `Groups/UI/Filters.lua:449`, `Groups/Data.lua:330` | Botão Buscar | Resultados aparecem na lista; com erro → aviso | ⬜ |
| GRP-09 | Filtros de grupo: falta tanque, cura ou dano; já tem tanque ou cura | `Groups/UI/Filters.lua:518`, `Groups/Data.lua:433` | Seção Grupos + Buscar | Marcar "falta cura" → só grupos sem cura | ⬜ |
| GRP-10 | Esconder grupos que têm certas classes | `Groups/UI/Filters.lua:536`, `Groups/Data.lua:448` | Lista "Esconder grupos com" | Marcar Guerreiro → somem grupos com guerreiro | ⬜ |
| GRP-11 | Filtros de jogadores: função e faixa de nível | `Groups/UI/Filters.lua:559`, `:571`, `Groups/Data.lua:466` | Seção Jogadores | Nível 20-25 → só jogadores nessa faixa | ⬜ |
| GRP-12 | Filtro de classes dos jogadores (marcar todas / nenhuma) | `Groups/UI/Filters.lua:586`, `:602` | Seção Classes | Só Sacerdote → só sacerdotes | ⬜ |
| GRP-13 | Mais filtros: estilo de jogo e idiomas | `Groups/UI/Filters.lua:610`, `Groups/Data.lua:491`, `:185` | Seção Mais | Escolher um idioma → só anúncios nele | ⬜ |
| GRP-14 | Filtrar resultados por texto (líder, comentário, atividade, zona) sem buscar de novo | `Groups/UI/Filters.lua:459`, `Groups/Data.lua:519` | Caixa de texto | Digitar "rfc" → lista reduz na hora | ⬜ |
| GRP-15 | Meus filtros: salvar até 10 com nome, aplicar, apagar | `Groups/UI/Filters.lua:395`, `:552`, `:364`, `Groups/Data.lua:282`, `:296`, `:301` · `fgDB.myFilters` | Links no cabeçalho de Grupos | Salvar "Tanque" → aparece no menu; aplicar → filtros voltam; 11º → aviso "cheio" | ⬜ |
| GRP-16 | Restaurar os filtros | `Groups/UI/Filters.lua:555`, `:191` | Link "Restaurar" | Tudo desmarca | ⬜ |
| GRP-17 | Filtros da última busca voltam na próxima sessão | `Groups/Data.lua:275`, `:245` · `fgDB.filters` | Buscar e dar `/reload` | Filtros continuam marcados | ⬜ |
| GRP-18 | Seções recolhíveis, lembradas | `Groups/UI/Filters.lua:312`, `:298` · `fgDB.collapsed` | Clicar no título da seção | Recolhe; `/reload` → continua recolhida | ⬜ |
| GRP-19 | Lista de grupos e de jogadores com os ícones da Blizzard e dica | `Groups/UI/List.lua:170`, `:218` | Buscar | Linhas iguais ao localizador do jogo; mouse → dica | ⬜ |
| GRP-20 | Seu anúncio primeiro, depois guilda e amigos (com ícone) | `Groups/Data.lua:531`, `:567`, `Groups/UI/List.lua:266` · `fgDB.markGuild`, `fgDB.markFriends` | Buscar | Membro da guilda no topo com ícone | ⬜ |
| GRP-21 | Ordem dos jogadores: recentes, antigos, nível maior/menor, classe | `Groups/Data.lua:560`, `Groups/Settings.lua:120` · `fgDB.playerSort` ("newest") | Opções | Escolher "classe" → jogadores agrupados por classe | ⬜ |
| GRP-22 | Recolher "Grupos" ou "Jogadores" na lista | `Groups/UI/List.lua:389` | Clicar no divisor | A parte some/volta | ⬜ |
| GRP-23 | Rodapé com contagens e hora da última busca; avisos (combate, sem resultados, falha) | `Groups/UI/List.lua:300`, `:309-336` | Buscar | "5 grupos · 12 jogadores · 14:32" | ⬜ |
| GRP-24 | Convidar (sussurra a mensagem pronta, se ligado) | `Groups/UI/List.lua:47-53`, `Groups/Data.lua:783` · `fgDB.inviteWhisper` | Botão convidar na linha do jogador | Convite + sussurro com a mensagem | ⬜ |
| GRP-25 | Pedir para entrar (sussurra a mensagem pronta) | `Groups/UI/List.lua:61-67`, `Groups/Data.lua:754` · `fgDB.askWhisper` | Botão na linha do grupo | Sussurro ao líder com a mensagem | ⬜ |
| GRP-26 | Pausa de 2 s entre ações (sem convite duplo) | `Groups/Core.lua:209` | Clique duplo em convidar | Só um convite; botões ficam apagados 2 s | ⬜ |
| GRP-27 | Clique direito na linha abre o menu da Blizzard (sussurrar, denunciar...) | `Groups/UI/List.lua:242` | Clique direito | Menu do jogo aparece | ⬜ |
| GRP-28 | Shift+clique na linha abre sussurro ao líder | `Groups/UI/List.lua:246` | Shift+clique | Caixa de chat com /w Nome | ⬜ |
| GRP-29 | Mensagens editáveis com marcadores `%class%`, `%level%`, `%talents%`, `%points%`, `%role%`, `%name%`, `%dungeon%`, por personagem | `Groups/Settings.lua:65`, `:77`, `Groups/Data.lua:695`, `:718` · `fgChar.messages` | Opções do ForeverGroups | Editar e pedir para entrar → marcadores trocados pelos valores | ⬜ |
| GRP-30 | Idioma das mensagens (português, inglês, espanhol) no rodapé e nas opções | `Groups/UI/Window.lua:151`, `Groups/Settings.lua:56`, `Groups/Messages.lua:94` · `fgChar.messageLanguage` | Link no rodapé da janela | Escolher inglês → classe e funções saem em inglês; opções mostram o texto desse idioma | ⬜ |
| GRP-31 | Verificar funções do grupo (líder ou assistente) | `Groups/UI/Filters.lua:469`, `:423` | Botão "Verificar funções" | Sendo líder → abre a checagem; sem ser → botão apagado com dica | ⬜ |
| GRP-32 | Engrenagem abre as opções | `Groups/UI/Filters.lua:507` | Engrenagem | Abre Opções > ForeverGroups | ⬜ |
| GRP-33 | Abas laterais: criar anúncio, procurar e Lista de Quem da Blizzard | `Groups/UI/Window.lua:73`, `:18`, `:24` | Abas à direita da janela | Clicar "Criar" → abre o localizador do jogo nessa aba; em combate → aviso | ⬜ |
| GRP-34 | Aba no Localizador de Grupos da Blizzard que abre a nossa janela | `Groups/BlizzardTab.lua:11` | Abrir o localizador do jogo | Aba com o ícone do ForeverGroups abaixo de "Quem" | ⬜ |
| GRP-35 | Opções da página do ForeverGroups (mensagens, busca, sussurros, interface) | `Groups/Settings.lua:33-158` | Opções > ForeverGroups | Cada item muda o comportamento | ⬜ |

## Sussurros

| ID | Funcionalidade | Origem (arquivo:linha) | Como acionar | Como testar no jogo | Status |
|---|---|---|---|---|---|
| WHIS-01 | Registro dos sussurros desde o login (só na memória) | `Groups/Whispers.lua:47` | Receber sussurro | Aparece na aba Sussurros mesmo sem ter aberto a janela antes | ⬜ |
| WHIS-02 | Linha com nome, nível, ícone da classe e a mensagem | `Groups/UI/WhisperLog.lua:133` | Aba Sussurros | Dados corretos na linha | ⬜ |
| WHIS-03 | Responder | `Groups/UI/WhisperLog.lua:91` | Link "Responder" | Abre /w para a pessoa | ⬜ |
| WHIS-04 | Onde está (/who) | `Groups/UI/WhisperLog.lua:176` | Link "Onde está" | Abre o chat com `/who "Nome"` | ⬜ |
| WHIS-05 | Convidar | `Groups/UI/WhisperLog.lua:179` | Link "Convidar" | Convite enviado | ⬜ |
| WHIS-06 | Remover uma linha | `Groups/UI/WhisperLog.lua:88`, `Groups/Whispers.lua:35` | Link "Remover" | A linha some | ⬜ |
| WHIS-07 | Limpar o registro | `Groups/UI/Filters.lua:644`, `Groups/Whispers.lua:29` | Link "Limpar" no cabeçalho | Tudo some | ⬜ |
| WHIS-08 | Clique direito: menu do jogador (sem "copiar nome") | `Groups/UI/WhisperLog.lua:99`, `:36`, `:22` | Clique direito na linha | Menu do jogo aparece | ⬜ |
| WHIS-09 | Dica com a mensagem inteira | `Groups/UI/WhisperLog.lua:103` | Mouse na linha | Mostra o texto todo | ⬜ |
| WHIS-10 | Contador de não lidos na aba | `Groups/UI/Filters.lua:668`, `Groups/Whispers.lua:40` | Receber sussurro com outra aba aberta | Número na aba; abrir a aba → zera | ⬜ |
| WHIS-11 | Contador de não lidos no botão do minimapa | `Groups/Minimap.lua:34`, `:78` · `fgDB.unreadCounter` | Receber sussurro | Número no botão e na dica | ⬜ |
| WHIS-12 | Tamanho do registro | `Groups/Whispers.lua:19`, `Groups/Settings.lua:130` · `fgDB.whisperLogSize` (200, 50-1000) | Opções | Pôr 50 → guarda só os 50 últimos | ⬜ |

## Lançadores (minimapa, compartimento, atalho)

Na fase 2 estes itens mudaram (janela de opções própria e um lançador só): ver "Mudanças da fase 2". Depois do teste, os três botões voltaram (opções, erros, procurar grupo): ver "Ajustes depois do teste das fases 3 a 5".

| ID | Funcionalidade | Origem (arquivo:linha) | Como acionar | Como testar no jogo | Status |
|---|---|---|---|---|---|
| LAUNCH-01 | Botão do minimapa do Hub (besouro): esquerdo abre os erros, direito as opções | `Hub/Minimap.lua:77`, `Hub/Core.lua:540` | Clique no botão | Esquerdo → janela de erros; direito → opções | ⬜ |
| LAUNCH-02 | Arrastar o botão do Hub em volta do minimapa; ângulo salvo | `Hub/Minimap.lua:52`, `:27`, `:87` · `db.minimap.angle` (205) | Arrastar | `/reload` → botão no mesmo lugar | ⬜ |
| LAUNCH-03 | Número vermelho de erros da sessão no botão | `Hub/Minimap.lua:35` | `/foui test` | Aparece "1" vermelho | ⬜ |
| LAUNCH-04 | Mostrar/esconder o botão do Hub | `Hub/Options.lua:296`, `Hub/Minimap.lua:102`, `:123` · `db.minimap.hide` | Opção na página geral ou `/foui minimap` | Botão some/volta | ⬜ |
| LAUNCH-05 | Compartimento de addons do Hub: esquerdo erros, direito opções; dica com versão e contagem de erros | `Hub/Core.lua:540`, `:550`, `Hub/!ForeverHub.toc:10-12` | Menu de addons do minimapa | Mouse → "ForeverHub 1.0.0 · N erros"; cliques como no botão | ⬜ |
| LAUNCH-06 | Compartimento do ForeverMap: clique abre as opções | `Map/Core.lua:558`, `Map/ForeverMap.toc:10` | Menu de addons | Abre Opções > ForeverUI > Mapa | ⬜ |
| LAUNCH-07 | Compartimento do ForeverGroups: esquerdo janela, direito opções, dica | `Groups/Core.lua:245`, `:253`, `Groups/ForeverGroups.toc:12-14` | Menu de addons | Esquerdo → janela; direito → opções | ⬜ |
| LAUNCH-08 | Botão do minimapa do ForeverGroups: esquerdo janela, direito opções, arrastar; dica com não lidos | `Groups/Minimap.lua:40`, `:68`, `:26` · `fgDB.minimap.angle` (225) | Clique / arrastar | Esquerdo abre a janela; arrastar muda o lugar | ⬜ |
| LAUNCH-09 | Mostrar/esconder o botão do ForeverGroups | `Groups/Settings.lua:148`, `Groups/Minimap.lua:93` · `fgDB.minimap.hide` | Opções do ForeverGroups | Desmarcar → botão some | ⬜ |
| LAUNCH-10 | Tecla de atalho para abrir/fechar o ForeverGroups | `Groups/Bindings.xml:3`, `Groups/Core.lua:224-228`, `Groups/Settings.lua:155` | Opções > Teclas de atalho > ForeverGroups | Definir uma tecla → apertar abre e fecha a janela | ⬜ |
| LAUNCH-11 | Opções do Hub: página geral e 10 páginas (Bolsas, Vendedor, Personagem, Chat, Dicas, Interface, Janelas, Profissões, Gráficos, Câmera), montadas na primeira vez | `Hub/Options.lua:718`, `:744`, `:732` | Opções > AddOns > ForeverHub ou `/foui` | Todas as páginas abrem sem erro | ⬜ |
| LAUNCH-12 | Faixa "Recarregar" no rodapé quando uma opção pede `/reload` | `Hub/Options.lua:23`, `:218`, `Map/Settings.lua:21`, `:223` | Mudar uma opção marcada (recarregar) | Faixa laranja com botão Recarregar aparece em todas as páginas | ⬜ |
| LAUNCH-13 | Sub-opções ficam cinza quando a opção de cima está desligada | `Hub/Options.lua:60`, `Map/Settings.lua:46` | Desligar uma opção-pai | As filhas ficam cinza e sem clique | ⬜ |
| LAUNCH-14 | Página geral do Hub: botão do minimapa e lista de comandos | `Hub/Options.lua:295-298` | Opções > ForeverHub | Mostra a caixa do minimapa e o texto dos comandos | ⬜ |
| LAUNCH-15 | Opções do ForeverMap: página geral (comandos, `/way`, créditos), Mapa-múndi e Minimapa | `Map/Settings.lua:268`, `:423` | Opções > ForeverMap ou `/foui map` | As três páginas abrem | ⬜ |
| LAUNCH-16 | Opções do ForeverMap pedidas em combate abrem quando o combate acaba | `Map/Settings.lua:439`, `:451` | `/foui map` em combate | Chat avisa; ao sair do combate a página abre | ⬜ |
| LAUNCH-17 | Opções do ForeverGroups | `Groups/Settings.lua:161`, `:167` | Opções > ForeverGroups ou `/foui groups config` | Página abre | ⬜ |
| LAUNCH-18 | Botão de opções dentro das janelas (bolsas, brilho, ForeverGroups) | `Hub/Bags/Container.lua:946`, `Hub/Options.lua:520`, `Groups/UI/Filters.lua:507` | Engrenagem / botão | Cada um abre a página certa | ⬜ |

## Comandos

| ID | Funcionalidade | Origem (arquivo:linha) | Como acionar | Como testar no jogo | Status |
|---|---|---|---|---|---|
| CMD-01 | Abrir as opções (também `config` e `options`; apelido `/foreverui`) | `Hub/Core.lua:479-489` | `/foui` | Abre Opções > ForeverUI | ⬜ |
| CMD-02 | Lista dos comandos quando o subcomando não existe | `Hub/Core.lua:490-499` | `/foui ajuda` (qualquer palavra desconhecida) | Chat lista todos os `/foui ...` com a explicação | ⬜ |
| CMD-03 | Abrir/fechar o inventário | `Hub/Bags/Container.lua:1277` | `/foui bags` | Inventário abre/fecha | ⬜ |
| CMD-04 | Banco (offline longe do banqueiro) | `Hub/Bags/Container.lua:1278` | `/foui bank` | Banco abre com "(offline)" | ⬜ |
| CMD-05 | Depositar reagentes (no banco) | `Hub/Bags/Container.lua:1279` | `/foui deposit` | Reagentes vão para o banco | ⬜ |
| CMD-06 | Listar as bolsas e o tipo detectado | `Hub/Bags/Container.lua:1280` | `/foui bagtypes` | Chat: "1: [Bolsa de Ervas] family=32 Ervas" | ⬜ |
| CMD-07 | Mostrar como o banco deste cliente funciona (para copiar) | `Hub/Bags/BankInfo.lua:73`, `:160` | `/foui bankinfo` | Abre janela com o texto pronto para copiar | ⬜ |
| CMD-08 | Vender o lixo (no mercador) | `Hub/Bags/Merchant.lua:344` | `/foui junk` | Lixo vendido; longe do mercador → nada | ⬜ |
| CMD-09 | Janela de reabastecimento | `Hub/Bags/Merchant.lua:239`, `:345` | `/foui restock` | Abre a janela | ⬜ |
| CMD-10 | Definir item e quantidade a manter | `Hub/Bags/Merchant.lua:238`, `:260` | `/foui restock [link] 200` (0 tira) | Chat confirma; janela mostra a linha | ⬜ |
| CMD-11 | Janela de erros (apelido `bugs`) | `Hub/Errors/Window.lua:338`, `:339` | `/foui errors` ou `/foui bugs` | Abre/fecha a janela | ⬜ |
| CMD-12 | Voltar a pegar os erros ignorados | `Hub/Errors/Window.lua:331` | `/foui errors unignore` | Chat diz quantos voltaram | ⬜ |
| CMD-13 | Gerar um erro de teste | `Hub/Errors/Window.lua:340` | `/foui test` | Erro pego, aviso no chat, número no botão | ⬜ |
| CMD-14 | Restaurar as janelas movidas | `Hub/Mover/Mover.lua:273` | `/foui reset` | Janelas voltam ao padrão | ⬜ |
| CMD-15 | Janela do brilho | `Hub/Glow/Glow.lua:1458`, `:1569` | `/foui glow` | Abre/fecha a janela do brilho | ⬜ |
| CMD-16 | Ligar/desligar o brilho | `Hub/Glow/Glow.lua:1455` | `/foui glow on` / `/foui glow off` | Chat confirma; luz some/volta | ⬜ |
| CMD-17 | Depuração do brilho | `Hub/Glow/Glow.lua:1446` | `/foui glow debug` | Chat "depuração ligada/desligada" | ⬜ |
| CMD-18 | Estado do brilho | `Hub/Glow/Glow.lua:1449` | `/foui glow status` | Chat mostra o estado atual | ⬜ |
| CMD-19 | Ignorar o objeto mirado | `Hub/Glow/Glow.lua:1451`, `:1308` | `/foui glow ignore` | Chat "ignorado: Nome"; de novo desfaz | ⬜ |
| CMD-20 | Diagnóstico do farol de missão | `Hub/Glow/Glow.lua:1453`, `Hub/QuestGlow.lua:438` | `/foui glow quest` (com alvo) | Chat mostra objetivos lidos e se o alvo é necessário | ⬜ |
| CMD-21 | Resumo do ouro da sessão e do dia | `Hub/Gold.lua:81`, `:105` | `/foui gold` | Chat com ganho, gasto e saldo | ⬜ |
| CMD-22 | Mostrar/esconder a linha de desempenho | `Hub/Performance.lua:373`, `:389` | `/foui perf` | Linha aparece/some | ⬜ |
| CMD-23 | Medir o que aloca memória (rodar de novo para ver) | `Hub/Core.lua:505-535` | `/foui mem` | 1ª vez → "começou"; 2ª → lista por módulo e evento | ⬜ |
| CMD-24 | Copiar o chat selecionado | `Hub/Chat.lua:390` | `/foui copychat` | Abre o texto para copiar | ⬜ |
| CMD-25 | Diagnóstico das abas de um canal | `Hub/ChatTabs.lua:414`, `:431` | `/foui chattabs` | Chat mostra linhas e eventos guardados | ⬜ |
| CMD-26 | Mostrar os valores de gráficos e câmera | `Hub/CVars.lua:264` | `/foui cvars` | Chat lista os valores | ⬜ |
| CMD-27 | Voltar todos os gráficos e câmera ao padrão do jogo | `Hub/CVars.lua:265` | `/foui cvars reset` | Chat confirma; opções mostram o padrão | ⬜ |
| CMD-28 | Ligar/desligar o log de "contaminação" do jogo (Logs\taint.log) | `Hub/CVars.lua:275` | `/foui taintlog` | Chat diz ligado/desligado | ⬜ |
| CMD-29 | Mostrar/esconder o botão do minimapa do Hub | `Hub/Minimap.lua:123` | `/foui minimap` | Botão some/volta | ⬜ |
| CMD-30 | Mostrar/esconder a lista de compras | `Hub/Professions/Shopping.lua:426` | `/foui lista` | Janela aparece/some | ⬜ |
| CMD-31 | Esvaziar a lista de compras | `Hub/Professions/Shopping.lua:427` | `/foui lista limpar` (ou `clear`) | Lista vazia | ⬜ |
| CMD-32 | Abrir as opções do mapa (também `config`, `options`) | `Map/Core.lua:521-541` | `/foui map` | Abre Opções > ForeverUI > Mapa | ⬜ |
| CMD-33 | Ajuda do ForeverMap para subcomando desconhecido | `Map/Core.lua:542` | `/foui map xyz` | Chat mostra a linha de ajuda | ⬜ |
| CMD-34 | Destino por coordenadas pelo ForeverMap | `Map/Core.lua:526` | `/foui map way 45,2 33,1` · `/foui map way clear` | Igual ao `/way` | ⬜ |
| CMD-35 | Listar raros e vinhetas | `Map/Core.lua:528`, `Map/Rares.lua:375` | `/foui map raros` (ou `rares`) | Chat lista raros vistos e vinhetas do jogo | ⬜ |
| CMD-36 | Esquecer todos os raros | `Map/Rares.lua:376` | `/foui map raros limpar` (ou `clear`) | Chat confirma; ícones somem | ⬜ |
| CMD-37 | Ligar/desligar o mapa próprio | `Map/Core.lua:532`, `Map/OwnMap.lua:809` | `/foui map mapa` (ou `map`) | Chat "mapa próprio ligado/desligado" | ⬜ |
| CMD-38 | Ligar/desligar o minimapa próprio | `Map/Core.lua:534`, `Map/OwnMinimap.lua:581` | `/foui map minimapa` (ou `minimap`) | Chat confirma; minimapa troca | ⬜ |
| CMD-39 | O que o jogo desenha sob o cursor no mapa (todos: lista tudo) | `Map/Core.lua:538`, `Map/Pins.lua:446` | `/foui map pinos` / `/foui map pinos todos` (ou `pins all`) | Com o mapa aberto → lista os pinos sob o cursor | ⬜ |
| CMD-40 | Diagnóstico dos botões do mapa | `Map/Core.lua:536`, `Map/MapZoom.lua:247` | `/foui map botoes` (ou `buttons`) | Chat mostra se achou o botão de pinos | ⬜ |
| CMD-41 | Diagnóstico dos quadros do minimapa | `Map/Core.lua:530`, `Map/Minimap.lua:1226` | `/foui map quadros` (ou `frames`) | Chat descreve as peças do minimapa | ⬜ |
| CMD-42 | Destino rápido (quando o TomTom não está ativo) | `Map/Core.lua:548-552` | `/way 45,2 33,1` · `/way <mapa> x y` · `/way clear` · `/way` sozinho tira | Destino marcado/tirado; formato errado → chat mostra o uso | ⬜ |
| CMD-43 | Abrir/fechar a janela do procurar grupo | `Groups/Core.lua:230-241` | `/foui groups` | Janela abre/fecha | ⬜ |
| CMD-44 | Opções do ForeverGroups | `Groups/Core.lua:234` | `/foui groups config` (ou `options`) | Abre a página | ⬜ |
| CMD-45 | Restaurar a janela do ForeverGroups | `Groups/Core.lua:236` | `/foui groups reset` | Volta ao centro e tamanho padrão | ⬜ |
| CMD-46 | Ajuda do ForeverGroups | `Groups/Core.lua:238` | `/foui groups help` | Chat mostra os comandos | ⬜ |


## Mudanças da fase 0 (o que testar além das linhas acima)

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| F0-01 | Dados trazidos dos três addons no primeiro login | Logar → chat diz "configurações e dados do ForeverHub/ForeverMap/ForeverGroups trazidos"; `/foui migrate` mostra "trazido" com data | ⬜ |
| F0-02 | Dados por personagem (voos, mensagens) trazidos no primeiro login de cada um | Em cada personagem: `/foui migrate` → "este personagem: trazido" | ⬜ |
| F0-03 | Bolsas e banco dos outros personagens continuam aparecendo | Abrir as bolsas → seletor de personagem lista todos | ⬜ |
| F0-04 | Posições das janelas mantidas | Bolsas, banco, erros e procurar grupo abrem onde estavam | ⬜ |
| F0-05 | Uma entrada no menu de addons do minimapa | Clique → erros; clique direito → opções; Shift+clique → procurar grupo; dica mostra versão e erros | ⬜ |
| F0-06 | Opções numa categoria só | Opções > AddOns > ForeverUI: página "Módulos" e as páginas do Hub, Mapa, Mapa-múndi, Minimapa e Procurar grupo | ⬜ |
| F0-07 | Opções pedidas em combate abrem depois da luta | Em combate, `/foui` → aviso no chat; ao sair do combate a janela abre | ⬜ |
| F0-08 | Lista de comandos traduzida | `/foui ajuda` → lista com `map`, `groups`, `migrate` e os do Hub, em português | ⬜ |
| F0-09 | Tecla do procurar grupo | A tecla configurada antes abre a janela; aparece em Teclas de atalho > ForeverUI | ⬜ |
| F0-10 | Checagem de carga | Logar normalmente → nenhum aviso de "arquivos que não carregaram" | ⬜ |
| F0-11 | Pontes não carregam depois da migração | Depois de logar todos, `/foui migrate` → tudo "trazido"; apagar as 3 pastas não muda nada | ⬜ |

## Mudanças da fase 2 (o que testar além das linhas acima)

As opções saíram do painel do jogo para uma janela própria, e os três lançadores viraram um só. Os itens LAUNCH-01 a LAUNCH-18 acima descrevem o comportamento antigo; o que vale agora está aqui.

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| F2-01 | Janela de opções própria (`/foui`) | `/foui` → janela "ForeverUI" com a navegação: Geral; Interface (Bolsas e banco, Vendedor/saque/correio, Personagem e missões, Chat, Dicas, Tela e brilho, Janelas e erros, Profissões); Jogo (Gráficos, Câmera e jogo); Mapa (Mapa-múndi, Minimapa); Grupo (Procurar grupo); ForeverUI (Perfis). Abrir cada página: nenhuma dá erro e os valores são os de antes | ⬜ |
| F2-02 | Todas as opções antigas estão lá, com o mesmo efeito | Percorrer as seções de cada página comparando com as linhas BAG/VEND/CHAT/MAP/MINI/GRP acima; mudar algumas e ver o efeito na hora | ⬜ |
| F2-03 | Busca em todas as páginas | Digitar "colunas" → resultados com a trilha ("Bolsas e banco › Aparência"); clicar → abre a página e a linha pisca em dourado. "camera" (sem acento) acha "Câmera". Texto sem resultado → "Nada encontrado". O X limpa e volta à página | ⬜ |
| F2-04 | Dica de cada opção: descrição, aviso de recarregar e valor padrão | Mouse sobre uma opção → título, texto, "Vale depois de recarregar" em laranja (quando for o caso) e "Padrão: ..." | ⬜ |
| F2-05 | Sub-opções cinza enquanto a opção de cima está desligada | Desligar "Mostrar a barra de XP" → as de baixo ficam cinza e sem clique | ⬜ |
| F2-06 | Restaurar por seção | Mudar "Colunas das bolsas" → o "Restaurar" da seção acende → confirmar → volta ao padrão; seção já no padrão → botão apagado | ⬜ |
| F2-07 | Recarregar inteligente | Ligar uma opção "(recarregar)", como Minimapa quadrado → faixa laranja no rodapé; voltar ao valor de antes → a faixa some | ⬜ |
| F2-08 | Botão Recarregar funciona (botão seguro) | Com a faixa à mostra, clicar em Recarregar → a interface recarrega, sem aviso de "ação bloqueada". Mover a janela e clicar de novo → continua funcionando | ⬜ |
| F2-09 | Em combate a página fica coberta | Abrir as opções em combate → janela abre, página coberta com "Em combate..."; a navegação e a busca funcionam; ao sair do combate a página libera. Recarregar em combate → aviso no chat | ⬜ |
| F2-10 | Perfis: salvar, aplicar, apagar | Perfis → "Salvar as opções atuais..." → nome → aparece na lista com "N opções mudadas · data". Mudar algo, Aplicar o perfil → volta ao salvo. Apagar → some (opções em uso não mudam). Nome repetido → pergunta se substitui | ⬜ |
| F2-11 | Exportar e importar | "Exportar as opções atuais" → código "FOUI1:..." selecionado, Ctrl+C. "Importar um código..." → colar → vira o perfil "Importado dd/mm hh:mm" (não aplica sozinho). Código quebrado → aviso | ⬜ |
| F2-12 | Restaurar todas as opções | Perfis → "Restaurar todas as opções..." → confirmar → tudo no padrão; bolsas dos outros personagens, ouro, posições e marcadores continuam | ⬜ |
| F2-13 | Página em Opções > AddOns | Opções > AddOns > ForeverUI → uma página só, com o botão "Abrir as opções" (fecha o painel do jogo e abre a janela); sem as subpáginas de antes | ⬜ |
| F2-14 | Um botão no minimapa para tudo | Os botões antigos (besouro e procurar grupo) sumiram; um botão ForeverUI no lugar do besouro. Clique → procurar grupo; Shift+clique → opções; clique direito → menu (Procurar grupo, Erros, Opções, Brilho dos objetos, Lista de reabastecer, Esconder este botão); arrastar → move | ⬜ |
| F2-15 | Contagens no botão | `/foui test` → número vermelho no alto; sussurro recebido no procurar grupo → número dourado embaixo; desligar "Mostrar sussurros não lidos" → o dourado some | ⬜ |
| F2-16 | Minimapa quadrado | Com o minimapa quadrado, o botão fica no canto de cima à direita (onde ficava o besouro); o canto de baixo à esquerda ficou livre | ⬜ |
| F2-17 | Esconder e mostrar o botão | Menu → "Esconder este botão" → some e o chat explica; Opções > Geral → "Mostrar o botão no minimapa" volta; `/foui minimap` alterna | ⬜ |
| F2-18 | Menu de addons do jogo | Mesmos cliques do botão; dica com versão, erros e sussurros não lidos | ⬜ |
| F2-19 | Tecla para as opções | Opções > Teclas de atalho > ForeverUI → "Abrir ou fechar as opções" (e a do procurar grupo, que continua) | ⬜ |
| F2-20 | Página Geral | Mostra o botão do minimapa, as partes com estado (Ligado/Desligado) e "Abrir", os comandos, as teclas e os créditos dos dados do mapa | ⬜ |
| F2-21 | Gráficos e Câmera | Cada valor com controle, "Padrão", o que o jogo guardou e a legenda de custo; "Aplicar valores sugeridos" atualiza a página | ⬜ |
| F2-22 | Procurar grupo: mensagens por idioma | Trocar o idioma → as duas mensagens mostradas mudam; editar e apertar Enter ou clicar fora → salva; Esc → volta ao texto de antes | ⬜ |
| F2-23 | Controles deslizantes aceitam número digitado | Digitar "80" na caixa do "Tamanho do minimapa" → 80%; "1,25" num valor com decimais → aceita a vírgula | ⬜ |
| F2-24 | Barra de rolagem só quando precisa | Página curta (Dicas) → sem barra; página longa (Bolsas) → barra fina e neutra | ⬜ |

## Mudanças da fase 3: janelas no novo visual (o que testar além das linhas acima)

Todas as janelas próprias passaram para o sistema de design (corpo escuro, filete dourado, barra de título nova, botões, caixas, menus e barras de rolagem do tema). As funções são as mesmas; aqui está o que mudou de aparência ou de jeito de usar.

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| F3-01 | Bolsas e banco | B → janela nova: barra com a busca e os botões (opções, depositar, ordenar, bolsas); rodapé com espaços livres, ouro, moedas e botões do banco. O retrato no título abre o menu de personagens. Espaços vazios são poços arredondados; marcas (lixo, missão, inutilizável, nível, BoE) continuam | ⬜ |
| F3-02 | Busca das bolsas | Digitar filtra; Esc limpa; o X limpa; a busca do inventário e a do banco ficam iguais | ⬜ |
| F3-03 | Barra de bolsas | Cada bolsa num poço com realce; clicar, arrastar e soltar funcionam como antes | ⬜ |
| F3-04 | Reabastecer | `/foui restock` → espaço para soltar o item, colunas "Manter"/"Tem", lista em cartão, X por linha, "Comprar agora" como botão principal | ⬜ |
| F3-05 | Erros | `/foui test` → `/foui errors`: abas Sessão/Anterior/Tudo, filtro por addon (menu), "Locais", setas anterior/próximo com "2 / 5", Limpar, Ignorar, Copiar tudo e Copiar | ⬜ |
| F3-06 | Copiar chat | Botão do chat → janela com o texto num cartão com rolagem; também a versão curta dos links da web | ⬜ |
| F3-07 | Lista de compras e guia de profissões | Lista em cartão escuro com título dourado; botão de comprar no mercador (texto vermelho quando falta ouro); guia ao lado da janela de profissão com +/− e dica em duas linhas quando precisar | ⬜ |
| F3-08 | Linhas de XP e desempenho | Caixa escura com filete dourado suave que acende com o mouse; arrastar, clique direito e Shift+clique como antes | ⬜ |
| F3-09 | Brilho dos objetos | `/foui glow` → abas "Aparência"/"Ajustes" no topo (não mais na borda direita); tipos de objeto em quadros (o escolhido em ciano), efeitos em quadros, controles deslizantes com caixa de número, menu de fontes, cartões de ajustes | ⬜ |
| F3-10 | Procurar grupo | `/foui groups` → janela nova com o trilho de ícones à esquerda (o próprio e as abas da Blizzard), filtros num cartão (Procurar é o botão principal), busca por texto, nível em duas caixas, abas com o número de sussurros, lista em cartão com realce dourado | ⬜ |
| F3-11 | Salvar filtro | "Salvar filtro" abre o diálogo do ForeverUI (não mais a janela do jogo); nome repetido ou inválido pede de novo; Esc fecha só o diálogo | ⬜ |
| F3-12 | Botões do mapa | Zoom +/−, centralizar, mapa próprio (filete ciano quando ligado), marcadores e filtro em caixas escuras; dicas com título dourado; alça de redimensionar dourada | ⬜ |
| F3-13 | Marcadores | Paleta e caixa de nome no visual novo; Enter salva, Esc não salva; "Remover" em vermelho no menu | ⬜ |
| F3-14 | Painel de missões do mapa | Linha de informação, contagem 2/3 e faixa verde com as cores do tema, legíveis sobre o pergaminho (inclusive o XP, agora azul-petróleo escuro) | ⬜ |
| F3-15 | Clique direito não aciona botões | Clique direito em Limpar (erros), Comprar agora, Ordenar etc. → não faz nada; os que usam o direito de propósito (moedas, quadrado de cor do brilho, tecla do brilho, linhas da lista de compras) continuam | ⬜ |

## Mudanças da fase 3: chave dos personagens

No WoW Forever os personagens têm sobrenome, mas o jogo só dá o primeiro nome. Os dados de cada personagem eram guardados pelo primeiro nome ("Nome" nas bolsas, "Nome-Reino" no resto), e dois personagens com o mesmo primeiro nome no mesmo reino se sobrescreviam. Agora a chave é o GUID do personagem (`Core/Character.lua`: `F:CharKey`, `F:AdoptCharData`, `F:CharName`), e `ForeverUIDB.characters[guid]` guarda nome, reino, classe e nível de cada um.

- **Migração:** no login de cada personagem, a entrada antiga dele ("Nome-Reino" ou "Nome") passa para o GUID em: bolsas/banco/dinheiro (`db.realms[reino]`), ouro do dia (`db.gold.days`), profissões e lista de compras (`db.professions.chars`, `.list`), reabastecer (`db.merchant.restock`), lembretes (`db.reminders`), histórico do chat (`db.chatHistory`) e abas por canal (`db.chatTabs`). Nunca sobrescreve: se já houver dados no GUID, a entrada antiga fica onde está, intacta.
- **Quando:** a decisão é tomada uma vez, no login (`PLAYER_LOGIN`), antes de qualquer parte ler seus dados; nada é adotado antes disso, e sem GUID nada é salvo (só tabelas da sessão, nunca uma chave provisória).
- **Mesmo primeiro nome:** os dados antigos guardam o que os dois escreveram. Quem adota o nome antigo fica registrado (`ForeverUIDB.legacyClaims[reino][nome] = guid`), e daí em diante as sobras desse nome só vão para ele. Sem registro, vale a foto das bolsas sob o nome antigo (a última escrita): precisa ser da mesma classe e, se o dinheiro dela for diferente do dinheiro do personagem, ter a maior parte do equipamento que ele veste. Sem essa foto, o primeiro dos dois a logar fica com os dados antigos; o outro começa do zero. O que não é do personagem fica onde está.
- Personagens que ainda não logaram nesta versão continuam aparecendo com o nome certo (seletor das bolsas, dinheiro, dicas de contagem, dicas de profissão, destinatários do correio).

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| F3-G1 | Nada se perde na troca de chave | Antes de logar os outros personagens, abrir as bolsas → o seletor (retrato) lista todos com o nome e a cor da classe de antes; ver o banco offline e o dinheiro de um deles | ⬜ |
| F3-G2 | Migração no login de cada personagem | Logar cada personagem uma vez → bolsas, banco, dinheiro, ouro do dia (`/foui gold`), reabastecer (`/foui restock`), lista de compras e receitas conhecidas, lembretes, histórico do chat e abas por canal continuam como estavam | ⬜ |
| F3-G3 | Seletor das bolsas sem repetidos | Depois de logar um personagem, o seletor mostra ele uma vez só (não aparece mais um "Nome" velho ao lado) | ⬜ |
| F3-G4 | Mesmo primeiro nome não sobrescreve mais | Dois personagens com o mesmo primeiro nome no mesmo reino: logar um, guardar itens; logar o outro, guardar outros itens → o seletor mostra os dois ("Nome (nível N)"), cada um com suas bolsas, banco e dinheiro; `/foui gold` e `/foui restock` de cada um são separados | ⬜ |
| F3-G5 | Dados antigos de outro personagem ficam com ele | No caso acima, se havia dados antigos do mesmo nome: o personagem da outra classe não fica com eles (o seletor mostra "Nome (dados antigos)"); ao logar o dono, eles passam para ele e o "(dados antigos)" some | ⬜ |
| F3-G6 | Esquecer um personagem | Seletor → "Esquecer Nome" funciona tanto para quem já logou nesta versão quanto para quem ainda não; o personagem atual não aparece para esquecer; a janela do banco que mostrava esse personagem volta para o atual | ⬜ |
| F3-G7 | Contagens nas dicas dos itens | Passar o mouse num item que outros personagens têm → uma linha por personagem com o nome (não um código "Player-...") e a cor da classe, para os já migrados e os ainda não | ⬜ |
| F3-G8 | Dica de material de profissão | Material usado por receita de outro personagem → "(Nome)" depois da receita, não um código | ⬜ |
| F3-G9 | Destinatários do correio | Correio → seta ao lado do destinatário → lista os outros personagens da facção pelo nome (sem o atual, sem códigos, sem repetidos) | ⬜ |
| F3-G10 | Nível acompanha | Subir de nível → `ForeverUIDB.characters[guid].level` e o nível da foto das bolsas acompanham (visível no seletor quando há dois com o mesmo nome) | ⬜ |
| F3-G11 | Gêmeos da mesma classe | Dois personagens da mesma classe e mesmo primeiro nome, com dados antigos: logar o que NÃO foi o último a jogar antes da troca (dinheiro e equipamento diferentes da foto antiga) → ele começa sem as bolsas antigas, e o seletor mostra "Nome (dados antigos)"; logar o outro → ele fica com tudo e o "(dados antigos)" some | ⬜ |
| F3-G12 | Registro de quem adotou | Depois de F3-G11, `/dump ForeverUIDB.legacyClaims` → o reino com o nome apontando para o GUID de quem adotou; `/dump ForeverUIDB.characters` → esse personagem com `legacy = {realm, name}` | ⬜ |

## Mudanças da fase 4: interface do jogo no novo visual (o que testar além das linhas acima)

Nova página **Opções > Visual do jogo** (dicas, mapa-múndi, menus). O chat e o minimapa continuam com as opções nas próprias páginas. Ligar `/console taintLog 1` antes destes testes ajuda a pegar problema de "ação bloqueada".

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| F4-01 | Dicas no visual do ForeverUI | Passar o mouse em itens, criaturas e botões → caixa escura arredondada com filete fino; barra de vida da criatura por cima da caixa | ⬜ |
| F4-02 | Filete na cor da qualidade | Item verde, azul, roxo → filete na cor; item cinza/branco → filete dourado suave; depois uma criatura → filete neutro. Desligar a opção com a dica aberta → muda na próxima | ⬜ |
| F4-03 | Nome do jogador na cor da classe | Mouse num jogador → nome na cor da classe; NPC não muda | ⬜ |
| F4-04 | Comparar e links | Shift sobre um item (comparação), clicar num link de item no chat, recompensa de missão (dica embutida sem caixa dupla) | ⬜ |
| F4-05 | Moldura do mapa-múndi | Mapa em janela e maximizado, alternando: sem a pedra e a moldura do jogo, filete dourado nos quatro lados, título na fonte do tema, botões dourados; arrastar, redimensionar e o esmaecer ao andar continuam | ⬜ |
| F4-06 | Menus do jogo | Um menu suspenso das opções, clique direito num jogador/no chat, um submenu e reabrir o mesmo menu várias vezes → caixa escura com filete, itens por cima e clicáveis, sem caixa sobrando em outros menus; também com controle conectado | ⬜ |
| F4-07 | Desligar um visual | Desligar Dicas/Mapa/Menus em Visual do jogo → faixa de recarregar; depois de recarregar, o visual do jogo volta | ⬜ |
| F4-08 | Chat: janelas | Caixa escura arredondada atrás de cada janela, seguindo a opacidade escolhida no menu da aba (nunca mais clara que antes) e o clarear com o mouse | ⬜ |
| F4-09 | Chat: abas | Aba escolhida com texto claro e linha ciano embaixo; as outras em cinza; mensagem numa aba não escolhida → aba pisca em dourado (texto e brilho) até ser clicada | ⬜ |
| F4-10 | Chat: caixa de digitar | Parada: filete neutro; ao digitar: filete na cor do canal (verde em /g, azul em /p...) | ⬜ |
| F4-11 | Chat: barra de canais | Botões discretos com o fundo do tema ao passar o mouse; entrar num grupo → botão do grupo aparece alinhado à faixa das abas | ⬜ |
| F4-12 | Minimapa quadrado | Moldura dourada como as janelas, corpo escuro no vão, barra de cima com linha dourada; caixas dos cantos (rastreamento, calendário, gaveta de botões, clima) no tema, acendendo com o mouse | ⬜ |
| F4-13 | Esconder o minimapa | Tecla de mostrar/esconder o minimapa → nenhuma caixa escura vazia fica na tela | ⬜ |
| F4-14 | Minimapa: o resto igual | Zoom pela roda e o zoom extra com o minimapa próprio, ping, menu de rastreamento, gaveta de botões (ligada e desligada), lançador no canto de cima à direita, `/foui map quadros` | ⬜ |

## Mudanças da fase 5: HUD no Modo de Edição e `/foui cpu` (o que testar além das linhas acima)

O HUD do ForeverUI (linha de XP, linha de desempenho, lembretes) passa a se mover pelo **Modo de Edição** do jogo (Esc > Modo de Edição), com `/foui hud` como alternativa. O Modo de Edição só é escutado (callbacks `EditMode.Enter`/`EditMode.Exit`); ligar `/console taintLog 1` antes destes testes ajuda a pegar "ação bloqueada". Novo comando `/foui cpu`.

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| F5-01 | Caixas no Modo de Edição | Com a linha de XP e a de desempenho ligadas, abrir Esc > Modo de Edição → uma caixa ciano translúcida com o nome ("Experiência", "Desempenho") sobre cada uma; "Lembretes" aparece para classe com lembrete (mago, sacerdote, druida, bruxo, paladino, caçador, xamã, ladino) com a opção ligada | ⬜ |
| F5-02 | Visual da caixa | Mouse em cima → filete ciano e dica (arrastar, clique direito); arrastando → caixa e filete dourados | ⬜ |
| F5-03 | Arrastar e grade | Arrastar uma caixa e soltar → a linha vai junto e se encaixa numa grade de 8 px (soltar perto do meio horizontal → centralizada); `/reload` → continua no lugar novo | ⬜ |
| F5-04 | Clique direito | Clique direito numa caixa → a linha volta ao lugar padrão (XP embaixo no meio, desempenho no alto, lembretes acima do meio); `/reload` → continua no padrão | ⬜ |
| F5-05 | Fechar o Modo de Edição | Sair do Modo de Edição (Salvar ou Esc) → as caixas somem; as linhas ficam onde foram postas | ⬜ |
| F5-06 | Modo de Edição escondido por outro painel | Com o Modo de Edição aberto, abrir um painel do jogo que o esconde sem sair dele (se houver um nesta versão) → as caixas somem junto; ao voltar ao Modo de Edição → voltam | ⬜ |
| F5-07 | Nunca em combate | `/foui hud`, entrar em combate → as caixas somem e o chat avisa; arrastando quando o combate começa → nada se move; `/foui hud` em combate → aviso, nada aparece | ⬜ |
| F5-08 | `/foui hud` sem Modo de Edição | `/foui hud` → caixas aparecem e o chat explica; arrastar e clique direito como no Modo de Edição; `/foui hud` de novo → somem. Com tudo desligado → mensagem "nada do HUD para mover" | ⬜ |
| F5-09 | Botão nas opções | Opções > Geral > HUD → nota sobre o Modo de Edição e o botão "Mover o HUD agora" → a janela de opções fecha e as caixas aparecem; a busca por "modo de edição" ou "mover" acha o botão | ⬜ |
| F5-10 | Movimentos próprios continuam | Sem Modo de Edição: arrastar a linha de XP e a de desempenho, Shift+arrastar os ícones de lembrete e Shift+clique na de desempenho (coleta de lixo) → funcionam como antes; o lugar salvo é o mesmo que as caixas usam | ⬜ |
| F5-11 | Sem mancha (taint) | Depois de abrir/fechar o Modo de Edição e mover as caixas, mexer nas barras de ação e nos quadros do jogo no próprio Modo de Edição e salvar o layout, entrar em combate → nenhum "ação bloqueada" nem erro citando ForeverUI no taintLog | ⬜ |
| F5-12 | `/foui cpu` | Digitar `/foui cpu` → título e linhas: agora (últimos 60 quadros) e média da sessão em ms por quadro com % do jogo e % de todos os addons, pico em ms, quadros acima de 5/10/50/100 ms e a memória do ForeverUI; depois de uma luta de chefe também a média da luta | ⬜ |
| F5-13 | `/foui cpu` em combate e sem medidor | Em combate → a CPU aparece, a memória diz "só fora de combate"; se o medidor de addons do jogo estiver desligado ou ausente → uma linha explicando, sem erro | ⬜ |
| F5-14 | Lista de comandos | `/foui ?` → `hud` e `cpu` com a descrição no idioma do cliente | ⬜ |

## Ajustes depois do teste das fases 3 a 5 (o que testar além das linhas acima)

Pedidos do usuário depois de testar (capturas de 15/11/2026). Reiniciar o jogo: há arquivos novos (`Blizzard/StatusBars.lua`, `Blizzard/HudBars.lua`, `UnitFrames/`). Ligar `/console taintLog 1` antes.

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R6-01 | Três botões no minimapa de novo | Mochila (em cima à direita): clique abre as opções, clique direito o menu. Besouro (logo abaixo): clique abre os erros, direito as opções dele, número vermelho de erros. Portal (embaixo à esquerda): clique abre o procurar grupo, direito as opções dele, número dourado de sussurros não lidos | ⬜ |
| R6-02 | Mostrar/esconder cada botão | Opções > Geral > Botões do minimapa: desmarcar cada um → some (o besouro sobe para o canto quando a mochila some); `/foui minimap` mostra/esconde os três | ⬜ |
| R6-03 | Menu de addons do jogo | Clique em ForeverUI → abre as opções (não mais o procurar grupo); clique direito → menu; dica com versão, erros e sussurros | ⬜ |
| R6-04 | Botões da janela de bolsas com os ícones pintados | B → mochila (barra de bolsas), vassoura (ordenar), engrenagens (opções); no banco, frasco (depositar reagentes); no vendedor, moedas (vender lixo). Sem recorte, cores próprias | ⬜ |
| R6-05 | Fundo dos botões de ação translúcido | Espaços vazios das barras: caixa translúcida e filete mais fraco; Opções > Visual do jogo > Opacidade do fundo muda na hora (ações, bolsas e micromenu) | ⬜ |
| R6-06 | Barras de XP e reputação | Caixa escura arredondada, sem a moldura do jogo; XP roxa (azul descansado, com a faixa de descanso), reputação na cor do nível; marcas de divisão fracas (opção para desligar); texto na fonte do tema; brilho ao ganhar XP continua | ⬜ |
| R6-07 | Bolsas e micromenu do HUD | Caixas como as dos botões de ação; filete dourado ao passar o mouse; bolsa aberta com anel ciano; botão do micromenu com filete ciano enquanto a janela dele está aberta; avisos piscando continuam | ⬜ |
| R6-08 | Mapa-múndi alinhado | Caminho ("Mundo > Kalimdor > ...") começando na borda esquerda do mapa, sem "Mun..." cortado, no visual do tema; busca, contagem e engrenagem na mesma linha; filtro sobre a coluna de botões do mapa; fechar/maximizar como nas nossas janelas; cabeçalhos das missões discretos. Testar em janela, maximizado, com o registro aberto e fechado, e no modo controle | ⬜ |
| R6-09 | Chat: uma família de caixas | Abas, barra de canais, chat e caixa de digitar com o mesmo filete dourado suave e as pontas alinhadas; com o mouse no chat os quatro acendem juntos; abas não escolhidas legíveis | ⬜ |
| R6-10 | Chat: caixa de digitar sempre visível | Parada: caixa escura com "Enter para conversar"; ao digitar: o texto some e o filete toma a cor do canal (/g verde, /p azul); digitar algo e clicar fora sem enviar → o texto fica, sem o lembrete por cima | ⬜ |
| R6-11 | Quadros de unidade novos | Personagem, ajudante, alvo, alvo do alvo, foco e alvo do foco como a referência: retrato redondo no anel de bronze, disco do nível, placa com vida e mana. Clique esquerdo seleciona, direito abre o menu, dica do mouse | ⬜ |
| R6-12 | Quadros: auras e lançamento | Alvo e foco: buffs e debuffs (os seus maiores; os de outros jogadores também aparecem), borda na cor do tipo, tempo e acúmulos; barra de lançamento com ícone, nome e tempo; cinza quando não dá para interromper; "Interrompido" em vermelho, também numa canalização | ⬜ |
| R6-13 | Quadros: o resto | Pontos de combo (ladino, druida felino, também ao mudar de forma), felicidade do ajudante (caçador), totens embaixo do personagem (xamã: direito dispensa), mana do druida em forma, zzz descansando, espadas em combate, brilho de ameaça, alcance (alvo longe fica translúcido) | ⬜ |
| R6-14 | Quadros: Modo de Edição e opções | Modo de Edição: arrastar cada quadro, clique direito volta ao lugar, amostras sem alvo; Opções > Quadros de unidade: tamanho e largura mudam na hora sem deslocar o quadro; desligar tudo + recarregar → quadros do jogo de volta | ⬜ |
| R6-15 | Quadros em combate | Lutar, trocar de alvo, pôr totens, entrar e sair de forma; depois conferir `Logs\taint.log` e se apareceu "ação bloqueada" | ⬜ |

## Ajustes da segunda rodada de testes (o que testar além das linhas acima)

Pedidos de 15/11/2026 (capturas do banco, do minimapa em casa e do botão de sair do voo). Reiniciar o jogo: há um arquivo novo (`Blizzard/VehicleLeave.lua`).

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R7-01 | Posição das dicas | Opções > Dicas > "Onde as dicas aparecem": Fixas → no canto, como o jogo (também links do chat e áreas de missão do mapa). Junto ao mouse → no mundo, nos quadros de unidade, nos painéis, nos links do chat e no mapa a dica segue o cursor; dicas de botões continuam ao lado do botão | ⬜ |
| R7-02 | Banco com ícones | No banco: "Banco" (abrir a janela do jogo) e "Comprar espaço" viraram botões de ícone no rodapé, com dica; comprar fica cinza sem ouro | ⬜ |
| R7-03 | Botão de sair do voo | Num voo (mantícora) ou veículo: o botão de sair na caixa do tema com a seta pintada, filete dourado com o mouse, mais escuro ao apertar; clicar ainda faz descer. Opções > Visual do jogo tem a opção | ⬜ |
| R7-04 | Minimapa dentro de casas | Entrar numa estalagem, banco ou caverna: os serviços (estalajadeiro, banqueiro, leiloeiro, correio, ferreiro, instrutores...) aparecem com os nossos ícones, do tamanho dos mestres de voo, sem os do jogo. No menu de rastreamento, ligar/desligar um serviço mostra/esconde o nosso; desligar a opção (Minimapa) devolve os do jogo como estavam marcados. Ervas, minérios e peixes continuam com o ícone do jogo | ⬜ |
| R7-05 | Coordenadas no mapa | Abrir o mapa: caixa do tema embaixo, no meio, com "Jogador x, y"; com o mouse sobre o mapa também "Cursor x, y" em ciano. A linha de níveis da zona fica logo acima. Opção em Mapa-múndi | ⬜ |

Ícones: vassoura (ordenar), bolsa com "+" (comprar espaço), baú (banco) e seta sobre a pedra (sair do voo), gerados pelo prompt `temp/prompts/icons/04-hud-icons.md` e importados com `python -I tools/import_icon_sheets.py temp arte/icones/04-hud.png`.

## Ajustes da terceira rodada de testes (o que testar além das linhas acima)

Pedidos de 15/11/2026. Reiniciar o jogo: há arquivos novos (`Blizzard/SpellBook.lua`, `Blizzard/Cursor.lua`, `Media/Cursor/`).

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R8-01 | Quadros: barras sob o retrato | Personagem, alvo, foco, ajudante, alvo do alvo, em mais de uma largura: sem área preta entre o rosto e as barras; nome e números não entram embaixo do anel | ⬜ |
| R8-02 | Quadros: números | Valor de vida e mana na fonte numérica com contorno, em branco; percentual em dourado, legível nas barras azul, vermelha, verde e amarela | ⬜ |
| R8-03 | Missão: mapa → lista | Clicar num pino "…" de missão: a lista rola até ela (abrindo o cabeçalho), a linha fica marcada e a área fica mais forte; clicar de novo desfaz. Pinos juntos mostram a contagem e cada clique passa para a próxima. Shift+clique acompanha/para. Em combate: seleciona sem rolar, sem "ação bloqueada" | ⬜ |
| R8-04 | Missão: lista → mapa | Passar o mouse numa missão da lista: anel no pino e área mais forte; abrir os detalhes mantém o destaque. Com as áreas desligadas, só a da missão escolhida aparece | ⬜ |
| R8-05 | Mapa: "Mundo" | O caminho começa 10 px depois da borda esquerda, em janela e maximizado | ⬜ |
| R8-06 | Grimório no visual do ForeverUI | Abrir o grimório (também pela primeira vez em combate): corpo escuro, filete dourado, abas com a escolhida em ciano, ícones quadrados em caixas, nomes claros, busca e setas de página do tema; clicar e arrastar magias continua; a aba de talentos (mesma janela) também fica no visual | ⬜ |
| R8-07 | Cursores com os nossos ícones (experimental) | Mouse sobre vendedor, ferreiro, instrutor, estalajadeiro, mestre de voo, estábulo, inimigo, erva, minério, baú, boia de pesca: o cursor vira o nosso ícone (cinza fora de alcance); conversar e missão ficam do jogo. Se nada mudar: `/run print(SetCursor("Interface\\AddOns\\!ForeverUI\\Media\\Cursor\\buy"))` e mandar o resultado | ⬜ |

## Ajustes da quarta rodada de testes (o que testar além das linhas acima)

Pedidos de 15/11/2026. Reiniciar o jogo: há arquivos novos (`Blizzard/TotemBar.lua`, `Window.lua`, `Character.lua`, `Loot.lua`).

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R9-01 | Quadros: texto nítido | Nome e números na fonte principal do tema, só com sombra; nome 13 (11 nos pequenos). Conferir nitidez sobre barra verde e vermelha, nome longo cortado com "…" e "1.9K 91%" cabendo nos quadros pequenos | ⬜ |
| R9-02 | Quadros: ícone de combate | Em combate, as espadas cabem dentro do disco do nível; o número volta ao sair | ⬜ |
| R9-03 | Janela do personagem | Todas as abas (personagem, reputação, perícias, JxJ, moedas, estatísticas): corpo escuro, título, fechar e seta de recolher do tema; abas laterais com a escolhida em ciano; espaços de item com o filete na cor da qualidade; cabeçalhos e linhas dos atributos; barras de reputação e perícia no tema com as cores de sempre; +/− das listas; caixas de marcar | ⬜ |
| R9-04 | Janela de saque | Saquear vários itens, moedas e item de missão: caixas por linha, filete dourado com o mouse, filete do ícone na cor da qualidade, barra de rolagem do tema; também em combate | ⬜ |
| R9-05 | Grimório sem mudança | O grimório passou para a base comum de janelas: deve continuar igual | ⬜ |
| R9-06 | Barras de ação completas | Arte da barra principal (grifos, moldura, divisórias) some; setas e número de página do tema; possessão, veículo, botão extra e listas suspensas (formas, portais) no tema, com o chevron girando junto | ⬜ |
| R9-07 | Barra de totens (xamã) | Filete de cada botão na cor do elemento; espaço vazio com anel colorido; setas e lista de totens no tema, "sem totem" com o nosso X; invocar/recolher; `/reload` em combate aplica ao sair | ⬜ |

## Ajustes da quinta rodada de testes (o que testar além das linhas acima)

Pedidos de 15/11/2026. Reiniciar o jogo: há um arquivo novo (`Blizzard/CastBars.lua`).

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R10-01 | Áreas de missão no zoom | Zoom com a roda com áreas visíveis: as áreas acompanham o mapa durante o zoom e não pulam no fim; conferir a fluidez com muitas missões | ⬜ |
| R10-02 | Pinos sobrepostos | "!" de quem dá missão e "…" do registro lado a lado, sem um cobrir o outro; pinos agrupados não cobrem os vizinhos; clicar num agrupado várias vezes passa de missão em missão (a dica marca a escolhida) e depois limpa | ⬜ |
| R10-03 | Nível na dica do pino | "[31] Título" na cor da dificuldade, nos pinos do registro e nos de quem dá missão (também "Entregar" e "Em andamento") | ⬜ |
| R10-04 | Grimório alinhado | Nomes 13, grau 11, sem quebrar quando cabem; título alinhado aos ícones; linha na largura das magias; página e setas na borda direita. Clicar, arrastar e Shift+clicar magias, dentro e fora de combate, sem "ação bloqueada". A quantidade por página continua a do jogo (12; 26 maximizado) | ⬜ |
| R10-05 | Cura e custo previstos | Cura chegando: trecho verde translúcido depois da vida, nunca além do fim. Magia com tempo de lançamento: trecho escurecido no fim da mana, some ao terminar ou interromper | ⬜ |
| R10-06 | Ameaça | Com um inimigo em você: borda e brilho vermelhos na placa, anel aceso sem piscar; perto de puxar (grupo): amarelo suave. Em grupo ou com ajudante: % de ameaça ao lado do alvo e do foco, mudando de cor | ⬜ |
| R10-07 | Barra de lançamento | Lançar, canalizar, ser interrompido: caixa do tema, preenchimento dourado (canalizar ciano, interrompido vermelho, não interrompível cinza), faísca fina, nome e tempo nas fontes do tema, sem a arte dourada do jogo | ⬜ |
| R10-08 | Barras de ataque da arma | Mão principal, secundária e à distância: caixa do tema, preenchimento calmo, faísca, rótulos do tema; fora de alcance esmaece | ⬜ |
| R10-09 | Pontas das barras de XP e reputação | Preenchimento, faixa de descanso e divisões dentro das pontas arredondadas; ganhar XP anima; marcas de divisão ligam/desligam na hora | ⬜ |

## Detalhe do minimapa no mapa (21/11/2026)

Pedido de 21/11/2026, a partir do OpenMap (`Map/Close.lua`). Reiniciar o jogo: há um arquivo novo (`Map/MapDetail.lua`).

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R12-01 | Detalhe do minimapa ao aproximar | No nosso mapa, numa zona (ex.: Floresta de Elwynn), dar zoom com a roda até o máximo: a partir de ~2x as imagens do minimapa (árvores, estradas, casas) aparecem misturadas ao mapa pintado, chegando à intensidade da opção e, da metade do zoom máximo em diante, crescendo até o minimapa dominar no zoom máximo (o desenho pintado quase some; ajustado em 21/11 porque ficava fraco), sem emendas entre os quadrados e no lugar certo (estradas e lagos batendo com o desenho). Afastar: somem aos poucos. Na vista inteira da zona: nada. Repetir numa zona grande (Sertões: antes não aparecia nada) e numa pequena: o detalhe entra no mesmo zoom nas duas | ⬜ |
| R12-02 | Onde não aparece | Altaforja e Cidade Baixa: nunca; Ventobravo, Orgrimmar, Penhasco do Trovão, Darnassus: no máximo metade; cavernas, masmorras e o mapa-múndi: nunca. No mapa do continente com zoom máximo: só se os quadrados ficarem grandes | ⬜ |
| R12-03 | Opções | Opções > Mapa-múndi > Zoom e tamanho: "Detalhe do minimapa ao aproximar" desliga na hora; "Intensidade do detalhe" muda a mistura enquanto arrasta | ⬜ |
| R12-04 | Botão "Mapa 3D" (22/11) | Na coluna de botões à direita do mapa, abaixo do de centralizar, o botão do olho de águia: clicar acende (borda colorida) e o mapa passa a mostrar as imagens do minimapa por inteiro em qualquer zoom, inclusive a zona inteira (Sertões também) e as capitais; clicar de novo volta ao normal (só ao aproximar). A escolha fica guardada. Mesma opção em Opções > Mapa-múndi > Zoom e tamanho, "Sempre o mapa 3D". Altaforja e Cidade Baixa: nunca. Com "Detalhe do minimapa ao aproximar" desligado, o botão some | ⬜ |

## Mapa da masmorra (22/11/2026)

Pedido de 22/11/2026; análise em `docs/ANALISE-MAPA-MASMORRA.md`. Dentro da masmorra o jogo não dá posição (`UnitPosition`: nil, testado em Uldaman): o mapa mostra a masmorra e os chefes, e o minimapa do jogo, no lugar dele, mostra onde você está. Reiniciar o jogo: há arquivos novos (`Map/DungeonMap.lua`, `Map/Data/DungeonMaps.lua`, `Map/Data/DungeonReal.lua`, `Map/Media/Dungeons`, `Map/Media/DungeonsReal`). Não aparece com o OpenMap carregado.

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R13-01 | Mapa da masmorra ao abrir o mapa | Dentro de uma masmorra clássica (ex.: Uldaman), abrir o mapa: no lugar do mapa aparecem o nome da masmorra, "Em: <subzona>", o mapa desenhado do andar, os chefes numerados e a lista "Chefes" à esquerda. Fora de masmorra: o mapa normal | ⬜ |
| R13-02 | Minimapa no lugar dele | Com o mapa da masmorra aberto, o minimapa continua no canto da tela, no tamanho e na moldura de sempre (até 22/11 ele ia para dentro do mapa; o usuário pediu que ficasse no lugar). Onde você está, só ele mostra | ⬜ |
| R13-03 | Mapa 3D | Botão "Mapa 3D": a masmorra vista de cima como o minimapa do jogo a desenha (as salas montadas), com zoom e arrastar; "Mapa desenhado" volta. A escolha fica guardada. Masmorras de várias alas (Monastério Escarlate: 4) mostram "Parte 1/4" com `<` `>`. Sem chefes no 3D; clicar num chefe da lista volta ao desenhado nele. Sem 3D (arquivos do jogo criptografados: Cidade Afogada, Bastião Faucenegra, Terraço do Moldador, Krol'dok, Prisão de Alcaz): um quadro "Esta masmorra não tem mapa 3D" com o botão "Mapa desenhado", em vez do verde. Nunca verde: imagem que não carrega vira o mesmo quadro ("reinicie o jogo"). As imagens do 3D agora são TGA com RLE, como as da DungeonJournal (o BLP saía verde, 22/11) | ⬜ |
| R13-04 | Andares | Masmorra com andares (Uldaman, Minas Mortas): "<" e ">" trocam o andar; clicar num chefe da lista abre o andar dele e aproxima nele. Deixar aberto o andar em que você está e fechar o mapa: na próxima vez, naquela subzona, o mapa já abre nesse andar | ⬜ |
| R13-05 | Chefes | Passar o mouse num chefe: nome (em português quando conhecido) e se já foi derrotado. Matar um chefe: fica marcado (ícone cinza e um visto, na lista também). Clique direito no chefe marca ou desmarca à mão | ⬜ |
| R13-06 | Zoom e arrastar | Roda aproxima onde está o cursor (até 4x), arrastar move; clique direito no mapa vai para o mapa do mundo | ⬜ |
| R13-07 | Mapa do mundo | Botão "Mapa do mundo": volta o mapa normal e aparece o botão "Mapa da masmorra" no canto para voltar. Fechar e abrir o mapa: volta o da masmorra | ⬜ |
| R13-08 | Masmorras do Forever | Salão dos Thanes, Ruínas de Lordaeron, Prisão de Alcaz, Cidade Afogada, Bastião Faucenegra etc.: o mapa desenhado (copiado da DungeonJournal para `Map/Media/Dungeons`, 22/11) e "Arte do mapa: DungeonJournal" no canto, também com a DungeonJournal desligada. Também: os botões do topo à direita não ficam mais embaixo dos botões de zoom do nosso mapa | ⬜ |
| R13-09 | Opção | Opções > Mapa-múndi > Masmorras: "Mapa da masmorra ao abrir o mapa dentro dela" desligada: o mapa normal dentro da masmorra | ⬜ |

## Inspecionar NPC e bestiário (22/11/2026)

Pedido de 22/11/2026; mockup em `docs/interfaces/inspecionar.html`. Código em `Bestiary/` (Core, Rules, Learn, Window, Settings). **Reiniciar o jogo:** há arquivos novos (`Bestiary/*.lua`, `Media/Creatures/*.tga`) e uma tecla nova em `Bindings.xml`. Os ícones dos tipos de criatura vêm da folha 67 (`temp/prompts/icons/67-bestiary-icons.md`, importada em 22/11).

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R14-01 | Abrir | Com um NPC hostil no alvo: `/foui inspect` abre a janela na ficha dele; de novo, fecha. Sem alvo: abre na aba Bestiário. `/foui inspect lobo` abre o bestiário já buscando. Escape fecha. A janela abre onde foi deixada | ⬜ |
| R14-02 | Tecla | Opções do jogo > Atalhos > ForeverUI: "Inspecionar o alvo (ou o bestiário)" aparece; com uma tecla posta, faz o mesmo que o comando | ⬜ |
| R14-03 | Menu do alvo | Clique direito no quadro do alvo (e do foco) com um NPC: "Inspecionar" no fim do menu, abre a janela nele. Com um jogador: não aparece. **Conferir que "Definir foco" e os ícones de alvo do mesmo menu continuam funcionando** (o item é adicionado por `Menu.ModifyMenu`). Opção "“Inspecionar” no menu do alvo" desligada: some | ⬜ |
| R14-04 | Modelo 3D | O modelo do NPC aparece no painel da esquerda; `+`/`−` e a roda aproximam e afastam, `<` `>` e arrastar com o botão esquerdo giram, o anel restaura. Os botões ficam meio apagados e acendem com o mouse | ⬜ |
| R14-05 | Título, medalhão e placa | Título com o nome e, em cinza, "Nível 31 Elite · Morto-vivo"; o medalhão com o ícone do tipo (folha 67); embaixo do modelo, as etiquetas de classificação (dourada para elite e raro) e reação (vermelha, amarela ou verde) e "zona · ID" | ⬜ |
| R14-06 | Visão geral ao vivo | Vida e recurso com valores e cor do jogo, mudando ao bater nele; a ficha (nível na cor de dificuldade, tipo, família de fera, classe, reação, velocidade, ameaça "você N%" em combate); auras dele com o filete na cor do tipo (Magia azul) e a dica da aura com o mouse, mais "Bônus de Magia: N · removem: ..."; a barra do que ele conjura, com "pode / não pode ser interrompida" | ⬜ |
| R14-07 | Seguir o alvo | Ligado: trocar de alvo para outro NPC troca a janela. Desligado: a janela fica no NPC; enquanto ele estiver numa placa de nome ou no mouse continua "Ao vivo"; longe, vira "Do bestiário" (sem vida, auras e conjuração) e o modelo continua | ⬜ |
| R14-08 | ~~Fraquezas: grimório~~ (removido em 24/11, R16-01) | Com um paladino diante de um Morto-vivo: Exorcismo, Ira Sagrada e Esconjurar Morto-vivo em verde "funciona". Com um mago diante de um Humanoide: Polimorfia funciona; diante de um Morto-vivo: "não funciona" (só em Humanoide, Fera e Bicho). A dica da linha é a da magia. **Conferir o nome do tipo no cliente** (se aparecer "O tipo deste NPC ainda não é conhecido" com o NPC no alvo, o nome do tipo em português não foi reconhecido: anotar qual é) | ⬜ |
| R14-09 | ~~Fraquezas: aprendido em combate~~ (removido em 24/11: o cliente não dá o registro de combate) | Lutar com um NPC: "Escolas de magia" conta os golpes por escola, com % resistido; "poucos golpes" até 5; um NPC imune a uma escola fica "imune" em vermelho. Atordoar um NPC imune (ex.: Martelo da Justiça num chefe): a ficha "Atordoar" fica vermelha e a magia aparece em "Pelo seu grimório" como "não pega". "Habilidades vistas" lista o corpo a corpo e as magias dele com quantas vezes e o maior golpe | ⬜ |
| R14-10 | Bestiário | NPCs que você teve como alvo, passou o mouse ou viu na placa de nome entram na lista (amistosos não, a menos que a opção esteja ligada); busca por nome ou zona sem acento; filtro de tipo e "Só elites e raros"; clicar mostra o modelo de longe ("carregando o modelo..." por um instante na primeira vez); "Ver ficha" abre a Visão geral dele; "Esquecer este" pergunta e apaga. Os dados são da conta: entrar com outro personagem e conferir a lista | ⬜ |
| R14-11 | Opções | Opções > Jogo > Inspecionar e bestiário: "Aprender em combate" desligado para de contar golpes na hora; "Esquecer o bestiário" pergunta e apaga tudo; "Restaurar o lugar da janela" | ⬜ |
| R14-12 | Masmorra | Dentro de uma masmorra: a janela abre sem erro; a vida pode virar "?"; o que foi aprendido fora continua aparecendo | ⬜ |
| R14-13 | Confirmar a API | No alvo um NPC, rodar `/dump UnitResistance("target", 6)` e `/dump UnitArmor("target")`: se devolverem algo diferente de zero, avisar (a ficha poderia mostrar resistências e armadura de verdade) | ⬜ |
| R14-14 | Sem erro de rolagem (22/11) | Com a janela aberta na Visão geral, lutar com um NPC (e numa masmorra): nenhum erro "ScrollUtil.lua:219: attempt to compare ... secret number". Quando o jogo esconde a vida, a barra fica cheia com "?" e o ícone de aura escondido vira a interrogação |
| R14-15 | Gaveta "Equipamento" na inspeção | Clique direito num jogador > Inspecionar (amigo e, se o jogo deixar, inimigo de outra facção: anotar): à direita da janela, depois da coluna de marcadores, a gaveta com Resumo (nível médio de item, tipo de armadura, talentos "Árvore (a/b/c)" se o jogo responder), Atributos (força... espírito e armadura), Resistências (zero em cinza) e Outros bônus. Conferir uns números somando os itens à mão. Trocar para JxJ ou Guilda: some; voltar: aparece. **Reiniciar o jogo** (arquivo novo `Bestiary/PlayerGear.lua`) |
| R14-16 | Itens ainda não carregados | Inspecionar alguém com itens que você nunca viu: o rodapé mostra "Carregando N item(ns)..." e a soma se completa sozinha em seguida. Opção "Atributos do equipamento ao inspecionar um jogador" desligada: a gaveta some na hora |
| R14-17 | Abas laterais (22/11) | As abas Visão geral, Fraquezas e Bestiário viraram marcadores na borda direita da janela, como no personagem e na guilda: o escolhido em ciano e um pouco mais para fora, dica com o nome; "Ao vivo" e "Seguir o alvo" foram para a barra de título. Ícones da folha 68 (23/11): Visão geral = lupa sobre a ficha, Fraquezas = escudo rachado com flecha ciano; basta `/reload`, os arquivos já existiam. **Reiniciar o jogo** (arquivos novos em `Media/Tabs`) |
| R14-18 | Vida sempre "?" (22/11) | Um NPC no alvo, amistoso ou inimigo, fora e dentro de masmorra: a barra de vida mostra quanto falta e o texto "valor / máximo (N%)", mudando ao bater nele; o mesmo no recurso. Rolar a Visão geral: vida e recurso ficam parados no alto, sem erro de rolagem. Ficha: "Classe" mostra a classe do jogo (Guerreiro, Mago...) ou "—", nunca o nome do NPC; a placa mostra a zona atual em vez de "?" |
| R14-19 | ID do NPC | No alvo um NPC, `/dump UnitGUID("target")`: anotar o GUID. A placa mostrou "ID 262143" para o Batedor Raroul, que parece um valor fora do formato; se o número do NPC no GUID não for esse, o bestiário guarda NPCs com o ID errado |
| R14-20 | Painel "Equipamento" dentro da janela (22/11) | Inspecionar um jogador: a janela fica 240 mais larga e o painel aparece dentro dela, à direita dos espaços, separado por uma linha, com os marcadores na nova borda; "Classe Nível N" e "Nível de item médio" continuam centralizados sobre os espaços. JxJ ou Guilda: a janela volta ao tamanho normal. O painel mostra Resumo, Atributos, Resistências e Outros bônus (antes vinha vazio: a soma dava erro). Com a skin da janela de inspecionar desligada: gaveta à parte depois dos marcadores. Se ainda vier vazio, abrir o besouro e mandar o erro |

## Ajustes da sexta e sétima rodadas de testes (o que testar além das linhas acima)

Pedidos de 15/11/2026. Reiniciar o jogo: há arquivos novos (`Blizzard/Nameplates.lua`, `ObjectiveTracker.lua`, `Auras.lua`).

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R11-01 | Janela do personagem alinhada | Aberta e recolhida, nas seis abas: borda em volta de tudo, modelo dentro dela, título centralizado, linha entre os painéis; nível do item no canto de cima e durabilidade embaixo, sem se encostar | ⬜ |
| R11-02 | Abas com borda e grudadas | Abas laterais do personagem, abinhas do topo do personagem e abas do grimório: caixas com borda, grudadas, escolhida em ciano, dourada com o mouse; clicar perto da borda pega a aba certa | ⬜ |
| R11-03 | Zoom do mapa | A roda dá zoom no cursor e para de seguir o personagem; o botão de centralizar, reabrir o mapa ou trocar de mapa voltam a seguir | ⬜ |
| R11-04 | Grimório mais cheio | Ícones 40 px, nomes 14, cartão em volta das páginas. Lançar e arrastar magias do grimório, dentro e fora de combate | ⬜ |
| R11-05 | Áreas de missão no minimapa | Com uma missão escolhida, esfolar vários bichos numa zona com outras áreas: as outras continuam no minimapa (no pior caso se atualizam em ~2 s) | ⬜ |
| R11-06 | Placas de identificação | Inimigo, neutro, aliado, jogador (cor da classe), sem dono: caixa, preenchimento, fontes, caixinha do nível, alvo ciano, foco dourado, barra de lançamento; estilos padrão e clássico; em masmorra sem erro | ⬜ |
| R11-07 | Lista de missões lateral | Cabeçalhos do tema com +/−, títulos nas cores de dificuldade, objetivos discretos (concluídos em verde), botões redondos com os nossos pinos, faixa ao passar o mouse; usar item de missão pela lista dentro e fora de combate | ⬜ |
| R11-08 | Buffs e debuffs | Ícones no canto com a caixa do tema: debuff na cor do tipo, buff dourado, encantamento de arma roxo; cancelar buff com clique direito (também em combate); seta de recolher; auras dos quadros de unidade iguais | ⬜ |
| R11-09 | Sem "Font not set" | Abrir o Modo de Edição com o quadro do ajudante: nenhum erro | ⬜ |

## Vendedor e treinadores no novo visual (o que testar além das linhas acima)

Pedido de 15/11/2026. Reiniciar o jogo: há arquivos novos (`Blizzard/Merchant.lua`, `Blizzard/Trainer.lua` e os ícones `Media/Tabs/merchant_*`, por enquanto cópias de outros ícones até a folha de `temp/prompts/icons/52-merchant-icons.md`). As duas janelas também têm liga/desliga em Opções > Interface > Visual do jogo.

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| VEN-01 | Janela do vendedor | Fundo escuro com borda dourada, retrato do vendedor no medalhão, título e fechar do tema; abas Comprar e Recomprar como marcadores à direita (escolhida em ciano, nome na dica) | ⬜ |
| VEN-02 | Itens do vendedor | Cada item numa caixa escura, ícone com a borda na cor da qualidade, borda dourada com o mouse; item que não pode usar ou comprar com fundo avermelhado; lugares vazios mais apagados. Comprar (clique direito), comprar várias (Shift), arrastar para a bolsa e vender arrastando para a janela continuam iguais | ⬜ |
| VEN-03 | Páginas, botões e dinheiro | Setas de página nas nossas caixas (cinza quando não dá), linha acima da faixa de baixo; consertar tudo, consertar um (fica aceso no modo conserto), conserto pela guilda e vender lixo com nossos ícones, cinza quando o jogo desativa; último item vendido numa caixa; caixas de dinheiro e moedas escuras; filtro na nossa caixa | ⬜ |
| VEN-04 | Aba Recomprar | Doze itens nas caixas, medalhão com o nosso ícone de recompra, sem a faixa de baixo; voltar para Comprar traz o retrato do vendedor | ⬜ |
| TRN-01 | Treinador de classe | Fundo escuro, retrato no medalhão, lista num cartão escuro com a nossa barra de rolagem; cada habilidade numa caixa com o ícone na nossa caixa, nome claro, requisitos discretos (vermelho quando falta), preço; escolhida em ciano; o que ainda não pode aprender mais escuro; botão Treinar e filtro nas nossas caixas; dinheiro numa caixa escura | ⬜ |
| TRN-02 | Treinador de profissão | Barra de perícia arredondada em ciano com o texto por cima; categorias com cabeçalho do tema, régua e +/−; recolher e abrir categoria; a linha da próxima patente (quando aparece) num cartão próprio acima da lista; aprender uma profissão nova (pede confirmação) | ⬜ |
| TRN-03 | Treinador de ajudante (caçador) | Lista sem categorias, pontos de treino na caixa de baixo, custo em pontos em cada linha | ⬜ |
| TAX-01 | Mapa de voo (arquivo novo `Blizzard/Taxi.lua`: reiniciar o jogo) | Fundo escuro com borda dourada, título e fechar do tema, borda discreta no mapa; asas da sua facção onde dá para voar, anel ciano onde você está, asa cinza onde não dá (vermelha com o mouse), asinha apagada nos pontos distantes de uma rota; anel dourado com o mouse; rotas em ciano; clicar voa | ⬜ |
| SKN-01 | Peças comuns movidas para o Kit | Correio (abas laterais, medalhão), coleções, guilda, calendário, legado e profissões (filtros e listas suspensas) com a mesma cara de antes | ⬜ |
| AH-01 | Casa de leilões (arquivo novo `Blizzard/AuctionHouse.lua` e ícones `Media/Tabs/auction_*`, provisórios até a folha de `temp/prompts/icons/54-auction-icons.md`: reiniciar o jogo) | Fundo escuro com borda dourada, retrato do leiloeiro no medalhão, título e fechar do tema; Comprar, Vender e Leilões como marcadores à direita (escolhido em ciano, nome na dica); dinheiro numa caixa escura | ⬜ |
| AH-02 | Comprar | Busca, filtro, favoritos e Buscar nas nossas caixas; categorias como linhas (categoria em caixa elevada, subcategorias recuadas, escolhida em ciano); resultados em linhas com hover dourado e escolhida em ciano, cabeçalhos em caixas com a seta de ordenação nossa; clicar num item abre a compra: cabeçalho do item quadrado com a cor da qualidade, lances e arremate, quantidade e Máx nas nossas caixas | ⬜ |
| AH-03 | Vender | Arrastar um item para o espaço: caixa do item quadrada; quantidade, preço (ouro, prata, cobre), duração e Publicar nas nossas caixas; caixa de arremate; lista de preços à direita nas nossas linhas | ⬜ |
| AH-04 | Leilões | Abas Leilões e Lances no topo nas nossas caixas (escolhida em ciano); lista da esquerda e listas da direita nas nossas linhas; cancelar leilão, lance e arremate; a janela de confirmação de compra na nossa caixa | ⬜ |
| SKN-02 | Caixa de entrada, caixa de dinheiro e abas laterais no Kit | Correio (nome, assunto, ouro/prata/cobre) e vendedor (dinheiro e moedas) com a mesma cara de antes | ⬜ |
| CHR-01 | Personagem: modelo e slots | Fundo do modelo escuro em degradê com halo ciano atrás do personagem e sombra no chão (sem a imagem da raça); botões de zoom, girar e restaurar (passar o mouse no modelo) nas nossas caixas com +, −, setas e anel; slot vazio com o nosso ícone pintado apagado (também colar, anéis, berloques e munição: ícones novos, reiniciar o jogo); equipar e tirar um item troca na hora | ⬜ |
| DRS-01 | Provador (arquivo novo `Blizzard/DressUp.lua`: reiniciar o jogo) | Fundo escuro com borda dourada, seu retrato no medalhão, título e fechar do tema; modelo no nosso fundo (degradê, halo ciano, sombra) com zoom/girar/restaurar nas nossas caixas; lista de conjuntos e Salvar, Link do conjunto, Reiniciar e Fechar nas nossas caixas; botão da lista de aparências com seta (direita abre, esquerda fecha) e a lista ao lado num cartão escuro; o provador pequeno da casa de leilões (Ctrl+clique num item lá) também no tema | ⬜ |
| TMG-01 | Transmogrificar (arquivo novo `Blizzard/Transmog.lua`: reiniciar o jogo; liga/desliga em Opções > Interface > Visual do jogo) | Fundo escuro com borda dourada, nosso ícone de aparências no medalhão, título e fechar do tema, filete entre as roupas e o personagem; "Exibir itens equipados" e o ícone de cada roupa na nossa caixa (borda ciano na roupa vestida); cada roupa numa linha (dourada com o mouse, a escolhida em ciano) e a nossa barra de rolagem; "Comprar espaço de roupa" na nossa caixa com o nosso + verde (cinza quando não dá); "Salvar roupa" no botão dourado; custo numa caixa escura; modelo no nosso fundo com zoom/girar/restaurar nas nossas caixas; caixas "Esconder Espaços Ignorados" e "Embainhar arma" nossas; cada espaço numa caixa escura com a borda pelo estado (dourada suave livre, dourada com aparência, cinza oculto, apagada sem transmog, ciano o escolhido), o ícone do item recortado e o nosso ícone pintado do espaço quando vazio; olho, aviso e seta do espaço continuam funcionando; abas Itens/Conjuntos personalizados/Situações nas nossas caixas (escolhida em ciano) sobre um cartão escuro; busca, Origens e listas suspensas nossas; título do espaço dourado com filete; "Livre" e "Mostrar equipamento" nas nossas caixas com anel (o escolhido em ciano); cartões de aparência e de conjunto com a nossa borda (ciano no aplicado, apagada no conjunto incompleto, dourada com o mouse); setas de página nossas; Situações: caixa dos quatro menus num cartão, menus, caixa "Situações habilitadas", Padrões, Novo conjunto e Aplicar mudanças nas nossas caixas. Testar: trocar de roupa, aplicar uma aparência, ocultar um espaço, comprar espaço, salvar e trocar de aba | ⬜ |
| QLG-01 | Registro de missões (painel do mapa) | Ícone de cada missão é o nosso (em andamento / pronta para entregar, versão clara quando escolhida), como no rastreador; caixa de rastrear nossa com o visto em ciano; passar o mouse acende uma faixa dourada na missão inteira; a missão escolhida tem faixa e borda ciano; títulos e objetivos na nossa fonte; barra de rolagem nossa. Os botões ▶ são do addon Spoken (não mexidos) | ⬜ |
| TRN-04 | Treinar tudo | Botão à esquerda de Treinar com o custo total (vermelho se faltar dinheiro; aí aprende dos mais baratos até acabar); clicar aprende tudo o que está disponível; profissão nova ou patente de profissão ficam de fora (Treinar, com a pergunta do jogo); some no treinador de ajudante (desativado); habilidade que depende da anterior pede um segundo clique; dica com quantidade e total | ⬜ |
| TRN-05 | Grimório: aba "O que treinar" (arquivos novos: reiniciar o jogo) | Aba nova depois das abas do grimório; abre uma página com as magias da sua classe por grupo: disponível agora, falta um grau anterior, próximos níveis (até 2), precisa de talento, mais adiante e já aprendidas (fechado); cada linha com ícone, nome e grau, nível na cor de dificuldade, o que falta (vermelho) e o preço (vermelho se faltar dinheiro; "Missão" para as que vêm de missão); cabeçalho com +/-, quantidade e total; totais de agora e dos próximos níveis no topo; desconto de 10% quando Honrado com uma capital da sua classe; dica da magia; Shift+clique põe o link no chat; clicar numa aba do grimório ou buscar volta para as magias. Dados copiados do What's Training (`tools/convert_whatstraining.py`) | ⬜ |

## Janela de conversa e missões (o que testar além das linhas acima)

Arquivos novos (`Blizzard/Dialogue/`, `Media/Dialogue/`): reiniciar o jogo. Desligar o DialogueUI antes (com ele ativo a nossa janela fica desligada e o chat avisa).

| ID | O quê | Como conferir | ✓ |
|----|-------|---------------|---|
| DLG-01 | Conversa com NPC | Falar com um NPC com opções: cartão do NPC (retrato grande, nome, `<título>` e barra de reputação da facção quando o tooltip a nomeia); título da janela "Conversa"; saudação como citação (barra dourada); seções Missões e Conversa; linhas em cartão com destaque no hover, número 1-9, nosso ícone, nível colorido e selo Pronta/Disponível/Em andamento (prontas primeiro); opção já escolhida apagada com um visto; botão "[Esc] Até logo" à direita; NPC com uma única opção automática continua indo direto | ⬜ |
| DLG-02 | Aceitar missão | Faixa colorida no topo pelo tipo (nova ciano, lendária laranja, raide roxo, masmorra azul, PvP vermelho, elite dourado; comum sem faixa); ícone do tipo num quadrado; selos (Nova, "Nível N · dificuldade", Masmorra/Raide, Elite, Grupo (N), PvP, Diária/Semanal); texto como citação; Objetivos com losangos; Recompensas ("Escolha uma:", "Você também receberá:" com moedas e XP); botões "[Esc] Recusar" e "[Espaço] Aceitar"; vinda da lista do NPC, Esc volta à lista | ⬜ |
| DLG-03 | Progresso | Seção Entrega: cada item/moeda num cartão com "tem / precisa" (vermelho até completar, verde com visto) e barra de progresso; ouro exigido numa linha; Continuar apagado com o motivo à esquerda do rodapé ("Faltam 60 Seda", com cadeado) e no tooltip; selo "Em andamento"; trava de alguns segundos quando a missão cobra muito ouro | ⬜ |
| DLG-04 | Concluir | Recompensas em cartões com a cor da qualidade; escolhida com borda ciano e visto redondo; "+N%" verde na melhor melhoria e moeda dourada no maior preço de venda; nota "[Tab] trocar recompensa" no rodapé (continua lá ao trocar); moedas compactas e XP; Concluir só depois de escolher | ⬜ |
| DLG-05 | Confirmação e código | Opção que cobra (ex.: resetar talentos) ou pede código: a pergunta aparece dentro da nossa janela, não na caixa do jogo | ⬜ |
| DLG-06 | Masmorras | Dentro de masmorra/raide aparece a janela do jogo (opção ligada); ao sair, a nossa volta | ⬜ |
| DLG-07 | Livros, cartas e placas | Ler um livro, uma carta do correio e uma placa: nossa janela com ícone do tipo, título, texto, páginas (setas, Espaço/→ e ←), Esc fecha | ⬜ |
| DLG-08 | Spoken | Com o Spoken: a voz toca sozinha como antes; botões de tocar/pular no título da janela | ⬜ |

## Ajustes de 16/11/2026 (o que testar além das linhas acima)

Arquivos de mídia novos (`Media/Window/medal_*.tga`): reiniciar o jogo.

| ID | O quê | Como conferir | ✓ |
|----|-------|---------------|---|
| R8-01 | Transmog: janela da roupa | Nova roupa e editar roupa: janela no nosso visual (campo do nome, lista "Todos os ícones", barra de rolagem, Ok/Cancelar nossos); cada ícone da grade na nossa caixa (dourada com o mouse, ciano no escolhido) ao rolar; abas centralizadas sobre o cartão; borda e filete do título inteiros; setas de página dentro do cartão | ⬜ |
| R8-02 | Medalhão das janelas | Quadrado de cantos arredondados com aro dourado nítido e ícone maior (vendedor, treinador, correio, transmog, leilão, provador); retrato do jogo recortado no mesmo formato; sem encostar no título. Procurando grupo, Legado, Coleções e Guilda ainda redondos | ⬜ |
| R8-03 | Quadros de grupo/raide | Células planas: ícone de classe, nome numa linha (cortado com "…") e ícone de função à direita; ajudantes sem ícone de classe; tanque principal/veículo com o ícone do jogo; bordas de alvo, ameaça e mouse; trocar o grupo em combate (arruma ao sair) | ⬜ |
| R8-04 | Guilda sem guilda | Painel "Guilda" no nosso cartão, com ícone pintado, título e texto centralizados, sem a imagem de fundo do jogo; "Entrar ou Criar Comunidade" com o nosso "+" | ⬜ |
| R8-05 | Cor de reação | NPC neutro (ex.: Marceneiro) amarelo na placa e nos quadros de alvo/foco; hostil vermelho; amistoso verde; o neutro fica vermelho na placa só em combate com você | ⬜ |
| R8-06 | Retrato do foco | O retrato do foco não troca sozinho com o tempo; só muda ao trocar de foco | ⬜ |
| R8-07 | Esmaecer fora de alcance | Alvo/foco só esmaecem além do alcance das magias; ao reaparecer voltam opacos; quem não dá para atacar nem ajudar nunca esmaece | ⬜ |
| R8-08 | Minimapa: missão selecionada | Clicar no "?" de uma missão no minimapa a seleciona (Shift+clique acompanha); a selecionada mostra o emblema claro; a dica diz "Clique: selecionar a missão" | ⬜ |
| R8-09 | Áreas de missão no minimapa (refeitas) | Minimapa quadrado e sem girar, várias missões na zona. Sem abrir o mapa em nenhum momento: (1) matar/saquear vários bichos de objetivo seguidos; (2) andar entre subzonas e cidades da zona; (3) mudar o zoom do minimapa várias vezes; (4) pegar e entregar missões; (5) pedra de regresso / sair de masmorra; (6) com o mapa-múndi aberto em outra zona, dar zoom no minimapa. Em todos: as áreas nunca somem (missão nova pode levar ~2 s para aparecer). Se sumirem: `/foui map areas` logo em seguida e mandar o texto | ⬜ |
| R8-10 | Janela de missões maior | Conversa, aceitar, entrega e recompensa: janela mais larga (560), texto 14, cartões e linhas mais altos, botões do rodapé mais altos; nada cortado nem sobreposto (título longo, muitas etiquetas, 6 recompensas, 4 itens de entrega) | ⬜ |
| R8-11 | Botões e cliques de missão | "Continuar" e "Completar" liberados na hora (só missão que cobra 500 g ou mais de 5% do seu ouro espera 2 s). Clicar numa recompensa logo ao abrir a página e enquanto saqueia/recebe ouro: seleciona de primeira. Abrir a missão pulando (Espaço apertado): não aceita sozinha | ⬜ |
| R8-13 | Missão aceita sem ícone gigante | Aceitar várias missões seguidas (também a primeira depois de /reload): o ícone da missão na lista lateral só aparece com um fade, sem crescer | ⬜ |
| R8-14 | Correio: nome completo | Mandar algo a um alt pelo botão de destinatários: o nome vem com sobrenome (depois de um envio a ele com o nome completo digitado); sem "Insira o nome completo" | ⬜ |
| R8-15 | Áreas de missão no minimapa (3ª versão) | O mesmo roteiro do R8-09. Com o mapa-múndi aberto em outra zona, as áreas do minimapa somem e voltam ao fechá-lo. Se sumirem fora disso: `/foui map areas log` | ⬜ |
| R8-16 | Janelas vestidas em combate | Entrar em combate, `/reload`, e ainda em combate abrir personagem, grimório, talentos, profissões, correio, coleções, guilda, Legado: abrem no nosso visual (antes: no do jogo até o combate acabar). Uma janela protegida ainda espera. Conferir que nenhum "Ação bloqueada" aparece no chat | ⬜ |
| R8-17 | Addon concorrente | Com o FlareUI (ou Bartender4, Plater, TipTac...) ligado: no login o chat diz "visual de X deixado para o Y" e só aquele visual nosso fica de fora | ⬜ |
| R8-18 | Roda do mouse sobre janelas | Com uma janela aberta (personagem, grimório...), rodar o mouse sobre ela: a câmera dá zoom normalmente. Com Ctrl apertado: a janela muda de escala | ⬜ |
| R8-19 | Minimapa sempre quadrado | Ligar e desligar "Girar minimapa" nas opções do jogo; entrar num lugar fechado: o minimapa do jogo continua quadrado | ⬜ |
| R8-12 | Janelas paradas | Abrir o Legado: arrasta pela barra do título. Com o Legado (ou o grimório) aberto, abrir e fechar o mapa, o personagem, a bolsa: ele não muda de lugar nem de tamanho. Fechar e abrir de novo: o jogo escolhe o lugar outra vez (salvo se você o arrastou). Opções > Janelas > "Janelas abertas ficam onde estão" desligado: volta o comportamento do jogo | ⬜ |
| R8-20 | `/foui cpu rec` | `/foui cpu rec` → "gravando". Jogar alguns minutos (uma luta, abrir o mapa, a bolsa). `/foui cpu rec` de novo → até 15 linhas "evento @arquivo:linha" com ms, ms/s, chamadas, média e pico, a mais pesada primeiro. `/foui mem` durante a gravação a para e mostra a memória | ⬜ |
| R8-21 | `/foui cpu` com os dados de missões | `/foui cpu` fora de combate: a última linha diz quanto os dados de missões do mapa ocuparam (~MB) ou "não montados" com quem dá missão desligado | ⬜ |
| R8-22 | `/foui taint` | `/foui taint` → "vigiando 8 tabelas". Abrir e fechar janelas, o mapa, entrar e sair de combate. `/foui taint` de novo → "parado: N campos". `/foui taint report` lista o que foi anotado, com data, "[combat]" e o addon culpado (o ForeverUI em vermelho); `/foui taint clear` apaga. **Mande o relatório**: cada campo culpando o ForeverUI é uma pista de "ação bloqueada" | ⬜ |
| R8-23 | Alcance só com alvo | Com alvo ou foco: o quadro fica apagado fora de alcance como antes. Sem alvo nem foco: `/foui cpu rec` por um minuto não lista nada de alcance | ⬜ |
| R8-24 | Aba "O que treinar" | Grimório > O que treinar: a lista da sua classe, as magias de missão da sua raça e os descontos de reputação como antes (os dados das outras classes deixaram de ser montados) | ⬜ |
| R8-25 | Brilho de missão: criatura marcada por outro | Com o brilho nas criaturas de missão, outro jogador acerta uma delas primeiro: o brilho esmaece. Sem nenhuma criatura acesa, nada é escutado | ⬜ |
| R8-26 | Login e /reload | Login e `/reload`: opções, bolsas, mapa e grupos com as configurações de sempre (os tratadores de carga agora se desligam depois de rodar) | ⬜ |
| R8-27 | Totens ativos sob o quadro do jogador | Fora e dentro de combate, ponha um totem: o ícone com o tempo aparece logo abaixo do nosso quadro do jogador; clique direito o recolhe; ao acabar, some. Vale também depois de `/reload` com totens no chão | ⬜ |
| R8-28 | Ícones das abas do personagem | Janela do personagem: a 2ª aba (Gerenciador de equipamentos) mostra a armadura e a 3ª (Títulos) a bandeira com a coroa; passe o mouse para conferir o nome de cada uma. Com mascote (caçador/bruxo), a 4ª fica com o retrato do mascote | ⬜ |
| R8-29 | Marcadores do DungeonJournal no nosso mapa | Com o nosso mapa ligado, use "Mostrar no mapa" do DungeonJournal (um doador de missão, uma entrada de masmorra): o X / ícone dele aparece no mesmo ponto e tamanho que no mapa do jogo, segue o zoom e a rolagem, o clique e a dica dele funcionam. Volte a uma visão acima (continente): aparece no ponto certo, se o DungeonJournal o mostrar. Desligue o nosso mapa (`/foui map mapa`, mapa fechado): os marcadores voltam ao mapa do jogo do tamanho de antes | ⬜ |
| R8-30 | Ícones das abas do grimório | Grimório (P): as abas das especializações (xamã: Elemental, Aperfeiçoamento, Restauração) com os nossos ícones pintados, iguais aos da janela de talentos; a aba Geral com o nosso ícone pintado da classe; mascote e transmogrificação com o ícone do jogo. Troque de aba e abra/feche o grimório: os ícones não se trocam entre as abas | ⬜ |
| R8-31 | Personalizar bônus, penalidades e lançamento do alvo | `/foui` › Quadros de unidade › Alvo e foco: mude o tamanho dos seus e dos de outros (os ícones já na tela mudam), ícones por linha (0 = largura das barras), máximo de penalidades / bônus, desligue os de outros; altura da barra de lançamento (texto acompanha) e o lugar (acima / abaixo / oposto); com o lançamento no mesmo lado das auras, as auras ficam depois dela, sem sobrepor. Ligue "Foco com ajustes próprios" e mude a seção Foco: só o foco muda. Tudo vale sem /reload (em combate, ao sair) | ⬜ |
| R8-32 | Rastreador de missões alinhado | Com missões no rastreador (uma com objetivo concluído, como uma de reputação): sob o título "Missões" só o filete dourado, sem a faixa escura do jogo atrás; o ✓ verde de um objetivo concluído fica na coluna dos traços "-", logo à esquerda do texto e na altura da primeira linha, sem invadir a coluna dos ícones de missão. Aceite uma missão nova (o cabeçalho anima): a faixa não volta. À direita, os filetes (e o fundo, com opacidade no Modo de Edição) passam ~20 px dos botões ▶ / item, a mesma folga dos títulos à esquerda; o texto quebra no mesmo lugar de antes e o item de missão continua clicável | ⬜ |
| R8-33 | Missão selecionada no minimapa | Selecione (rastreie) uma missão em andamento da zona: no minimapa aparece o nosso distintivo claro de missão selecionada ("..." ou "?" se concluída) e não o marcador dourado padrão do jogo (deve ficar coberto). Vale com o nosso minimapa e com o do jogo (em lugar fechado). Complete um objetivo que mude o ponto da missão: o distintivo acompanha. Clique nele: a seleção sai e ele some. Se o marcador do jogo aparecer ao lado do nosso (fora do ponto), anote a distância | ⬜ |
| R8-34 | Boneco de durabilidade no tema | **Reiniciar o jogo** (arquivo novo `Blizzard/Durability.lua`). Com uma peça gasta (amarela no jogo) ou quebrada: o boneco perto do minimapa num cartão escuro translúcido (o chão aparece por trás) com borda dourada suave; peças inteiras em cinza discreto, a gasta em âmbar, a quebrada em vermelho. Com arma / escudo / à distância gastos, o cartão acompanha a largura. Dica ao passar o mouse e posição no Modo de Edição continuam do jogo. Desligar em `/foui` › Visual do jogo › Barras de ação e HUD (com /reload) | ⬜ |
| R8-35 | Botão social com o chat no tema | Com "Esconder os botões ao lado do chat" ligado (padrão), /reload: o botão social (bonequinho amarelo com o número de amigos online) continua à esquerda, acima do chat; clique abre a lista de amigos e os avisos de entrada rápida em grupo aparecem ao lado dele. Os outros botões (menu, canais, voz) seguem escondidos | ⬜ |
| R8-36 | Addons só com botão de minimapa no menu | Com o GearQuestForever ativo, /reload e espere uns segundos: no menu da engrenagem do minimapa aparece "GearQuest" com o ícone dele (o número da engrenagem conta ele). Clique: abre o GearQuest. Mouse em cima: a dica dele ao lado do menu. DungeonJournal, ForeverUI e Spoken continuam uma vez só (sem repetidos) | ⬜ |
| R8-37 | Janela social no tema | **Reiniciar o jogo** (arquivo novo `Blizzard/Social.lua`). Abra a janela social (O ou o botão social): fundo escuro com borda dourada, retrato no medalhão, nosso botão de fechar; barra do Battle.net sem a arte (status, menu e BattleTag nas nossas caixas); abas na coluna da direita como nas outras janelas, a selecionada em ciano, com ícones pintados. Amigos: busca e "Filtrar" nas nossas caixas, títulos ("Lista de amigos") como faixas com +/−, cartões nas nossas caixas (amigo Battle.net com tom ciano, desconectado mais apagado, borda dourada com o mouse), botão de convite quadrado, barra de rolagem fina, "Adicionar novo amigo" na nossa caixa. Troque para Aliados recentes, Solicitações e Raide (Info e Converter em raide nas nossas caixas). Recolher/expandir os títulos, convidar, sussurrar (clique direito) e trocar de aba funcionam como antes. Em combate com a janela aberta: nada quebra ; o medalhão do canto superior esquerdo mostra um ícone fixo da janela (o desenho próprio: três bustos e um balão de fala; não troca com a aba; **reiniciar o jogo**: textura nova)| ⬜ |
| R8-38 | Lance no leilão sem sobreposição | /reload, abra a casa de leilões e escolha um item com lance: as três caixas de moedas (ouro, prata, cobre) terminam antes do botão "Dar lance", com uma folga; o botão continua no mesmo lugar e clicável; digitar o valor e dar lance funcionam. Confira também na aba Leilões › Lances | ⬜ |
| R8-39 | Um ponto por missão no nosso mapa (com MapUtils) | Com o MapUtils ativo, /reload, abra o nosso mapa numa zona com missões: cada missão tem um só distintivo (nada de um segundo ponto colado ao lado). Os marcadores do DungeonJournal continuam aparecendo (R8-29) | ⬜ |
| R8-40 | Nível no chat de quem tem sobrenome | Entre num grupo e espere alguém falar no [Gr]: o nível aparece antes do nome de todos do grupo (com sobrenome, como "Val Jordan"), não só de quem é da guilda ou foi visto no /who. Mire (alvo) ou passe o mouse em alguém de fora e espere ele falar no /dizer: o nível aparece também. Quem nunca foi visto continua só com o ícone da classe | ⬜ |
| R8-41 | Vida e poder sem resumir | `/foui` › Quadros de unidade › desligue "Números resumidos (2.1K)": vida e mana/raiva/energia passam a mostrar o número inteiro com ponto de milhar (2.130; não é mais 2130), sem /reload, **inclusive no seu quadro e no do grupo** (lá o jogo esconde o valor do addon; o separador vem do formatador do próprio jogo, escolhido no carregamento: se ainda aparecer 2059, rode `/run print(AbbreviateNumbers(2059,{breakpointData={{breakpoint=1000,abbreviation="",significandDivisor=1,fractionDivisor=1000,abbreviationIsGlobal=false}}}), BreakUpLargeNumbers(2059))` e mande o resultado); religue: volta a 2.1K. Confira nos quadros pequenos (alvo do alvo, mascote) se o número cabe | ⬜ |
| R8-42 | Ícones pintados das abas sociais | Abra a janela social: as abas (amigos, aliados recentes, solicitações, raide; entrada rápida e recrutar amigo quando aparecem) com os ícones pintados novos, nítidos, sem fundo | ⬜ |
| R8-43 | Marcadores do DungeonJournal no lugar e no nosso visual | Marque masmorras no DungeonJournal e abra o nosso mapa na zona e depois no continente: o marcador fica na entrada certa nos dois (nada solto no mar), com o nosso ícone de masmorra no lugar da "casinha" do jogo. Se algum ícone estranho aparecer, ponha o mouse em cima e use `/foui map pinos`: a linha diz de quem é (ForeverUI, addon: <nome> ou o pino do jogo) | ⬜ |
| R8-44 | Marcadores da conta ou de cada personagem | `/foui` › Mapa › Marcadores: "Marcadores guardados para" = A conta toda (padrão, como antes). Mude para "Cada personagem": os marcadores atuais somem do mapa e do minimapa (continuam guardados na lista da conta); ponha um no personagem X, entre no Y: lá não aparece. Volte para "A conta toda": os da conta reaparecem. O botão "Remover todos" mostra e limpa só a lista em uso | ⬜ |
| R8-45 | Breadcrumb do nosso mapa | Com o nosso mapa ligado, abra o mapa no Mundo e clique num continente e depois numa zona: a barra no alto mostra "Mundo > Reinos do Leste > Dun Morogh" (a última apagada, é a que está aberta); clique em "Reinos do Leste" ou "Mundo": volta para ele. Feche e abra o mapa: a barra acompanha o mapa mostrado. Desligue o nosso mapa: a barra do jogo volta | ⬜ |
| R8-46 | Sem pinos soltos de outros addons | Com o nosso mapa ligado, abra o mapa no Mundo e entre numa zona (Dun Morogh) pelo nosso mapa: nenhuma "casinha" cinza nem segundo distintivo de missão espalhados pela zona. Se ainda aparecer algo, mouse em cima e `/foui map pinos` | ⬜ |
| R8-47 | Quadros de grupo próprios | **Reiniciar o jogo** (arquivo novo `UnitFrames/Party.lua`). Entre num grupo: os quadros antigos do jogo somem e aparecem os nossos, à esquerda (mover pelo Modo de Edição / `/foui hud`): retrato quadrado, vida e poder ocupando a altura toda, função (medalhão redondo com aro dourado, o mesmo do localizador de grupo) + nome (com sobrenome, fonte menor) sobre a vida, sem ícone de classe; quadro um pouco mais estreito (196 px); sem função marcada, o nome começa no início da barra, % e valor embaixo dela, poder na barra de poder, com folga entre os textos e as bordas da vida; cor da vida em `/foui` › Quadros de unidade › Cor da vida no grupo (igual aos outros quadros / cor da classe / verde), muda na hora; cura chegando (sua ou de outro) aparece como um trecho verde-claro depois do fim da vida (quando chega ao fim da barra, a ponta fica arredondada como a barra, sem canto quadrado; **reiniciar o jogo**: texturas novas `Theme/Media/corner_*`), some quando a cura cai (opção `/foui` › Quadros de unidade › Curas a caminho); nível num quadradinho arredondado no canto do retrato, na cor da dificuldade; coroa nossa (pintada) no líder, dourada; prateada no assistente (**reiniciar o jogo**: arquivos de textura novos). Clique seleciona, clique direito abre o menu (convidar, promover, inspecionar). Borda ciano no seu alvo, vermelha com aggro, nos outros dourada como a placa do seu quadro e do alvo (mesma cor, mesmo aro e a mesma sombra suave em volta); longe fica apagado; morto/desconectado: retrato cinza e o estado. Converta em raide: somem. Desligue em `/foui` › Quadros de unidade › Grupo (pede /reload). Textos nítidos: nome 11, valores 12, poder 11, nível 11, sem borrão nem "sombra dupla" sobre a vida clara da cor da classe (compare com a captura de 17/11); no jogador e no alvo os textos também ficam nítidos | ⬜ |
| R8-48 | Janela de inspecionar no tema | **Reiniciar o jogo** (arquivo novo `Blizzard/Inspect.lua`). Inspecione outro jogador (clique direito no retrato › Inspecionar): janela maior que a do jogo (420 × 490), espaços de item 8 px afastados e o modelo ocupando o centro; corpo escuro com filete dourado, nosso botão de fechar, o medalhão com o ícone da classe dele; abas laterais como marcadores (retrato, JxJ, Guilda: esta só se ele tiver guilda), a escolhida em ciano; espaços de item nas nossas caixas com o filete da qualidade, vazios com o nosso ícone cinza; fundo nosso atrás do modelo (sem a moldura do jogo). Troque de aba (JxJ, Guilda) e inspecione outro jogador: tudo acompanha. Na aba Guilda: estandarte, nome (dourado, maior), facção e número de integrantes num bloco só, centrado na janela. Passe o mouse nos itens: dica do jogo. Desligue em `/foui` › Visual do jogo › Janelas e menus › "Janela de inspecionar no visual do ForeverUI" (pede /reload) | ⬜ |
| R8-49 | Janela da guilda maior | /reload, abra a guilda (J): a janela inteira aparece 15% maior (textos, linhas, espaços). `/foui` › Visual do jogo › Janelas e menus › Tamanho da janela da guilda (abaixo de "Guilda e comunidades"): mude entre 80% e 150% com a janela aberta, muda na hora; em combate, aplica ao sair. Maximize / minimize e troque de aba (chat, membros, informações): continua no tamanho escolhido. Confira se a janela cabe na tela e se outra janela aberta ao lado não fica por cima | ⬜ |
| R8-50 | Nível no chat: guilda, emotes e quem fala por perto | /reload. Fale com alguém da guilda que você nunca mirou: a 1ª linha [G] pode vir sem nível, as seguintes (até ~1 min depois) já com. Emotes de outros ("X dança") ganham ícone e nível. Alguém falando com você em alvo, foco ou mouse em cima: já na 1ª linha. Quem fala de longe e nunca foi visto continua só com o ícone (com as placas de aliados desligadas, o jogo não diz o nível) | ⬜ |
| R8-51 | Entrega de missão do DungeonJournal com o nosso ícone | /reload, com o nosso mapa ligado. No DungeonJournal, marque no mapa um lugar de entrega de missão ("entregar aqui"): no nosso mapa aparece o nosso selo de missão completa ("?" dourado no círculo escuro), não o anel do jogo; passar o mouse não acende brilho. Os marcadores de masmorra continuam com a nossa casinha | ⬜ |
| R8-52 | Mapa: zoom pela roda mais leve | Com o nosso mapa ligado, abra um continente cheio (muitos pinos e missões no diário) e dê várias roladas de zoom seguidas: os pinos acompanham o deslizar no tamanho certo, sem engasgo; quando o zoom para, os agrupamentos e o anel da missão selecionada se ajustam (pode haver um "estalo" leve no reagrupamento, é esperado). As áreas de missão continuam coladas no mapa durante o deslizar. `/foui map areas log` depois do zoom: **não** aparece uma linha "draw ... px" por quadro, só quando muda o mapa ou as missões | ⬜ |
| R8-53 | Mapa: marcadores de outros addons | Com o DungeonJournal marcando uma rota com vários marcadores: todos aparecem no nosso mapa ao abrir, inclusive quando o DungeonJournal cria vários de uma vez (antes, às vezes um só aparecia ao reabrir). Navegue no nosso mapa para outra zona (clique numa zona do continente fora de onde o mapa abriu): aparece, embaixo no meio, acima das coordenadas, "Marcadores de outros addons só aparecem em <zona>, o mapa em que o jogo abriu"; volte para a zona original: a linha some e os marcadores voltam | ⬜ |
| R8-54 | Mapa: diário de missões em combate | Em combate com missão de matar/coletar (vários `QUEST_LOG_UPDATE` por segundo), com `/foui cpu rec` ligado: o Mapa não aparece mais entre os maiores consumidores por esses eventos. Ao concluir um objetivo, o nosso mapa (aberto) e o minimapa atualizam o selo da missão em até ~0,5 s; fechado, ao abrir o mapa os pinos já vêm certos. `/foui map areas`: a linha "data pointed there N times, X a minute" mostra a taxa de reapontagem; anote o valor numa sessão normal (cidade, caverna, combate) para fechar o M-05 | ⬜ |
| R8-55 | Mapa: subir da zona para o continente | Com missões em andamento numa zona (áreas azuis e selos "..." do nosso mapa), abra o mapa nessa zona e suba para o continente pela navegação do nosso mapa: **nenhuma** área azul nem selo "..." aparece no mar; os selos das missões dessa zona ficam dentro dela no continente (no lugar certo). Volte para a zona: as áreas reaparecem. Feche e abra o mapa: tudo continua certo. Navegue para uma zona vizinha (fora da que o mapa abriu): nenhum selo de missão de outra zona aparece nela | ⬜ |
| R8-56 | Mapa: sem o botão de missão do jogo | Com o nosso mapa ligado e missões em andamento na zona, abra e feche o mapa algumas vezes, mude de zona e selecione/desmarque uma missão (o jogo libera e reusa os seus pinos): cada missão tem **um** selo só, o nosso (miolo azul-marinho, "..." dourado); nunca o botão de missão do jogo (miolo bordô) ao lado nem por baixo, nem a seta de caminho do jogo. `/foui map pinos` com o cursor sobre um selo: nenhuma linha "addon:" de pino do jogo. A linha "Marcadores de outros addons só aparecem em…" só aparece com o DungeonJournal marcando algo | ⬜ |
| R8-57 | Auras do alvo sem duplicar | Mire um membro do grupo e fique alguns minutos (buffs sendo renovados, debuffs indo e vindo, em combate também): cada aura aparece **uma** vez — as suas no tamanho maior, as dos outros no menor; nunca a mesma nos dois tamanhos. Se uma aura cair no tamanho errado, rode `/foui ufauras` com o alvo e mande a saída (mostra quem lançou cada aura e o `from` que decide o tamanho); `/foui ufauras focus` para o foco | ⬜ |
| R8-59 | Fonte do seu quadro e do alvo igual à do grupo | /reload. Compare o seu quadro, o do alvo e o do foco com os quadros de grupo: o nome e os números na mesma fonte (Friz, a do jogo) com a mesma sombra preta, nome 12 e valores 12 (antes: outra fonte, fina e sem sombra, nome 13 e valores 11). Olhe de perto: o nome e os números do seu quadro têm a sombra preta (1 px para baixo e à direita) como os do grupo, também depois de mudar o tamanho em `/foui` › Quadros de unidade e de entrar/sair do Modo de Edição. Se não tiver, rode `/foui uffont` e mande a saída (compara fonte, objeto e sombra do seu quadro, do alvo e do 1º do grupo). O medidor de dano e as barras de XP/reputação continuam iguais | ⬜ |
| R8-58 | Emenda da vida com a cura | Com alguém do grupo ferido e uma cura chegando (sua ou de outro curador): o trecho verde-claro começa colado no fim da vida, **sem os dois dentes escuros** em cima e embaixo da emenda, e termina arredondado no fim da barra. Sem cura chegando: o fim da vida fica como sempre (sem pontinhas verdes). Vale no alvo, no foco e nos quadros de grupo | ⬜ |
| R8-60 | Missões de outras zonas no nosso mapa | Com missões em andamento em várias zonas (ex.: Sendas do Rio) e você em outra (ex.: Clareiras de Tirisfal), abra o mapa e navegue até a zona das missões: aparecem os selos "..." e "?" de cada missão, no lugar certo (como quando você está lá). Volte para a sua zona e para o continente: tudo certo, nada no mar. Feche o mapa: o minimapa volta a mostrar as áreas e o selo da missão selecionada da sua zona. Também na **primeira** abertura do mapa (sem dar zoom nem reabrir). As áreas azuis continuam só na zona em que o mapa abriu (o jogo guarda os dados de um mapa só). `/foui map areas`: a linha "quests read by snapshot" conta as leituras de outras zonas | ⬜ |
| R8-61 | Nível de item médio no personagem e em inspecionar | /reload. Abra o personagem (C): embaixo de "Classe Nível X" aparece "Nível de item médio 39,4" (rótulo dourado, valor branco, vírgula decimal). Troque uma peça com a janela aberta e com ela fechada: o valor muda. Aba do ajudante: a linha some junto com o nível. Inspecione alguém (com itens que você nunca viu também): a mesma linha embaixo do nível dele, que pode surgir meio segundo depois; nas páginas JxJ e guilda ela some. `/foui` › Personagem › "Nível de item médio nas janelas do personagem e de inspecionar" desligado: a linha some nas duas | ⬜ |
| R8-62 | Nível no chat de quem está longe | /reload. Nos canais de comércio/defesa/procura, quem fala de longe (nunca mirado, fora do grupo e da guilda) já aparece com ícone **e** nível na 1ª linha. Se alguém ainda vier só com o ícone, anote o nome e o canal: nesse caso o jogo não mandou o nível dele | ⬜ |

## Menu do jogo e diálogos no novo visual (23/11/2026)

Skins novas em `Blizzard/GameMenu.lua` e `Blizzard/Popups.lua`, cada uma com a sua linha em Opções > Interface > Visual do jogo ("Janelas e menus"). **Reiniciar o jogo:** são arquivos novos no TOC.

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R15-01 | Menu do jogo (Esc) | Fundo escuro com filete dourado fino e sombra; "Menu do Jogo" na nossa fonte, dentro do corpo, com uma linha dourada embaixo (sem a plaqueta de metal); cada botão na nossa caixa escura (filete dourado forte com o mouse), sem o vermelho. Todos os botões funcionam: Opções, Loja, AddOns, Modo de edição, Suporte, Macros, Desconectar, Sair do jogo, Voltar ao jogo. Abrir e fechar várias vezes: nenhum botão volta vermelho | ⬜ |
| R15-02 | Menu em combate | Em combate, Esc abre o menu já no nosso visual; "Desconectar" e "Sair do jogo" funcionam fora de combate sem aviso de "ação bloqueada" (besouro limpo) | ⬜ |
| R15-03 | Arrastar o menu | Com o "Mover janelas" ligado, o menu ainda se arrasta pelo título | ⬜ |
| R15-04 | Diálogo de sair | "Sair do jogo" (ou `/camp`): o diálogo "N segundos até sair" com fundo escuro, filete dourado, "Sair agora" no nosso botão principal (dourado) e "Cancelar" na nossa caixa; o texto continua legível sobre o fundo (não fica coberto) | ⬜ |
| R15-05 | Morrer e ressuscitar | Morrer: "Liberar espírito" no novo visual e funcionando; receber uma ressurreição: "Aceitar" / "Recusar" funcionando | ⬜ |
| R15-06 | Outros diálogos | Destruir um item com nome (campo de texto na nossa caixa, digitar e confirmar), sair do grupo, comprar espaço no banco (valor em moedas), um diálogo com item (ícone na nossa caixa com o filete da qualidade). Dois diálogos ao mesmo tempo: os dois no novo visual, um embaixo do outro | ⬜ |
| R15-07 | Desligar | Desligar "Menu do jogo (Esc)..." e "Diálogos do jogo..." e dar `/reload`: os dois voltam ao visual do jogo | ⬜ |
| R15-08 | Espaço entre os botões do menu (23/11) | Cada botão do menu é uma caixa mais baixa (28 px), com um vão de 8 px até a próxima: as bordas não se encostam mais formando uma linha grossa. Basta `/reload` | ⬜ |

## Rodada do DaylightUI (24/11/2026)

Pedido de 24/11/2026, a partir de `docs/ANALISE-DAYLIGHTUI.md` (só ideias: nenhum código do DaylightUI foi copiado). **Reiniciar o jogo:** há arquivos novos no TOC (`Hub/Tracking.lua`, `Hub/PopupKeys.lua`, `Hub/DeathLog.lua`, `Hub/Fishing.lua`, `Hub/Ledger.lua`, `Map/Data/MapOverlays.lua`, `Map/Data/FlightTimes.lua`, `Map/FlightTimer.lua`, `Blizzard/LootRolls.lua`, `Layout/Fade.lua`) e saíram `Bestiary/Learn.lua` e `Media/Tabs/bestiary_weakness.tga`.

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R16-01 | Fraquezas removidas | Janela Inspecionar: só dois marcadores (Visão geral, Bestiário); a seção de baixo da Visão geral virou "Encontros" ("Visto N× · última vez ..."); Opções > Inspecionar e bestiário sem "Aprender em combate". Nenhum erro ao abrir (com a aba Fraquezas como última aberta antes da atualização, abre na Visão geral) | ⬜ |
| R16-02 | Raros sem registro de combate | Matar um raro com ele no alvo ou numa placa: o ícone vira "morto" (pela vida dele); o resto dos raros igual | ⬜ |
| R16-03 | Sussurro com acento | `/w Nome Sobrenome oi` com um nome que tem acento (ex.: um personagem "João Silva" no servidor): ao digitar o espaço depois do sobrenome, a caixa vira "Sussurrar para João Silva:" e a mensagem chega. Nome sem acento: igual a antes. `/w` de um nome só: igual a antes | ⬜ |
| R16-04 | Dados salvos menores | Sair do jogo e abrir `WTF\Account\...\SavedVariables\!ForeverUI.lua`: não tem mais `mapExport`, e as opções só aparecem quando diferentes do padrão. Entrar de novo: todas as opções como estavam | ⬜ |
| R16-05 | Esquecer personagem | Opções > Perfis > Personagens: os outros personagens da conta (nome na cor da classe, reino, nível, visto em); "Esquecer" pergunta e apaga; o personagem some das bolsas de outros personagens, do ouro e da lista. O personagem atual não aparece | ⬜ |
| R16-06 | Manter o rastreamento | Ligar Achar Ervas (ou Minérios), morrer e ressuscitar, passar por uma tela de carregamento e sair/entrar: volta ligado sozinho. Desligar à mão: continua desligado depois de morrer. Opção em Opções > Vendedor, saque e correio (Saque e automação), como as de Enter, registro da morte e pesca | ⬜ |
| R16-07 | Enter confirma diálogos | Com um convite de grupo ou "vender este item?" aberto, Enter aperta o primeiro botão. Diálogo de morte: Enter abre o chat (não libera o espírito). Destruir item com nome: Enter vai para o campo de texto. Em combate, Enter abre o chat normalmente. Nenhum aviso de "ação bloqueada" (besouro limpo) | ⬜ |
| R16-08 | Registro da morte | Morrer: linha no chat "Você morreu: Golpe de Fulano (1.234). [Registro da morte]"; clicar abre a janela com os golpes dos últimos segundos, do mais antigo ao golpe final (vermelho, com quanto passou), tempo antes da morte, ícone, fonte, vida que sobrou. `/foui death` abre a última. Opção desligada: sem a linha | ⬜ |
| R16-09 | Mapa sem névoa | Abrir uma zona pouco explorada no mapa: as partes não exploradas aparecem mais escuras e acinzentadas; as exploradas normais. Opções > Mapa-múndi (Zoom e tamanho): "Mapa sem névoa" e o brilho delas mudam na hora. Explorar uma área nova com o mapa aberto: ela acende. Conferir que nenhuma peça aparece no lugar errado (anotar a zona) | ⬜ |
| R16-10 | Tempo de voo: dica | No mestre de voo, mouse num destino: a dica mostra "Voo: 2:35"; depois de voar para lá, "Voo: 2:41 (o seu último)" | ⬜ |
| R16-11 | Tempo de voo: letreiro | Voando: letreiro no alto com "Para Destino", barra e o tempo que falta, terminando em "chegando"; some ao pousar. `/reload` no ar: o letreiro volta. Modo de Edição: o letreiro tem caixa e se move. Opção "Tempo de voo" (Opções > Mapa-múndi, Informações) desligada: some; "Esquecer os tempos de voo aprendidos" funciona | ⬜ |
| R16-12 | Rolagens de saque | Numa masmorra em grupo: cada cartão de rolagem com fundo escuro, filete na cor da qualidade do item, ícone na nossa caixa, barra de tempo dourada; Necessidade, Ganância e Passar funcionam. Modo de Edição: caixa "Rolagens de saque"; arrastar e a próxima rolagem aparece ali; clique direito volta ao lugar do jogo (depois do `/reload`). Skin desligável em Visual do jogo | ⬜ |
| R16-13 | Pescar com duplo clique | Com uma vara equipada, dois cliques direitos rápidos no mundo lançam Pesca; um clique direito simples e segurar para girar a câmera continuam iguais; clicar no peixe na boia saqueia (não lança de novo); clique duplo num NPC conversa com ele. Em combate: não lança. Sem vara: nada. Nenhum aviso de "ação bloqueada" | ⬜ |
| R16-14 | Livro-caixa | `/foui ledger` (abre a aba na ficha do personagem: R17-09; ou o botão "Abrir o livro-caixa" em Opções > Dicas, junto do ouro): vender, comprar e consertar num vendedor, pegar ouro do correio, saquear moedas, entregar uma missão, voar: cada um na sua linha (Vendedores, Consertos, Correio, Saque, Missões, Voos...), com Entrou, Saiu e Saldo; botões "Hoje / 7 dias / 30 dias" e "Este personagem / Todos os personagens" | ⬜ |
| R16-15 | Esmaecer fora de combate | Opções > Interface > Esmaecer fora de combate: ligar. Parado, sem alvo e com vida e mana cheias, depois de 2 s seu quadro, ajudante, grupo, barras de ação, bônus e barra de experiência ficam transparentes; voltam ao entrar em combate (na hora), com um alvo, ferido, conjurando e com o mouse por cima da área. Os botões das barras continuam funcionando transparentes. Modo de Edição ou `/foui hud`: tudo cheio. Desligar: tudo volta. Nenhum aviso de "ação bloqueada" | ⬜ |
| R16-16 | Bolsa preparada | Saquear várias coisas com a bolsa fechada e abrir: abre na hora, já com os itens novos. Logo depois de entrar no jogo, a primeira abertura também é instantânea | ⬜ |
| R16-17 | Barra do bestiário sem OnUpdate | Inspecionar um NPC que conjura: a barra corre sozinha e mostra "Nome · 2.5 s" (o jogo conduz a barra) | ⬜ |
| R16-18 | Mapa esmaece andando | Com "Transparente enquanto anda" ligado (Opções > Mapa-múndi): andar com o mapa aberto deixa transparente, parar ou pôr o mouse no mapa volta | ⬜ |

## Spoken Places no nosso mapa (24/11/2026)

O addon Spoken Places (MIT) conta a história de zonas e áreas no painel "História do Lugar" ao lado do mapa, mas o clique dele só funcionava no mapa do jogo. Código em `Map/SpokenPlaces.lua` (ponte pela API global `SpokenPlaces`) e `Blizzard/SpokenPlaces.lua` (skin). **Reiniciar o jogo:** são arquivos novos no TOC.

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R17-01 | Área acende ao passar o mouse | No nosso mapa, numa zona (ex.: Feralas), passar o mouse numa área explorada que tem história: a forma da área acende em ciano sobre o mapa, o nome dela aparece no alto em ciano e, embaixo, "Clique para ler a história". Mover para outra área: troca na hora; área sem história, não explorada ou fora do mapa: apaga. Arrastando o mapa: nada acende. No continente, o nome da zona continua em dourado. Conferir que só a área acende, igual ao mapa do jogo (ex.: em Feralas, só a Aldeia Mojache, não a zona inteira), e anotar se alguma ficar errada | ⬜ |
| R17-02 | Clique abre a história | Clicar na área: o painel "História do Lugar" mostra a história dela (abre se estava fechado), também com o mapa do jogo em outro lugar (ex.: abrir Feralas pelo nosso mapa a partir do continente e clicar em duas áreas seguidas: o painel troca a cada clique). Trocar de zona no nosso mapa: o painel passa a contar a zona nova. Arrastar o mapa não abre nada; Ctrl+clique continua marcando o destino; clique direito volta ao mapa de cima | ⬜ |
| R17-03 | Cidade dentro da zona | Em Floresta de Elwynn, clicar em Ventobravo: abre o mapa da cidade e o painel conta a história dela | ⬜ |
| R17-04 | Painel acompanha o nosso mapa | Abrir uma zona pelo continente no nosso mapa: o painel passa a contar a história da zona aberta (não a do continente) | ⬜ |
| R17-05 | Painel no nosso visual | O painel com fundo escuro, filete dourado fino, título na nossa fonte e o nosso botão de fechar; sem a moldura do registro de missões; a página sem o pergaminho, título dourado, texto claro e o link "Local: ..." em ciano; a imagem do lugar, o ouvir, o reportar e o compêndio continuam funcionando. O marcador na borda do mapa que reabre o painel no nosso formato, com o ícone do Spoken | ⬜ |
| R17-06 | Desligar | Opções > Interface > Visual do jogo: desligar "Painel de história do Spoken Places..." e `/reload`: o painel volta ao pergaminho do Spoken. Sem o Spoken instalado: nenhum erro e o mapa igual | ⬜ |
| R17-07 | Área responde perto do cursor | Com o mapa afastado e numa área pequena ou coberta de ícones (ex.: Aldeia Sen'jin em Durotar): parar o mouse ao lado da área, sem estar no meio dela (até um dedo de distância, ~24 px na tela). A área acende, o nome aparece e o clique ali abre a história dela. Em cima de uma área com história, ela vence a vizinha. Longe de qualquer área: nada acende | ⬜ |
| R17-08 | Mapa esmaece sem piscar | Com "Transparente enquanto anda" ligado: andar com o mapa aberto e o mouse fora dele: o mapa fica transparente o tempo todo, sem piscar nem voltar ao opaco. Mouse em cima do mapa ou do painel "História do Lugar" ao lado dele (andando): opaco; tirar o mouse: transparente de novo. Parar de andar: opaco. Fechar e abrir o mapa andando: continua igual. Desligar a opção: o mapa não esmaece mais (o esmaecer do jogo volta) | ⬜ |
| R17-09 | Livro-caixa na ficha do personagem | Abrir a ficha (C): abaixo da última aba lateral há um marcador novo (livro de contas aberto com uma moeda). Passar o mouse: "Livro-caixa". Clicar: a página do livro-caixa cobre a janela (título, "Hoje / 7 dias / 30 dias", "Este personagem / Todos", linhas por origem com Entrou, Saiu e Saldo, Total); o marcador fica em ciano, as abas do jogo apagadas e o medalhão com o ícone do livro-caixa. Clicar em outra aba (ou na do personagem), apertar a tecla de reputação ou fechar a janela: a página some. Com a ficha recolhida (estreita), as colunas cabem. `/foui ledger` e o botão em Opções > Dicas abrem a ficha já nessa aba. Mostrar a aba de moedas (que aparece e some): o marcador continua logo abaixo da última | ⬜ |
| R17-10 | Esmaecer volta a funcionar | Opções > Interface > Esmaecer fora de combate: ligado. Parado, sem alvo, depois de lutar: o HUD continua cheio enquanto vida e mana sobem e esmaece uns 3 s depois que elas param de subir (mais o atraso). Com tudo cheio desde o início: esmaece no atraso (2 s). Pôr o mouse em cima de uma área: ela volta; tirar: esmaece de novo. Entrar em combate: volta na hora. Desligar e religar a opção: continua funcionando | ⬜ |

## Placas e a versão 1.60.1.71139 (25/11/2026)

A atualização trouxe a opção do jogo "mostrar só o nome" para jogadores aliados (`nameplateShowOnlyNameForFriendlyPlayerUnits`, veio ligada: esconde a barra de vida) e uma prévia da placa no painel de opções, que passa pelo `OnNamePlateAdded` com o token `"preview"`. `Blizzard/Nameplates.lua` veste a prévia pela tabela do próprio driver e só pede ao `C_NamePlate` tokens `nameplateN`. No mesmo dia, `Layout/Fade.lua`: cada passo do esmaecer parte da opacidade real do quadro (não da lembrada), o combate devolve todas as áreas ao opaco e há o diagnóstico `/foui fade`. Pede `/reload`.

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R18-01 | Prévia das placas sem erro | Opções > Placas de identificação: rolar a página e ligar/desligar opções. Nenhum erro em `Nameplates.lua:607`; a placa de prévia aparece no nosso visual (caixa escura, filete, preenchimento liso). As placas no mundo continuam iguais | ⬜ |
| R18-02 | Esmaecer volta depois do combate | Com "Esmaecer fora de combate" ligado: esperar esmaecer, entrar em combate (tudo volta na hora), sair, esperar esmaecer de novo. Depois disso, pegar um alvo, pôr o mouse no quadro e nas barras, conjurar: tudo volta a ficar opaco. Repetir umas três lutas. Em Opções > Esmaecer, desligar uma área com o HUD esmaecido: ela volta a ficar opaca. Se travar de novo: `/foui fade` (mostra o estado e a opacidade de cada área) e `/foui fade log` (mostra cada mudança no chat) e mandar o texto | ⬜ |
| R18-03 | Mais áreas esmaecem | Esmaecido: a barra de experiência (`SecondaryStatusTrackingBarContainer`, além da de reputação), a barra de totens (`MultiCastActionBarFrame`, junto com as barras de ação) e os lembretes ("faltando", área nova "Lembretes" em Opções > Esmaecer) esmaecem com o resto e voltam com o mouse por cima. Clicar num lembrete esmaecido ainda lança o feitiço | ⬜ |
| R18-04 | Chat esmaece | Área nova "Chat" em Opções > Esmaecer (ligada; registrada por `Hub/ChatSkin.lua`): esmaecido, a janela do chat, as mensagens, as abas (texto, luz e linha), a barra de canais e a caixa de digitação ficam transparentes com o resto; mouse em cima: voltam. Apertar Enter para digitar: o chat volta na hora (até 0,2 s) e fica opaco enquanto houver texto na caixa; enviar: volta a esmaecer. Uma janela de sussurro solta também esmaece. Desligar a área: o chat fica como antes (o esmaecer próprio do jogo nas abas continua) | ⬜ |
| R18-05 | Ferido segura só 10 s | Opções > Esmaecer: a opção agora é "Logo após o combate, enquanto vida e mana sobem (10 s)". Sair de um combate ferido: o HUD fica opaco no máximo 10 s e esmaece (mais o atraso) mesmo com a vida ainda subindo. `/foui fade` mostra `fightEnded=... s ago` e os pedaços sem nome do chat como `+N unnamed` | ⬜ |

## Painel da masmorra (26/11/2026)

Pedido de 26/11/2026, no modelo do "tracker" do DungeonJournal (tempo, XP de mobs, valor do saque, retratos dos chefes e raros) e ligado ao nosso mapa da masmorra. Dentro da masmorra o Forever esconde quem morreu (GUID secreto, sem linhas "morre" no chat): os inimigos vêm do `PARTY_KILL` (o grupo deu o golpe final), os chefes do `ENCOUNTER_END`, e onde cada um morreu não se sabe, só a subzona. Arquivos novos (`Map/DungeonRun.lua`, `Map/DungeonTracker.lua`, `Map/Media/Portraits`, 279 retratos copiados do DungeonJournal): **reiniciar o jogo**. O nosso mapa da masmorra não aparece com o OpenMap carregado (o painel aparece).

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R19-01 | Painel ao entrar | Entrar numa masmorra (ex.: Zul'Farrak): o painel aparece à direita, com o nome da masmorra, Tempo / XP de mobs / Valor do saque, Inimigos / Mortes / Chefes, um filete dourado, os retratos redondos dos chefes (5 por linha) e, quando a masmorra tem, "Raros" com os retratos apagados. Chefe sem retrato: o número num disco escuro. Fora de masmorra: some | ⬜ |
| R19-02 | Tempo | O tempo fica em 0:00 até a primeira morte do grupo e corre a partir dela; para quando caem os chefes com encontro (os opcionais, como os trolls do altar do Templo Afundado, não seguram). Bichinho (nível 1) morto na entrada não começa a contar | ⬜ |
| R19-03 | Inimigos | Cada inimigo morto pelo grupo soma 1; o golpe final num chefe não conta como inimigo. Na primeira run: só o número. Depois de uma run com os chefes derrotados, a próxima mostra "45/110 41%". Passar o mouse explica | ⬜ |
| R19-04 | XP e saque | XP de mobs sobe a cada morte (entregar missão lá dentro não soma). Valor do saque: moedas saqueadas mais o preço de venda dos itens que você saqueou; o mouse em cima separa os dois. Vender a um vendedor lá dentro não conta | ⬜ |
| R19-05 | Mortes | Alguém do grupo morre: Mortes +1 (soltar o espírito e voltar não conta de novo) | ⬜ |
| R19-06 | Chefes | Matar um chefe: o retrato fica cinza com um visto verde; o mouse mostra "Derrotado aos 8:12". Clique direito marca ou desmarca à mão, e o mapa da masmorra acompanha. Raro: apagado até alguém mirá-lo ou passar o mouse nele (fica colorido); morto, cinza com visto | ⬜ |
| R19-07 | Clique abre o mapa | Clicar num chefe que está no mapa: abre o mapa da masmorra no andar dele, aproximado nele. Em combate: "O mapa abre depois da luta" e abre quando a luta acaba | ⬜ |
| R19-08 | Resumo no mapa | No mapa da masmorra, no topo da lista "Chefes" (abaixo do título dela, em uma ou duas linhas): "12:34 · chefes 3/6 · inimigos 45/110 · 4g 12s", com o tempo correndo; a lista desce para caber. Abaixo do nome do andar, numa linha menor: "23 mortos aqui" (as subzonas que o mapa já sabe de qual andar são). A lista e os pinos marcam os chefes do mesmo jeito que o painel | ⬜ |
| R19-09 | Chefes sem lugar no mapa | Masmorras em que o DungeonJournal lista mais chefes que o mapa (Templo Afundado: Atal'alarion, Ogom...; Presa Negra; Pináculo da Rocha Negra): aparecem no painel e na lista do mapa, sem pino e sem andar | ⬜ |
| R19-10 | Fechar, zerar e voltar | O "x" esconde o painel até a próxima run; `/foui map masmorra` mostra de novo. "Zerar" pergunta e começa a run de novo (tempo, inimigos e chefes zerados). Sair e voltar em menos de 90 min (20 min depois do último chefe) continua a mesma run; `/reload` lá dentro também. "<Masmorra> foi reiniciada." no chat, fora dela: a próxima entrada começa outra | ⬜ |
| R19-11 | Modo de Edição e opção | No Modo de Edição (ou `/foui hud`) o painel tem a caixa "Painel da masmorra" e pode ser arrastado; clique direito volta ao lugar padrão. Opções > Mapa-múndi > Masmorras: "Painel da masmorra" desligado esconde | ⬜ |
| R19-12 | Stockade com um Targorr | O mapa do Stockade mostra Targorr uma vez só (antes, os quatro lugares possíveis dele viravam quatro chefes) | ⬜ |

## Chat em chinês e coreano (26/11/2026)

A fonte do chat desenha a linha inteira com uma fonte só, escolhida pelas letras: uma linha com um ideograma sai toda na fonte chinesa. O tamanho escolhido para a janela (`SetFont`) só valia para o alfabeto latino, e as linhas em chinês e coreano ficavam no tamanho padrão do jogo, menores que as outras. Agora, depois de cada troca de tamanho, a janela recebe uma família nossa naquele tamanho (`Hub/ChatFrames.lua`, "Alphabets"). Arquivo só alterado: `/reload`.

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R20-01 | Linhas em chinês e coreano no tamanho da janela | Com alguém falando em chinês ou coreano (ou `/run DEFAULT_CHAT_FRAME:AddMessage("[Gr] [Nor Faye]: 旅店等我")`): a linha fica da mesma altura das outras, com a sombra preta. Trocar o tamanho da fonte (clique direito na aba > Tamanho da fonte): as linhas latinas e as chinesas mudam juntas, também depois de `/reload`. Uma janela de sussurro nova também. O espaço em "L í der" continua: a fonte chinesa não tem as letras acentuadas | ⬜ |

## Recapitular morte no nosso visual (26/11/2026)

O botão "Recapitular" da janela de morte (e um link de morte do jogo) abria a janela da Blizzard. Agora ela se esconde ao aparecer e abre o nosso "Registro da morte" (`Hub/DeathLog.lua`, "The game's recap window"): a última morte guardada na sessão ou, sem ela (depois de um `/reload`) ou com um link para outra morte, o recap lido direto do jogo, com o título sem o horário. Opção "Registro da morte no lugar do recapitular do jogo" em Saque e automação. Arquivo só alterado: `/reload`.

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R21-01 | Recapitular abre o registro da morte | Morrer e clicar em "Recapitular" na janela de morte: abre o "Registro da morte · hh:mm" (o mesmo do link do chat), a janela do jogo não aparece. Clicar de novo: continua aberto. Morrer, `/reload` e clicar em "Recapitular": abre o registro com o título "Registro da morte" e os mesmos golpes. Desligar a opção: volta a janela do jogo | ⬜ |

## Mapa 3D sobre fundo preto (26/11/2026)

Com o "Mapa 3D" ligado, onde não há quadrado do minimapa (o mar, além da costa) aparecia a arte pintada do mapa cortada na borda do quadrado (a moldura de pergaminho em Durotar e Tanaris, o "Grande Oceano"). Agora, com o 3D ligado, a arte fica sob um fundo preto e só os quadrados aparecem (`Map/MapDetail.lua`, `ShowVoid`). Arquivo só alterado: `/reload`.

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R22-01 | Fundo preto no Mapa 3D | Ligar o "Mapa 3D" e abrir Durotar, Desolação, Teldrassil e Tanaris: nenhum pedaço da arte pintada (pergaminho, moldura, letras do oceano) na borda do mar, só os quadrados e preto. Os pinos, as áreas de missão e o destaque da zona sob o mouse continuam. Desligar o 3D: a arte volta inteira, com os quadrados só ao aproximar. Um continente com quadrados demais para o 3D (sem quadrados): a arte aparece, sem preto | ⬜ |

## Rodada do MapWise: mapa e minimapa (27/11/2026)

Falhas e ideias da análise do MapWise (`docs/ANALISE-MAPWISE.md`, itens 1.1 a 1.4, 2.4 a 2.8 e 3), feitas do nosso jeito, sem dados de outros addons. Arquivos só alterados (`Map/OwnMap.lua`, `Map/Pins.lua`, `Map/Minimap/Pins.lua`, `Map/QuestAreas.lua`, `Map/Quests.lua`, `Map/Death.lua`, `Map/Directions.lua`, `Map/ZoneLevels.lua`, `Map/Settings.lua`, `Theme/Tokens.lua`): `/reload`.

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R23-01 | Ponto de passagem da missão no nosso mapa | Selecionar uma missão cujo objetivo fica em outra zona e abrir o mapa na zona em que você está: aparece o selo da missão no caminho (a saída da zona, o mestre de voo, o barco), como no mapa do jogo. O mouse em cima mostra o título e a linha do próximo passo (o texto do jogo; sem ele, "Próximo passo: no caminho do objetivo, em outro mapa"). Trocar a missão selecionada: o selo some ou muda de lugar sem fechar o mapa. Abrir o mapa num continente ou numa zona que não é a sua: também aparece, quando o jogo dá o passo ali | ⬜ |
| R23-02 | Ponto de passagem no minimapa | Com a mesma missão selecionada: o selo dela no minimapa, no caminho. Ao chegar ao passo, ele anda para o próximo (o minimapa reúne os pinos de novo) | ⬜ |
| R23-03 | Tooltip do selo de missão | No mapa, o mouse num selo de missão em andamento que pede itens de saque: além dos objetivos, as linhas dos itens que ainda faltam (como no pino do jogo) | ⬜ |
| R23-04 | Pinos das zonas vizinhas no minimapa | Andar até perto da fronteira de uma zona com um mestre de voo ou uma entrada de masmorra logo do outro lado (ex.: da Floresta de Elwynn para Cerro Oeste): o pino aparece no minimapa antes de cruzar. Nada aparece em dobro do lado de cá. Morto: a lápide do corpo aparece uma vez só | ⬜ |
| R23-05 | Agrupamento no minimapa | Numa cidade, com serviços ligados no rastreamento (estalajadeiro, banco, correio, instrutores): os de perto se juntam num pino com o número; o mouse mostra todos na lista. Ao se aproximar (ou dar zoom), eles se separam. O selo da missão selecionada e o destino ficam sozinhos, por cima | ⬜ |
| R23-06 | Escala do minimapa pela API do jogo | `/foui map raio` em cada zoom do minimapa, ao ar livre, dentro de uma construção e em Undercity: diz quantas jardas o jogo informa, o valor da tabela e o que está em uso. Os pinos (mestre de voo, entrada) continuam exatamente sobre o desenho do minimapa em todos os zooms, inclusive dentro de Undercity, e o "ping" de outro jogador cai no lugar certo | ⬜ |
| R23-07 | Dentro da área da missão | Entrar na área sombreada de uma missão em andamento: ela fica mais forte no minimapa e no mapa enquanto você está dentro, e volta ao normal ao sair. Com "Um som ao entrar" ligado (Opções > Mapa-múndi > Mapa próprio): um som curto ao entrar, não mais de um a cada 5 s. `/reload` dentro da área: fica forte, sem som | ⬜ |
| R23-08 | Opacidade dos ícones | Opções > Mapa-múndi: "Opacidade dos ícones" deixa os pinos do mapa mais transparentes, na hora. Opções > Minimapa: "Opacidade dos ícones no minimapa" faz o mesmo no minimapa | ⬜ |
| R23-09 | Abrir no último zoom | Aproximar o mapa na zona em que você está, fechar, andar e abrir de novo: abre no mesmo zoom, com você no meio, seguindo. Olhar outro mapa, fechar e abrir: volta à sua zona no zoom de antes. Fechar com a zona inteira: abre inteira. Desligar "Abrir no último zoom, em volta de você" (Zoom do mapa): abre sempre inteiro | ⬜ |
| R23-10 | Só os pinos à vista no nosso mapa | Aproximar bastante num continente com muitos pinos e arrastar o mapa para todos os lados, depressa e devagar, e deixar o mapa seguir você andando: nenhum pino falta ou pisca nas bordas, os grupos com número continuam iguais, o pino da missão selecionada e o do destino mantêm o anel. `/foui cpu` com o mapa aberto e aproximado: o tempo do mapa ao arrastar e ao dar zoom deve cair | ⬜ |
| R23-11 | Nível de pesca das zonas | No mapa-múndi, o mouse sobre as zonas de um continente: depois da faixa de nível, "Pesca 1-25" (mínimo e sem fugas), também nas capitais, na Clareira da Lua, em Zephras e em Riverglades. A cor segue a sua perícia de Pesca: vermelho abaixo do mínimo, amarelo entre os dois, verde acima, cinza sem Pesca. Ao subir a perícia, a cor acompanha. Em Selva de Espinhaçu, Azshara e Feralas: uma segunda linha com as subzonas (Ilha Jaguero 205-300; Baía das Tempestades, Garra de Hetaera, Caverna de Barbascama 330-425; Lago Jademir 330-425), com os nomes do jogo. Desligar "Nível de pesca das zonas" (Opções > Mapa-múndi, Informações): volta só o nível | ⬜ |

## Comandos (antes → depois)

| Antes | Depois | Observação |
|---|---|---|
| `/fh` | `/foui` | Abre as opções |
| `/fh config` · `/fh options` | `/foui config` · `/foui options` | Abrem as opções |
| `/fh <desconhecido>` | `/foui <desconhecido>` | Lista os comandos |
| `/foreverhub` | (removido) | `/foreverui` é o apelido de `/foui` |
| `/fh bags` | `/foui bags` | |
| `/fh bank` | `/foui bank` | |
| `/fh deposit` | `/foui deposit` | |
| `/fh bagtypes` | `/foui bagtypes` | Diagnóstico |
| `/fh bankinfo` | `/foui bankinfo` | Diagnóstico |
| `/fh junk` | `/foui junk` | |
| `/fh restock [item] [qtd]` | `/foui restock [item] [qtd]` | |
| `/fh errors` · `/fh errors unignore` | `/foui errors` · `/foui errors unignore` | |
| `/fh bugs` | `/foui bugs` | Apelido de `errors` |
| `/fh test` | `/foui test` | |
| `/fh reset` | `/foui reset` | Janelas movidas (não confundir com `/foui groups reset`) |
| `/fh glow [on/off/debug/status/ignore/quest]` | `/foui glow [on/off/debug/status/ignore/quest]` | |
| `/fh gold` | `/foui gold` | |
| `/fh perf` | `/foui perf` | |
| `/fh mem` | `/foui mem` | Diagnóstico |
| `/fh copychat` | `/foui copychat` | |
| `/fh chattabs` | `/foui chattabs` | Diagnóstico |
| `/fh cvars` · `/fh cvars reset` | `/foui cvars` · `/foui cvars reset` | |
| `/fh taintlog` | `/foui taintlog` | Diagnóstico |
| `/fh minimap` | `/foui minimap` | Desde a fase 2: o botão único do ForeverUI (não confundir com `/foui map minimapa`) |
| `/fh lista` · `/fh lista limpar` | `/foui lista` · `/foui lista limpar` | |
| `/fh disableold` | (removido) | Ver "Removido de propósito" |
| `/fmap` | `/foui map` | Opções do mapa |
| `/fmap config` · `/fmap options` | `/foui map config` · `/foui map options` | |
| `/forevermap` | (removido) | |
| `/fmap way ...` · `/fmap way clear` | `/foui map way ...` · `/foui map way clear` | Para quando o TomTom tem o `/way` |
| `/fmap raros` (`rares`) · `/fmap raros limpar` | `/foui map raros` · `/foui map raros limpar` | |
| `/fmap mapa` (`map`) | `/foui map mapa` | |
| `/fmap minimapa` (`minimap`) | `/foui map minimapa` | |
| (novo) | `/foui map masmorra` (`dungeon`) | Mostra de novo o painel da masmorra depois do "x" |
| (novo) | `/foui map raio` (`radius`) | Diagnóstico: o tamanho do minimapa que o jogo informa ao lado da tabela |
| `/fmap pinos` (`pins`) · `/fmap pinos todos` | `/foui map pinos` · `/foui map pinos todos` | Diagnóstico |
| `/fmap botoes` (`buttons`) | `/foui map botoes` | Diagnóstico |
| `/fmap quadros` (`frames`) | `/foui map quadros` | Diagnóstico |
| `/way ...` · `/way clear` | `/way ...` · `/way clear` | Fica igual (só sem o TomTom) |
| `/fg` | `/foui groups` | Abre/fecha a janela |
| `/fg config` · `/fg options` | `/foui groups config` | |
| `/fg reset` | `/foui groups reset` | |
| `/fg help` | `/foui groups help` | Não estava no pedido; sugestão |
| `/forevergroups` | (removido) | |
| Tecla FOREVERGROUPS_TOGGLE | A mesma tecla, agora no grupo "ForeverUI" dos atalhos | O nome interno não mudou: a tecla já escolhida continua valendo |
| (novo, 27/11) | `/foui flash` | Diagnóstico: o que o jogo dá para cada macro nas barras e se ela deve piscar (R26) |
| (novo, 22/11) | `/foui inspect` · `/foui inspect <busca>` · `/foui inspect forget` | Janela Inspecionar e bestiário; tecla nova FOREVERUI_INSPECT no grupo "ForeverUI" |
| (novo, 01/12) | `/foui chars` · `/foui personagens` | Aba Personagens da janela do personagem (R37-01, R38-02) |
| (novo, 01/12) | `/foui debug` | Diagnóstico para copiar junto de um erro (R37-13) |
| (novo, 01/12) | `/foui map historico [nome]` (`history`) | Visão Masmorras da aba Histórico (R37-04, R38-03, R39-02) |
| (novo, 01/12) | `/foui map coleta [limpar]` (`gather [clear]`) | Aba Coleta da janela do personagem, ou esquecer todos (R37-06, R38-04) |
| (novo, 01/12) | `/foui pvp` · `/foui jxj` | Encontros JxJ: visão JxJ da aba Histórico (R39-01) |

## Removido de propósito

Estes pedaços só existiam para conviver com Bagnon, BagBrother, BlizzMove, BugSack/BugGrabber, Leatrix, DisenchantBuddy, ForeverLootSparkles e Lueur. Não entram no ForeverUI e não precisam de teste.

| O que | Origem (arquivo:linha) | O que muda |
|---|---|---|
| Comando `/fh disableold` e botão "Desativar os addons antigos" | `Hub/Core.lua:360`, `:503`, `Hub/Options.lua:293` | Some |
| Aviso de conflito no login (`CONFLICTS`) | `Hub/Core.lua:338`, `:314` | Some |
| Lista de addons substituídos e suas partes (`ns.replaces`, `SATELLITES`, `GetConflict`) | `Hub/Core.lua:321`, `:330`, `:352` | Some |
| Módulo desligado quando o addon original está ativo (`IsModuleActive` olhando conflito) | `Hub/Core.lua:382`; usado em `Hub/Bags/Data.lua:576`, `Hub/Mover/Mover.lua:244`, `:261`, `Hub/Glow/Glow.lua:1374`, `Hub/QuestGlow.lua:429`, `Hub/Sparkles.lua:38`, `:59`, `Hub/Minimap.lua:37`, `Hub/Core.lua:543`, `:553` | Fica só o liga/desliga de cada módulo (`db.modules.*`) |
| Página geral: quadro "Addons substituídos" com situação e conflito | `Hub/Options.lua:253-291` | Virou o quadro "Módulos": cada parte com o estado (ativo/desligado) e o botão "Abrir", incluindo Mapa e Procurar grupo |
| Nota de conflito sob o liga/desliga de cada módulo e na janela do brilho | `Hub/Options.lua:200-203`, `Hub/Glow/Window.lua:756` | Some |
| Deixar o trabalho para o Leatrix Plus quando a mesma opção está ligada nele (`LeatrixHas`) | `Hub/Core.lua:377`; usado em `Hub/Automation.lua:98`, `:120`, `:151`, `Hub/Bags/Merchant.lua:281`, `:314` | O ForeverUI sempre faz (saque rápido, ressurreição, erros, conserto, venda) |
| Linhas de desencantar somem da dica com o DisenchantBuddy carregado | `Hub/Disenchant.lua:308` | Some |
| Capturador de erros fica desligado se o BugGrabber já pegou o controle | `Hub/Errors/Grabber.lua:176` | Some |
| Brilho desligado com ForeverLootSparkles ou Lueur | `Hub/Sparkles.lua:8`, `Hub/Glow/Glow.lua:18` | Some |
| Textos de "substitui o Bagnon..." no README, no TOC e nas opções | `Hub/README.md:3`, `Hub/!ForeverHub.toc:3-4`, `Hub/Locale.lua:5` | Some |

## Isca e tecla de pesca (27/11/2026)

Pedido de 27/11/2026: o duplo clique direito da pesca (`Hub/Fishing.lua`) também põe a isca, uma tecla só lança e puxa, e a pesca ganha o som realçado e um aviso quando a linha volta sem peixe. O jogo não avisa os addons quando o peixe fisga (a boia só anima e toca o som dela); o tempo da linha já está na barra de lançamento. Arquivos só alterados (`Hub/Fishing.lua`, `Hub/Core.lua`, `Hub/Options.lua`, `Bindings.xml`): `/reload` (se a tecla não aparecer em Atalhos, reiniciar o jogo).

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R24-01 | Pôr isca antes de pescar | Com a vara equipada e sem isca, e uma isca na bolsa (as seis do jogo original, itens 6529, 6530, 6532, 6533, 6811 e 7307): o duplo clique direito no mundo põe a isca na vara (a vara mostra o bônus) em vez de pescar; o duplo clique seguinte pesca. Com várias, vai a melhor que você pode usar. Uma isca acima da sua perícia: não fica tentando (passa para a próxima ou pesca). Durante a aplicação, o duplo clique não interrompe. Desligar "Pôr isca antes" (Opções > Vendedor, saque e correio, abaixo de "Pescar com duplo clique direito"): pesca direto, como antes | ⬜ |
| R24-02 | Uma tecla para lançar e puxar | Com o Brilho ligado (ele põe a boia como alvo de interação, até 60 m): Esc > Opções > Atalhos > ForeverUI > "Pescar (lança e, com a linha na água, puxa)", dar uma tecla. Com a vara: a tecla lança (ou põe a isca, como em R24-01). Com a boia na água, a mesma tecla puxa o peixe, sem precisar do mouse na boia. Segurar a tecla ao puxar e soltar depois que o peixe saiu: não lança sozinho. Puxar e apertar de novo bem rápido (com saque rápido ou não): o segundo toque lança na hora, sempre (antes, um toque até 0,5 s depois de a linha voltar era ignorado). Também: duplo clique direito no mundo com a linha na água puxa. Com "lançar ao apertar a tecla" do jogo ligado ou desligado: um lançamento por toque, nunca dois. Entrar em combate com a linha na água: a tecla volta a ser a do jogo depois do combate | ⬜ |
| R24-03 | Aviso quando a linha volta sem peixe | Opções > Vendedor, saque e correio > seção "Pesca" (todas as opções da pesca estão nela). Lançar e deixar a linha voltar sozinha, sem puxar: "A linha voltou" no centro da tela por 3 s (com um som curto se "Realçar o som da pesca" estiver ligado). Puxar o peixe, andar ou pular para cancelar: nenhum aviso. Durante a linha, só a barra de lançamento do jogo (nada duplicado). Modo de Edição: o aviso aparece e se move, e a posição fica depois do `/reload`; clique direito volta ao lugar. Desligar a opção: nada aparece | ⬜ |
| R24-04 | Realçar o som da pesca | Com música e ambiente ligados: ao lançar, o volume geral, a música, o ambiente e os efeitos vão aos volumes de "Volume geral/Música/Ambiente/Efeitos durante a pesca" (padrão 100%, 0%, 0% e 100%: com o geral do jogo abaixo de 100%, o espirro fica mais alto que antes); o espirro da boia se ouve bem, também com o jogo em segundo plano (Alt+Tab). Mexer num desses volumes com a linha na água: muda na hora. Uns 4 s depois de a linha voltar (sem lançar de novo), os volumes voltam aos seus e a música da zona volta a tocar na hora (antes ela parava até o próximo trecho de música da zona); lançando em seguida, a música não volta entre uma linha e outra. `/reload` com a linha na água: os volumes voltam ao entrar. Mudar o volume da música do jogo durante a pesca: a sua mudança fica. Desligar a opção com a linha na água: os volumes voltam na hora. Som desligado de todo no jogo: nada muda | ⬜ |

## Janela de macros no nosso visual (27/11/2026)

Pedido de 27/11/2026: a janela de macros (`/macro`) e o seletor de nome e ícone no tema do ForeverUI (`Blizzard/Macro.lua`). O seletor de ícones e as abas do topo viraram receitas do Kit (`Kit.IconPicker`, `Kit.IconCell`, `Kit.TopTab`, `Kit.StyledButton` em `Blizzard/Window.lua`), usadas também pelo Transmog (seletor de ícone da roupa) e pelo Leilão (abas Leilões / Lances). Arquivos novos (`Blizzard/Macro.lua` no TOC, `Media/Tabs/macro.tga`): **reiniciar o jogo**. O ícone do medalhão é o pintado (pergaminho com "/" e engrenagem, `temp/prompts/icons/70-macro.md`).

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R25-01 | Janela de macros | `/macro`: fundo escuro, filete dourado, "Criar Macros" no título com a nossa fonte, nosso "x"; no canto, o medalhão dourado com o pergaminho e a engrenagem. Tudo alinhado na mesma margem de 8 px dos lados. As abas "Macros gerais" / "Macros de <nome>" numa linha ao lado do medalhão, caixas da mesma altura, o texto centrado nas duas (não pula ao trocar de aba), a escolhida em ciano. A grade num cartão escuro, centrada nele junto com a barra de rolagem (mesma folga à esquerda e à direita). Cada macro numa caixa quadrada (dourado sob o mouse, ciano na selecionada); os espaços vazios com o fundo dos espaços vazios da bolsa. O nome da macro sobre o ícone continua do jogo. Arrastar uma macro para a barra de ação continua funcionando | ⬜ |
| R25-02 | Macro selecionada e texto | Abaixo do cartão, duas linhas: o nome da macro (amarelo) com Salvar à direita, e Alterar Nome/Ícone com Cancelar à direita; o ícone da macro à esquerda, centrado nas duas (arrastar dele também pega a macro). Depois, numa linha só: "Insira os Comandos da Macro:" à esquerda e "126/255 caracteres usados" à direita, em cinza. Embaixo, o texto numa caixa escura da largura da janela, ciano ao clicar para digitar e de volta ao sair (Esc); macro longa: rolar com a nossa barra. Trocar de macro: o ícone continua cortado certinho | ⬜ |
| R25-03 | Botões | Excluir embaixo à esquerda, Novo e Sair embaixo à direita (com espaço entre eles e a borda). Salvar (dourado, o principal), Cancelar e Alterar Nome/Ícone nas nossas caixas. Com o seletor de ícone aberto, Alterar, Excluir e Novo ficam cinza (desabilitados) e voltam ao fechar. Numa aba sem macros, Excluir fica cinza e a parte de baixo (ícone, nome, texto) some como no jogo | ⬜ |
| R25-04 | Seletor de nome e ícone | "Novo" ou "Alterar Nome/Ícone": a janela ao lado, com o topo alinhado ao da janela de macros e um pequeno espaço entre as duas, no nosso visual: caixa do nome (ciano com o foco), "Todos os ícones" na nossa lista suspensa, cada ícone da grade na nossa caixa (ciano no escolhido), nossa barra de rolagem; Ok dourado (cinza com o nome vazio), Cancelar nosso. Rolar a grade até o fim: todos os ícones na caixa. Criar e editar uma macro funciona como antes | ⬜ |
| R25-05 | Transmog e Leilão sem mudança | O seletor de ícone de uma roupa no transmogrificador e as abas Leilões / Lances da casa de leilões continuam como antes (agora usam as mesmas receitas) | ⬜ |
| R25-06 | Opção | Opções > Visual do jogo > "Janela de macros no visual do ForeverUI" desligada (e `/reload`): a janela volta à do jogo | ⬜ |

## Macros de Ataque, Atirar e Tiro automático piscam como a habilidade (27/11/2026)

Pedido de 27/11/2026: a macro com `#showtooltip Ataque` pisca em vermelho, como o botão da habilidade Ataque, enquanto o ataque automático está ligado. Depois, o mesmo para o tiro automático e a varinha: `START_AUTOREPEAT_SPELL` / `STOP_AUTOREPEAT_SPELL` e `C_Spell.IsAutoRepeatSpell` (Tiro automático, Atirar com varinha, arco ou arma de fogo, Arremessar). O evento não diz qual magia se repete, então pisca toda macro de repetição automática que estiver na barra. O jogo só pisca o botão quando `C_ActionBar.IsAttackAction` aceita o espaço, e ele recusa macros. O addon segue `PLAYER_ENTER_COMBAT` / `PLAYER_LEAVE_COMBAT` (ataque automático, não "em combate") e reconhece a macro pela magia que o jogo mostra nela (`GetActionInfo` → `"macro", 6603, "spell"`). O efeito usa a mesma arte do jogo, piscando 0,4 s acesa e 0,4 s apagada, sem `OnUpdate`. Arquivos só alterados (`Hub/ActionBars.lua`, `Hub/Core.lua`, `Hub/Options.lua`, `Hub/Locale.lua`): `/reload`.

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R26-01 | Macro pisca ao atacar | Criar uma macro `#showtooltip Ataque` + `/startattack` e pôr na barra ao lado da habilidade Ataque. Atacar um alvo (clique direito ou a macro): as duas piscam em vermelho, no mesmo lugar e no mesmo ritmo do botão do Ataque. Parar o ataque (Esc, trocar de alvo para um amigo, o alvo morrer, `/stopattack`): a macro para de piscar na mesma hora que o Ataque. Só ficar "em combate" sem atacar (ex.: tomar dano parado): nada pisca | ✅ |
| R26-02 | Outras barras e páginas | A mesma macro nas barras de baixo, da direita e nas barras 5 a 7 (botões menores): pisca do tamanho certo. Trocar a página da barra principal ou de postura/forma (guerreiro, druida) atacando: o botão que passa a mostrar a macro começa a piscar, o que deixou de mostrar para. Arrastar a macro para outro espaço atacando: segue a macro. Editar a macro (`/macro`) para outra magia: para | ⬜ |
| R26-03 | Macro com condições | `#showtooltip [harm] Ataque; Curar` (ou parecido): pisca só enquanto a macro mostra o Ataque. Uma macro com `/startattack` mas mostrando outra magia: não pisca (o pedido é a macro que mostra o Ataque) | ⬜ |
| R26-04 | /reload atacando | `/reload` durante o ataque automático: ao voltar, a macro já pisca (se o jogo mantiver o ataque). Entrar numa masmorra ou usar um portal: nada fica piscando depois | ⬜ |
| R26-05 | Opção e custo | Opções > Interface > Barras de ações: "Piscar o ataque automático nas macros (Ataque, Atirar, Tiro automático)" desligada: nenhuma macro pisca (as habilidades continuam, é do jogo); ligar de novo atacando: volta na hora. `/foui cpu` atacando e parado: o Hub não deve subir (nada roda por quadro) | ⬜ |
| R26-06 | Tiro automático e varinha | Caçador: macro `#showtooltip Tiro automático` + `/cast Tiro automático` ao lado da habilidade. Atirar: as duas piscam em vermelho no mesmo ritmo; parar (Esc, andar para perto e bater, o alvo morrer): a macro para na mesma hora. Mago, sacerdote ou bruxo com varinha: o mesmo com `#showtooltip Atirar`. Guerreiro ou ladino: Atirar com arco/arma de fogo e Arremessar. Atacar corpo a corpo e atirar em seguida: a macro de Ataque e a de tiro trocam como os botões do jogo. `/reload` atirando: a macro volta a piscar só se a própria habilidade de tiro estiver numa barra (sem ela, a partir do próximo tiro) | ⬜ |
| R26-07 | Correção: a macro não piscava | A primeira versão deixava a macro de fora quando o jogo diz que ela é um ataque (`IsAttackAction`), achando que o jogo já piscava; mas o jogo só mantém o pisca com a ação "atual" (`IsCurrentAction`), e a macro nunca é. Com a macro do pedido (`#showtooltip Ataque`, `/target [@focus,harm,nodead]`, `/target [noexists,@focus2,harm,nodead]`, `/targetenemy [noexists]`, `/startattack`): atacar e ver as duas piscando juntas (R26-01). Se não piscar: `/foui flash` atacando e mandar as linhas do chat (o que o jogo dá para cada macro: magia, texto, ataque, atual, a nossa decisão) | ✅ |

## Botão do registro de missões sobre o nosso mapa (28/11/2026)

Pedido de 28/11/2026: as missões não apareciam mais ao lado do mapa. O registro estava fechado (o jogo guarda isso em `questLogOpen`) e o botão do jogo que o abre e fecha (`WorldMapFrame.SidePanelToggle`, no canto inferior direito da vista) ficava embaixo do nosso mapa próprio: o jogo o cria um nível acima da vista dele, e a nossa fica dois acima. Agora ele sobe para o nível do trilho de botões (`Map/OwnMap.lua`, só o nível). Arquivo só alterado: `/reload`.

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R27-01 | Abrir e fechar o registro | Com o nosso mapa ligado e a janela no tamanho normal (não em tela cheia): no canto inferior direito do mapa, abaixo do trilho, o botão com a seta. Clicar: o registro de missões abre ao lado do mapa, com as missões; a seta passa a apontar para a esquerda. Clicar de novo: fecha. Fechar o mapa e abrir (M): fica como foi deixado. A dica do botão ("Mostrar/Esconder o registro de missões") aparece ao passar o mouse | ⬜ |
| R27-02 | Nada por cima | Com zoom no mapa e pinos perto do canto: o botão continua por cima deles e clicável. A alça de redimensionar (no canto da janela) e as coordenadas embaixo continuam funcionando | ⬜ |

## Caixas do Modo de Edição iguais às do jogo (29/11/2026)

Pedido de 29/11/2026: no Modo de Edição, as caixas do ForeverUI (quadros de unidade, grupo, painel da masmorra, XP, desempenho, lembretes, tempo de voo, rolagens de saque, aviso da pesca) eram diferentes das do jogo e não se alinhavam a elas. `Layout/EditMode.lua` agora usa o mesmo nine-slice do jogo (`editmode-actionbar-highlight` em repouso, `editmode-actionbar-selected` selecionada), cobre o quadro exato e encaixa como o `EditModeMagnetismManager`: bordas e centro da tela, linhas da grade (quando à mostra), lados e cantos vizinhos dos quadros do jogo e dos nossos, no mesmo alcance, com as linhas vermelhas de prévia. A grade fixa de 8 px saiu. Substitui F5-01 a F5-03. Só `/reload`.

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R28-01 | Mesmo visual | Esc > Modo de Edição: as nossas caixas ficam no mesmo azul das do jogo, sem texto, do tamanho exato do quadro (o painel da masmorra, a linha de XP, os quadros de unidade). Mouse em cima: brilho mais forte, "Clique para editar" no meio e o nome na dica junto do cursor | ⬜ |
| R28-02 | Seleção | Clicar numa caixa nossa: ela fica amarela com o nome, e a seleção amarela do jogo (ex.: Medidor de Dano) some com a janela de opções dela. Clicar depois num quadro do jogo: a nossa volta ao azul. Só uma amarela por vez | ⬜ |
| R28-03 | Encaixe e linhas vermelhas | "Alinhar aos elementos" marcado: arrastar uma caixa nossa perto da borda, do meio da tela, de uma linha da grade ("Mostrar grade") ou do lado de outro quadro (do jogo ou nosso) mostra a linha vermelha; ao soltar, o quadro encosta nela. Perto do canto de um quadro vizinho: encaixa canto com canto (alinhado pelo lado). Mudar o espaço da grade muda onde encaixa. Desmarcado: solta onde foi largada, sem linhas | ⬜ |
| R28-04 | Salvar e voltar | Depois de mover: `/reload` e o quadro continua no lugar exato (alinhado com o vizinho). Clique direito numa caixa: volta ao lugar padrão. Entrar em combate com o Modo de Edição aberto: as caixas somem e voltam depois | ⬜ |
| R28-05 | `/foui hud` | Sem o Modo de Edição: `/foui hud` mostra as mesmas caixas azuis; elas encaixam na tela, umas nas outras e nos quadros do jogo à mostra (sem grade); `/foui hud` de novo esconde | ⬜ |
| R28-06 | Limite conhecido | Os quadros do jogo não encaixam nos nossos nem os seguem (o jogo só conhece os dele; registrar os nossos lá mexeria nas tabelas dele). O contrário vale: um nosso grudado num do jogo o segue (R28-08) | ⬜ |

### Segunda rodada (29/11/2026): grudar, encaixe fino, organizar e desempenho

Pedido de 29/11/2026: quadros conectados e otimizados. A geometria está no arquivo novo `Layout/Snap.lua`: **reiniciar o jogo** (arquivo novo no TOC). As ligações ficam em `ForeverUIDB.hud.links` e cada quadro continua salvo pelo caminho dele (nada é ancorado em quadro do jogo).

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R28-07 | Grudar e mover juntos | Soltar a linha de XP encostada embaixo do painel de desempenho (linha vermelha aparece). Passar o mouse na de XP: a dica diz "Grudado em: Desempenho"; na de desempenho, "Quadros grudados nele: 1". Arrastar o desempenho: a caixa da XP vai junto enquanto arrasta e, ao soltar, a linha de XP fica no mesmo lugar em relação a ele. `/reload`: tudo onde ficou. Arrastar a XP para longe: desgruda | ⬜ |
| R28-08 | Grudado num quadro do jogo | Soltar um quadro nosso (ex.: lembretes) encostado numa barra de ação do jogo. Mover a barra do jogo no Modo de Edição, ou mudar o tamanho/quantidade de botões dela nas opções do jogo: o nosso acompanha logo depois. Trocar de esquema (Padrão ↔ outro): o nosso segue a barra no esquema novo | ⬜ |
| R28-09 | Crescer empurra os grudados | Quadro de grupo com um quadro nosso grudado embaixo dele: alguém entra no grupo (o quadro cresce): o de baixo desce junto (fora de combate; em combate, ao fim dele) | ⬜ |
| R28-10 | Encaixe fino | Arrastar um quadro sobre outro qualquer (não só o vizinho): alinha esquerda com esquerda, direita com direita, topo com topo e centro com centro, com a linha vermelha. Ao encostar, os dois eixos encaixam juntos (ex.: embaixo de um quadro e alinhado à esquerda dele) | ⬜ |
| R28-11 | Espaço entre quadros | Na barra "Quadros do ForeverUI" (aparece com as caixas; arrastável): "Espaço entre quadros encostados" em 4. Soltar um quadro perto de outro: fica 4 px afastado (e grudado). Em 0: encostado | ⬜ |
| R28-12 | Setas | Clicar numa caixa (amarela) e usar as setas: o quadro anda 1 px; com Shift, 10 px. Os grudados nele vão junto; se ele está grudado, continua grudado na nova distância. Esc continua fechando o Modo de Edição | ⬜ |
| R28-13 | Organizar e Desfazer | Pôr dois quadros nossos um por cima do outro e um em cima de uma barra do jogo. "Organizar": cada um vai para o lugar livre mais perto, encostado e alinhado a um vizinho; o chat diz quantos mudaram; os grudados vão juntos; os do jogo não mudam. "Desfazer": tudo volta. Sem nada sobreposto: "nada a organizar" | ⬜ |
| R28-14 | Desgrudar todos | "Desgrudar todos" pede confirmação; depois disso nenhuma dica diz "Grudado em" e mover um quadro não leva os outros. O botão fica apagado quando não há nada grudado; "Desfazer" fica apagado até um Organizar | ⬜ |
| R28-15 | Desempenho | `/foui cpu` com o Modo de Edição aberto e parado: o HUD não aparece gastando (antes conferia as caixas 4 vezes por segundo; agora só quando um quadro aparece, some ou muda de tamanho). Fora do Modo de Edição, nada roda | ⬜ |
| R28-16 | Fechar a barra | O "x" da barra a esconde até a próxima vez que o Modo de Edição (ou `/foui hud`) abrir; a posição dela fica salva | ⬜ |

## Foco compacto, opções no Modo de Edição e a janela do Modo de Edição no tema (29/11/2026)

Pedido de 29/11/2026: o foco não tinha modo compacto (ficava do tamanho do alvo); ao clicar nas nossas caixas no Modo de Edição, mostrar as opções do quadro, como o jogo faz com os dele; e a janela do Modo de Edição no visual do ForeverUI. Arquivo novo `Blizzard/EditMode.lua`: **reiniciar o jogo**.

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R29-01 | Foco compacto | `/foui` > Quadros de unidade > seção Foco: "Tamanho do foco" em "Compacto". Com um foco: aro e barras menores que o alvo (mais que o alvo do alvo), nome e vida legíveis, disco de nível, bônus e lançamento abaixo/acima como antes. Voltar a "Igual ao alvo": tamanho do alvo. O quadro fica no mesmo lugar ao trocar | ⬜ |
| R29-02 | Opções ao clicar na caixa | Modo de Edição: clicar na caixa do foco (amarela): ao lado dela abre "Foco" com Tamanho do foco, Foco com ajustes próprios, bônus/penalidades/lançamento do foco e a aparência (tamanho, largura, cor de classe, textos). Mudar algo: o quadro muda na hora e "Reverter mudanças" acende; clicar nele volta tudo ao que era no clique. "Redefinir para posição padrão" leva o quadro ao lugar padrão. "Todas as opções desta parte" abre a página no `/foui` | ⬜ |
| R29-03 | Opções de cada caixa | Alvo (bônus, lançamento, combo, alcance, ameaça), Personagem (cura chegando, custo), Grupo (cor da vida), XP, Desempenho (o que mostrar), Lembretes, Painel da masmorra, Tempo de voo, Aviso da pesca (som e volumes). Rolagens de saque: "Nada para ajustar aqui". A janela segue a caixa ao arrastar e fecha ao clicar num quadro do jogo ou sair do Modo de Edição | ⬜ |
| R29-04 | Janela do Modo de Edição no tema | Esc > Modo de Edição: fundo escuro com filete dourado, título amarelo na nossa fonte, nosso "x", a lista de esquemas e as caixas de marcar no nosso visual, a lista de quadros (Opções avançadas) no nosso cartão com a nossa barra de rolagem, "Salvar" dourado (apagado sem mudanças) e "Reverter todas" no nosso botão. A janela não cresce nem encolhe a cada abertura (abrir e fechar umas vezes, ligar e desligar Opções avançadas) | ⬜ |
| R29-05 | Opções dos quadros do jogo | Clicar num quadro do jogo (ex.: barra de ação, Medidor de Dano): a janela de opções dele no mesmo visual (listas, caixas de marcar, botões); o tamanho dela não muda ao trocar de quadro várias vezes. Os controles deslizantes continuam do jogo | ⬜ |
| R29-06 | Sem ação bloqueada | Com `/console taintLog 1`: mover barras de ação do jogo, salvar o esquema, trocar de esquema, entrar em combate logo depois: nenhum "ação bloqueada" do ForeverUI. Desligar em Opções > Visual do jogo > "Janelas do Modo de Edição no visual do ForeverUI" (com /reload): a janela volta à do jogo | ⬜ |
| R29-07 | Correção: janela sem fundo | A primeira versão marcava a janela como vestida na mesma tabela em que o fundo é guardado, e o fundo nunca era criado: a janela ficava transparente, com só o cartão da lista. Agora: Esc > Modo de Edição mostra o fundo escuro com filete dourado atrás de tudo (título, esquema, grade, lista e botões), e o mesmo na janela de opções de um quadro do jogo | ⬜ |
| R29-08 | Correção: texto dos diálogos de esquema | Mexer num quadro do jogo e fechar o Modo de Edição sem salvar: "Se sair agora, você perderá todas as alterações não salvas. O que quer fazer?" em branco, no tamanho do jogo, inteiro acima dos botões (antes, em fonte de título dourada, descia sobre eles). Novo esquema / renomear / importar: a mensagem igual e a caixa do nome no nosso visual | ⬜ |
| R29-09 | Correção: recolher opções | Modo de Edição com "Opções avançadas": "Recolher opções": a lista some e o cartão escuro dela também (antes ficava um retângulo vazio por cima da tela); "Expandir opções": os dois voltam juntos | ⬜ |

## Cada quadro de unidade com os seus ajustes (29/11/2026)

Pedido de 29/11/2026: mudar o tamanho de um quadro mudava todos, e foco, alvo e personagem dividiam números resumidos, bônus, penalidades e o resto. Agora cada quadro (Personagem, Ajudante, Alvo, Alvo do alvo, Foco, Alvo do foco, Grupo) tem os seus ajustes em `frames.<quadro>` (`UF.FRAME_KEYS`, `UF.Opt`). No primeiro login os valores de antes são copiados para cada quadro (o foco com "ajustes próprios" leva os dele; a cor do grupo vira a opção de cor da classe do grupo): nada muda na tela até mudar um ajuste. A opção "Foco com ajustes próprios" saiu (todos são próprios). Só `/reload`.

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R30-01 | Nada muda ao entrar | Depois do `/reload`: todos os quadros com o tamanho, largura, textos, cores e bônus de antes (o foco com os seus, se tinha "ajustes próprios") | ⬜ |
| R30-02 | Tamanho de um só | Modo de Edição: clicar no Ajudante e mudar "Tamanho" para 130%: só o Ajudante cresce (Personagem, Alvo, Foco e Grupo ficam), e a caixa azul acompanha o novo tamanho. "Reverter mudanças" volta. O mesmo em `/foui` > Quadros de unidade > Quadro: Ajudante | ⬜ |
| R30-03 | Cada um com os seus | Desligar "Números resumidos" no Alvo: só o alvo mostra 2.734 inteiro; Personagem e Foco continuam 2.7K. Mudar bônus e penalidades do Foco (tamanho dos ícones, por linha): o alvo não muda, e o contrário. Cor da classe e texto da vida idem; Grupo também tem os seus | ⬜ |
| R30-04 | Página de opções | `/foui` > Quadros de unidade: a seção "Cada quadro" com "Quadro"; trocar de Personagem para Foco: a página passa a mostrar "Foco · Visual" (Tamanho do foco, Tamanho, Largura, cores, textos, alcance, ameaça) e "Foco · bônus, penalidades e lançamento". Com o foco Compacto, a Largura some (o compacto tem a sua). O botão de restaurar de cada seção volta só aquele quadro | ⬜ |
| R30-05 | Do Modo de Edição para a página | Clicar na caixa do Alvo e em "Todas as opções desta parte": o `/foui` abre já com "Quadro: Alvo" | ⬜ |

## Caixa do chat no Modo de Edição do tamanho do nosso chat (29/11/2026)

Pedido de 29/11/2026: no Modo de Edição a caixa azul do chat ficava bem maior que o nosso chat (sobrando à esquerda e em cima). O jogo põe essa caixa (`ChatFrame1.Selection`) 32 / 60 / 25 / 32 px além do quadro, espaço para a arte do chat dele. `Hub/ChatSkin.lua` (`FitSelection`) agora a ajusta ao contorno da nossa família: topo da faixa de abas e da barra de canais, lados da caixa da janela, base da caixa de digitar. Só `/reload`.

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R31-01 | Caixa justa | Esc > Modo de Edição: a caixa azul do chat começa no topo das abas, termina na base da caixa de digitar e acompanha os lados da janela do chat, sem sobra | ⬜ |
| R31-02 | Redimensionar e mover | Arrastar o canto do chat (o puxador do jogo) e mover o chat: a caixa continua justa; "Salvar" e sair do Modo de Edição: o chat fica onde e do tamanho que ficou | ⬜ |
| R31-03 | Encaixe | Arrastar uma caixa nossa (ex.: XP) para perto da borda do chat: a linha vermelha e o encaixe ficam na borda que se vê, não 30 px fora | ⬜ |

## Dica da barra de reputação (29/11/2026)

Pedido de 29/11/2026: ao passar o mouse na barra de reputação, uma dica com o nível e o resto. O jogo só mostra o texto da barra. `Blizzard/StatusBars.lua` engancha (HookScript) na barra de reputação do jogo, com ou sem o visual das barras ligado. Só `/reload`.

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R32-01 | A dica | Com uma facção acompanhada (Penhasco do Trovão): mouse na barra de reputação: o nome da facção em amarelo, o nível na cor dele (ex.: Amigável em verde), "4.247 / 12.000 (35%)" e "Faltam 7.753 para Honrado"; a descrição da facção embaixo, em cinza e quebrada em linhas. Tirar o mouse: some | ⬜ |
| R32-02 | Nesta sessão | Ganhar reputação com ela (missão, mobs): a dica mostra "Nesta sessão: +N" em verde (a partir do login ou de quando ela passou a ser acompanhada) | ⬜ |
| R32-03 | Casos | Facção em Exaltado: "Nível mais alto" no lugar do progresso. Facção em guerra: "Em guerra" em vermelho. Trocar a facção acompanhada (painel de reputação): a dica passa a mostrar a nova | ⬜ |

## Balões de ajuda do jogo no tema (29/11/2026)

Pedido de 29/11/2026: o balão amarelo "Você tem pontos de talento não gastos" (e os outros balões de ajuda do jogo, `HelpTip`) no visual do ForeverUI. Arquivo novo `Blizzard/HelpTips.lua`: **reiniciar o jogo**. Desliga em Opções > Visual do jogo > "Balões de ajuda no visual do ForeverUI" (com /reload).

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R33-01 | O balão | Com pontos de talento sobrando (ou outro balão do jogo): caixa escura com filete dourado no lugar da caixa amarela brilhante, a seta em dourado apontando para o botão, o texto branco na nossa fonte sem passar da caixa, o "x" nosso no canto (cinza, claro sob o mouse) e fecha ao clicar | ⬜ |
| R33-02 | Com botão | Um balão com botão "Ok" (tutoriais): o botão no nosso visual dourado, dentro da caixa | ⬜ |
| R33-03 | Sem sobras | Nenhum brilho amarelo em volta da caixa nem da seta; abrir e fechar o balão algumas vezes: continua no nosso visual | ⬜ |

## Retrato quadrado e quadros de chefe nossos (29/11/2026)

Pedido de 29/11/2026: um modo compacto em Personagem, Ajudante, Alvo e Foco, com o retrato quadrado da altura das barras de vida e mana; e o quadro de chefes refeito. A opção "Retrato" (`style`, `UnitFrames/Layout.lua`: `LayoutSquare`) e os quadros `boss1`..`boss5` (`UnitFrames/Core.lua`: um suporte que os empilha, os do jogo e o contêiner deles estacionados). Só `/reload` (nenhum arquivo novo).

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R34-01 | Retrato quadrado | Modo de Edição: clicar no Ajudante > "Retrato": "Quadrado (compacto)". O anel e o disco somem; o retrato fica quadrado, da altura das barras de vida e mana somadas, dentro da placa, com filete fino; o nível pequeno no canto de baixo do lado de fora; as barras começam logo depois; a caixa azul acompanha o quadro mais baixo. O mesmo em Personagem, Alvo e Foco (cada um só o seu) | ⬜ |
| R34-02 | Estados no quadrado | Personagem quadrado: em combate as espadas no canto, descansando o zzz; com ameaça num alvo quadrado, o filete do retrato na cor da ameaça (como o brilho do anel). Fora de alcance, o retrato escurece no quadrado (não em círculo). Raide, líder e missão continuam nos cantos | ⬜ |
| R34-03 | Volta ao anel | "Redondo, no anel": tudo como antes (anel, disco, arte de elite no alvo) | ⬜ |
| R34-04 | Chefes | Numa luta com chefe (ou o Modo de Edição aberto, fora de combate: mostra os cinco de exemplo "Chefe 1"…"Chefe 5"): os nossos quadros, um embaixo do outro, quadrados, com barra de lançamento embaixo de cada; os do jogo não aparecem (nem a caixa azul deles no Modo de Edição). Clicar mira o chefe; clique direito abre o menu | ⬜ |
| R34-05 | Mover e ajustar os chefes | Modo de Edição: uma caixa "Chefes" cobre os cinco; arrastar move todos; clicar abre as opções dos chefes (Retrato, Tamanho, textos, ameaça, lançamento). `/foui` > Quadros de unidade > Quadro: Chefes, o mesmo. "Chefes" em Quadros desligado (com /reload): os do jogo voltam | ⬜ |
| R34-06 | Correção: vão, nível e texto da vida | Retrato quadrado: entre o retrato e as barras o mesmo espaço fino que há entre a barra de vida e a de mana, e o retrato exatamente da altura das duas barras juntas. O nível numa plaquinha escura com filete no canto de baixo do retrato, maior e legível (também no foco compacto). Foco compacto com "Valor e porcentagem": mostra os dois (antes só o valor; continua só o valor nos quadros pequenos: alvo do alvo, alvo do foco) | ⬜ |
| R34-07 | Barras novas e retrato encostado | Personagem, Ajudante, Alvo e Foco (anel ou quadrado): barras de vida e mana retas (cantos quadrados, sem a ponta arredondada), trilho escuro e uma sombra leve embaixo; a mana sem "0" quando vazia (fúria e energia paradas). Quadrado: um bloco só, o retrato ocupa a altura toda do quadro encostado no filete dourado (cantos de fora arredondados como os do quadro), uma linha dourada fina depois dele e as barras; o nível saiu da foto e abre a linha do nome, do lado do retrato, na cor da dificuldade (caveira e espadas de combate no lugar dele). Com ameaça (ou o personagem em combate/descansando) o filete do quadro inteiro na cor do estado; sob o mouse fica mais claro. Os quadros de grupo continuam como estavam | ⬜ |
| R34-08 | Pontas arredondadas, ajudante e jogadores | Anel e quadrado: a ponta de fora da barra de vida (canto de cima) e da de mana (canto de baixo) arredondadas acompanhando o canto do quadro; as pontas do lado do retrato continuam retas. Ajudante (caçador/bruxo): a vida com os números e na cor certa, nunca "Desconectado" nem cinza. Alvo/foco quadrado num jogador: o rosto mais aproximado, preenchendo o quadrado (criaturas como antes) | ⬜ |
| R34-09 | Canto do retrato quadrado | Foco/alvo/ajudante quadrado (jogador, mascote ou criatura): o retrato vai até a borda do quadro e o filete dourado passa por cima dele; o canto de fora da foto tem exatamente a curva do canto do quadro, sem pedaço de foto para fora, sem vão escuro e sem o filete falhando no canto. Sob o mouse e com ameaça o filete muda de cor por inteiro, inclusive sobre a foto | ⬜ |
| R34-10 | Barras sem margem | Personagem, Ajudante, Alvo e Foco, anel e quadrado, normal e compacto: vida e mana encostadas no filete dourado (sem a faixa escura entre a borda e as barras), em cima, embaixo e na ponta de fora; no quadrado também encostadas na linha depois do retrato. O filete passa por cima das barras inteiro e a ponta de fora tem a mesma curva do canto do quadro. Só sobra a linha escura fina entre a vida e a mana. Anel: o filete continua por baixo do retrato redondo. Personagem com ameaça: os filetes coloridos de ameaça aparecem por cima das barras | ⬜ |
| R34-11 | Filete entre vida e mana, texto da mana | Anel e quadrado: entre a vida e a mana um filete dourado fino, da cor da borda (muda junto sob o mouse e com ameaça), no lugar da faixa preta. Personagem, alvo e foco grandes: a barra de mana um pouco mais alta e o número dela menor que a barra, com folga em cima e embaixo; os números (vida e mana) afastados da ponta arredondada | ⬜ |
| R34-12 | Mana mais alta, brilho de ameaça | Personagem, alvo e foco (normal e compacto): a barra de mana um pouco mais alta (a vida do mesmo tamanho, o quadro 2 px mais alto). Mob atacando você ou mirando você: o filete continua dourado (antes ficava todo vermelho, filete do meio e linha do retrato inclusive) e um brilho na cor da ameaça pulsa em volta do quadro do alvo/foco/chefe; ao trocar o alvo dele para outro jogador o pulso para na hora. Perto de puxar a ameaça (amarelo): brilho calmo, sem pulsar. Personagem com ameaça: só o brilho calmo em volta da placa (sem os dois filetes vermelhos); o anel continua com o brilho dele | ⬜ |

## Janela de Opções do jogo no tema (30/11/2026)

Pedido de 30/11/2026: a janela Opções do jogo (Esc > Opções: abas Jogo e AddOns) no visual do ForeverUI. Arquivo novo `Blizzard/SettingsPanel.lua`: **reiniciar o jogo**. Desliga em Opções > Visual do jogo > "Janela de Opções no visual do ForeverUI" (com /reload).

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R35-01 | A janela | Esc > Opções: fundo escuro com filete dourado (sem a moldura marrom do jogo), título "Opções" amarelo na nossa fonte com a linha embaixo, o "x" nosso; um cartão escuro atrás da lista de categorias e outro atrás das opções; as abas Jogo/AddOns como caixas nossas (a selecionada com filete ciano, troca ao clicar); a busca com a nossa caixa e lupa; "Fechar" e "Aplicar" (dourado) nos nossos botões | ⬜ |
| R35-02 | Categorias | Os títulos Jogabilidade/Acessibilidade/Sistema em dourado com um filete embaixo (sem a faixa do jogo); sob o mouse uma faixa dourada suave; a categoria aberta com faixa ciano e uma barrinha ciano no começo; trocar de categoria move a marca; a barra de rolagem nossa | ⬜ |
| R35-03 | Opções | Título da página na nossa fonte com filete; "Padrões" no nosso botão; títulos de seção (Mouse, Câmera...) dourados com filete; caixas de marcar nossas (marca ciano); controles deslizantes com trilho fino, parte preenchida ciano, bolinha clara e setinhas nossas (arrastar e clicar nas setas funcionam; desativado fica cinza); listas com setas (◀ ▶) em caixas nossas; botões nossos; sob o mouse a linha ganha uma faixa dourada suave | ⬜ |
| R35-04 | Atalhos e seções | Opções > Atalhos do teclado: os botões "Não vinculado" em caixas escuras nossas; clicar para vincular ainda mostra o realce de espera e grava a tecla; as seções que expandem (barras com nome) na nossa caixa | ⬜ |
| R35-05 | Sem quebrar | Mudar opções (gráficos, áudio, uma tecla) e "Aplicar"/"Fechar": funciona sem erro nem "ação bloqueada" (`/foui taint` limpo); rolar listas longas mantém tudo no visual; a página do ForeverUI em AddOns continua como era; abrir em combate funciona | ⬜ |

## Áreas do mapa na cor do nível (30/11/2026)

Pedido de 30/11/2026: no nosso mapa-múndi, cada área (subzona) pintada na cor de dificuldade das missões que o nível dela tem para o personagem; leve e desligável. As formas são as peças de exploração do próprio jogo (as mesmas do mapa sem névoa) e o nível de cada uma vem da tabela `AreaTable` do jogo (`ExplorationLevel`, gerado em `Map/Data/MapOverlays.lua` por `tools/game/map_overlays.py`: 533 das 563 peças têm nível). Só no mapa de uma zona (não no continente) e não no minimapa. As áreas azuis das missões continuam do jogo: os polígonos delas vêm do servidor e o `QuestPOIFrame` não aceita cor. Só `/reload` (nenhum arquivo novo).

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R36-01 | Cores no mapa | Abrir o mapa numa zona com áreas de vários níveis (ex.: um personagem nível 15 em Westfall ou Duskwood): cada área com um tom por cima da arte, verde (fácil), amarelo (no seu nível), laranja ou vermelho (acima); as áreas bem abaixo do seu nível (cinza) sem cor. A arte continua legível por baixo; o realce da zona, os pinos e as áreas azuis das missões por cima | ⬜ |
| R36-02 | Desligar e intensidade | Opções > Mapa > "Zoom e tamanho", logo depois de "Mapa sem névoa": "Áreas na cor do nível" desliga e liga na hora (mapa aberto); "Intensidade da cor" muda o tom ao arrastar. O mesmo liga/desliga no menu "Mostrar no mapa" (botão de filtro do trilho). Desligado, o mapa fica igual ao de antes | ⬜ |
| R36-03 | Com e sem névoa | "Mapa sem névoa" ligado: as partes não exploradas também pintadas. Desligado: só as partes exploradas ganham cor | ⬜ |
| R36-04 | Zoom e Mapa 3D | Aproximar: a cor acompanha as áreas; com o detalhe do minimapa entrando (ou o "Mapa 3D"), a cor fica por baixo dele | ⬜ |
| R36-05 | Subir de nível | Com o mapa aberto, subir de nível: cerca de 1 s depois as cores mudam (uma área amarela pode virar verde). Com o mapa fechado, já abre com as cores novas | ⬜ |
| R36-06 | Sem quebrar | A luz ciano do Spoken Places sob o mouse e as partes não exploradas escurecidas continuam iguais (o desenho das peças foi reorganizado); sem erro ao trocar de zona, de continente e ao explorar uma área nova | ⬜ |
| R36-07 | Nome e nível sob o mouse | Mapa de uma zona, mouse sobre uma área já explorada: no topo, num cartão escuro translúcido, o nome da área em dourado (antes só as áreas com história apareciam) e embaixo "Nível 52" na mesma cor da pintura da área. Área com história do Spoken: nome em ciano, o nível e "Clique para ler a história" embaixo; o clique ainda abre a história. Área sem nível na tabela: só o nome. Área não explorada: nada (o jogo só dá o nome das exploradas). No continente, sobre uma zona: o nome e "Nível 40-50" na cor da linha de níveis. Tirar o mouse do mapa: o cartão some | ⬜ |
| R36-08 | Áreas das missões no vizinho | Estar em Mil Agulhas com missões de Un'Goro, abrir o mapa (abre em Mil Agulhas) e clicar até Un'Goro no nosso mapa: as áreas azuis dessas missões aparecem em Un'Goro, no lugar certo (as mesmas que se viam na borda do mapa de Mil Agulhas, agora inteiras se o jogo tiver os dados delas). Passar o mouse numa área: a dica da missão. Voltar a Mil Agulhas: como antes. Se só aparecer o pedaço que cabe no retângulo de Mil Agulhas, anotar (o quadro do jogo corta no próprio tamanho). `/foui map areas` mostra o que foi desenhado | ⬜ |

## Rodada de 01/12/2026: personagens, recargas, histórico de masmorras, coleta, bestiário, bolsas e vendedor (R37)

Pedido de 01/12/2026, depois da análise de funcionalidades (itens 2.A a 2.E, 2.G, 3 e 4 da resposta). **Arquivos novos** (`Hub/Characters.lua`, `Map/Gathering.lua`, `Core/Debug.lua`, `Hub/Media/lock.tga`): **reiniciar o jogo**. O cadeado é o pintado da folha 71 (`temp/prompts/icons/71-lock.md`), importado em 01/12.

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R37-01 | Janela de personagens (desde a R38, uma aba: R38-02) | `/foui chars` (ou `/foui personagens`, o menu do clique direito no botão do minimapa > "Personagens", ou Opções > Personagem > "Abrir a janela de personagens"): uma linha por personagem, este primeiro, depois por nível. Colunas: nome na cor da classe e "Nível 34 · 45%"; descanso em ciano (%) e "descansando"/"fora"; ouro; zona e subzona com "agora" ou "há 2d 3h"; as duas primeiras profissões com ícone e perícia (+N para as outras); "iLvl" e "Durabilidade" (amarelo abaixo de 50%, vermelho abaixo de 20%); recargas. No rodapé, o total de ouro e quantos personagens. Mouse sobre uma linha: reino, tempo jogado (depois de um `/played`), todas as profissões, todas as recargas e o equipamento salvo pelas bolsas | ⬜ |
| R37-02 | Outros personagens | Entrar com um segundo personagem e sair: na janela do primeiro, ele aparece com o ouro, a zona, o descanso (que cresce enquanto ele está deslogado: numa estalagem, 5% do nível a cada 8 h) e "há X". Um personagem que não entra desde antes desta versão aparece com nome, nível e ouro (das bolsas) e a dica "Não entrou desde que esta janela existe". Opções > Perfis > Esquecer um personagem tira a linha dele | ⬜ |
| R37-03 | Recargas de profissão | Com um alquimista, transmutar (ou Tecido Lunar, ou o saleiro): meio segundo depois a recarga entra na coluna "Recargas" com o tempo que falta. Deslogar e entrar com outro personagem: quando a recarga termina, uma linha no chat "Transmutar: … está pronta (Nome)"; se várias ficaram prontas enquanto você estava fora, uma linha só no login. Na janela fica "pronta" em verde. Desligar em Opções > Personagem > "Avisar quando uma recarga de profissão fica pronta": sem linha no chat. Recargas curtas (pedra de regresso, magias de classe) não entram | ⬜ |
| R37-04 | Histórico de masmorras (desde a R38, uma aba: R38-03) | Fazer uma run e sair da masmorra (ou derrotar o último chefe, ou "Zerar" no painel): a run entra no histórico. No painel da masmorra, o link "Histórico" (ao lado de "Zerar") abre a janela "Runs de masmorra": por run, quando, quem (nível), tempo (cinza se não terminou), chefes x/y, inimigos, mortes (vermelho), XP/h e saque. O botão do topo alterna entre "Esta masmorra" e "Todas as masmorras" (com o nome de cada uma); ao lado, a melhor run. A dica do "Tempo" no painel diz quantas runs e a melhor. `/foui map historico` abre a janela (fora da masmorra, todas; `/foui map historico Mortamina` filtra pelo nome). Voltar à mesma masmorra dentro de 90 min continua a mesma run e atualiza a linha dela (não cria outra) | ⬜ |
| R37-05 | Runs no pino da masmorra | No mapa-múndi, mouse sobre a entrada de uma masmorra já feita: uma linha ciano "Suas runs: 3 · melhor 32:10 · última 28/11 21:40". Numa entrada com alas (Monastério Escarlate), uma linha por ala com a melhor de cada | ⬜ |
| R37-06 | Coleta aprendida | Com um herbalista ou minerador, colher uma erva ou minerar um veio: o lugar aparece no mapa-múndi e no minimapa com o nosso ícone de erva ou minério, menor que os outros pinos. Colher de novo no mesmo nó soma ("Colhido 2 vezes, a última há 5 min", com o nome da erva/veio). Nós próximos se juntam com o número. Outro personagem sem a profissão não vê os pinos (Opções > Mapa > Coleta > "Só o que este personagem sabe colher" desligado: vê tudo). "Ervas e minérios que você colheu" desliga os pinos. `/foui map coleta` diz quantos lugares; `/foui map coleta limpar` (ou o botão nas opções) esquece todos, com confirmação. Dentro de instância nada é guardado. Cardumes não entram | ⬜ |
| R37-07 | Bestiário: onde foi visto | Pôr um NPC no alvo (ou passar o mouse) fora de instância e abrir Inspecionar (`/foui inspect`): no fim da aba Visão geral, "Onde foi visto" com até 5 lugares ("Floresta de Elwynn (42.1, 65.3) há 2 min"), o mais recente primeiro. Clique num lugar: o mapa abre na zona com o destino marcado ali (a seta e o pino do jogo). Um NPC salvo sem lugar: a nota "Ainda sem lugar…". O mesmo NPC visto perto de um lugar já guardado não cria outro | ⬜ |
| R37-08 | Busca nas bolsas | Na busca da mochila: "pés" ou "dedo" acham botas e anéis (o espaço de equipamento, sem prefixo); "vinculado" acha os itens vinculados (só nas suas bolsas, não na visão de outro personagem); "inutilizável" acha os que ficam vermelhos; "travado" acha os itens travados. `is:vinculado` só pelo estado, sem casar com o nome. `!vinculado` nega. A dica da caixa de busca lista os estados | ⬜ |
| R37-09 | Travar item | Alt+clique direito num item da mochila: cadeado no canto superior esquerdo e "X travado" no chat; de novo destrava. Um item travado não é vendido pelo "Vender lixo" nem pela venda automática (mesmo cinza ou marcado como lixo), não ganha o ícone de desencantar, e Alt+clique (lixo) avisa que ele está travado. A dica do item diz "Travado (Alt+clique direito destrava)". Alt+clique direito no vendedor **não** vende o item. Vale para a conta toda (por item) | ⬜ |
| R37-10 | Itens no correio | Abrir a caixa de correio com itens anexados: a dica desse item (em qualquer personagem) mostra "Correio N" na linha do personagem. Pegar os itens: some do correio e vai para as bolsas. Mandar um item para outro personagem seu (pelo primeiro nome igual): na hora, a dica já conta o item no correio dele | ⬜ |
| R37-11 | Vendedor: já conhecido em cinza | Num vendedor de receitas, a receita que o personagem já aprendeu aparece com ícone e nome cinzas (sem a faixa vermelha do visual); as que ele não pode aprender ainda continuam vermelhas. Trocar de página mantém certo. Aprender uma receita do vendedor e reabrir: ela fica cinza. Desligar em Opções > Vendedor, saque e correio > "Deixar em cinza o que você já conhece" | ⬜ |
| R37-12 | XP das missões na barra | Com missões no registro: na barra de experiência (no visual do ForeverUI), depois do preenchimento roxo/azul, uma faixa dourada mais forte com a XP das missões prontas para entregar e depois uma mais fraca com a das outras; as duas param no fim do nível. Entregar uma missão: a faixa forte diminui e a barra enche. Desligar em Opções > Visual do jogo > "XP das missões na barra de experiência". No nível máximo, nada | ⬜ |
| R37-13 | `/foui debug` | Abre a janela de copiar com o diagnóstico: versão do ForeverUI e do jogo, personagem, se todos os arquivos carregaram, os módulos do Hub, a mochila e o banco, o mapa, as skins aplicadas, os fatos do cliente (valores secretos, posição), quanto cada parte guarda, os erros da sessão e os outros addons carregados. Ctrl+C copia | ⬜ |

## Abas Personagens, Runs de masmorra e Coleta na janela do personagem (01/12/2026, R38)

Pedido de 01/12/2026: um clique em vez de digitar. As telas da R37 viraram abas da janela do personagem, abaixo do livro-caixa, pela receita nova `Kit.CharacterPage` (`Blizzard/CharacterPages.lua`, que o livro-caixa passou a usar). As janelas soltas de personagens e de runs saíram. As colunas das listas se ajustam à largura da janela (`UI.Columns`). **Arquivos novos** (`Blizzard/CharacterPages.lua`, `Media/Tabs/char_alts.tga`, `char_dungeons.tga`, `char_gathering.tga`): **reiniciar o jogo**. Os três ícones são os pintados da folha 72 (`temp/prompts/icons/72-character-pages.md`), importados em 01/12. Mockups: `personagens.html`, `masmorra.html` (Runs de masmorra) e `personagem.html` (abas e Coleta).

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R38-01 | As abas nossas | Abrir a janela do personagem (`C`): abaixo das abas do jogo, quatro marcadores nossos na ordem livro-caixa, Personagens, Runs de masmorra e Coleta, com o mesmo espaço entre eles; o último termina rente à base da janela. Mouse em cima: título e uma frase. Clicar abre a página sobre a janela (a aba em ciano, as do jogo apagadas, o medalhão com o ícone da aba). Trocar direto entre as nossas abas. Clicar numa aba do jogo, apertar a tecla de outra página do jogo (reputação, perícias...) ou fechar a janela fecha a página. O livro-caixa continua igual ao de antes | ⬜ |
| R38-02 | Aba Personagens | Com o painel direito aberto: colunas Personagem, Descanso, Ouro (até a prata), Profissões (ícone e perícia, os nomes na dica) e Recargas. Recolher o painel (a seta): ficam Personagem, Ouro e Recargas, na hora; abrir de novo devolve as cinco. Mouse numa linha: nível, descanso, ouro exato, onde parou (e há quanto tempo), iLvl e durabilidade, reino, tempo jogado, profissões, recargas, equipamento e "Para esquecer um personagem: Opções > Perfis." `/foui chars` abre a janela nesta aba e, com ela aberta, fecha. Também abrem: o menu do clique direito no botão do minimapa > Personagens e Opções > Personagem > "Abrir a aba Personagens" | ⬜ |
| R38-03 | Aba Runs de masmorra | Dentro de uma masmorra, o link "Histórico" do painel abre a janela do personagem nesta aba, nas runs desta masmorra. Fora, o botão "Esta masmorra" mostra a da última run (ou a pedida em `/foui map historico Mortamina`) e alterna com "Todas as masmorras", onde cada linha começa pelo nome da masmorra e a data. Painel aberto: as oito colunas; recolhido: Quando, Tempo, Chefes e Saque. Mouse numa run: a dica com tudo ("(não terminou)" quando for o caso). Também abrem: menu do minimapa > Runs de masmorra e Opções > Mapa > Mapa da masmorra > "Abrir as runs de masmorra". Uma run nova entra com a aba aberta | ⬜ |
| R38-04 | Aba Coleta | As duas caixas (as mesmas de Opções > Mapa > Coleta): desligar a primeira tira os pinos do mapa e do minimapa na hora. Resumo "N lugares de coleta guardados (… ervas, … minérios) em N zonas." e "Esquecer tudo" (pergunta antes; some quando não há nada). Uma linha por zona, a colhida por último primeiro: nome e os três nomes mais colhidos, ervas, minérios e "há 12 min"/data. Clique numa zona: o mapa-múndi abre nela. Mouse: cada nome com quantas vezes. `/foui map coleta` abre a aba; `/foui map coleta limpar` pergunta e esquece. Também abrem: menu do minimapa > Coleta e Opções > Mapa > Coleta > "Abrir a aba Coleta" | ⬜ |
| R38-05 | Sem erro nem taint | Abrir e trocar as abas em combate e fora dele; abrir a janela pela tecla `C` e pelos atalhos acima; recolher o painel com uma aba aberta. Nenhum erro no capturador; `/foui taint` sem nada novo depois de usar as abas e voltar às do jogo | ⬜ |
| R38-06 | Barra de XP: faixas arredondadas | Com missões no registro (e prontas para entregar): a ponta arredondada do preenchimento fica sobre o dourado, sem o degrau escuro na junção; a faixa dourada forte e a fraca terminam arredondadas como o preenchimento, também quando chegam ao fim da barra (rente à borda redonda do trilho). A faixa azul de descanso, quando aparece, também termina arredondada. As cores continuam as mesmas (a forte um pouco mais transparente, porque agora fica sobre a fraca) | ⬜ |
| R38-07 | Ícones pintados | O cadeado nas bolsas (item travado) e os três marcadores novos da janela do personagem (capacetes, arco de pedra com ampulheta, cesto com erva e minério) são os pintados das folhas 71 e 72, também no medalhão quando a aba está aberta | ⬜ |
| R38-08 | Margem sob as abas | Janela do personagem (com o visual do ForeverUI): o corpo escuro desce um pouco além da base da janela, e a última aba (Coleta) fica com uma margem de ~12 px até a borda de baixo, em vez de rente a ela. Com uma página nossa aberta, ela vai até essa borda (sem faixa de outra cor embaixo). Nas abas do jogo, a faixa extra fica vazia abaixo do modelo e dos atributos. Também com o painel direito recolhido | ⬜ |

## Encontros JxJ e a aba Histórico (01/12/2026, R39)

Pedido de 01/12/2026: uma tela com os jogadores inimigos com quem você lutou, quantas vezes matou e morreu para cada um. Decisão do usuário: junto das runs de masmorra. A aba "Runs de masmorra" virou **Histórico**, com duas visões (Masmorras | JxJ); `Kit.CharacterPage` passou a aceitar visões de partes diferentes na mesma página. **Arquivo novo** (`Hub/Encounters.lua`): **reiniciar o jogo**. O cliente não dá registro de combate, então a contagem vem do que ele dá (ver R39-03 a R39-05). Mockup: `masmorra.html` (as duas visões).

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R39-01 | Visão JxJ | Janela do personagem > aba Histórico (o arco com ampulheta) > JxJ, no topo: "Este personagem" (alterna com "Todos os personagens", somados por inimigo), o resumo "N inimigos · você matou X · você morreu Y" e uma linha por inimigo, o último encontrado primeiro: nome na cor da classe (com o reino se for de outro), embaixo nível, raça, classe e guilda; Matei (verde), Morri (vermelho), Lutas, Último. Mouse: a dica com tudo, as mortes do seu grupo e o primeiro e o último encontro (data e zona). O medalhão mostra as espadas do JxJ. Também abrem: `/foui pvp` ou `/foui jxj` (com ela aberta, fecha), menu do minimapa > Encontros JxJ, Opções > Personagem > Encontros JxJ > "Abrir os encontros JxJ". Painel recolhido: "Lutas" sai | ⬜ |
| R39-02 | Aba Histórico | A aba de masmorras se chama "Histórico" (dica: runs de masmorra e jogadores inimigos); no topo, Masmorras | JxJ. Trocar de visão muda a dica e o medalhão. Fechar e reabrir pelo marcador volta na última visão; o link "Histórico" do painel da masmorra, `/foui map historico` e o menu > Runs de masmorra abrem direto em Masmorras | ⬜ |
| R39-03 | Lutas | Com um inimigo da outra facção mirando você numa luta (ou no seu alvo e em combate): quando a luta acaba (sai de combate), ele aparece com "Lutas" 1. Um jogador da sua facção, um duelo ou um inimigo só visto de passagem, fora de luta, não entram | ⬜ |
| R39-04 | Matei | Dar o golpe final num inimigo da outra facção: "Matei" +1. Se outro do grupo der o golpe final, "Matei" não muda e a dica diz "Seu grupo matou: N". Anotar se algum abate seu não contou (por exemplo, numa batalha, onde o jogo pode esconder quem é cada unidade) | ⬜ |
| R39-05 | Morri | Morrer para um inimigo da outra facção: "Morri" +1 nele (vem do golpe final do recapitular do jogo, o mesmo do Registro da morte). Se o assassino não foi visto na sessão (alvo, mouse ou placa de nome), a morte não conta: anotar se acontecer. Morrer para um NPC (guarda) não conta | ⬜ |
| R39-06 | Desligar e `/foui debug` | Opções > Personagem > Encontros JxJ > "Guardar os encontros JxJ" desligado: lutas, abates e mortes não entram mais. `/foui debug` mostra "pvp enemies N" na linha "Saved" | ⬜ |

## MapUtils 1.10.1 (03/12/2026, R40)

Dados do mapa atualizados do MapUtils 1.10.0 para o 1.10.1 (skill `foui-maputils-sync`). Só arquivos alterados: `/reload` basta. O conversor mudou em três pontos: a posição `forever` de uma entrada pode trazer um nome próprio; as entradas que se chamam diferente da masmorra guardam o nome dela em `b` (`Map/Points.lua` usa para achar as runs); e as missões iniciadas por item (drop, masmorra, mundo, vendedor), novas no MapUtils, ficam de fora, porque o nosso mapa não sabe dizer de onde vem o item.

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R40-01 | Entradas de masmorra | Desolace: três pinos de Maraudon (entrada roxa, entrada laranja e a caverna, esta com o ícone de caminho). Com uma run de Maraudon no Histórico, a dica de qualquer um dos três mostra a melhor e a última run. Conferir também as posições novas no Forever: Stratholme (as duas) e Naxxramas, Gnomeregan (mais o caminho), Mortamina (mais o caminho), Escavação dos Pântanos (mais o caminho), Profundezas Negras, Ahn'Qiraj e Cavernas Ígneas | ⬜ |
| R40-02 | Quem dá missão | Com "Quem dá missões" ligado: os "!" continuam só em NPCs e objetos (nenhum pino com nome de item, como "Aged Envelope"). Alguns NPCs mudaram um pouco de lugar ou ganharam missões (ex.: Swart, Zjolnir) | ⬜ |

## Mapa da masmorra com o MapUtils (05/12/2026, R41)

Pedido de 05/12/2026: os mapas de masmorra também puxam do MapUtils. Ele virou a terceira fonte de `tools/convert_dungeons.py` (skill `foui-dungeonmaps-sync`), sobre a mesma arte (a do jogo nas clássicas, a do DungeonJournal nas do Forever): entradas (várias por masmorra), passagens entre andares, missões dadas e entregues lá dentro e o lugar dos chefes que o OpenMap e o DungeonJournal deixavam sem pino (fora a "fila de estacionamento" do MapUtils, os chefes que ele ainda não posicionou). O Sunken Temple ganhou os quatro andares desenhados pelo MapUtils (Santiago Reyes). **Arte nova** (`Map/Media/Dungeons/MapUtils_220_*.tga`): **reiniciar o jogo**. Ficaram de fora os itens e marcadores do MapUtils e os NPCs que não estão nas nossas listas.

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R41-01 | Chefes com lugar | Shadowfang Keep: Rethilgore, Razorclaw, Fenrus, Nandos, Arugal e Odo agora têm pino no andar deles (antes só 2 de 10). Também Zul'Farrak (Sergeant Bly, Ruuzlu, Nekrum, Sezz'ziz), Stratholme (Malor, Willey, Galford, Crimson Hammersmith, Rivendare), Blackrock Depths (Anub'shiah, Moira), Deadmines (Sneed's Shredder), Blackfathom Deeps (Lorgus Jett), Razorfen Downs (Plaguemaw) e Dire Maul (Pusillin). Blackrock Spire continua como antes (o MapUtils também não sabe onde ficam) | ⬜ |
| R41-02 | Sunken Temple | Cinco andares agora: o do jogo e os quatro desenhados (Entrance, Hall of the Cursed, The Pit of Refuse, Hall of Serpents), com "Arte do mapa: Santiago Reyes" embaixo à esquerda nesses quatro. Os seis trolls no Hall of the Cursed, Atal'alarion no Pit of Refuse; Morphaz & Hazzas, Ogom e Dreamscythe & Weaver no andar do jogo. Na lista, os andares entre parênteses | ⬜ |
| R41-03 | Entradas | As masmorras clássicas ganharam o pino de entrada (antes só as do Forever), menos Blackrock Spire e as duas de Ahn'Qiraj. Uldaman, Stratholme, Maraudon e Dire Maul têm mais de uma; Scarlet Monastery uma por ala. Dica: "Entrada da masmorra" | ⬜ |
| R41-04 | Passagens | Pinos de caminho com o número do andar ao lado (Shadowfang Keep, Gnomeregan, Blackfathom Deeps, Blackmaw Hold, Dalaran...). Dica "Passagem para: <andar>"; clique: o mapa vai para esse andar. O pino de chefe fica por cima quando os dois se tocam | ⬜ |
| R41-05 | Missões | "!" (dada aqui) e "?" (entregue aqui) nas masmorras com missão lá dentro (Gnomeregan, Razorfen Downs, Scarlet Monastery, Sunken Temple, Blackfathom Deeps, Blackmaw Hold, Dalaran...). Dica: nome da missão em português (quando o jogo souber) e se é dada, entregue ou já feita. Feita: o pino fica apagado, também logo depois de entregar com o mapa aberto | ⬜ |
| R41-06 | Masmorras do Forever | Mesmas entradas de antes; Blackmaw Hold e Dalaran ganharam passagens e missões. Nada fora do lugar nos chefes | ⬜ |

## Bússola no minimapa (05/12/2026, R42)

Pedido de 05/12/2026: o minimapa quadrado escondia a bússola redonda do jogo. Agora N, L, S e O ficam dentro das bordas do mapa (o norte em amarelo), em `Map/Minimap/Core.lua` (`MiniMap:ApplyCompass`). Opção "Bússola (N, L, S, O)" em Opções > Minimapa, abaixo de "Minimapa quadrado" (ligada por padrão). Com "Girar minimapa" do jogo ligado, as letras correm pela borda do quadrado conforme o personagem vira. As coordenadas do minimapa subiram um pouco para não cobrir o S. Só arquivos alterados: `/reload` basta.

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R42-01 | Letras | Minimapa quadrado: N em cima (amarelo), L à direita, S embaixo, O à esquerda, no meio de cada borda, legíveis sobre o terreno e sem encostar nos botões dos cantos | ⬜ |
| R42-02 | Coordenadas | Com "Coordenadas no minimapa" ligado (e sem o MapUtils): o texto fica logo acima do S, sem cobrir. Desligando a bússola, ele volta para perto da borda | ⬜ |
| R42-03 | Opção | Desligar "Bússola" some com as letras na hora; religar traz de volta. Com "Minimapa quadrado" desligado (depois do `/reload`), nada nosso: só a bússola redonda do jogo | ⬜ |
| R42-04 | Girar minimapa | Interface > "Girar minimapa" ligado: virando o personagem, as letras correm pela borda (olhando para o leste, o L fica em cima). Desligado: voltam ao lugar e ficam paradas | ⬜ |
| R42-05 | Tamanho | Mudar "Tamanho do minimapa" (escala) e o tamanho no Modo de Edição: as letras continuam no meio das bordas | ⬜ |

## Itens e objetivos de missão nos mapas de masmorra (13/12/2026, R43)

Pedido de 13/12/2026: os pinos de objetivo e de item do MapUtils (1.10.40 e 1.10.42, os de Maraudon). `tools/convert_dungeons.py` leva os tipos `item` e `objective` para `objects` de cada masmorra e, os de fora das instâncias, para `ns.DungeonWorldPins` (por zona). As missões de cada item vêm das listas do MapUtils (`ITEM_PIN_QUESTS` e `QUESTITEMS`). Entraram 25 em 7 masmorras (Maraudon, Uldaman, Zul'Farrak, Ruínas de Lordaeron, Krol'dok...) e 5 em 2 zonas (Desolação, Sertões). Regras de visibilidade iguais às do MapUtils (`Map/DungeonMap.lua`). Só arquivos alterados: `/reload` basta.

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R43-01 | Objetivo na masmorra | Com "Vyletongue Corruption" no registro, em Maraudon, abrir o mapa no andar 1: quatro ícones de erva (20 px, sem moldura). Dica: "Vyletongue Corruption" e "Missão: ...". Com a missão pronta para entregar, somem. Sem a missão, não aparecem | ⬜ |
| R43-02 | Item na masmorra | Com a missão dos Khans (7067) no registro: Gem of the Fourth/Fifth Khan em Maraudon, com a dica do item do jogo, "Missão: ..." e "Com um inimigo que patrulha". Sem a missão, não aparecem | ⬜ |
| R43-03 | Item que inicia missão | Ruínas de Lordaeron / Krol'dok: Crest of Lordaeron e Krol'dok Moulding aparecem sempre (iniciam missão). Krol'dok: a dica diz "Dropped by Tunk". Missão já entregue: o ícone fica cinza e apagado | ⬜ |
| R43-04 | Fora da masmorra | Mapa-múndi em Desolação, com a missão dos Khans ou a da Corrupção no registro: as gemas 1-3 e o Filled Cerulean Vial ("Use: Vyletongue Corruption"). Nos Sertões, com a missão 93604: o caldeirão perto de Razorfen Downs. Também no minimapa ao passar perto. Desligando "Entradas de masmorras e raides" em Opções > Mapa, somem | ⬜ |
| R43-05 | Atualização | Pegar ou abandonar a missão com o mapa aberto: os pinos aparecem ou somem em menos de um segundo, no mapa da masmorra e no mapa-múndi | ⬜ |

## Janela de guilda própria (13/12/2026, R44)

Pedido de 13/12/2026: refazer a tela de guilda. A janela do jogo, mesmo vestida, era um navegador de comunidades com a guilda dentro. Agora a guilda tem janela própria, a parte nova `Guild/` (`Core.lua`, `Window.lua`, `Settings.lua`; mockup em `docs/interfaces/guilda.html`). Quando a Guilda e Comunidades do jogo abre na guilda (J, micromenu, link), ela some na hora e abre a nossa; J de novo fecha. Comunidades, registro, controle, recrutamento, benefícios e preferências ficam na janela do jogo, pelo link "Janela do jogo" (com a skin de `Blizzard/Guild.lua`). Opções em Social > Guilda. **Reiniciar o jogo** (arquivos novos no TOC).

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R44-01 | Troca de janela | J abre a nossa janela, sem piscar a do jogo; J fecha. Micromenu > Guilda: o mesmo. Esc fecha. `/foui guild` abre e fecha. Sem guilda (num alt): J abre a do jogo e `/foui guild` diz "Você não está numa guilda" | ⬜ |
| R44-02 | Janela do jogo | "Janela do jogo" na barra de título: a nossa fecha e abre a do jogo, vestida, na guilda, e ela fica aberta (não troca). Fechar a do jogo e apertar J: volta a nossa. Na do jogo, clicar numa comunidade fica nela | ⬜ |
| R44-03 | Barra de título | O nome da guilda em dourado e o seu posto em cinza; "16 / 152 online" na caixinha (dica: quem está online por classe, na cor); o medalhão com o ícone de guilda; o título não passa por cima da caixinha | ⬜ |
| R44-04 | Mensagem do dia | Faixa no topo de todas as páginas, com a marca dourada e até 2 linhas. Dica com o texto inteiro. Clique: abre o diálogo para copiar, só o link do Discord quando houver. "Editar" só para quem pode; salvar troca a faixa. No pé da faixa, o filete com as cores das classes online | ⬜ |
| R44-05 | Membros | Lista de quem está online, ordenada por posto. "Desconectados" mostra o resto depois (apagado, ícone cinza, "Visto" com 5 h / 3 d / 1 mês). A busca acha por nome, sobrenome, zona, posto, nota e classe, sem acento ("joao" acha "João"). Clique no cabeçalho ordena, de novo inverte, com a seta dourada. A contagem "14 de 152" acompanha. **Anotar** se "Visto" vier vazio: o cliente não tem `GetGuildRosterLastOnline` | ⬜ |
| R44-06 | Larguras | Arrastar o canto para estreitar a janela: as colunas saem na ordem Nota, Visto, Zona, sem cortar o nome. Alargar: voltam. Abrir a ficha: a Nota sai | ⬜ |
| R44-07 | Ficha | Clique num membro: a ficha à direita (classe, nível, posto, onde está ou quando foi visto, notas). "Sussurrar" abre o sussurro no chat (nome com sobrenome e acento funcionando), "Convidar para o grupo" convida; os dois cinza com o membro fora do jogo. Promover, Rebaixar e Remover só para quem pode (Remover pede confirmação). Editar a nota salva e a lista atualiza em poucos segundos | ⬜ |
| R44-08 | Menu | Botão direito numa linha (ou em "Online agora"): título com o nome, sussurrar, convidar, copiar nome, notas e ações de posto, só o que cabe. Nenhum "ação bloqueada" ao usar | ⬜ |
| R44-09 | Chat | Aba Chat: as últimas mensagens da guilda (hora, nome na cor da classe, texto claro). Mensagem nova aparece na hora; Enter envia e a caixa continua com foco; Esc sai. Clicar no nome abre o sussurro. Quem é oficial vê as abas Guilda e Oficiais e escreve em cada uma. Depois de abrir, o aviso de não lido some do micromenu. Numa masmorra, anotar o que aparece (o jogo pode esconder as linhas) | ⬜ |
| R44-10 | Online agora | À direita do chat: quem está online, por posto; ponto laranja ou vermelho para ausente ou ocupado; clique sussurra | ⬜ |
| R44-11 | Página Guilda | Informações da guilda inteiras com rolagem; "Editar" (quem pode) troca por uma caixa com Salvar e Cancelar. "Quem joga o quê": resumo e uma barra por classe (apagada = todos, forte = online). Notícias embaixo, ou "Nenhuma notícia da guilda" | ⬜ |
| R44-12 | Opções | Social > Guilda: desligar "Nossa janela de guilda" faz J abrir a do jogo; o tamanho muda a escala na hora; "Voltar a janela..." recoloca no centro | ⬜ |
| R44-13 | Desempenho | `/foui cpu` com a janela fechada: a parte Guild quase zerada. Aberta na lista: um pedido a cada 15 s, sem travada ao rolar 150 membros | ⬜ |

## Correio próprio (13/12/2026, R45)

Pedido de 13/12/2026. A caixa de correio agora abre a janela própria `Mailbox/` (`Core.lua`, `Window.lua`, `Inbox.lua`, `Send.lua`, `Settings.lua`; mockup em `docs/interfaces/correio.html`).

A `MailFrame` do jogo fica aberta, invisível e sem mouse, porque o `OnHide` dela encerra o correio. "Janela do jogo" a devolve, com a skin de `Blizzard/Mail.lua`. `Hub/Mail.lua` só expõe os destinatários (`Mail.Recipients`/`FullName`/`IsFullName`/`Last`). Opções em Social > Correio. **Reiniciar o jogo** (arquivos novos no TOC).

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R45-01 | Arquivos novos | **Reiniciar o jogo.** Abrir uma caixa de correio abre a janela "Correio" do ForeverUI, sem piscar a do jogo. As bolsas abrem como antes | ⬜ |
| R45-02 | Janela do jogo invisível | Com a nossa aberta, clicar e girar a roda do mouse no canto superior esquerdo da tela, onde ficava a do jogo: nada responde e a câmera gira normal. Nenhuma carta abre sozinha | ⬜ |
| R45-03 | Fechar | Fechar pelo X, por Esc e afastando-se da caixa: a janela fecha e o correio encerra. Reabrir na caixa funciona. Nenhuma "ação bloqueada" | ⬜ |
| R45-04 | Janela do jogo | "Janela do jogo" na barra de título: a do jogo aparece com a skin, clicável, e o correio continua aberto. `/foui mail` volta para a nossa; a do jogo some sem fechar o correio | ⬜ |
| R45-05 | Lista | Todas as cartas numa lista, sem páginas de 7.<br>• Cada linha: ícone com quantidade, remetente dourado sobre o assunto, dias restantes (laranja abaixo de 3 d, vermelho e em horas abaixo de 1 d), ouro, COD em vermelho e "xN" itens.<br>• Carta lida fica apagada.<br>• Com mais de 50 cartas no servidor, "N de M" aparece no título e na barra, com a dica | ⬜ |
| R45-06 | Busca e filtros | A busca acha por remetente e assunto, sem acento. Os filtros Ouro, Itens, Leilão e Não lidas valem um de cada vez; clicar no aceso apaga. **Anotar** se "Leilão" pega as cartas da casa de leilões | ⬜ |
| R45-07 | Carta aberta | Clique numa carta abre à direita: remetente, prazo (apagada ou volta ao remetente), assunto e texto com rolagem. A nota de leilão mostra vendido, comprador, preço, depósito, taxa e recebido. A carta passa a lida | ⬜ |
| R45-08 | Pegar | • Clique num anexo pega o item; Shift-clique põe o link no chat.<br>• "Ouro anexado" pega o ouro.<br>• "Pegar" pega tudo da carta, um a um.<br>• Carta COD pergunta "pagar X para Y?" e paga; sem ouro bastante, avisa no chat.<br>• Shift-clique numa linha da lista pega a carta inteira | ⬜ |
| R45-09 | Responder, Devolver, Apagar | • Responder abre Enviar com o remetente e "Re: assunto", com o foco no texto.<br>• Carta de jogador: "Devolver" com confirmação.<br>• Carta do leilão ou de NPC: "Apagar" com confirmação, que avisa o que ainda está anexado | ⬜ |
| R45-10 | Pegar tudo | Com várias cartas, um clique pega ouro e itens de todas, uma a uma. O botão vira "Parar" e a barra mostra "Pegando... N".<br>• Pula COD e cartas de GM, com uma linha no chat dizendo quantas.<br>• Com a bolsa cheia, para e avisa.<br>• No fim: "Correio: recebido Xo Yp e N itens ([item] xN, ...)".<br>• "Parar" interrompe e mostra o resumo | ⬜ |
| R45-11 | Enviar: nome | Na página Enviar, o último destinatário vem preenchido e selecionado. A seta lista seus personagens e os recentes. Só o primeiro nome: aviso laranja e Enviar apagado. O primeiro nome de um personagem seu vira o nome completo ao sair da caixa | ⬜ |
| R45-12 | Enviar: anexos | • Soltar um item num espaço anexa; botão direito no espaço devolve.<br>• Com a página aberta, **botão direito num item da bolsa anexa** (bolsa do ForeverUI e do jogo).<br>• O assunto recebe o nome do primeiro item.<br>• Item não reembolsável mostra o aviso do jogo | ⬜ |
| R45-13 | Enviar: ouro e COD | • "Enviar ouro" com valor avisa se passar do seu ouro.<br>• "Cobrar (COD)" só fica ativo com itens; acima de 10.000 de ouro, avisa.<br>• A postagem e "Você tem" aparecem no pé.<br>• Enviar limpa a página e mostra "Correio: enviado para X" no chat. O teclado não fica preso: andar com WASD funciona | ⬜ |
| R45-14 | Opções | Social > Correio:<br>• desligar "Nossa janela de correio" com a caixa aberta passa para a do jogo sem fechar o correio, e da próxima vez abre a do jogo;<br>• o resumo no chat liga e desliga;<br>• o tamanho e "Voltar a janela" funcionam | ⬜ |
| R45-15 | Desempenho | `/foui cpu` com a janela fechada: a parte Mailbox fica quase zerada. Pegar tudo com 50 cartas não trava | ⬜ |

## Janela de amigos própria (13/12/2026, R46)

Pedido de 13/12/2026. No Forever, a janela social do jogo é a `Blizzard_SocialUI` (`SocialUIFrame`), no lugar da `FriendsFrame`. Agora amigos, aliados recentes, pedidos de amizade e ignorados têm janela própria, na parte nova `Friends/` (`Core.lua`, `Window.lua`, `Settings.lua`; mockup em `docs/interfaces/amigos.html`).

Quando a janela social do jogo abre numa dessas páginas (O, micromenu, teclas, a lista de ignorados), ela some na hora e a nossa abre na página pedida; O de novo fecha. A Raide, o Entrar rápido e o Recrute um amigo ficam na janela do jogo, pelo link "Janela do jogo" (com a skin de `Blizzard/Social.lua`). Opções em Social > Amigos. **Reiniciar o jogo** (arquivos novos no TOC).

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R46-01 | Troca de janela | **Reiniciar o jogo.**<br>• O abre a nossa janela sem piscar a do jogo; O de novo fecha.<br>• Micromenu > Social faz o mesmo.<br>• Esc fecha.<br>• `/foui friends` abre e fecha.<br>• A tecla de Raide (ou `/raidinfo`) abre a do jogo, na Raide, e fecha a nossa se estiver aberta | ⬜ |
| R46-02 | Janela do jogo | "Janela do jogo" na barra de título fecha a nossa e abre a do jogo, vestida, na mesma página (ou com a lista de ignorados ao lado). Ela fica aberta, sem troca. Fechar a do jogo e apertar O volta a nossa. **Anotar** qualquer "ação bloqueada" | ⬜ |
| R46-03 | Barra do Battle.net | Faixa no topo de todas as páginas:<br>• o ponto e o menu de status (Disponível, Ausente, Ocupado, Aparecer offline); trocar muda o ponto e o que os amigos veem;<br>• o seu BattleTag em dourado; o clique abre um diálogo para copiar;<br>• a sua mensagem; um clique na faixa ou em "Editar" abre um diálogo, e salvar troca a faixa.<br>Sem Battle.net, só aparece a frase de indisponível | ⬜ |
| R46-04 | Amigos | Uma lista só, com "Online (n)" e "Desconectados (n)" em dourado e os amigos do jogo e do Battle.net juntos.<br>• Amigo do Battle.net no jogo: o personagem na cor da classe e o BattleTag em cinza.<br>• Fora do jogo: o nome da conta, o ícone provisório e o jogo ou app em ciano na coluna Onde.<br>• "ausente"/"ocupado" depois do nome.<br>• Desconectados apagados ("Visto há 3 d" para o Battle.net); desmarcar "Desconectados" some com a seção.<br>• A busca acha nome, BattleTag, zona, nota e classe sem acento, e a contagem acompanha.<br>**Anotar** se os amigos do jogo (não Battle.net) não aparecerem: o cliente pode ter o sistema antigo desligado | ⬜ |
| R46-05 | Larguras | Estreitar a janela: as colunas saem na ordem Nota, Onde, Nível, sem cortar o nome. Com a ficha aberta, a Nota sai | ⬜ |
| R46-06 | Ficha | Clique num amigo abre a ficha à direita: ícone, nome, nível e classe, BattleTag ou "Amigo no jogo", onde está, nota e a mensagem dele.<br>• "Sussurrar" abre o sussurro certo: Battle.net pelo Battle.net, e nome com sobrenome e acento funciona.<br>• "Convidar para o grupo" só aparece para quem está neste jogo.<br>• "Editar" salva a nota, e a lista atualiza.<br>• Copiar nome / BattleTag abre o diálogo.<br>• "Remover" pede confirmação e tira da lista | ⬜ |
| R46-07 | Menu | Botão direito numa linha: título, sussurrar, convidar, nota, copiar e remover, só o que cabe. Nenhuma "ação bloqueada" | ⬜ |
| R46-08 | Adicionar amigo | "Adicionar amigo":<br>• com um BattleTag (Nome#1234), envia um pedido do Battle.net;<br>• com o nome completo de um personagem, envia como amigo do jogo;<br>• o chat confirma "Pedido enviado para ...".<br>**Anotar** o que o jogo responde em cada caso | ⬜ |
| R46-09 | Aliados recentes | Aba Aliados recentes: quem jogou com você (online primeiro, depois fixados, depois o mais recente), o que fizeram juntos e há quanto tempo.<br>• Na primeira abertura aparece "Perguntando ao servidor..." e a lista chega.<br>• Um clique abre o menu: sussurrar, convidar, adicionar como amigo, nota, fixar/soltar e copiar.<br>**Anotar** se a aba disser que não existe neste cliente | ⬜ |
| R46-10 | Pedidos | Com um pedido de amizade pendente, o número aparece em ciano no marcador. Na aba: o nome, "há X", e Aceitar e Recusar na linha. O pedido some; aceitar põe a pessoa na lista de amigos | ⬜ |
| R46-11 | Ignorados | Aba Ignorados:<br>• "Ignorar um jogador" pede o nome e põe a pessoa em "Jogadores ignorados"; "Deixar de ignorar" tira.<br>• Os bloqueados no Battle.net ficam em outra seção, com "Desbloquear".<br>• A tecla ou o menu do jogo que abre a lista de ignorados abre esta aba | ⬜ |
| R46-12 | Opções | Social > Amigos:<br>• desligar "Nossa janela de amigos" faz o O abrir a do jogo;<br>• o tamanho muda a escala na hora;<br>• "Voltar a janela..." recoloca a janela no centro | ⬜ |
| R46-13 | Desempenho | `/foui cpu` com a janela fechada: a parte Friends fica zerada (nenhum evento registrado). Com ela aberta, amigos entrando e saindo atualizam a lista sem travar | ⬜ |

## Janela de profissões própria (13/12/2026, R47)

Pedido de 13/12/2026. Abrir uma profissão do personagem agora mostra a janela própria `Crafting/` (`Core.lua`, `Window.lua`, `Level.lua`, `Settings.lua`; mockup em `docs/interfaces/profissoes.html`) no lugar da página de receitas da `ProfessionsFrame`.

A do jogo fica "estacionada" (alpha 0, escala 0,001), porque o `OnHide` dela fecha a profissão; o Mover do Hub deixa em paz uma janela estacionada. A visão geral, o link de profissão de outro jogador e a profissão da guilda abrem a do jogo, assim como "Janela do jogo". `Hub/Professions` expõe `Prof.ReadReagents` e `Guide:Suggestions()`, e o painel do guia some com a nossa aberta. Opções em Jogo > Fabricação. **Reiniciar o jogo** (arquivos novos no TOC).

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R47-01 | Arquivos novos | **Reiniciar o jogo.** Abrir Alfaiataria (ou outra) pela magia abre a janela do ForeverUI, com o ícone da profissão no medalhão e o nome no título. A do jogo não pisca nem aparece, e não fica nada clicável invisível no canto superior esquerdo da tela | ⬜ |
| R47-02 | Abas das profissões | No topo, uma aba por profissão com receitas e a barra perícia/máximo. Herborismo e Esfolamento não aparecem; Mineração só se a Fundição abrir receitas. Clicar noutra aba troca a profissão na mesma janela. **Anotar** "O jogo não abriu essa profissão daqui" ou "ação bloqueada" | ⬜ |
| R47-03 | Busca e filtros | A busca é sem acento ("tunica" acha "Túnica") e procura por nome, produto e reagente. Os filtros são Dá para fazer, Dá ponto e Na lista. As categorias recolhem com um clique, e a busca mostra todas | ⬜ |
| R47-04 | Lista | Cada receita aparece na cor de dificuldade, com "(n)" = quantas dá para fazer com as bolsas. Um ponto dourado marca as que estão na lista de compras. Shift-clique põe o link no chat | ⬜ |
| R47-05 | Receita | A receita escolhida mostra:<br>• ícone e nome na cor da qualidade, com a dica do item;<br>• "Requer: ..." em verde ou vermelho;<br>• a recarga, quando houver;<br>• os reagentes como "bolsas/precisa", em verde, amarelo (+N no banco) ou vermelho | ⬜ |
| R47-06 | Fabricar | • −, + e Máx. escolhem a quantidade, e Fabricar faz essa quantidade; Fabricar tudo faz o máximo.<br>• Durante: "Fabricando 3 / 10" na barra, com os botões apagados.<br>• No fim aparece "Pronto: 10", que some em cerca de 5 s | ⬜ |
| R47-07 | Interromper | Fabricar 10 e andar no meio: o jogo interrompe, e a barra diz "Você se mexeu: parou em x / 10". Repetir sem andar e conferir que não para sozinho entre um e outro | ⬜ |
| R47-08 | Encantamento | Um por vez. Aparece o aviso "Depois do clique, escolha o item a encantar", e depois o cursor de alvo | ⬜ |
| R47-09 | Lista de compras | "Adicionar à lista de compras" põe a quantidade na lista do Hub, e a janelinha da lista mostra os reagentes | ⬜ |
| R47-10 | Subir nível | O marcador Subir nível mostra as mesmas sugestões do guia do Hub.<br>• Um clique abre a receita.<br>• Shift ou Ctrl põem 1 ou 5 na lista.<br>• O painel do guia ao lado da janela do jogo não aparece com a nossa aberta | ⬜ |
| R47-11 | Fechar | X, Esc, `/foui craft` e o botão Profissões do micromenu fecham as duas janelas e a profissão. Abrir de novo funciona | ⬜ |
| R47-12 | Janela do jogo | "Janela do jogo": a nossa fecha e a do jogo aparece no lugar e no tamanho certos, com a profissão aberta e o guia do Hub ao lado. `/foui craft` volta para a nossa | ⬜ |
| R47-13 | Links e visão geral | Com a nossa aberta, clicar num link de profissão de outro jogador no chat: a do jogo aparece com a profissão dele. Repetir com a página "Profissões" (visão geral) do micromenu | ⬜ |
| R47-14 | Outros painéis e Mover | Com a nossa aberta, abrir a janela do personagem (C), o mapa e o grimório: abrem normalmente, e a de profissões não aparece.<br>Fechar a nossa e reabrir a do jogo pela visão geral: ela volta no lugar e na escala certos, sem ficar minúscula nem fora da tela.<br>Repetir com uma posição salva no Mover do Hub para a janela de profissões | ⬜ |
| R47-15 | Opções | Opções > Jogo > Fabricação: desligar devolve a janela do jogo. A escala e "voltar ao lugar" funcionam | ⬜ |
| R47-16 | Desempenho | `/foui cpu` com a janela fechada não mostra Crafting rodando | ⬜ |

## Casa de leilões própria (13/12/2026, R48)

Pedido de 13/12/2026. O leiloeiro agora abre a janela própria `Auction/` (`Core.lua`, `Window.lua`, `Buy.lua`, `Sell.lua`, `Mine.lua`, `Tooltip.lua`, `Settings.lua`; mockup em `docs/interfaces/leilao.html`). O cliente usa o modelo moderno (`C_AuctionHouse`, com mercadorias e itens).

A `AuctionHouseFrame` fica aberta e invisível (alpha 0, escala 0,001), porque o `OnHide` dela fecha o leiloeiro. "Janela do jogo" a mostra, com a skin de `Blizzard/AuctionHouse.lua`. O preço aprendido aparece na dica dos itens. Opções em Jogo > Casa de leilões. **Reiniciar o jogo** (arquivos novos no TOC).

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R48-01 | Arquivos novos | **Reiniciar o jogo.** Falar com um leiloeiro abre a janela "Casa de Leilões" do ForeverUI, e a do jogo não aparece. Clicar onde a do jogo ficaria não pega nada, nem dica de item | ⬜ |
| R48-02 | Fechar | Fechar pelo X, por Esc e andando para longe: a nossa fecha e o leiloeiro também (falar de novo reabre). Nenhum erro | ⬜ |
| R48-03 | Janela do jogo | • "Janela do jogo" na barra de título: a do jogo aparece como sempre, com a skin, e a nossa fecha.<br>• O link "ForeverUI" na do jogo (ou `/foui ah`) volta para a nossa.<br>• Com o mover de janelas ligado, abrir a ficha do personagem (C) com a nossa aberta: a do jogo continua invisível | ⬜ |
| R48-04 | Comprar | Buscar "tecido" (Enter ou Buscar).<br>• A barra de título diz "Buscando..." e depois "N itens".<br>• As colunas Item / Qtd / Menor preço ordenam pelo cabeçalho, com o menor preço primeiro.<br>• "Mais" só aparece com resultados em partes.<br>• O botão das categorias esconde e mostra a coluna; escolher uma categoria busca nela | ⬜ |
| R48-05 | Recentes e favoritos | • Recentes lista as últimas buscas.<br>• Favoritos busca os favoritos do jogo.<br>• Botão direito num resultado põe ou tira o item dos favoritos.<br>• Shift-clique põe o link no chat | ⬜ |
| R48-06 | Comprar mercadoria | Clique numa mercadoria mostra os leilões dela (preço unitário, total, tempo), "Voltar" e "Visto: X (há N d)".<br>• Clique numa linha muda a quantidade para tudo até aquele preço; "Máx" e o total também.<br>• Comprar abre o diálogo com o total cotado pelo servidor; confirmar compra, cancelar não compra nada.<br>**Anotar** se a compra falhar por demorar no diálogo (a cotação expira) | ⬜ |
| R48-07 | Comprar item | Clique num item (equipamento): escolher um leilão e Comprar abre o diálogo com o arremate; confirmar compra. Sem arremate, o botão diz "Dar lance" | ⬜ |
| R48-08 | Vender | A lista das bolsas mostra só o que pode ir ao leilão, com as mercadorias somadas.<br>• Escolher um item busca o preço e sugere o menor menos 1 cobre (1 prata se a casa não aceita cobre), ou o último preço visto.<br>• Depósito e total certos; a duração fica lembrada.<br>• "Pôr à venda" posta e diz "Leilão posto à venda." | ⬜ |
| R48-09 | Das bolsas | Com a nossa aberta, botão direito num item das bolsas vai para Vender com ele escolhido. Arrastar um item para a lista ou para o quadro também funciona | ⬜ |
| R48-10 | Aviso de preço | Pôr um item a um preço absurdo: se o jogo pedir confirmação, aparece o nosso diálogo (o do jogo some, pode piscar um quadro), e confirmar posta | ⬜ |
| R48-11 | Meus leilões | A lista mostra "Vendido" e o tempo, com as abas Leilões e Lances. Escolher um leilão e "Cancelar leilão": o diálogo diz o custo, e confirmar cancela | ⬜ |
| R48-12 | Limite do servidor | Buscar rápido várias vezes: enquanto o servidor ainda atende, a barra diz "A casa de leilões ainda está atendendo..." e nada é enviado | ⬜ |
| R48-13 | Preço na dica | A dica de um item já visto numa busca tem a linha "Leilão: X (hoje)". A opção em Jogo > Casa de leilões a desliga. "Esquecer os preços aprendidos" apaga tudo | ⬜ |
| R48-14 | Opção desligada | Com "Nossa janela de leilões" desligada, o leiloeiro abre a janela do jogo como antes, sem o link "ForeverUI" | ⬜ |
| R48-15 | Desempenho | `/foui cpu` com a janela fechada: nenhum custo de Auction | ⬜ |

## Profissões: visão geral própria e chance de ponto em barras (13/12/2026, R49)

Pedido de 13/12/2026, depois do primeiro teste do R47:
- A página "Profissões" (visão geral) ainda era a do jogo. Ao clicar numa profissão, a nossa abria noutro lugar da tela.
- A chance de ponto dependia só da cor.

Agora a visão geral é uma página da nossa janela (`Crafting/Overview.lua`, arquivo novo). Os marcadores são Profissões, Receitas e Subir nível. Trocar de profissão pelas abas não fecha nem reabre a nossa janela (`ns.OpenProfession` marca a troca; `Crafting/Core.lua`). Receitas, Subir nível e o detalhe da receita mostram a chance de ponto em três barras (3 sempre, 2 quase sempre, 1 raramente, nenhuma: não dá mais), além da cor. **Reiniciar o jogo** (arquivo novo no TOC).

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R49-01 | Visão geral | **Reiniciar o jogo.** K (ou micromenu > Profissões) sem profissão aberta abre a nossa janela no marcador Profissões, e a do jogo não aparece.<br>• As duas principais ficam em cartões em cima e as secundárias embaixo.<br>• Cada cartão tem ícone pintado, nome, nível (Aprendiz...), barra de perícia (laranja no máximo) e as magias.<br>K de novo fecha | ⬜ |
| R49-02 | Abrir receitas | Clicar no cartão de Couraria abre as receitas na mesma janela, **no mesmo lugar**, no marcador Receitas (com o ícone de Couraria). Esfolamento sem receitas não abre nada | ⬜ |
| R49-03 | Magias | Clicar no ícone ou no nome de uma magia (Pesca, Curtimento, Desencantar, fogueira) usa a magia. Arrastar uma magia a põe numa barra de ações. A dica é a da magia | ⬜ |
| R49-04 | Combate | Em combate, com a visão geral aberta: as magias não respondem (a dica do cartão diz "Fora de combate"), e a janela ainda move e fecha sem "ação bloqueada". Depois do combate, as magias voltam a funcionar | ⬜ |
| R49-05 | Esquecer | "Esquecer" num cartão principal pede confirmação e esquece a profissão. **Testar só se quiser perder a profissão**; senão, só abra a pergunta e cancele | ⬜ |
| R49-06 | Trocar de profissão | Nas receitas, clicar noutra profissão nas abas de cima troca as receitas sem a janela piscar, fechar ou mudar de lugar (sem o som de abrir e fechar) | ⬜ |
| R49-07 | Marcadores sem profissão | Na visão geral, sem profissão aberta, clicar em Receitas ou Subir nível abre a última profissão usada, já nessa página | ⬜ |
| R49-08 | Barras de chance | Nas receitas, à direita de cada linha: três barras laranja (sempre dá ponto), duas amarelas (quase sempre), uma verde (raramente) ou nenhuma acesa (cinza). O detalhe da receita mostra as mesmas barras antes de "Sempre dá ponto", e a dica da linha diz a chance por extenso. Subir nível também mostra as barras antes do nome | ⬜ |
| R49-09 | Profissão aberta atrás | Com as receitas abertas, clicar no marcador Profissões mostra a visão geral sem fechar a profissão. Clicar de novo no cartão dela volta às receitas na hora | ⬜ |

## Leilão: compra bloqueada (13/12/2026, R50)

Erro de 13/12/2026, no primeiro teste do R48: ao comprar, "[ADDON_ACTION_BLOCKED] O AddOn '!ForeverUI' tentou chamar a função protegida 'UNKNOWN()'" (x4). A chamada vinha de um `pcall` direto na função do jogo, que esconde o nome. A documentação deste cliente marca `StartCommoditiesPurchase`, `PlaceBid`, `PostItem`, `PostCommodity` e `CancelAuction` com `HasRestrictions`. A suspeita: o cliente não deixa um addon comprar, mesmo dentro do clique.

Agora as ações do leilão chamam o jogo pelo nome (`Act` em `Auction/Core.lua`). Se o jogo bloquear:
- a nossa janela avisa;
- desfaz a compra pendente;
- oferece abrir a janela do jogo para terminar por lá.

O registro de erros passa a guardar a pilha dos bloqueios (`Hub/Errors/Grabber.lua`), que mostra a linha do nosso código. `/reload` basta.

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R50-01 | Comprar mercadoria | Comprar uma mercadoria (erva, minério) pela nossa janela. Se der certo: "Comprado". Se o jogo bloquear: a barra diz "O jogo não deixa um addon fazer isso aqui", um diálogo dá o nome da função e "Janela do jogo" abre a do jogo. **Copiar o erro novo da janela de erros (com a pilha)** | ⬜ |
| R50-02 | Comprar item | O mesmo com um item (equipamento): arremate ou lance | ⬜ |
| R50-03 | Vender e cancelar | Pôr um item à venda e cancelar um leilão pela nossa janela: funciona, ou mostra o mesmo aviso com o nome da função | ⬜ |

## Painel da masmorra igual ao do DungeonJournal (14/12/2026, R51)

Comparado com o painel do DungeonJournal na Abismo Rocha Negra, o nosso mostrava 26 chefes e "8/26", e o dele 19. O nosso tinha uma vaga "Anel da Lei" com o número 5, mais os 6 lutadores do anel (que nunca ficavam marcados), a Moira e o raro Theldren (de evento de missão).

- **Conversor** (`tools/convert_dungeons.py`): passa a ler as marcações do DungeonJournal e gera em `Map/Data/DungeonMaps.lua` uma lista `panel` por masmorra, na ordem do journal. Um grupo vira um retrato só: o Anel da Lei, que é qualquer um dos 6 lutadores, e os 6 trolls do altar do Templo Submerso, que exigem todos (ou a queda de Atal'alarion ou de Jammal'an). Também marca `opt` (só depois de morto: Moira), `fa` (uma facção só) e `hide` (raro escondido). A lista `bosses` do mapa não muda.
- **Painel** (`Map/DungeonTracker.lua`, `Map/DungeonRun.lua`): mostra os retratos da lista `panel`. No Anel da Lei, aparece o retrato do lutador que alguém do grupo mirou, passou o mouse ou viu na placa ("?" antes). A dica diz quem pode lutar. Os chefes contam como no Histórico (os com encontro): a Abismo Rocha Negra dá 19. O resumo no mapa da masmorra usa a mesma conta.

`/reload` basta (nenhum arquivo novo).

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R51-01 | Retratos da Abismo Rocha Negra | Entrar na Abismo Rocha Negra: 19 retratos na ordem do DungeonJournal (Gerstahn, Roccor, Grebmar, Anel da Lei com "?", Loregrain...), sem Moira, e só Panzor em Raros. "Chefes" mostra x/19, como o painel do DungeonJournal | ⬜ |
| R51-02 | Anel da Lei | Mirar o lutador do anel: o "?" vira o retrato dele. Depois da luta, o retrato fica cinza com o visto. A dica do retrato lista os 6 lutadores | ⬜ |
| R51-03 | Moira | Matar a Moira (ou marcá-la no mapa com clique direito): o retrato dela aparece no fim, e "Chefes" não muda o total | ⬜ |
| R51-04 | Templo Submerso | No Templo Submerso: um retrato "Guardiões do altar" no lugar dos 6 trolls. Fica marcado quando os 6 caem ou quando Atal'alarion morre | ⬜ |
| R51-05 | Clique direito num grupo | Clique direito no Anel da Lei marca e desmarca. Clique esquerdo abre o mapa no anel | ⬜ |
| R51-06 | Mapa da masmorra | No mapa da masmorra, os números dos chefes e a lista continuam como antes. O resumo diz "chefes x/19" | ⬜ |

## Treinador: janela própria (14/12/2026, R52)

Primeira janela do `docs/PLANO-JANELAS.md` (item 1). Ao falar com um treinador de classe ou de profissão abre a nossa janela (`Trainer/`, arquivos novos): a lista nos grupos do "O que treinar" do grimório, busca, totais, "Treinar tudo" e "Aprender". A janela do jogo fica aberta e invisível atrás, porque fechá-la encerra a conversa. Isso agora é uma receita comum, `Kit.Conceal`/`Kit.Reveal` em `Blizzard/Window.lua`. Enquanto a nossa está aberta, os três filtros do jogo (disponível, indisponível, já aprendida) ficam ligados, e a escolha do jogador volta depois. O "Treinar tudo" da skin e o da janela são o mesmo código (`Training.TrainAll` em `Blizzard/Training/Core.lua`). A busca sem acento passou a ser `F.Fold` (`Core/Core.lua`). O treinador de ajudante continua sempre na janela do jogo. **Reiniciar o jogo** (arquivos novos no TOC). Mockup: `treinador.html`, cena "Nossa janela" (marcadores 16 a 27).

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R52-01 | Troca de janela | **Reiniciar o jogo.** Falar com o treinador da sua classe: abre a nossa janela (medalhão do "O que treinar", título com o nome do treinador e "N para aprender"), sem piscar a do jogo. Esc ou o X fecha a janela e a conversa (falar de novo reabre). Afastar-se do treinador fecha a nossa | ⬜ |
| R52-02 | Grupos | Os grupos aparecem na ordem Disponível agora, Falta um requisito, Próximos níveis, Mais adiante, Ensinadas por missão e Já aprendidas (este fechado). O +/- fecha e abre, e continua assim depois de `/reload`. À direita de cada grupo, o total. No topo, "Agora: X · Próximos 2 níveis: Y". Uma linha com requisito faltando mostra o ícone cinza e "Requer ..." em vermelho | ⬜ |
| R52-03 | Ensinadas por missão | No treinador da classe, o grupo "Ensinadas por missão" lista as magias da classe que uma missão ensina e que você ainda não tem, com "Missão" no lugar do preço (dica: a magia e "Ensinada por uma missão"). Num mestre de armas ou de montaria, o grupo não aparece | ⬜ |
| R52-04 | Aprender | Ao abrir, a primeira habilidade disponível vem selecionada (ciano). "Aprender" ensina essa e a seleção pula para a próxima disponível. Com dinheiro curto, o preço fica vermelho e "Aprender" desligado, com o motivo na dica. Shift+clique numa magia da classe põe o link no chat | ⬜ |
| R52-05 | Treinar tudo | "Treinar tudo" mostra o total e aprende tudo o que dá. A dica é a mesma do botão da skin. O botão da skin, na janela do jogo, continua funcionando igual (agora é o mesmo código) | ⬜ |
| R52-06 | Profissão | Num treinador de profissão: a barra de perícia ("Perícia: 75 / 150") aparece embaixo da busca. Aprender uma profissão nova pergunta antes, com o texto do jogo. Com as duas profissões já aprendidas, a profissão nova fica em "Falta um requisito" com o aviso do jogo | ⬜ |
| R52-07 | Janela do jogo | "Janela do jogo" na barra de título: a nossa fecha e a do jogo aparece com a skin, clicável, com a conversa aberta e **com os filtros que você usava** (se tinha desligado "Indisponível", continua desligado). `/foui trainer` volta para a nossa | ⬜ |
| R52-08 | Ajudante e opção | O treinador de ajudante (caçador) abre a janela do jogo. Com Opções > Jogo > Treinador > "Nossa janela de treinador" desligada, todo treinador abre a do jogo. Com a janela aberta, desligar a opção troca para a do jogo | ⬜ |
| R52-09 | Sem erro nem clique perdido | Com a nossa aberta, clicar no lugar onde a do jogo estaria (invisível, à esquerda) não seleciona nada nem aprende nada. Nenhum erro no capturador; `/foui taint` sem nada novo. `/foui cpu` com a janela fechada: nenhum custo de Trainer | ⬜ |

## Vendedor: janela própria (14/12/2026, R53)

Item 2 do `docs/PLANO-JANELAS.md`. Num vendedor abre a nossa janela (`Vendor/`, arquivos novos), com os marcadores Comprar e Recompra. Comprar tem todos os itens numa lista, busca, os filtros Posso usar, Sem as conhecidas e Melhorias, quantidade com Máx e "Comprar". Recompra lista o que foi vendido nesta sessão. O rodapé tem o dinheiro, "Vender lixo" e "Consertar"/"Guilda".

A janela do jogo fica aberta e invisível atrás (`Kit.Conceal`), porque fechá-la encerra a conversa e porque as bolsas só vendem com o clique direito enquanto ela está aberta. O lixo, o conserto e o "já conhecida" são os do Hub (`Hub/Bags/Merchant.lua` ganhou `Merchant:IsKnown` e `Merchant:RepairNow`). A melhoria é a do `Hub/Upgrade.lua`. **Reiniciar o jogo** (arquivos novos no TOC). Mockup: `vendedor.html`, cena "Nossa janela" (marcadores 14 a 27).

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R53-01 | Troca de janela | **Reiniciar o jogo.** Falar com um vendedor: abre a nossa janela (título com o nome do vendedor e "N itens"), sem piscar a do jogo, e as bolsas abrem como sempre. Esc ou o X fecha a janela e a conversa. Afastar-se fecha a nossa | ⬜ |
| R53-02 | Lista e filtros | Todos os itens numa lista, sem páginas: ícone com o tamanho do lote (água x5, flechas x200), nome na cor da qualidade, tipo e estoque embaixo, preço à direita (vermelho se não dá para pagar). "Posso usar" tira o que fica em vermelho no jogo. "Sem as conhecidas" tira receitas já aprendidas (que aparecem apagadas com "Já conhecida"). "Melhorias" deixa só equipamento com "+N%". Os filtros continuam ligados no próximo vendedor | ⬜ |
| R53-03 | Vender pelas bolsas | Com a nossa janela aberta, clique direito num item das bolsas **vende** como sempre, e ele aparece na Recompra | ⬜ |
| R53-04 | Comprar | Clicar num item: ele vai para a linha de baixo. − e + andam de lote em lote, o campo aceita digitar, "Máx" põe o que o dinheiro deixa, e "Total" acompanha. "Comprar" compra (20 águas = 4 lotes de 5). Botão direito num item compra um lote na hora. Shift+clique põe o link e Ctrl+clique prova | ⬜ |
| R53-05 | Confirmações | Um item pago com outro item ou moeda (marcas, fichas) pergunta antes, com o custo. Um item de 150 ouro ou mais também pergunta. Comida e flechas não perguntam | ⬜ |
| R53-06 | Recompra | O marcador Recompra mostra o que foi vendido, o último primeiro. Clicar compra de volta. Um item ainda reembolsável faz o jogo perguntar (a pergunta dele) | ⬜ |
| R53-07 | Lixo e conserto | "Vender lixo (N)" vende como o botão do Hub, com a mesma linha no chat. Num vendedor que conserta, "Consertar" mostra o custo e conserta. "Guilda" aparece quando a guilda pode pagar. Num vendedor que não conserta, os dois somem. O dinheiro no rodapé acompanha | ⬜ |
| R53-08 | Janela do jogo e opção | "Janela do jogo": a nossa fecha e a do jogo aparece com a skin, clicável, com a conversa aberta. `/foui vendor` volta para a nossa. Com Opções > Jogo > Vendedor > "Nossa janela de vendedor" desligada, o vendedor abre a do jogo. O Hub continua vendendo o lixo e consertando sozinho ao abrir (Shift pula) | ⬜ |
| R53-09 | Sem erro nem clique perdido | Clicar onde a do jogo estaria (invisível) não compra nada. Nenhum erro no capturador; `/foui taint` sem nada novo. `/foui cpu` com a janela fechada: nenhum custo de Vendor | ⬜ |

## Macros: janela própria (14/12/2026, R54)

Item 3 do `docs/PLANO-JANELAS.md`. `/macro`, o menu do jogo (Macros) e `/foui macros` abrem a nossa janela (`Macros/`, arquivos novos). A da conta e a do personagem ficam numa lista só, com busca pelo nome ou pelo texto e o filtro "Fora das barras". O editor é maior e tem:
- a contagem dos 255 caracteres;
- o ícone, com busca pelo nome das suas magias e itens;
- "Mover para o personagem / a conta", Apagar, Desfazer e Salvar.

Trocar de macro ou fechar salva o que mudou, como a janela do jogo. A janela do jogo some no quadro seguinte (ela não guarda conversa com NPC). Em combate o jogo recusa mudanças: o editor avisa e só lê. **Reiniciar o jogo** (arquivos novos no TOC). Mockup novo: `macros.html` (no índice, em "Bolsas e janelas próprias", junto com Treinador e Vendedor). Ficou de fora o destaque de cores no texto (o campo de edição do jogo mostraria os códigos de cor).

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R54-01 | Troca de janela | **Reiniciar o jogo.** `/macro` abre a nossa janela, sem piscar a do jogo. Menu do jogo (Esc) > Macros: o mesmo. `/foui macros` abre e fecha. Esc fecha | ⬜ |
| R54-02 | Lista | As macros da conta e do personagem numa lista, cada grupo com o cabeçalho e "n / 120" ou "n / 30" (também no título). Cada linha mostra o ícone, o nome e a primeira linha do texto (a dica mostra o texto inteiro). Busca por um pedaço do texto (`mouseover`) acha. "Fora das barras" deixa só as que nenhuma barra tem, e a linha mostra "Fora das barras" em âmbar. Pôr uma na barra (arrastando) tira a marca | ⬜ |
| R54-03 | Editar e salvar | Mudar o texto: aparece "Não salva" e "Salvar" acende. "Salvar" guarda, e Enter no nome também. "Desfazer" volta ao salvo. A contagem acompanha e para em 255. Renomear e salvar reordena a lista, e a seleção continua na mesma macro | ⬜ |
| R54-04 | Trocar de macro salva | Mudar o texto de uma e clicar em outra: a primeira fica salva (como no jogo), inclusive quando o nome novo muda a ordem. Fechar a janela com algo mudado também salva | ⬜ |
| R54-05 | Nova, apagar, mover | "+ Conta" e "+ Personagem" criam "Nova macro" e a selecionam. "Apagar" pergunta e apaga. "Mover para o personagem" leva a macro (com o que está no editor) para a outra lista e apaga a original. Com a lista cheia, uma linha no chat diz o limite | ⬜ |
| R54-06 | Ícones | Clicar no ícone: a grade aparece no lugar do texto, com o ponto de interrogação primeiro e o atual com filete ciano. Buscar "gelo" mostra os ícones das magias e itens com esse nome. Escolher um volta ao texto com o ícone novo ("Não salva"); "Salvar" guarda. O ponto de interrogação segue o `#showtooltip` | ⬜ |
| R54-07 | Arrastar | Arrastar a linha ou o ícone grande para uma barra de ações põe a macro lá | ⬜ |
| R54-08 | Combate | Em combate com a janela aberta: "Fora de combate: o jogo não deixa mudar macros agora", e Salvar, Apagar, Mover e os dois "+" desligam. Arrastar continua. Depois do combate, tudo volta | ⬜ |
| R54-09 | Janela do jogo e opção | "Janela do jogo" salva o que mudou e abre a do jogo com a skin. `/macro` com ela aberta não troca para a nossa enquanto ela estiver aberta. Com Opções > Jogo > Macros desligado, `/macro` abre a do jogo. Nenhum erro no capturador; `/foui taint` sem nada novo | ⬜ |

## Voo: os destinos ao lado do mapa (14/12/2026, R55)

Item 4 do `docs/PLANO-JANELAS.md`. No mestre de voo, a gaveta "Destinos" (`Map/FlightList.lua`, arquivo novo) fica à direita do mapa, da altura dele. Mostra onde você está e todo lugar para onde dá para voar agora, agrupado por zona e com os favoritos no topo, com o preço e o tempo. O tempo é o do `Map/FlightTimer.lua`, que agora expõe a estimativa: o seu último voo daquela rota (em ciano) ou a soma dos trechos. Tem busca. Mouse numa linha acende a rota no mapa, e o clique voa. A janela do jogo continua a do jogo (com a skin). Glifo novo `Theme/Media/star.tga` (gerado por `tools/make_ui_media.py`). **Reiniciar o jogo** (arquivos novos). Opção: Mapa > Informações > "Os destinos ao lado do mapa de voo". Mockup: `voo.html`, cena "Destinos ao lado do mapa" (marcadores 8 a 13).

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R55-01 | A gaveta | **Reiniciar o jogo.** Falar com um mestre de voo: à direita do mapa, "Destinos" com "N lugares", "Você está em ..." e os lugares por zona. Os sem voo daqui (cinza no mapa) não aparecem. Fechar o mapa fecha a gaveta | ⬜ |
| R55-02 | Tempo e preço | Cada lugar tem o preço (vermelho se faltar dinheiro) e o tempo. Uma rota que você já voou aparece em ciano (o seu tempo), as outras com a soma dos trechos, e "tempo desconhecido" quando falta um trecho. O tempo bate com o da dica do ponto no mapa | ⬜ |
| R55-03 | Rota e voo | Mouse numa linha: a rota acende no mapa e a dica do jogo aparece no ponto, como com o mouse no próprio ponto. Tirar o mouse volta às linhas de um salto. Clicar voa (e o letreiro do tempo de voo aparece, se ligado) | ⬜ |
| R55-04 | Favoritos e busca | A estrela põe o lugar em "Favoritos", no topo, e vale em outro personagem e em outro mestre de voo. A busca acha pelo lugar ou pela zona, sem acento | ⬜ |
| R55-05 | Opção | Mapa > Informações > "Os destinos ao lado do mapa de voo" desligado: a gaveta some na hora (com o mapa aberto) e não volta | ⬜ |

## Grimório: aba "Todas as magias" (14/12/2026, R56)

Item 5a do `docs/PLANO-JANELAS.md`. Uma segunda aba nossa no grimório, depois de "O que treinar" (`Blizzard/Training/All.lua`, arquivo novo). Ela abre uma página com todas as magias de todas as escolas (e do ajudante) numa lista sem páginas, separadas por cabeçalhos. Cada linha mostra o nível em que a magia foi aprendida, "Passiva", o custo e "Fora das barras" em âmbar. Tem busca e os filtros Fora das barras e Sem passivas. Arrastar põe a magia numa barra e Shift+clique põe o link. O clique não lança: os flyouts, o autocast do ajudante e os talentos continuam nas páginas do jogo. O `Blizzard/Training/Tab.lua` agora aceita várias páginas nossas (`Training.AddBookPage`), uma aberta por vez. Ícone da aba provisório (`char_skills`; pedido em `temp/prompts/icons/81-spellbook-all.md`). **Reiniciar o jogo** (arquivo novo). Mockup: `grimorio.html`, cena "Aba Todas as magias" (marcadores 12 a 18).

| ID | O que mudou | Como testar no jogo | Status |
|---|---|---|---|
| R56-01 | As duas abas | **Reiniciar o jogo.** Abrir o grimório (P): depois das abas do jogo, "O que treinar" e a nova (as ferramentas cruzadas, provisório). Clicar numa abre a página dela e apaga as abas do jogo; clicar na outra troca; clicar de novo, numa aba do jogo ou digitar na busca do jogo volta ao livro. A busca do jogo fica encurtada e não passa por baixo das nossas abas. "O que treinar" continua igual (R12/R35) | ⬜ |
| R56-02 | A lista | Todas as magias sob "Mago" (a classe), "Geral", profissões e "Ajudante" (com um ajudante), sem páginas. Cada linha tem o ícone, o nome e o grau, e embaixo "Nível N · custo". As passivas aparecem em cinza com "Passiva", e as ainda não aprendidas apagadas com "Ainda não aprendida · Nível N". O título diz quantas são | ⬜ |
| R56-03 | Fora das barras | Uma magia ativa que não está em nenhuma barra mostra "Fora das barras" em âmbar. Arrastá-la para uma barra tira a marca (num instante). O filtro "Fora das barras" deixa só essas. Uma magia que só está numa macro continua marcada (a dica do filtro avisa) | ⬜ |
| R56-04 | Busca, arrastar, link | A busca acha "gelo" em todas as escolas, sem acento. "Sem passivas" tira as passivas. Arrastar uma linha leva a magia ao cursor. Shift+clique põe o link no chat. A dica é a do jogo, mais a linha de ajuda. O clique simples não faz nada | ⬜ |
| R56-05 | Sem erro | Abrir e trocar as páginas em combate e fora dele, aprender uma magia com a página aberta (ela atualiza), trocar de especialização. Nenhum erro no capturador; `/foui taint` sem nada novo | ⬜ |

## Grimório: busca do livro e "Só o grau mais alto" (15/12/2026, R57)

Com as duas abas nossas, a busca do jogo passava por baixo da segunda: o jogo recalcula a largura dela (`ResizeSearchBox`, 70 px depois das abas dele) em várias ocasiões, e o nosso ajuste não vinha depois de todas. Agora vem (`Blizzard/Training/Tab.lua`). Na página "Todas as magias", a busca subiu para a linha do título e entrou o filtro "Só o grau mais alto" (`Blizzard/Training/All.lua`). Só `/reload`. Mockup: `grimorio.html`, marcadores 4, 13 e 14.

| # | O quê | Como testar | ✔ |
|---|---|---|---|
| R57-01 | Busca do livro | `/reload`, abrir o grimório (P): a busca do jogo começa depois da aba "Todas as magias", sem passar por baixo. Continua assim ao trocar de aba do livro, abrir as nossas páginas, maximizar e minimizar a janela, e depois de aprender uma magia | ⬜ |
| R57-02 | Busca da página | Em "Todas as magias", a busca fica à direita do título, e os três filtros na linha de baixo, sem cortar nada | ⬜ |
| R57-03 | Só o grau mais alto | Ligar: de Arma da Marca Gélida fica só o maior grau aprendido (Grau 4), e o mesmo nas outras magias com graus. Magias sem grau (Atacar, Racial, Passiva) continuam. Uma magia com nenhum grau aprendido mostra só o próximo a aprender. Junto com "Fora das barras": uma magia cujo maior grau está na barra não aparece, mesmo com os graus menores fora. O filtro continua ligado depois de `/reload` e em outro personagem (os outros dois voltam desligados) | ⬜ |

## Profissões: o cartão abre as receitas no primeiro clique (15/12/2026, R58)

Na visão geral, o primeiro clique num cartão abria a profissão (título e ícone trocavam), mas a janela ficava na visão geral: a janela do jogo reabre na página Profissões em que estava antes de ir para a da profissão, e isso era lido como um pedido da visão geral (`TakeBook` em `Crafting/Core.lua`). Agora, com uma profissão pedida pela nossa janela, a página Profissões do jogo é ignorada. **Não bastou (teste de 15/12):** a causa real era outra. Com uma profissão já aberta por trás (a janela do jogo estacionada, R49-09), a troca de profissão não fecha nem reabre a janela do jogo, e só a reabertura levava às receitas. Agora a troca pedida pela nossa janela mostra a página pedida também nesse caso (`Take` em `Crafting/Core.lua`). Só `/reload`.

| # | O quê | Como testar | ✔ |
|---|---|---|---|
| R58-01 | Primeiro clique | `/reload`, K: a visão geral. Clicar no cartão de Pesca (ou Couraria): abre direto nas receitas, no primeiro clique, sem a janela do jogo piscar | ⬜ |
| R58-04 | Com uma profissão aberta | Abrir as receitas de Primeiros Socorros, clicar no marcador Profissões (visão geral, o ícone de Primeiros Socorros na aba do lado) e clicar no cartão de Pesca: abre as receitas de Pesca no primeiro clique. Clicar no cartão de Primeiros Socorros (a que já estava aberta) também volta às receitas | ⬜ |
| R58-02 | Outra profissão | Das receitas de uma, voltar ao marcador Profissões e clicar no cartão de outra: abre as receitas dela no primeiro clique | ⬜ |
| R58-03 | K continua | Com a visão geral aberta, K fecha (como antes). Com as receitas abertas, K mostra a visão geral (R49-09) | ⬜ |

## Conversa: fecha quando o NPC abre outra janela (15/12/2026, R59)

Uma opção da conversa que abre o treinador, o vendedor, o mestre de voo, o banco e afins deixava a nossa janela de conversa aberta por cima (o jogo avisa que a interação continua, e ela esperava a próxima página). Agora ela fecha sozinha quando o jogo abre outra interação (`PLAYER_INTERACTION_MANAGER_FRAME_SHOW`, em `Blizzard/Dialogue/Core.lua`), sem encerrar a nova. Só `/reload`.

| # | O quê | Como testar | ✔ |
|---|---|---|---|
| R59-01 | Treinador | Falar com o treinador da classe e escolher "Ensine-me...": a conversa some e fica só a janela do treinador, que continua funcionando (aprender, Treinar tudo) | ⬜ |
| R59-02 | Outros | O mesmo num vendedor com conversa (estalajadeiro > "Quero ver suas mercadorias"), no mestre de voo e no banqueiro | ⬜ |
| R59-03 | Continua igual | Uma opção que leva a outra página de conversa ou a uma missão continua na mesma janela, sem piscar. Esc/"Até logo" fecha a conversa como antes | ⬜ |

## Profissões: o nome do reagente chega sozinho (15/12/2026, R60)

Um reagente que o jogo ainda não tinha carregado aparecia como "item 8152" até a próxima atualização (a dica já mostrava o nome certo). Agora a janela pede o item ao jogo e, quando o nome chega (`GET_ITEM_INFO_RECEIVED`, ouvido só enquanto falta algum nome), desenha de novo a receita e a página Subir nível (`ItemName` em `Crafting/Window.lua`). Só `/reload`.

| # | O quê | Como testar | ✔ |
|---|---|---|---|
| R60-01 | Nome do reagente | Logo depois de entrar no jogo, abrir as receitas e clicar em receitas com reagentes pouco comuns (Manto do Grande Vodu): se aparecer "item NNNN", em menos de um segundo vira o nome, na cor da qualidade, sem passar o mouse | ⬜ |
| R60-02 | Subir nível | O mesmo na página Subir nível ("falta ...") | ⬜ |

## Leilão: item de leilão comprado na janela do jogo (15/12/2026, R61)

O R50-02 respondeu: `C_AuctionHouse.PlaceBid` é protegida neste cliente (`ADDON_ACTION_BLOCKED` mesmo saindo do clique no nosso diálogo). Também não dá para usar o popup de arremate do jogo com os nossos dados. Agora "Comprar"/"Dar lance" num item (equipamento) não tenta mais: pergunta se abre a janela do jogo, que volta com o nome do item na busca dela (só o texto: a busca é o jogador quem dispara), e a compra é pelos botões do próprio jogo (`ns.BuyItem` em `Auction/Core.lua`). Mercadorias (ervas, minérios), vender e cancelar continuam pela nossa janela, à espera do resultado do R50-01 e do R50-03. Só `/reload`.

| # | O quê | Como testar | ✔ |
|---|---|---|---|
| R61-01 | Item | Na nossa janela, escolher um leilão de um equipamento e "Comprar": o diálogo "Comprar na janela do jogo" (título inteiro, sem reticências) explica e oferece "Janela do jogo". Aceitar: a janela do jogo aparece com o nome do item na busca. Enter, clicar no item, "Arrematar": compra, **sem erro no capturador** | ⬜ |
| R61-02 | Voltar | Depois da compra, o link "ForeverUI" na janela do jogo (ou `/foui ah`) volta para a nossa | ⬜ |

## Profissões: todas as profissões nas abas laterais (15/12/2026, R62)

Como na janela do jogo, a coluna da direita volta a ter uma aba por profissão do personagem com receitas: Profissões (visão geral), cada profissão (um clique abre as receitas dela; a aberta fica ciano) e, um pouco separada, Subir nível. As abas quadradas do topo saíram (a barra de perícia ocupa a linha) e a aba "Receitas" virou as abas das profissões (`FillTabs`/`OpenTab` em `Crafting/Window.lua`). Só `/reload`.

| # | O quê | Como testar | ✔ |
|---|---|---|---|
| R62-01 | Coluna | Abrir as profissões (K ou `/foui craft`): à direita, Profissões, uma aba por profissão com receitas (Couraria, Primeiros Socorros, Culinária...; coleta sem receitas não entra) e Subir nível um pouco abaixo | ⬜ |
| R62-02 | Abrir | Na visão geral, clicar na aba de uma profissão: abre as receitas dela no primeiro clique, a aba fica ciano e o título e a barra são dela. Clicar em outra profissão troca | ⬜ |
| R62-03 | Páginas | Com uma profissão aberta, Subir nível e Profissões trocam de página; a aba da profissão volta às receitas. A barra de perícia fica sozinha no topo, sem buraco à esquerda | ⬜ |
| R62-04 | Sem piscar | Com uma profissão já aberta antes (ex.: Couraria), voltar à visão geral e clicar no cartão de outra (Culinária), e depois na aba lateral de outra: a visão geral fica até as receitas novas chegarem e abre direto a clicada, **sem mostrar a anterior por um instante** (`ns.Awaited` em `Crafting/Core.lua`, `ShowWanted` em `Crafting/Window.lua`) | ⬜ |
| R62-05 | Som | Clicar no cartão de uma profissão na visão geral toca o mesmo som das abas laterais (o de aba do jogo) | ⬜ |
| R62-06 | Abre na visão geral | Abrir uma profissão, fechar e abrir de novo pela tecla (K) ou pelo micro botão: abre em **Profissões** (visão geral), não nas receitas da última. A janela do jogo reabre a última profissão por conta própria (`RecastSelectedProfession`); ela fica escondida sob a visão geral (`ShowParked` em `Crafting/Core.lua`). Lançar a magia da profissão (barra de ações, grimório) continua abrindo direto nas receitas | ⬜ |
| R62-07 | Esc | Numa profissão (receitas ou Subir nível), um Esc fecha tudo; na visão geral também. Depois, abrir de novo funciona normal | ⬜ |

## Leilão: de volta à janela do jogo, com o preço aprendido (15/12/2026, R63)

Decisão do usuário: a casa de leilões volta a ser a do jogo (com a skin). A nossa janela fica desligada por padrão (Jogo > Casa de leilões > "Nossa janela de leilões"; o código continua). Melhorias na do jogo (`Auction/Tooltip.lua`):
- o preço aprendido continua: as buscas na janela do jogo (lista de resultados, leilões de um item e de uma mercadoria) também ensinam o menor preço, como a nossa fazia;
- na dica de um item, "Leilão: preço (quando)", como antes;
- na venda, sob o botão Anunciar, "Visto: preço (quando)" do item posto à venda, ou "Ainda não visto nas suas buscas" (opção "Preço aprendido ao vender").

Só `/reload`.

| # | O quê | Como testar | ✔ |
|---|---|---|---|
| R63-01 | Janela do jogo | Falar com um leiloeiro: abre a janela do jogo (com a skin), sem a nossa e sem o link "ForeverUI" no topo | ⬜ |
| R63-02 | Aprende | Buscar algo na janela do jogo (ex.: "linho") e abrir um item: a dica do item nas bolsas passa a mostrar "Leilão: preço (hoje)" | ⬜ |
| R63-03 | Na venda | Aba Vender, pôr um item buscado antes: sob "Anunciar" aparece "Visto: preço (hoje)"; um item nunca buscado diz "Ainda não visto nas suas buscas". Trocar o item troca a linha. Anunciar funciona normal, **sem erro no capturador** | ⬜ |
| R63-04 | Opção | Desligar "Preço aprendido ao vender" (Jogo > Casa de leilões): a linha some; religar volta | ⬜ |

## Revisão com o EllesmereUI: banco, bolsas por tipo, barra lateral do chat e correções (16/12/2026, R64)

Revisão de todas as partes com o EllesmereUI como referência (só ideias: a licença dele reserva todos os direitos). O resumo, o que ficou de fora e as decisões pendentes estão em `ANALISE-ELLESMEREUI.md`; os relatórios por seção, em `revisao-2026-12-16/`. Os três pedidos:
- **Comprar compartimento no banco** pelo modelo de botão do próprio jogo (`BankPanelPurchaseButtonScriptTemplate`), sem desligar o addon;
- **Visão por tipo** nas bolsas e no banco (Equipamento, Consumíveis, Materiais, Receitas, Missão, Bolsas e munição, Diversos, Lixo, Livres), ligada por padrão, alternável por janela;
- **Barra lateral do chat**: Amigos, Copiar, Atalhos (o balão do jogo) e Opções. O botão de opções do minimapa vem escondido.

Mais 133 correções da revisão: bugs, taint, desempenho e padronização visual.

**Reiniciar o jogo** antes do roteiro: arquivos novos (`Hub/Bags/Categories.lua`, `Hub/ChatSidebar.lua`, `Hub/Media/bytype.tga`, `Hub/Media/copy.tga`, `Theme/Media/grip.tga`, `Theme/Media/cog.tga`).

### Banco e bolsas

| # | O quê | Como testar | ✔ |
|---|---|---|---|
| R64-01 | Banco, rodapé, com ouro | "Comprar espaço" acende sob o mouse, a dica mostra o custo e o texto novo; o clique abre a confirmação do jogo com o preço; "Sim" compra sem erro (nada em `/foui errors`, sem "ação bloqueada") | ⬜ |
| R64-02 | Banco, depois da compra | A barra de bolsas aparece com o espaço novo vazio; arrastar uma bolsa para ele: a bolsa entra e os espaços dela aparecem; o botão some quando não há mais o que comprar | ⬜ |
| R64-03 | Banco, sem ouro | Botão cinza; dica com o custo em vermelho e "Dinheiro insuficiente"; o clique não faz nada | ⬜ |
| R64-04 | Bolsas e banco (visão por tipo, padrão) | Seções na ordem Equipamento, Consumíveis, Materiais, Receitas, Missão, Bolsas e munição, Diversos, Lixo, Livres; título amarelo, "(N)" cinza e filete dourado até a borda; as vazias somem; na seção, a qualidade maior primeiro; lixo cinza em Lixo | ⬜ |
| R64-05 | Bolsas, "Livres" | Um espaço só para as bolsas normais com o número de livres; cada tipo de bolsa de profissão num espaço à parte, na cor do tipo; soltar um item ali guarda no primeiro livre; "Livres (N)" é a soma; o rodapé continua certo | ⬜ |
| R64-06 | Bolsas abertas | Saquear, comprar ou destruir: com o mouse fora da grade, o item vai para a seção certa quase na hora; vender com clique direito em sequência no vendedor: a grade não se mexe enquanto o mouse está sobre ela e se arruma ao sair; segurando um item no cursor, nada se mexe até soltar; Organizar refaz na hora | ⬜ |
| R64-07 | Barra da janela | O botão novo (etiquetas coloridas) alterna só aquela janela; a dica diz a visão atual e a outra (troca sob o mouse); a visão por bolsa é a de antes, só com os títulos dos tipos de bolsa com "(N)" e filete | ⬜ |
| R64-08 | Opções > Bolsas e banco > Aparência | "Organizar por tipo: inventário" e "...: banco" no topo; mudar refaz as janelas abertas; "Restaurar" volta a ligado | ⬜ |
| R64-09 | As duas visões | Busca, mouse numa bolsa da barra (só ela realçada), cores das bolsas de profissão, recargas, brilho de item novo, marcas (lixo, missão, cadeado); chaveiro recolhível no fim, e o botão do chaveiro do HUD abre e realça | ⬜ |
| R64-10 | Outro personagem (retrato) e banco longe do banqueiro | Visão por tipo com os dados salvos: seções e Livres, sem erro | ⬜ |
| R64-11 | Bolsa fechada | Saquear em sequência não engasga; ao abrir, tudo no lugar | ⬜ |
| R64-12 | Bolsas, rodapé e vendedor | Esconder na barra uma bolsa com espaço e encher as outras: o rodapé não diz "Bolsas cheias!" e conta os livres dela. No vendedor, o botão de vender lixo mostra a quantidade e o valor certos. Começar a vender o lixo ou depositar reagentes e entrar em combate: para no combate e termina depois, sem erro | ⬜ |
| R64-13 | Bolsas, menu do retrato | "Esquecer <nome>" abre a pergunta (botão vermelho "Esquecer"); Cancelar não apaga; Esquecer apaga e a outra janela que mostrava esse personagem volta ao atual | ⬜ |
| R64-14 | Banco, botão "Janela do jogo" | Com o banco aberto normalmente, abre a janela do jogo como antes (e volta ao nosso depois). Se a janela do jogo tiver sido fechada (outra janela aberta do mesmo lado), aparece no chat "fale com o banqueiro de novo" e nada muda | ⬜ |
| R64-15 | Visual | Barra de bolsas: mochila e chaveiro pintados do addon, inteiros; as outras bolsas com o ícone do item. O chaveiro faz o som de marcar ao abrir e o de desmarcar ao recolher. Nível, "BoE" e melhoria sobre os itens e o contador do botão de abrir caixas iguais a antes. Nível dos itens na janela do personagem na cor de texto quando não há qualidade | ⬜ |
| R64-16 | Missões, busca e travas | Aceitar a missão de um item que inicia missão: o "!" some da bolsa (aberta ou fechada). Missão de abate com a bolsa aberta, sem engasgo. Buscar "pocao" acha "Poção". Pegar e soltar itens (trava cinza some ao soltar) e passar o mouse: dicas de contagem corretas | ⬜ |

### Barra lateral do chat, lançador e chat

| # | O quê | Como testar | ✔ |
|---|---|---|---|
| R64-17 | Login (reiniciar o jogo) | Coluna à esquerda da caixa do chat, topo alinhado, 4 botões: Amigos com o número, Copiar, Atalhos (balão), Opções (mochila). Filete dourado suave que acende com o mouse sobre o chat; com o fade do HUD, some junto com o chat | ⬜ |
| R64-18 | Amigos | O número = amigos online (jogo + Battle.net) e muda quando alguém entra ou sai. Dica: "Amigos", "N online", até 10 nomes (jogo: cor da classe e zona; Battle.net: conta e personagem), "e mais N". O clique abre a nossa janela de amigos; com a parte Amigos desligada, a do jogo | ⬜ |
| R64-19 | Botão social | O balão social do jogo sumiu; o aviso de amigo entrando (Battle.net) continua aparecendo | ⬜ |
| R64-20 | Copiar | Abre a janela de copiar com as linhas da aba selecionada (Geral e outra aba do dock). O botãozinho de copiar em cada janela não aparece mais; a opção "Botão de copiar nas janelas de chat" ainda o liga | ⬜ |
| R64-21 | Atalhos | O botão aparece **colorido**. Se ficar cinza, avise: o menu do chat do jogo não chegou a aparecer (ele é adotado no login ou no primeiro `OnShow` dele). O clique abre o menu do jogo (Dizer /s, Grupo /p... Idioma); Grupo abre a caixa em Grupo; o mouse acende a caixa e mostra "Atalhos do chat"; funciona com outra aba selecionada | ⬜ |
| R64-22 | Atalhos + combate | Depois de usar o menu (Dizer, Idioma), entrar em combate e usar uma macro com /cast: sem "ação bloqueada"; `/foui taint` limpo | ⬜ |
| R64-23 | Opções | O clique abre e fecha as opções. O clique direito abre o menu com todas as janelas (sem "Esconder"). Dica: título, versão e "Clique: opções · Clique direito: menu..." | ⬜ |
| R64-24 | Minimapa | O botão de opções do minimapa veio escondido, e o besouro fica no canto. Em Opções > Geral, ligar e desligar sem /reload: o besouro desce e sobe junto | ⬜ |
| R64-25 | Opção | Chat > "Barra lateral" desligada + /reload: como antes (botão social de volta, botão do menu escondido com "Esconder botões"). Religar + /reload volta | ⬜ |
| R64-26 | Esconder botões desligado | "Esconder os botões" desligado + /reload: a barra fica à esquerda da coluna do jogo, sem sobrepor, e o menu de atalhos sai da coluna (está na barra) | ⬜ |
| R64-27 | Chat, realce | Pôr uma palavra em "Palavras realçadas". Digitada por você em /s ou /g: sem realce e sem som. Dita por outro jogador: realce laranja (o "warning", um pouco mais claro que antes) e o som | ⬜ |
| R64-28 | Chat, links | Um endereço (www..., https://...) vira link no mesmo ciano de antes; o clique abre a janela de copiar | ⬜ |
| R64-29 | Botão de copiar nas janelas | Ligar "Botão de copiar nas janelas de chat" (reiniciar o jogo na primeira vez): ícone pintado de duas folhas, apagado em repouso e aceso com o mouse; o clique abre a janela de copiar | ⬜ |
| R64-30 | Abas de um lugar | Com o chat movimentado, abrir uma aba pela barra de canais (ex.: Guilda): ela vem com as falas recentes daquele lugar, em ordem; `/foui chattabs` mostra as contagens; `/foui mem` sem "chat" no topo | ⬜ |
| R64-31 | Minimapa redondo e chat | Botão de erros (ou de procurar grupo) com contagem: o número na fonte de números do tema; segurar o clique escurece o ícone, soltar volta. Redimensionar o chat: a barra de canais acompanha | ⬜ |

### Fundação: widgets, opções e HUD

| # | O quê | Como testar | ✔ |
|---|---|---|---|
| R64-32 | `/foui`, fechar; barra do HUD > "Desvincular tudo"; entrar em combate | O diálogo do HUD continua aberto. Com a janela de opções aberta e uma pergunta dela (Perfis > Salvar perfil), entrar em combate: a pergunta fecha | ⬜ |
| R64-33 | `/foui ui` | Segurar o clique numa caixa desmarcada, no menu suspenso e na amostra de cor: o filete não apaga. "Apagar...": botão vermelho escuro, filete vermelho mais forte com o mouse; "Confirmar...": dourado como antes | ⬜ |
| R64-34 | Esmaecer desligado (padrão), `/foui cpu rec`, gastar e regenerar energia/mana 1 min | Nada do `Layout/Fade.lua` na lista; `/foui fade` diz `units=false` | ⬜ |
| R64-35 | Esmaecer ligado, parado fora de combate | HUD esmaece; `/foui fade`: `driver=false mouse=true`; `/foui cpu` com "agora" perto de 0; mouse sobre as barras traz o HUD em até 0,2 s; alvo ou combate trazem como antes | ⬜ |
| R64-36 | Busca das opções | "mascara", "máscara" e "esmaecer" acham o mesmo que antes; digitar rápido sem engasgo | ⬜ |
| R64-37 | `/foui`, uma seção com valor alterado; página Perfis com recarga pendente | "Redefinir" cinza, branco com o mouse, apagado sem mudança, dica igual; filete do título para antes dele. Perfis: só o "Recarregar" é dourado | ⬜ |
| R64-38 | `/foui ui`, as três abas | Tudo no mesmo lugar e tamanho de antes; clicar no polegar sem arrastar não mostra "(commit)"; arrastar e soltar mostra | ⬜ |
| R64-39 | `/foui guild`, `/foui friends` ou `/foui macros` | Alça no canto: três diagonais douradas suaves, dourado forte com o mouse; redimensiona e guarda o tamanho | ⬜ |
| R64-40 | Rolagem de saque, medidor de dano (opacidade), gaveta "Equipamento" na inspeção; placas e barras de lançamento; `/foui debug` dentro e fora de masmorra | Sombras como antes; a opacidade do medidor muda a sombra também; barras sem erro; linha "Position now" sem erro | ⬜ |
| R64-41 | `/foui hud`, arrastar uma caixa com `/foui cpu rec`; passar o mouse em qualquer controle com dica | Guias vermelhas e encaixe iguais, vínculo gravado ao soltar; menos memória no arraste. Dicas com título dourado e texto claro | ⬜ |

### Skins do jogo: Kit, HUD e janelas

| # | O quê | Como testar | ✔ |
|---|---|---|---|
| R64-42 | Barras de ação, em combate | Abrir menus de magias (portais, ajudantes, formas), com 1 e com vários botões, nas 4 direções: o fundo cobre os botões e some junto com o menu, `/foui taint` fica vazio e não aparece `ADDON_ACTION_BLOCKED`. Trocar de menu com outro aberto. | ⬜ |
| R64-43 | Placas de nome, em grupo | Puxar 5 ou mais inimigos: filetes vermelho/laranja/amarelo certos; um neutro fica hostil ao puxar e volta ao fim do combate; auras com filetes na cor certa. `/foui cpu`: `defer:nameplates:paint` baixo. | ⬜ |
| R64-44 | Mapa-múndi | Título e medalhão como antes. Abas laterais do registro (Missões, Eventos, Legenda): ícones pintados, ciano na selecionada. Dica do botão do registro em branco do tema. Fechar, maximizar, restaurar e a busca iguais a antes. | ⬜ |
| R64-45 | HUD | Dicas, raide, barras de bônus, totens, sair do veículo, bolsas/micromenu: `/foui debug` sem erros. Dica da mochila com a linha de ouro (moedas). Textos das barras de XP, espelho e bônus no tom do tema. Objetivos do rastreador. Trilho do medidor. Cartões das Opções do jogo. `/reload` em combate: barra de lançamento, de golpe e de espelho já no nosso visual. | ⬜ |
| R64-46 | Personagem (C) | Abrir Livro-caixa, Personagens, Histórico (Masmorras/JxJ) e Coleta: o título da janela vira o da página, em dourado, sem título repetido dentro; a dica fica como nota; sem faixa clara nas bordas nem degrau sob a linha do título. Voltar ao Personagem: nome do jogador em branco. Reputação: nome da aba em dourado, +/- menor, espada "Em guerra" do jogo e as outras caixas com o nosso check. Espaços vazios com o ícone pintado. Seta do painel direito. | ⬜ |
| R64-47 | Inspecionar, Coleções, Transmogrificação | Inspecionar: espaços vazios, medalhão da classe, aba de guilda aparece e some na coluna. Coleções: setas de página (desligada com a caixa cinza, igual Vendedor e Correio); caixa "mostrar personagem" das montarias. Ícones dos espaços em Coleções e na Transmogrificação. | ⬜ |
| R64-48 | Profissões > Janela do jogo (ou profissão vinculada) | A barra de perícia igual à da nossa janela (trilho escuro, filete dourado suave, preenchimento ciano arredondado). Criar dourado e Criar tudo normal (cinza quando desligados). Setas de quantidade (cinza nos limites). Título centrado na visão geral e na profissão. Botão de link. | ⬜ |
| R64-49 | Treinador do jogo (ajudante, "Janela do jogo" ou opção desligada) | Treinar dourado. "Treinar tudo": som ao clicar, desligado cinza, vermelho sem ouro, dica nas cores do tema, total muda ao ganhar ouro com a janela aberta. Abrir pelo nosso treinador e clicar "Janela do jogo": o botão aparece já atualizado. Com o treinador fechado, `/foui cpu` sem trabalho em `PLAYER_MONEY`. | ⬜ |
| R64-50 | Guilda, Social, Procurar grupo, Leilão, Correio | Guilda (Janela do jogo): "Mostrar offline" com o nosso check em ciano; nota "sem guilda" nas fontes do tema e centrada. Social (Janela do jogo): cabeçalhos dos grupos como os de Profissões. Procurar grupo: busca "Quem" com foco ciano e a nossa lupa (sem lupa dupla), Listar dourado. Leilão: Postar e Comprar dourados, "compra imediata" com o nosso check. Correio: Enviar dourado. | ⬜ |
| R64-51 | Mapa de voo | Corpo com sombra, degradê, filete dourado e a linha sob o título. O mapa por cima do corpo, também depois de clicar e arrastar a janela. Pontos, rotas e dicas como antes. | ⬜ |
| R64-52 | Grimório com "O que treinar" e com "Todas as magias" abertas | Clicar na aba do livro que estava ativa volta ao livro. Antes do clique, ela acende o filete dourado sob o mouse e mostra a dica com o nome da escola. Clicar em outra aba também volta. Repetir em combate. Nossas abas tocam o som de aba. Abrir o grimório em combate e sair do combate: a busca não fica por baixo da aba "Todas as magias". | ⬜ |
| R64-53 | Grimório, "Todas as magias" | Não há mais a nossa caixa de busca. Digitar na busca do livro filtra a lista pelo nome ou pelo grau, sem acento, e a página não fecha. O "X" da busca volta a lista inteira. Abrir a página com texto na busca já mostra a lista filtrada. Escolher na sugestão do jogo a opção das magias fora das barras de ação não esvazia a lista. Com "O que treinar", digitar na busca fecha a página, como antes. Arrastar uma magia para a barra com a página aberta atualiza "Fora das barras". Fechar a página, aprender ou mover magias e reabrir mostra a lista atualizada. | ⬜ |
| R64-54 | Treinador com "O que treinar" aberta no grimório (ou a nossa janela de treinador) | Aprender várias magias de uma vez com "Treinar tudo": a lista atualiza uma vez, sem travar. Saquear moedas com a página aberta: os preços em vermelho mudam. A dica de uma magia mostra o preço em branco, o preço sem desconto e o "Shift+clique" em cinza, o "Requer" em vermelho e a missão em dourado. No cabeçalho, a contagem "(N)" e o grau aparecem em cinza. | ⬜ |
| R64-55 | Janela de Legado (trilha, desafios) | A barra da trilha vazia, parcial e cheia tem a trilha escura, o filete dourado suave e o preenchimento ciano arredondado, com o mesmo visual da barra de XP. O número fica legível por cima. A barra de pontos dos desafios e as barras dos objetivos têm o mesmo visual e acompanham o valor, inclusive a animação dos pontos. | ⬜ |
| R64-56 | Conversa e livro | NPC com facção: a barra de reputação no cartão aparece no visual das barras, na cor da posição. Livro em outro idioma: a barra "Traduzindo..." enche no tempo certo. NPC com missões de níveis variados: a cor do nível na lista é igual à do cabeçalho da missão. Opção de conversa com custo: espera 1 s, ou 4 s se for cara. Missão que cobra 500 g ou mais: o botão espera 2 s. A página de entrega rolada para baixo continua no lugar quando um saque a refaz, sem piscar. Espaço, 1-9, Tab e Esc funcionam fora de combate e passam para o jogo em combate. Livro: setas, Espaço e Esc. Com o Spoken instalado, a linha "Clique com o botão direito..." aparece em amarelo. | ⬜ |
| R64-57 | Talentos (N) e árvore do Legado | Filete por estado (bloqueado neutro, disponível dourado suave, comprado dourado, máximo verde), número do grau na caixinha escura (no Legado, sem a caixa do jogo atrás), ícone recortado. Nós que aparecem depois (trocar de árvore ou de especialização) também vestidos. `/reload` | ⬜ |
| R64-58 | Talentos e Legado: Aplicar | Dourado (principal), cinza sem mudanças pendentes, volta ao dourado com mudanças, filete forte sob o mouse; o brilho amarelo do jogo continua. "Ativar" da especialização como botão comum. No Legado, `/foui cpu` sem custo parado com a árvore aberta. `/reload` | ⬜ |
| R64-59 | Grimório (P) | Setas de página: caixa e seta cinza na primeira e na última página, iguais às do calendário; normais no meio. `/reload` | ⬜ |
| R64-60 | Grimório e Talentos (medalhão) | Alternar grimório e talentos: ícone do livro e ícone dos talentos certos. Testar com só a skin do grimório ligada, só a de talentos, e as duas juntas. `/reload` a cada troca de opção | ⬜ |
| R64-61 | Medidor de dano e registro de missões | As duas engrenagens com o nosso glifo, no visual dos outros glifos: apagado em repouso, claro sob o mouse, sem o ícone do jogo por baixo. O menu de cada uma abre como antes. **Reiniciar o jogo** se ele estava aberto antes de `cog.tga` existir | ⬜ |

### Quadros de unidade, procurar grupo e bestiário

| # | O quê | Como testar | ✔ |
|---|---|---|---|
| R64-62 | Quadros de grupo e alvo/foco | Em grupo, um membro a mais de 40 m: o quadro dele fica translúcido e volta opaco ao se aproximar (sem atraso de meio segundo). Alvo num membro do grupo e, numa masmorra, num inimigo, afastar: o alvo esmaece com o retrato escurecido e o BugSack fica vazio. Desligar "Apagar fora de alcance" no alvo e no foco: o quadro volta inteiro e `/foui cpu rec` não lista mais o alcance | ⬜ |
| R64-63 | Auras do alvo; reação | Chefe com muitas penalidades: `/foui cpu` mostra menos tempo nas auras; uma penalidade sua recém-lançada continua no tamanho "suas", e ao cair a lista se arruma. Uma criatura inamistosa (amarela no quadro do alvo): a etiqueta e a célula Reação do Inspecionar dizem "Neutro" em amarelo | ⬜ |
| R64-64 | Inspecionar NPC | Lutar com a janela aberta na visão geral: vida, poder, auras, conjuração e ameaça atualizam, e as seções descem/sobem quando a conjuração ou as auras aparecem e somem; `/foui cpu` cai (`bestiary:live`). Trocar o alvo com "Seguir o alvo" ligado e desligado: a janela acompanha o NPC certo. Placas de nome indo e vindo: NPC novo entra no bestiário e "Visto N×" sobe uma vez por aparição. Buscar "pantano" acha "Pântano" | ⬜ |
| R64-65 | Inspecionar > Onde foi visto | Clicar num lugar fora de combate: abre o nosso mapa nessa zona com o destino marcado. Em combate: avisa no chat e abre quando a luta acaba; depois lutar com o mapa aberto: nada em `/foui taint` | ⬜ |
| R64-66 | Procurar grupo | Numa masmorra, abrir e buscar: sem erro (listagem ilegível aparece como "Desconhecido", apagada, sem clique). Clicar em Convidar/Pedir: o som igual ao das outras janelas; o contador de sussurros não lidos em ciano. Com a janela fechada, entrar/sair de grupo e virar líder; abrir: "Verificar funções" certo e a categoria escolhida | ⬜ |

### Hub: diálogos, pesca, mover, erros

| # | O quê | Como testar | ✔ |
|---|---|---|---|
| R64-67 | Diálogos do jogo (Enter) | Pegar um item cinza, arrastar para fora da bolsa e apertar Enter: o item **não** é destruído (o Enter abre o chat). O mesmo ao abandonar uma missão e ao apagar uma carta. Com um convite de grupo aberto, o Enter aceita. A dica da opção cita os diálogos que destroem. | ⬜ |
| R64-68 | Pesca (som realçado) | Escolher desligado em "Som com o jogo em segundo plano" (`/foui` > Câmera e jogo > Botões, saque e som), com "Realçar o som da pesca" ligado, pescar e dar `/reload` com a linha na água: a opção continua desligada e os volumes sobem de novo até a linha voltar. Sair do jogo com a linha na água: no próximo login, os volumes (música e ambiente) estão normais e a música toca. | ⬜ |
| R64-69 | Treinador e vendedor + Mover | Com a janela nossa do treinador (e depois a do vendedor) aberta, segurar Ctrl e rodar a roda onde fica a janela do jogo: nada muda. Abrir a "Janela do jogo": ela vem no lugar e na escala de antes. Ctrl+roda numa janela do jogo comum continua mudando a escala. | ⬜ |
| R64-70 | Janela de erros | `/foui test` com "popup" ligado: a janela abre e o contador do lançador sobe. Os botões ‹ › estão um pouco menores, com a seta visível. "Limpar" pergunta antes (botão vermelho): Cancelar mantém os erros, Limpar apaga. O som do alerta é o mesmo. `/foui debug` continua igual. (Difícil de provocar: com "Capturar erros de Lua" desligado em `/foui` > Janelas e erros, um erro de carga do ForeverUI aparece na janela de erro do jogo.) | ⬜ |
| R64-71 | Dicas, ouro, lembretes, brilho | Dica de item com IDs ligado: "Nível do item" em amarelo e o valor em branco; o ID em cinza e o valor claro; dica de magia com ID. Alvo do alvo sendo você: "Você" em vermelho. Dica do dinheiro da bolsa: + verde, − vermelho. Dica de um ícone de lembrete: título branco, "mover" cinza. `/foui cvars`: "gerenciado" em ciano. Brilho: desligar e ligar no `/foui glow` (off/on) perto de um minério; ele acende de novo. Numa cidade cheia com o brilho desligado, `/foui mem`: nada de `glow`/`questglow` nas nameplates. | ⬜ |

### Mapa, minimapa, masmorra e voo

| # | O quê | Como testar | ✔ |
|---|---|---|---|
| R64-72 | Personagem → aba Coleta; bestiário (lugar visto) | Clique numa zona fora de combate: o nosso mapa abre nela. Em combate: aparece "O mapa abre depois da luta." e ele abre ao sair. Depois, lute com o mapa aberto: nenhum ADDON_ACTION_BLOCKED em `/foui taint`. O clique num lugar do bestiário faz o mesmo. Com o mapa próprio desligado, abre na sua zona. | ⬜ |
| R64-73 | Mapa próprio, `/foui cpu` | Abrir o mapa numa zona com muita coleta e trocar de zona: os pinos certos aparecem no primeiro quadro, com o zoom lembrado na abertura (`mapOpenZoom`), e o tempo do Map cai. Zoom pela roda sobre áreas de missão: as áreas acompanham o mapa. Grupo ou raide com o mapa parado: as marcas ficam no lugar, e o realce, o nome no topo e as coordenadas do cursor seguem o mouse. Ao reabrir o mapa na mesma zona, nada muda. | ⬜ |
| R64-74 | Mapa próprio, cartões | O nome no topo, a linha de níveis, as coordenadas e o aviso "marcadores de outros addons em X" (DungeonJournal marcando algo e o nosso mapa em outra zona com níveis) aparecem no mesmo cartão escuro. O aviso fica legível acima da linha de níveis, que pode ter uma ou duas linhas, e sobe e desce com ela. Ligar e desligar as coordenadas reposiciona tudo. | ⬜ |
| R64-75 | Migalhas, pinos, dicas, sons | Ligar e desligar o mapa próprio: as migalhas ficam iguais nos dois (nomes dourados, a atual em ciano claro sem clique, chevron do tema). Pino sob o mouse ou rastreado (masmorra, voo, raro, marcador) mostra o anel ciano, sem o brilho do jogo. Pino de missão do registro troca para o ícone claro. O número dos agrupados fica legível. Selecionar ou rastrear missão pelo pino (Shift) e os botões 3D e mapa próprio tocam checkOn/Off. Pino com várias missões marca a selecionada com o check ciano. As dicas têm as cores do tema. Conferir também o anel ciano nos pinos de missão do minimapa e no mapa do jogo restilizado. | ⬜ |
| R64-76 | Raros, continente, masmorra | Um raro com placa de nome, quando morre, fica marcado como morto (passar o mouse em outro NPC não atrapalha). Fora disso, nada muda. No continente, marcadores, raros, coleta, píeres, masmorras e cemitérios aparecem nos mesmos lugares. Morto em outra zona: o cadáver aparece no minimapa. No mestre de voo, os voos conhecidos continuam certos. `/reload` e entrar numa masmorra: nenhum erro. | ⬜ |
| R64-77 | Masmorra: run e Histórico | Fazer uma run parcial, sair, esperar alguns minutos e entrar em outra masmorra: a linha antiga mantém o tempo e o lugar no Histórico. Usar "Zerar" dentro: a linha conta até o clique. Numa run inteira, inimigos, XP, saque e dinheiro batem com antes. Morrer em grupo de raide: Mortes sobe 1. Andar na cidade com o mouse sobre pessoas e placas: nenhum erro. | ⬜ |
| R64-78 | Voo | Num voo longo, descer antes com o botão de sair: a dica do mapa de voo mantém o tempo antigo. Dar `/reload` no ar: o letreiro volta e, ao pousar, o tempo é aprendido. O título do letreiro aparece em dourado. | ⬜ |
| R64-79 | Mapa da masmorra (abrir o mapa dentro) | A lista tem cabeçalho com +/− e filete dourado. Recolhida, o resumo da run continua visível. As linhas ganham realce dourado sob o mouse. O chefe derrotado mostra o check verde na lista e no pino. As setas dos andares são chevrons. O pino tem disco escuro. Numa masmorra sem mapa, o cartão mostra o ícone do mapa. | ⬜ |
| R64-80 | Painel da masmorra (HUD) | No Modo de Edição, com o painel e o letreiro de voo lado a lado, os cabeçalhos são iguais. O disco escuro fica dentro do anel do retrato. Na dica de uma linha do Histórico, o nome sai dourado e a data branca. Ao matar e saquear, os números acompanham sem atraso visível. | ⬜ |
| R64-81 | Minimapa | Andar, girar e dar zoom, com e sem "girar minimapa": pinos e letras N/L/S/O acompanham sem tremer. Conferir as dicas do relógio, do calendário e do rastreamento (mesmo título), do pino (dica cinza), do guarda e do membro do grupo. Barra, cantos e filete continuam alinhados. O relógio vira o minuto no máximo 10 s depois. Comparar `/foui cpu` antes e depois. | ⬜ |

### Janelas próprias

| # | O quê | Como testar | ✔ |
|---|---|---|---|
| R64-82 | Guilda numa masmorra ou raide (bloqueio do chat) e em combate | J abre a nossa sem erro; a aba Chat diz "O jogo esconde o chat aqui (instância)…" e não dá erro. "Janela do jogo" e `/foui guild game` dentro da instância: linha vermelha do jogo e nada abre. Em combate fora da instância: linha "não pode em combate". Fora dos dois: abre a do jogo como antes | ⬜ |
| R64-83 | Guilda, janela aberta e fechada | Ao abrir, a lista já vem cheia. Aberta: um membro entra ou sai e a lista e o "n / m online" mudam; a mensagem do dia muda na faixa. Fechada: `/foui cpu` sem eventos de guilda. Busca com acento ("à", "ü"). Linhas um pouco mais altas (26). Cabeçalhos alinhados às colunas ao redimensionar. Na ficha, o X do fechar e o filete acima de Promover/Rebaixar no lugar | ⬜ |
| R64-84 | Amigos | Busca com acento; a ordem por nome é a mesma de antes. Linhas de 26. "Joga outro jogo" em cinza, não em ciano. Na ficha, "Amigo do Battle.net" ou a BattleTag em branco. Em Pedidos, "Aceitar" sem dourado. Os títulos de Pedidos e Ignorados e a contagem de Aliados recentes centrados na altura dos botões e da busca. O X da ficha | ⬜ |
| R64-85 | Correio | Ao abrir, a do jogo some e a nossa abre. "Janela do jogo": a do jogo volta e a sessão continua; `/foui mail` traz a nossa de volta. Afastar-se ou Esc fecha as duas e "Pegar tudo" para. Só "Pegar tudo" é dourado. Responder uma carta, rodar "Pegar tudo" em Enviar e enviar: vai como resposta à carta certa, ou como carta nova se ela sumiu. Busca com acento. Dias e ouro na linha da carta; o rodapé de Enviar centrado com o botão | ⬜ |
| R64-86 | Macros | Editar o texto, entrar em combate e clicar noutra macro: a seleção e o texto ficam, e o chat diz "Fora de combate: o jogo não deixa mudar macros agora.". Fora de combate, trocar salva como antes. Busca de ícones digitando rápido: sem travar, o resultado vem ao parar. Fechar o seletor no meio da digitação: sem erro | ⬜ |
| R64-87 | Profissões > visão geral | Com a visão geral aberta, abrir por cima outra janela que cubra os cartões (mapa, guilda, opções): clicar ali não lança Fundir, Pesca etc., sem realce dourado nem dica da magia. Sem nada por cima, clicar na magia lança e arrastar põe na barra. Entrar em combate com a janela aberta: ela continua movendo e fechando (sem "ação bloqueada"). Depois do combate, as magias voltam a lançar | ⬜ |
| R64-88 | Vendedor > Comprar | Escolher flechas ou um reagente, Máx (até 10 lotes) e Comprar: aparece "Comprando N / M" na barra do rodapé e as compras vão uma por vez. No fim, o rodapé volta e o chat diz "Comprou ...x [item] por ...". Com as bolsas quase cheias, o Máx para no que cabe (casas livres × pilha + o que falta nas pilhas). Com as bolsas cheias, Comprar fica desligado com a dica "Não cabe nas bolsas.". O espaço livre de uma aljava conta para flechas e não conta para outros itens. Forçar um erro no meio (vender/encher bolsas, ou fechar a janela): a fila para e o chat diz onde parou e por quê. O botão direito continua comprando um lote na hora | ⬜ |
| R64-89 | Vendedor (estoque e moedas) | Num vendedor com itens ainda não carregados, os nomes e cores aparecem sozinhos. Com a janela parada, `/foui cpu` não mostra releituras do estoque (passar o mouse em links do chat não relê). Item pago com marcas/moeda que você não tem: Comprar desligado, dica "Não dá para comprar.", preço em vermelho. Com moeda para 2 lotes, o Máx para em 2 | ⬜ |
| R64-90 | Treinador | No de profissão e no de classe: os grupos e o total "Treinar tudo  X" no rodapé iguais aos de antes, e o total acompanha o dinheiro e cada aprendizado. A dica de "Treinar tudo" vem nas cores do tema (contagem cinza, total claro, notas cinza) | ⬜ |
| R64-91 | Profissões, Vendedor, Opções | Busca "pocao" nas receitas acha "Poção". No Vendedor e na Recompra, o ícone de "Não pode usar" vem no vermelho do tema. As cores de qualidade da Recompra seguem iguais. Em Jogo > Fabricação, a dica de "Nossa janela de profissões" em inglês fala da página Profissões (visão geral) | ⬜ |

### Suspeitas antigas (confirmar no jogo, nada mudou)

| # | O quê | Como testar | ✔ |
|---|---|---|---|
| R64-92 | Abas da barra de canais (CHAT-01) | Abrir uma aba pela barra de canais (ex.: Guilda). Depois, numa masmorra, receber um sussurro que abre janela temporária: sem erro no capturador; `/foui taint` vazio. Se houver erro, avise: a pendência vira correção | ⬜ |
| R64-93 | `/w Nome Sobrenome` com acento (CHAT-03) | Mandar "/w João Silva oi" (nome com acento) e enviar. Depois, em combate, usar uma macro com /cast: sem "ação bloqueada"; `/foui taint` vazio | ⬜ |

### Decisões do usuário, leilão e seleção no mapa (17/12/2026)

| # | O quê | Como testar | ✔ |
|---|---|---|---|
| R64-94 | Bestiário | Com mais de 1000 NPCs comuns no `ForeverUIDB.bestiaryNpcs`: depois de um `/reload`, sobram 1000 comuns mais todos os elites e raros. Na aba Bestiário, o filtro "Só elites e raros" mostra os mesmos de antes. Busca, filtro de tipo e "Visto N×" continuam. NPC novo ainda entra. | ⬜ |
| R64-95 | Missão que cobra ouro (qualquer valor, até 1 de cobre) | Na página de recompensa, um Espaço (ou clique) não paga: o botão vira "Pagar X e concluir" e conta 1 s (2 s se for 500 g ou mais, ou mais de 5% do seu ouro). Só o segundo Espaço ou clique entrega e paga. Missão sem custo: o primeiro clique entrega, como antes. Uma opção da conversa com custo não mudou. | ⬜ |
| R64-96 | Perfis > Personagens | Esquecer um personagem que tem runs: no Histórico > Masmorras, as runs dele somem e as dos outros ficam. O número no chat inclui as runs. A dica da entrada da masmorra no mapa não mostra mais a melhor run dele. | ⬜ |
| R64-97 | Personagem com a skin desligada | Desligue "Janela do personagem no visual do ForeverUI" e dê `/reload`: a janela do personagem não tem as nossas abas (Livro-caixa, Personagens, Histórico, Coleta). `/foui chars`, `/foui map historico`, `/foui map coleta`, `/foui pvp` e o link "Histórico" do painel da masmorra só avisam no chat, sem erro. Ligue de novo e dê `/reload`: abas e páginas como antes. | ⬜ |
| R64-98 | Leiloeiro | Abre a janela do jogo com a skin, sem link "ForeverUI" no topo e sem erro. Buscar (ex.: "linho") e abrir um item: a dica dele nas bolsas mostra "Leilão: preço (hoje)". Aba Vender com esse item: sob "Anunciar" aparece "Visto: preço (hoje)"; item nunca buscado diz "Ainda não visto nas suas buscas"; trocar o item troca a linha (como no R63-01 a 03) | ⬜ |
| R64-99 | Opções e login | Jogo > Casa de leilões: só "Preço aprendido na dica dos itens", "Preço aprendido ao vender" e "Esquecer os preços aprendidos"; desligar cada uma some a dica/linha, religar volta. No login, nenhum aviso de carga incompleta. `/foui` não lista mais `ah` | ⬜ |
| R64-100 | Mapa: clicar num elemento | Clicar num pino (voo, píer, quem dá missão, serviço) põe o destino nele: **só ele** ganha o anel ciano, os vizinhos (mesmo a poucos metros) ficam como estão, e **não aparece o marcador amarelo** por cima. Clicar de novo tira o destino. Passar o mouse continua acendendo o anel do pino sob o mouse | ⬜ |
| R64-101 | Mapa e minimapa: destino solto | `/way 50 50` num ponto vazio: no mapa e no nosso minimapa, o destino é só um anel ciano (sem o ícone amarelo). A seta e a dica do destino funcionam como antes | ⬜ |

## Receitas comuns, grimório e medidor próprios, mapa, Hub e textos (17/12/2026, R65)

Quinze pedidos de uma vez, feitos por agentes com arquivos separados e conferidos por dois revisores. Os relatórios ficam em `r65/`, um por agente; a seção 4 de `r65/A.md` é a API das receitas. O que entrou:
- **Receitas comuns das janelas próprias** (`Kit.StandIn`, `Kit.OwnSideTabs`, `UI.Window{scale, titleLink}`, `UI.List{selected, headers}`, `UI.ProgressBar`, `UI.Quantity`, `UI.TextArea`...) nas 7 janelas, e os **preços do leilão no guia de profissão** e na lista de compras;
- **Grimório em janela própria** (`Spellbook/`: clique lança fora de combate), com "O que treinar" e "Magias" numa lista só, a mesma no livro do jogo;
- **Medidor de dano próprio**, desligado por padrão (Interface > Medidor de dano);
- **Mapa:** pinos guardados por mapa, zonas irmãs nas migalhas, `OwnMap.lua` dividido, minimapa com um motor só (parado em instância) e o **destino no mundo** com o nome do lugar;
- **Hub:** CVar segurada por dono, Brilho dividido, contador da pesca, a barra de canais abrindo a aba por clique seguro;
- **Conversa** dividida, com fontes e cores no Theme e uma melhor recompensa só; quadros de unidade, procurar grupo e arte provisória pintada no lugar da arte do jogo;
- **Textos num padrão só** (`F.L`) e o verificador de textos novo.

Ficaram de fora: o "estacionar" das Profissões por `Kit.Conceal` (JANB-07, motivo em `PENDENCIAS.md`) e o `/w` com acento (CHAT-03, só se o R64-93 acusar contaminação). Na coluna "O quê", o código no fim (`G-05`) é o item no relatório (`r65/G.md`, R65-G-05).

**Reiniciar o jogo** antes do roteiro: arquivos novos (`Spellbook/Core.lua`, `Cast.lua`, `Window.lua`, `Settings.lua`; `Meter/Core.lua`, `Window.lua`, `Settings.lua`; `Map/WorldMarker.lua`, `Map/OwnMapArt.lua`, `OwnMapCrumbs.lua`, `OwnMapForeign.lua`, `OwnMapPins.lua`; `Hub/Glow/Core.lua`, `CVars.lua`, `Classify.lua`, `Label.lua`, `Silhouette.lua`; `Blizzard/Dialogue/Window.lua`, `Header.lua`, `Footer.lua`, `Rewards.lua`; `Blizzard/Training/Rows.lua`; `Map/Media/Pins/edge_arrow.tga`, `Media/Dialogue/coin.tga`). Saiu `Hub/Glow/Locale.lua`.

﻿<!-- 236 itens -->
### Janelas próprias nas receitas comuns (Guilda, Amigos, Correio, Macros, Vendedor, Profissões, Treinador) e preços no guia

| # | O quê | Como testar | ✔ |
|---|---|---|---|
| R65-001 | Guilda · A-01 | J abre a nossa; J de novo fecha; a janela do jogo não pisca | ⬜ |
| R65-002 | Guilda · A-02 | Na janela do jogo, escolher uma comunidade (não a guilda): fica a do jogo | ⬜ |
| R65-003 | Guilda · A-03 | "Janela do jogo": a nossa fecha e a do jogo abre como é; fechar a do jogo e J: a nossa volta | ⬜ |
| R65-004 | Guilda · A-04 | Em combate, "Janela do jogo": a linha vermelha de erro do jogo, nada abre | ⬜ |
| R65-005 | Guilda > Membros · A-05 | Nomes das colunas alinhados às colunas; clique ordena (dourado + seta), de novo inverte | ⬜ |
| R65-006 | Guilda > Membros · A-06 | Estreitar a janela: a Nota sai primeiro e os nomes das colunas acompanham | ⬜ |
| R65-007 | Guilda > Membros · A-07 | Clique num membro: ficha igual à de antes, linha ciano (sob o mouse continua ciano); X fecha e a lista volta à largura toda | ⬜ |
| R65-008 | Guilda > ficha · A-08 | "Editar" das notas só com permissão; nota de oficial some sem permissão; Promover/Rebaixar/Remover só com posto, e o filete acima some sem nenhum | ⬜ |
| R65-009 | Guilda > Guilda · A-09 | "Editar" as informações: texto no mesmo lugar; texto longo rola e acompanha o cursor; Esc cancela; Salvar grava | ⬜ |
| R65-010 | Guilda · A-10 | Título com a contagem online à esquerda de "Janela do jogo"; dica da contagem e do link como antes | ⬜ |
| R65-011 | Opções > Social > Guilda e Amigos · A-11 | Mesmos textos; "Tamanho da janela" muda ao arrastar; "Voltar a janela..." recoloca | ⬜ |
| R65-012 | Amigos · A-12 | O abre a nossa; O de novo fecha; a aba de raide abre a do jogo como está | ⬜ |
| R65-013 | Amigos · A-13 | Teclas de Aliados recentes / ignorados abrem a nossa na página certa; de novo na mesma página fecha | ⬜ |
| R65-014 | Amigos · A-14 | "Janela do jogo" em cada página abre a do jogo na mesma página; em combate com a janela protegida: aviso no chat | ⬜ |
| R65-015 | Amigos > Amigos · A-15 | "Online (n)" e "Desconectados (n)": dourados com filete no pé, sem realce nem clique | ⬜ |
| R65-016 | Amigos > Amigos · A-16 | Clique num amigo: ficha (Copiar BattleTag só do Battle.net, Copiar nome só do jogo/aqui, mensagem só se houver) | ⬜ |
| R65-017 | Amigos > Pedidos · A-17 | O número de pedidos aparece no marcador e some com zero | ⬜ |
| R65-018 | Amigos > Ignorados / Aliados · A-18 | Cabeçalhos "Ignorados (n)"/"Bloqueados (n)" no novo visual; Aliados: colunas acompanham a largura | ⬜ |
| R65-019 | Amigos e Guilda · A-19 | Copiar nome / BattleTag / mensagem do dia: diálogo com o texto selecionado | ⬜ |
| R65-020 | `/foui ui` > Janelas próprias · A-20 | Cabeçalhos dobram (+/−), colunas ordenam, linha seleciona e abre a ficha, "Lista vazia" mostra o aviso | ⬜ |
| R65-021 | `/foui ui` > Janelas próprias · A-21 | Barra com texto (clique avança), quantidade −/+/Máx (digitar 50 vira 20), texto com contador e rolagem | ⬜ |
| R65-022 | `/foui ui` · A-22 | Link "Link do título" na barra; aba Kit com 3 marcadores laterais (contador 3 no último); aba Texto mostra SmallTitle | ⬜ |
| R65-023 | Conversa com NPC, voo · A-23 | Barras de reputação, de status do livro, da missão e do letreiro do voo com trilho escuro e filete dourado | ⬜ |
| R65-024 | Caixa de correio · I-01 | Abrir: a nossa abre na Caixa de entrada, a do jogo não aparece; Esc fecha (andar de novo até a caixa reabre) | ⬜ |
| R65-025 | Correio · I-02 | Afastar-se da caixa com a nossa aberta: fecha; com "Pegar tudo" em andamento, para e dá o resumo | ⬜ |
| R65-026 | Correio · I-03 | "Janela do jogo" (dica como antes): a nossa fecha e a do jogo volta como era; na aba Enviar dela, o clique direito nas bolsas anexa | ⬜ |
| R65-027 | Correio · I-04 | Com a do jogo aberta e uma carta lida nela, `/foui mail`: a nossa volta e a carta do jogo some | ⬜ |
| R65-028 | Correio > Caixa de entrada · I-05 | Clique numa carta: linha ciano (sob o mouse continua ciano), painel com a carta; busca sem resultado: "Nenhuma carta com essa busca." | ⬜ |
| R65-029 | Correio · I-06 | Marcadores laterais: clique troca a página com som; clique no marcado não faz nada; Responder vai para Enviar com o marcador certo | ⬜ |
| R65-030 | Correio > Enviar · I-07 | Texto: placeholder some com o foco; Tab vai ao ouro; texto longo rola e acompanha o cursor; para em 500 letras | ⬜ |
| R65-031 | Correio > Enviar · I-08 | Com um item no cursor, clicar ou soltar na caixa do texto: o item entra num anexo; sem item, o clique põe o cursor | ⬜ |
| R65-032 | Correio > Enviar · I-09 | Enviar: a carta vai e o texto limpa; Limpar limpa o texto; "Anexos" dourado pequeno como antes | ⬜ |
| R65-033 | Opções > Social > Correio · I-10 | Nossa janela, Resumo no chat, Tamanho da janela (muda ao arrastar), Voltar a janela...; desligar com a nossa aberta passa à do jogo | ⬜ |
| R65-034 | `/macro` · I-11 | A nossa abre, a do jogo não pisca; `/macro` de novo com a nossa aberta: continua aberta | ⬜ |
| R65-035 | Macros · I-12 | Com texto alterado, "Janela do jogo": salva, a nossa fecha, a do jogo abre; fechar a do jogo e `/macro`: a nossa volta | ⬜ |
| R65-036 | Macros · I-13 | Cabeçalhos "Conta n / 120" e "Personagem n / 30": dourados com filete no pé, sem realce, sem clique, sem arrastar | ⬜ |
| R65-037 | Macros · I-14 | Clique numa macro: linha ciano; arrastar a linha ou o ícone para uma barra põe a macro; dica com o texto | ⬜ |
| R65-038 | Macros > editor · I-15 | Contagem "n / 255" (com acentos conta letras, como a do jogo), âmbar em 255, não passa disso; foco acende o filete ciano; Esc sai do texto | ⬜ |
| R65-039 | Macros > editor · I-16 | Texto longo rola; trocar de macro com mudança salva e a seleção segue a macro (o nome muda a ordem); Desfazer volta; em combate o aviso e Salvar desligado | ⬜ |
| R65-040 | Macros > ícone · I-17 | Clique no ícone: a grade toma o lugar do texto (a contagem fica); escolher um ícone volta ao texto como estava | ⬜ |
| R65-041 | Opções > Jogo > Macros · I-18 | Nossa janela, Tamanho da janela, Voltar a janela... | ⬜ |
| R65-042 | Vendedor · I-19 | Falar com um vendedor: a nossa abre em Comprar; clique direito nas bolsas vende; Esc ou afastar-se fecha as duas | ⬜ |
| R65-043 | Vendedor · I-20 | "Janela do jogo": a do jogo volta como era; `/foui vendor` traz a nossa; fechar a conversa (MERCHANT_CLOSED) fecha a nossa | ⬜ |
| R65-044 | Vendedor > Comprar · I-21 | Linha selecionada ciano; busca sem resultado: "Nada com essa busca." | ⬜ |
| R65-045 | Vendedor > Comprar · I-22 | Item em lote de 5: − e + de 5 em 5; digitar 7 vira 5, 0 ou vazio vira 5; "Máx." põe o máximo; o total acompanha | ⬜ |
| R65-046 | Vendedor > Comprar · I-23 | Comprar mais que um lote grande: barra "Comprando 40 / 100" com trilho escuro e filete dourado, texto branco; some no fim; resumo no chat | ⬜ |
| R65-047 | Vendedor > Comprar · I-24 | Item pago com outro item / moeda, ou de 150 de ouro ou mais: pergunta antes; clique direito compra um lote | ⬜ |
| R65-048 | Vendedor · I-25 | Rodapé: Vender lixo, Consertar e Guilda como antes; Recompra compra de volta | ⬜ |
| R65-049 | Opções > Jogo > Vendedor · I-26 | Nossa janela (desligar com a nossa aberta passa à do jogo), Tamanho da janela, Voltar a janela... | ⬜ |
| R65-050 | Treinador de classe · J-01 | Falar com ele: a nossa abre; sob a busca não há barra nem trilho vazio | ⬜ |
| R65-051 | Treinador de profissão · J-02 | Barra "Perícia: x / y" com trilho escuro e filete; no máximo, laranja | ⬜ |
| R65-052 | Treinador · J-03 | Cabeçalhos dos grupos dourados com +/−, "(n)", total em moedas à direita e filete; clique dobra/abre; com busca não dobram | ⬜ |
| R65-053 | Treinador · J-04 | Mouse no cabeçalho "Ensinadas por missão": a dica dele | ⬜ |
| R65-054 | Treinador · J-05 | Clique numa habilidade: linha ciano (sob o mouse também); Aprender aprende; profissão nova pergunta antes | ⬜ |
| R65-055 | Treinador · J-06 | "Treinar tudo (total)" compra o disponível como antes | ⬜ |
| R65-056 | Treinador · J-07 | "Janela do jogo": a do jogo aparece com os filtros que o jogador deixou; `/foui trainer` volta a nossa com todos os filtros | ⬜ |
| R65-057 | Treinador · J-08 | X da nossa encerra a conversa (falar de novo reabre); afastar-se fecha a nossa | ⬜ |
| R65-058 | Treinador de ajudante · J-09 | Abre a janela do jogo | ⬜ |
| R65-059 | Opções > Jogo > Treinador e Fabricação · J-10 | Mesmas linhas; "Tamanho da janela" muda ao arrastar; "Voltar a janela..." recoloca; desligar com a nossa aberta passa para a do jogo | ⬜ |
| R65-060 | Profissões · J-11 | Abrir uma profissão: a nossa abre (a do jogo some como antes); "Janela do jogo" no título, dica igual | ⬜ |
| R65-061 | Profissões · J-12 | Com a nossa aberta, abrir o personagem (C): ele abre no lugar de sempre e a profissão não fecha (o estacionar ficou) | ⬜ |
| R65-062 | Profissões > marcadores · J-13 | Profissões, cada profissão e Subir nível: clique troca a página; o da página (ou da profissão aberta) fica ciano | ⬜ |
| R65-063 | Profissões > Receitas · J-14 | Categorias com +/−, contagem à direita e filete no pé; clique dobra; a busca mostra todas | ⬜ |
| R65-064 | Profissões > Receitas · J-15 | Clique numa receita: linha ciano; a quantidade volta a 1; − / + / Máx (Máx = o que as bolsas permitem; digitar mais limita) | ⬜ |
| R65-065 | Profissões > Receitas · J-16 | "Adicionar à lista de compras" usa a quantidade escolhida | ⬜ |
| R65-066 | Profissões > Receitas · J-17 | Fabricar 3: "Fabricando 1 / 3"... com trilho; "Pronto: 3" e depois a barra some com o trilho | ⬜ |
| R65-067 | Profissões > Receitas · J-18 | Receita de encantamento: sem o controle de quantidade nem "Fabricar tudo"; a nota aparece | ⬜ |
| R65-068 | Profissões > Profissões · J-19 | Cartões com a barra de perícia como antes; cartão vazio sem trilho; magias por clique e arrasto funcionam (também depois de um combate) | ⬜ |
| R65-069 | Profissões > Subir nível · J-20 | Cada linha: custo de uma fabricação à direita do nome e "x / ponto" embaixo; sem preço visto "?", com parte vista "≥ ..." | ⬜ |
| R65-070 | Profissões > Subir nível · J-21 | Dica da linha: Custo por fabricação, Custo por ponto e cada reagente "2 x Nome" com preço e "(vendedor)", "(visto hoje)", "(visto há 2 d)" ou "?" | ⬜ |
| R65-071 | Casa de leilões → Subir nível · J-22 | Buscar um reagente no leilão: depois o "?" dele vira preço; sem nenhum preço visto, a ordem das sugestões é a de antes | ⬜ |
| R65-072 | Painel do guia (opção desligada ou "Janela do jogo") · J-23 | "x / ponto" à direita do nome; dica igual à do R65-J-21 | ⬜ |
| R65-073 | Lista de compras · J-24 | Mais larga; cada material que falta tem o preço do que falta (ou "?" cinza); "Total a comprar" no pé ("≥" se falta algum preço); sem nada faltando, o total some | ⬜ |
| R65-074 | Lista de compras · J-25 | Dica de um material: "Preço: X cada (visto há N d)" e "A comprar: n → total"; sem preço: "?" e a nota | ⬜ |
| R65-075 | Lista de compras + casa de leilões · J-26 | Buscar um material da lista: em cerca de 1 s o preço aparece na lista | ⬜ |
| R65-076 | Qualquer um acima · J-27 | O sinal "≥" aparece como sinal (não quadrado nem vazio) | ⬜ |

### Grimório em janela própria

| # | O quê | Como testar | ✔ |
|---|---|---|---|
| R65-077 | Reiniciar o jogo · G-01 | Arquivos novos (Spellbook/, Training/Rows.lua): carrega sem erro | ⬜ |
| R65-078 | Grimório · G-02 | P abre a nossa janela "Grimório" (medalhão do grimório, marcadores Magias e O que treinar); a do jogo não pisca | ⬜ |
| R65-079 | Grimório · G-03 | P de novo fecha; o botão do grimório no micromenu também alterna | ⬜ |
| R65-080 | Magias · G-04 | Seções por linha (classe, Geral, profissões, Ajudante) com contagem; colunas Magia/Nível/Custo/Recarga e a marca; clique no cabeçalho dobra | ⬜ |
| R65-081 | Magias · G-05 | Busca sem acento acha pelo nome ou grau; Mostrar (Ativas, Passivas, Novas, Fora das barras) e Só o grau mais alto filtram e ficam ao reabrir | ⬜ |
| R65-082 | Magias · G-06 | Clique numa magia lança; shift+clique põe o link no chat sem lançar; arrastar põe na barra | ⬜ |
| R65-083 | Magias (com ajudante) · G-07 | Clique numa magia do Ajudante lança; clique direito liga/desliga o automático (marca Automático/Manual troca) | ⬜ |
| R65-084 | Magias (classe com grupo de magias) · G-08 | A linha do grupo diz "N magias" e as magias dele vêm abaixo, recuadas; clique numa lança | ⬜ |
| R65-085 | Magias · G-09 | Lançar uma magia com recarga: a coluna Recarga conta (1:23, 45 s) e esvazia no fim | ⬜ |
| R65-086 | Magias · G-10 | Aprender magia no treinador e abrir: ela tem "Nova" (ciano) e aparece em Mostrar > Novas; fechar e abrir: não é mais nova | ⬜ |
| R65-087 | Combate · G-11 | Janela aberta ao entrar em combate: a dica diz que só mostra; clique não lança; a janela move, rola e fecha (Esc e X) sem "Ação bloqueada" | ⬜ |
| R65-088 | Combate · G-12 | Ao sair do combate o clique volta a lançar | ⬜ |
| R65-089 | Combate · G-13 | P em combate abre o grimório do jogo; se a nossa estava aberta, fecha | ⬜ |
| R65-090 | Barra de título · G-14 | "Talentos" abre os talentos do jogo e fecha a nossa; P nos talentos volta para a nossa | ⬜ |
| R65-091 | Barra de título · G-15 | Sem ponto de talento ainda (antes do nível 10): "Talentos" fica cinza | ⬜ |
| R65-092 | Barra de título · G-16 | "Janela do jogo" abre o livro do jogo (páginas sem a nossa skin, moldura nossa); clique numa magia dele lança sem "Ação bloqueada"; fechar e P: a nossa | ⬜ |
| R65-093 | O que treinar · G-17 | Grupos, Nível na cor da dificuldade, Preço (vermelho sem dinheiro), Requer; busca; cabeçalho dobra; "Já aprendidas" começa fechado | ⬜ |
| R65-094 | Opções > Jogo > Grimório · G-18 | Desligar "Nossa janela do grimório": a nossa fecha; P abre o livro do jogo já vestido, com "O que treinar" e "Todas as magias" | ⬜ |
| R65-095 | Livro do jogo (nossa desligada) · G-19 | As duas páginas nossas com a mesma linha, cabeçalho, rolagem e aviso de lista vazia (WINA-08); a busca do livro filtra as duas | ⬜ |
| R65-096 | Livro do jogo (nossa desligada) · G-20 | A sugestão "Fora das barras" da busca do livro não esvazia as nossas páginas | ⬜ |
| R65-097 | Opções > Jogo > Grimório · G-21 | Tamanho da janela muda a escala; "Voltar a janela" a recoloca | ⬜ |
| R65-098 | Chat · G-22 | `/foui spells` alterna a nossa janela; `/foui spells jogo` e `/foui spells talentos` só explicam no chat que os links da barra de título (e as teclas do jogo) abrem essas janelas; nada abre por comando | ⬜ |
| R65-099 | Micromenu · G-23 | Alerta de magia nova (troca de especialização) clicado: a nossa abre com a magia selecionada (ciano) e rolada até ela | ⬜ |

### Medidor de dano próprio (desligado por padrão)

| # | O quê | Como testar | ✔ |
|---|---|---|---|
| R65-100 | Login (depois de reiniciar o jogo) · H-01 | Sem mexer em nada: nenhum painel novo; o medidor do jogo como antes (com a skin) | ⬜ |
| R65-101 | Opções > Interface > Medidor de dano · H-02 | Ligar "Medidor de dano do ForeverUI": o nosso painel aparece embaixo à direita e o do jogo some, sem `/reload` | ⬜ |
| R65-102 | Luta sozinho contra um bicho · H-03 | Durante a luta a linha atualiza: "1. Nome", valor e "(por segundo)", barra na cor da classe, filete ciano na sua linha, tempo correndo no cabeçalho | ⬜ |
| R65-103 | Depois da luta, mouse sobre a sua linha · H-04 | Dica com Total, Por segundo, Parte em %, e "Magias" com ícone, valor e % | ⬜ |
| R65-104 | Durante a luta, mouse sobre a linha · H-05 | Dica diz que a parte e as magias aparecem depois da luta; nenhum erro Lua | ⬜ |
| R65-105 | Clique no nome do modo (ou botão direito no painel) · H-06 | Menu com Dano/Cura/Ações; trocar para DPS mostra o por segundo primeiro e o total entre parênteses; Interrupções sem por segundo | ⬜ |
| R65-106 | Clique em "Atual" (ciano) · H-07 | Menu com as lutas anteriores e a duração, Luta atual, Geral; escolher uma luta antiga mostra os números dela | ⬜ |
| R65-107 | Menu da sessão > Zerar todas as lutas · H-08 | Pergunta antes; aceitando, o painel fica "Nada nesta luta ainda" | ⬜ |
| R65-108 | Arrastar o cabeçalho; mouse no canto inferior direito · H-09 | O painel move; a alça aparece e redimensiona; cabem mais ou menos linhas; `/reload` mantém lugar e tamanho | ⬜ |
| R65-109 | Modo de Edição · H-10 | Caixa "Medidor de dano" sobre o painel: arrastar move, botão direito volta ao lugar inicial, as opções da caixa aparecem | ⬜ |
| R65-110 | Em grupo com mais nomes do que cabem · H-11 | Roda do mouse rola as linhas; rolando, a sua linha fica na última vaga | ⬜ |
| R65-111 | Masmorra, luta com chefe · H-12 | Durante a luta as linhas continuam (nomes, valores, barras, ordem); se aparecer "o jogo esconde esta lista", anotar; nenhum erro Lua | ⬜ |
| R65-112 | Modo Mortes, depois de alguém morrer · H-13 | Linha com o tempo da morte; clique abre o resumo da morte (a nossa janela do DeathLog) | ⬜ |
| R65-113 | Opções: Mostrar "Em combate" · H-14 | Painel aparece ao entrar em combate e some uns 10 s depois do fim; "Em grupo" só em grupo | ⬜ |
| R65-114 | Opções: altura das barras, opacidade, ícones de classe, travar · H-15 | Mudam na hora; travado, o cabeçalho não arrasta e a alça não aparece | ⬜ |
| R65-115 | Desligar "Medidor de dano do ForeverUI" · H-16 | O nosso some e o do jogo volta (com a skin) | ⬜ |
| R65-116 | Ligado, com "Esconder o medidor do jogo" · H-17 | Depois de lutas o nosso continua com números. **Se ficar vazio** (com a dica "Se continuar vazio…"), desligar "Esconder o medidor do jogo": os números voltam? Anotar | ⬜ |
| R65-117 | `/foui meter`, `/foui meter reset`, `/foui meter place` · H-18 | Liga/desliga com a linha no chat; zerar pergunta antes; place volta o painel ao lugar e tamanho iniciais | ⬜ |

### Mapa, minimapa e destino no mundo

| # | O quê | Como testar | ✔ |
|---|---|---|---|
| R65-118 | Mapa próprio · B-01 | Reiniciar o jogo e abrir o mapa: arte, névoa, cores de nível, rótulo sob o cursor e marcas do grupo como antes; nenhum erro em `/foui debug` | ⬜ |
| R65-119 | Mapa próprio, zona com Spoken Places · B-02 | Passar o mouse numa área com história: nome em ciano, luz na peça e dica; o clique abre a história | ⬜ |
| R65-120 | Mapa próprio + DungeonJournal · B-03 | Marcadores do DJ no mapa próprio; navegar para outra zona: a linha "marcadores em X" acima da linha de níveis | ⬜ |
| R65-121 | Mapa próprio · B-04 | Missões do registro: selecionar e rastrear com Shift+clique no distintivo; o passo da missão selecionada em outro mapa continua aparecendo | ⬜ |
| R65-122 | Mapa próprio, continente com muita coleta · B-05 | Abrir, dar zoom e trocar de zona e voltar: os mesmos pinos (masmorras, píeres, voos, cemitérios, coleta, quem dá missão) de antes; menos pico em `/foui cpu` | ⬜ |
| R65-123 | Mapa próprio · B-06 | Ctrl+clique para marcar um destino: o anel aparece no pino mais próximo e o pino extra do destino só onde não há pino; desmarcar some | ⬜ |
| R65-124 | Coleta · B-07 | Colher uma erva com o mapa aberto na zona: o pino novo aparece (a memória da coleta é solta) | ⬜ |
| R65-125 | Quem dá missão · B-08 | Aceitar, completar e entregar uma missão: os "!"/"?" do mapa e do minimapa mudam como antes | ⬜ |
| R65-126 | Opções do mapa / filtro · B-09 | Desligar e religar Masmorras, Serviços (um tipo), "Só os meus" da coleta: os pinos somem e voltam na hora | ⬜ |
| R65-127 | Minimapa · B-10 | Mudar o rastreio de um serviço (ferreiro, estalajadeiro): o pino do minimapa aparece e some | ⬜ |
| R65-128 | Mestre de voo · B-11 | Falar com um mestre de voo novo: o voo cinza do mapa vira colorido | ⬜ |
| R65-129 | Migalhas do mapa próprio · B-12 | Numa zona: a migalha da zona e a do continente têm a seta; a seta abre a lista dos irmãos com o atual marcado; escolher um abre a zona no nosso mapa | ⬜ |
| R65-130 | Migalhas · B-13 | Mapa de cidade e mapa-múndi: seta só onde há irmãos; o texto continua centrado e as migalhas não se sobrepõem | ⬜ |
| R65-131 | Minimapa, mundo aberto · C-01 | Andar, girar e dar zoom (roda e além do zoom máximo): o minimapa próprio, os pinos e a seta acompanham sem tremer | ⬜ |
| R65-132 | Minimapa, "girar minimapa" ligado · C-02 | As letras N/L/S/O giram com o personagem; desligar volta as letras ao lugar fixo | ⬜ |
| R65-133 | Entrar numa masmorra · C-03 | O minimapa do jogo aparece, sem os nossos pinos; sem "girar", a seta é a do jogo; nenhum erro | ⬜ |
| R65-134 | Masmorra com "girar minimapa" ligado · C-04 | As letras da bússola somem dentro da instância e voltam ao sair | ⬜ |
| R65-135 | Sair da masmorra · C-05 | O minimapa próprio, os pinos e a seta pintada voltam sozinhos | ⬜ |
| R65-136 | `/foui cpu` parado na cidade · C-06 | O custo do Map por quadro é menor que antes (um `OnUpdate` só no lugar de 3 ou 4) | ⬜ |
| R65-137 | `/way 45 50` numa zona aberta · C-07 | Anel ciano no mundo sobre o lugar, com o nome da zona e "N m" embaixo; os cliques no mundo passam por ele | ⬜ |
| R65-138 | Destino marcado, girar a câmera de costas · C-08 | O anel vai para a borda da tela com a seta ciano apontando para o lugar; só a distância aparece | ⬜ |
| R65-139 | Andar até o destino · C-09 | A 40 m o anel pulsa e a distância fica ciano; a 8 m vira ✓ "Chegou" e some depois de uns 3 s | ⬜ |
| R65-140 | Depois de chegar · C-10 | Afastar-se mais de 25 m faz o marcador voltar (se o destino ainda estiver acompanhado) | ⬜ |
| R65-141 | Opções > Mapa > Informações · C-11 | Desligar "Destino no mundo": o anel some na hora; religar: volta | ⬜ |
| R65-142 | `/foui map destino` com um destino · C-12 | Duas linhas no chat (quadro do jogo, estado, na tela, preso na borda, distância...): **colar o resultado** se o anel não aparecer | ⬜ |
| R65-143 | Destino marcado e entrar numa masmorra · C-13 | Nada no mundo dentro dela; ao sair, o anel volta | ⬜ |
| R65-144 | Minimapa próprio, missão acompanhada fora da vista · C-14 | A seta na borda é a nova (amarela, pintada) e aponta certo | ⬜ |
| R65-145 | Mapa da masmorra (abrir o mapa numa masmorra) · C-15 | Os pinos dos chefes mostram a caveira pintada; um item de missão sem ícone mostra a "?" pintada, inteira | ⬜ |

### Hub: CVar segurada por dono, Brilho dividido, contador da pesca

| # | O quê | Como testar | ✔ |
|---|---|---|---|
| R65-146 | Login · D-01 | Reiniciar o jogo: nenhum erro, nenhum aviso "string ... defined twice" | ⬜ |
| R65-147 | Brilho · D-02 | Chegar perto de um veio/erva/baú: a luz, o nome e o ícone aparecem como antes | ⬜ |
| R65-148 | Janela do brilho (`/foui glow`) · D-03 | Todas as abas com rótulos e dicas em português; prévia 3D com legenda ("ao alcance"...) | ⬜ |
| R65-149 | Opções > Tela e brilho · D-04 | "Abrir a janela do brilho" e a nota acima dele com texto (não vazio) | ⬜ |
| R65-150 | `/foui glow status` · D-05 | Lista as CVars com o valor atual e, entre parênteses, o seu valor original | ⬜ |
| R65-151 | `/foui glow off` e `/console SoftTargetInteract` · D-06 | Desligado: o valor volta ao seu (o de antes do addon); `/foui glow on` põe 3 de novo | ⬜ |
| R65-152 | `/reload` com o brilho ligado · D-07 | Brilho funciona depois do reload; `/foui glow status` mostra os mesmos originais | ⬜ |
| R65-153 | Silhueta · D-08 | Objeto atrás do personagem: a luz é recortada em volta dele como antes; "Mostrar a área" desenha o contorno | ⬜ |
| R65-154 | Som da pesca · D-09 | Com "Realçar o som da pesca", lançar: volumes mudam; 4 s depois da linha voltar, voltam aos seus (música toca de novo) | ⬜ |
| R65-155 | HUB-02 · D-10 | Deixar "Som em segundo plano" (Gráficos/Câmera) desligado, lançar e dar `/reload` com a linha na água: a opção continua desligada | ⬜ |
| R65-156 | Logout pescando · D-11 | Sair do jogo com a linha na água; entrar com o addon desligado: volumes normais | ⬜ |
| R65-157 | Volume durante a pesca · D-12 | Mudar o volume geral nas opções do jogo com a linha na água: volta ao da pesca na hora; depois da linha, fica o valor que você escolheu | ⬜ |
| R65-158 | Brilho de missão (Sparkles) · D-13 | Desmarcar "brilho em itens de missão": aviso de reiniciar aparece (se o seu valor era desligado); marcar de novo: volta a brilhar | ⬜ |
| R65-159 | Contador · D-14 | Lançar a linha: o painel "Pesca" aparece com Lances 1 | ⬜ |
| R65-160 | Contador · D-15 | Pescar um peixe: Peixes 1; a dica lista o peixe com ícone e x1, em "Esta sessão" e na zona | ⬜ |
| R65-161 | Contador · D-16 | Pescar alguns minutos: aparece "N/h" (antes de 1 min mostra "-") | ⬜ |
| R65-162 | Contador, cardume · D-17 | Pescar num cardume: a fisgada conta igual | ⬜ |
| R65-163 | Contador · D-18 | Linha que volta sem peixe: conta o lance, não o peixe | ⬜ |
| R65-164 | Contador · D-19 | Parar de pescar: o painel some ~3 min depois | ⬜ |
| R65-165 | Contador · D-20 | Clique direito no painel: "sessão de pesca zerada" no chat; Peixes/Lances 0; o total da zona na dica continua | ⬜ |
| R65-166 | Contador · D-21 | `/reload` e lançar de novo: a sessão continua de onde estava | ⬜ |
| R65-167 | Modo de Edição · D-22 | O contador aparece como caixa "Contador da pesca", arrasta e "Redefinir" volta ao lugar padrão | ⬜ |
| R65-168 | Opções > Comerciante e saque > Pesca · D-23 | Desmarcar "Contador da pesca": o painel some e não volta ao lançar; o botão "Zerar a sessão" funciona | ⬜ |
| R65-169 | Saque comum · D-24 | Saquear um corpo ou baú: nada conta no contador | ⬜ |

### Chat, quadros de unidade, procurar grupo e bolsas

| # | O quê | Como testar | ✔ |
|---|---|---|---|
| R65-170 | Chat, barra de canais · E-01 | Clique numa letra de um canal que ainda não tem aba: a aba é criada e selecionada, já com as linhas recentes (como antes) | ⬜ |
| R65-171 | Chat, barra de canais · E-02 | Com outra aba selecionada, um clique na letra de um canal que já tem aba: a aba dele é selecionada na hora (um clique, sem brilho) | ⬜ |
| R65-172 | Chat, barra de canais, em combate · E-03 | Em combate, clique na letra de um canal que já tem aba: a aba é selecionada; nenhum "ação bloqueada" no capturador | ⬜ |
| R65-173 | Chat, muitas abas · E-04 | Com a aba do canal além da largura do dock (">>"), clique na letra: a aba é selecionada e o dock rola até ela | ⬜ |
| R65-174 | Chat, taint · E-05 | Depois de R65-E-02 a R65-E-04, `/foui taint`: vazio (nenhuma linha do ChatTabs ou da ChatBar) | ⬜ |
| R65-175 | Quadros de unidade, alvo · E-06 | Troque entre jogador (cor de classe), criatura hostil, neutra e amiga: cores certas na hora da troca | ⬜ |
| R65-176 | Quadros de unidade, alvo · E-07 | Mire um mob que outro jogador já bateu (tapped): barra cinza; e um jogador que ligou o PvP: a cor muda sem trocar de alvo | ⬜ |
| R65-177 | Quadros de unidade, druida · E-08 | Troque de forma (urso/gato): a cor da barra de energia acompanha a forma | ⬜ |
| R65-178 | Quadros de unidade, alvo do alvo · E-09 | Troque o alvo do seu alvo: a cor do quadro do alvo do alvo acompanha em até ~1 s | ⬜ |
| R65-179 | Quadros de grupo · E-10 | Membro que desconecta: barra cinza; ao voltar, cor de classe. Opções > Quadros > cor de classe do grupo liga/desliga e repinta na hora | ⬜ |
| R65-180 | Procurar grupo (`/foui groups`) · E-11 | Primeira abertura depois da mudança: a janela abre no mesmo lugar e no mesmo tamanho de antes (migração) | ⬜ |
| R65-181 | Procurar grupo · E-12 | Mover e redimensionar a janela, `/reload`, abrir: mesmo lugar e tamanho | ⬜ |
| R65-182 | Opções > Procurar grupo · E-13 | "Restaurar janela": a janela volta ao alto da tela, no tamanho padrão (aberta ou fechada) | ⬜ |
| R65-183 | Procurar grupo, trilho · E-14 | Os três ícones do trilho são os pintados (criar anúncio, procurar, quem), iguais às abas da janela do jogo | ⬜ |
| R65-184 | Procurar grupo, lista · E-15 | Um líder da guilda e um amigo nos resultados e nos sussurros: marcas pintadas (guilda, amigos) com a dica certa; botão "Pedir para entrar" com o balão pintado; engrenagem do tema nos filtros | ⬜ |
| R65-185 | Bolsas, barra de bolsas · E-16 | Com um espaço de bolsa vazio: mochila pintada em cinza e meio transparente; bolsas equipadas com o ícone delas | ⬜ |
| R65-186 | Bolsas · E-17 | Item de missão: filete amarelo no espaço e halo suave em volta; item que começa missão: o "!" continua | ⬜ |
| R65-187 | Chat, barra de canais · E-18 | Clique direito na letra de um canal com aba: abre o menu da própria aba (renomear, fechar...); a dica da letra mostra a linha do clique direito | ⬜ |
| R65-188 | Chat, menu "+" das abas · E-19 | Desmarque um canal com aba: a aba não fecha; ela é apontada com "Clique direito nesta aba: Fechar janela"; fechar pelo menu da aba funciona e, depois, a letra volta a criar a aba | ⬜ |
| R65-189 | Chat, masmorra · E-20 | Após `/reload` (abas já existentes), entre numa masmorra, selecione uma aba pela barra e receba um sussurro que abre janela temporária: nenhum erro no capturador; `/foui taint` vazio | ⬜ |
| R65-190 | Chat, mover · E-21 | Arraste o chat (ou mova pelo Modo de Edição) e redimensione: o clique nas letras continua no lugar certo (realce e dica na letra sob o mouse) | ⬜ |
| R65-191 | Chat, fade do HUD · E-22 | Com o fade do chat ligado, entre em combate e deixe o chat esmaecer: nenhum "ação bloqueada"; ao passar o mouse, as letras voltam e o clique seleciona a aba | ⬜ |

### Conversa: divisão, Theme, melhor recompensa e ícones

| # | O quê | Como testar | ✔ |
|---|---|---|---|
| R65-192 | Conversa (gossip) · F-01 | Falar com um NPC de várias opções: janela, cabeçalho com retrato e reputação, opções numeradas e rodapé iguais a antes; 1-9 e Esc funcionam | ⬜ |
| R65-193 | Conversa, missão · F-02 | Aceitar uma missão pela lista do NPC: abre a página da missão (faixa e etiquetas coloridas como antes), Espaço aceita, a janela some e volta à lista | ⬜ |
| R65-194 | Conversa, texto · F-03 | A fala do NPC (texto morno, barra dourada) e os objetivos (losango) com o mesmo espaço entre linhas de antes; títulos de seção em maiúsculas douradas | ⬜ |
| R65-195 | Conversa, entrega · F-04 | Missão em andamento: botão Continuar travado, a nota com o cadeado (agora o cadeado pintado, laranja) e o motivo | ⬜ |
| R65-196 | Conversa, recompensa · F-05 | Missão com 2 ou mais escolhas: moeda pintada no cartão de maior preço e "+N%" no de melhor melhoria; Tab e 1-9 escolhem | ⬜ |
| R65-197 | Chat · F-06 | Na mesma entrega: a linha "valor/melhoria" do Hub aparece **uma vez** no chat | ⬜ |
| R65-198 | Janela do jogo (skin da conversa desligada) · F-07 | Entregar missão com escolhas: a moeda pintada no botão de maior preço e o "+N%" no de melhoria | ⬜ |
| R65-199 | Conversa, recompensa · F-08 | Missão que cobra ouro: o 1º Espaço só troca o botão para "Pagar X e concluir"; o 2º paga (R64 intacto) | ⬜ |
| R65-200 | Conversa, recompensas · F-09 | XP em roxo claro na linha "Você receberá"; item que não pode usar com o ícone em vermelho (um pouco mais claro que antes) | ⬜ |
| R65-201 | Conversa, objeto · F-10 | Missão de um quadro de avisos ou de um item: o retrato reserva é o livro pintado | ⬜ |
| R65-202 | Livro · F-11 | Ler um livro ou uma carta: título e texto na mesma fonte e espaço de antes; setas e Espaço viram a página | ⬜ |
| R65-203 | Masmorra · F-12 | Com "Usar a janela do jogo em masmorras", entrar numa masmorra: volta a janela do jogo; sair: volta a nossa | ⬜ |
| R65-204 | Conversa → serviço · F-13 | Escolher "treinar"/"comprar" num NPC: a conversa some sem fechar a janela do serviço | ⬜ |
| R65-205 | Conversa com um NPC de várias opções · L-01 | As opções aparecem como cartões escuros de filete fino; com o mouse em cima, fundo e filete acendem como antes | ⬜ |
| R65-206 | Conversa, opção já escolhida (ex.: voltar a um NPC de missão em andamento) · L-02 | A opção escolhida fica mais apagada (fundo de campo, filete fraco) e acende com o mouse, como antes | ⬜ |
| R65-207 | Janela de missão com recompensas à escolha (verde/azul/roxo) · L-03 | O filete de cada cartão de recompensa tem a cor da qualidade do item, como antes | ⬜ |
| R65-208 | Entregar missão que pede itens · L-04 | O cartão do item pedido tem o filete na cor da qualidade, como antes | ⬜ |

### Textos num padrão só

| # | O quê | Como testar | ✔ |
|---|---|---|---|
| R65-209 | `/reload` (cliente ptBR) · K-01 | Nenhum erro de Lua ao carregar (em especial "string X defined twice") | ⬜ |
| R65-210 | Opções > páginas do Hub (Bolsas, Vendedor, Personagem, Chat, Dicas, Tela/Brilho, Janelas, Profissões, Gráficos e câmera) · K-02 | Nenhum rótulo vazio, chave crua (`OPT_...`) ou em inglês | ⬜ |
| R65-211 | Opções > Mapa, Minimapa, Procurar grupo e Geral · K-03 | Idem; em Geral, a lista de módulos e as notas de comandos (/foui, mapa, /way) em português | ⬜ |
| R65-212 | Barra de canais do chat: mouse num botão de canal que já tem aba · K-04 | A dica mostra "Clique direito: o menu da própria aba (renomear, fechar...)" (antes faltava) | ⬜ |
| R65-213 | Botão "+" das abas do chat: marcar uma aba e depois desmarcar · K-05 | A aba é apontada com "Clique nesta aba para ler" e depois "Clique direito nesta aba: ..."; sem erro de Lua (antes dava erro) | ⬜ |
| R65-214 | Bolsas e banco · K-06 | Busca ("Buscar"), contadores, tipos de bolsa, menus e "Vender lixo" no vendedor em português | ⬜ |
| R65-215 | Mapa e minimapa · K-07 | Dicas dos pinos (masmorra, voo, raro, marcador), botão de filtro, bússola N/L/S/O, menu de rastreamento em português | ⬜ |
| R65-216 | `/foui groups` · K-08 | Filtros, lista, sussurros, "Limpar" e "Buscar" em português | ⬜ |
| R65-217 | `/foui`, `/foui map`, `/way 999`, `/foui errors` · K-09 | Lista de comandos, ajuda do mapa, uso do /way e janela de erros em português | ⬜ |
| R65-218 | Janela de Amigos ou Guilda · K-10 | "visto há 3 d" e afins (F.Ago) aparecem como antes | ⬜ |

### Revisão final e costuras

| # | O quê | Como testar | ✔ |
|---|---|---|---|
| R65-219 | Vendedor, em combate (apanhando de algo perto de um vendedor) · V1-01 | Com a nossa janela aberta, fechar pelo X: a conversa termina sem a linha vermelha de ação bloqueada; depois, clique direito numa poção das bolsas a usa (não vende) | ⬜ |
| R65-220 | Treinador, em combate · V1-02 | Fechar a nossa pelo X: a conversa com o treinador termina, sem linha vermelha; falar de novo reabre | ⬜ |
| R65-221 | Caixa de correio, em combate · V1-03 | Fechar a nossa pelo X: a sessão termina sem linha vermelha (clicar de novo na caixa reabre) | ⬜ |
| R65-222 | Vendedor, treinador e correio, fora de combate · V1-04 | Fechar pelo X continua fechando a do jogo e a conversa como antes; "Janela do jogo" continua passando para a do jogo sem fechar a conversa | ⬜ |
| R65-223 | Destino no mundo, depois uma missão · V2-01 | `/way 45 50` (o nosso anel aparece), depois acompanhar uma missão: `/dump SuperTrackedFrame:GetFrameStrata()` dá `BACKGROUND`; nenhum erro em `/foui debug` | ⬜ |
| R65-224 | Mapa, clique num pino · Z-01 | Clicar numa masmorra, num voo, num raro e num marcador seu: o marcador no mundo mostra o nome do lugar (não o da zona) | ⬜ |
| R65-225 | `/way 45 33 Veio de cobre` · Z-02 | O marcador no mundo mostra "Veio de cobre"; `/way 45 33` sem nome mostra o nome da zona; `/way` errado mostra o uso com `[nome]` | ⬜ |
| R65-226 | Bestiário, "visto em" · Z-03 | Clicar num lugar onde o NPC foi visto: o mapa abre com o destino e o marcador no mundo mostra o nome do NPC | ⬜ |
| R65-227 | Mapa > esmaecer ao andar · Z-04 | Ligado: `/dump GetCVar("mapFade")` dá "0". Desligar a opção: volta ao valor de antes. Sair do jogo com a opção ligada e entrar com o addon desligado: o `mapFade` é o seu | ⬜ |
| R65-228 | `/foui spells jogo` e `/foui spells talentos` · Z-05 | Só uma linha no chat explicando os links da barra de título; nada abre. `/foui spells` abre e fecha a nossa janela | ⬜ |
| R65-229 | Em combate: J (guilda), O (amigos), `/macro` · Z-06 | A janela do jogo abre e fica (o jogo não deixa escondê-la em combate); a nossa fecha se estava aberta; sem linha vermelha. Fora de combate, a nossa abre como antes (V1-02) | ⬜ |
| R65-230 | Macros, "Janela do jogo" em combate · Z-07 | Só a linha de erro do jogo ("não em combate"); nada muda. Fora de combate abre a do jogo (V1-03) | ⬜ |
| R65-231 | Correio com uma carta aberta na janela do jogo, entrar em combate e `/foui mail` · Z-08 | Sem linha vermelha; a carta do jogo fica atrás da nossa até o combate acabar (V1-04) | ⬜ |
| R65-232 | Guilda > Guilda com informações longas (que rolam), "Editar" · Z-09 | Só a barra de rolagem do editor; "Cancelar" ou "Salvar": a barra das informações volta se o texto ainda rola (V1-05; a correção é no `UI.ScrollArea`, vale para toda área que se esconde) | ⬜ |
| R65-233 | Medidor ligado com "Esconder o medidor do jogo", sair do jogo, desligar o ForeverUI na lista de addons e entrar · Z-10 | O medidor do jogo está de volta como você tinha (V2-01) | ⬜ |
| R65-234 | Brilho dos itens de missão ligado, **reiniciar o jogo** (não `/reload`) · Z-11 | Os itens de missão continuam brilhando depois de reabrir o jogo (V2-02) | ⬜ |
| R65-235 | Campo de batalha, morrer · Z-12 | Os cemitérios do campo aparecem no mapa e no minimapa (V2-03) | ⬜ |
| R65-236 | `/way Veio de cobre 45 33` · Z-13 | O destino se chama "Veio de cobre" (o texto antes dos números também vale) | ⬜ |

### Correções depois do primeiro teste (17/12/2026)

O grimório quebrava a lista (rolar, recolher, trocar de aba) com "Cannot anchor protected frames to regions": os botões seguros estavam ancorados nas linhas. Agora ficam num suporte no `UIParent` (`Kit.SecureLayer`), como os da barra de canais; a visão geral de Profissões tinha o mesmo defeito. O botão "Marcador de Mapa" do jogo passou a funcionar no nosso mapa, e a caixa de acompanhar do registro de missões ganhou folga. Basta `/reload`.

| # | O quê | Como testar | ✔ |
|---|---|---|---|
| R65-237 | Grimório · G2-01 | `/reload`, P: abre na aba Magias sem nenhum erro no capturador (`ScrollBoxViewUtil.lua:42` e `Cast.lua:133` sumiram) | ⬜ |
| R65-238 | Grimório, roda · G2-02 | Com o ponteiro sobre as linhas de magia, a roda do mouse rola a lista (uma vez por clique da roda, sem pular o dobro) | ⬜ |
| R65-239 | Grimório, barra · G2-03 | Arrastar o polegar da barra de rolagem e clicar nas setas dela: a lista rola | ⬜ |
| R65-240 | Grimório, seções · G2-04 | Clicar num cabeçalho recolhe a seção e clicar de novo abre; as linhas de baixo sobem e descem junto | ⬜ |
| R65-241 | Grimório, abas · G2-05 | Trocar entre Magias e O que treinar várias vezes: a página troca; em O que treinar, clicar numa linha não lança nada | ⬜ |
| R65-242 | Grimório, lançar · G2-06 | Clicar numa magia (ex.: uma de cura ou um buff) lança; depois de rolar a lista, clicar noutra lança a magia certa (a da linha sob o ponteiro, a dica bate) | ⬜ |
| R65-243 | Grimório, borda da lista · G2-07 | Rolar até uma linha ficar meio cortada no alto ou embaixo: clicar na parte visível lança; clicar logo acima da lista (busca, Mostrar) usa a busca/Mostrar, sem lançar | ⬜ |
| R65-244 | Grimório, ajudante · G2-08 | Clique direito numa magia do ajudante com automático liga/desliga o automático | ⬜ |
| R65-245 | Grimório, arrastar · G2-09 | Arrastar uma magia da lista para a barra de ações: ela fica na barra | ⬜ |
| R65-246 | Grimório, link · G2-10 | Shift-clique numa magia com a caixa do chat aberta: o link entra no chat e a magia não é lançada | ⬜ |
| R65-247 | Grimório, mover · G2-11 | Arrastar a janela pela barra de título para outro lugar e redimensionar pelo canto: em até ~0,1 s, clicar numa magia lança (a dica aparece na linha certa) | ⬜ |
| R65-248 | Grimório, sobre outra janela · G2-12 | Abrir outra janela nossa (ex.: Profissões) por cima do grimório: clicar nela onde cobre as linhas não lança magia. Clicar no grimório para trazê-lo à frente: depois de ~0,1 s as magias voltam a lançar | ⬜ |
| R65-249 | Grimório, título · G2-13 | "Talentos" abre os talentos e "Janela do jogo" abre o livro do jogo (dica e realce do link com o mouse) | ⬜ |
| R65-250 | Grimório, combate · G2-14 | Com a janela aberta, entrar em combate: as magias não lançam pelo clique (a dica diz fora de combate), a janela move, rola, recolhe e fecha sem "ação bloqueada"; a dica e o arrastar funcionam | ⬜ |
| R65-251 | Grimório, depois do combate · G2-15 | Sair do combate com a janela aberta (e rolada durante o combate): clicar numa magia lança a da linha certa | ⬜ |
| R65-252 | Grimório, fechar · G2-16 | Fechar a janela (Esc) e clicar onde ficavam as linhas: nada é lançado | ⬜ |
| R65-253 | Profissões, visão geral · G2-17 | K: clicar numa magia de um cartão (ex.: Fundir, Pesca) usa a magia; arrastar para a barra funciona; o realce dourado aparece com o mouse | ⬜ |
| R65-254 | Profissões, mover e trocar · G2-18 | Mover a janela e clicar na magia de novo: usa. Ir para Receitas e clicar onde ficavam os cartões: nada é lançado | ⬜ |
| R65-255 | Profissões, combate · G2-19 | Em combate com a visão geral aberta: as magias não respondem, a janela move e fecha sem "ação bloqueada"; depois do combate voltam | ⬜ |
| R65-256 | Erros · G2-20 | Depois de tudo, `/foui errors` vazio e `/foui taint` sem linhas do Spellbook, Crafting ou Kit | ⬜ |
| R65-257 | Mapa, botão "Marcador de Mapa" (canto do mapa) · Z-14 | Clicar no botão e depois num ponto do nosso mapa: o destino é marcado ali (anel ciano, seta), o cursor é o alfinete do jogo enquanto o modo espera e o botão se desliga sozinho. Clicar num ícone nesse modo marca o destino no ícone, com o nome do lugar. Fechar o mapa no modo: o cursor volta ao normal | ⬜ |
| R65-258 | Registro de missões ao lado do mapa · Z-15 | A caixa de acompanhar de cada missão tem folga da borda direita, alinhada com o "−" dos cabeçalhos; o ícone de tipo e o título vêm junto; a contagem "0/3" fica alinhada sob a caixa | ⬜ |
| R65-259 | Mapa, destino solto (**reiniciar o jogo**: `Map/Media/Pins/waypoint.tga` é novo) · Z-16 | `/way 45 33`, Ctrl+clique num ponto vazio do nosso mapa ou o "Marcador de Mapa" do jogo: o destino aparece como um alfinete ciano com a ponta no lugar (sem anel, sem o marcador amarelo do jogo); clicar nele remove. Clicar num ícone (voo, masmorra, missão) continua a marcar com o anel ciano no próprio ícone, sem alfinete | ⬜ |
| R65-260 | Minimapa, destino solto · Z-17 | O mesmo do mapa: marcado solto, o alfinete ciano com a ponta no lugar (preso na borda quando está longe); marcado num pino do mapa ou do minimapa, o anel ciano em volta do lugar | ⬜ |
| R65-261 | Arte definitiva, trocas (**reiniciar o jogo**: folhas 73, 75, 76, 78, 79, 81, 85 e 86 criaram arquivos novos) · Z-18 | Correio: o medalhão é a caixa de correio nova. Amigos: a aba Ignorados e o amigo do Battle.net fora do jogo têm ícones próprios. Profissões: o marcador "Subir nível". Grimório: "Todas as magias" (livro do jogo) e "Magias" (nossa janela). Bolsas: a vaga vazia da barra é o ícone novo, em cinza. Procurar grupo: marcas de guilda e amigo e "Pedir para entrar". Opções > Casa de leilões: o ícone novo. Nenhum quadrado verde (textura faltando) | ⬜ |
| R65-262 | Arte definitiva, substituídas (só `/reload`: folhas 82, 83, 84 e 57-b) · Z-19 | Bolsas: botão "por tipo"; chat: botão Copiar; minimapa e destino no mundo: a seta da borda; conversa e janela de missão: a moeda do maior preço de venda | ⬜ |
| R65-263 | Minimapa, correio novo (`/reload`) | Com carta nova, o ícone no canto do minimapa é a mesma caixa de correio do medalhão da nossa janela de correio (não mais o envelope); some quando as cartas são lidas | ⬜ |
