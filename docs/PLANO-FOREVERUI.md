# Plano: ForeverUI (addon único)

Data: 15/11/2026. Base: [LEVANTAMENTO-NOVA-UI.md](LEVANTAMENTO-NOVA-UI.md).

## 1. Decisões consolidadas

| # | Decisão |
|---|---|
| D1 | Feito **em fases**. A UI completa (quadros de unidade, barras de ação) fica para o fim, como fase opcional |
| D2 | Visual de painéis modernos da Blizzard: fundo escuro, filete dourado fino, atlases do cliente e **ciano #4FC3F7** como destaque da marca |
| D3 | **Um addon só.** O ForeverHub, o ForeverMap e o ForeverGroups viram módulos do ForeverUI |
| D4 | Edit Mode para os elementos de HUD; mover próprio para as janelas |
| D8 | Comando **`/foui`** |
| — | **Nada de menu radial** |
| — | **Toda funcionalidade existente é mantida**, adaptada ao novo visual e evoluída. Nada some sem decisão explícita |
| — | **Bagnon, BlizzMove, BugSack, Leatrix e afins serão removidos e não são considerados.** Cai toda a lógica de convivência com eles: `IsModuleActive` por addon original, `/fh disableold` e o aviso `CONFLICTS` |
| — | O FlareUI é só referência; código adaptado dele leva o aviso MIT no cabeçalho do arquivo |

## 2. Arquitetura

### 2.1 Identidade do addon

- **Pasta `!ForeverUI`, título "ForeverUI".** O `!` mantém o carregamento antes de todos os outros addons, o que o capturador de erros exige. É o mesmo motivo do `!ForeverHub` hoje.
- **SavedVariables:**
  - `ForeverUIDB` (conta): opções, perfis, dados de todos os personagens (bolsas, banco, ouro, correio) e erros.
  - `ForeverUICharDB` (por personagem, arquivo gerido pelo próprio jogo): voos conhecidos (vem do Map), mensagens do Groups e o estado da migração do personagem.
- **Identidade de personagem por GUID.** Hoje o Hub usa o primeiro nome mais o reino (`!ForeverHub/Bags/Data.lua:579`, `Gold.lua:98`), mas no Forever `UnitName` devolve só o primeiro nome (há sobrenomes). Dois personagens com o mesmo primeiro nome no mesmo reino se misturam. O nome completo fica guardado só para exibição.
- **Globais:** só o indispensável, ou seja, as funções do compartimento, os nomes de atalho de teclado e os nomes de frames que o jogo exige (`UISpecialFrames`, botões seguros). **O namespace não é exposto** (hoje `ForeverHub = ns`).

### 2.2 Estrutura de pastas

```
!ForeverUI/
  !ForeverUI.toc
  Core/        Boot, LoadCheck, Events, Messages, Timers, Combat, Modules, Errors (1º arquivo),
               Locale, Secret, Character, Data, Migrations, Commands, Perf, Compat
  Locales/     enUS.lua (base), ptBR.lua
  Theme/       Tokens, Fonts, Media, Skin (fase 1)
  Widgets/     Window, Button, Check, Slider, Dropdown, Color, Input, List, Tabs, Tooltip, Dialog (fase 1)
  Settings/    Registry, Panel, Search, Preview, Pages/ (fase 2)
  Launcher/    MinimapButton, Compartment, Bindings (fase 2)
  Layout/      EditMode (LibEditMode), Mover
  Modules/     organizados por função, não por origem:
               Bags, Merchant, Chat, Tooltips, Glow, Quests, Mail, Professions, Info (XP, durabilidade,
               desempenho, ouro), Automation, Reminders, CVars, Errors (janela),
               WorldMap, Minimap, Pins, Groups ...
  Data/        tabelas do Map (missões, serviços, cemitérios, masmorras...)
  Media/       .tga próprios
  Libs/        LibStub, LibEditMode (original, sem modificação)
  tools/       luacheck, geradores de mídia (Python)
  docs/
```

**Regra de tamanho:** nenhum arquivo acima de cerca de 800 linhas, por causa dos limites do Lua 5.1 (200 locais, 60 upvalues por função) e por legibilidade. Hoje o maior arquivo seu é o `Minimap.lua` do Map, com 1686 linhas, que será dividido.

### 2.3 Colisões medidas entre os três

| O quê | Colisões | Tratamento |
|---|---|---|
| Campos de `ns` | `db`, `L`, `Print`, `Defer`, `RegisterEvent`, `defaults`, `name`, `version`, `Widgets`, `On`, `Fire`, `OpenSettings`, `char`, `title` | Todos são infraestrutura e serão substituídos pelo núcleo. **Nenhuma colisão em módulos de funcionalidade** |
| Chaves de tradução (891 no total) | 6: `GEN_INTRO`, `RELOAD`, `RELOAD_NEEDED`, `RELOAD_TIP` (Hub e Map), `CLEAR`, `SEARCH` (Hub e Groups) | Unificar quando o sentido é o mesmo; `GEN_INTRO` ganha prefixo por página |
| `ns:Defer` | Mesmo nome, três comportamentos | Dois nomes distintos: `ns:NextFrame(key, fn)` (o do Hub) e `ns:After(key, delay, fn)` (o do Map e do Groups) |
| Comandos | `/fh`, `/fmap`, `/fg`, `/way` | `/foui <subcomando>` e `/way` (ver a decisão C3) |
| Botões do minimapa | Hub e Groups, adotados pelo Map por nome global | Na fase 0 continuam como estão, falando pela API interna; na fase 2 viram um lançador único |

### 2.4 Migração dos dados salvos

O arquivo de dados salvos tem o nome da pasta do addon. Uma pasta nova não enxerga `!ForeverHub.lua` (104 KB), `ForeverMap.lua` (18 KB), `ForeverGroups.lua` nem os arquivos por personagem dos seis personagens.

**Solução: pastas-ponte.**
1. As pastas `!ForeverHub`, `ForeverMap` e `ForeverGroups` em `AddOns` passam a conter **só um TOC** com `## LoadOnDemand: 1` e as mesmas linhas `SavedVariables` e `SavedVariablesPerCharacter` de antes. Não têm nenhum código. O código antigo vai para o histórico do novo repositório (ver C1 e C2).
2. No `ADDON_LOADED` do ForeverUI, se a migração daquela fonte ainda não foi feita, ele chama `C_AddOns.LoadAddOn("<ponte>")`. O jogo carrega o arquivo antigo, e o ForeverUI lê `ForeverHubDB`, `ForeverMapDB` e `ForeverGroupsDB`, converte e grava em `ForeverUIDB` com a marca `migrated.<fonte> = <versão>`.
3. **Os dados por personagem** (`ForeverMapCharDB`, `ForeverGroupsCharDB`) migram no primeiro login de cada personagem e são marcados em `ForeverUICharDB`.
4. **As tabelas antigas nunca são alteradas**, então os arquivos antigos ficam intactos como cópia de segurança.
5. **Personagens indexados por nome** nos dados do Hub ficam guardados como estão até aquele personagem logar. Aí passam para a chave GUID.
6. `/foui migrate` mostra o que já foi migrado e quais personagens ainda faltam logar. Depois que todos logarem uma vez, as pontes podem ser apagadas.

### 2.5 Ciclo de vida dos módulos

O ponto de partida é o modelo do Hub (o mais maduro dos três), com estas regras:
- `ns:NewModule(name)` e início na **ordem do TOC**.
- `OnInitialize` roda no `ADDON_LOADED`, depois de mesclar os padrões e migrar.
- `OnLogin` roda no `PLAYER_LOGIN`.
- `OnEnable`/`OnDisable` são opcionais, para módulos que conseguem ligar e desligar sem recarregar; os outros marcam `reload = true`.
- Cada chamada é isolada com `xpcall`, e um módulo com erro não derruba os outros. Isso corrige de graça o despachante do Groups, que hoje não isola erros.
- `db.modules[name]` liga ou desliga cada módulo, de um jeito só para todos (hoje o Hub tem 5 interruptores de módulo e o resto são booleanos soltos).

## 3. Fase 0: Fundação (detalhada)

**Objetivo:** um addon só com **as mesmas funções e o mesmo visual de hoje**, sobre um núcleo único e limpo. Nenhuma mudança visual nesta fase. Assim, qualquer problema que aparecer vem da fusão e não do redesenho.

| Passo | Entrega | Detalhes |
|---|---|---|
| **0.1 Inventário** | `docs/FUNCIONALIDADES.md` | Checklist de **cada** função dos três addons (README + código): origem, comando ou opção, como testar no jogo e estado (mantida, adaptada, evoluída). É o contrato do "nada se perde" e o roteiro de teste de todas as fases |
| **0.2 Linha de base** | Números de antes | No jogo, com os três addons atuais: memória (`/fh mem`), CPU via `C_AddOnProfiler` (macro abaixo), tempo de login e tamanho dos dados salvos. Serve para provar que o ForeverUI não ficou mais pesado |
| **0.3 Repositório e esqueleto** | Pasta `!ForeverUI`, TOC, `.luacheckrc` unificado, `.gitignore`, `tools/` | Histórico dos três preservado (C2). luacheck rodando com zero avisos desde o primeiro commit |
| **0.4 Núcleo** | `Core/*` | Ver tabela 3.1 |
| **0.5 Dados e migração** | `Core/Data`, `Core/Migrations`, `Core/Character` | Padrões, migrações versionadas (o esquema do Map, `ForeverMap/Core.lua:193-211`, como base), pontes, chave GUID e um formato de posição único `{point, relPoint, x, y, scale?, w?, h?}` |
| **0.6 Portar o Hub** | `Modules/*` | Trocar a infraestrutura pelo núcleo; tirar a convivência com Bagnon e afins (`IsModuleActive` por addon, `disableold`, `CONFLICTS`); passar os subcomandos para `/foui` |
| **0.7 Portar o Map** | `Modules/WorldMap`, `Minimap`, `Pins`..., `Data/` | Trocar `_G.ForeverHub:IsModuleActive("mover")` (`ForeverMap/MapFrame.lua:17-20`), `_G.ForeverHub.Chat:OpenCopy` e a adoção dos botões por nome global por chamadas internas; dividir o `Minimap.lua` de 1686 linhas |
| **0.8 Portar o Groups** | `Modules/Groups` | Trocar o barramento e o `Defer`; manter o atalho de teclado (`Bindings.xml`) |
| **0.9 Opções provisórias** | Uma categoria raiz "ForeverUI" em Opções > AddOns com as páginas atuais como subcategorias | As páginas atuais continuam até a fase 2 |
| **0.10 Pontes e troca** | Pastas-ponte e as originais arquivadas | Ver C1 |
| **0.11 Verificação** | Checklist da 0.1 completo no jogo, luacheck limpo, números da 0.2 comparados | Critério de pronto abaixo |

### 3.1 Serviços do núcleo: de onde vem cada um

| Serviço | Base | Evolução |
|---|---|---|
| Eventos | Hub (`!ForeverHub/Core.lua:17-81`, isolamento por handler) | Ignorar em silêncio eventos que o cliente não tem (como o Map faz, `ForeverMap/Core.lua:33-52`) |
| Mensagens internas | Map/Groups `On`/`Fire` | Com isolamento de erro |
| Fila fora de combate | Hub `RunOutOfCombat` (`!ForeverHub/Core.lua:129-144`) | Uma fila só para todo o addon |
| Tempo | Hub `Defer` → `NextFrame`; Map/Groups → `After` | Nomes distintos, sem ambiguidade |
| Erros | Hub `Errors/Grabber.lua`, como **primeiro arquivo do TOC** | Sem mudança de comportamento |
| Tradução | Os três | Metatabela com **fallback para o inglês** (hoje uma chave ausente vira `nil`); corrigir o texto em português dentro da tabela inglesa do Glow (`Glow/Locale.lua:9-10`); os 21 textos de ajuda de comando passam para o `L` |
| Valores secretos | `ns.issecret` (Map), `ns.Readable` (Groups), testes soltos (Hub) | Uma função só, `ns.Readable(v)`, e `ns.IsSecret(v)` |
| Personagem | — | GUID, nome completo, reino, classe, facção |
| Checagem de carga | Ideia do FlareUI (`LoadCheck.lua`) | Avisa se um `/reload` pegou uma atualização pela metade |
| Comandos | Hub `RegisterCommand` | `/foui` com ajuda traduzida e subcomandos dos três |
| Medição | Hub `/fh mem` | Mais `/foui perf` com `C_AddOnProfiler` (picos, média, combate e fora de combate) |
| Recarregar | — | Botão seguro com `/reload` (R1 do levantamento); necessário já na 0.9 |
| `Print` | Os três | Um prefixo só: `ForeverUI:` com "Forever" em ciano |

### 3.2 Macro para a linha de base (passo 0.2)

```
/run local m=Enum.AddOnProfilerMetric for _,a in ipairs({"!ForeverHub","ForeverMap","ForeverGroups"}) do print(a, ("média %.3f ms  pico %.1f ms"):format(C_AddOnProfiler.GetAddOnMetric(a,m.RecentAverageTime), C_AddOnProfiler.GetAddOnMetric(a,m.PeakTime))) end
```

Rodar em três situações: parado numa cidade, em combate e com o mapa aberto. Os nomes exatos das métricas precisam ser confirmados no jogo; o FlareUI usa `Enum.AddOnProfilerMetric` (`FlareUI/Perf.lua:26-27`).

### 3.3 Critério de pronto da fase 0

1. Todas as linhas do `FUNCIONALIDADES.md` testadas no jogo e funcionando como antes.
2. Dados migrados nos seis personagens, sem perda: bolsas e banco dos outros personagens, ouro, posições, opções, voos, mensagens do Groups.
3. Zero erros no capturador durante uma sessão normal (cidade, combate, masmorra, mapa, bolsas, banco, correio, vendedor, procurar grupo).
4. Zero avisos de "AddOn bloqueado" em combate.
5. Memória e CPU iguais ou menores que a soma dos três da linha de base.
6. luacheck com zero avisos.

## 4. Fases seguintes (resumo)

| Fase | Entrega | Observação |
|---|---|---|
| **1. Sistema de design** | Tokens (cores, fontes, espaçamentos, bordas, sons), arte própria, biblioteca de widgets **completa** (incluindo número livre, cor e texto, que faltam no FlareUI), página de amostras | Nenhuma janela migrada ainda, só a fundação visual |
| **2. Configurações e lançador** | Janela própria de opções (declarativa, com busca, prévia sem gravar, recarregar inteligente, reset por seção), página-ponte em Opções > AddOns, **um** botão de minimapa e **uma** entrada no compartimento, atalho de teclado e perfis com exportar e importar | Unifica as três páginas de opções e os três lançadores |
| **3. Janelas** | Bolsas, banco, erros, reabastecer, copiar chat, Brilho, guia e lista de compras de profissões, janela do Groups e painéis do mapa no novo visual | Cada janela passa pelo checklist antes e depois |
| **4. Interface da Blizzard** | Dicas, chat (o ChatSkin atual evoluído), minimapa (pele do Map mais botões do Hub e do Groups unificados), mapa-múndi, menus | Medir taint em combate e em instância |
| **5. Expansão (opcional)** | XP e status, barras de ação, quadros de unidade, conforme decidir | **Sem menu radial** |

## 5. Riscos específicos da fusão

| Risco | Mitigação |
|---|---|
| **Perder dados na migração** | Pontes de só leitura; tabelas antigas intocadas; marca por fonte e por personagem; `/foui migrate` para conferir |
| **Regressão escondida** ao mexer em 33 mil linhas de uma vez | A fase 0 não muda o visual; checklist da 0.1; portar um addon por vez (Hub → Map → Groups), com teste no jogo entre cada um |
| **Ordem de carga** (o Map dependia do Hub carregar antes) | Ordem explícita no TOC; o núcleo antes de tudo; `OnLogin` para o que depende de outros módulos |
| **Custo de carga** com tudo sempre carregado (os dados do Map têm 676 KB) | Aceitável, porque você usa os três. Se a linha de base mostrar peso, os dados do mapa podem carregar só quando o mapa abrir pela primeira vez |
| **Teste só no jogo** (eu não consigo rodar o cliente) | Commits pequenos, luacheck a cada passo e roteiro de teste claro para você executar |

## 6. Pontos a confirmar antes de começar

| # | Ponto | Proposta |
|---|---|---|
| **C1** | O que fazer com as pastas atuais em `AddOns` | Mover as três para fora do jogo (por exemplo `_forever_\_arquivo\`, com o `.git` junto) e criar no lugar as pastas-ponte só com o TOC. Nada é apagado |
| **C2** | Histórico do git | Novo repositório `!ForeverUI` com o histórico dos três trazido por `git subtree` (cada um na sua pasta de módulo), para o `git log` e o `blame` continuarem funcionando |
| **C3** | Comandos antigos | Só `/foui` e `/way`. Os antigos (`/fh`, `/fmap`, `/fg`) saem; o atalho de teclado do Groups continua |
| **C4** | `tools/lint.ps1` aparece apagado nos três repositórios, sem commit | Se foi de propósito, uso o `luacheck.exe` direto; se não, restauro uma versão única no ForeverUI |

## 7. Andamento da fase 0 (15/11/2026)

**Feito (no código, sem teste no jogo ainda):**
- Repositório `!ForeverUI` com o histórico completo dos três (`git subtree`); o código antigo está em `_forever_\_arquivo\` com o `.git`.
- Núcleo (`Core/`): eventos com isolamento por handler, fila fora de combate, `NextFrame`/`After`, domínios, `/foui`, raiz das opções (abre depois do combate), medição de memória, checagem de carga e dados salvos com a migração pelas pontes.
- Os três viraram domínios (`F.Hub`, `F.Map`, `F.Groups`); cada arquivo mudou só o cabeçalho.
- Removida a convivência com Bagnon, BlizzMove, BugSack, Leatrix, DisenchantBuddy e Lueur.
- Uma entrada no compartimento; uma categoria nas opções; comandos `/foui`, `/foui map`, `/foui groups`, `/way`; ajudas dos comandos traduzidas.
- Pontes `!ForeverHub`, `ForeverMap` e `ForeverGroups` (só TOC, `LoadOnDemand`).
- luacheck: 0 avisos nos 103 arquivos. Inventário em [FUNCIONALIDADES.md](FUNCIONALIDADES.md).

**Mudanças em relação ao plano (e por quê):**
- **Pastas por origem (`Hub/`, `Map/`, `Groups/`) na fase 0, não por função.** Mover arquivos agora não traz ganho e aumenta o risco; cada parte é reorganizada quando for redesenhada (fases 2 a 4).
- **Chave GUID nos dados dos outros personagens foi para a fase 3** (bolsas). Ela mexe na lógica dos dados de bolsas, banco, ouro e correio, e o problema já existia antes da fusão.
- **Divisão do `Map/Minimap.lua` (1686 linhas) foi para a fase 4** (minimapa), junto com a unificação dos botões.
- **Tradução:** sem metatabela que devolve a chave. O inglês já é a base de cada tabela (o português só substitui), e o `Plural` do Hub depende de uma chave ausente dar `nil`.
- **Nomes de frames, da tecla e dos links do chat mantidos** (`ForeverHubInventory`, `FOREVERGROUPS_TOGGLE`, `addon:ForeverHub:...`), para posições salvas, a tecla e o histórico do chat continuarem valendo.
- **Linha de base (0.2) não foi medida antes da troca.** Para medir, basta trocar temporariamente as pastas do `_arquivo` de volta (desligando o ForeverUI).

**Falta para fechar a fase 0:** o teste no jogo (checklist de `FUNCIONALIDADES.md`, incluindo a seção "Mudanças da fase 0") e a medição de memória e CPU.

**Teste no jogo da fase 0 (15/11/2026):** migração confirmada pelo usuário (`/foui migrate`: conta e personagem trazidos nas três partes). Fase 0 fechada.

## 8. Andamento da fase 1: sistema de design (15/11/2026)

**Feito (no código; falta conferir no jogo pela galeria `/foui ui`):**
- `Theme/Tokens.lua`: cores, espaços, tamanhos, cortes da arte e sons, com `T.RGBA`, `T.Hex`, `T.Paint`, `T.Play`.
- `Theme/Fonts.lua`: 8 fontes próprias com a fonte do jogo (nenhuma fonte da Blizzard alterada).
- `Theme/Media` (gerada por `tools/make_ui_media.py`): caixa arredondada e filete (nine-slice), sombra, ícones de traço, círculo, anel e luz.
- `Theme/Skin.lua`: caixa com estilos por estado, janela (sombra, degradê, filete dourado), linha de 1 pixel, ícone e halo.
- `Widgets/`: janela, botão (padrão, principal, discreto), botão de ícone, caixa de marcar, grupo de opções, controle deslizante com número livre, campo de texto e busca, menu suspenso (o do jogo com a nossa caixa), seletor de cor, abas, navegação lateral, lista reciclada, área com rolagem, cabeçalho, separador, nota, cartão, barra de progresso, diálogo próprio e empilhador.
- Galeria `/foui ui` com todos os widgets e estados e uma linha que mostra cada mudança.
- [DESIGN.md](DESIGN.md): princípios, tokens, arte, widgets e regras.
- luacheck: 0 avisos em 119 arquivos.

**Decisões:** botão principal dourado (ação da janela) e ciano só para estado (marcado, selecionado, foco); diálogo próprio em vez do `StaticPopup`; nenhum controle seguro na biblioteca.

## 9. Andamento da fase 2: opções e lançador (15/11/2026)

**Conferido no jogo antes de começar:** a galeria da fase 1. Ajustes feitos a partir das capturas: barra de rolagem no nosso visual, caixa marcada e desligada visível, textos da galeria em português e filetes alinhados.

**Feito (no código; falta testar no jogo, roteiro em [FUNCIONALIDADES.md](FUNCIONALIDADES.md), seção "Mudanças da fase 2"):**
- `Settings/Registry.lua`: registro declarativo. Cada parte declara as páginas no próprio arquivo (`Hub/Options.lua`, `Map/Settings.lua`, `Groups/Settings.lua`) com linhas `Check`, `Slider`, `Choice`, `Input`, `Button`, `Note`, `Custom`, ligadas por caminho ao dado salvo (`"bags.columns"`). Dali saem a busca, o restaurar, o aviso de recarregar e os perfis.
- `Settings/Panel.lua`: a janela (940×660) com busca, navegação por grupos, página com duas colunas, dica com o valor padrão, restaurar por seção, faixa de recarregar e cobertura em combate.
- `Core/Reload.lua`: o recarregar com botão seguro sobreposto (a técnica do FlareUI), porque `ReloadUI` é protegido neste cliente. O botão antigo das opções chamava `C_UI.Reload` direto.
- `Settings/Profiles.lua`: perfis salvos, exportar e importar (`FOUI1:` + Base64 + Deflate + CBOR, com o codificador do jogo), restaurar tudo.
- `Settings/Bridge.lua`: uma página em Opções > AddOns que abre a janela. As subpáginas antigas saíram.
- `Settings/General.lua`: botão do minimapa, partes com estado, comandos e créditos.
- `Launcher/Launcher.lua`: um botão no minimapa e uma entrada no menu de addons, no lugar dos dois botões e das três entradas; tecla "Abrir ou fechar as opções".
- Widgets: títulos de grupo na navegação lateral, `parse` no controle deslizante, texto selecionado e sem limite no diálogo, aviso de movimento na janela, barras de rolagem que só aparecem quando há o que rolar.
- luacheck: 0 avisos em 123 arquivos.

**Mudanças em relação ao plano (e por quê):**
- **Sem a terceira coluna de informação do FlareUI.** As opções são quase todas caixas de marcar com texto curto, e a coluna tiraria largura da página. A descrição, o aviso de recarregar e o valor padrão ficam na dica de cada opção.
- **"Prévia sem gravar" virou aplicação ao vivo.** As opções já valem na hora. Os controles deslizantes de efeito leve (tamanhos e transparências do mapa e do minimapa) aplicam enquanto arrastam; os pesados (bolsas, brilho) aplicam ao soltar. Um "desfazer" é o restaurar da seção.
- **Perfis são cópias com nome das opções da conta**, não um perfil ativo por personagem. As opções sempre foram da conta, e trocar isso exigiria separar opções de dados em todos os módulos. Os perfis servem para alternar configurações e levá-las a outro computador.
- **A janela abre em combate** com a página coberta, em vez de esperar o fim da luta. Navegar e procurar continua possível; mudar não.
- **Cliques do lançador:** clique abre o procurar grupo (a janela mais usada), clique direito abre um menu com todas as janelas e as opções, Shift+clique abre as opções. Antes eram três lançadores com cliques diferentes.
- **Os botões do minimapa** (do Hub e do Groups) viraram um só nesta fase, e não na 4. O lançador único pedia isso, e o minimapa quadrado do Mapa já tinha um lugar para ele.

## 10. Andamento da fase 3: janelas e chave dos personagens (15/11/2026)

**Conferido no jogo antes de começar:** as páginas de opções da fase 2 (capturas aprovadas pelo usuário).

**Feito (no código; falta testar no jogo, roteiro em [FUNCIONALIDADES.md](FUNCIONALIDADES.md), seções "Mudanças da fase 3"):**
- `Hub/Widgets.lua` virou um adaptador: a mesma API de antes (`CreateWindow`, `CreateButton`, `CreateCheck`...) desenhada com o sistema de design.
- Janelas no novo visual: bolsas e banco (com os espaços dos itens), reabastecer, erros, copiar chat, lista de compras e guia de profissões, linhas de XP e desempenho, brilho dos objetos, procurar grupo (com trilho de ícones, abas próprias e o diálogo próprio para salvar filtro) e os controles e painéis do mapa.
- `Core/Character.lua`: os dados de cada personagem passam a ser guardados pelo GUID. Antes, o primeiro nome deixava dois personagens com o mesmo nome escreverem um por cima do outro. Cada personagem adota os próprios dados antigos no login, com prova de dono (classe, ouro, equipamento) e um registro de quem adotou cada nome antigo. Nada é apagado: o que não é dele fica como "(dados antigos)".
- Botões passam a responder só ao clique esquerdo (`opts.rightClick` para os que usam o direito), para um clique direito não limpar nem comprar por engano.
- Feito por agentes em paralelo, cada um com seus arquivos, e validado por três revisores independentes (janelas do Hub, procurar grupo e mapa, migração de dados). Os achados procedentes foram corrigidos.
- luacheck: 0 avisos em 124 arquivos.

**Mudanças em relação ao plano (e por quê):**
- **Os campos de busca das bolsas perderam o nome global** (`ForeverHubInventorySearch`, `ForeverHubBankSearch`). Nada os usava; o campo do tema não tem nome.
- **O procurar grupo tem altura mínima de 620** (era 600), para os filtros caberem com todas as seções abertas.
- **A aba própria do procurar grupo no painel da Blizzard** continua no visual do jogo, porque fica dentro de uma janela da Blizzard.

## 11. Andamento da fase 4: interface do jogo (15/11/2026)

**Feito (no código; falta testar no jogo, roteiro em [FUNCIONALIDADES.md](FUNCIONALIDADES.md), seção "Mudanças da fase 4"):**
- `Blizzard/`: pasta nova com o que os visuais do jogo dividem (`Core.lua`: opções e regras) e três visuais: dicas (filete na cor da qualidade, nome na cor da classe), moldura do mapa-múndi e menus do jogo. Página nova **Visual do jogo**.
- Chat (`Hub/ChatSkin.lua`, `Hub/ChatBar.lua`): caixas, abas, caixa de digitar e barra de canais com o sistema de design, sem `BackdropTemplate` e sem cores soltas. A caixa da janela segue a opacidade escolhida, com piso de 0,4; ao digitar, o filete tem a cor do canal, como antes.
- Minimapa: `Map/Minimap.lua` (1679 linhas) dividido em `Map/Minimap/` (Core, Pins, Zoom, Buttons, Info, de 328 a 421 linhas cada), com a mesma API e a mesma ordem de início; moldura dourada e caixas do tema.
- Validação: os visuais do jogo foram conferidos contra o código da Blizzard **deste cliente**, extraído com `tools/game/casc.py` (build 1.60.1.70938, família Mainline com arquivos "Camelot"). Revisores corrigiram oito defeitos antes do commit: cinco nos menus e no mapa-múndi, a aba piscando no chat, a caixa do minimapa escondido e o piso de opacidade.
- luacheck: 0 avisos em 132 arquivos.

**Mudanças em relação ao plano (e por quê):**
- **Os visuais só mexem na aparência.** Transparência e cor de texturas e fontes, mais frames nossos por trás. Nunca `SetScript`, `Hide`, `SetPoint` ou campos nos frames do jogo, para não espalhar "taint" em combate. Por isso desligar um visual pede recarregar.
- **Menus antigos (`UIDropDownMenu`)** não foram vestidos, porque o jogo usa o sistema novo de menus. As linhas dos menus (texto, marcas, destaque) continuam as do jogo.
- **As fontes das dicas** não mudaram: a fonte do tema é a mesma Friz do jogo, e trocá-la exigiria alterar objetos de fonte globais.

## 12. Andamento da fase 5: HUD, barras de ação e medição (15/11/2026)

O plano deixava a fase 5 em aberto ("conforme decidir", sem menu radial). Escolhi três itens de baixo risco que cumprem decisões já tomadas:
- **HUD no Modo de Edição do jogo** (`Layout/EditMode.lua`, `F.HUD`): enquanto o Modo de Edição está aberto, a linha de XP, a de desempenho e os lembretes ganham caixas para arrastar (grade de 8 px, clique direito volta ao lugar padrão). As posições ficam onde já ficavam. `/foui hud` e o botão em Opções > Geral fazem o mesmo sem o Modo de Edição. Nada se move em combate.
- **Botões de ação no visual do ForeverUI** (`Blizzard/ActionBars.lua`, opção em Visual do jogo): ícone recortado, moldura escura arredondada, brilhos em ciano e dourado, textos na fonte numérica. Só aparência, conferida contra o código das barras deste cliente.
- **`/foui cpu`** (`Core/Profiler.lua`): CPU do ForeverUI pelo `C_AddOnProfiler` (agora, média, pico, quadros acima de 5/10/50/100 ms, parte do jogo e dos addons) e memória. Era a medição pendente desde a fase 0.

**Fora, de propósito:** quadros de unidade e barras de ação próprias. Elas substituem peças protegidas do jogo e pedem decisão do usuário antes.

**Validação:** revisor independente com o código da Blizzard deste cliente; checagem geral do TOC (135 arquivos, todos presentes e listados). luacheck: 0 avisos.

## 13. Ajustes depois do teste das fases 3 a 5 (15/11/2026)

O usuário testou as fases 3 a 5 e mandou capturas com oito pedidos. Todos feitos no código; falta testar no jogo (roteiro em [FUNCIONALIDADES.md](FUNCIONALIDADES.md), seção "Ajustes depois do teste das fases 3 a 5").

- **Botões do minimapa** (`Launcher/Launcher.lua`): voltam os três, cada um com seu trabalho: opções (mochila), erros (besouro) e procurar grupo (portal), com as contagens nos dois últimos. O menu de addons do jogo abre as opções. Isto desfaz a escolha da fase 2 de um lançador só, que abria o procurar grupo.
- **Ícones da janela de bolsas**: os pintados do addon; a vassoura de "ordenar" foi desenhada no mesmo estilo por `tools/make_tool_icons.py`.
- **Visual do jogo** (`Blizzard/`): fundo dos botões de ação translúcido com opacidade ajustável; barras de XP e reputação (`StatusBars.lua`); bolsas e micromenu do HUD (`HudBars.lua`); janela do mapa-múndi alinhada (caminho, busca, filtro, fechar e maximizar).
- **Chat**: caixa de digitar sempre visível (o jogo a deixava a 35% e a nossa caixa herdava) e as quatro caixas na mesma família de filete.
- **Quadros de unidade** (`UnitFrames/`, página **Quadros de unidade**): personagem, ajudante, alvo, alvo do alvo, foco e alvo do foco próprios, no estilo da referência do usuário (FlareUI): retrato no anel de bronze do jogo, disco do nível, placa do tema com vida e mana, auras e lançamento do alvo e do foco, combo, totens, felicidade do ajudante. Código adaptado do FlareUI (licença MIT, aviso em `UnitFrames/LICENSE-FlareUI.txt`), sem a arte dele. Os quadros do jogo ficam guardados escondidos; desligar o módulo os traz de volta depois de recarregar.

**Decisão tomada com o pedido:** os quadros de unidade (deixados de fora na fase 5) passam a existir, porque o usuário pediu com uma referência. Ficaram de fora: verificação de prontidão, auras do ajudante, previsão de cura, número do grupo em raide, texto de dano no retrato e o piscar de pouca vida.

**Validação:** quatro agentes escreveram (cada um com seus arquivos) e cinco revisores independentes leram o código contra o da Blizzard deste cliente. Os achados procedentes foram corrigidos antes do commit, entre eles: auras de outros jogadores que nunca apareceriam, totens que podiam sumir e espalhar "taint" pelo Modo de Edição, canalização interrompida sem aviso, menu do alvo no modo controle, lembrete do chat por cima de texto não enviado, caixas fora da área de clique no mapa. luacheck: 0 avisos.

## 14. Segunda rodada de ajustes (15/11/2026)

Feito no código; falta testar no jogo (roteiro R7 em [FUNCIONALIDADES.md](FUNCIONALIDADES.md)).
- **Posição das dicas** (Hub/Tooltips.lua): opção fixa (padrão) ou junto ao mouse, por um gancho em `GameTooltip_SetDefaultAnchor`; as dicas próprias que antes seguiam o mouse sempre (links do chat, áreas de missão) passaram a usar a âncora padrão, para obedecer à mesma opção.
- **Banco**: os botões de texto do rodapé viraram botões de ícone pintado.
- **Botão de sair do voo/veículo** (`Blizzard/VehicleLeave.lua`): no visual do tema, só textura.
- **Minimapa em lugares fechados**: este cliente não deixa trocar os ícones do minimapa do jogo (não há `Minimap:SetBlipTexture`; são atlas do motor). Como já era feito com os mestres de voo, o rastreamento desses serviços no jogo fica desligado e os nossos pinos são desenhados também no minimapa do jogo; o que o jogador escolhe no menu de rastreamento fica guardado à parte. Ervas, minérios e peixes (magias de rastreamento) continuam com os ícones do jogo: as posições deles não chegam aos addons.
- **Coordenadas no mapa-múndi**: estavam desligadas por engano (o jogo deste cliente não as mostra); agora ligadas e no visual do tema.
- Ícones novos pedidos por prompt (`temp/prompts/icons/04-hud-icons.md`); até lá, provisórios.

## 15. Terceira rodada de ajustes (15/11/2026)

Feito no código; falta testar no jogo (roteiro R8 em [FUNCIONALIDADES.md](FUNCIONALIDADES.md)).
- **Quadros de unidade**: barras começam sob o retrato (sem cunha escura); números na fonte numérica com contorno, percentual dourado.
- **Missões no mapa**: uma seleção só, a mesma do jogo (a missão "super acompanhada"): clicar no pino seleciona e rola a lista até ela; a lista aponta o pino e a área. Acompanhar passou para Shift+clique.
- **Mapa**: o caminho afastado 10 px da borda.
- **Grimório** (`Blizzard/SpellBook.lua`): a janela `PlayerSpellsFrame` (Blizzard_PlayerSpells, arquivos Camelot) no visual do tema; vale também para a aba de talentos, que fica na mesma janela. Ícones das passivas ficam quadrados como os outros.
- **Cursores** (`Blizzard/Cursor.lua`, experimental): o addon descobre qual cursor o jogo escolheu e põe o nosso ícone por cima (`SetCursor`); falta ver no jogo se o cliente aceita a imagem do addon.

## 16. Quarta rodada de ajustes (15/11/2026)

Feito no código; falta testar no jogo (roteiro R9 em [FUNCIONALIDADES.md](FUNCIONALIDADES.md)).
- **Quadros de unidade**: o borrado vinha da fonte numérica fina com contorno e sombra em 8-9 px de tela; nome e números passaram à fonte principal com sombra. Espadas de combate cabem no disco do nível.
- **Janelas do jogo**: base comum `Blizzard/Window.lua` (corpo, título, botões, caixas de ícone e de item com a cor da qualidade, barra de rolagem, caixa de marcar), usada pelo grimório, pela janela do personagem (`Character.lua`: as seis abas da versão Camelot) e pela de saque (`Loot.lua`).
- **Barras**: todas as barras de ação no tema, inclusive totens (`TotemBar.lua`, filete na cor do elemento), possessão, veículo, botão extra, listas suspensas e a arte da barra principal.

## 17. Quinta rodada de ajustes (15/11/2026)

Feito no código; falta testar no jogo (roteiro R10 em [FUNCIONALIDADES.md](FUNCIONALIDADES.md)).
- **Mapa**: áreas de missão redesenhadas depois da nova escala, a cada quadro do zoom (antes: no máximo 10 vezes por segundo e com a escala anterior); pinos de tipos diferentes afastados; nível nas dicas.
- **Grimório**: textos, título e paginação alinhados. A quantidade de magias por página continua a do jogo: a disposição lê alturas de modelo e campos próprios, e alterá-los pelo addon contaminaria o lançar magias pelo grimório.
- **Quadros de unidade**: cura chegando, custo da magia, ameaça mais visível no personagem e % de ameaça no alvo/foco (APIs que o FlareUI usa neste cliente).
- **Barras** (`Blizzard/CastBars.lua`): barra de lançamento e as de ataque da arma (`Blizzard_SwingTimer`, exclusivo Camelot) no tema; XP e reputação com preenchimento e divisões nossos, recortados dentro das pontas arredondadas.

## 18. Sexta e sétima rodadas de ajustes (15/11/2026)

Feito no código; falta testar no jogo (roteiro R11 em [FUNCIONALIDADES.md](FUNCIONALIDADES.md)).
- **Janela do personagem** alinhada nos dois estados; **abas** com borda e grudadas (peça comum em `Blizzard/Window.lua`). Menores e grudadas ao mesmo tempo não dá: a área de clique e o passo entre as abas são do jogo, e caixas grudadas precisam ter o tamanho do passo.
- **Mapa**: zoom no cursor; seguir o personagem para quando o jogador assume o mapa.
- **Grimório**: ícones e textos maiores e um cartão em volta das páginas; o espaçamento entre linhas continua o do jogo (mexer nele bloqueia lançar pelo grimório; a escala da janela é do gerenciador de painéis do jogo).
- **Minimapa**: as áreas de missão não somem mais quando o jogo move os dados das áreas para o mapa dele (esfolar, rajadas do registro).
- **Visual do jogo**: placas de identificação (`Nameplates.lua`), lista de missões lateral (`ObjectiveTracker.lua`), buffs e debuffs (`Auras.lua`, também nas auras dos quadros de unidade).
- Correção: "Font not set" no exemplo do quadro do ajudante no Modo de Edição.
