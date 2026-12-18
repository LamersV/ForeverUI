# Plano: próximas janelas próprias

Análise de 13/12/2026, feita depois das janelas próprias de guilda, amigos, correio, profissões e casa de leilões. Nada daqui foi começado. Cada seção é uma janela possível: o que ganha sobre a skin atual, o que o código do jogo impõe, o que reaproveitar e o que conferir antes. A ordem é a recomendada (ganho por trabalho).

| # | Janela | Tipo | Tamanho | Recomendação |
|---|---|---|---|---|
| 1 | Treinador | janela própria | médio-pequeno | **feito em 14/12** (`Trainer/`, R52), esperando o teste no jogo |
| 2 | Vendedor | janela própria | médio | **feito em 14/12** (`Vendor/`, R53), esperando o teste no jogo |
| 3 | Macros | janela própria | médio | **feito em 14/12** (`Macros/`, R54), esperando o teste no jogo |
| 4 | Voo | gaveta ao lado do mapa de voo da skin | pequeno | **feito em 14/12** (`Map/FlightList.lua`, R55), esperando o teste no jogo |
| 5a | Grimório: aba "Todas" | página nossa dentro do grimório do jogo | médio-pequeno | **feito em 14/12** (`Blizzard/Training/All.lua`, R56), esperando o teste no jogo |
| 5b | Grimório: janela própria | janela própria (só o livro) | grande | **feito em 17/12** (`Spellbook/`, R65-G), a pedido do usuário; esperando o teste no jogo |
| — | Talentos, coleções, transmog, calendário, saque | — | — | não fazer (fim do documento) |

## Padrão comum a todas

- **Uma pasta por janela**, como `Guild/` e `Mailbox/`: `Core.lua` (tomar a janela do jogo, comando, eventos), `Window.lua` (a janela e as abas), uma página por arquivo. Entram no `!ForeverUI.toc` depois de `Blizzard/` e antes de `Core/Finish.lua`.
- **Receitas, nunca cópias** (`ARQUITETURA.md` seção 2): `Kit.Window`, `UI.List`/`UI.ScrollBox`, `Kit.SearchBox`, `Skin.RowHover`, `Kit.ItemButton`, `Kit.Medallion`, `Bars.RoundFill`. Busca sem acento, colunas que cabem e a ficha ao lado seguem o que guilda e amigos já fazem.
- **Tomar a janela do jogo.** Há duas famílias:
  - **Janela de sessão com NPC**, cujo `OnHide` encerra a sessão: `MerchantFrame_OnHide` chama `CloseMerchant` (e `CloseAllBags`), o `OnHide` da `TaxiFrame` chama `CloseTaxiMap`, e o da `ClassTrainerFrame` chama `CloseTrainer` (conferido em 14/12). A janela do jogo **fica aberta e invisível** enquanto a nossa está aberta: `Kit.Conceal`/`Kit.Reveal` (`Blizzard/Window.lua`, desde 14/12; o `Trainer/Core.lua` é o exemplo). Chame `Kit.Conceal` de novo depois de cada atualização da janela do jogo, para os frames novos dela também ficarem sem mouse.
  - **Janela sem sessão** (macros, grimório): é só esconder a do jogo e abrir a nossa, como o `Take` de `Guild/Core.lua` e `Friends/Core.lua`.
- **"Janela do jogo"** em toda janela própria, com o link "ForeverUI" na do jogo para voltar. A skin atual (`Blizzard/<X>.lua`) continua valendo para a janela do jogo e para quem desligar a opção.
- **Fechada, nenhum evento registrado.** Comando `/foui <x>`, opções com `S:AddPage` (grupo Jogo), dados em `ForeverUIDB.<x>`.
- **Fechamento de rodada:** mockup em `docs/interfaces/` (e no índice), roteiro R novo em `FUNCIONALIDADES.md`, luacheck 0 warnings, `check_strings.py` 0 repetidas. Arquivo novo pede **reiniciar o jogo**.
- **Código do jogo:** extrair com `tools/game/casc.py` o addon da janela para `temp/jogo/codigo/addons` antes de começar, se ainda não estiver lá. Hoje estão: `blizzard_uipanels_game` (vendedor, voo, bolsas), `blizzard_macroui`, `blizzard_trainerui` e `blizzard_apidocumentationgenerated` inteiro (14/12). Falta `Blizzard_PlayerSpells`, que já foi lido para a skin (o cabeçalho de `Blizzard/SpellBook.lua` resume o que se sabe dele). Um addon inteiro sai pelo TOC: `casc.id_by_name("interface/addons/<nome>/<nome>.toc")`, trocando `[Family]` por `Mainline` e `[Game]` por `Camelot` e tirando as anotações depois do espaço.

## 1. Treinador

**Feito em 14/12/2026:** `Trainer/` (Core, Window, Settings), roteiro R52 em `FUNCIONALIDADES.md`, mockup em `treinador.html` (cena "Nossa janela"). Saíram também as receitas `Kit.Conceal`/`Kit.Reveal` (`Blizzard/Window.lua`) e `F.Fold` (`Core/Core.lua`), e o "Treinar tudo" passou para `Training.Learnable`/`Training.TrainAll` (`Blizzard/Training/Core.lua`). O que segue abaixo é o plano original.

**Hoje:** `Blizzard/Trainer.lua` é a skin da `ClassTrainerFrame` (treinador de classe, de profissão e de pet). Ela **já tem "Aprender tudo"**: soma o que pode ser aprendido agora, chama `BuyTrainerService` do último índice para o primeiro e deixa de fora o que o jogo confirma antes (profissão nova, posto de profissão) e o treinador de pet (pontos de treino). O "O que treinar" do grimório (`Blizzard/Training/`) já mostra o plano completo da classe com os dados do What's Training.

**O que a janela própria ganha:**
- A lista agrupada como no "O que treinar": disponível agora, falta posto anterior, próximos 2 níveis, precisa de talento, mais tarde, conhecido (fechado). Cada grupo com contagem e preço total.
- O que este treinador **não** ensina mas a classe aprende (de missão, de outro treinador) aparece marcado, para o jogador não procurar no lugar errado.
- Busca sem acento e filtros (disponível, todos, só desta profissão).
- Profissões: a barra de perícia (`Bars.RoundFill`) e o próximo posto no topo, como em `Crafting/`.
- Um só código para a aba do grimório e para o treinador: `Training.Build`, `Training.ForClass`, `Training.IsKnown`, `Training.OnChange` (`Blizzard/Training/Core.lua`).

**O que reaproveitar:** a lógica do "Aprender tudo" sai de `Blizzard/Trainer.lua` para um lugar comum (as duas janelas chamam). As linhas do `Blizzard/Training/Tab.lua` (ícone na caixa, nível na cor da dificuldade, preço em vermelho além do dinheiro) viram as linhas da lista.

**Conferir antes:**
- Extrair `Blizzard_TrainerUI` (e o `Blizzard_TrainerUI_Camelot.lua`, que liga as categorias para todos os treinadores menos o de pet).
- Se o `OnHide` da `ClassTrainerFrame` chama `CloseTrainer` (provável: aí ela fica aberta e invisível).
- `GetNumTrainerServices`/`GetTrainerServiceInfo`/`GetTrainerServiceCost`/`GetTrainerServiceSkillReq`/`GetTrainerServiceLevelReq` e os filtros (`SetTrainerServiceTypeFilter`) neste cliente.
- Como ligar um serviço do treinador ao ID de magia do What's Training (nome + posto, ou `GetTrainerServiceItemLink`/link da magia).
- As confirmações do jogo (profissão nova, posto) precisam continuar: o botão "Aprender" da linha chama o mesmo caminho do jogo, e o "Aprender tudo" continua deixando essas de fora.

**Fora do escopo:** o treinador de pet (pontos de treino) fica na janela do jogo, aberta pelo "Janela do jogo" automaticamente.

## 2. Vendedor

**Feito em 14/12/2026:** `Vendor/` (Core, Window, Buy, Buyback, Settings), roteiro R53, mockup em `vendedor.html` (cena "Nossa janela"). As confirmações de compra são nossas (`ns.Buy`): pago com item ou moeda pergunta sempre, e a partir de 150 de ouro também. A recompra de item reembolsável é perguntada pelo próprio jogo. `Hub/Bags/Merchant.lua` ganhou `Merchant:IsKnown` e `Merchant:RepairNow`. Ficou de fora: o filtro de classe do jogo (`SetMerchantFilter`), que a lista segue como o jogo deixar. O que segue abaixo é o plano original.

**Hoje:** `Blizzard/Merchant.lua` é a skin da `MerchantFrame` (10 itens por página, 12 na recompra). `Hub/Bags/Merchant.lua` já conserta e vende o lixo sozinho ao abrir (`autoRepair`, `autoSell`).

**O que a janela própria ganha:**
- Uma lista com rolagem no lugar das páginas, com colunas que cabem (item, preço, estoque).
- Busca sem acento.
- Filtros: posso usar (o jogo já pinta de vermelho o que não pode), receita já conhecida (cinza, como em `Crafting/`), melhoria para mim (`Hub/Upgrade.lua`, a mesma estimativa da dica).
- Quantidade na linha para comprar pilhas, até `GetMerchantItemMaxStack`.
- A recompra na mesma janela, numa aba ou seção.
- Consertar e vender lixo como botões, com o que `Hub/Bags/Merchant.lua` faz (sem duplicar a lógica).

**O que o código do jogo impõe** (`blizzard_uipanels_game/mainline/merchantframe.lua`, `containerframe.lua`):
- `MerchantFrame_OnHide` chama `CloseMerchant` e `CloseAllBags`: a `MerchantFrame` fica aberta e invisível (padrão `Mailbox`).
- **As bolsas dependem dela "mostrada":** o clique direito para vender, o lixo marcado e o "vender" das bolsas testam `MerchantFrame:IsShown()` (e `selectedTab == 1`). Mais uma razão para não escondê-la.
- **Confirmações que o clique do jogo faz e a API não:** compra paga em moeda ou item (`MerchantFrame_ConfirmExtendedItemCost`, linhas 790 a 844) e recompra de item reembolsável (`CONFIRM_MERCHANT_TRADE_TIMER_REMOVAL`). Chamar `BuyMerchantItem` direto pularia essas perguntas: a nossa janela precisa repetir as confirmações (`UI.Confirm`) ou chamar as funções do jogo.
- API: `C_MerchantFrame.GetItemInfo` (`MerchantItemInfo`), `GetNumJunkItems`, `SellAllJunkItems`, `IsMerchantItemRefundable`, `GetBuybackItemID`, e as antigas `GetMerchantNumItems`, `BuyMerchantItem`, `GetMerchantItemMaxStack`, `GetBuybackItemInfo`, `BuybackItem`. Eventos `MERCHANT_SHOW`, `MERCHANT_UPDATE`, `MERCHANT_CLOSED`, `MERCHANT_FILTER_ITEM_UPDATE`.
- Moedas alternativas (`MerchantToken1..6`) e o filtro de classe do jogo: conferir o que a API dá para mostrar o custo em moeda na linha.

## 3. Macros

**Feito em 14/12/2026:** `Macros/` (Core, Window, Settings), roteiro R54, mockup novo `macros.html`. Neste cliente, o texto de um espaço da barra é `C_ActionBar.GetActionText` (não há o global), e o "fora das barras" compara os nomes que os espaços de macro mostram. O jogo ordena as macros pelo nome, então os índices mudam ao salvar: a janela relê e reencontra a macro pelo nome e pelo texto antes de trocar de seleção, e "Mover" não salva antes. Ficaram de fora o destaque de cores no texto e o copiar (só mover). O que segue abaixo é o plano original.

**Hoje:** `Blizzard/Macro.lua` é a skin da `MacroFrame` (`Blizzard_MacroUI`, carregada sob demanda), com o seletor de ícones em `Kit.IconPicker`.

**O que a janela própria ganha:**
- Editor maior, com a contagem de caracteres (limite de 255) sempre à vista.
- Busca por nome **e** pelo texto da macro.
- Busca de ícone pelo nome (o seletor do jogo não tem).
- Marca "não está nas barras": varrer os espaços de ação (`GetActionInfo` dá `"macro", índice`).
- Lista em vez de grade, com conta e personagem lado a lado, e mover/copiar uma macro de um para o outro.
- Destaque leve dos comandos (`/cast`, `/use`, condicionais) no editor.

**O que conferir** (`temp/jogo/codigo/addons/blizzard_macroui`):
- `CreateMacro`, `EditMacro`, `DeleteMacro`, `PickupMacro`, `GetNumMacros`, `GetMacroInfo`, `MAX_ACCOUNT_MACROS`/`MAX_CHARACTER_MACROS`. Criar, editar e apagar são bloqueados em combate: em combate a janela fica só de leitura (arrastar continua).
- Abertura: `/macro`, `ShowMacroFrame` e o menu do jogo carregam a `Blizzard_MacroUI`. O `Take` segue `Guild/Core.lua`.
- Evento `UPDATE_MACROS`; o ícone dinâmico (o ponto de interrogação, 134400) que o jogo troca pelo do `#showtooltip`.

## 4. Voo: gaveta ao lado do mapa de voo

**Feito em 14/12/2026:** `Map/FlightList.lua`, roteiro R55, cena nova em `voo.html`. O tempo vem do `Map/FlightTimer.lua` (que já somava os trechos e aprendia o tempo de cada rota voada: `FlightTimer:Estimate`, `NodeIDs`, `Clock` agora são públicos). A rota acende chamando o `TaxiNodeOnButtonEnter` do jogo no botão do ponto, então a skin e o tempo de voo seguem como sempre. A estrela é um glifo novo do tema (`Theme/Media/star.tga`). O que segue abaixo é o plano original.

**Hoje:** `Blizzard/Taxi.lua` veste a `TaxiFrame` com as nossas asas e rotas. `Map/Data/FlightTimes.lua` tem o tempo de cada voo **direto** (`["de:para"]`, IDs de nó do `C_TaxiMap`), gerado por `tools/game/taxi_times.py`.

**O que ganha:** uma gaveta presa ao lado do mapa de voo (frame nosso, como a "Equipamento" de `Bestiary/PlayerGear.lua`), sem tomar a janela do jogo:
- Destinos alcançáveis em lista, com busca sem acento, agrupados por zona.
- Tempo de voo: a soma dos trechos da rota (`GetNumRoutes`, `TaxiGetNodeSlot`) pelos tempos diretos; um trecho sem tempo vira "?".
- Custo (`TaxiNodeCost`) e favoritos.
- Passar o mouse na linha acende o nó e a rota no mapa; clique voa (`TakeTaxiNode`, que não é protegido).

**Cuidado:** os nós de `C_TaxiMap.GetAllTaxiNodes` não têm `slotIndex`. A ligação com a `TaxiFrame` é pelo nome (`TaxiNodeName`), como em `CLAUDE.md`.

**Onde fica:** o dado está em `F.Map` (`ns.FlightTimes`): a gaveta pode ser `Map/FlightList.lua`, ancorada na `TaxiFrame` sem gravar nada nela (tabela fraca).

## 5. Grimório

**Hoje:** `Blizzard/SpellBook.lua` (705 linhas) veste o `PlayerSpellsFrame`, que é dividido com os talentos (`Blizzard/Talents.lua`). O cabeçalho registra o que a skin **não pode** fazer sem espalhar taint pelo gerenciador de painéis: linhas mais juntas, 3 colunas, mais de 7 linhas por página, clicar no texto para lançar. `Blizzard/Training/Tab.lua` põe a aba "O que treinar" como página nossa sobre o livro.

### 5a. Aba "Todas" (recomendada)

**Feito em 14/12/2026:** `Blizzard/Training/All.lua`, roteiro R56, cena nova em `grimorio.html`. O `Tab.lua` virou um registro de páginas nossas (`Training.AddBookPage`, `Training.PageChanged`, `Training.IsOpen` = alguma aberta). Sem clique para lançar. O ícone da aba é provisório (`char_skills`; prompt `temp/prompts/icons/81-spellbook-all.md`). Se depois quiser o clique para lançar, ou se a aba não bastar, a 5b continua descrita abaixo, à espera de decisão. O que segue abaixo é o plano original.

Uma segunda página nossa, pelo mesmo caminho da "O que treinar":
- Todas as magias numa lista compacta com rolagem, em seções por aba (classe, geral, pet).
- A nossa busca sem acento, em todas as abas de uma vez.
- Filtros: ativas, passivas, novas, **"fora das barras"** (`C_ActionBar.FindSpellActionButtons`, existe neste cliente).
- Na linha: nível aprendido (`C_SpellBook.GetSpellBookItemLevelLearned`), custo (`GetSpellBookItemPowerCost`), recarga.
- Arrastar para as barras (`C_SpellBook.PickupSpellBookItem`, não protegido), shift-clique para linkar, a dica do jogo.
- **Sem clique para lançar** na primeira versão. Se pedir depois: botões seguros nossos fora de combate, como em `Crafting/Overview.lua` (em combate a página para de lançar).
- Precisa generalizar `Training.IsOpen` para "uma página nossa está aberta" (são duas abas nossas), e o recuo da busca do jogo para duas abas.
- Flyouts, autocast do pet e talentos continuam nas páginas do jogo.

### 5b. Janela própria do livro (só se a 5a não bastar)

**Feito em 17/12/2026** a pedido do usuário: `Spellbook/` (Core, Cast, Window, Settings), roteiro R65-G, relatório
`docs/r65/G.md`. Como ficou, diferente do plano abaixo:
- **Em combate** o P abre o livro do jogo (o gerenciador de painéis recusa `ShowUIPanel`/`HideUIPanel` de addon em
  combate) e a nossa fecha; aberta antes do combate, ela só mostra (os botões seguros voltam ao `UIParent` no
  `PLAYER_REGEN_DISABLED`, como em `Crafting/Overview.lua`).
- **Flyouts**: o `type = "flyout"` não é seguro para nós (exige o `FlyoutButtonMixin` e um campo gravado por nós):
  cada grupo mostra as magias conhecidas como linhas filhas, cada uma lança normalmente.
- **Automático do ajudante**: clique direito pelo `/petautocasttoggle` do próprio jogo.
- **"Talentos" e "Janela do jogo"** clicam o micro botão do jogo por um botão seguro nosso (`type = "click"`): quem abre
  é o código do jogo, e as magias do livro do jogo continuam lançando. Nenhum comando abre a do jogo por código.
- **WINA-08**: `Blizzard/Training/Rows.lua` é a lista única das duas páginas (`Training.NewTrainingPage`,
  `Training.NewSpellsPage`), a mesma no livro do jogo (com a nossa desligada) e na nossa janela.
- O evento de magia aprendida neste cliente é `LEARNED_SPELL_IN_SKILL_LINE` (o `LEARNED_SPELL_IN_TAB` não existe).

O plano original:

- Ganha o mesmo da 5a, mais o clique para lançar em toda linha e o fim da dependência dos internos do `Blizzard_PlayerSpells` na parte do livro.
- Custa: botões seguros (`SecureActionButtonTemplate`) só fora de combate; flyouts (`type = "flyout"`, aceito pelo `securetemplates.lua` deste cliente, a testar) e autocast do pet com caminho seguro próprio; tomar a abertura (tecla, microbotão, avisos de magia nova); e a troca Grimório ↔ Talentos passa a alternar entre duas janelas, porque os talentos ficam na do jogo.
- A skin não some: encolhe para a moldura e os talentos.
- Tamanho parecido com o da guilda (cerca de 1.900 linhas).

## Não fazer (por ora)

| Janela | Motivo |
|---|---|
| Talentos | `C_Traits` é complexo e aplicar é protegido; a skin já está boa (`Blizzard/Talents.lua`). As "construções com nome" já estão em `PENDENCIAS.md` (Grandes) |
| Coleções e transmog | Enormes, com cenas de modelo; ganho pequeno sobre as skins |
| Calendário | Muito trabalho para pouco uso |
| Saque e rolagens | Pequenos; a skin basta |
