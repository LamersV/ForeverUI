# Fundos do ForeverUI

As pinturas de fundo que o addon usa: [backgrounds.png](backgrounds.png), reduzidas. Este
catálogo é só referência: o jogo não lê nada de `assets/`.

- Os arquivos que o jogo carrega são os `.tga` (32 bits, lados em potência de 2) da tabela.
- Eles vêm de PNGs gerados por IA (em `temp/novos/`, fora do git), convertidos por
  `tools/import_art.py`. O importador corta faixas pretas, recorta na proporção mostrada no
  jogo (nunca estica) e escurece os talentos (`dim` 0.7); os prompts ficam em `temp/prompts/art/`.
- Para trocar um fundo: salve o PNG novo em `temp/novos/` com o mesmo nome, rode
  `python -I tools/import_art.py temp novos/<arquivo>.png` e depois
  `python -I tools/make_catalog.py`.

Versão limpa para outros apps (PNG sem texto, no tamanho do jogo): [talents/](talents/README.md)
e [groupfinder/](groupfinder/README.md), geradas por `python -I tools/export_assets.py temp`.

## Talentos

Um fundo por classe, com as 3 especializações lado a lado (esquerda, meio, direita), atrás das
árvores da janela de talentos (`Blizzard/Talents.lua`, PaintClassArt). Pintado em 2:1 e
esticado pelo jogo para ~1212 x 595; o addon põe uma sombra de 30% por cima.
Prompt: `58-talent-backgrounds`.

| Classe | Especializações (esq., meio, dir.) | Arquivo | Tamanho |
|---|---|---|---|
| Guerreiro | Armas, Fúria, Proteção | `Media/Talents/bg_warrior.tga` | 2048 x 1024 |
| Paladino | Sagrado, Proteção, Retribuição | `Media/Talents/bg_paladin.tga` | 2048 x 1024 |
| Caçador | Domínio das Feras, Precisão, Sobrevivência | `Media/Talents/bg_hunter.tga` | 2048 x 1024 |
| Ladino | Assassinato, Combate, Subterfúgio | `Media/Talents/bg_rogue.tga` | 2048 x 1024 |
| Sacerdote | Disciplina, Sagrado, Sombra | `Media/Talents/bg_priest.tga` | 2048 x 1024 |
| Xamã | Elemental, Aperfeiçoamento, Restauração | `Media/Talents/bg_shaman.tga` | 2048 x 1024 |
| Mago | Arcano, Fogo, Gelo | `Media/Talents/bg_mage.tga` | 2048 x 1024 |
| Bruxo | Suplício, Demonologia, Destruição | `Media/Talents/bg_warlock.tga` | 2048 x 1024 |
| Druida | Equilíbrio, Feral, Restauração | `Media/Talents/bg_druid.tga` | 2048 x 1024 |

## Procurando grupo

Faixas dos botões de categoria (~490 x 66 na tela, 7,4:1), com o nome em dourado à esquerda
(`Blizzard/GroupFinder.lua`, PaintCategory). Prompts: `61-groupfinder-categories` e
`63-lfg-cat-battlegrounds`.

| Categoria | categoryID | Arquivo | Tamanho |
|---|---|---|---|
| Masmorras | 2 | `Media/GroupFinder/cat_dungeons.tga` | 1024 x 128 |
| Missões e Áreas | 116 | `Media/GroupFinder/cat_quests.tga` | 1024 x 128 |
| Campos de Batalha | 118 | `Media/GroupFinder/cat_battlegrounds.tga` | 1024 x 128 |
| Personalizado | 120 | `Media/GroupFinder/cat_custom.tga` | 1024 x 128 |
