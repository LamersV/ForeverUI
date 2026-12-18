# R65-H: medidor de dano próprio, opcional

Não testado no jogo. Arquivos novos: **reiniciar o jogo** (não basta `/reload`).

## Fase 1: pesquisa e decisão

Fontes lidas:
- `temp/jogo/codigo/addons/blizzard_apidocumentationgenerated/damagemeterdocumentation.lua` e `damagemeterconstantsdocumentation.lua`.
- Código do medidor do jogo, **extraído nesta rodada** com `tools/game/casc.py` para
  `temp/jogo/codigo/addons/blizzard_damagemeter/` (TOC, `damagemeter*.lua/.xml`, `camelot/damagemeterentryoverrides.lua`).
- `Blizzard_SettingsDefinitions_Frame` extraído também (`temp/jogo/codigo/addons/blizzard_settingsdefinitions_frame/`),
  para achar a chave que liga e desliga o medidor do jogo.
- `localizationdocumentation.lua`, `simplestatusbarapidocumentation.lua`, `simplefontstringapidocumentation.lua`,
  `framescriptdocumentation.lua`, `secretaspectconstantsdocumentation.lua`.

Evidência:

| Fato | Onde |
|---|---|
| `GetCombatSessionFromType/FromID` e `...SourceFromType/FromID` são `SecretWhenInCombat` | damagemeterdocumentation.lua |
| Por fonte: `classFilename`, `isLocalPlayer`, `deathRecapID`, `classification` são `NeverSecret`; `name` e `sourceGUID` `ConditionalSecret`; `specIconID` sempre secreto; valores secretos em combate | idem, `DamageMeterCombatSource` |
| A ordem vem pronta da API: a janela do jogo numera as fontes como chegam (`combatSource.index = i`), **nunca ordena** | damagemetersessionwindow.lua `BuildDataProvider` |
| `AbbreviateLargeNumbers`, `AbbreviateNumbers`, `BreakUpLargeNumbers`: `SecretArguments = "AllowedWhenTainted"` | localizationdocumentation.lua |
| `StatusBar:SetValue/SetMinMaxValues` e `FontString:SetText/SetFormattedText`: `AllowedWhenTainted` | simplestatusbar/simplefontstring...documentation.lua |
| Os argumentos de `GetCombatSessionSourceFrom*` são `AllowedWhenUntainted`: com GUID secreto, addon não pode pedir as magias | damagemeterdocumentation.lua |
| `GetSessionDurationSeconds` e `GetAvailableCombatSessions` não são secretos | idem |
| O padrão "secreto direto no widget" já roda nos nossos quadros de unidade | `UnitFrames/Elements.lua:38-41, 323-324` |

**Decisão: viável.** Em combate o painel mostra todas as linhas, na ordem do jogo, com nome, valor, por segundo,
barra (valor e máximo secretos direto no `StatusBar`), cor da classe e o jogador marcado. O que fica para depois da
luta: a porcentagem e o detalhe por magia (dica) e o tempo da morte. Se o jogo devolver a tabela inteira
inacessível (`canaccesstable` falso), o painel mostra uma linha avisando, até a luta acabar.

## O que mudou

Arquivos **novos** (entram no TOC, pedem reiniciar o jogo):
- `Meter/Core.lua`: domínio `F.Meter` (`F:NewDomain("Meter", {defer = "timer"})`), strings `MTR_*` (EN + ptBR),
  `ForeverUIDB.meter` (padrões em `Meter/Core.lua:221`), leitura de `C_DamageMeter` (tudo em `pcall`, nada secreto
  comparado), eventos (só registrados com o medidor ligado), a chave do medidor do jogo, `/foui meter`.
- `Meter/Window.lua`: o painel no HUD (cabeçalho, linhas, dica, menus, alça de tamanho, registro no `F.HUD`).
- `Meter/Settings.lua`: página Opções > Interface > Medidor de dano (`key = "meter"`, ordem 75).

Compartilhados (só Edit):
- `!ForeverUI.toc:328-331`: bloco `# Meter` depois do `Auction`, antes do `Core\Finish.lua`.
- `.luacheckrc:49-51`: `C_DamageMeter`, `AbbreviateLargeNumbers` em `read_globals`.

`Blizzard/DamageMeter.lua`: **sem mudança**. A skin continua vestindo o medidor do jogo quando ele aparece; com o nosso
ligado, o do jogo fica desligado pela chave dele (`DamageMeter:SetShown(false)` do próprio jogo, as janelas soltam os
eventos no `OnHide` delas), então não há conflito nem custo.

### Como o painel funciona
- Quadro nosso (não `UI.Window`: sem fechar, sem Esc, sem som), estrato MEDIUM, corpo `Skin.Window` (gradiente
  escuro, filete dourado, sombra) com opacidade da opção `alpha`, filete `rimSoft` sob o cabeçalho.
- Cabeçalho: chevron + nome do modo (fonte Heading, dourado; clique ou botão direito = menu), tempo da luta
  (fonte Number, cinza), sessão em ciano (`UI.Link`: menu com as lutas anteriores + duração, Luta atual, Geral,
  Zerar todas as lutas com `UI.Confirm` danger), engrenagem (`UI.IconButton` "cog") abre a página de opções.
- Linha: ícone de classe nosso (`F.ClassIcon`, `Media/Classes`) numa caixinha `Skin.Panel`; barra `StatusBar` com
  `Bars.Track` + `Bars.RoundFill` na cor da classe (`RAID_CLASS_COLORS`; criatura: `T.reaction.hostile` se inimiga,
  `neutral` senão); "1. Nome" à esquerda (SmallText) e "valor (por segundo)" à direita em Arial Narrow (`Number`,
  coluna fixa de 96 px, o "(…)" em `textMuted`); filete **ciano** na linha do jogador; filete dourado sob o mouse.
- Modos: os do menu do jogo (Dano causado, DPS, Dano sofrido, Dano evitável, Dano nos inimigos; Cura, HPS;
  Interrupções, Dissipações, Mortes). As regras de cada modo são as do jogo: DPS/HPS mostram o por segundo primeiro;
  interrupções, dissipações e mortes sem por segundo; nos modos em que o jogo sempre mostra o jogador, a linha dele
  ocupa a última vaga quando a rolagem a esconde.
- Mortes: barra cheia, tempo da morte (se legível); clique abre `OpenDeathRecapUI(id)` (o `Hub/DeathLog.lua` já toma
  o lugar da janela do jogo).
- Dica (só o legível): total, por segundo, parte em %, até 8 magias com ícone, valor e %; em combate, a linha
  "aparecem depois da luta".
- Linhas: um conjunto fixo, quantas cabem na altura, rolagem pela roda do mouse (sem ScrollFrame: valor secreto
  numa barra nunca chega a uma faixa de rolagem).
- Mover: arrastar o cabeçalho; tamanho: a alça do canto (aparece com o mouse por cima); "Travar no lugar" desliga os
  dois. Modo de Edição: caixa "Medidor de dano" (`F.HUD:Register`, chave `ForeverUIMeter`, opções da caixa:
  visibilidade, altura, opacidade, travar). Lugar e tamanho em `ForeverUIDB.meter.positions` (`F.SavePoint` com tamanho).
- Atualização: eventos `DAMAGE_METER_*` filtrados pelo modo e pela sessão como a janela do jogo faz (sessão por tipo
  processa o evento com `sessionID == 0`; luta anterior, o do próprio ID), no máximo uma releitura a cada 0,3 s;
  releitura imediata ao trocar modo/sessão; outra 0,5 s depois do fim do combate (números legíveis). Tempo da luta:
  `C_Timer.NewTicker(1)` só em combate e com o painel visível. Nenhum `OnUpdate` nosso.
- Visibilidade: Sempre / Em grupo / Em combate (e 10 s depois).

### Medidor do jogo escondido
Pela chave do próprio jogo: a variável `damageMeterEnabled` (`blizzard_damagemeter/damagemeter.lua:1`,
`ShouldBeShown`). Com o nosso ligado e "Esconder o medidor do jogo" (padrão ligado), vai a `"0"` e o valor do
jogador fica em `ForeverUIDB.meter.gameCVar`; desligando o nosso (ou a sub-opção), volta como estava. Sempre fora de
combate (`F:RunOutOfCombat`). Troca em tempo real, sem `/reload`.

Alternativas descartadas: `DamageMeter:Hide()`/ganchos no quadro do jogo (taint no quadro do Modo de Edição e o jogo
o reexibe a cada mudança de combate); mudar a visibilidade do Modo de Edição por código (`C_EditMode`, frágil).

## Roteiro de teste no jogo

| ID | Onde | O que fazer e o que esperar | ✓ |
|---|---|---|---|
| R65-H-01 | Login (depois de reiniciar o jogo) | Sem mexer em nada: nenhum painel novo; o medidor do jogo como antes (com a skin) | ⬜ |
| R65-H-02 | Opções > Interface > Medidor de dano | Ligar "Medidor de dano do ForeverUI": o nosso painel aparece embaixo à direita e o do jogo some, sem `/reload` | ⬜ |
| R65-H-03 | Luta sozinho contra um bicho | Durante a luta a linha atualiza: "1. Nome", valor e "(por segundo)", barra na cor da classe, filete ciano na sua linha, tempo correndo no cabeçalho | ⬜ |
| R65-H-04 | Depois da luta, mouse sobre a sua linha | Dica com Total, Por segundo, Parte em %, e "Magias" com ícone, valor e % | ⬜ |
| R65-H-05 | Durante a luta, mouse sobre a linha | Dica diz que a parte e as magias aparecem depois da luta; nenhum erro Lua | ⬜ |
| R65-H-06 | Clique no nome do modo (ou botão direito no painel) | Menu com Dano/Cura/Ações; trocar para DPS mostra o por segundo primeiro e o total entre parênteses; Interrupções sem por segundo | ⬜ |
| R65-H-07 | Clique em "Atual" (ciano) | Menu com as lutas anteriores e a duração, Luta atual, Geral; escolher uma luta antiga mostra os números dela | ⬜ |
| R65-H-08 | Menu da sessão > Zerar todas as lutas | Pergunta antes; aceitando, o painel fica "Nada nesta luta ainda" | ⬜ |
| R65-H-09 | Arrastar o cabeçalho; mouse no canto inferior direito | O painel move; a alça aparece e redimensiona; cabem mais ou menos linhas; `/reload` mantém lugar e tamanho | ⬜ |
| R65-H-10 | Modo de Edição | Caixa "Medidor de dano" sobre o painel: arrastar move, botão direito volta ao lugar inicial, as opções da caixa aparecem | ⬜ |
| R65-H-11 | Em grupo com mais nomes do que cabem | Roda do mouse rola as linhas; rolando, a sua linha fica na última vaga | ⬜ |
| R65-H-12 | Masmorra, luta com chefe | Durante a luta as linhas continuam (nomes, valores, barras, ordem); se aparecer "o jogo esconde esta lista", anotar; nenhum erro Lua | ⬜ |
| R65-H-13 | Modo Mortes, depois de alguém morrer | Linha com o tempo da morte; clique abre o resumo da morte (a nossa janela do DeathLog) | ⬜ |
| R65-H-14 | Opções: Mostrar "Em combate" | Painel aparece ao entrar em combate e some uns 10 s depois do fim; "Em grupo" só em grupo | ⬜ |
| R65-H-15 | Opções: altura das barras, opacidade, ícones de classe, travar | Mudam na hora; travado, o cabeçalho não arrasta e a alça não aparece | ⬜ |
| R65-H-16 | Desligar "Medidor de dano do ForeverUI" | O nosso some e o do jogo volta (com a skin) | ⬜ |
| R65-H-17 | Ligado, com "Esconder o medidor do jogo" | Depois de lutas o nosso continua com números. **Se ficar vazio** (com a dica "Se continuar vazio…"), desligar "Esconder o medidor do jogo": os números voltam? Anotar | ⬜ |
| R65-H-18 | `/foui meter`, `/foui meter reset`, `/foui meter place` | Liga/desliga com a linha no chat; zerar pergunta antes; place volta o painel ao lugar e tamanho iniciais | ⬜ |

## APIs do cliente confirmadas (onde) e fatos aprendidos

- `C_DamageMeter` (todas as funções, eventos e `Enum.DamageMeterType/SessionType/SourceDisplayType`):
  `damagemeterdocumentation.lua`, `damagemeterconstantsdocumentation.lua`, usadas pelo `Blizzard_DamageMeter` deste
  cliente (carrega em `camelot`: `## AllowLoadGameType: standard, camelot`).
- `AbbreviateLargeNumbers` aceita secretos de addon: `localizationdocumentation.lua`.
- A janela do jogo não ordena: a ordem é a da API. `Absorbs` existe na API mas não está no menu do jogo (não usamos).
- Cada atualização manda dois `DAMAGE_METER_COMBAT_SESSION_UPDATED`: um com `sessionID 0` (geral) e outro com o ID
  da luta atual (comentário em `damagemetersessionwindow.lua` `OnEvent`).
- A chave do medidor do jogo é a variável `damageMeterEnabled`. A caixa de Opções dela só existe no
  `AdvancedOptions.lua` do Mainline (`[AllowLoadGameType mainline]`): no Camelot não achei caixa no jogo; a outra
  forma de esconder é a visibilidade do Modo de Edição.
- `camelot/damagemeterentryoverrides.lua`: no Camelot o jogo não mostra o ícone de classificação (elite/raro).
- `OpenDeathRecapUI(id)` é chamada pela janela do jogo nas mortes (lida por `_G`, sem entrada no luacheck).

## O que ficou impossível no cliente

- Em combate: a parte em %, o detalhe por magia (GUID secreto não pode ser argumento) e o tempo da morte.
- O ícone de especialização (`specIconID` sempre secreto): usamos o nosso ícone de classe.
- Nome em instância pode vir secreto: vai ao texto como vem (aparece, mas não dá para recortar ou colorir por nome).

## Riscos e pendências

- **Não sei se `damageMeterEnabled = 0` também para a coleta dos dados** (o jogo pode só esconder a janela, ou
  desligar o rastreio). Mitigação: sub-opção "Esconder o medidor do jogo" (desligável) e a dica no painel vazio
  quando não há nenhuma luta guardada (R65-H-17). Se parar, o próximo passo seria padrão `hideGame = false` e
  orientar a esconder o do jogo pela visibilidade do Modo de Edição.
- `damageMeterEnabled` pode ser por personagem: o valor guardado (`gameCVar`) é da conta.
- Com visibilidade "Em combate"/"Em grupo" e o painel escondido, a caixa do Modo de Edição aparece sobre um retângulo
  vazio (o lugar dele).
- Os IDs das lutas anteriores são do jogo e da sessão: a escolha de uma luta antiga não é salva (volta para Atual/Geral).
- Não há maquete: `docs/interfaces/` não tem página do nosso medidor. A `hud-combate.html` (seção "Rastreador de
  objetivos e medidor de dano", marcadores 7-9) continua certa para o medidor do jogo com a skin; se quiserem, uma
  página nova `meter.html` para o nosso.

## Verificação

- `tools\bin\luacheck.exe . -q`: **0 warnings / 0 errors nos meus arquivos**. O total deu 2 warnings em
  `Hub/Fishing.lua:387` (`log` never set) e `:585` (`CountCatch` unused): arquivo de outro agente, não mexi.
- `python -I tools/check_strings.py`: 1666 keys, **0 defined twice**.

## Pedidos fora do escopo (para o coordenador)

- `.claude/CLAUDE.md`: linha `Meter/` na tabela de pastas (medidor próprio opcional, `ForeverUIDB.meter`,
  `/foui meter`, Opções > Interface > Medidor de dano; o do jogo escondido por `damageMeterEnabled`).
- `docs/FUNCIONALIDADES.md`: as linhas R65-H acima.
- `docs/PENDENCIAS.md`: tirar "medidor de dano próprio" se estiver lá; acrescentar o risco da chave do jogo até o
  R65-H-17 responder.
