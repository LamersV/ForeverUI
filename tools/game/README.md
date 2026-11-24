# Arquivos do jogo (leitura)

Leitor próprio dos arquivos do WoW instalado (CASC), só de leitura: nada no jogo é alterado.
Uso pessoal (como os dados do MapUtils).

- `casc.py`: abre o produto `wowf` (Forever) em `D:\Programs\World of Warcraft` e lê arquivos por ID ou nome.
- `blp.py`: converte BLP (texturas do jogo) para PNG.
- `present.py`: cruza a lista pública de nomes de arquivos com o que está instalado e grava `present.csv`.
- `minimap_tiles.py`: lê nos arquivos WDT dos dois continentes (bloco MAID) a imagem de minimapa de cada
  quadrado e grava `Data\MinimapTiles.lua`, usado pelo minimapa próprio. Rodar de novo depois de uma
  atualização do jogo: `python -I minimap_tiles.py`.
- `dungeon_real.py`: monta o "mapa 3D" de cada masmorra (as imagens do minimapa das salas, `WMOMinimapTexture`, e do terreno) em `Map\Media\DungeonsReal` e `Map\Data\DungeonReal.lua`. Tabelas `Map` e `WMOMinimapTexture` do wago.tools (públicas), guardadas em `temp\jogo\db2`. Precisa do Pillow: `python -m pip install --user pillow`; rodar com `python -P dungeon_real.py` (`--preview <pasta>` grava PNGs para conferir).
- `db2.py`: leitor mínimo de tabelas DB2 (WDC5), usado para as tabelas de atlas.
- `extract_ui_art.py <pasta>`: extrai a arte da janela de talentos (fundos e ícones de especialização) e
  do Procurando grupo (papéis, bandeira, faixas das categorias) para `talents/` e `groupfinder/`, com
  `atlas.json`. Referência para redesenhar; uso pessoal.
- `map_overlays.py`: todas as peças de exploração de cada mapa (`UiMapXMapArt`, `WorldMapOverlay`, `WorldMapOverlayTile` do wago.tools) em `Map\Data\MapOverlays.lua`, para o mapa sem névoa. `python -I map_overlays.py`.
- `taxi_times.py`: o tempo de cada voo direto (`TaxiPath`, `TaxiPathNode`, `TaxiNodes`: comprimento do caminho a 30 jardas/s mais as esperas) em `Map\Data\FlightTimes.lua`, para o tempo de voo. `python -I taxi_times.py`.
- `extract.py <pasta>`: extrai os mapas clássicos (`interface/worldmap/*_c60`, com o mapa base montado em
  um PNG de 1002 x 668) e a arte do minimapa.

Passos (nesta pasta):

```
curl -sSL https://github.com/wowdev/wow-listfile/releases/latest/download/community-listfile.csv | grep -i -E ";interface/(worldmap|minimap)/" > listfile-maps.csv
python -I present.py
python -I extract.py ../../temp/jogo/mapas
```

O resultado fica em `temp/jogo/mapas` (fora do git).
