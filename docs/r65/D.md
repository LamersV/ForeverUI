# R65, agente D: Hub (HUB-07, HUB-09, contador da pesca)

Nada testado no jogo. `tools\bin\luacheck.exe . -q`: 0 warnings / 0 errors (282 arquivos). `python -I tools/check_strings.py`: 1680 chaves, 0 defined twice.

## 1. HUB-09: `Hub/Glow/Glow.lua` dividido (só movimento de código)

O arquivo de 1.719 linhas virou seis, todos em `Hub/Glow/`:

| Arquivo | Linhas | Conteúdo (linhas do Glow.lua antigo) |
|---|---|---|
| `Core.lua` (novo) | 223 | Cria o módulo `Glow`, categorias, ícones, `LIMITS`, `LOOK`, fontes, `ns.defaults.glow`, `Ask`/`Clamp`/`Fold`, getters (`Look`, `Get`, `GetColor`...), `OnChange`/`Notify`, as tabelas `state` e `current` (41-176, 220-227, 845) |
| `CVars.lua` (novo) | 106 | As configurações de alvo suave do jogo (179-310), já reescritas sobre `CVars:Hold` (item 2) |
| `Classify.lua` (novo) | 392 | O que é o objeto: cursor, missões, dica, baús, perícia, estado (313-676) |
| `Label.lua` (novo) | 129 | Nome e ícone acima da luz, `Glow.NewLabel` (726-839) |
| `Silhouette.lua` (novo) | 148 | A luz passando atrás do personagem (908-1030) |
| `Glow.lua` | 878 | Alvo e placa, a luz no alvo, decisão, driver, API de opções, ignorados, tecla de interagir, ciclo do módulo |

- **Como as partes conversam:** `Glow.shared` (local `G`, criado no `Core.lua`) é a tabela interna do Brilho (não é API: janela e prévia continuam usando os métodos de `Glow`). `ns.db.glow` chega a cada arquivo por `G.OnData(func)`, chamado de `Glow:OnInitialize` via `G.OpenData(db)`. Duas referências "para trás" resolvidas na hora da chamada: `G.Evaluate` (o `ApplyCVars` chama depois de segurar as CVars) e `G.glow` (a luz criada no `Attach`, que a silhueta recorta).
- Conferido por script: toda linha de código do arquivo antigo está num dos novos, menos as linhas de CVar trocadas de propósito no item 2.
- **Strings:** `Hub/Glow/Locale.lua` saiu (apagado e tirado do TOC). As 167 chaves `GLOW_*` foram para `F.AddStrings` nos arquivos que as usam, uma chave por linha (o `check_strings.py` só pega a primeira chave de cada linha): `Core.lua` (`GLOW_CAT_*`), `Silhouette.lua` (`GLOW_FAIL_MASK`), `Glow.lua` (depuração, status, ignorar, tecla), `Preview.lua` (`GLOW_STATE_*`, `GLOW_SAMPLE_*`, `GLOW_PREVIEW_*`) e `Window.lua` (o resto, mais `GLOW_OPEN`, `GLOW_OPEN_TIP` e `GLOW_SECTION_HINT`, que as opções usam). Nos arquivos do Brilho, `L = F.L`; as chaves do `Hub/Locale.lua` são lidas por `ns.L.X` (`CMD_GLOW`, `OPT_QUEST_MOBS*`, `OPT_SPARKLE_QUEST*`). `Hub/Options.lua:263-264` passou a ler `F.L.GLOW_*`. O `Hub/Locale.lua` não foi tocado.
- **TOC:** sai `Hub\Glow\Locale.lua`. Entre `Effects.lua` e `Glow.lua` entram `Core.lua`, `CVars.lua`, `Classify.lua`, `Label.lua` e `Silhouette.lua`.

## 2. HUB-07: CVar segurada por dono (`Hub/CVars.lua:262-450`)

- **API:**
  - `CVars:Hold(dono, nome, valor)` devolve false se o cliente não tem a CVar.
  - `CVars:Release(dono[, nome])`: sem nome, solta tudo o que o dono segura.
  - `CVars:PlayerValue(nome)` devolve o valor do jogador e se está segurada.
  - `CVars:Leftover(nome, doJogador[, nosso])` adota dados de uma versão antiga.
- **Regras:**
  - O valor do jogador é guardado na primeira posse.
  - Com vários donos vale o da posse mais recente. Quando um dono solta, volta o valor do que restou por cima.
  - Quando o último solta, o valor do jogador volta, a não ser que o valor atual já não seja o nosso.
  - Em todo `PLAYER_LOGOUT` (`GiveBack`, `/reload` incluído) tudo volta. Os donos seguram de novo no login.
  - `ns.db.cvarHolds` guarda `{player, held}` e sobrevive a um crash. No login seguinte, `SettleLeftovers` (`CVars:OnLogin`) devolve o que ninguém segurou de novo, se o cliente ainda tem o nosso valor.
- **Escritas de outros:** uma escrita de outro numa CVar segurada (opções do jogo, preset, outro addon, dados da conta) vira o novo valor do jogador, e o nosso é regravado no quadro seguinte. Ela é detectada pelos ganchos `SetCVar` que já existiam e pelo `CVAR_UPDATE`.
- **Nossas escritas:** são marcadas com o mesmo `writing` do módulo, e assim nem o gancho nem a adoção das opções as tomam pelo jogador. Isso resolve a raiz do HUB-02.
- **Combate:** CVar segura (`C_CVar.GetCVarInfo` → `isSecure`; desconhecida conta como segura) espera o fim do combate (`ns:RunOutOfCombat`). No logout em combate ela fica para o próximo login.
- **Convivência com as opções gráficas:**
  - O `Write` das opções (`:159`) e o `Reset` (`:185`) numa CVar segurada só trocam o valor a devolver, sem gravar.
  - O `ApplyAll` passa pelo mesmo `Write`.
  - Assim um preset não derruba o valor segurado.
- **Donos migrados:**
  - **Brilho** (`Hub/Glow/CVars.lua`):
    - O dono é `"glow"`.
    - Saíram `WriteCVar`, `written`, `writing`, `SameValue`, `LooksApplied`, `ReturnCVars`, o trecho de CVars do `CVAR_UPDATE` (ficou só o do campo de visão da silhueta) e a devolução do `PLAYER_LOGOUT`.
    - Dados antigos (`db.savedCVars`/`db.cvarsReturned`, também os do Sparkles antigo via `Migrate`) viram `Leftover` em `G.AdoptSaved()` e são apagados.
    - `/foui glow status` mostra entre parênteses o valor do jogador quando a CVar está segurada.
  - **Pesca** (`Hub/Fishing.lua:303-340`):
    - O dono é `"fishing"`.
    - `SoundUp`/`SoundBack` seguram e soltam. A música é reiniciada quando o volume volta do silêncio (antes/depois do `Release`).
    - Saiu o `PLAYER_LOGOUT` próprio e o desvio `IsManaged`.
    - `ns.db.fishingVolumes` antigo vira `Leftover` (`:710-717`).
  - **Sparkles** (`Hub/Sparkles.lua`):
    - O dono é `"sparkles"`. Desligar a opção ou o módulo **devolve o valor do jogador** (antes gravava 0 e nunca devolvia).
    - O aviso "reinicie o jogo" só aparece se esse valor for 0.
    - Migração única (`holdMigrated`, `:56-58`): a versão antiga deixou 1 em todo mundo sem guardar nada, então o "valor do jogador" assumido é 0.
- **Ficou para o outro agente:** `Map/MapFrame.lua` e `Map/QuestLog.lua` não foram tocados. Para migrar: `F.Hub.CVars:Hold("map", nome, valor)` / `:Release("map")`, de qualquer `OnLogin` (o `holds` existe desde o `OnInitialize` do Hub).

## 3. Contador da pesca (`Hub/Fishing.lua:392-655`)

- **Painel:** pequeno, no visual dos quadros do HUD (`Skin.Box` "card" com a borda do Desempenho/Experiência). Tem o ícone da magia Pesca, "Pesca" e a linha "Peixes N · Lances N · N/h".
  - Aparece no lance (`CountCast`, chamado de `LineStarted`) e na fisgada.
  - Some `COUNTER_IDLE` = 3 min depois da última atividade.
  - Arrasta com o esquerdo, e o clique direito zera a sessão.
  - Registrado no `F.HUD` (chave `ForeverUIFishingCounter`, posição em `automation.positions`, padrão à direita do aviso "A linha voltou").
  - Nada roda entre eventos: sem `OnUpdate` e sem ticker.
- **Fisgada:** `IsFishingLoot()` no `LOOT_READY`/`LOOT_OPENED`, contada uma vez por janela de saque (zerada no `LOOT_CLOSED`). Lê os itens pelo `GetLootSlotLink`/`GetLootSlotInfo` (moedas e moedas especiais não entram). Cardumes passam pelo mesmo caminho.
- **Sessão:** `lances`, `peixes`, `tempo pescando`, `itens`.
  - Os peixes/hora usam só o tempo pescando: intervalos de até 60 s entre lance e fisgada, sem as pausas. Aparecem depois de 1 min.
  - Recomeça sozinha após 30 min sem pescar, no clique direito ou no botão das opções.
  - Fica gravada por personagem, então sobrevive ao `/reload`.
- **Por personagem e zona:** `ns.db.fishingLog[GUID].zones[nome da zona]` = `{catches, items = {itemID → qtd}}` (`F:CharData`, zona por `GetRealZoneText`, como `Characters.lua`/`Encounters.lua`).
- **Dica:**
  - "Esta sessão": peixes, lances, peixes por hora, tempo e os itens (ícone, nome na cor da qualidade, xN, até 10 e "...e mais N").
  - Depois "<Zona> (este personagem, todas as sessões)": peixes e itens.
  - Por fim a ajuda.
- **Opções** (`Hub/Options.lua:127-129`): "Contador da pesca" (padrão ligado, `automation.fishingCounter`) e o botão "Zerar a sessão de pesca".
- **Padrões novos** (`Hub/Core.lua:90`, `:160-161`): `automation.fishingCounter`, `cvarHolds`, `fishingLog`.

## Roteiro de teste no jogo

Arquivos novos: **reiniciar o jogo** (não basta `/reload`).

| ID | Onde | O que fazer e o que esperar | ✓ |
|---|---|---|---|
| R65-D-01 | Login | Reiniciar o jogo: nenhum erro, nenhum aviso "string ... defined twice" | ⬜ |
| R65-D-02 | Brilho | Chegar perto de um veio/erva/baú: a luz, o nome e o ícone aparecem como antes | ⬜ |
| R65-D-03 | Janela do brilho (`/foui glow`) | Todas as abas com rótulos e dicas em português; prévia 3D com legenda ("ao alcance"...) | ⬜ |
| R65-D-04 | Opções > Tela e brilho | "Abrir a janela do brilho" e a nota acima dele com texto (não vazio) | ⬜ |
| R65-D-05 | `/foui glow status` | Lista as CVars com o valor atual e, entre parênteses, o seu valor original | ⬜ |
| R65-D-06 | `/foui glow off` e `/console SoftTargetInteract` | Desligado: o valor volta ao seu (o de antes do addon); `/foui glow on` põe 3 de novo | ⬜ |
| R65-D-07 | `/reload` com o brilho ligado | Brilho funciona depois do reload; `/foui glow status` mostra os mesmos originais | ⬜ |
| R65-D-08 | Silhueta | Objeto atrás do personagem: a luz é recortada em volta dele como antes; "Mostrar a área" desenha o contorno | ⬜ |
| R65-D-09 | Som da pesca | Com "Realçar o som da pesca", lançar: volumes mudam; 4 s depois da linha voltar, voltam aos seus (música toca de novo) | ⬜ |
| R65-D-10 | HUB-02 | Deixar "Som em segundo plano" (Gráficos/Câmera) desligado, lançar e dar `/reload` com a linha na água: a opção continua desligada | ⬜ |
| R65-D-11 | Logout pescando | Sair do jogo com a linha na água; entrar com o addon desligado: volumes normais | ⬜ |
| R65-D-12 | Volume durante a pesca | Mudar o volume geral nas opções do jogo com a linha na água: volta ao da pesca na hora; depois da linha, fica o valor que você escolheu | ⬜ |
| R65-D-13 | Brilho de missão (Sparkles) | Desmarcar "brilho em itens de missão": aviso de reiniciar aparece (se o seu valor era desligado); marcar de novo: volta a brilhar | ⬜ |
| R65-D-14 | Contador | Lançar a linha: o painel "Pesca" aparece com Lances 1 | ⬜ |
| R65-D-15 | Contador | Pescar um peixe: Peixes 1; a dica lista o peixe com ícone e x1, em "Esta sessão" e na zona | ⬜ |
| R65-D-16 | Contador | Pescar alguns minutos: aparece "N/h" (antes de 1 min mostra "-") | ⬜ |
| R65-D-17 | Contador, cardume | Pescar num cardume: a fisgada conta igual | ⬜ |
| R65-D-18 | Contador | Linha que volta sem peixe: conta o lance, não o peixe | ⬜ |
| R65-D-19 | Contador | Parar de pescar: o painel some ~3 min depois | ⬜ |
| R65-D-20 | Contador | Clique direito no painel: "sessão de pesca zerada" no chat; Peixes/Lances 0; o total da zona na dica continua | ⬜ |
| R65-D-21 | Contador | `/reload` e lançar de novo: a sessão continua de onde estava | ⬜ |
| R65-D-22 | Modo de Edição | O contador aparece como caixa "Contador da pesca", arrasta e "Redefinir" volta ao lugar padrão | ⬜ |
| R65-D-23 | Opções > Comerciante e saque > Pesca | Desmarcar "Contador da pesca": o painel some e não volta ao lançar; o botão "Zerar a sessão" funciona | ⬜ |
| R65-D-24 | Saque comum | Saquear um corpo ou baú: nada conta no contador | ⬜ |

## Arquivos novos e TOC

- Novos: `Hub/Glow/Core.lua`, `Hub/Glow/CVars.lua`, `Hub/Glow/Classify.lua`, `Hub/Glow/Label.lua`, `Hub/Glow/Silhouette.lua`. Pedem **reiniciar o jogo**.
- Apagado: `Hub/Glow/Locale.lua`.
- TOC (`!ForeverUI.toc:190-198`): `Effects`, `Core`, `CVars`, `Classify`, `Label`, `Silhouette`, `Glow`, `Preview`, `Window`.
- `.luacheckrc`: `IsFishingLoot` em `read_globals`.

## APIs do cliente confirmadas

- `IsFishingLoot()`: usado pela própria janela de saque do jogo no `LOOT_OPENED` (`temp/jogo/codigo/addons/blizzard_uipanels_game/mainline/lootframe.lua:138`).
- `LOOT_READY(autoloot)`, `LOOT_OPENED(autoLoot, isFromItem)`, `LOOT_CLOSED`: síncronos (`blizzard_apidocumentationgenerated/lootdocumentation.lua:187-237`).
- `C_CVar.GetCVarInfo(name)` → `value, default, storedAccount, storedCharacter, lockedFromUser, isSecure, isReadOnly` (`cvardocumentation.lua:82-101`).
- `CVAR_UPDATE(eventName, value)` é síncrono (`consoledocumentation.lua:174-183`).
- `GetLootSlotInfo`, `GetLootSlotLink`, `C_Item.GetItemIconByID`, `C_Item.RequestLoadItemDataByID`: já eram usados no addon.

## Decisões e alternativas descartadas

- **Ordem dos arquivos:** primeiro o núcleo (`Core.lua`), depois as partes, por último o `Glow.lua` (decisão e driver). Com isso só há duas referências resolvidas em tempo de execução. A alternativa (`Glow.lua` primeiro, chamando `G.X` em tudo) foi descartada por espalhar referências adiante.
- **Escrita de outros numa CVar segurada:** o nosso valor é regravado ("mantém enquanto algum dono segura"), como o Brilho já fazia. Na pesca, o jogador não consegue mudar o volume enquanto a linha está na água, mas a mudança dele é a que volta depois (R65-D-12).
- **Contador:** "peixes" = janelas de saque de pesca (um lixo ou um baú pescado conta como peixe); a lista de itens mostra o que veio. A sessão é uma sessão de pesca (30 min de pausa recomeça), não a do login. Assim o peixes/hora não se dilui.

## Fora do escopo, pendências e riscos

- **HUB-09, ponto PLAUSÍVEL:** "com `Paused()`, deixar o driver dormir fora de combate" não foi feito, porque mudaria comportamento.
- **HUB-10:** o `Fold` próprio do Brilho continua em `Core.lua`.
- `Map/MapFrame.lua` e `Map/QuestLog.lua` ainda gravam CVars direto (outro agente). A API está pronta, veja o item 2.
- **Sparkles:** quem tinha o brilho de missão desligado no próprio jogo e ligado nas nossas opções terá 0 como "seu valor", que é o comportamento antigo. Quem tinha ligado no jogo também recebe 0 ao desmarcar (o mesmo que antes).
- Uma posse feita **depois** do último salvamento dos dados (o SavedVariables só grava no logout/reload), seguida de um crash, não é devolvida no login seguinte. É a mesma limitação de antes.
- `GetCVarInfo` decide se a CVar é "segura". Se este cliente marcar as de som como seguras, a devolução dos volumes depois de um combate espera o fim dele.
- O resto do HUB-06 (o `Hub/Locale.lua`, de outro agente) não foi tocado.
- No primeiro luacheck completo havia 2 avisos em `Hub/ChatTabs.lua` (outro agente). No último já davam 0.

## Maquetes desatualizadas (`docs/interfaces/`)

- `hud-info.html` (Linhas do HUD): falta o **contador da pesca**, um painel com o ícone de Pesca, o título "Pesca" e "Peixes N · Lances N · N/h", mais a dica com "Esta sessão" e a zona.
- `opcoes.html`, se mostrar a página Comerciante e saque: falta "Contador da pesca" e o botão "Zerar a sessão de pesca" na seção Pesca.
- `brilho.html`: nada mudou na tela (só a origem das strings).
