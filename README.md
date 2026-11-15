# ForeverUI

Toda a interface do WoW Forever em um addon: bolsas, chat, capturador de erros, mover janelas, brilho dos objetos, mapa-múndi e minimapa, procurar grupo e várias comodidades. Junta o que eram o ForeverHub, o ForeverMap e o ForeverGroups.

## Como usar

- `/foui` abre as opções; `/foui help` (ou qualquer palavra desconhecida) lista os comandos; `/foui ui` mostra a galeria de widgets.
- Comandos do mapa: `/foui map ...` (antes `/fmap`). Procurar grupo: `/foui groups` (antes `/fg`). `/way` continua igual.
- Opções em Opções > AddOns > ForeverUI, com uma página por assunto (as do mapa e do procurar grupo ficam juntas, no fim da lista).
- Menu de addons do minimapa: clique para os erros, clique direito para as opções, Shift+clique para o procurar grupo.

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
