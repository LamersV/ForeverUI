# Bolsas: comprar compartimento no banco, visão por tipo e revisão da área (16/12/2026)

Não testado no jogo. Nada commitado. Arquivos novos (`Hub/Bags/Categories.lua` no TOC e
`Hub/Media/bytype.tga`): a rodada inteira pede **reiniciar o jogo**.

## 1. O que mudou

| Arquivo | Onde | O quê |
|---|---|---|
| `Hub/Bags/Categories.lua` (novo) | todo | `Categories.Classify(item, quality, questInfo) -> key, classID, subClassID` (função pura, `C_Item.GetItemInfoInstant`, `Enum.ItemClass` com os números de reserva, nomes conferidos em `itemconstantsdocumentation.lua`), `Categories.order`, `Categories.Name`; strings `BAGCAT_*` e `BYTYPE_*` por `F.AddStrings` (en/pt) |
| `Hub/Bags/Container.lua` | 122 | `Container:IsByType()`; a assinatura inclui a visão (107-109) |
| | 162 | `Container:IsBagShown(bag)` (a condição que estava dentro de `GetGroups`, sem mudar o efeito) |
| | 198-298 | **receita única de título**: `DecorateTitle` (nome em `Heading`, contagem `(N)` em `textMuted`, filete `rimSoft` com `Skin.Line` até a borda direita da grade), `AddTitle`, `AddKeyringTitle` (o chaveiro, com chevron e clique, agora por cima da mesma receita), `CountItems`, `UpdateTitles` (substitui `UpdateKeyringHeader`) |
| | 301-342 | grade: `AddSlot` (botão no holder da bolsa), `PlaceButton` (o `pcall(SetPoint)` de antes), `AddBagGrid` |
| | 345 | `LayoutByBag`: o laço de antes, igual |
| | 383 | `LayoutByType`: seções na ordem de `Categories.order`, ordenadas por qualidade ↓, classe, subclasse, item, bolsa, espaço; "Livres" com um espaço por tipo de bolsa (normais primeiro); o chaveiro recolhível no fim; `content[bag][slot]` guarda o item de cada espaço |
| | 480 | `Layout` só escolhe a visão; o resto (assinatura, nova tentativa, barra, tamanho, `UpdateAll`) é o de antes; guarda `gridTop` |
| | 650-744 | atualização da visão por tipo: `ContentChanged`, `RelayoutByType`, `RelayoutLater` (`F:After` 0,1 s por janela), espera do cursor (`CURSOR_CHANGED`, registrado só enquanto espera) e do mouse sobre a grade (veja decisões) |
| | 905 | ícone `bytype` em `TOOL_ICONS` |
| | 926-987 | **compra do compartimento**: comentário novo, `CreateBuySlotButton` (botão do jogo por cima do nosso) e `UpdateBuySlot` |
| | 1476, 1534 | botão "visão" na barra (entre a barra de bolsas e Organizar) e `UpdateViewTip` (dica: visão atual e a outra; redesenhada sob o mouse e a cada layout) |
| | 1845, 1867 | `BAGS_CHANGED`: janela fechada com conteúdo mudado → velha (`MarkStale "layout"`); aberta → `RelayoutLater` |
| `Hub/Bags/Item.lua` | 117-149 | `Item:SetFreeCount(button, n)`: número de livres com `T.IconText` (16), só enquanto o espaço está vazio; limpo ao devolver o botão ao pool (`ReleaseLive`/`ReleaseCached`) |
| `Hub/Core.lua` | 59 | padrão `bags.byType = {inventory = true, bank = true}` |
| `Hub/Options.lua` | 49-50 | duas caixas `half` no topo de Aparência, `apply = BagsApply` |
| `Hub/Locale.lua` | 67, 719 | `BUY_SLOT_TIP` (en/pt) |
| `!ForeverUI.toc` | 147 | `Hub\Bags\Categories.lua` antes de `Container.lua` |
| `tools/make_tool_icons.py` | 185 | `sections()`: três linhas, etiqueta colorida + barra dourada → `Hub/Media/bytype.tga` (provisório) |
| `temp/prompts/icons/82-bags-bytype.md` (novo) | | prompt do definitivo (bandeja com 3 compartimentos), com a linha a acrescentar em `import_icon_sheets.py` |

## 2. Decisões e porquê

- **Compra:** como o caminho decidido. O nosso `ToolButton` fica como visual; por cima, `pcall(CreateFrame, "Button", nil, visual, "BankPanelPurchaseButtonScriptTemplate")`, `SetAttribute("overrideBankType", Enum.BankType.Character)`, `SetAllPoints`, nível +2. Nada nosso no `OnClick` dele. Só `HookScript` de `OnEnter`/`OnLeave`, que liga `fuiHover` + `UI.Refresh` do visual (o mecanismo de `Widgets/Base.lua`) e a dica `BuySlotOnEnter(visual)`. Ele só aparece com `tabCost <= GetMoney()`. Sem o modelo, o clique faz o de hoje (`BUY_SLOT_HOWTO` + `UseBlizzardBank`).
- **Depois da compra (conferido no código, nada a corrigir):** `BANK_TABS_CHANGED` (Container.lua:1931) → `bank:Refresh()`. A assinatura muda, porque `GetBankBags` traz a aba nova e `IsBagBarShown` passa a ser verdadeiro (`HasEmptyBankSlot`: `live` da aba nova é nil). Daí `Layout` mostra a barra com o espaço vazio. Ao soltar a bolsa, `BAG_UPDATE`/`PLAYERBANKSLOTS_CHANGED` (Data.lua:728 e 736) leem a aba com o tamanho novo, e a assinatura muda de novo.
- **Mudança de conteúdo = o itemID de cada espaço** (0 vazio), não a string "categoria + livres". A categoria sai do item (a qualidade e as informações de missão `isQuestItem`/`questID` não mudam para o mesmo item), então comparar o item basta. A conta é só nos espaços mudados, sem montar string. Uma pilha que cresce não refaz nada.
- **Missão antes de Lixo:** um item de missão cinzento vai para Missão (venda por engano custaria a missão). O lixo é só a qualidade Pobre. As marcas Alt+clique de lixo não entram, para a classificação continuar pura.
- **Livres:** o espaço é o primeiro vazio de cada tipo na ordem do jogo (bolsa 0 primeiro, espaço crescente: onde o item cai). Fica sempre na cor do tipo, mesmo com `colorBags` desligado, porque a cor é o que o identifica. Os outros vazios ficam com botão escondido. Por isso o rodapé, a busca, as recargas e o `byBag` continuam iguais. O título "Livres (N)" mostra a soma.
- **Títulos em `Heading` (13 px)** cabem nos 16 de `GROUP_LABEL`, centrados na faixa. **A receita vale também na visão por bolsa:** os títulos dos tipos de bolsa ganham "(N)" (itens nessas bolsas, atualizado a cada mudança) e o filete. É a única mudança visível na visão por bolsa, como pedido ("uma receita só para os três").
- **Acrescentei (fora do caminho, pequeno):** a visão por tipo não se refaz enquanto o mouse está sobre a grade. O motivo: vender, usar ou depositar com clique direito, item após item, faria o próximo item andar para baixo do mouse e o clique pegaria outro. O teste é feito a cada 0,2 s, por um quadro que só existe enquanto segura (`IsMouseOverGrid`, sem a barra de ferramentas: Organizar continua refazendo na hora). É a mesma ideia do "Keep Layout While Taking Items Out" do EllesmereUI (`EUI_Bags_Hold.lua`). É fácil de tirar: o ramo `IsMouseOverGrid` em `RelayoutByType`.
- **Fechada:** o inventário fica velho e é refeito pela preparação que já existe (quadro ocioso, fora de combate). O banco é refeito ao abrir (`signature = nil`). Custo aceito: na visão por tipo, cada saque com a bolsa fechada pede um layout inteiro em segundo plano. Antes era só um `UpdateBag`.

## 3. Ficou de fora / dúvidas

- Sem dica própria no espaço "Livres" (mostra a do espaço vazio do jogo). `focusBag` sobre uma bolsa escurece o "Livres" de outra bolsa do mesmo tipo.
- Itens que chegam a um espaço vazio escondido (raro: o primeiro vazio já está à mostra) só aparecem no próximo layout (0,1 s, ou quando o mouse sai da grade).
- `import_icon_sheets.py` não foi tocado (fora da lista). O prompt diz a linha a acrescentar depois de gerar.
- A causa da falha antiga (comprar pela janela do jogo aberta por nós) não está confirmada. Veja BAG-02 abaixo.

## 4. Roteiro de teste (a rodada inteira pede **reiniciar o jogo**: arquivo novo no TOC e `.tga` novo)

| ID | Onde | O que conferir | |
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

## 5. Verificações

- `tools\bin\luacheck.exe . -q`: **0 warnings / 0 errors in 270 files**.
- `python -I tools/check_strings.py`: **1522 keys, 0 defined twice**.
- APIs novas: `C_Container.GetContainerItemQuestInfo`, `GetCursorInfo`, `CURSOR_CHANGED`, `Enum.ItemClass`, `Enum.ItemQuality` e `GameTooltip:IsOwned` já estavam no `.luacheckrc` (ou chegam por `C_*`/`Enum`) e foram conferidas na documentação do cliente. Nada novo em `read_globals`.
- Revisão do diff: sem nil conhecido. O nosso botão não tem nada protegido; o botão do jogo não é protegido (aparece e some em combate sem erro), e no clique dele não roda código nosso. O layout em combate já acontecia antes (os botões das bolsas não são protegidos). A visão por bolsa mantém o laço igual.

---

# Revisão da área (Hub/Bags/*, Hub/BagExtras.lua, Hub/ItemSlots.lua, como estavam no HEAD) × EllesmereUIBags

## Resumo

A área está madura. Uma fonte de dados só (`Data.live`, lida uma vez por mudança), janelas que não trabalham fechadas (o inventário é preparado em quadros ociosos), botões reciclados e cuidado com taint (botões do jogo só como estado, `hooksecurefunc`, Enter por botão seguro). O maior risco era a compra do compartimento (resolvida acima). Fica a suspeita de taint ao abrir a janela do banco do jogo pelo nosso código (BAG-02). Os pontos fracos são visuais (ícones do jogo na barra de bolsas, tamanhos e sons fora dos tokens) e reuso (tabela de acentos própria na busca).

## Achados

| ID | Grav. | Tipo | Onde (HEAD) | Problema (verificado) | Correção | Aplicar já? | Testar no jogo |
|---|---|---|---|---|---|---|---|
| BAG-01 | bug | bug | `Hub/Bags/Container.lua:520-538` | O rodapé conta livres e total só nos botões dispostos (`self.byBag`). Uma bolsa escondida na barra some da conta: aparece "Bolsas cheias!" com espaço nela, e o saque ainda cai lá | Contar por `Data.live`/snapshot de todas as bolsas da janela (fora o chaveiro), não pelos botões | sim | Esconder uma bolsa com espaço e encher as outras: o rodapé não pode dizer "cheias" |
| BAG-02 | alta | bug (PLAUSÍVEL) | `Hub/Bags/Blizzard.lua:121-130` | `UseBlizzardBank` chama `BankFrame:Show()` do código do addon quando o jogo fechou a janela dele: o `OnShow` do banco roda contaminado, e as ações restritas da janela do jogo (comprar aba) podem falhar. É candidata à causa da falha antiga; o botão "Janela do jogo" continua por esse caminho | Não chamar `Show` do nosso código: se a janela do jogo estiver fechada, avisar para falar com o banqueiro de novo, ou só reparentar quando ela já estiver aberta | não (precisa teste) | Com a janela do jogo fechada pelo gerenciador, "Janela do jogo" e comprar por lá |
| BAG-03 | média | arquitetura | `Hub/Bags/Container.lua:961-979` | "Apagar personagem" no menu do retrato apaga o snapshot num clique, sem confirmação | `UI.Confirm{danger = true}` antes de `Data:DeleteCharacter` | sim | Menu do retrato > apagar: pergunta antes |
| BAG-04 | média | desempenho | `Hub/Bags/Container.lua:1529-1531` | Cada `QUESTS` (`UNIT_QUEST_LOG_CHANGED`: cada abate de missão) cria uma closure e redesenha **todos** os espaços das janelas abertas (`UpdateAll`) | Função fixa em `Defer`; redesenhar só os espaços com item de missão (guardar os bags/slots com `questInfo` no `UpdateLive`) | sim | Missão de abate com a bolsa aberta: sem engasgo |
| BAG-05 | média | desempenho | `Hub/Bags/Container.lua:564-576`, `Hub/Bags/Merchant.lua:95-116` | No vendedor, todo `UpdateFooter` (cada `BAGS_CHANGED`, `MONEY`) chama `GetJunk(true)`: percorre as bolsas, cria `{bag, slot}` por lixo e chama `GetItemInfo` em cada | Um `GetJunkSummary(fromLive)` que só conta e soma, sem tabelas; ou guardar o resultado até o próximo `BAGS_CHANGED` | sim | Vender no vendedor com a bolsa aberta |
| BAG-06 | média | reuso | `Hub/Bags/Search.lua:28-45` | Tabela de acentos e `Normalize` próprios; `ARQUITETURA.md` manda `F.Fold` (`Core/Core.lua:69`) | `Search.Normalize = F.Fold` (o `lower` já está nele); apagar a tabela | sim | Buscar "pocao" acha "Poção" |
| BAG-07 | média | visual | `Hub/Bags/Container.lua:1018-1036` | A barra de bolsas usa a arte do jogo para a mochila (`Button-Backpack-Up`), o chaveiro (`KeyRing-Bag-Icon`) e o espaço vazio (`UI-PaperDoll-Slot-Bag`), mas existem as pintadas `Media/Bags/bag_backpack`, `bag_keyring` e `bag_bank` | `BagIcon`: `F.media .. "Media\\Bags\\bag_backpack"` (banco: `bag_bank`, chaveiro: `bag_keyring`), sem recorte de borda | sim | Barra de bolsas do inventário e do banco |
| BAG-08 | baixa | visual | `Hub/Bags/Item.lua:142-152, 214` | Marcas do item com arte da interface do jogo: brilho e moldura de missão (`UI-ActionButton-Border`, `WhiteIconFrame`). O ícone de desencantar é de magia (permitido) | Moldura e brilho pelo tema (`Skin.Glow`/`Skin.Sliced "rim"` pintados de `title`) | não (mexe no visual das marcas) | Item de missão nas bolsas |
| BAG-09 | baixa | visual | `Hub/Bags/Container.lua:213, 1272, 1276, 1374` | Sons por `PlaySound(SOUNDKIT...)` fora de `T.Play` (chaveiro, abrir/fechar, organizar). Abrir e fechar a mochila são de propósito (comentário) | Chaveiro: `T.Play("checkOn"/"checkOff")`; os da mochila ficam (documentar como exceção) | sim (o do chaveiro) | Recolher o chaveiro |
| BAG-10 | baixa | visual | `Hub/Bags/Container.lua:35-43, 1149-1154, 1246, 761` | Tamanhos literais: `BAG_SIZE 28`, `FOOTER_ROW 30`, `FOOTER_TOOL 22`, seletor 26/20, dinheiro 120×20, moeda 18/14 | `T.size.controlSmall` (20) para os botões do rodapé, `T.size.titleBar` (30) para a linha, `T.size.icon` nos ícones; o resto com nome e comentário | não (muda medidas) | Rodapé e barra |
| BAG-11 | baixa | visual | `Hub/ItemSlots.lua:62` | `SetTextColor(1, 1, 1)` literal | `T.RGBA("text")` | sim | Nível dos itens na janela do personagem |
| BAG-12 | baixa | reuso | `Hub/Bags/Item.lua:38-46` (e `Hub/BagExtras.lua:165`) | Fonte própria `ForeverUIFontItemOverlay` (`CreateFont`) para os números sobre ícones; o tema já tem `T.IconText` | `T.IconText(fontString, 12)` nas marcas e no contador do botão de abrir caixas | sim | Nível do item, "BoE", contador de caixas |
| BAG-13 | baixa | bug (PLAUSÍVEL) | `Hub/Bags/Data.lua:747-754` | `ITEM_LOCK_CHANGED` troca `live[slot]` sem atualizar `Data.ids` nem o snapshot: se a trava chega junto com a troca do item, a contagem por item (`HasItem`, `UpdateItems`) fica velha até o próximo `BAG_UPDATE` | Só atualizar `isLocked` no `info` existente (`live[slot].isLocked = ...`), sem trocar a tabela | sim | Trocar itens de lugar e conferir a dica de contagem |
| BAG-14 | baixa | bug (PLAUSÍVEL) | `Hub/Bags/Container.lua:1413-1433`, `Hub/Bags/Merchant.lua:132-154` | `DepositReagents` e `SellJunk` seguem por `C_Timer` sem olhar combate: um `UseContainerItem` em lote dentro de combate pode ser bloqueado | Parar (ou adiar com `F:RunOutOfCombat`) quando `InCombatLockdown()` | sim | Depositar reagentes e entrar em combate no meio |

## Consistência visual

- **Janela de bolsas/banco:** título, medalhão e fechar são do `UI.Window`, ok. A barra de bolsas usa arte do jogo (BAG-07). O rodapé usa botões de 22 px fora de `T.size` (BAG-10). Os sons de abrir, fechar e organizar ficam fora de `T.Play` (BAG-09).
- **Títulos de grupo:** antes, `Small` sem filete e o chaveiro diferente dos outros. Agora há uma receita só (`DecorateTitle`).
- **Marcas dos itens:** a moldura e o brilho de missão usam arte do jogo (BAG-08), e a fonte das marcas não é do tema (BAG-12).
- **Botão de abrir caixas (`BagExtras.lua:154`):** um `UI.IconButton` com `color = "text"` sobre o ícone do item. Ok (ícone de item), mas o contador usa a fonte própria (BAG-12).
- **Janela do personagem (`ItemSlots.lua`):** cor literal (BAG-11); o resto vem do tema (`IconText`, `IconTag`).

## Ideias do EllesmereUI (só ideias; nada copiado)

1. **Ações rápidas nas bolsas** (`EllesmereUIBags_QuickActions.lua`, cabeçalho e o botão seguro): um modo realça os itens em que uma magia conhecida funciona (desencantar, prospectar, abrir fechadura) e um clique lança. Valor alto para encantadores: a marca de desencantar já existe. Esforço médio. Nós faríamos um `SecureActionButtonTemplate` nosso (`type=spell`, `target-bag`/`target-slot`) posto sobre o espaço sob o mouse, fora de combate, escondido no `PLAYER_REGEN_DISABLED`.
2. **Seção "Recentes"** (`EUI_Bags_Refresh.lua`, `ShowRecentClearButton` e o grupo `isRecent`): os itens novos numa seção no topo da visão por tipo, com "Limpar". Valor: achar o que acabou de saquear. Esforço baixo: uma chave `recent` antes de `gear` em `Categories.order` (por `C_NewItems.IsNewItem` no layout) e um `UI.Link` no título.
3. **Fixar ou atribuir um item a uma categoria** (`EUI_Bags_Select.lua`, modos Pin e Assign): o jogador escolhe a seção de um item (ex.: a pedra de regresso no topo). Valor médio. Esforço médio: `bags.categoryOf[itemID]` como parâmetro de `Classify` (continua pura) e uma entrada no menu do item.
4. **Itens protegidos também contra destruir** (`EllesmereUIBags_Protect.lua`, `DELETE_ITEM_CONFIRM`): o nosso cadeado (`ns.ItemLock`) já impede vender; poderia impedir destruir (limpar o cursor e avisar no chat). Valor: evita perda. Esforço baixo.
5. **Visão compacta** (`EllesmereUIBags_Compact.lua`): as seções pequenas lado a lado em faixas, cada uma com o seu título. Isso poupa altura quando há muitas seções curtas. Valor médio (a visão por tipo pode ficar alta com 9 seções). Esforço médio a alto: um terceiro ramo de `Layout` com a mesma receita de título.

(Já aplicada nesta rodada: "Keep Layout While Taking Items Out", `EUI_Bags_Hold.lua`, como a espera do mouse sobre a grade.)
