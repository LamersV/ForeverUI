# R65-A: receitas comuns das janelas próprias (refatoração)

Agente A. Nada aqui foi testado no jogo. `luacheck . -q`: 0 warnings / 0 errors (282 arquivos, a árvore toda,
com os arquivos dos outros agentes como estavam no fim). `check_strings.py`: 0 "defined twice".

## 1. O que mudou

### Receitas novas

| Receita | Onde | Substitui |
|---|---|---|
| `F.ClassFile`, `F.ClassColor`, `F.ClassName`, `F.Ago`, `F.Try` | `Core/Core.lua:131-194` | `ns.ClassColor`/`ns.ClassName`/`ns.Ago`/`Try` da guilda e dos amigos, o `ClassFile` local dos amigos |
| `T.QualityRGB(qualidade)` | `Theme/Tokens.lua:181` (compartilhado, só Edit) | `QualityRGB` do Vendor e do Dialogue (cópia do `Blizzard/Dialogue/Quest.lua:271`, a mais completa) |
| fonte `SmallTitle` (11, `title`) | `Theme/Fonts.lua:15,37` (compartilhado) | `SmallTitle()` local de Guild, Friends e Crafting |
| textos `WIN_*` comuns | `Widgets/Base.lua:29` (`WIN_GAME_WINDOW`, `WIN_EDIT`, `WIN_COPY_Q`, `WIN_MAX`, `WIN_FAILED`, `WIN_AGO_*`); `Settings/Registry.lua:154` (`WIN_SET_SCALE`, `_TIP`, `WIN_SET_RESET`) | 22 chaves repetidas (`GLD_`/`FRN_` `GAME_WINDOW`, `COPY_Q`, `AGO_*`, `SET_SCALE*`, `SET_RESET`, `EDIT`, `MOTD_EDIT`, `FAILED`) |
| `UI.Window{scale, titleLink}` + `window:ApplyScale()` | `Widgets/Window.lua:18-22, 178-187, 226-235` | `ns.ApplyScale` com `SetScale` limitado e o link "Janela do jogo" montado à mão |
| `UI.List{selected, headers}` + `list:SetEmptyText` | `Widgets/List.lua:9-18, 162-226 (cabeçalho), 226-286` | `row.sel` com `accentSoft`, `ShowHeader` local, `list.fuiEmpty` (o campo continua, para quem ainda o lê) |
| `cols:Head(list, rótulos, opts)`, `cols:Follow(list)`, `cols:Refit(list)` | `Widgets/List.lua:350-412` | faixa de nomes de colunas e `FitColumns` à mão (`4 + T.size.scrollBar + 6`) |
| `UI.ProgressBar{text, font}` com o trilho do `Bars.Track`; `bar:SetText`, `bar:SetColorRGB` | `Widgets/Layout.lua:118-148` | as barras StatusBar + `Bars.Track` + `RoundFill` à mão |
| `UI.Quantity(pai, opts)` | `Widgets/Layout.lua:154-205` | − [n] + Máx do Crafting e do Vendor |
| `UI.DetailCard(pai, opts)` | `Widgets/Layout.lua:208-380` | a ficha lateral da guilda e dos amigos |
| `UI.TextArea(pai, opts)` | `Widgets/Input.lua:14-24, 137-237` | caixa de várias linhas da guilda, do correio e das macros |
| `UI.CopyText(texto, pergunta)` | `Widgets/Dialog.lua:193` | `ns.CopyText` com `UI.Confirm` copiado |
| `S:WindowOptions(P, opts)` | `Settings/Registry.lua:163-180` | "Nossa janela", "Tamanho da janela" e "Voltar a janela..." copiados em 7 páginas |
| `Kit.StandIn(nome, spec)` | `Blizzard/Window.lua:2297-2511` | `Take`/`Hook`/`Closed`/`OpenGameWindow`/`TakeBack`/`KeepConcealed`/`AtX` copiados em 7 partes |
| `Kit.OwnSideTabs(frame, specs, onSelect)`, `Kit.OwnSideTab(frame, spec)` | `Blizzard/Window.lua:2513-2575` | as colunas de `Kit.SideTabBox` montadas à mão |
| galeria: página "Janelas próprias" e `UI.GalleryPage(chave, título, build)` | `Widgets/Gallery.lua:302-440`; a página "Kit" vem de `Blizzard/Window.lua:2577` | — |

Por que `F.Ago`/`F.Try` leem textos declarados em `Widgets/Base.lua`: `Core/Core.lua` carrega antes de
`Core/Locale.lua` (onde nasce `F.AddStrings`), e `Core/Locale.lua` não é do meu escopo. Os dois leem `F.L` na hora
da chamada, então funciona; o lugar natural é `Core/Locale.lua` (pedido fora do escopo, seção 8).

### Guild e Friends migradas

- `Guild/Core.lua`: textos repetidos fora; `ns.ClassColor/ClassName/Ago` saíram (agora `F.*`); `Try` = `F.Try(func,
  L.GLD_FAILED, ...)` (a guilda mantém a sua frase "(em combate ou numa instância?)"); `ns.CopyText` = `UI.CopyText`;
  a tomada da janela é `Kit.StandIn("CommunitiesFrame", ...)` com `accept` (está na guilda e a guilda é o clube
  mostrado), `toggle`, `refuse` (combate e bloqueio do chat, com a linha de erro do jogo), `showGame` e `onHook`
  (o gancho em `SelectClub`).
- `Guild/Window.lua`: `UI.Window{scale, titleLink}`; a contagem online ancorada em `frame.fuiTitleLink`; lista de
  membros com `selected`, `COLUMNS:Head(...sort...)` e `COLUMNS:Refit`; ficha com `UI.DetailCard`; "Online agora"
  em `SmallTitle`; edição das informações com `UI.TextArea{box = false, inset = 0}` no mesmo lugar do texto;
  abas com `Kit.OwnSideTabs`.
- `Friends/Core.lua`: o mesmo nos textos e ajudantes (`ClassFile = F.ClassFile`); `Try` = `F.Try(func, nil, ...)`
  (a frase era igual à comum); a tomada é `Kit.StandIn("SocialUIFrame", ...)` com `begin`/`keep`/`taken` (o pedido
  de aba lido no quadro seguinte), `refuse` (combate com a janela protegida) e `onHook` (os ganchos em
  `SocialUIControl`, que usam `stand:IsPending()`).
- `Friends/Window.lua`: `UI.Window{scale, titleLink}`; listas de amigos e de ignorados com `headers = true` (as
  células em `body`; `BuildHeaderPart`/`ShowHeader` saíram); `selected`; `COLUMNS:Follow`/`Refit` (sem faixa de
  nomes, como antes); ficha com `UI.DetailCard`; títulos de página em `SmallTitle`; abas com contador por
  `Kit.OwnSideTabs` + `tabs:SetCount("requests", n)`.
- `Guild/Settings.lua`, `Friends/Settings.lua`: `S:WindowOptions`.

## 2. Diferenças visíveis que a receita unifica (Guild e Friends)

1. **Linha selecionada sob o mouse:** só ciano (o estilo `selected` do tema). Antes, o ciano por cima do dourado do realce.
2. **Cabeçalhos de seção dos amigos e dos ignorados** ("Online (3)", "Desconectados (5)", "Ignorados (n)"): agora
   `Body` dourado (12) a 8 px da borda, com o filete dourado suave no pé (o visual do `Kit.ListHeader`). Antes,
   `Small` dourado (11) a 12 px, sem filete. Continuam sem mouse.
3. **Editar as informações da guilda:** o texto continua no mesmo lugar e sem caixa, mas agora rola e acompanha o
   cursor (antes, uma caixa fixa de 200 px sem rolagem; texto longo sumia).
4. Nenhum texto mudou de conteúdo (as chaves `WIN_*` têm as mesmas frases).

Fora da guilda e dos amigos, pela receita:
5. **`UI.ProgressBar`** agora tem o trilho do `Bars.Track` (escuro opaco `track` e filete `rimSoft` dourado) no
   lugar da caixa `control` (filete branco 10%). Muda o visual de quem já usava: `Blizzard/Dialogue/Book.lua`
   (barra de status), `Blizzard/Dialogue/Core.lua` (reputação), `Blizzard/Dialogue/Quest.lua` (barra da missão) e
   `Map/FlightTimer.lua` (letreiro do voo). Mesma geometria (preenchimento 2 px para dentro).

## 3. Decisões e alternativas descartadas

- **Cabeçalho de seção desenhado pelo `UI.List`** (JANB-09), com as células da linha num `body` (o padrão que os
  amigos já tinham). Descartado: um modelo de linha por tipo (`SetElementFactory`), porque linhas de "Button" sem
  template dividem o mesmo pool e voltariam trocadas. Com `headers`, o `update` do chamador não roda para o cabeçalho.
- **Seleção pelo estilo `selected`** (JANA-06), como o Bestiário, em vez de manter a textura `row.sel` dentro do
  `UI.List`: um visual só.
- **`cols:Head` ancorado nas duas pontas da lista** (do recuo das linhas até o espaço da barra): a largura segue a
  lista sozinha, sem `SetWidth(RowWidth)`.
- **`UI.TextArea` rola por um `UI.ScrollArea`** e segue o cursor com um `C_Timer.After(0)` por mudança (a lógica do
  `ScrollingEdit_OnUpdate` do jogo, sem `OnUpdate` permanente).
- **Widgets sem texto próprio** (regra 3 do DESIGN): `titleLink`, `UI.Quantity`, `UI.DetailCard` e `UI.CopyText`
  recebem o texto do chamador (`L.WIN_*`).
- **`Kit.StandIn` cria-se no carregamento do arquivo** (Guild, Friends): engancha já se o frame existe, senão por
  `Kit.WhenLoaded(addon)`. Antes o gancho esperava o `Loaded` da parte; como o `enabled()` lê `ns.db` com guarda,
  o resultado é o mesmo.
- **Ordem dos ganchos de sessão**: `onTake` roda depois do `Kit.Conceal` (a ordem do Treinador); `onGive` antes do
  `Kit.Reveal` (a ordem do Treinador; no Correio o `SendShowing` passa de depois para antes, sem efeito).
- A galeria (`Widgets/`) não lê o Kit: a página "Kit" é registrada por `Blizzard/Window.lua` com
  `UI.GalleryPage` (camada de cima usa a de baixo).

## 4. API para os próximos agentes

Regra de camada: `Kit.*` só em `Blizzard/Window.lua` e acima; `UI.*`/`T.*`/`F.*` em qualquer parte.

### `Kit.StandIn(nome, spec)` → `stand`

```lua
-- spec (obrigatórios): enabled(), open(), close(), isShown()
-- spec.session      true: a do jogo guarda conversa com NPC (fica aberta, Kit.Conceal); false/nil: escondida no quadro seguinte
-- spec.addon        addon do jogo que cria o frame (Kit.WhenLoaded) quando ele ainda não existe
-- spec.accept(frame)    false: esta abertura fica com o jogo (não é a guilda, treinador de ajudante...)
-- spec.declined(frame)  uma abertura não tomada (desligado, passthrough, accept falso)
-- spec.onHook(frame, stand)   depois de enganchar (mais ganchos: SelectClub, SocialUIControl)
-- sem sessão: spec.toggle (aberta de novo com a nossa aberta: a nossa fecha), spec.begin(frame),
--   spec.keep(frame) (true no quadro seguinte: a do jogo fica como está até fechar), spec.taken(frame, wasOpen),
--   spec.refuse() (true: agora não; ela mesma diz por quê), spec.showGame() (abre a do jogo)
-- com sessão: spec.away (texto quando não está no NPC), spec.onTake(frame) (depois de cada Conceal de uma tomada),
--   spec.onHide(frame) (a do jogo fechou; true: a nossa fica aberta), spec.onGive(frame) (antes do Reveal ao
--   devolver), spec.closeSession (CloseTrainer...; quando a do jogo não está à vista ao fechar a nossa),
--   spec.hide(frame) (como esconder a do jogo ao fechar a nossa; padrão HideUIPanel), spec.closedEvent ("TRAINER_CLOSED")
-- stand:Frame(), stand:IsUp() (= AtX), stand:Take(frame), stand:OpenGameWindow(), stand:HandOver(keep),
-- stand:TakeBack(), stand:Closed() (no onClose da nossa; false enquanto devolve), stand:KeepConcealed(),
-- stand:IsConcealed(), stand:IsPassthrough(), stand:IsPending()
```

Exemplo (Treinador):

```lua
local stand = Kit.StandIn("ClassTrainerFrame", {addon = "Blizzard_TrainerUI", session = true,
	enabled = function() return ns.db ~= nil and ns.db.enabled end,
	accept = function() return not IsPetTrainer() end,
	open = function() ns:Open() end, close = function() ns:Close() end,
	isShown = function() return ns.IsShown ~= nil and ns.IsShown() end,
	away = L.TRN_NOT_AT_TRAINER, closeSession = CloseTrainer, closedEvent = "TRAINER_CLOSED",
	onTake = ShowEveryService, onHide = RestoreFilters, onGive = RestoreFilters})
ns.AtTrainer = function() return stand:IsUp() end
ns.KeepConcealed = function() stand:KeepConcealed() end
ns.Closed = function() stand:Closed() end
ns.OpenGameWindow = function() stand:OpenGameWindow() end
ns.TakeBack = function() stand:TakeBack() end
```

### `Kit.OwnSideTabs(frame, specs, onSelect)` → `tabs`

```lua
-- specs: {{key, dica, ícone ("Media\\Tabs\\x"), count = true, gap = px extra acima}, ...}
-- onSelect(key): clique noutra aba (o som já tocou); o chamador mostra a página e chama tabs:Paint(key)
-- tabs.list, tabs.byKey[key], tabs.selected, tabs:Paint(key), tabs:SetCount(key, n)
-- Kit.OwnSideTab(frame, {icon, tip, onClick, count}): um marcador avulso, sem lugar (o chamador ancora)
frame.Tabs = Kit.OwnSideTabs(frame, {{"inbox", L.MBX_TAB_INBOX, "Media\\Tabs\\mail_inbox"},
	{"send", L.MBX_TAB_SEND, "Media\\Tabs\\mail_send"}}, ns.ShowTab)
-- e no ShowTab: frame.Tabs:Paint(key)
```

### `UI.Window{scale, titleLink}` + `S:WindowOptions(P, opts)`

```lua
frame = UI.Window({..., scale = function() return ns.db.scale end,
	titleLink = {text = L.WIN_GAME_WINDOW, tip = L.MBX_GAME_WINDOW_TIP, onClick = function() ns.OpenGameWindow() end}})
-- window.fuiTitleLink (ancore algo à esquerda dele: o título já para nele, a -T.space.md, sem quebra)
function ns.ApplyScale() if frame then frame:ApplyScale() end end -- (sem chamar no fim do Build: o UI.Window já aplica)
S:WindowOptions(P, {enabled = {L.X_SET_ENABLED, L.X_SET_ENABLED_TIP, function(value) ... end},
	rows = function(P) P:Check{"summary", ...} end, -- (opcional: linhas próprias depois de "Nossa janela")
	apply = function() ns.ApplyScale() end, reset = function() ns:ResetWindow() end})
```
Depois de migrar, apague `X_GAME_WINDOW`, `X_SET_SCALE`, `X_SET_SCALE_TIP`, `X_SET_RESET` (mantenha `X_GAME_WINDOW_TIP`).

### `UI.List{selected, headers}`, `list:SetEmptyText`, `cols:Head/Follow/Refit`

```lua
R.list = UI.List(page, {rowHeight = ROW, spacing = 0, empty = L.X_EMPTY, headers = true,
	build = function(row, body) ... (células em body) end, update = UpdateRow, onClick = ClickRow,
	selected = function(item) return R.sel == item.id end})
-- cabeçalho: {header = true, text = "Nome", count = 12, right = "texto à direita", folded = true/false/nil, ...}
--   folded nil: sem mouse; true/false: +/− e o clique vai ao onClick (item.header verdadeiro)
--   o update NÃO roda para cabeçalho: tire o ramo "if item.header then ..." do UpdateRow
R.list:SetEmptyText(texto) -- (no lugar de R.list.fuiEmpty:SetText)
R.list:Refresh() -- depois de mudar a seleção (repinta pelo selected)
R.head = COLUMNS:Head(R.list, {name = L.X_NAME, ...}, {height = 20, gap = 2,
	sort = {get = function() return db.sort, db.desc end, onClick = SortBy}}) -- SortBy chama R.head:Paint()
COLUMNS:Follow(R.list) -- só as colunas (sem faixa de nomes); Head já chama Follow
page:SetScript("OnShow", function() F.Call(COLUMNS.Refit, COLUMNS, R.list) end)
```

### `UI.ProgressBar{text}`, `UI.Quantity`, `UI.TextArea`, `UI.DetailCard`, `UI.CopyText`

```lua
local bar = UI.ProgressBar(parent, {height = BAR_H + 4, text = true, font = "Number", color = "accent"})
bar:SetPoint("LEFT", ...) bar:SetPoint("RIGHT", ...) -- (height = a barra inteira, trilho incluído)
bar:SetValue(v); bar:SetText("120 / 300"); bar:SetColor("warning"); bar:Hide() -- (o trilho some junto)
-- mouse/dica: no próprio frame (bar:EnableMouse(true); bar:SetScript("OnEnter", ...)); bar.text é a FontString

local q = UI.Quantity(parent, {width = 44, digits = 3, step = 1 or function() ... end,
	max = function() return top end, maxText = L.WIN_MAX, maxTip = L.X_MAX_TIP, onChange = function(v) ... end})
q:GetValue(); q:SetValue(1, true); q:SetEnabled(b) -- (q.minus, q.box, q.plus, q.max)

local area = UI.TextArea(parent, {box = "control" or "card" or false, inset = 8, placeholder = L.X_HINT,
	maxLetters = 255, count = true, onChange = function(text) end, onEscape = function(area) end})
area:SetValue(t); area:GetValue(); area:SetFocus(); area.edit (o EditBox: OnTabPressed etc.)
-- o UI.TextArea usa os scripts OnTextChanged/OnEditFocusGained/Lost/OnEscapePressed/OnCursorChanged do edit e o
-- OnMouseUp da caixa: para somar comportamento use HookScript (ex.: o PaintEditor das macros) ou reescreva o
-- OnMouseUp da caixa depois de criar (o "soltar item" do correio)

local card = UI.DetailCard(page, {list = R.list, top = -(T.size.control + GAP), onClose = function() Select(nil) end})
card.icon, card.name, card.sub -- cabeça
card.kind = card:AddLine("Body"); card:AddRule()
card.note = card:AddBlock(L.X_NOTE, {L.WIN_EDIT, function() ... end}) -- {head, label, edit}
card:AddLinks({{"remove", L.X_REMOVE, function() ... end}}); card.whisper, card.party = card:AddButtons({...}, {...})
card:Open(shown); card:SetBlock(card.note, texto, L.X_EMPTY, podeEditar); card:HideBlock(b); card:PlaceLinks()

UI.CopyText(texto, L.WIN_COPY_Q)
```

### Ajudantes

`F.ClassColor(classe, tokenSeDesconhecida)` (arquivo "MAGE" ou nome localizado; `textMuted` por padrão) → r, g, b;
`F.ClassName(classe)`; `F.ClassFile(classe)`; `F.Ago(horas)` → "< 1 h", "5 h", "3 d", "2 mês", "1 a";
`F.Try(func, mensagem, ...)` → `true, resultados` ou `false` e a linha no chat (padrão `L.WIN_FAILED`, "O jogo não
deixou agora."); `T.QualityRGB(qualidade)` (`text` sem qualidade); `UI.Label(pai, texto, "SmallTitle")`.

### O que trocar, janela por janela (linhas de hoje, antes da fase 2)

**Mailbox**
- `Core.lua:772-863` (tomada) → `Kit.StandIn("MailFrame", {addon = "Blizzard_MailFrame", session = true, away = L.MBX_NOT_AT_MAILBOX,
  closeSession = function() if not F.IsFrame(_G.MailFrame) and CloseMail then CloseMail() end end` (a regra de hoje: `CloseMail`
  só sem frame), `onTake` = esconder `OpenMailFrame` se à vista (hoje só no TakeBack; na tomada é sem efeito),
  `onHide = function() Run:Stop("closed") end`, `onGive` = `ns.SendShowing(SendMailFrame à vista)`}).
  `ns.Closed` = `Run:Stop("closed"); ns.SendShowing(false); stand:Closed()`. Não use `closedEvent`: o `MAIL_CLOSED` hoje
  só escuta com a janela aberta (`Window.lua:139`).
- `Core.lua:321` `Try` → `F.Try(func, nil, ...)`; apague `MBX_FAILED`.
- `Window.lua:59-65` link → `titleLink`; `Window.lua:70-104` → `Kit.OwnSideTabs` (o `ns.ShowTab` chama `frame.Tabs:Paint`);
  `Window.lua:150`/`174` → `scale`; `Settings.lua` → `S:WindowOptions` com `rows` para o "summary".
- `Inbox.lua:106` → `SetEmptyText`; `Inbox.lua:150` `row.sel` → `selected`.
- `Send.lua:359-393` corpo da carta → `UI.TextArea{box = "card", inset = GAP, placeholder = L.MBX_BODY, maxLetters = 500}`
  (o recuo era PAD na horizontal e GAP na vertical: a receita tem um só; diga a diferença), e o "soltar item" e o Tab por
  cima (`area.edit:SetScript("OnTabPressed", ...)`, `area:SetScript("OnMouseUp", Drop)`, `OnReceiveDrag`).

**Macros**
- `Core.lua:443-480` → `Kit.StandIn("MacroFrame", {addon = "Blizzard_MacroUI", showGame = function() if ShowMacroFrame then ShowMacroFrame() end end, ...})`
  sem `toggle` (hoje a nossa sempre abre).
- `Core.lua:179` `Try`: fica a recusa em combate, depois `return F.Try(func, nil, ...)` (já devolve os resultados).
- `Window.lua:555-562` → `titleLink` (o `onClick` faz `SaveIfChanged` antes); `Window.lua:541`/`568` → `scale`; `Settings.lua`.
- `Window.lua:74-97` cabeçalhos → `{header = true, text = set[2], right = L.MAC_COUNT:format(...)}` com `headers = true`
  (resolve o JANA-07: cabeçalho sem realce, sem clique e sem arrastar); as células em `body`; o ramo de cabeçalho de
  `UpdateRow` (`:131-143`) sai; `:95` → `SetEmptyText`; `:115` → `selected = function(i) return E.sel == i.index end`.
- `Window.lua:336-357` editor → `UI.TextArea{box = "control", inset = GAP, placeholder = L.MAC_TEXT_HINT, maxLetters = ns.MAX_TEXT, onChange}`;
  o `PaintEditor` no foco por `area.edit:HookScript`; o contador `E.count` (`:364`) pode ser o `count = true` se o formato servir.

**Vendor**
- `Core.lua:668-759` → `Kit.StandIn("MerchantFrame", {addon = "Blizzard_UIPanels_Game", session = true, away = L.VND_NOT_AT_MERCHANT,
  closeSession = CloseMerchant, closedEvent = "MERCHANT_CLOSED", ...})`; `ns.Closed` = `Finish(L.VND_STOP_CLOSED); ForgetAwaited(); stand:Closed()`.
- `Core.lua:228` `Try` → `F.Try(func, nil, ...)`; apague `VND_FAILED`.
- `Window.lua:59-62`, `:69-103`, `:216`, `Settings.lua` como acima.
- `Buy.lua:56-65` → `ns.QualityRGB = T.QualityRGB` (o `Buyback.lua:22` continua lendo `ns.QualityRGB`).
- `Buy.lua:126` → `SetEmptyText`; `Buy.lua:167` → `selected`.
- `Buy.lua:281-304` → `UI.Quantity{width = 52, digits = 4, step = function() local e = Selected(); return e and e.stack or 1 end,
  max = function() local e = Selected(); return e and ns.MaxQuantity(e) or 1 end, maxText = L.WIN_MAX, maxTip = L.VND_MAX_TIP,
  onChange = PaintBuy}` ancorado pela direita (`q:SetPoint("RIGHT", R.total, "LEFT", -PAD, 0)`); confira o `SetQty` de `Buy.lua:216`
  (limites) antes de trocar. `WIN_MAX` é "Máx." e `VND_MAX` era "Máx" (sem ponto).
- `Buy.lua:328-...` progresso da fila → `UI.ProgressBar{text = true}`.

**Trainer**
- `Core.lua:406-498` → o exemplo da seção acima (a ordem `RestoreFilters` antes do `Reveal` fica igual).
- `Core.lua:172` `Try` → `F.Try(func, nil, ...)`.
- `Window.lua:313-317`, `:441`/`:460`, `Settings.lua` como acima.
- `Window.lua:138-158` cabeçalhos → `{header = true, group = key, text = L[ns.LABELS[key]], count = #list,
  right = total > 0 and ns.Coins(total) or nil, folded = ...}`; células em `body`; o ramo de cabeçalho de `UpdateRow`
  (`:211-223`) sai (o `R.Tip` do cabeçalho "missão" continua: um cabeçalho que dobra tem mouse). Diferenças: o +/− passa
  de cinza para dourado, a 8 px; o valor à direita em `Small`.
- `Window.lua:163` → `SetEmptyText`; `:190` → `selected = function(i) return R.sel ~= nil and i.key == R.sel and not i.quest end`.
- `Window.lua:331-344` barra de perícia → `UI.ProgressBar{text = true, height = BAR_H + 4}`; `UpdateBar` (`:299-310`):
  `bar:SetShown` esconde o trilho junto (o JANB-10), `bar:SetColor(...)` no lugar de `Bars.PaintRoundFill`.

**Crafting** (junto do JANB-07)
- `Core.lua:709-955` → `Kit.StandIn("ProfessionsFrame", {addon = "Blizzard_Professions", session = true,
  accept = BookPage oculta, CraftingPage à vista e ns.OwnOpen()` (o resto do `Eligible`), `declined = function() Hold(); Check() end`,
  `open = ShowParked`, `onHide` = a lógica de hoje (`:865-891`) devolvendo `true` quando a nossa fica (visão geral, troca de
  profissão), `hide` = o esconder de hoje que aceita combate (`:917-923`), `onGive = GuideUpdate`, `away = L.CRF_NO_PROFESSION`}).
  `parked` → `stand:IsConcealed()`; `HandOver` → `stand:HandOver(false)`; `ns.OpenGameWindow` → `stand:OpenGameWindow()`;
  `TakeBack` → `stand:TakeBack()`; `Check`/`Take` dos eventos → `stand:Take()`; `handing` = o `switching` do StandIn
  (`stand:Closed()` devolve `false` enquanto devolve). Saem `Shrink`, `Park`, `Unpark`, `oldScale` e os 4 `hooksecurefunc`
  globais (`:895-899`). Chame `stand:KeepConcealed()` depois de cada `Book:Read` e 1 a 2 quadros depois de abrir. O
  `TakeBook` (página Profissões) continua do Crafting.
- `Window.lua:271-277` → `titleLink` (o título passa de −GAP para −PAD do link: 4 px).
- `Window.lua:884-907` → `Kit.OwnSideTabs` para `overview`/`level`; as abas de profissão (`:207-218`) por `Kit.OwnSideTab(frame,
  {onClick = OpenTab})` + `OnEnter` próprio; o `FillTabs` continua encadeando; `PaintTabs` = `frame.Tabs:Paint(key)` + o
  `Kit.PaintTabBox` das profissões.
- `Window.lua:912`/`937`, `Settings.lua` como acima.
- `Window.lua:86` `SmallTitle` → fonte `SmallTitle`; `Window.lua:144` `QualityColor(itemID)` → achar a qualidade e chamar
  `T.QualityRGB` (mantenha o "nil quando não sabe" que o chamador espera).
- `Window.lua:285-302` barra de perícia, `Window.lua:759-773` "Fabricando 3/10" (fonte `Small` com cor `text`),
  `Overview.lua:245-257` barras dos cartões → `UI.ProgressBar{text = true}`.
- `Window.lua:740-753` → `UI.Quantity{width = 44, digits = 3, max = function() local e = Selected(); return e and math.max(e.count or 0, 1) or 1 end,
  maxText = L.WIN_MAX, maxTip = L.CRF_MAX_TIP}` (`R.qty` → `q:GetValue()`; o `SetQty(1)` da seleção → `q:SetValue(1, true)`).
- `Window.lua:353-369` cabeçalhos → `{header = true, cat = key, text = nome, right = #group, folded = ...}`; células em `body`;
  ramo de cabeçalho de `UpdateRow` (`:411-426`) sai; `:369` → `SetEmptyText`; `:404` → `selected = function(i) return R.selected == i.id end`.
- `Level.lua:115` → `SetEmptyText`.

Cópias em OUTRAS partes (não migradas, como pedido):
- cor de classe: `Groups/Core.lua:95` (`ns.ClassColor` devolve a tabela: contrato diferente), `Hub/ChatSidebar.lua:129`
  (CHAT-09: troque o `ClassColor` local por `F.ClassColor(nome localizado, "text")`), `Hub/Bags/Container.lua:1184`,
  `Hub/Bags/Tooltip.lua:18`, `Hub/Characters.lua:148`, `Settings/Profiles.lua:217` (`ClassColored`: pintam o nome);
- "há quanto": `Auction/Core.lua:188` (dias), `Hub/Encounters.lua:330`, `Map/DungeonTracker.lua:511`, `Map/Gathering.lua:238`,
  `Map/Rares.lua:105` (carimbos/segundos: converter para horas e usar `F.Ago` se as frases servirem);
- qualidade: `Blizzard/Dialogue/Quest.lua:271` (igual ao `T.QualityRGB`), `Hub/Disenchant.lua:197` (`QualityHex`);
- nomes de colunas: `Hub/Characters.lua:582-593`, `Hub/Encounters.lua:477-487`, `Hub/Ledger.lua:282`,
  `Map/DungeonTracker.lua:620-626`, `Map/Gathering.lua:408` (MINI-14/WINB-06 → `cols:Head`);
- abas laterais: `Bestiary/Window.lua:1133-1173` (UGB-16 → `Kit.OwnSideTabs`);
- o recuo `scrollBar + 6` à mão: `Bestiary/PlayerGear.lua:316`, `Hub/Chat.lua:43`, `Hub/Errors/Window.lua:238`, `Mailbox/Inbox.lua:422`.
(Linhas de hoje; outros agentes mexeram em `Hub/` e `Map/` nesta rodada.)

## 5. Roteiro de teste no jogo

| R65-A-01 | Guilda | J abre a nossa; J de novo fecha; a janela do jogo não pisca | ⬜ |
| R65-A-02 | Guilda | Na janela do jogo, escolher uma comunidade (não a guilda): fica a do jogo | ⬜ |
| R65-A-03 | Guilda | "Janela do jogo": a nossa fecha e a do jogo abre como é; fechar a do jogo e J: a nossa volta | ⬜ |
| R65-A-04 | Guilda | Em combate, "Janela do jogo": a linha vermelha de erro do jogo, nada abre | ⬜ |
| R65-A-05 | Guilda > Membros | Nomes das colunas alinhados às colunas; clique ordena (dourado + seta), de novo inverte | ⬜ |
| R65-A-06 | Guilda > Membros | Estreitar a janela: a Nota sai primeiro e os nomes das colunas acompanham | ⬜ |
| R65-A-07 | Guilda > Membros | Clique num membro: ficha igual à de antes, linha ciano (sob o mouse continua ciano); X fecha e a lista volta à largura toda | ⬜ |
| R65-A-08 | Guilda > ficha | "Editar" das notas só com permissão; nota de oficial some sem permissão; Promover/Rebaixar/Remover só com posto, e o filete acima some sem nenhum | ⬜ |
| R65-A-09 | Guilda > Guilda | "Editar" as informações: texto no mesmo lugar; texto longo rola e acompanha o cursor; Esc cancela; Salvar grava | ⬜ |
| R65-A-10 | Guilda | Título com a contagem online à esquerda de "Janela do jogo"; dica da contagem e do link como antes | ⬜ |
| R65-A-11 | Opções > Social > Guilda e Amigos | Mesmos textos; "Tamanho da janela" muda ao arrastar; "Voltar a janela..." recoloca | ⬜ |
| R65-A-12 | Amigos | O abre a nossa; O de novo fecha; a aba de raide abre a do jogo como está | ⬜ |
| R65-A-13 | Amigos | Teclas de Aliados recentes / ignorados abrem a nossa na página certa; de novo na mesma página fecha | ⬜ |
| R65-A-14 | Amigos | "Janela do jogo" em cada página abre a do jogo na mesma página; em combate com a janela protegida: aviso no chat | ⬜ |
| R65-A-15 | Amigos > Amigos | "Online (n)" e "Desconectados (n)": dourados com filete no pé, sem realce nem clique | ⬜ |
| R65-A-16 | Amigos > Amigos | Clique num amigo: ficha (Copiar BattleTag só do Battle.net, Copiar nome só do jogo/aqui, mensagem só se houver) | ⬜ |
| R65-A-17 | Amigos > Pedidos | O número de pedidos aparece no marcador e some com zero | ⬜ |
| R65-A-18 | Amigos > Ignorados / Aliados | Cabeçalhos "Ignorados (n)"/"Bloqueados (n)" no novo visual; Aliados: colunas acompanham a largura | ⬜ |
| R65-A-19 | Amigos e Guilda | Copiar nome / BattleTag / mensagem do dia: diálogo com o texto selecionado | ⬜ |
| R65-A-20 | `/foui ui` > Janelas próprias | Cabeçalhos dobram (+/−), colunas ordenam, linha seleciona e abre a ficha, "Lista vazia" mostra o aviso | ⬜ |
| R65-A-21 | `/foui ui` > Janelas próprias | Barra com texto (clique avança), quantidade −/+/Máx (digitar 50 vira 20), texto com contador e rolagem | ⬜ |
| R65-A-22 | `/foui ui` | Link "Link do título" na barra; aba Kit com 3 marcadores laterais (contador 3 no último); aba Texto mostra SmallTitle | ⬜ |
| R65-A-23 | Conversa com NPC, voo | Barras de reputação, de status do livro, da missão e do letreiro do voo com trilho escuro e filete dourado | ⬜ |

Só `/reload` (nenhum arquivo novo).

## 6. Arquivos novos e TOC

Nenhum arquivo novo do addon, nenhuma entrada nova no TOC. Só este relatório (`docs/r65/A.md`).

## 7. APIs do cliente e fatos

- `EditBox:GetNumLetters()` e o script `OnCursorChanged` (y, altura do cursor): confirmados em
  `temp/jogo/codigo/addons/blizzard_sharedxml/shared/inputbox/inputboxtemplates.lua` e `blizzard_macroui/blizzard_macroui.xml`.
- Um `EditBox` multilinha como conteúdo de rolagem cresce com o texto a partir de uma altura de 1
  (`InputScrollFrameTemplate`, `inputboxtemplates.xml`): é o que o `UI.TextArea` usa.
- Nenhum `read_globals` novo (`strlenutf8` foi evitado: `GetNumLetters` faz o mesmo).

## 8. Pendências, riscos e pedidos fora do escopo

- **Fora do escopo (pedido):** mover para `Core/Locale.lua` os textos `WIN_AGO_*` e `WIN_FAILED` (hoje em
  `Widgets/Base.lua:29` porque o `Core/Core.lua` carrega antes do `F.AddStrings`).
- **Fora do escopo (pedido, CHAT-09):** `Hub/ChatSidebar.lua:129-139` → `F.ClassColor(nomeLocalizado, "text")`.
- **Risco:** o `UI.TextArea` (rolagem e cursor) é novo e não foi visto no jogo; na guilda ele só aparece em "Editar".
- **Risco:** `UI.ProgressBar` mudou o visual de 4 barras de outras partes (seção 2, item 5); se alguém preferir o
  visual antigo, é só uma opção a mais (não fiz).
- `list.fuiEmpty` continua existindo (Bestiário, Mapa e as janelas da fase 2 ainda leem): apagar quando ninguém usar.
- `Kit.StandIn` não muda comportamento nas 7 variantes pelo que li (Guild, Friends e Macros sem sessão; Mailbox,
  Trainer e Vendor com sessão; Crafting com `declined`/`onHide`/`hide`/`HandOver(false)` para a migração do JANB-07).
  Não parei: nenhuma variante pediu algo que a receita não tenha.

## 9. Maquetes desatualizadas (`docs/interfaces/`)

- `amigos.html`: cabeçalhos "Online (n)"/"Desconectados (n)" e os da página Ignorados (Body dourado com filete no pé,
  a 8 px); linha selecionada sob o mouse só ciano.
- `guilda.html`: a edição das informações agora rola (sem mudança de desenho); linha selecionada sob o mouse só ciano.
