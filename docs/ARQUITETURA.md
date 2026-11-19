# Arquitetura e componentização do ForeverUI

Análise de 18/11/2026: como o addon está organizado, onde estão as duplicações, a arquitetura-alvo e o plano para chegar lá em etapas. As etapas 1 e 2 foram feitas nesta rodada e aguardam teste no jogo (roteiro R9 no fim).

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
| uma barra | `T.Bars` (`RoundFill`, `PaintRoundFill`) | barra lisa ou gradiente próprio |
| cor, espaço, tamanho, fonte | `T.color`/`T.RGBA`, `T.space`, `T.size`, `T.font` | número literal |
| saber se um valor serve | `F.IsFrame`, `F.Readable`, `F.IsSecret` | cópia local |

**Kit e Theme:** o Kit reexporta as primitivas do Theme (`Kit.Sliced = Skin.Sliced`...). São as mesmas funções, não cópias. Assim, uma skin lê tudo pelo Kit, e um módulo de funcionalidade lê tudo por `Skin`/`UI`.

## 3. Plano em etapas

Cada etapa é pequena, deixa o luacheck em zero e é conferida no jogo antes da próxima.

### Etapa 1: fundação (feita)

- Primitivas movidas para o Theme:
  - `Skin.Slice`, `Skin.Sliced`, `Skin.Around`, `Skin.Glyph` e `Skin.HoverGlyph`;
  - `Skin.Panel` (novo), `Skin.IconBox` e `Skin.RowHover`;
  - `Skin.CROP` e `Skin.OUTSET`.
- Arquivos novos:
  - `Theme/Medallion.lua`: arte, `Holder`, ícone, máscara e retrato;
  - `Theme/Bars.lua`: preenchimento arredondado, degradê e faísca.
- `F.IsFrame` no núcleo.
- `Blizzard/Window.lua` reexporta essas peças, em vez de ter as suas.
- `Widgets/Window.lua` e `Widgets/Layout.lua` não leem mais o Kit. Saíram a constante copiada e o gancho tardio do medalhão.
- `Skin.Icon` saiu; os 14 usos agora chamam `Skin.Glyph`.
- A cópia de `Sliced` em `Hub/Glow/Glow.lua` usa a primitiva.
- `Hub/ChatSkin`, `Hub/Bags/Item` e `Hub/Reminders` usam `Skin` (frames próprios), não o Kit.

### Etapa 2: receitas das skins (feita nos arquivos sem alterações pendentes)

- `Card` local virou `Skin.Panel` em Collections, DressUp, Legacy, Professions, Transmog, AuctionHouse e Trainer.
- O holder do medalhão virou `Kit.MedallionHolder` em Calendar, Character, Legacy, Professions, SpellBook, Talents e `UI.Medallion`.
- Abas:
  - `Kit.TabSelected` passa a ser a única forma de saber qual aba está selecionada;
  - `Kit.PaintSideTab` é a pintura padrão de `Kit.LargeSideTab`. Saiu o `PaintTab` de GroupFinder, e o de Collections e Legacy ficou com 2 linhas;
  - `Kit.StripTab` substitui os `DressTab` idênticos de Talents e Transmog.
- `Kit.Window(janela, titleH, opts)`: corpo, arte do retrato apagada, título e fechar. Aplicado em Collections, Legacy, Professions e Social.
- `Kit.CollapseButton`: o sinal +/− das listas recolhíveis.
  - Substitui três `PaintCollapse` idênticos (Legacy, Professions e Social).
  - Character e Trainer passam a usar `Skin.HoverGlyph`.

**Pendente nesta etapa:**
- `Guild.lua` e `Inspect.lua` têm as mesmas cópias (`Card`, `DressWindow`, `PaintTab`, medalhão). Ficaram de fora porque têm alterações suas ainda não commitadas.
- `Durability.lua` usa um cartão com degradê; avaliar `Skin.Panel` com degradê.
- Faltam `DressSearch` (9 cópias, quase todas já delegam a `Kit.SearchBox`), `DressHeader` (8) e `PaintCategory`/`DressCategory` (4).

### Etapa 3: uma janela só

- Migrar as 5 janelas do Hub de `W.CreateWindow` para `UI.Window`.
  - `UI.Window` ganha `opts.point` (posição padrão).
  - O formato da posição salva é o mesmo (`{ponto, ponto relativo, x, y}`), então nada se perde.
- Apagar de `Hub/Widgets.lua` a janela e os wrappers legados. Os poucos usos (Guide, Shopping, Mail) passam a chamar `UI.*`.
- **Diferença visível:** o conteúdo das janelas do Hub desce 4 px (fica igual ao das outras janelas). É o efeito esperado da padronização.

### Etapa 4: widgets do Groups viram widgets do sistema

- `W.Link`, `W.Section` (cabeçalho recolhível) e `W.IconCheck` vão para `Widgets/` como `UI.Link`, `UI.Section` e `UI.IconCheck`, com página na galeria (`/foui ui`).
- O resto (`Dropdown`, `ScrollList`, `ManageScrollBar`, `ActionButton`) vira chamada direta a `UI.*`.

### Etapa 5: opções das skins declarativas

- `Skins:Register(key, module, {label, tip, section, default, options})`. A página itera os módulos registrados.
- Saem os 25 blocos `if` e a tabela de padrões central de `Blizzard/Core.lua`. Uma skin nova passa a ser um arquivo só.
- Depende de `Blizzard/Core.lua` estar commitado.

### Etapa 6: caixas e barras do HUD

- As `SlicedTexture`/`Box` locais (fill + rim + realce) de ActionBars, HudBars, VehicleLeave, Tooltips e WorldMap passam a usar `Skin.Panel`/`Skin.IconBox`.
- As caixas de trilho de CastBars e Nameplates viram `Bars.Track(dono, região, folgaX, folgaY)`.

### Etapa 7: inconsistências visuais (M-21 da revisão de 15/11)

- Números sobre ícones em cinco estilos → `T.IconText`/`T.IconTextFixed`.
- Cores da barra de lançamento do alvo (`UnitFrames/CastBar.lua`) → `T.castColor`.
- Título das dicas do Groups em branco → `UI.ShowTooltip`.
- Caixa de renomear do mapa → `UI.Confirm{input}`.
- Fontes de `Map/ZoneLevels.lua` → tema.

### Etapa 8: utilitários e desempenho

- Os `Readable` locais com outra semântica (TimerBars: "número legível"; Hub/Quests: "texto não vazio") ganham nomes pela intenção no núcleo.
- O `IsFrame` de `Menus.lua` (exige um Frame) vira `F.IsFrame(v) and v:IsObjectType("Frame")`.
- Auditar os 24 `OnUpdate`: cada um precisa ser ligado só enquanto há trabalho (no `OnShow` ou ao começar uma animação).

## 4. O que não mudou de propósito

- Nenhum comportamento: as receitas fazem exatamente o que as cópias faziam (mesmas camadas, subníveis, cores e âncoras).
- As skins continuam sem gravar campos nos frames do jogo (tudo em `Kit.parts`).
- Os arquivos com alterações não commitadas (Guild, Inspect, `Blizzard/Core.lua`, `Theme/Fonts.lua`, UnitFrames, Map, `Hub/ChatNames.lua`) não foram tocados.

## 5. Roteiro de teste no jogo (R9)

Esperado em tudo: **visual idêntico ao de antes**. Qualquer diferença é regressão.

| # | Onde | O que conferir |
|---|---|---|
| R9-01 | `/foui ui` (galeria) | caixas de marcar, rádio, menu, busca, barras de progresso, lista com setas |
| R9-02 | Opções, Procurar grupo, Diálogo de missão | medalhão no canto aparece já na primeira abertura (antes dependia de `OnShow`) |
| R9-03 | Bolsas, Erros, Brilho, Reabastecer, cópia do chat | medalhão e título no lugar |
| R9-04 | Personagem (C) | medalhão, sinais de recolher das listas, abas |
| R9-05 | Grimório e Talentos | medalhão troca grimório/talentos; abas Primária/Secundária em caixas, ciano na selecionada; setas do grimório |
| R9-06 | Profissões | medalhão, abas laterais (ícone por profissão, ciano na selecionada), +/− das categorias abrindo e fechando várias vezes, cartões da lista e da receita |
| R9-07 | Legado | escudo no medalhão, abas laterais, +/− dos desafios, cartões |
| R9-08 | Coleções | título, fechar, abas laterais, retrato, cartões |
| R9-09 | Social | título, fechar, abas (inclusive as desligadas, em cinza), +/− dos grupos |
| R9-10 | Procurar grupo do jogo (I) | abas laterais com ícones, seleção em ciano |
| R9-11 | Transmogrificação | abas do guarda-roupa em caixas, cartões |
| R9-12 | Casa de leilões | painéis, caixa de exibição do item, diálogo de compra |
| R9-13 | Instrutor | cartões de cima e de baixo (lista dividida), +/− das categorias |
| R9-14 | Provador, Calendário | cartão do provador; medalhão do calendário |
| R9-15 | Lembretes, chat, bolsas, mapa | botões com ícone dos lembretes; abas do chat; tinta dos itens nas bolsas; + e − do zoom do mapa |
| R9-16 | Procurar grupo (nosso) | filtros (setas), lista (sinal −), aviso com ponto |
