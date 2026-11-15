# Revisão de Código — ForeverUI

**Data:** 2026-11-15

**Escopo revisado:**
- **Linha a linha, nunca revisadas antes:**
  - o núcleo: `Core/`, `Theme/`, `Widgets/`, `Settings/`, `Launcher/`, `Layout/`, `Bindings.xml`;
  - todas as skins em `Blizzard/` (30 arquivos, cerca de 14 mil linhas);
  - `UnitFrames/` e `Groups/`.
- **Hub e Map:** já tiveram revisões completas (`docs/hub/code-review-2026-11-14.md`, `docs/map/code-review-2026-11-13.md`). Desta vez foram revisados linha a linha só no que mudou desde a fusão no ForeverUI (`a84aa15..HEAD` e `ec74a62..HEAD`), mais uma varredura de desempenho em todo o código não-dados e a conferência dos itens que estavam em aberto.
- **Fora do escopo:** os dados estáticos (`Map/Data/*`) e as ferramentas em Python (`tools/`).
- **Como:** seis revisores em paralelo, um por fatia. Os achados de maior gravidade foram conferidos à mão no código do addon e no código extraído do jogo (Camelot 1.60.1.70938).
- **Nada foi testado no jogo.** Os itens marcados "a verificar" dependem de comportamento do cliente que o código-fonte não mostra.

**Stack:** Lua 5.1 (API de addons do WoW, cliente Forever/Camelot, Interface 16001), XML de bindings, luacheck. O luacheck dá 0 avisos no addon inteiro.

## Andamento

| Achado | Situação | Commit |
|---|---|---|
| A-01 | Corrigido: domínios `skins` e `unitframes`; perfis antigos com `core.*` continuam aplicando; um id repetido gera erro na janela de erros | `e8d845c` |
| A-02 | Corrigido: `Kit.SearchBox` (com `HookScript`) no lugar das cinco cópias; a caixa do chat da guilda segue os próprios scripts | `aeaa572` |
| A-03 | Corrigido: cor de reação em cache por placa, relida em unidade nova, `UNIT_FACTION`, `UNIT_FLAGS` e ameaça | `52ffac9` |
| A-04 | Corrigido: `Bags:ShowDetached`; o próximo B ou o botão da mochila fecha a janela "aberta por fora", e `CloseAllBags()` também | `c5ff243` |
| M-03 | Corrigido: o acesso é checado antes da comparação com `nil` (`F.Readable`, Groups); `ns.Readable = F.Readable` | `94c9d24` |
| M-04 | Corrigido: `F:After` guarda o próximo vencimento e reconfere cada chave antes de rodar | `94c9d24` |
| M-14 | Corrigido: `Core/Errors.lua` captura desde logo após o Core; o `Grabber` assume e guarda esses erros com pilha e variáveis locais | `7eadadc` |
| M-16 | Corrigido: `questStyle = "icon"` nos padrões; o remendo saiu | `a436895` |
| M-02 | Corrigido: a migração não copia por cima de dados que o ForeverUI já tem; o login e o `/foui migrate` avisam | `aa0534e` |
| M-11 | Corrigido: sem gravação da CVar `expandBagBar`; o caminho de alpha antigo do chaveiro saiu; cabeçalho atualizado | `15a46e7` |
| M-09 | Corrigido: texto de duração próprio, escrito só quando o número ou a cor mudam; o do jogo volta para os exemplos do Modo de Edição e para tempo secreto | `2c0c69b` |
| M-10 | Corrigido: as barras seguem `Show`/`Hide` de cada barra e da faixa de descanso, mais `UPDATE_EXHAUSTION` e `PLAYER_UPDATE_RESTING`; o gradiente só é repintado quando a cor muda; checagem de segurança a cada 3 s | `7f89b20` |
| M-05 | Corrigido: fusão e empurrão por grade de células do tamanho de um pin (só as 9 vizinhas); validado por simulação, sem perda de itens nem pares do mesmo tipo a menos de um pin | `c37cdfc` |
| M-06 | Em parte: a tentativa de apontar os dados de missão para o mesmo mapa vai até 2 vezes em 15 s e depois descansa (`a09606c`). O redesenho a cada frame do zoom fica, por decisão (`fc1e6d0` tirou o limite para as áreas acompanharem o deslize; o desenho é nativo). O hover no registro de missões também fica, porque as chamadas se juntam numa por frame | `a09606c` |
| M-19 | Corrigido: `Blizzard\Window.lua` logo depois de `Blizzard\Core.lua` | `421a0e9` |
| M-20 | Corrigido. Os helpers que entraram:<br>• `Kit.Slice`, `Kit.Hold`, `Kit.FadePool` e `Kit.PointChevron` (`421a0e9`)<br>• `Kit.ButtonBox`, `Kit.PanelButton` e `Kit.PageButton` (`776b4ae`)<br>• `Kit.SearchBox` (`aeaa572`)<br>• `F.Readable` (`8678d60`)<br>• `F.CastBarLook` (`6575ac4`)<br>• `Kit.LargeSideTab` (`6db1c22`)<br>• `Kit.MedallionIcon` (`af7b585`)<br>• `T.SharpText` (`51252b5`)<br>• `Kit.GradientFill` (`1f7e826`)<br>Ficaram de fora, por decisão:<br>• A montagem dos medalhões: cinco geometrias diferentes, sem ganho em forçar uma só.<br>• O "trilho + recorte" das barras: cada barra tem camadas e folgas próprias. | vários |
| M-21 | Corrigido:<br>• Cores de lançamento (`T.castColor`) e de reação (`T.reaction`) no tema (`2e54bf8`).<br>• Números sobre ícones na receita do tema, `T.IconText` (`612df4a`); a contagem das auras dos quadros de unidade mantém a escala própria para ícones pequenos.<br>• Um estilo de barra só, o arredondado, por decisão do usuário: `Kit.RoundFill`, o nosso preenchimento sobre o do jogo com o deste em alpha 0, seguido por âncoras, sem ler valores.<br>• Barras que passaram a usá-lo: lançamento e golpe do jogador, vida e lançamento das placas, janela de personagem (`e2d2908`); grupo e raide (`bcede22`); quadros de unidade (`9b9fd30`); `UI.ProgressBar` (`c334b7d`).<br>• O trilho virou o token `track`. As faíscas ficaram finas e ciano. Cor secreta ou lançamento empoderado mostram o preenchimento do jogo | vários |
| M-22 | Corrigido: uma fila de combate só (`F:RunOutOfCombat` conta o combate a partir de `PLAYER_REGEN_DISABLED`); `UF.Protected`, `Kit.OutOfCombat` e as filas da guilda passam por ela | `f9cc087` |
| M-23 | Corrigido:<br>• Saíram os invólucros mortos do Groups (`595e954`).<br>• Saíram a medição morta das abas (`MeasureTabs`, `MeasureColumn`, `Kit.SideTabHeight`) e os dois frames de espera pela aba do Groups, que agora avisa quando é criada (`6db1c22`).<br>• Saíram o "Pegar tudo" do correio, `frame.dirty`, `Disenchant.disabled`, chaves sem uso e os `pcall` em volta de `RegisterEvent` (`500a0ae`, `523a553`, `2e7d0e2`).<br>• Os temporizadores do Launcher viraram `Launcher:AfterLogin`, chamado pelo `Core/Finish.lua` (`a4de5b4`).<br>Ficam, por decisão: os atrasos do minimapa, que esperam coisas sem evento (botões de outros addons, a lista de rastreamento do jogo), e a checagem do OpenMap, que é compatibilidade e não código morto. | vários |
| M-12 | Corrigido: só `CURSOR_CHANGED` (tipos `Item`, `Merchant` e `GuildBank`, como o jogo), listas de regiões resolvidas uma vez, reencadeamento dos espaços depois de um layout feito com eles escondidos, e a dica usa as contagens do último evento e lê itens novos no máximo 1 vez por segundo | `15a46e7` |
| M-08 | Corrigido: o rastreamento do jogo volta na hora ao desligar mestres de voo ou pins do minimapa, e é devolvido ao sair do jogo e reaplicado no login | `8a7ab1e` |
| M-28 | Corrigido: o menu de filtro do mapa passa pelo registro (`S:FindRow`, `S:Set`), com o `apply` de cada opção | `8a7ab1e` |
| M-15 | Corrigido: busca alheia vira aviso para buscar de novo; linha reciclada sem tipo de exibição esconde a arte velha; as funções do jogo só recebem valores que podem testar | `7b75e32` |
| M-13 | Corrigido: `Kit.Safe` em 41 ganchos quentes; os `pcall` que escondiam bugs nossos viraram `F.Call`. Ficam os `pcall` que protegem APIs que podem falhar de forma legítima (placa restrita, índice de rastreamento, fonte ausente) | `523a553` |
| M-07 | Corrigido: nenhum script trocado no `Minimap` (um quadro nosso pega a roda e, só no zoom extra, os cliques); os campos sobre quadros do jogo e de outros addons foram para `ns.Own` (tabela fraca) | `78d640b` |
| M-01 | Corrigido: as janelas voltam à lista do Esc no frame seguinte | `a4de5b4` |
| M-25 | Corrigido: `SetChecked` silencioso no núcleo; os dois remendos saíram | `a4de5b4` |
| M-29 | Corrigido: `S:CleanValues` guarda só opções conhecidas com valor válido e informa quantas foram ignoradas | `a4de5b4` |
| M-18 | Corrigido: cada layout de uma página com linhas que se escondem é guardado e reaproveitado | `a4de5b4` |
| M-26 | Corrigido: `UI.Window` com `SetDontSavePosition`; a dica do Groups e do minimapa é a compartilhada; `SafeCall` do Hub e `S.Run` do minimapa usam `F.Call`. Fica: o `Tooltip` do Launcher, que monta linhas de estado e não é cópia | `a4de5b4`, `2e7d0e2` |
| M-24 | Corrigido: o custo sobe para o meio da esquerda quando o botão mostra o nome da macro | `be9eb7c` |
| M-27 | Corrigido: a borda das auras da placa vem da lista em que o item está, pintada depois do `RefreshList`; tipo secreto pela curva de cor, com a unidade da placa | `be9eb7c` |
| M-30 | Corrigido: o eco do nosso próprio `SetCursor` (até ~3 frames) é ignorado | `be9eb7c` |
| M-17 | Em parte:<br>• O farol relê só as criaturas marcadas quando muda apenas uma contagem.<br>• A busca e o foco redesenham só o destaque.<br>• O rodapé conta o lixo pelos dados mantidos; a venda continua perguntando ao jogo.<br>• A barra do HUD reconhece bolsas de profissão pelo nome (`500a0ae`).<br>Ficam, por decisão:<br>• A sugestão de montar a assinatura do farol só com criaturas estava errada: o progresso de saque também aparece na marca.<br>• A leitura de dica do `BagExtras`: só lê itens que dão saque, e um cache ficaria velho ao destrancar caixas.<br>• O `ItemsIn` da BagBar: uma leitura por evento, e usar dados mantidos poderia perder o pulo do saque por um frame de atraso. | `500a0ae` |
| B-01 | Corrigido:<br>• Clique da lista criado uma vez.<br>• Bordas das auras pintadas uma vez.<br>• Faísca das barras de duração só muda com o estado.<br>• Linhas das coleções pintadas uma vez por inicialização.<br>• Combo só para ladino e druida.<br>• Um refresh do log de sussurros.<br>• Cache por nome para objetos sem GUID.<br>• Strings de depuração só com a depuração ligada.<br>• Unidades do grupo montadas uma vez. | vários |
| B-02 | Corrigido:<br>• Ajuda do `/foui mem`, cabeçalho dos atalhos, tabela fraca das dicas.<br>• Alpha do ícone trocado é devolvido.<br>• `mapFade` restaurado; área em foco abaixo da borda.<br>• Ouvintes aninhados desligados; aviso de reload ao mudar a interface de controle.<br>• Seção de classes do tamanho certo; `questObjects` limitado; dica de organizar só onde o cliente organiza.<br>Não procede: o equipamento consertado não fica marcado, porque a checagem lê a dica do link, que não tem durabilidade. | vários |
| B-03 | Corrigido: cabeçalhos e comentários desatualizados de skins, Hub e Map | vários |

Nenhuma das correções foi testada no jogo.

Ainda em aberto, por tamanho ou risco (sem impacto no uso):
• Passar `Map/Data/QuestGivers.lua` para um addon carregado sob demanda.
• O título longo de missão no rastreador (aberto desde a revisão do Hub de 11-14).
• Unificar as fábricas de pins do mapa e do minimapa, as marcas de grupo e a conversão de ponto do mapa para o mundo. O desvio de comportamento entre os pins, que era o problema real, já foi corrigido em `2e7d0e2`.

## Resumo executivo

O código está saudável no que mais importa num addon que reveste a interface do jogo. **Nenhum achado crítico.** As regras do projeto são seguidas com disciplina quase total:
- **Taint:** só ganchos nas janelas do jogo, com estado em tabelas fracas.
- **Combate:** geometria mexida só fora de combate.
- **Valores secretos:** checados antes de qualquer conta ou comparação.

Não há `SetScript` em quadros protegidos, nem mudança de geometria em combate nas barras de ação ou nas placas de nome. As duas exceções à regra de taint estão no minimapa (M-07) e não bloqueiam nada hoje.

Os problemas reais são de três tipos:
1. **Bugs pontuais de comportamento.**
   - Duas opções "auras" com a mesma chave somem dos perfis.
   - Ganchos em funções globais que o XML já ligou nunca disparam, então as cores de foco ficam paradas.
   - A barra de bolsas abre a janela fora de sincronia com a tecla B.
2. **Custo de desempenho em caminhos quentes:**
   - placas de nome a cada tique de vida;
   - espalhamento de pins n² a cada frame de zoom;
   - durações de aura escritas duas vezes por frame;
   - barras de status consultadas por polling.
3. **Duplicação em larga escala nas skins.** O mesmo campo de busca, botão de painel, medalhão, aba lateral, caixa nine-slice e barra foram copiados em 5 a 7 arquivos cada. As cópias já divergiram, e é por isso que barras, números e botões têm aparências diferentes de módulo para módulo. A causa raiz é estrutural: `Blizzard/Window.lua` (o Kit) carrega depois de 12 das skins que precisariam dele.

**Recomendação de topo:**
1. Corrigir os quatro achados altos (são pequenos).
2. Mover o Kit para o início do bloco `Blizzard\` no `.toc`.
3. Criar no Kit os helpers que faltam (`SearchBox`, `PanelButton`, `Hold`, `ButtonBox`, `BarBox`, `CastBarLook`) e apagar as cópias.

Isso remove a maior parte dos achados médios de uma vez e padroniza o visual.

## Panorama por severidade

| Severidade | Quantidade |
|------------|-----------|
| 🔴 Crítico | 0 |
| 🟠 Alto    | 4 |
| 🟡 Médio   | 30 |
| 🟢 Baixo   | 3 grupos (cerca de 30 itens pequenos) |

## Achados

### 🟠 [A-01] Duas opções "auras" com a mesma chave: uma some dos perfis, da exportação e do "Restaurar tudo"

- **Local:**
  - `Settings/Registry.lua:293`
  - `Blizzard/Core.lua:118` e `:178`
  - `UnitFrames/Settings.lua:33` e `:56`
- **Categoria:** Bug
- **Problema:** a skin das auras e os quadros de unidade declaram suas páginas com `domain = "core"` e as duas têm a opção `"auras"`, mas gravam em tabelas diferentes (`F.saved.skins` e `F.saved.unitframes`). `AllValueRows` monta o id `core:auras` para as duas e guarda só a primeira que `pairs(self.pages)` encontrar:
  ```lua
  local id = self:Domain(row) .. ":" .. row.path
  if not seen[id] then
  ```
- **Impacto:**
  - Uma das duas nunca entra em perfis nem na exportação, e o "Restaurar tudo" (`Settings/Profiles.lua:183`) não a restaura.
  - Pior: como a ordem de `pairs` não é fixa, um perfil salvo pode aplicar o valor de uma opção na outra quando páginas forem adicionadas ou removidas.
- **Correção sugerida:**
  - Dar domínio próprio a cada página: `domain = "skins"` e `domain = "unitframes"`. Para não perder perfis já salvos, migrar `core.auras`.
  - Acrescentar em `AllValueRows` um aviso para ids repetidos com tabelas diferentes:
    ```lua
    local prev = seen[id]
    if prev and S:RowDB(prev) ~= S:RowDB(row) then
        geterrorhandler()("ForeverUI: option id " .. id .. " declared twice")
    end
    ```

### 🟠 [A-02] Ganchos em funções globais que o XML já ligou não disparam: as cores de foco ficam paradas

- **Local:**
  - `Blizzard/Guild.lua:426-430`. Confirmado: o XML do jogo liga a função direto em `Blizzard_Communities/CommunitiesChatFrame.xml:87-88`, com `<OnEditFocusGained function="CommunitiesChatEditBox_OnFocusGained"/>`.
  - O mesmo padrão nos ganchos globais `SearchBoxTemplate_*`:
    - `Blizzard/SpellBook.lua:648-651`
    - `Blizzard/Talents.lua`
    - `Blizzard/Professions.lua:641-646`
    - `Blizzard/Collections.lua:234-240`
    - `Blizzard/Legacy.lua:562-565`
- **Categoria:** Bug
- **Problema:** `function="X"` no XML guarda a *função*, não o nome. Um `hooksecurefunc("X", ...)` instalado depois troca só a global, e o script do quadro continua chamando a original.
  - **Guilda:** nada mais chama `CommunitiesChatEditBox_OnFocusGained`.
  - **Caixas de busca:** só são alcançadas quando algum código do jogo chama a global pelo nome. Isso acontece em alguns `OnTextChanged` (mascotes, montarias, brinquedos, profissões), mas nunca no foco.
  - **A verificar:** o XML do `SearchBoxTemplate` não está no código extraído.
- **Impacto:**
  - A borda da caixa do chat da guilda nunca fica ciano no foco.
  - As caixas de busca não mudam de cor ao ganhar ou perder o foco.
  - **Erro latente:** `SpellBook.lua:314-322` (`PaintSearch`) indexa `part.fill` sem checar o tipo. Ela usa a tabela `Kit.parts` compartilhada, onde `GroupFinder.lua:445` guarda uma *textura* para `WhoFrameEditBox` (um `SearchBoxTemplate`). Se esse caminho for alcançado, cada tecla gera um erro.
- **Correção sugerida:** usar `HookScript` na própria caixa, como `Blizzard/WorldMap.lua:644-646` já faz. Concentrar isso num helper só (ver M-20):
  ```lua
  function Kit.SearchBox(box, paint)
      box:HookScript("OnEditFocusGained", paint)
      box:HookScript("OnEditFocusLost", paint)
      box:HookScript("OnTextChanged", paint)
  end
  ```
  Remover os cinco conjuntos de ganchos globais. Até lá, pôr a guarda `type(part) == "table" and part.glyph` em `SpellBook.lua:316`.

### 🟠 [A-03] Placas de nome: a cor de reação é recalculada a cada tique de vida e briga com a do jogo

- **Local:**
  - `Blizzard/Nameplates.lua:628-633`: `hooksecurefunc("CompactUnitFrame_UpdateHealthColor", RecolorHealth)` e `UpdateName`.
  - `RecolorHealth` em `:412-426`, `RecolorName` em `:429-439`, `ReactionColor` em `:232-245`.
- **Categoria:** Performance
- **Problema:**
  - `CompactUnitFrame_UpdateHealth` chama `UpdateName` *e* `UpdateHealthColor` a cada mudança de vida (`CompactUnitFrame.lua:724-737`).
  - Nos dois ganchos, `ReactionColor` faz de 5 a 6 chamadas à API de unidade (`UnitIsPlayer`, `UnitIsDead`, `UnitTreatAsPlayerForDisplay`, `UnitIsTapDenied`, `UnitReaction`, e `UnitThreatSituation` para os neutros).
  - O jogo compara `GetStatusBarColor()` com a cor dele (`:697-699`). Como a nossa é outra, ele repinta, e o nosso gancho repinta de novo: duas `SetStatusBarColor` por tique.
- **Impacto:** cerca de 12 chamadas de API e 2 repinturas por tique por placa. Num pull com 20 a 40 placas, isso aparece no tempo de frame justamente em combate.
- **Correção sugerida:**
  - Calcular a cor uma vez por unidade em `refs.color`: ao vestir a placa e em `UNIT_FACTION`, `UNIT_FLAGS` e `UNIT_THREAT_LIST_UPDATE`.
  - Nos ganchos, só reaplicar quando a cor atual for diferente (e legível):
    ```lua
    local c = refs.color
    if c then
        local r, g, b = hb:GetStatusBarColor()
        if not F.IsSecret(r) and (r ~= c[1] or g ~= c[2] or b ~= c[3]) then
            hb:SetStatusBarColor(c[1], c[2], c[3])
        end
    end
    ```

### 🟠 [A-04] A barra de bolsas abre a janela de bolsas fora de sincronia com o jogo (tecla B, comerciante, correio)

- **Local:**
  - `Blizzard/BagBar.lua:553`: o clique direito para organizar.
  - `Blizzard/BagBar.lua:459`: o chaveiro.
  - `Hub/Bags/Blizzard.lua:51-62` (`Sync`).
- **Categoria:** Bug
- **Problema:**
  - O clique do jogo fecha as bolsas dele, e a BagBar reabre só a nossa (`Bags:Show("inventory")`).
  - `Sync` só copia o estado aberto das `ContainerFrame` do jogo, que agora estão fechadas.
  - Na próxima tecla B, o jogo abre as dele, `Sync` vê a nossa já aberta e não faz nada. É preciso apertar B de novo para fechar.
  - `CloseAllBags` (ao fechar comerciante ou correio) também não fecha a nossa, porque nenhuma do jogo está aberta.
- **Impacto:** uso comum (organizar, chaveiro). A janela "gruda" aberta e a tecla B parece falhar.
- **Correção sugerida:**
  - Marcar no Hub a janela como "aberta por fora", por exemplo com `Bags:ShowDetached()`.
  - Fechar essa janela no próximo `ToggleAllBags`/`CloseAllBags` com um `hooksecurefunc` nas globais (elas são chamadas pelo nome).
  - Ou, mais simples: em vez de abrir a nossa direto, chamar `OpenAllBags()`, para que o estado do jogo e o nosso andem juntos.

---

### 🟡 [M-01] Esc num diálogo de confirmação também fecha a janela de opções atrás dele (a verificar)

- **Local:** `Widgets/Dialog.lua:90-91`
- **Categoria:** Bug
- **Problema:**
  - O Esc percorre `UISpecialFrames` com `pairs` e esconde cada quadro.
  - Ao esconder o diálogo, o `OnHide` devolve as janelas "suspensas" para `UISpecialFrames` *durante* esse laço.
  - Inserir chaves durante um `pairs` tem comportamento indefinido em Lua. Na prática o laço tende a alcançar as novas entradas e escondê-las também.
- **Impacto:** quebra o propósito documentado ("Esc fecha só o diálogo"). Por exemplo, o Esc no "Restaurar seção" fecha também as opções.
- **Correção sugerida:** devolver as janelas no frame seguinte:
  ```lua
  overlay:SetScript("OnHide", function(self)
      F:NextFrame("dialog-escape", function()
          if overlay:IsShown() then return end
          for _, name in ipairs(stepped) do tinsert(UISpecialFrames, name) end
          wipe(stepped)
      end)
      if self.opts then self:Finish(false) end
  end)
  ```

### 🟡 [M-02] A migração pode sobrescrever dados atuais se a pasta de um addon antigo voltar

- **Local:** `Core/Data.lua:60-92`
- **Categoria:** Confiabilidade / perda de dados
- **Problema:** quando a ponte antiga está ausente (`reason == "MISSING"`), nada é carimbado, e a migração fica pendente para sempre. Se a pasta voltar depois (reinstalação ou backup), o próximo login faz `db[source.key] = DeepCopy(old)` sem olhar se o ForeverUI já tem dados daquela parte. O mesmo vale para os dados por personagem.
- **Impacto:** semanas de configuração do Hub, Map ou Groups trocadas por dados velhos, sem aviso. A chance é baixa, mas a perda é total.
- **Correção sugerida:** só copiar quando `IsEmpty(db[source.key])`. Se já houver dados, carimbar `{at = time(), skipped = true}` e avisar no relatório de login.

### 🟡 [M-03] `F.Readable` e o Groups comparam com `nil` antes de checar se o valor é secreto (a verificar)

- **Local:**
  - `Core/Core.lua:43`
  - `Groups/Core.lua:30` (cópia)
  - `Groups/Data.lua:394` e `:402`
  - `Groups/UI/List.lua:121` e `:233`
  - `Groups/UI/WhisperLog.lua:103`
- **Categoria:** Bug (combate/instâncias)
- **Problema:** `if value == nil or not canaccessvalue(value)` faz a comparação antes da checagem. Código contaminado não pode comparar valores secretos. A documentação não diz se `== nil` conta, mas o próprio `UnitFrames/` faz na ordem segura (`canaccess(x) and x == nil`), então o projeto discorda de si mesmo.
- **Impacto:** se a comparação der erro, o localizador de grupos quebra dentro de masmorras e raides. Ali os campos dos resultados vêm secretos, e a lista fica vazia com erros.
- **Correção sugerida:** a inversão não custa nada:
  ```lua
  function F.Readable(value, fallback)
      if not canaccessvalue(value) or value == nil then return fallback end
      return value
  end
  ```
  Fazer `ns.Readable = F.Readable` e usar o teste de verdade (`not level`, `elseif info.leaderName then`) nos outros pontos. Esse teste é permitido para strings e números secretos.

### 🟡 [M-04] `F:After` roda um `OnUpdate` a cada frame a sessão inteira, e pode chamar `nil`

- **Local:** `Core/Core.lua:269-288`
- **Categoria:** Performance / Bug
- **Problema:**
  - O quadro fica visível enquanto houver qualquer chave pendente. `Map/Rares.lua:288` se reagenda a cada 30 s e vem ligado por padrão, então há um `pairs(due)` por frame durante toda a sessão.
  - Além disso, as chaves vencidas são coletadas primeiro e executadas depois. Se uma chamada cancelar ou reagendar outra do mesmo lote, roda `Call(nil)` (erro) ou a nova roda imediatamente, sem esperar.
- **Impacto:** custo constante pequeno, mais um erro raro.
- **Correção sugerida:**
  - Guardar o próximo vencimento (`nextDue`) e sair cedo: `if GetTime() < nextDue then return end`.
  - Antes de executar cada chave, conferir de novo `due[key]`.

### 🟡 [M-05] Map: o espalhamento dos pins custa n² e roda a cada frame do zoom (a medir)

- **Local:**
  - `Map/Pins.lua:266-314` (`Settle`)
  - Chamado em `:368` a partir de `OnCanvasScaleChanged` (`:565-571`) e de `Map/OwnMap.lua:109-112`
- **Categoria:** Performance
- **Problema:**
  - É um laço de fusão O(n²) repetido até estabilizar, mais até 8 rodadas O(n²) de empurrão.
  - Num continente são uns 150 a 200 grupos: 20 a 40 mil pares por rodada, até 9 rodadas, a cada frame do deslize do zoom.
- **Impacto:** queda de FPS provável ao dar zoom no mapa do mundo e no nosso mapa.
- **Correção sugerida:**
  - Comparar só vizinhos, com a mesma grade de células que `AddGroup` já usa.
  - Ou rodar `Settle` só quando a célula mudar mais de cerca de 5%, ou ao fim do deslize, reaproveitando os deslocamentos no meio.
  - Medir com `/foui mem` antes e depois.

### 🟡 [M-06] Map: áreas de missão redesenhadas a cada frame do zoom, e uma nova tentativa que pode virar cabo de guerra

- **Local:**
  - `Map/OwnMap.lua:532-539`. Antes da fusão era limitado a 10 por segundo (`ec74a62:Map/OwnMap.lua:442-447`).
  - `Map/QuestAreas.lua:132-143` e `:255-260`
  - `Map/OwnMinimap.lua:590-596`
- **Categoria:** Performance
- **Problema:**
  - Cada passo do zoom redesenha o `DrawBlob` de todas as missões nos dois quadros.
  - Passar o mouse no registro de missões redesenha tudo e recalcula o alvo do minimapa.
  - **A verificar:** se o jogo continuar apontando os dados de POI para o mapa dele, a tentativa nova (`SetMapForQuestPOIs` e depois `Defer` de 0,3 s) repete a cada ~2 s enquanto o mapa estiver aberto.
- **Correção sugerida:**
  - Limitar o redesenho a ~30 por segundo durante o deslize, com um desenho final ao parar.
  - No `QuestPointedChanged`, redesenhar só a área em foco.
  - Contar as tentativas por mapa e parar depois de 2, até a zona ou o registro mudar.

### 🟡 [M-07] Exceções à regra de taint no Map: `SetScript` no `Minimap` e campos gravados em quadros do jogo

- **Local:**
  - `Map/Minimap/Zoom.lua:65-81`: `Minimap:SetScript("OnMouseWheel", ...)` e `Minimap:SetScript("OnMouseUp", ...)`.
  - Campos gravados em quadros do jogo:
    - `Map/GamePins.lua:55,65,67,109,129,137` (`pin.fmapFaded`, `pin.fmapArt`, `fmapHover`), em pins do `WorldMapFrame`;
    - `Map/Pins.lua:107`;
    - `Map/Minimap/Info.lua:167,179`;
    - `Map/Minimap/Buttons.lua:301,322-324`.
- **Categoria:** Arquitetura / taint
- **Problema:** as duas práticas que a regra 1 do projeto proíbe.
  - O `SetScript` faz o tratador do jogo rodar sempre a partir do addon. Hoje as chamadas seguintes (`PingLocation`, `Minimap_ZoomIn`) não são protegidas, então nada é bloqueado.
  - Os campos no mapa do mundo ficam justamente na área de risco que o commit `a053d3f` limpou.
- **Impacto:** nenhum bloqueio comprovado hoje. É uma dívida de risco, e outro addon que fizer `HookScript` nesses scripts antes do login perde o gancho.
- **Correção sugerida:**
  - **Roda do mouse:** `Minimap:HookScript("OnMouseWheel")`, corrigindo depois do passo do jogo.
  - **Ping escalado:** um quadro nosso por cima do minimapa, visível só no zoom extra.
  - **Campos:** mover todos para tabelas fracas (`setmetatable({}, {__mode = "k"})`), como `Blizzard/WorldMap.lua` já faz.

### 🟡 [M-08] Map: o rastreamento do próprio jogo fica desligado sem nada no lugar

- **Local:**
  - `Map/Minimap/Zoom.lua:200-202` e `:274-290`
  - `Map/Settings.lua:29` e `:142`
  - `Map/MapFilter.lua:22`
- **Categoria:** Bug
- **Problema:**
  - **Opções:** desligar "Mestres de voo" ou "Pins no minimapa" só redesenha os pins. `ApplyOwnTracking()` (que devolve o rastreamento do jogo) roda só no login ou numa tela de carregamento.
  - **Serviços:** até 11 tipos de rastreamento de serviço (estalajadeiro, banco, correio...) são desligados no estado salvo do *jogo*. Se o ForeverUI for desativado, continuam desligados.
- **Impacto:**
  - Sem mestres de voo no minimapa até a próxima tela de carregamento.
  - Quem tirar o addon perde esses rastreamentos sem saber por quê.
- **Correção sugerida:**
  - Chamar `ns.Minimap:ApplyOwnTracking()` no `apply` de `flights` e `miniPins`, nos dois lugares.
  - Restaurar o rastreamento em `PLAYER_LOGOUT` e reaplicar no login.

### 🟡 [M-09] Auras: a duração é escrita duas vezes por frame em cada aura

- **Local:** `Blizzard/Auras.lua:190-204` e `:223`
- **Categoria:** Performance
- **Problema:** `AuraButtonMixin:OnUpdate` chama `UpdateDuration` a cada frame (`BuffFrame.lua:1273`), que já faz `SetFormattedText`. O nosso gancho `ShortDuration` monta outra string (`math.ceil(timeLeft / 60) .. "m"`) e faz outro `SetText`.
- **Impacto:** com 20 ou mais buffs, 20 ou mais layouts de texto extras e alocação de string a cada frame, a sessão inteira.
- **Correção sugerida:**
  - Deixar a `Duration` do jogo em alpha 0 e ter um texto nosso por botão.
  - Atualizar o nosso só quando o número mostrado mudar (`if refs.last ~= key then ... end`).

### 🟡 [M-10] Barras de status: polling a cada 0,5 s, com alocação a cada passada

- **Local:** `Blizzard/StatusBars.lua:373-379`. Também `PaintFill` em `:148-157` e `ValueText` em `:237-244`.
- **Categoria:** Performance / gambiarra
- **Problema:** um `OnUpdate` chama `Refresh` a cada 0,5 s para cobrir eventos que o módulo não acompanha. Cada passada cria 2 `CreateColor`, um closure `Lift` e um closure `Whole`.
- **Correção sugerida:**
  - Seguir `Show`/`Hide` de cada barra (ou o `SetShownBar` do contêiner) e os eventos `UPDATE_EXHAUSTION` e `PLAYER_UPDATE_RESTING`.
  - Repintar o gradiente só quando a cor mudar.
  - Levar `Lift` e `Whole` para o escopo do arquivo.

### 🟡 [M-11] BagBar: gravação inútil da CVar e o caminho de alpha antigo do chaveiro que sobrou

- **Local:**
  - `Blizzard/BagBar.lua:642-648`, chamado em `:659`
  - `Blizzard/BagBar.lua:224-226`, `:241-242`, `:267`, `:344` e `:602`
  - Cabeçalho em `:23-24`
- **Categoria:** Gambiarra / código morto
- **Problema:**
  - **CVar:** no Camelot, `hideExpandToggle = true` (`Camelot/MainMenuBarBagButtons.xml:61`) faz a CVar `expandBagBar` não ter efeito. Mesmo assim o módulo a reescreve, e ao desligar a opção força `"1"`, perdendo o valor que o usuário tinha.
  - **Chaveiro:** o `KeyRingButton` agora é escondido com `Hide()`, mas o gancho de `SetAlpha` (`HoldWhileFolded`), o segundo retorno de `HeldRegions` e a linha 344 continuam lá sem efeito.
  - **Comentários:** o cabeçalho e o comentário de `HeldRegions` descrevem o comportamento antigo.
- **Correção sugerida:** apagar `SetExpandVariable` e todo o caminho de alpha do chaveiro, e atualizar o cabeçalho.

### 🟡 [M-12] BagBar: abertura pelo cursor diferente da do jogo, estado aplicado duas vezes e âncoras velhas

- **Local:**
  - `Blizzard/BagBar.lua:274-276`, `:345-355`, `:607`, `:611` e `:616`
  - Dica: `:517-536`
- **Categoria:** Bug / performance
- **Problema:**
  - **Tipos de cursor:** o jogo expande para os tipos `Item`, `Merchant` e `GuildBank` (`MainMenuBarBagManager:OnCursorChanged`). Nós só para `CursorHasItem()`, então um item de comerciante no cursor não abre os espaços.
  - **Duas aplicações:** `CURSOR_CHANGED` e `MainMenuBarManager.OnExpandChanged` chamam `ApplyState` na mesma mudança. O segundo roda mesmo com a opção desligada e escreve `SetAlpha(1)` em regiões do jogo.
  - **Âncoras velhas (a verificar):** `BagsBar:Layout()` só reancora espaços visíveis. Se a orientação mudar no Modo de Edição com a barra dobrada, os espaços voltam com as âncoras antigas.
  - **Dica:** cada atualização (a cada 0,2 s) refaz `Scan()` e `NewItems()`, cerca de 100 chamadas a `C_NewItems.IsNewItem`.
- **Correção sugerida:**
  - Manter só o `CURSOR_CHANGED`, testar o `newCursorType` contra os três tipos e sair cedo quando `not on`.
  - Depois de mostrar os espaços, chamar `BagsBar:Layout()` fora de combate.
  - Guardar a contagem de itens novos em cache no `BAG_UPDATE_DELAYED`.

### 🟡 [M-13] Tratamento de erro inconsistente: ganchos quentes sem `F.Call` e `pcall` que engole erros

- **Local:**
  - **Ganchos sem proteção:**
    - `Blizzard/Nameplates.lua:571-580` (`UpdateAnchors`, `UpdateIsTarget`...), `:327-329`, `:374` e `:627-635`
    - `Blizzard/CastBars.lua:190-193`
    - `Blizzard/Auras.lua:223,229-230`
    - `Blizzard/ActionBars.lua:425-438`
    - `Blizzard/StatusBars.lua:279-294`
  - **Erros engolidos:**
    - `Blizzard/Nameplates.lua:477,483,485,503`
    - `Blizzard/Tooltips.lua:147`
    - `Blizzard/Mail.lua:590-594`
    - `Map/Minimap/Buttons.lua:398`
    - `Map/Minimap/Zoom.lua:246,275,285,365,484`
    - `Layout/EditMode.lua:216`
    - 17 `pcall(ns.RegisterEvent, ...)` no Hub (por exemplo `Hub/ActionBars.lua:173`). `F:RegisterEvent` já se protege (`Core/Core.lua:171`).
- **Categoria:** Confiabilidade
- **Problema:** o projeto tem `F.Call`, que isola e manda o erro para a janela de erros, e outros módulos o usam (`ObjectiveTracker.lua:370`, `TimerBars.lua:232`, `Menus.lua:97`).
  - **Ganchos sem proteção:** um erro inesperado durante a criação de uma placa em combate interrompe o resto da preparação dela. O `UpdateAnchors` roda dentro do `SetUnit` do jogo.
  - **`pcall` puro:** um bug real some sem deixar rastro.
- **Correção sugerida:**
  - Nos ganchos quentes, um invólucro criado uma vez no escopo do arquivo:
    ```lua
    local function Safe(fn) return function(...) F.Call(fn, ...) end end
    hooksecurefunc(frame, "UpdateAnchors", Safe(Paint))
    ```
  - Trocar os `pcall` por guardas explícitas ou por `F.Call`.
  - Remover os `pcall` em volta de `RegisterEvent`.

### 🟡 [M-14] O capturador de erros é instalado depois de uns 70 arquivos do próprio ForeverUI

- **Local:** `Hub/Errors/Grabber.lua:177`, na posição dele no `!ForeverUI.toc`. O cabeçalho (`:3`) ainda diz "roda antes de quase todo outro addon".
- **Categoria:** Confiabilidade
- **Problema:** no ForeverHub era o terceiro arquivo. Agora vem depois de Core, Theme, Widgets, Settings, todas as skins e UnitFrames.
- **Impacto:** erros de carga nesses arquivos vão para o tratador padrão, não para a janela de erros, justamente na fase em que o addon é mais frágil.
- **Correção sugerida:** levar a instalação do tratador e o buffer inicial (linhas 176-181) para um arquivo pequeno logo depois de `Core\Core.lua`. A janela e o módulo continuam onde estão.

### 🟡 [M-15] Groups: buscas da janela do jogo tomadas como nossas, linhas recicladas com arte velha e dados meio checados passados ao jogo

- **Local:**
  - **Buscas do jogo:** `Groups/Data.lua:353`, com `Groups/UI/List.lua:465-468`.
  - **Linhas recicladas:** `Groups/UI/List.lua:200` e `:211`, com `Blizzard_LFGVanilla_Browse.lua:881-890` no jogo.
  - **Dados passados ao jogo:** `Groups/UI/List.lua:212-214` e `:229`.
- **Categoria:** Bug
- **Problema:**
  - **Buscas do jogo:** `LFG_LIST_SEARCH_RESULTS_RECEIVED` sempre chama `EndSearch`. Uma busca feita na aba do jogo, que compartilha o mesmo conjunto de resultados, aparece na nossa janela com a nossa categoria, os nossos filtros e um novo horário de busca.
  - **Linhas recicladas:** com `activityIDs` vazio, `displayType` é nil, e o jogo retorna *antes* de esconder os ícones de função. A linha reciclada mantém os ícones e contagens do resultado anterior.
  - **Dados passados ao jogo (a verificar):** `LFGBrowseGroupDataDisplay_Update` e o tooltip do jogo recebem uma tabela de funções e `numMembers`/`isDelisted` sem checagem campo a campo. O nosso `Data.lua:472-474` trata esses campos como possivelmente secretos.
- **Correção sugerida:**
  - **Buscas do jogo:** `if Data.searching then EndSearch(false) else ns:Fire("ForeignResults") end`, e marcar a lista como desatualizada.
  - **Linhas recicladas:** `row.DataDisplay:SetShown(displayType ~= nil)`.
  - **Dados passados ao jogo:** passar uma tabela limpa, `{tank = Readable(r.tank, false) == true, ...}`, e checar os campos antes de chamar o tooltip do jogo.

### 🟡 [M-16] O estilo do farol de missão não tem padrão: o "Restaurar" e os perfis o ignoram

- **Local:**
  - `Hub/Options.lua:231`
  - `Hub/Core.lua:115-122`
  - `Hub/QuestGlow.lua:662`
- **Categoria:** Bug
- **Problema:** `S:IsValue` exige `S:Default(row) ~= nil` (`Settings/Registry.lua:258`). Sem `questStyle` nos padrões de `sparkles`, a opção não é restaurada pelo botão da seção nem salva em perfis. A linha 662 de QuestGlow é um remendo para isso.
- **Correção sugerida:** pôr `questStyle = "icon"` em `ns.defaults.sparkles` e apagar o remendo.

### 🟡 [M-17] Hub: varreduras repetidas de bolsas e de dicas em eventos frequentes

- **Local:**
  - **Farol de missão:** `Hub/QuestGlow.lua:146-149` e `:591-597`.
  - **Varredura das bolsas:** `Blizzard/BagBar.lua:155-165` (`ItemsIn`), `Hub/BagExtras.lua:37-47` (uma `C_TooltipInfo.GetBagItem` sem cache por item que dá saque) e `Hub/Bags/Container.lua:404` (`Merchant:GetJunk` no rodapé).
  - **Espaços livres:** `Blizzard/BagBar.lua:147-153` contra `Hub/Bags/Data.lua:183-194`.
  - **Busca:** `Hub/Bags/Container.lua:1165-1171`, `:882` e `:906`.
- **Categoria:** Performance / bug
- **Problema:**
  - **Farol de missão:** a assinatura de progresso inclui objetivos de saque e de objeto. Cada crédito apaga o cache e relê a dica de todas as criaturas em tela (`C_TooltipInfo.GetUnit`).
  - **Varredura das bolsas:** as mesmas bolsas são lidas mais três vezes por evento de bolsa.
  - **Espaços livres:** a barra do HUD e o rodapé da janela podem discordar no número de espaços livres. A barra trata `family == 0` como bolsa comum, enquanto o Hub reconhece bolsas de profissão também pelo nome.
  - **Busca:** cada tecla digitada (e o mouse sobre a barra de bolsas da janela) refaz o `UpdateAll` inteiro das duas janelas.
- **Correção sugerida:**
  - **Farol de missão:** montar a assinatura só com objetivos de criatura.
  - **Varredura das bolsas:** ler `ns.BagData.live`, que o Hub já mantém.
  - **Espaços livres:** usar `ns.BagData:GetBagType` quando o Hub estiver ativo.
  - **Busca:** atualizar só o estado de destaque e escurecimento dos itens.

### 🟡 [M-18] A janela de opções reconstrói páginas inteiras e guarda as antigas para sempre

- **Local:** `Settings/Panel.lua:430-434`
- **Categoria:** Performance / memória
- **Problema:** quando o conjunto de linhas ocultas de uma página muda (`HiddenSignature`), uma nova visão é construída do zero. A antiga é só escondida, e quadros nunca são coletados.
- **Correção sugerida:** guardar em cache uma visão por par (página, assinatura) e reaproveitar. Ou, melhor, uma visão só por página, que esconde linhas e refaz o layout.

### 🟡 [M-19] Ordem de carga: o Kit (`Blizzard/Window.lua`) carrega depois de 12 skins que precisam dele

- **Local:** `!ForeverUI.toc`. `Blizzard\Window.lua` vem depois de `Tooltips`, `WorldMap`, `Menus`, `ActionBars`, `TotemBar`, `StatusBars`, `HudBars`, `CastBars`, `Auras`, `Nameplates`, `ObjectiveTracker` e `VehicleLeave`.
- **Categoria:** Arquitetura
- **Problema:** é a causa raiz da maior parte da duplicação (M-20). Esses arquivos não podem fazer `local Kit = F.SkinKit` ao carregar. Por isso:
  - **Cópias locais dos helpers:** `Sliced`, `SlicedTexture`, `IsFrame`, `PointChevron`, `HoldHidden`, `FadePool` aparecem em 7 arquivos.
  - **Buscas tardias:** `TimerBars.lua:83` usa `local function Kit() return F.SkinKit end`, e Nameplates e CastBars fazem `F.SkinKit.X` a cada chamada.
  - O erro "Kit nil" que a BagBar teve hoje veio da mesma origem.
- **Correção sugerida:** mover `Blizzard\Window.lua` para logo depois de `Blizzard\Core.lua` (ele só depende do Theme). Depois, trocar as cópias locais por `local Kit = F.SkinKit`.

### 🟡 [M-20] Duplicação em larga escala nas skins: helpers que o Kit deveria ter

- **Local e helper proposto:**

  | Peça copiada | Onde | Helper proposto |
  |---|---|---|
  | Caixa de busca (`DressSearch`/`PaintSearch` idênticos) | Collections, Legacy, Professions, SpellBook, Talents, WorldMap, GroupFinder | `Kit.SearchBox(box)` (com `HookScript`, ver A-02) |
  | Botão de painel (`DressPanelButton`) | Mail:155, GroupFinder:106, Guild:171, Collections:171, Calendar:126, Legacy:508 | `Kit.PanelButton(button, opts)` |
  | Medalhão e pintura do ícone | Mail:237/271, GroupFinder:175, Collections:321/375, Guild:232, Legacy:177/247 | `Kit.Medallion`, `Kit.PaintMedallion` |
  | Aba lateral grande | GroupFinder:254, Collections:405, Legacy:275 | `Kit.LargeSideTab(tab, icon, onPaint)` |
  | Segurar alpha 0 com gancho de `SetAlpha` | Window:377, BagBar:220, DamageMeter:138, GroupFinder:307, Collections:659, HudBars:107, Professions:814, Character:146, Map/Minimap/Buttons | `Kit.Hold(region, predicate)` |
  | Nine-slice e caixa fill + rim + rim de destaque | ActionBars:148-180, HudBars:133-164, VehicleLeave:56-99, Tooltips:155, WorldMap:193, StatusBars:98, Auras:77, Talents:264, Professions:546/578, SpellBook:563, Character:202, Hub/ChatSkin:165, Hub/Bags/Item:91 | `Kit.Sliced`/`Kit.Around` (já existem) + `Kit.ButtonBox` |
  | Barra (trilho, recorte, preenchimento em gradiente, brilho) | StatusBars:148/311, TimerBars:95/128, Professions:332/355 | `Skin.GradientFill`, `Kit.BarBox` |
  | Visual da barra de lançamento | CastBars:68-166, Nameplates:107-318 | `F.CastBarLook.Dress(bar, outX, outY)` |
  | Texto "nítido" (fonte, sombra, grade de pixel) | Auras:176, TimerBars:107, StatusBars:351, DamageMeter:176, GroupFrames:104 | `T.SharpText(text, font, size)` |
  | Setas de página | Mail:381/398, Calendar:145/162 | `Kit.PageButton` |
  | Botões de título e glifos MAXIMIZE/RESTORE | WorldMap:138/344, SpellBook:164 | `Kit.TitleButton` (já existe) + `Kit.WINDOW_GLYPHS` |
  | Teste de valor secreto (`Readable`) | Core/Character:62, Groups/Core:29, UnitFrames/Core:176, GroupFrames:85, Nameplates:156, TimerBars:90, Hub/Quests:156, Hub/Glow/Glow:111 | `F.Readable` (já existe) |
  | Cores de unidade (HOSTILE/NEUTRAL...) | UnitFrames/Elements:38, Nameplates:102 | `F.UnitColors` |
  | Agendador e mensagens próprios | Hub/Professions/Data:55-73, Hub/Reminders:309 | `F:After`, `ns:On`/`ns:Fire` |

- **Categoria:** Manutenibilidade
- **Problema:** as cópias já divergiram. Por exemplo, o deslocamento da seta do filtro é `-T.space.sm` num arquivo e `-7` no outro. Corrigir um bug numa delas (como A-02) exige achar e consertar todas.
- **Correção sugerida:** depois de M-19, criar os helpers da tabela no Kit/Theme, um por vez, e trocar as cópias, módulo a módulo. Cada troca é mecânica, e dá para testar no jogo abrindo a janela correspondente.

### 🟡 [M-21] Visual fora do padrão: barras, números, cores de lançamento e dicas variam de módulo para módulo

- **Local:**
  - **Barras:**
    - quadradas e lisas em `CastBars.lua:63,154`, `Nameplates.lua:85,285` e `Character.lua:107,381,408`;
    - arredondadas com gradiente em `StatusBars.lua:330`, `TimerBars.lua:139` e `Professions.lua:333`;
    - bordas `edgeHover` contra `rimSoft`;
    - faísca de 2 px branca contra 1 px ciano.
    - O cabeçalho de CastBars diz seguir StatusBars, mas não segue.
  - **Números sobre ícones, cinco estilos:** `ActionBars.lua:268` (`IconTextFixed`), `HudBars.lua:167` (`SetFont` à mão), `Auras.lua:217`, `TimerBars.lua:274` e `ObjectiveTracker.lua:250`.
  - **Cores de lançamento:** a barra do alvo e do foco (`UnitFrames/CastBar.lua:44-47,88,95`) usa RGB fixo e fonte sem contorno. A do jogador e as placas usam tokens do tema e `OUTLINE` (`Blizzard/CastBars.lua:68-71,130`).
  - **Título das dicas:** `Groups/Core.lua:106` desenha o título em branco e `UI.ShowTooltip` em dourado. A mesma janela do Groups usa as duas versões.
  - **Fora dos Widgets e do Theme:**
    - `Map/Markers.lua:163-196`: uma caixa de renomear feita à mão, quando `UI.Confirm{input = true}` já faz isso.
    - `Map/ZoneLevels.lua:148-155`: `GameFontNormal` e preto fixo, logo acima da barra de coordenadas já com o tema.
    - Botões com texturas cruas em `Hub/Mail.lua:168`, `Hub/ChatTabs.lua:385` e `Hub/Reminders.lua:253`.
    - Cor fixa `1, 0.82, 0` em dicas do Map.
- **Categoria:** Interface fora do padrão
- **Correção sugerida:**
  - **Barras:** escolher uma especificação (a de StatusBars é a mais completa) e implementá-la em `Kit.BarBox` (M-20). Cada módulo escolhe só a cor.
  - **Números:** `T.IconText`/`T.IconTextFixed` em todo número sobre ícone.
  - **Cores de lançamento:** `CAST_TOKENS` no tema, usado pelos três.
  - **Dicas:** `ns.ShowTooltip = UI.ShowTooltip`.
  - **Controles:** `UI.IconButton` e `UI.Confirm` nos controles feitos à mão.

### 🟡 [M-22] Três jeitos de esperar o fim do combate, e cada Setup se protege duas vezes

- **Local:**
  - **As três filas:**
    - `Blizzard/Window.lua:641-647` (`Kit.OutOfCombat`, que registra um novo tratador a cada chamada, sem chave);
    - `Core/Core.lua:213-230` (`F:RunOutOfCombat`, com chave);
    - `UnitFrames/Core.lua:254-279` (`UF.Protected`, fila própria).
  - **Filas feitas à mão:** `Blizzard/Guild.lua:325-333` e `:607-616`.
  - **Guarda dupla:** Apply com `Kit.OutOfCombat(Setup)` e Setup com `F:RegisterEventOnce` de novo, em Mail, DamageMeter, GroupFinder, Guild, Collections, Calendar e Legacy.
- **Categoria:** Arquitetura / duplicação
- **Problema:** só `UF.Protected` cobre a janela em que `PLAYER_REGEN_DISABLED` já disparou mas `InCombatLockdown()` ainda é falso. As skins usam a versão mais fraca.
- **Correção sugerida:**
  - Levar a flag de `PLAYER_REGEN_DISABLED` para `F:RunOutOfCombat`.
  - Fazer `Kit.OutOfCombat(key, fn)` e `UF.Protected` chamarem ele.
  - Usar a mesma fila na Guild e manter uma só guarda por módulo.

### 🟡 [M-23] Código morto e temporizadores que tapam ordem de carga

- **Local:**
  - **Medição de abas morta:**
    - `Blizzard/GroupFinder.lua:230-241` (`MeasureTabs`, `tabHeight`);
    - `Blizzard/Professions.lua:243-280` (`MeasureColumn`, `columnHeight`, gancho `RefreshRightTabs`).
    - `Kit.SideTabHeight` (`Window.lua:304-306`) ignora os argumentos e devolve 44, e `Kit.SideTabBox` não tem 4º parâmetro.
  - **Dois frames de espera pela nossa aba:** `Blizzard/GroupFinder.lua:483`, `C_Timer.After(0, function() C_Timer.After(0, ...) end)`. Espera `Groups/BlizzardTab.lua:32-33`, que também atrasa um frame.
  - **Atrasos de ordem de carga:** `Launcher/Launcher.lua:236` e `:354`; `Map/Minimap/Info.lua:313-314`, `Map/Minimap/Buttons.lua:167-168` e `Map/Minimap/Zoom.lua:431-433` (atrasos fixos de 0,5 a 6 s).
  - **"Pegar tudo" do correio:** `Hub/Mail.lua:107` nunca roda, porque o cliente já tem `OpenAllMail`. A opção `qol.mailTakeAll` (`Hub/Options.lua:115`) não faz nada.
  - **Invólucros mortos:** `Groups/UI/Widgets.lua:237-301` (`W.Check`, `W.Button`, `W.MessageBox`, `W.Slider`, `W.Cycle`), marcados como "para chamadores antigos", sem nenhum chamador.
  - **Gancho morto:** `Blizzard/TimerBars.lua:295-299` segue `SetStatusBarColor`, que o jogo nunca chama ali.
  - **Campos e chaves sem uso:**
    - `S.groups` (`Settings/Registry.lua:46,146`);
    - `frame.dirty` (`Hub/Bags/Container.lua:306` e outros);
    - `Disenchant.disabled`;
    - chaves de locale `GEN_INTRO`, `SEC_COMMANDS`, `RELOAD*` e `SETTINGS_COMBAT` (`Map/Locale.lua`).
- **Categoria:** Manutenibilidade
- **Correção sugerida:**
  - Apagar o código morto.
  - **Aba do Groups:** `Groups/BlizzardTab.lua` dispara um callback (`F:Fire("GroupsTabBuilt")`) que a skin escuta, no lugar dos dois `C_Timer`.
  - **Launcher:** um `Launcher:Start()` chamado por `Core/Finish.lua` no login.
  - **Correio:** remover o "Pegar tudo" e a opção.

### 🟡 [M-24] O custo de mana na barra de ação cobre o nome das macros

- **Local:** `Hub/ActionBars.lua:99-102`. O `Name` do jogo fica em `BOTTOM 0, 2` (`ActionButtonTemplate.xml:46`).
- **Categoria:** Interface
- **Problema:** em botões de macro, o custo (com uma etiqueta escura) e o nome da macro dividem a mesma faixa inferior.
- **Correção sugerida:** esconder o custo quando `button.Name` tiver texto, ou ancorá-lo em `LEFT`, no meio da altura.

### 🟡 [M-25] `UI.Check:SetChecked` dispara `onChange`, diferente do jogo, e duas partes remendam isso

- **Local:**
  - `Widgets/Check.lua:72`
  - Remendos: `Hub/Widgets.lua:173` e `Groups/UI/Widgets.lua:87`
- **Categoria:** Interface inconsistente
- **Problema:** o `SetChecked` do jogo é silencioso. O nosso roda `onChange`, que chama `S:Set` e efeitos colaterais.
- **Correção sugerida:** no núcleo, `check.SetChecked = function(self, v) CheckSetValue(self, v, true) end`, e apagar os dois remendos.

### 🟡 [M-26] Os mesmos componentes existem duas vezes: janela, check de opção, tooltip e `SafeCall`

- **Local:**
  - **Janela:** `Hub/Widgets.lua:54` (`CreateWindow`) contra `Widgets/Window.lua:77` (`UI.Window`), com formatos de posição e arrasto diferentes.
  - **Check de opção:** `Hub/Widgets.lua:168` contra `Groups/UI/Widgets.lua:239`.
  - **Tooltip:** `Launcher/Launcher.lua:135` e `Groups/Core.lua:106` contra `UI.ShowTooltip`.
  - **Proteção de chamada:** `Hub/Core.lua:146` (`SafeCall`) contra `F.Call`.
  - **Lista com rolagem:** `Groups/UI/Widgets.lua:102-117` (`W.ScrollList`) contra `UI.List`.
  - **Posição salva pelo cliente (a verificar):** `UI.Window` arrasta com `StartMoving` sem `SetDontSavePosition`, ao contrário do Hub (`Hub/Widgets.lua:66`) e de `Layout/EditMode.lua:167`. O cliente pode guardar uma segunda posição que desfaz o `ResetPosition`.
- **Categoria:** Duplicação
- **Correção sugerida:**
  - Uma só janela e um só check de opção no núcleo. Os do Hub e do Groups viram apelidos.
  - `window:SetDontSavePosition(true)` em `UI.Window`.

### 🟡 [M-27] Placas de nome: as bordas das auras ignoram o caminho de tipo de dissipação secreto (a verificar)

- **Local:** `Blizzard/Nameplates.lua:345-351`
- **Categoria:** Bug (combate)
- **Problema:**
  - Quando `isHarmful` e `isHelpful` vêm secretos, `Readable` devolve nil para os dois, e um **buff** cai na borda vermelha de debuff.
  - Um `dispelName` secreto sempre vira vermelho.
  - `Blizzard/Auras.lua:137-149` (`SecretDebuffRim`) já resolve isso com `C_UnitAuras.GetAuraDispelTypeColor` e uma curva de cor.
- **Correção sugerida:**
  - Decidir entre buff e debuff pelo pai, como `DressAura` já faz em `:368` (`item:GetParent() == aurasFrame.BuffListFrame`).
  - Exportar `SecretDebuffRim` por `F.AuraLook` e usá-lo aqui.

### 🟡 [M-28] Map: o menu de filtro do mapa declara as opções de novo, por fora do registro

- **Local:** `Map/MapFilter.lua:20-45`, com `Map/Settings.lua:27-99`
- **Categoria:** Duplicação / bug
- **Problema:** as chaves, rótulos, regras de pai e `apply` são repetidos. O menu grava `ns.db[key] = not ns.db[key]` direto, sem `S:Set`, então a janela de opções aberta e os ouvintes "Changed" não são avisados. O M-08 já está errado nas duas listas.
- **Correção sugerida:** montar o menu a partir das linhas do registro, com `S:Get`, `S:Set` e o `apply` de cada linha.

### 🟡 [M-29] Perfil importado é salvo sem validação nem limite de tamanho

- **Local:** `Settings/Profiles.lua:146-157`
- **Categoria:** Robustez
- **Problema:** o que o CBOR decodificar vai direto para `ForeverUIDB.profiles`, com domínios desconhecidos, tabelas aninhadas e qualquer tamanho (60 mil caracteres de deflate podem virar vários MB). A validação só acontece depois, no `ApplyValues`, e a mensagem "N opções importadas" conta as chaves desconhecidas.
- **Correção sugerida:** antes de `Store`, filtrar pelo conjunto `known` de `S:AllValueRows()` e por `Valid(row, v)`, e informar quantas foram mantidas e quantas descartadas.

### 🟡 [M-30] Cursor: possível laço de `SetCursor` se o evento não for síncrono (a verificar)

- **Local:** `Blizzard/Cursor.lua:141-143` e `:164-168`
- **Categoria:** Bug potencial
- **Problema:** a flag `setting` só funciona se `SetCursor` disparar `CURSOR_CHANGED` dentro da própria chamada. Se o evento vier no frame seguinte, o nosso `SetCursor` volta como mudança "de fora" e é reaplicado a cada frame enquanto o mouse estiver sobre um comerciante.
- **Como checar:** `/etrace` com o mouse sobre um comerciante.
- **Correção sugerida:** guardar o tempo do frame do nosso `SetCursor` e ignorar o `CURSOR_CHANGED` desse frame e do seguinte.

---

### 🟢 [B-01] Restos de baixo custo

- **Local e problema:**
  - **Closure por linha de lista:** `Widgets/List.lua:132` cria um closure novo a cada preenchimento de linha. Mover para o bloco `if not row.fuiBuilt`.
  - **Bordas pintadas duas vezes:** `Blizzard/Auras.lua:229-230` pinta cada borda duas vezes, a primeira com dados velhos. Basta o gancho de `Update`.
  - **Gancho por frame:** `Blizzard/TimerBars.lua:306` segue `pip:SetShown`, que roda a cada frame. Comparar com o último estado antes de atualizar a faísca (o valor pode ser secreto).
  - **Repintura em cada rolagem:** `Blizzard/Window.lua:617-630` (`EachElement`) roda `F.Call` em cada quadro visível a cada `ScrollBox:Update`. Collections (`:515-516` e `:533-534`) registra `EachElement` *e* `FollowInit`, então pinta cada linha duas vezes.
  - **Eventos de poder para todas as classes:** `UnitFrames/Core.lua:564-568` e `:459-462` atualizam os pontos de combo a cada tique de mana ou raiva. Registrar só para ladino e druida, e filtrar por `COMBO_POINTS`.
  - **Log de sussurros:** `Groups/Whispers.lua:23,66-67` dispara dois eventos por sussurro no limite do log, cada um copiando até 1000 entradas.
  - **Classe sem cache de objeto:** `Hub/Glow/Glow.lua:551-575` reclassifica o objeto mirado a cada checagem quando o GUID vem secreto. Fazer cache por unidade + nome.
  - **Strings de depuração:** `Hub/Glow/Glow.lua:1127,1147` monta strings de depuração mesmo com a depuração desligada.
  - **Unidade de grupo montada a cada passada:** `Map/OwnMap.lua:352` monta `"raid"..i` 20 vezes por segundo. Usar a tabela fixa que `OwnMinimap.lua:54-56` já tem.
- **Categoria:** Performance

### 🟢 [B-02] Pequenos bugs e inconsistências

- **Local e problema:**
  - **Ajuda vazia:** `Hub/Core.lua:275` registra `/foui mem` com `ns.L.CMD_MEM` antes do locale do Hub carregar, então a linha de ajuda sai vazia.
  - **Atalho com cabeçalho antigo:** `Bindings.xml:3` põe o atalho das opções do ForeverUI no cabeçalho antigo `BINDING_HEADER_FOREVERGROUPS`.
  - **Tabela forte:** `Blizzard/Tooltips.lua:46` guarda as dicas do jogo numa tabela forte, contra a regra. Trocar por `{__mode = "k"}`.
  - **Alpha no fim da troca de ícone:** `Blizzard/Window.lua:446-449` devolve alpha 1, não o alpha que a textura tinha. Hoje nenhum caminho do jogo escurece essas texturas.
  - **Fade do mapa:** `Map/MapFrame.lua:46-48,61-63` grava `mapFade = "0"` e não restaura ao desligar a opção.
  - **Nível de quadro:** `Map/QuestAreas.lua:188` deixa a área em foco no mesmo nível da borda do minimapa (regressão parcial do M-11 de 11-13).
  - **Quadros do jogo estacionados:** `UnitFrames/Core.lua:291-306` mantêm ouvintes aninhados (o contêiner de auras do TargetFrame, as barras do ToT).
  - **Interface de gamepad:** `UnitFrames/Core.lua:738` só é checada no login.
  - **Seção de classes:** `Groups/UI/Filters.lua:599` tem tamanho fixo para 9 classes. Usar `math.ceil(#ns.classes / 3)`.
  - **Tabela sem limite:** `Hub/Glow/Glow.lua:485` faz `db.questObjects` crescer sem limite, enquanto `containers` tem limite de 500.
  - **Equipamento marcado como inutilizável:** `Hub/Bags/Item.lua:283-311` mantém a marca depois do conserto, porque o cache é por link.
  - **Dica de organizar:** `Blizzard/BagBar.lua:534` mostra "Clique direito: organizar" mesmo se `C_Container.SortBags` não existir.
- **Categoria:** Bug / consistência

### 🟢 [B-03] Comentários desatualizados

- **Local:**
  - **Comportamento que não existe mais:**
    - `Blizzard/DamageMeter.lua:48-49`: um gancho não instalado.
    - `Blizzard/GroupFinder.lua:6,53-54`: diz que nada muda de tamanho.
    - `Blizzard/Professions.lua:6-7`.
    - `Blizzard/CastBars.lua:7`.
  - **Addons que não são mais checados:**
    - `Hub/Automation.lua:19`, `Hub/Bags/Merchant.lua:13`, `Hub/Glow/Glow.lua:16-19`, `Hub/Sparkles.lua:8`, `Hub/Errors/Grabber.lua:3-4`.
    - `Map/Rares.lua:16` e `Map/Services.lua:38`: citam `ForeverMapDB`.
  - **Frequência errada:** `Map/Minimap/Core.lua:17-19` diz "no máximo 20 vezes por segundo", e o código atualiza a cada frame.
- **Categoria:** Manutenibilidade
- **Correção sugerida:** atualizar junto com as correções acima. Os cabeçalhos são a documentação principal do projeto, e hoje são confiáveis. Vale mantê-los assim.

### Itens em aberto das revisões anteriores

- **Hub (11-14):**
  - `Hub/ChatTabs.lua:317` ainda abre janelas de chat com `FCF_OpenNewWindow`, que grava `LAST_ACTIVE_CHAT_EDIT_BOX`. Mantido por decisão do usuário.
  - `Hub/Quests.lua:55`: um título longo no rastreador ainda pode quebrar em duas linhas.
- **Map (11-13):**
  - `Map/Data/QuestGivers.lua`, com 561 KB, ainda é compilado a cada login. Passar para um addon carregado sob demanda continua em aberto.
  - `Map/MapZoom.lua:41-48,429` ainda tem o ramo do OpenMap, que foi removido.
  - M-08, M-09 e B-08 continuam sem teste no jogo.
- As demais correções conferidas (B-01, B-02, B-05 a B-07, B-09, B-10, B-15, M-03, M-04, M-07, M-10 do Map; o segundo lote do Hub) sobreviveram à fusão.

## Observações positivas

- **Disciplina de taint e combate.**
  - Nas janelas e no HUD do jogo, só ganchos (`hooksecurefunc`/`HookScript`), com o estado em tabelas fracas.
  - Toda mudança de geometria checa `InCombatLockdown`/`IsProtected` ou entra numa fila.
  - Os quadros de unidade próprios passam tudo o que é protegido por `UF.Protected`.
  - Exceções há só no minimapa (M-07).
- **Valores secretos tratados com cuidado nos caminhos quentes.**
  - O medidor de dano passa a cor do jogo para o nosso preenchimento sem lê-la.
  - As placas testam tudo com `Bool`/`Readable` antes de comparar.
  - TimerBars ancora o preenchimento na textura do jogo em vez de ler o valor.
  - As auras resolvem o tipo de dissipação secreto com curva de cor.
  - Os quadros de unidade usam objetos de duração e `SetVertexColorFromBoolean`.
- **Opções como dados.** Uma declaração em `Settings/Registry.lua` alimenta a janela, a busca, o "Restaurar seção", o aviso de recarga, os perfis e a exportação. A importação é limitada, arredondada para o passo e checada contra NaN antes de gravar, e tudo é recusado em combate.
- **Cabeçalhos verificados no código do jogo.** Cada módulo registra como o jogo monta e atualiza aqueles quadros, e os revisores confirmaram os alvos dos ganchos contra o código extraído. É isso que torna o projeto revisável. A2 e A3 são exatamente os casos em que essa verificação ficou de fora.

## Recomendações priorizadas

1. **Corrigir os altos.** Cada um é pequeno:
   1. **A-01:** domínios `skins` e `unitframes`, mais a migração de `core.auras`.
   2. **A-02:** `HookScript` na caixa do chat da guilda e nas caixas de busca, e a guarda em `SpellBook.lua:316`.
   3. **A-03:** cor de reação em cache por placa, reaplicada só quando mudar.
   4. **A-04:** abrir as bolsas pelo caminho do jogo (`OpenAllBags`) ou fechar a janela "aberta por fora" no próximo B.
2. **Correções baratas de robustez.**
   - **M-03:** inverter a ordem em `F.Readable` e apelidar `ns.Readable`.
   - **M-04:** guardar o próximo vencimento em `F:After`.
   - **M-14:** capturador de erros logo depois do Core.
   - **M-16:** padrão `questStyle`.
   - **M-02:** não sobrescrever dados na migração.
3. **BagBar (M-11, M-12).** Remover a CVar e o caminho de alpha antigo, uma só fonte de "expandir" com os três tipos de cursor, e `Layout()` ao desdobrar. Tudo enquanto o módulo ainda está fresco.
4. **Desempenho em combate e no mapa.** Nessa ordem: M-09 (auras), M-10 (barras de status), M-05 e M-06 (pins e áreas de missão no zoom). Medir antes e depois com `/foui mem`.
5. **Estrutura.** M-19 (o Kit no início do bloco `Blizzard\`), depois M-20 helper por helper, começando por `Kit.SearchBox`, que já resolve o A-02 de vez, e `Kit.PanelButton`. Em seguida, a especificação única de barra e número (M-21).
6. **Erros visíveis.** M-13: `F.Call` nos ganchos quentes e fim dos `pcall` mudos. Depois disso, um erro novo aparece na janela de erros em vez de sumir.
7. **Taint no Map (M-07).** Trocar o `SetScript` do `Minimap` por `HookScript` e levar os campos para tabelas fracas.
8. **Limpeza (M-23, B-03).** Código morto, temporizadores de ordem de carga e comentários, junto com as correções acima.
9. **Teste no jogo dos itens "a verificar":**
   - **M-01:** Esc no diálogo de "Restaurar seção".
   - **M-03:** abrir o localizador de grupos dentro de uma masmorra.
   - **M-30:** `/etrace` sobre um comerciante.
   - **A-02:** a cor das caixas de busca ao clicar nelas.
