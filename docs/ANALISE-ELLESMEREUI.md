# Revisão do ForeverUI com o EllesmereUI como referência (16/12/2026)

Pedido do usuário: revisar cada parte do addon (estrutura, arquitetura, código, qualidade, desempenho,
organização, legibilidade, reuso), com foco em **padronização visual**, tomando o EllesmereUI como base. Junto,
três pedidos concretos: comprar compartimento no banco sem desligar o addon, visão por tipo nas bolsas e no
banco, e uma barra lateral no chat (amigos, copiar, atalhos, opções).

Tudo desta rodada está no roteiro **R64** de `FUNCIONALIDADES.md`. Nada foi testado no jogo. A rodada pede
**reiniciar o jogo** por causa dos arquivos novos: `Hub/Bags/Categories.lua`, `Hub/ChatSidebar.lua`,
`Hub/Media/bytype.tga`, `Hub/Media/copy.tga`, `Theme/Media/grip.tga` e `Theme/Media/cog.tga`.

## 1. Como foi feita

- **Referência.** EllesmereUI 10.1.8: 23 addons, cerca de 900 mil linhas. Aceita a Interface 16001 e tem
  módulos só do Forever (`EllesmereUIForeverEssentials`, `EllesmereUIChat_Forever.lua` e outros).
- **Licença.** "Todos os direitos reservados". Por isso, como no DaylightUI, só se usaram **ideias**: nenhum
  código, texto, arte ou layout foi copiado. Os relatórios citam arquivo e função dele, sem trechos.
- **Revisão.** 12 seções, cada uma lida por um agente e comparada com o módulo equivalente do EllesmereUI.
- **Correção.** Uma por seção, com lista fechada de itens e arquivos sem sobreposição.
- **Validação.** Os diffs foram revisados por área, à procura de regressões.
- **Relatórios.** Os completos, com o `arquivo:linha` de cada achado (no commit 660ba2e, antes da rodada),
  estão em [`revisao-2026-12-16/`](revisao-2026-12-16/). Os IDs (FUND-01, KIT-01...) são os de lá.

## 2. Panorama

| Seção | Relatório | Estado encontrado | Achados | Feitos (R64) | Pendentes |
|---|---|---|---|---|---|
| Fundação: Core, Theme, Widgets, Settings, Layout | `01-fundacao.md` | Sólida; opções declarativas melhores que as do EllesmereUI; o esmaecer trabalhava desligado | 17 | 16 | FUND-16 |
| Kit e skins do HUD | `02-kit-hud.md` | Bom; **um taint real** no menu de magias (KIT-01) | 10 | 9 | parte do KIT-03, o roxo do KIT-08 |
| Janelas do jogo A (conversa, treinamento, livros) | `03-janelas-jogo-a.md` | Madura; aba do livro sem resposta; muita cópia de receita | 19 | 13 | WINA-08, 10, 11, 13, 17, 19 |
| Janelas do jogo B (personagem, social, comércio) | `04-janelas-jogo-b.md` | Sólida; receitas pequenas copiadas e já divergindo | 17 | 14 | WINB-06, 14, 15 |
| Quadros de unidade, procurar grupo, bestiário | `05-unidades-grupos-bestiario.md` | O alcance do grupo **nunca funcionou** (valor sempre secreto) | 16 | 11 | UGB-04, 05, 09, 10, 16 |
| Hub (erros, mover, brilho, comodidades) | `06-hub.md` | Cuidadoso; o **Enter confirmava destruir item** | 14 | 9 | HUB-06 a 10 |
| Mapa-múndi e pinos | `07-mapa.md` | Maduro; abria o mapa do jogo por código em combate; 2 a 3 layouts por troca de zona | 14 | 12 | MAPA-04, 12, menu do 08 |
| Minimapa, masmorra, voo | `08-minimapa-masmorra.md` | Maduro; dois bugs de dado salvo (histórico, tempo de voo) | 15 | 11 | MINI-04 (motor), 11, 12, 14 |
| Janelas próprias A (guilda, amigos, correio, macros) | `09-janelas-proprias-a.md` | Bem feitas por dentro; padrão comum sem receita | 16 | 11 | JANA-04, 06, 07, 08, 14 |
| Janelas próprias B (profissões, treinador, vendedor, leilão) | `10-janelas-proprias-b.md` | Bem feitas; botões seguros acima de todas as janelas | 16 | 9 | JANB-05 a 11 |
| Bolsas e banco | `11-bolsas.md` | Maduras; a compra do banco falhava | 14 | 12 | BAG-08, 10 |
| Chat e lançador | `12-chat.md` | As suas falas tocavam o som de realce | 9 | 6 | CHAT-01, 03, 09 |
| **Total** | | | **177** | **133** | **44** |

Os mais graves que esta rodada corrigiu:
- **KIT-01** (taint): o painel do menu de magias era região do `SpellFlyout` seguro.
- **HUB-01**: o Enter confirmava diálogos destrutivos.
- **JANB-01**: os botões seguros das profissões ficavam acima de qualquer janela.
- **UGB-01/02**: o alcance, com valor secreto, era comparado.
- **MAPA-01**: o mapa do jogo era aberto por código em combate.
- **MINI-01/02**: dados salvos errados.
- **FUND-01**: o combate fechava qualquer pergunta do addon.
- **CHAT-02**: as suas próprias falas eram realçadas.
- **JANA-01/02**: a guilda no bloqueio do chat.
- **JANB-02**: a compra em lote do vendedor.

## 3. Os três pedidos

### Comprar compartimento no banco
- **Causa.** Neste cliente `C_Bank.PurchaseBankTab` é restrita. O nosso botão abria a janela do banco do jogo
  (reparentada pelo nosso código), e a compra feita por lá falhava. A tentativa de 05/11 (8b4c466) misturava o
  modelo de compra do jogo com o `UIPanelButtonTemplate` e foi revertida no mesmo dia.
- **Agora.** O jogo tem um modelo feito para addons, `BankPanelPurchaseButtonScriptTemplate`
  (`mainline/bankframetemplates.xml`, carregado no Camelot). Um botão só com esse modelo, com o atributo
  `overrideBankType`, fica invisível sobre o nosso botão e só aparece com dinheiro suficiente. O clique abre a
  confirmação do próprio jogo, e o "Sim" compra em código do jogo. O EllesmereUI usa o mesmo modelo.
- **Também.** "Janela do jogo" não chama mais `BankFrame:Show()` do nosso código (BAG-02).

### Visão por tipo nas bolsas e no banco
- Seções na ordem Equipamento, Consumíveis, Materiais, Receitas, Missão, Bolsas e munição, Diversos, Lixo e
  Livres. A classificação é uma função pura em `Hub/Bags/Categories.lua`.
- Cada seção tem título com contagem e filete. É uma receita só para os títulos da bolsa, que vale também para
  os tipos de bolsa da visão por bolsa.
- **Livres**: um espaço por tipo de bolsa, com o número de livres por cima.
- Liga e desliga por janela, pelo botão da barra ou em Opções > Bolsas e banco. Vem ligada nas duas.
- A grade não se refaz com um item no cursor nem com o mouse sobre ela. Isso evita clicar no item errado ao
  vender em sequência.

### Barra lateral do chat
- Coluna à esquerda da caixa do chat, na família visual do chat: Amigos (com os online), Copiar (a aba
  selecionada), Atalhos e Opções.
- **Atalhos é o botão de balão do próprio jogo** (`ChatFrameMenuButton`: Dizer, Grupo, Guilda, Sussurrar,
  Emotes, Idioma). Ele é adotado no login, sempre de visível para visível. Um menu nosso que abrisse o chat num
  canal contaminaria as macros em combate (a nota de `ChatBar.lua`).
- O botão de opções sai do minimapa (vem escondido; Opções > Geral o traz de volta). O social do jogo e o
  copiar de cada janela dão lugar à barra.

## 4. Padronização visual

O que a rodada unificou:
- **Um botão principal por janela**, inclusive nas do jogo: Criar, Listar, Enviar, Treinar, Postar/Comprar e
  Aplicar. Os primários duplicados saíram (Correio, Amigos, Perfis).
- **Toda barra pelo `T.Bars`**: perícia das profissões, Legado, conversa e livro.
- **A marca do `Kit.Check`** é o glifo do tema em toda caixa do jogo.
- **As setas de página desligadas** acinzentam a caixa em todas as janelas.
- **Os cabeçalhos do Social** iguais aos de Profissões.
- **A busca "Quem"** pelo `Kit.SearchBox`.
- **Dicas com título dourado** (o cliente pinta de branco quando não recebe cor).
- **A alça de redimensionar e as engrenagens** pintadas (`grip`, `cog`).
- **A barra de bolsas** com ícones pintados.
- **Cartões do mapa** com uma receita só.
- **Migalhas do mapa** iguais às do jogo vestidas.
- **Anel ciano** nos pinos.
- **Estado pressionado** em caixas, menus e cores.
- **Estilo `danger`** nas perguntas destrutivas.
- **Tokens no lugar de cores e tamanhos literais**: cerca de 13 tokens novos com o mesmo valor (`DESIGN.md`).
- **Sons pelo `T.Play`**.
- **O ciano só como estado**: saiu de "outro jogo", de "Battle.net" e do contador de sussurros.

O que ainda destoa: a receita comum das janelas próprias (seção 5) e a arte que falta.
- **Arte do jogo:** caveira e interrogação no mapa da masmorra, seta de missão no minimapa, ícones do procurar
  grupo, ícones da conversa, moldura de missão nas bolsas e o espaço vazio da barra de bolsas.
- **Medidas fora da grade:** as do rodapé das bolsas e as do minimapa quadrado.

## 5. Próxima rodada proposta: receitas comuns das janelas próprias

**Feita no R65 (17/12/2026).** As receitas estão em `Widgets/`, `Blizzard/Window.lua` (`Kit.StandIn`,
`Kit.OwnSideTabs`), `Settings/` (`S:WindowOptions`) e `Core/Core.lua` (`F.ClassFile`, `F.ClassColor`,
`F.ClassName`, `F.Ago`, `F.Try`); a API e o exemplo de cada uma em `docs/r65/A.md` seção 4 e na tabela da seção 2
de `ARQUITETURA.md`. Migradas as 7 janelas (o leilão próprio saiu no R64) e o grimório próprio, que nasceu com elas.
Ficou de fora: o JANB-07 (o "estacionar" das Profissões por `Kit.Conceal`), parado porque o gerenciador de painéis
continuaria reservando lugar para a janela escondida (`PENDENCIAS.md`). O texto abaixo é a proposta original.

As 8 janelas próprias (Guild, Friends, Mailbox, Macros, Crafting, Trainer, Vendor, Auction) foram feitas na
mesma semana e repetem o mesmo andaime. Três revisores chegaram à mesma lista (JANA-04/06/07/08/14,
JANB-06/08/09/10/11/13, UGB-16, MINI-14, WINB-06, CHAT-09). Ficou fora desta rodada de propósito: separar
refatoração de correção deixa claro, no teste, de onde vem cada regressão.

| Receita | Substitui |
|---|---|
| `Kit.StandIn(nome, {enabled, open, close, isShown, closedEvent...})` | as 8 cópias de `Take`/`TakeBack`/`OpenGameWindow`/`KeepConcealed` |
| `Kit.OwnSideTabs(frame, specs, onSelect)` | as 6 colunas de abas laterais montadas à mão |
| `UI.Window{scale, titleLink}` + `S:WindowOptions(P, ...)` | escala, link "Janela do jogo" e as três opções repetidas |
| `UI.List{selected = fn}` + linha `header` + `list:SetEmptyText` | as 8 linhas selecionadas à mão, os 3 cabeçalhos de grupo diferentes e o campo privado `fuiEmpty` |
| `UI.Columns:Head(list, rótulos)` | o cabeçalho de colunas à mão em 5 arquivos (`4 + T.size.scrollBar + 6`) |
| `UI.ProgressBar{text}` com o trilho do `Bars.Track` | as 4 barras à mão do Crafting e do Treinador |
| `UI.Quantity`, `UI.TextArea`, `UI.DetailCard` | quantidade, caixa de texto e ficha lateral duplicadas |
| `F.ClassColor`, `F.Ago`, `F.Try`, `T.QualityRGB`, fonte `SmallTitle` | ajudantes copiados entre as partes |

Junto: migrar o "estacionar" do Crafting para `Kit.Conceal` (JANB-07).

## 6. Ideias do EllesmereUI que valem a pena

Só ideias, para fazer com as nossas receitas. Estão por valor; onde está cada uma no EllesmereUI vem nos
relatórios.

| Ideia | Valor | Esforço | Relatório |
|---|---|---|---|
| Marcador do destino (`/way`) no mundo: segundo o EllesmereUI, o Forever não desenha nenhum | alto | médio | 08 (ideia 1), 07 (3) |
| Nível do item e durabilidade nos espaços do Personagem e do Inspecionar | alto | médio | 04 (1) |
| Grau antigo nas barras: trocar ou ao menos marcar depois de treinar | alto | baixo a médio | 03 (1), 10 (2) |
| Destinatários do correio vindos da guilda e dos amigos | médio-alto | médio | 09 (2), 04 (2) |
| Seção "Recentes" e "atribuir categoria" na visão por tipo | médio | baixo a médio | 11 (2, 3) |
| Ações rápidas nas bolsas (desencantar/abrir pelo clique, botão seguro) | alto para encantador | médio | 11 (1) |
| Os nossos filtros dentro do menu de filtro do mapa (um botão só) | médio | pequeno | 07 (1) |
| CVar segurada por dono (`CVars:Hold/Release`) | robustez | pequeno a médio | 06 (1) |
| Alt+clique no pino põe o link do lugar no chat | médio | pequeno | 07 (2) |
| Ritmo real do voo (velocidade medida) | médio | pequeno | 08 (2) |
| Tempo por chefe contra a melhor run | médio | pequeno a médio | 08 (3) |
| Desfazer a sessão inteira do HUD; realçar o alvo do encaixe; filtrar as caixas | baixo a médio | baixo | 01 (2, 3, 4) |
| Proteger itens travados também contra destruir | médio | baixo | 11 (4) |

## 7. Decisões do usuário (16/12/2026, aplicadas no R64)

1. **Bestiário** (UGB-05): limite de 1000 NPCs comuns. Saem os vistos há mais tempo; elites e raros nunca
   saem nem contam no limite.
2. **Casa de leilões parada** (JANB-05): a janela própria saiu do TOC e do disco (fica no git). Ficam o preço
   aprendido, a dica e a linha da venda.
3. **Missão que cobra ouro** (WINA-13): a conversa sempre pede confirmação antes de pagar.
4. **Estrela de favorito do voo** (MINI-12): continua dourada, registrada como exceção no `DESIGN.md`.
5. **Esquecer um personagem** (FUND-16): as runs dele saem do Histórico junto.
6. **Páginas da janela do personagem** (WINB-15): ficam ligadas à skin do Personagem. Com ela desligada, as
   páginas não se montam.
