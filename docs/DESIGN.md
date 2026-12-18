# Sistema de design do ForeverUI

O visual de toda janela, página de opções e controle do ForeverUI vem daqui. Código em `Theme/` (tokens, fontes, arte e primitivas) e `Widgets/` (os controles). `/foui ui` abre a galeria com todos os widgets em todos os estados.

## Princípios

1. **Parente da interface do WoW, mas nova.** Painéis escuros quase pretos, filete dourado fino nas janelas, o amarelo do jogo nos títulos e a fonte do jogo (Friz Quadrata). Nada de pergaminho nem molduras pesadas.
2. **Dourado = estrutura, ciano = estado.**
   - O dourado marca o que é janela e título: filete da janela, cabeçalhos de seção, botão principal e o realce das linhas clicáveis.
   - O ciano (#4FC3F7, a cor da marca Forever) marca o que é escolha do jogador: caixa marcada, opção selecionada, aba ativa, campo com foco e a parte cheia do controle deslizante.
   - Exceção decidida pelo usuário (16/12/2026): a **estrela de favorito** é dourada (convenção universal), como na gaveta de destinos do voo (`Map/FlightList.lua`).
3. **Uma fonte de verdade.** Nenhum código escreve cor, tamanho ou fonte à mão: tudo sai dos tokens (`F.Theme`). Mudar um token muda em todo lugar.
4. **Todo controle tem os mesmos estados**, sempre com o mesmo visual: repouso, mouse em cima, pressionado, foco, marcado e desligado.
5. **Arte própria.** As texturas são formas brancas geradas por `tools/make_ui_media.py` (`Theme/Media`) e pintadas em jogo com as cores dos tokens. Os ícones de itens e magias são os do jogo. Nada do FlareUI.

## Tokens (`Theme/Tokens.lua`)

### Cores (`T.color`, lidas com `T.RGBA(nome)`, `T.Hex(nome)`, `T.Paint(nome, texto)`)

| Token | Uso | Valor |
|---|---|---|
| `window` / `windowTop` | corpo da janela (degradê de baixo para cima) | #0E0F11 → #1A1A1D, 96% |
| `surface` | cartões, listas, áreas internas | #16171A, 92% |
| `control` | dentro de campos, caixas e controles deslizantes | #090A0B, 90% |
| `raised` / `hover` / `pressed` | botão em repouso / com o mouse em cima / pressionado | #242529 / #303237 / #141618 |
| `primary` / `primaryHover` / `primaryPressed` | botão principal (dourado escuro) | #4D3812 / #664D1A / #38290D |
| `dangerFill` / `dangerHover` / `dangerPressed` | botão principal que apaga algo (vermelho escuro, estilo `danger`) | #52171A / #6B1F21 / #3B0F12 |
| `overlay` | fundo escurecido atrás de um diálogo | preto, 55% |
| `rim` | filete dourado da janela | #C7A157, 85% |
| `rimSoft` | separador dourado, filete do botão em repouso | #C7A157, 35% |
| `rimStrong` | filete do botão com o mouse em cima | #FFD161 |
| `line` / `edge` / `edgeHover` | separador neutro / borda de cartões e campos / borda com o mouse em cima | branco 8% / 10% / 24% |
| `title` | títulos (o amarelo do jogo) | #FFD100 |
| `text` / `textMuted` / `textDisabled` | texto / secundário / desligado | #EDEDED / #A3A6B0 / #66696F |
| `textOnAccent` | texto escuro sobre o ciano (marca da caixa marcada) | #0A0D0F |
| `accent` / `accentSoft` | estado: marcado, selecionado, foco / fundo de linha selecionada | #4FC3F7 / 16% |
| `gold` / `goldSoft` | destaque dourado / realce de linha com o mouse em cima | #FFD161 / 14% |
| `success` / `warning` / `danger` | verde / laranja / vermelho | #4DC763 / #FFB03B / #F2545C |
| `dangerSoft` | filete do botão `danger` em repouso (com o mouse em cima: `danger`) | #F2545C, 45% |
| `speech` | as falas de um NPC (pergaminho morno; a janela de conversa) | #E6DECD |
| `xp` | experiência numa linha de texto (recompensas de missão) | #C9A0FF |
| `legendary` / `raid` / `dungeon` | o tipo de uma missão (cores de dado: faixa, caixa do ícone e etiquetas da conversa) | #FF8000 / #A97BFF / #4C8DFF |
| `diffTrivial` / `diffNormal` / `diffHard` / `diffVeryHard` | um nível contra o do jogador (fácil é `success`); a faixa → token está em `T.difficulty` (`trivial`, `easy`, `normal`, `hard`, `veryhard`) | #999BA3 / #FFE14D / #FF8040 / #FF6B6B |

A cor da qualidade de um item é dado do jogo: `T.QualityRGB(qualidade)` (r, g, b; `text` sem qualidade). A cor de uma classe: `F.ClassColor(classe)` (o nome do arquivo ou o nome no idioma do cliente; `textMuted` quando não se sabe).

### Espaços (`T.space`), sempre em múltiplos de 4

`xs` 4 · `sm` 8 · `md` 12 · `lg` 16 · `xl` 24 · `xxl` 32.

- Entre controles da mesma seção: `md` (12).
- Antes de um cabeçalho de seção: `lg` (16).
- Margem interna de janelas e cartões: `md`.
- Recuo de uma sub-opção: 26 (alinha o texto com o da opção de cima).

### Tamanhos (`T.size`)

| Token | Valor | Uso |
|---|---|---|
| `control` | 24 | botões, campos, menus |
| `controlSmall` | 20 | caixa de valor do controle deslizante, botões pequenos |
| `check` | 18 | caixa de marcar e botão de opção |
| `icon` / `iconButton` | 16 / 24 | ícones / botão de ícone |
| `titleBar` | 30 | barra de título das janelas |
| `tab` | 28 | abas |
| `row` | 26 | linhas de lista e de página de opções |
| `slider` / `sliderTrack` | 16 / 4 | altura do controle deslizante / do trilho |
| `glyph` / `glyphSmall` / `glyphTiny` | 14 / 12 / 10 | ícone de traço num controle (seta do menu, lupa, polegar, x de fechar) / menor (+/− da seção, x de limpar a busca) / setas da barra de rolagem |
| `textLine` | 20 | uma linha de texto: cabeçalho de seção, linha da caixa de marcar, título do diálogo |
| `label` | 18 | rótulo sobre o controle (controle deslizante, campo de texto); título da seção recolhível |
| `field` / `nav` | 180 / 180 | largura padrão de campo e menu / da navegação lateral |
| `buttonMin` | 80 | largura mínima de um botão de texto |
| `link` | 16 | altura de um link de texto |
| `close` / `titleIcon` | 22 / 18 | botão de fechar da janela / ícone ao lado do título |
| `dialog` | 360 | largura do diálogo (`UI.Confirm`) |
| `stroke` | 2 | barra fina: sublinhado da aba, marca da navegação lateral, trilho da barra de rolagem |

Alguns valores (14, 18, 22, 10) não são múltiplos de 4: os tokens guardam o visual como está; arredondar para a grade fica para depois.

### Fontes (`Theme/Fonts.lua`)

São objetos de fonte próprios, feitos com a fonte do jogo no idioma do cliente. Nenhuma fonte da Blizzard é alterada.

| Nome (`T.font.X`, `UI.Label(pai, texto, "X")`) | Tamanho | Cor | Uso |
|---|---|---|---|
| `Title` | 14 | `title` | título de janela |
| `Heading` | 13 | `title` | cabeçalho de seção |
| `Body` | 12 | `text` | rótulos, botões, valores |
| `BodyMuted` | 12 | `textMuted` | rótulo secundário |
| `Small` | 11 | `textMuted` | notas, dicas, descrições |
| `SmallText` | 11 | `text` | listas densas |
| `SmallTitle` | 11 | `title` | título pequeno dourado: bloco de uma ficha, nome de uma página, "Online agora (n)" |
| `Number` | 12 | `text` | números (Arial Narrow: estreita, alinha bem) |
| `Disabled` | 12 | `textDisabled` | texto desligado |
| `Reading` | 14 | `text` | leitura: falas e opções da conversa, texto do livro (4 px entre as linhas) |
| `ReadingTitle` | 18 | `title` | leitura: título de uma missão ou de um livro (3 px entre as linhas) |
| `Caps` | 12 | `rim` | título pequeno de seção em maiúsculas (a conversa) |
| `KeyCap` | 11 | `textMuted` | o nome de uma tecla no botão ("Espaço", "Esc", "Tab"; Arial Narrow) |

### Sons (`T.Play(nome)`)

- `click`: botões.
- `checkOn` / `checkOff`: caixas e opções.
- `tab`: abas e navegação.
- `open` / `close`: janelas e diálogos.
- `notice`: um aviso discreto (entrar na área de uma missão, `Map/QuestAreas.lua`).

## Arte (`Theme/Media`, gerada por `python tools/make_ui_media.py Theme/Media`)

| Arquivo | Forma | Uso |
|---|---|---|
| `fill`, `rim` | retângulo arredondado (raio 6) e o filete de 1,5 px; nine-slice de 8 px | toda caixa |
| `shadow` | sombra suave, 20 px além da forma; nine-slice de 24 px | janelas e diálogos |
| `check`, `close`, `chevron`, `plus`, `minus`, `search` | ícones de traço (2 a 3 px) com pontas redondas | controles |
| `grip` | três diagonais no canto inferior direito, no mesmo traço | alça de redimensionar do `UI.Window` |
| `cog` | engrenagem (contorno dentado e o furo), no mesmo traço | botões de opções (ainda sem uso) |
| `dot`, `ring` | círculo cheio e contorno | botão de opção, polegar do controle deslizante |
| `glow` | luz redonda suave | halos de foco e destaque |

## Primitivas (`Theme/Skin.lua`, `Theme/Medallion.lua`, `Theme/Bars.lua`)

Uma implementação só de cada superfície, para os nossos frames e para os do jogo. Nada aqui grava campo no frame em que desenha (os do jogo também são vestidos): o que é feito é devolvido. A exceção é `Skin.Box`, só para os nossos widgets. O Kit das skins (`F.SkinKit`, `Blizzard/Window.lua`) reexporta estas mesmas funções, e uma skin lê tudo pelo Kit.

- `Skin.Sliced(dono, arquivo, camada, subnível, cor)`: textura do tema com nine-slice; `Skin.Slice(textura)` só aplica as margens.
- `Skin.Around(textura, região, folga)`: a textura sobre a região, com folga além das bordas.
- `Skin.Glyph(dono, arquivo, tamanho, camada, subnível, cor)`: ícone de traço do tema (check, close, chevron...).
- `Skin.HoverGlyph(dono, arquivo, tamanho, cor, corHover, âncora)`: o glifo apagado e uma cópia clara sob o mouse (sinal de recolher, setas).
- `Skin.Panel(dono, opts)`: fundo arredondado mais filete, um cartão (`opts.fill`, `opts.rim`, `opts.region`, `opts.outset` ou `opts.insets`). Devolve fill, rim.
- `Skin.IconBox(dono, ícone)`: a caixa em volta de um ícone, com filete dourado sob o mouse.
- `Skin.RowHover(dono, fill)`: o realce de linha (lavagem e filete dourados).
- `Skin.Box(frame, estilo)`: fundo e filete de um widget nosso, pintados pelo estado; `Skin.SetState(frame, estado)` e `Skin.SetStyle(frame, estilo)`.
- `Skin.Window(frame)`: sombra, degradê escuro e filete dourado; devolve fill, rim e a sombra (`Skin.Shadow` só devolve a textura, não grava campo).
- `Skin.Line(pai, cor, vertical)`: linha de 1 pixel real (nítida em qualquer escala).
- `Skin.Glow(frame, cor)`: halo suave.
- `Skin.CROP` (0,08): o recorte da borda dos ícones do jogo; `Skin.OUTSET` (2): a folga da caixa de ícone.
- Medalhão (`T.Medallion`): `Art`, `Holder(janela, opts)`, `Icon(ícone, nome)`, `Mask`, `Picture`. É o mesmo nas nossas janelas (`UI.Medallion`) e nas do jogo.
- Barras (`T.Bars`): `RoundFill`, `RoundFillOn/Off`, `PaintRoundFill`, `GradientFill`, `FillSpark`. É o visual de toda barra, nossa ou do jogo.

Estilos (`Skin.styles`):
- `button`, `primary`, `ghost`: botões.
- `danger`: o botão principal quando apaga algo (fundo vermelho escuro, filete `danger` com o mouse em cima; o de aceitar do `UI.Confirm` com `danger = true`).
- `control`: campos, menus, caixas de marcar (`checkedDisabled`: caixa marcada e desligada, cinza).
- `card`: caixas de agrupar.
- `cardRow`, `cardRowMuted`: um cartão que é uma opção inteira e acende com o mouse em cima (`Muted`: opção já escolhida, fundo `control`); as opções da conversa.
- `row`: linha clicável, dourada com o mouse em cima.
- `selected`: linha selecionada, ciano.

## Widgets (`Widgets/`, todos em `F.UI`)

Todos recebem `(pai, opts)` e devolvem um frame com a mesma API básica:
- `:SetValue(v, silencioso)` e `:GetValue()`;
- `:SetEnabled(b)`;
- `:SetLabel(texto)`;
- `opts.onChange(valor, widget)`, chamado quando o jogador muda o valor;
- `opts.tooltip`: texto ou `{título, texto}`.

| Widget | Opções principais | Observações |
|---|---|---|
| `UI.Window(opts)` | `name`, `title`, `icon`, `medallion`, `width`, `height`, `store`+`key`, `point` (lugar padrão `{ponto, x, y}`), `resizable`, `minWidth/minHeight`, `strata`, `onClose`, `onResize`, `scale` (leitor do tamanho salvo: `:ApplyScale()`, entre 0,7 e 1,5), `titleLink = {text, tip, onClick}` (o "Janela do jogo" das janelas próprias: `window.fuiTitleLink`) | A única janela própria do addon. Arrasta pela barra de título, fecha com Esc (precisa de `name`), lembra posição e tamanho (`F.SavePoint`); `window.content`, `window.contentTop` (`UI.WindowContentTop(medalhão)` antes de existir), `window.titleBar`, `window.fuiTitle`, `window.fuiClose`, `:SetTitle`, `:SetMedallion`, `:Toggle`, `:ResetPosition` |
| `UI.Button(pai, opts)` | `text`, `style` (`button`, `primary`, `ghost`), `width`, `onClick`, `rightClick` | Sem `width`, a largura acompanha o texto (mínimo 80); só um `primary` por janela |
| `UI.IconButton(pai, opts)` | `icon` (nome da arte ou arquivo; `atlas = true`), `size`, `iconSize`, `color`, `onClick` | |
| `UI.Check(pai, opts)` | `label`, `value`, `get` (relido ao mostrar), `icon` (função, classe), `onChange`, `width` | A linha inteira clica |
| `UI.RadioGroup(pai, opts)` | `options = {{valor, texto}}`, `value`, `vertical`, `onChange` | |
| `UI.Slider(pai, opts)` | `label`, `min`, `max`, `step`, `value`, `format`, `parse` (texto digitado → valor), `onChange` (ao arrastar), `onCommit` (ao soltar ou digitar), `wheel` | A caixa aceita qualquer número (vírgula ou ponto), limitado e arredondado ao passo |
| `UI.Input(pai, opts)` / `UI.SearchBox` | `value`, `placeholder`, `numeric`, `maxLetters`, `onChange`, `onCommit`, `search` | Enter confirma; Esc volta ao texto de antes |
| `UI.Dropdown(pai, opts)` | `options` (lista ou função), `value`, `placeholder`, `onChange`, `menu(root)` | O menu é o do jogo (teclado e controle funcionam), com a nossa caixa |
| `UI.ColorSwatch(pai, opts)` | `label`, `color = {r,g,b,a}`, `hasAlpha`, `onChange` | Abre o seletor de cor do jogo; Cancelar volta a cor |
| `UI.Tabs(pai, opts)` | `tabs = {{chave, texto}}`, `selected`, `onSelect` (ou `onChange`) | `:Select(chave)` (= `:SetValue`), `:GetSelected()` (= `:GetValue`) |
| `UI.SideNav(pai, opts)` | `items = {{chave, texto, ícone}}` ou `{heading = texto}`, `width`, `selected`, `onSelect` (ou `onChange`) | Navegação lateral das janelas com seções; `heading` é um título cinza de grupo; `:Select` (= `:SetValue`) |
| `UI.List(pai, opts)` | `rowHeight`, `build(row, body)`, `update(row, dado)`, `onClick`, `empty`, `selected(dado)`, `headers` | Linhas recicladas (ScrollBox do jogo); `:SetData(lista)`, `:Refresh()`, `:SetEmptyText(texto)`. `selected`: a linha no estilo `selected` (ciano). `headers`: um dado com `header` vira cabeçalho de seção desenhado pela lista (título dourado em `Body`, `count` cinza "(n)", `right` cinza à direita, `folded` dá o +/− e o clique; sem `folded`, sem mouse; filete `rimSoft` no pé) e as células da linha ficam em `body` |
| `UI.Columns(colunas)` | `cols:Fit`, `cols:Place`, `cols:Head(list, rótulos, {sort})`, `cols:Follow(list)`, `cols:Refit(list)` | As colunas que cabem; `Head`: os nomes em `Small` cinza sobre as linhas (o ordenado em dourado com a seta) |
| `UI.ScrollBox(pai, vazio)` / `UI.SetScrollView(box, barra, view)` | | As peças do `UI.List` para uma visão própria (árvore, linhas de vários modelos): caixa, barra e aviso de lista vazia |
| `UI.Link(pai, opts)` | `text`, `onClick`, `height`, `sound`, `tooltip` | Link de texto pequeno ("Redefinir", "Marcar todos"): cinza, branco com o mouse |
| `UI.Divider(pai, altura)` | | Linha vertical curta entre itens de uma fileira (links) |
| `UI.Section(pai, opts)` | `title`, `height`, `onToggle`, `static`, `changedTip` | Seção recolhível: título dourado com +/−, filete, `section.Content`; ponto de aviso quando recolhida com `section.IsChanged()` |
| `UI.ScrollArea(pai)` | | Conteúdo livre com rolagem; devolve a área e o conteúdo |
| `UI.SkinScrollBar(barra)` | | A barra fina do jogo (`MinimalScrollBar`) com o nosso visual: trilho neutro, polegar cinza (ciano ao arrastar), setas em chevron. Lista e área com rolagem já usam |
| `UI.Header(pai, texto, largura)` | | Cabeçalho de seção (dourado com filete) |
| `UI.Separator`, `UI.Note`, `UI.Label` | | Linha, texto cinza com quebra, texto numa fonte do tema |
| `UI.Card(pai, opts)` | `width`, `height`, `title` | `card.content` |
| `UI.ProgressBar(pai, opts)` | `width`, `height` (a barra inteira, trilho incluído), `color`, `min`, `max`, `value`, `text`, `font` | O trilho é o do `Bars.Track` (escuro, filete `rimSoft`), no próprio frame: some com a barra. `text = true`: texto centrado em `Number` (`:SetText`) |
| `UI.Quantity(pai, opts)` | `max()`, `step` (número ou função), `width`, `digits`, `maxText`/`maxTip`, `value`, `onChange` | − [n] + Máx numa fileira só; `:GetValue()`, `:SetValue(v, silencioso)` (entre 1 e `max()`), `:SetEnabled` |
| `UI.TextArea(pai, opts)` | `placeholder`, `maxLetters`, `font`, `box` (estilo, `control`; `false`: sem caixa), `inset`, `onChange`, `onEscape`, `count` | Texto de várias linhas que rola e segue o cursor; o filete acende com o foco; `:SetValue`, `:GetValue`, `:SetFocus`, `area.edit` |
| `UI.DetailCard(pai, opts)` | `width` (240), `top`, `list`, `onClose` | A ficha lateral de um item (guilda, amigos): `icon`, `name`, `sub`; `:AddLine`, `:AddRule`, `:AddBlock(título, editar)`, `:SetBlock`, `:AddButtons`, `:AddLinks`, `:PlaceLinks`, `:Open(b)` (estreita a lista) |
| `UI.CopyText(texto, pergunta)` | | O texto selecionado num campo para Ctrl+C (`UI.Confirm`) |
| `UI.Confirm(opts)` | `title`, `text`, `accept`, `cancel`, `onAccept`, `onCancel`, `input` (`value`, `placeholder`, `maxLetters`, `select`), `danger` (botão no estilo `danger`), `medallion`, `owner` | Diálogo próprio (não o `StaticPopup`, que trava o modo controle); não executa ações protegidas. `UI.CloseConfirm(owner)` fecha só o diálogo desse dono (a janela de opções usa `"settings"`) |
| `UI.Stack(pai, x, y, espaço)` | | Empilha widgets: `:Add(w, espaço, recuo)`, `:Space(n)`, `:Height()` |
| `UI.ShowTooltip`, `UI.AttachTooltip` | | Dica com título dourado e texto |

## Opções declaradas (`Settings/`)

Nenhuma página de opções é desenhada à mão: cada parte declara as suas e a janela desenha.

```lua
F.Settings:AddPage({key = "bags", title = L.PAGE_BAGS, icon = "...", group = "interface", order = 10,
	domain = "hub", db = function() return ns.db end, defaults = ns.defaults}, function(P)
	local module = P:Check{"modules.bags", L.ENABLE_BAGS, tip = L.MODULE_BAGS_DESC, reload = true}
	P:Section(L.SEC_LOOK)
	P:Slider{"bags.columns", L.OPT_BAG_COLUMNS, 6, 24, 1, half = true, parent = module, apply = Apply}
end)
```

- O primeiro valor é o caminho no dado salvo; o segundo, o texto. `get`/`set` substituem o caminho quando o valor mora em outro lugar.
- `parent` deixa a linha cinza enquanto a de cima estiver desligada (e recua a linha quando as duas estão na mesma seção).
- `reload` liga o aviso de recarregar; `apply(valor)` roda a cada mudança; `live` faz o controle deslizante aplicar enquanto arrasta.
- `half` põe duas por linha; `hidden()` esconde; `keywords` ajuda a busca; `percent` mostra 0..1 como 0..100%.
- O padrão vem da tabela `defaults` da página, pelo mesmo caminho: é dele que saem o "Restaurar", a dica "Padrão: ..." e o que entra num perfil.

## Regras de uso

1. **Uma janela, um botão principal.** O resto é `button` ou `ghost`.
2. **Sub-opção recuada 26 px** e desligada enquanto a opção de cima estiver desligada (`SetEnabled`).
3. **Textos em `L`.** Nenhum texto visível fixo no código dos widgets: quem cria o widget passa o texto traduzido.
4. **Nada protegido nos widgets.** Eles não são seguros: ações que o jogo reserva aos próprios botões (usar item, lançar magia, recarregar a interface) usam botões seguros à parte.
5. **Medir antes de enfeitar.** Nenhum `OnUpdate` permanente: os estados mudam por eventos de mouse e foco.

## Conferido no jogo (fase 1)

Conferido pelas capturas da galeria em 15/11/2026: cantos e filete nítidos, menu suspenso sem a arte original, lista reciclando linhas. Corrigido depois: barra de rolagem com a arte da Blizzard, caixa marcada e desligada sem caixa, textos da galeria e filetes curtos.

## O que confirmar no jogo (fase 1, lista original)

Itens que dependem do cliente e só aparecem no jogo; a galeria (`/foui ui`) mostra todos:

- os cantos arredondados (nine-slice) e a nitidez do filete na sua escala de interface;
- a sombra das janelas;
- o menu suspenso sem a arte original por baixo;
- o seletor de cor;
- a lista com rolagem;
- o diálogo fechando com Esc.
