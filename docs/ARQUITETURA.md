# Arquitetura e componentização do ForeverUI

Análise de 18/11/2026: como o addon está organizado, onde estavam as duplicações, a arquitetura-alvo e o plano em etapas. As 8 etapas foram feitas e commitadas em 18/11 (commits 454f97a a cba0f95) e aguardam teste no jogo (roteiro R9 no fim).

## 1. Resumo

O ForeverUI já tem uma base boa:
- tokens de cor, espaço, tamanho e fonte (`Theme/`);
- widgets próprios (`Widgets/`, `F.UI`);
- opções declaradas (`Settings/`);
- um despachante de eventos central (`Core/`).

Cores e fontes escritas à mão são raras (menos de 40 ocorrências em 55 mil linhas). O problema não está nos valores, está na **estrutura**:

1. **Duas camadas de primitivas que se sobrepõem.** O desenho de superfícies existia em dois lugares:
   - `Theme/Skin.lua`, para os nossos frames;
   - o Kit de `Blizzard/Window.lua`, para os frames do jogo.

   Os widgets dependiam do Kit, que carrega **depois** deles. Para contornar, havia uma constante copiada (`MEDALLION = 50`), buscas tardias (`F.SkinKit` dentro das funções) e um gancho em `OnShow` para desenhar o medalhão "quando o Kit existir".
2. **Receitas copiadas entre as skins.** Cerca de 30 arquivos de `Blizzard/` redefinem as mesmas funções locais, com pequenas variações. Algumas já divergiram.

   | Função | Cópias |
   |---|---|
   | `PaintTab` | 11 |
   | `DressWindow` | 10 |
   | `DressTabs` | 10 |
   | `Card` | 9 |
   | `DressSearch` | 9 |
   | `DressTab` | 9 |
   | `DressHeader` | 8 |
   | `DressMedallion` | 6 |
   | `PaintMedallion` | 6 |
   | `PaintCollapse` | 4 |
3. **Duas implementações de janela própria.** Há duas formas de criar janela, com posição salva, cabeçalho e margens próprias:

   | Implementação | Janelas | Topo do conteúdo |
   |---|---|---|
   | `Hub/Widgets.lua` (`W.CreateWindow`) | 5: bolsas, reabastecer, cópia do chat, erros, brilho | 8 px abaixo da barra |
   | `UI.Window` | 4 | 12 px abaixo da barra |
4. **Wrappers "de compatibilidade" mantidos por conveniência.**
   - `Hub/Widgets.lua`: `CreateButton`, `CreateCheck`, `CreateSlider`, `CreateCycle` e `CreateIconButton`. Têm de 1 a 4 usos cada.
   - `Groups/UI/Widgets.lua`: `Link`, `Section`, `IconCheck`, `Dropdown` e `ScrollList`. São genéricos, mas ficam presos ao Groups.
5. **Pequenas variações de API para a mesma coisa.**
   - `Skin.Icon(pai, arquivo, tamanho, cor, camada)` e `Kit.Glyph(pai, arquivo, tamanho, camada, subnível, cor)` faziam a mesma coisa, com a ordem dos argumentos trocada.
   - Havia três implementações de `Sliced` (Skin, Kit e `Hub/Glow`).
   - Há seis funções locais `Readable`, com semânticas diferentes da `F.Readable` do núcleo.
6. **Opções das skins escritas à mão.** `Blizzard/Core.lua` tem 25 blocos `if Skins.modules.X then P:Check{...}` e uma tabela de padrões central. Por isso, adicionar uma skin exige mexer em dois arquivos.

Desempenho: nada grave encontrado.
- Os eventos passam por um despachante só.
- As tabelas de referência aos frames do jogo são fracas.
- Os ganchos quentes passam por `Kit.Safe`.
- Os widgets não têm `OnUpdate` permanente.

Os 24 `OnUpdate` dos módulos (mapa, glow, barras de lançamento) não foram auditados um a um nesta rodada (ver etapa 8).

## 2. Arquitetura-alvo

```
Core/                F: eventos, timers, comandos, dados salvos, textos, F.IsFrame, F.Readable
  ↑
Theme/               o visual, uma vez: tokens, fontes, primitivas (Skin), medalhão, barras
  ↑
Widgets/             F.UI: os nossos controles e janelas
  ↑
Blizzard/Window.lua  F.SkinKit: adaptadores para frames do jogo (apagar a arte, seguir o
  ↑                  redesenho) e receitas (Kit.Window, Kit.StripTab, Kit.LargeSideTab...)
Blizzard/*.lua       uma skin por janela do jogo, só com receitas do Kit
Hub/ Map/ Groups/ UnitFrames/ Settings/ Launcher/   funcionalidades: UI.* e Skin.*
```

**Regra de dependência:** cada camada só usa as de baixo. Nenhum arquivo de `Theme/` ou `Widgets/` lê `F.SkinKit`.

**Um padrão para cada necessidade:**

| Preciso de... | Use | Nunca |
|---|---|---|
| um controle num frame nosso | `UI.Button`, `UI.Check`, `UI.Window`... | `CreateFrame` com template da Blizzard |
| uma superfície (cartão, caixa de ícone, realce) | `Skin.Panel`, `Skin.IconBox`, `Skin.RowHover` | `CreateTexture` + `SetTexture` à mão |
| um ícone de traço | `Skin.Glyph` / `Skin.HoverGlyph` | outra ordem de argumentos |
| vestir um frame do jogo | `Kit.*` (inclui as primitivas acima) | gravar campo no frame do jogo |
| uma janela do jogo inteira | `Kit.Window(janela, titleH, opts)` | repetir corpo, título e fechar |
| abas do jogo | `Kit.StripTab`, `Kit.LargeSideTab`, `Kit.TabSelected` | ler `SelectedTexture`/`IsSelected` à mão |
| o medalhão | `UI.Medallion` (janela nossa), `Kit.Medallion` (retrato do jogo), `Kit.MedallionHolder` (skin com medalhão próprio) | montar o holder à mão |
| uma barra | `T.Bars` (`RoundFill`, `PaintRoundFill`, `Track`) | barra lisa, gradiente ou filete próprio |
| uma linha ou cartão selecionável do jogo | `Kit.SelectBox` + `Kit.PaintSelect` | fundo, lavagem e filete à mão |
| a caixa de um botão do HUD | `Kit.GlassBox` (`Kit.Glass` para outro preenchimento) | opacidade guardada no arquivo |
| link de texto, seção recolhível, divisória | `UI.Link`, `UI.Section`, `UI.Divider` | widget local de um módulo |
| colunas de uma lista que cabem na largura (a coluna menos importante sai primeiro) | `UI.Columns` + `list:RowWidth` | posições de coluna somadas à mão em cada módulo |
| uma página nossa na janela do personagem, com a aba (ou uma visão de uma página de outra parte: a mesma `key`) | `Kit.CharacterPage` (`Blizzard/CharacterPages.lua`) | aba, página, capa do medalhão e ganchos montados à mão |
| uma pergunta ou um nome a digitar | `UI.Confirm` (`input`, `medallion`) | caixa montada à mão |
| guardar o lugar de um frame | `F.SavePoint` / `F.ApplyPoint` | formato próprio |
| uma skin nova e a sua opção | `F.Skins:Register(chave, módulo, spec)` | linha escrita na página de opções |
| cor, espaço, tamanho, fonte | `T.color`/`T.RGBA`, `T.space`, `T.size`, `T.font` | número literal |
| saber se um valor serve | `F.IsFrame`, `F.Readable`, `F.IsSecret` | cópia local |
| buscar sem acento e sem maiúsculas | `F.Fold` (a busca e o texto buscado) | outra tabela de acentos (os `ns.Fold`, `S.Fold` e o da busca das bolsas migraram em 16/12; sobra o do `Hub/Glow`, que forma chaves salvas: HUB-10) |
| uma janela nossa no lugar de uma janela do jogo que guarda uma conversa com NPC (o `OnHide` dela encerra a conversa) | `Kit.Conceal(frame)` / `Kit.Reveal(frame)`: a do jogo fica aberta, invisível e sem mouse (o `Kit.StandIn` com `session = true` já faz isso) | esconder a do jogo, ou copiar o código de esconder (o correio migrou em 16/12; o Crafting guarda o seu "estacionar" de propósito: com o `Kit.Conceal` o gerenciador de painéis reservaria lugar para a `ProfessionsFrame` e, sem lugar, a fecharia; JANB-07 em `PENDENCIAS.md`) |
| uma janela própria no lugar de uma do jogo: tomar quando ela abre, "Janela do jogo", tomar de volta, fechar a sessão com o NPC | `Kit.StandIn(nome, spec)` (`Blizzard/Window.lua`; `session` para as que guardam uma conversa com NPC) | `Take`/`TakeBack`/`OpenGameWindow`/`passthrough`/`switching` copiados em cada parte |
| as páginas de uma janela própria como marcadores na borda direita | `Kit.OwnSideTabs(frame, specs, onSelect)` (`tabs:Paint`, `tabs:SetCount`); `Kit.OwnSideTab` para um marcador avulso | coluna de `Kit.SideTabBox` montada à mão |
| o tamanho e o link "Janela do jogo" de uma janela própria, e as linhas comuns da página de opções dela | `UI.Window{scale, titleLink}` (`window:ApplyScale()`) + `S:WindowOptions(P, opts)` | `SetScale` limitado à mão, link no título e `P:Slider{"scale"...}` copiados |
| linha selecionada, cabeçalho de seção e texto de lista vazia num `UI.List` | `opts.selected(dado)`, `opts.headers` (`dado.header`, as células em `body`), `list:SetEmptyText` | `row.sel` com `accentSoft`, `ShowHeader` local, `list.fuiEmpty` |
| os nomes das colunas sobre uma lista (e a ordenação por eles) | `cols:Head(list, rótulos, {sort})`; `cols:Follow(list)` / `cols:Refit(list)` só para as colunas | faixa com `4 + T.size.scrollBar + 6` montada à mão |
| uma barra com texto | `UI.ProgressBar{text = true}` (trilho do `Bars.Track` no próprio frame) | StatusBar + `Bars.Track` + `RoundFill` montados à mão |
| quantidade (− [n] + Máx), texto de várias linhas, ficha lateral de um item, texto para copiar | `UI.Quantity`, `UI.TextArea`, `UI.DetailCard`, `UI.CopyText` | cópias locais |
| cor e nome de uma classe, "há 3 d", uma chamada que o jogo pode recusar, a cor de uma qualidade, título pequeno dourado | `F.ClassColor`/`F.ClassName`/`F.ClassFile`, `F.Ago`, `F.Try`, `T.QualityRGB`, fonte `SmallTitle` | `ns.ClassColor`, `ns.Ago`, `Try`, `QualityRGB`, `SmallTitle` locais |
| comprar um compartimento do banco (ação restrita) | um botão só com `BankPanelPurchaseButtonScriptTemplate` (atributo `overrideBankType`) sobre o nosso visual: o clique e o "Sim" são do jogo | chamar a compra, mostrar o diálogo do jogo ou abrir a janela do banco pelo nosso código |
| um clique nosso que precisa ser do jogo (abrir uma aba do chat, lançar uma magia, abrir os talentos pelo micro botão) | `Kit.SecureLayer(window, place)` (`Blizzard/Window.lua`): `SecureActionButtonTemplate` nossos (`type = "spell"`, `type = "click"` + `clickbutton`) num suporte no `UIParent`, cada um posto no `UIParent` pelo retângulo do lugar (recortado pela caixa da lista), recolocados depois de cada atualização e a cada 0,1 s com a janela à vista, escondidos no `PLAYER_REGEN_DISABLED`; atributos e posição só fora de combate. Usado por `Spellbook/Cast.lua` e `Crafting/Overview.lua`; o `Hub/ChatBar.lua` faz o mesmo à mão. **Nunca filho nem ancorado num quadro nosso ou do jogo**: o protegido torna protegidos os pais e os quadros em que se ancora, e neste cliente `SetPoint` de um protegido num quadro comum falha mesmo fora de combate ("Cannot anchor protected frames to regions": a linha da lista do jogo deixa de poder ser posta, e a lista quebra) | chamar a função do jogo no nosso clique (`FCFDock_SelectWindow`, `CastSpell`, `ShowUIPanel`): o código do jogo rodaria como nosso |
| a lista das páginas do grimório ("O que treinar", "Magias"), no livro do jogo e na nossa janela | `Blizzard/Training/Rows.lua` (`Training.NewTrainingPage`, `Training.NewSpellsPage`) | uma lista por casa |
| usar um botão do jogo dentro de uma peça nossa (ex.: o balão de atalhos do chat) | adotar no login, de visível para visível (o `OnShow` dele não roda por nós), arte apagada por alpha, ganchos só por `HookScript` | `Show`/`Click`/`SetScript` nele, ou reparentar de escondido para visível |

**Kit e Theme:** o Kit reexporta as primitivas do Theme (`Kit.Sliced = Skin.Sliced`...). São as mesmas funções, não cópias. Assim, uma skin lê tudo pelo Kit, e um módulo de funcionalidade lê tudo por `Skin`/`UI`.

## 3. Etapas (todas feitas em 18/11/2026)

Cada etapa deixou o luacheck em zero e virou um commit próprio. Nenhuma foi testada no jogo ainda: o roteiro R9 cobre todas.

### Etapa 1: fundação

- As primitivas de desenho moram no Theme:
  - em `Theme/Skin.lua`: `Skin.Slice`, `Skin.Sliced`, `Skin.Around`, `Skin.Glyph`, `Skin.HoverGlyph`, `Skin.Panel`, `Skin.IconBox`, `Skin.RowHover`, `Skin.CROP` e `Skin.OUTSET`;
  - em `Theme/Medallion.lua`: arte, `Holder`, ícone, máscara e retrato do medalhão;
  - em `Theme/Bars.lua`: preenchimento arredondado, degradê, faísca e `Bars.Track`.
- O Kit de `Blizzard/Window.lua` reexporta essas funções, em vez de ter cópias.
- Os widgets não leem mais o Kit; saíram a constante copiada e o gancho tardio do medalhão.
- `F.IsFrame` foi para o núcleo. `Skin.Icon` foi unido a `Skin.Glyph`.

### Etapa 2: receitas das skins

| Receita | O que substitui |
|---|---|
| `Skin.Panel` | os `Card` locais |
| `Kit.MedallionHolder` | o holder do medalhão montado à mão |
| `Kit.TabSelected`, `Kit.PaintSideTab`, `Kit.StripTab` | as três formas de ler e pintar a aba selecionada |
| `Kit.Window(janela, titleH, opts)` | corpo, arte do retrato apagada, título e fechar |
| `Kit.CollapseButton` | os sinais +/− das listas |
| `Kit.SearchBox(caixa, altura, {keepFont, flush})` | os `DressSearch` |
| `Kit.ListHeader`, `Kit.HeadingFont` | cabeçalhos de seção das listas |
| `Kit.SelectBox` / `Kit.PaintSelect` | linhas e cartões selecionáveis (fundo, lavagem ciano, filete), em 10 skins |

Guild e Inspect entraram depois que as alterações deles foram commitadas.

### Etapa 3: uma janela só

- As 5 janelas do Hub passaram a ser `UI.Window`.
- `UI.Window` ganhou `opts.point` (lugar padrão), `window.contentTop` e `UI.WindowContentTop(medalhão)`.
- `Hub/Widgets.lua` saiu. Os poucos usos chamam `UI.*`, e `UI.Check` ganhou `opts.get` (relido ao mostrar).
- As posições salvas seguem uma regra só, `F.SavePoint` / `F.ApplyPoint`, para as janelas e para as peças móveis do Hub.

### Etapa 4: widgets do Groups viram widgets do sistema

- Entraram em `Widgets/`:
  - `UI.Link`, `UI.Divider` e `UI.Section`;
  - `opts.icon` no `UI.Check`;
  - `UI.ScrollBox` / `UI.SetScrollView`, sobre os quais o `UI.List` passou a ser feito.
- `Groups/UI/Widgets.lua` saiu. Os botões e links de convite, que ficam atrás da espera compartilhada, foram para `Groups/Core.lua`.
- A galeria (`/foui ui`) mostra as peças novas.

### Etapa 5: opções das skins declarativas

- `F.Skins:Register(chave, módulo, spec)` declara a seção, o padrão, se é ao vivo, os valores próprios e as linhas de opção da skin.
- A página e os padrões são montados a partir das skins registradas. Uma skin nova é um arquivo só.

### Etapa 6: caixas e barras do HUD

- `Kit.GlassBox` / `Kit.Glass` / `Kit.PaintGlass`: a caixa escura atrás dos botões do HUD, com uma opacidade e uma lista de preenchimentos só. Saíram quatro cópias e as funções `Refresh` delas.
- `Bars.Track`: o trilho e o filete de uma barra.

### Etapa 7: inconsistências visuais (M-21 da revisão de 15/11)

- O filete de toda barra é o dourado suave (`rimSoft`). A barra de XP e a do instrutor usavam o neutro.
- O nome do marcador do mapa usa o diálogo do tema, que ganhou `opts.medallion`.
- Os outros itens do M-21 já estavam resolvidos:
  - números sobre ícones com `T.IconText`;
  - cores da barra de lançamento com `T.castColor`;
  - dicas do Groups com `UI.ShowTooltip`;
  - fontes de `ZoneLevels` no tema.

### Etapa 8: utilitários e desempenho

- `F.ReadableNumber` e `F.ReadableText` no núcleo, no lugar dos `Readable` / `Usable` locais que tinham outro sentido.
- As verificações de frame e de valor secreto locais usam `F.IsFrame` / `F.IsSecret`.
- **Auditoria dos 24 `OnUpdate`:** nenhum roda sem trabalho. Cada um fica oculto até ser preciso e se esconde depois (cursor, chat, glow, minimapa, temporizadores do núcleo) ou é espaçado (alcance do grupo, barra de XP a cada 3 s, glow ocioso/ativo).

### O que ficou

- **Cada skin continua com o seu `DressWindow`/`DressTabs`.** É o roteiro daquela janela, que chama as receitas; não é uma cópia.
- **Exceções de propósito:**
  - o cartão com degradê de `Durability.lua`;
  - o trilho deslocado de `TimerBars.lua`;
  - a capa da barra de XP (`StatusBars.lua`).
  Têm âncoras e camadas próprias.
- **Quadros de unidade** (`UnitFrames/`): usam `Theme/Bars.lua`, mas guardam a posição em unidades do UIParent. É uma regra deles, e não foi mexida.

## 4. Mudanças visíveis (esperadas)

- O conteúdo das janelas do Hub (bolsas, reabastecer, cópia do chat, erros, brilho) desce 4 px, igual ao de toda janela. Elas passam a ser arrastadas só pela barra de título.
- Os botões dessas janelas e do Hub têm 24 px de altura (antes 22), a altura padrão.
- **Opções › Visual do jogo:** as linhas seguem a ordem de carga dos arquivos. Por exemplo, Inspecionar aparece depois de Personagem e Calendário depois de Diálogo.
- O filete da barra de XP/reputação e da barra de nível do instrutor é dourado suave.
- O aviso de lista vazia do Procurar grupo usa a fonte pequena.
- O nome do marcador abre o diálogo do tema (tela escurecida, OK/Cancelar). Esc cancela; o campo vazio tira o nome.

Fora isso, nenhum comportamento muda: as receitas usam as mesmas camadas, subníveis, cores e âncoras das cópias que substituíram. As skins continuam sem gravar campos nos frames do jogo (tudo fica em `Kit.parts`).

## 5. Roteiro de teste no jogo (R9)

Esperado: o visual de antes, salvo as mudanças da seção 4. Qualquer outra diferença é regressão.

| # | Onde | O que conferir |
|---|---|---|
| R9-01 | `/foui ui` (galeria) | caixas de marcar (a com ícone de tanque), rádio, menu, busca, barras, lista com setas; a seção recolhível com o link à direita e o ponto de aviso quando recolhida |
| R9-02 | Opções, Procurar grupo, Diálogo de missão | medalhão no canto já na primeira abertura |
| R9-03 | Bolsas | medalhão, retrato (menu de personagens ao clicar) e título no lugar; arrastar pela barra de título; posição lembrada depois de /reload; banco igual |
| R9-04 | Erros, Brilho, Reabastecer, cópia do chat | medalhão, título, conteúdo e botões; "Mostrar variáveis locais" reflete a opção ao reabrir; botão Comprar do reabastecer liga e desliga |
| R9-05 | Personagem (C) | medalhão, sinais de recolher das listas, cabeçalhos com realce dourado, abas |
| R9-06 | Grimório e Talentos | medalhão; abas Primária/Secundária em caixas (ciano na selecionada); busca; setas do grimório |
| R9-07 | Profissões | medalhão, abas laterais, +/− das categorias, cabeçalhos, busca, cartões |
| R9-08 | Legado | escudo no medalhão, abas laterais, +/− e linhas de categoria (ciano na selecionada), cartões de recompensa, botões da árvore, desafios |
| R9-09 | Coleções | título, fechar, abas laterais, retrato, linhas das listas (ciano na selecionada), buscas, cartões |
| R9-10 | Social | título, fechar, abas (as desligadas em cinza), +/− dos grupos, cartões de amigos, busca |
| R9-11 | Guilda | título, fechar, maximizar/restaurar, abas laterais, linhas (ciano na selecionada), cartões de informação e notícias |
| R9-12 | Inspecionar | título, fechar, medalhão da classe, abas laterais |
| R9-13 | Procurar grupo do jogo (I) | abas laterais com ícones, linhas da lista, busca "Quem" |
| R9-14 | Transmogrificação | abas do guarda-roupa, cartões de conjuntos (ciano no escolhido), espaços, buscas |
| R9-15 | Casa de leilões, Instrutor, Correio, Provador, Calendário | painéis, linhas selecionáveis, categorias, busca do leilão, medalhão do calendário, barra de nível do instrutor com filete dourado |
| R9-16 | Barras de ação, bolsas do micromenu, botão de sair do veículo | a caixa escura atrás dos botões; mude "Opacidade do fundo dos botões" com tudo à vista: muda na hora em todos, inclusive no chaveiro ao lado da mochila |
| R9-17 | Barras | lançamento do jogador, placas de nome, barra de XP (filete dourado suave), temporizadores |
| R9-18 | Opções › Visual do jogo | todas as linhas presentes nas três seções, com as sub-opções (dicas: qualidade e classe; guilda: tamanho; diálogo: as cinco; barras de XP: marcas; medidor: opacidade); desligar uma pede /reload; "Só a mochila" liga e desliga na hora |
| R9-19 | Procurar grupo (nosso) | filtros: seções recolhíveis (ponto de aviso quando recolhida com mudanças), checagens com ícone de função e de classe (nome na cor da classe), links "Salvar filtro", "Redefinir", "Marcar todos" com divisórias; lista e registro de sussurros (Remover, Responder, Onde, Convidar); idioma da mensagem |
| R9-20 | Mapa: marcadores | clique direito num marcador › Renomear: o diálogo com o ícone do marcador no medalhão; Enter salva, Esc cancela, vazio tira o nome |
| R9-21 | Lembretes, chat, mapa | botões com ícone dos lembretes; abas do chat; + e − do zoom do mapa |
