# ForeverUI

Toda a interface do WoW Forever em um addon: bolsas, chat, capturador de erros, mover janelas, brilho dos objetos, mapa-múndi e minimapa, procurar grupo e várias comodidades. Junta o que eram o ForeverHub, o ForeverMap e o ForeverGroups.

## Como usar

- `/foui` abre a janela de opções: todas as partes juntas, com busca, restaurar por seção, perfis e exportação. Também abre pelo botão do minimapa, por Opções > AddOns > ForeverUI ou por uma tecla (Teclas de atalho > ForeverUI).
- `/foui help` (ou qualquer palavra desconhecida) lista os comandos; `/foui ui` mostra a galeria de widgets.
- A HUD (linhas de XP e desempenho, lembretes) move pelo Modo de Edição do jogo ou por `/foui hud`. `/foui cpu` mostra quanto o ForeverUI pesa.
- Comandos do mapa: `/foui map ...` (antes `/fmap`). Procurar grupo: `/foui groups` (antes `/fg`). `/way` continua igual.
- Botão do minimapa (e menu de addons do jogo): clique abre o procurar grupo, clique direito abre um menu com todas as janelas e as opções, Shift+clique abre as opções. Mostra os erros da sessão (vermelho) e os sussurros não lidos (dourado).

## Vindo do ForeverHub, ForeverMap e ForeverGroups

No primeiro login, o ForeverUI copia as configurações e os dados dos três: bolsas e banco dos outros personagens, ouro, posições das janelas, voos conhecidos, mensagens do procurar grupo e o resto. Os arquivos antigos não são alterados.

As pastas `!ForeverHub`, `ForeverMap` e `ForeverGroups` ficam em `AddOns` só como "pontes" (um TOC sem código), para o jogo abrir os dados antigos. Os dados de cada personagem vêm no primeiro login dele. `/foui migrate` mostra o que já foi trazido; depois que todos os personagens logarem uma vez, as três pastas podem ser apagadas.

O código antigo dos três está no histórico do git deste repositório e na pasta `_forever_\_arquivo`.

## Estrutura

| Pasta | Conteúdo |
|---|---|
| `Core/` | Núcleo: eventos, fila fora de combate, tempo, comandos, opções, dados salvos e a migração |
| `Theme/` | O visual: tokens (cores, espaços, tamanhos, sons), fontes, arte própria e primitivas de desenho |
| `Widgets/` | A biblioteca de controles (janela, botões, caixas, controle deslizante, campos, menus, cor, abas, listas, diálogo) e a galeria `/foui ui` |
| `Settings/` | A janela de opções: o registro declarativo das opções, a janela, a página Geral, os perfis e a página em Opções > AddOns |
| `Launcher/` | O botão do minimapa, a entrada no menu de addons e a tecla das opções |
| `Blizzard/` | A interface do próprio jogo no visual do ForeverUI: dicas, moldura do mapa-múndi, menus, botões de ação, barras de XP e reputação, bolsas e micromenu |
| `UnitFrames/` | Quadros de unidade próprios: personagem, ajudante, alvo, alvo do alvo, foco e alvo do foco |
| `Layout/` | A HUD no Modo de Edição do jogo (`/foui hud`) |
| `Hub/` | O que era o ForeverHub: bolsas, chat, erros, mover, brilho, dicas, profissões, comodidades |
| `Map/` | O que era o ForeverMap: mapa-múndi, minimapa, pinos, destinos, raros |
| `Groups/` | O que era o ForeverGroups: procurar grupo e sussurros |
| `tools/` | luacheck (em `tools/bin`, fora do git) e os geradores de imagens em Python |
| `docs/` | Levantamento, plano e os documentos de cada parte |

Cada parte é um "domínio" (`F.Hub`, `F.Map`, `F.Groups`) que usa os serviços do núcleo e mantém suas próprias configurações, textos e mensagens. Os arquivos de cada parte começam com:

```lua
local _, F = ...
local ns = F.Hub -- (ou F.Map, F.Groups)
```

## Verificação do código

Na pasta do addon: `tools\bin\luacheck.exe .` (regras em [.luacheckrc](.luacheckrc)). Pega variáveis usadas antes de definidas e APIs que não estão na lista, erros que só apareceriam no jogo.

## Documentos

- [docs/LEVANTAMENTO-NOVA-UI.md](docs/LEVANTAMENTO-NOVA-UI.md) e [docs/PLANO-FOREVERUI.md](docs/PLANO-FOREVERUI.md): o levantamento e o plano por fases.
- [docs/FUNCIONALIDADES.md](docs/FUNCIONALIDADES.md): o inventário de funcionalidades e o roteiro de teste.
- [docs/DESIGN.md](docs/DESIGN.md): o sistema de design (tokens, fontes, arte, widgets e regras de uso).
- [docs/hub/](docs/hub/), [docs/map/](docs/map/), [docs/groups/](docs/groups/): READMEs, melhorias, regras da Blizzard e revisões de código de cada parte.
