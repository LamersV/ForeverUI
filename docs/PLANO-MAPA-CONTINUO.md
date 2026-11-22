# Mapa contínuo: arrastar de uma zona para a outra

Plano de 22/11/2026. Pedido: no nosso mapa, arrastar com o mouse de um mapa para o outro, com o continente sempre à mão, como faz o OpenMap. Decisão do usuário: seguir pela **rota A**; a rota B fica para depois, como acabamento.

## 1. Como é hoje

- Cada mapa é uma tela separada (`Map/OwnMap.lua`, `LoadMap`): a arte do mapa, as áreas exploradas, os pinos. Trocar de zona troca a tela inteira.
- O arrasto para na borda: `Clamp` mantém o centro da vista dentro do mapa.
- A arte fica num quadro que corta tudo na borda do mapa (`art:SetClipsChildren(true)`).
- O 3D (`Map/MapDetail.lua`, as imagens do minimapa) já trabalha em coordenadas do mundo: os quadrados de 533 jardas são os mesmos para todas as zonas e não têm emenda entre elas.
- No continente o zoom máximo é o mesmo de uma zona (`mapMaxZoom`, 4x): não chega perto o bastante para ver uma zona em detalhe.

## 2. Como o OpenMap faz (referência)

`OpenMap/Map/Stitch.lua` (3.700 linhas, MIT) e `WorldMap.lua`:

- Uma tela só para o mundo inteiro: cada mapa é posicionado por `C_Map.GetMapRectOnMap(mapa, 947)`.
- O zoom vai do mundo inteiro até o nível da rua; o arrasto passa da borda para a zona vizinha.
- Quando a vista para, o mapa "oficial" por baixo vira a zona que está na tela: as missões, as coordenadas e o nome da zona continuam batendo.
- A arte de cada zona é recortada no contorno da terra por máscaras geradas da arte da Blizzard (`MapTerritory`, `MapCore`, `MapBand`: cerca de 17 MB), porque cada zona é pintada com bordas de pergaminho que se sobrepõem às vizinhas.

## 3. Rota A: arrastar passando da borda (feita em 22/11/2026)

Implementada em `Map/OwnMap.lua` (seção "Past the zone's edge"), com os testes R14-01 a R14-08 em `docs/FUNCIONALIDADES.md`. Diferenças do plano: o clique além da borda também abre a zona vizinha (R14-07); o zoom do continente fica limitado a 12 vezes o máximo da opção; o 3D fica numa camada própria por cima da arte (`detail`), cortada na borda só nos mapas que param nela.

O que o jogador vê:

- Na zona, o arrasto continua além da borda. Fora dela aparece a arte do continente ampliada (borrada) e, por cima, as imagens do minimapa (nítidas e contínuas). Com o botão "Mapa 3D" ligado, o terreno não tem emenda nenhuma.
- Ao soltar, se o centro da vista está em outra zona, essa zona vira a aberta, no mesmo ponto e com a mesma escala na tela. O nome, a barra de navegação, as coordenadas, as missões e os pinos acompanham.
- No mapa do continente, o zoom vai até a escala de uma zona, e dá para ficar nele arrastando por todas as zonas.

Como fazer:

1. **Fundo além da borda.** Uma camada nova atrás da arte da zona, fora do quadro que corta a arte: as peças da arte do continente pai (`C_Map.GetMapArtLayerTextures` do continente), posicionadas pelo retângulo da zona no continente (`ns.ChildRect` / `C_Map.GetMapRectOnMap(zona, continente)`), só as que estão na vista.
2. **O 3D além da borda.** `MapDetail` já calcula os quadrados pela vista; passa a desenhá-los numa camada que não é cortada na borda do mapa (a mesma camada do fundo, por cima dele). Dentro da zona continua igual.
3. **Arrasto sem limite.** `Clamp` passa a deixar o centro sair do mapa, até uma margem (meio mapa) e só onde há continente; o zoom pela roda continua ancorado no cursor.
4. **Troca de zona ao soltar.** Quando o arrasto termina e o zoom assenta: `C_Map.GetMapInfoAtPosition(continente, x, y)` no centro da vista; se for outra zona (tipo zona, não cidade nem caverna), converter o centro e a escala para as coordenadas dela pelos dois retângulos e chamar `LoadMap` com essa vista, sem voltar ao zoom 1. Mesma coisa no continente: com o zoom acima de um limite, o mapa por baixo continua o continente (sem troca), e o clique esquerdo numa zona continua abrindo a zona.
5. **Zoom do continente.** O máximo no continente passa a ser o necessário para uma zona média encher a vista no zoom máximo dela (calculado pelos retângulos, não fixo).
6. **Acompanhar o personagem.** Com "seguir" ligado, a vista pode atravessar a borda seguindo você; a zona troca do mesmo jeito.

Arquivos: `Map/OwnMap.lua` (a maior parte: camada de fundo, `Clamp`, troca ao soltar, zoom do continente), `Map/MapDetail.lua` (camada não cortada), `Map/Core.lua` (conversão de vista entre mapas). Sem arquivos de mídia novos.

Cuidados:

- **Cidades dentro de zonas** (Ventobravo em Elwynn, Orgrimmar em Durotar): o arrasto não troca para elas; continuam abrindo pelo clique.
- **Ilhas e mapas sem continente pai** (Azeroth, cavernas, masmorras): o arrasto continua parando na borda.
- **A barra de navegação e o mapa do jogo** acompanham a troca pelo mesmo caminho de hoje (`ShownMapChanged`).
- **Desempenho:** a arte do continente são ~12 peças; o 3D já tem o limite de quadrados.
- **OpenMap carregado:** nada muda (o mapa é dele).

Testes (entram em `docs/FUNCIONALIDADES.md` ao implementar):

1. Em Elwynn com zoom, arrastar para o sul: aparece a Floresta do Crepúsculo além da borda; ao soltar lá, o mapa vira a Floresta do Crepúsculo no mesmo ponto, com nome, coordenadas e missões dela.
2. Com "Mapa 3D" ligado, o terreno atravessa a borda sem emenda.
3. No continente, zoom até ver uma zona em detalhe e arrastar por várias zonas.
4. Arrastar para o mar ou para fora do continente: para na margem.
5. Ventobravo não abre sozinha ao passar por ela; o clique ainda abre.
6. Seguir o personagem atravessando uma borda: a zona troca sozinha.

## 4. Rota B: costura completa (depois da A)

**Quarta rodada (22/11/2026), a que vale:** em vez de montar as zonas ao vivo, o mapa usa o mundo que o OpenMap já traz costurado (`MapZones\ptBR`: 223 imagens do mundo inteiro, todas as zonas pintadas, cores acertadas, nomes em português; render.py --bake-zones dele) e a névoa dele (`MapFog`) sobre o que não foi explorado, em cinza. Quinta rodada, depois do print de Mulgore e Sertões: a zona aberta também vem do mundo costurado (a arte dela por cima, mais nítida e mais amarela, destoava e deixava uma faixa borrada), 10% da cor tirada como o padrão do OpenMap, e a névoa como um véu cinza claro de força ajustável (0%: o padrão do OpenMap, sem véu). De perto, o Mapa 3D assume os detalhes; no continente, o mundo costurado entra com o zoom. `Map/MapStitch.lua`, mídia em `Map/Media/Stitch` (101 MB), testes R14-09 a R14-18. As rodadas abaixo ficam como histórico.

Emendas que ainda incomodarem depois do teste: recortar a área (o script exporta o pedaço do mundo e uma máscara da faixa da emenda), pintar de novo num gerador de imagens com "inpainting" só nessa faixa, e importar de volta para a imagem do mundo. Só nas emendas que o teste apontar.

Primeira rodada feita em 22/11/2026 (`Map/MapNeighbors.lua`, testes R14-09 a R14-14). Cada zona do continente perto da vista é desenhada com a arte dela (camada de arte e áreas exploradas) duas vezes: por baixo da zona aberta, recortada no território (`MapTerritory`: a terra e um pouco além, nunca mar), e por cima dela, recortada no miolo (`MapCore`: a terra de dentro do contorno). A zona aberta continua inteira, com o mar e a terra dela. Máscaras: `tools/import_map_masks.py` (44 zonas, 2 MB em TGA com RLE). Segunda rodada no mesmo dia, depois do primeiro teste (Tirisfal: a zona aberta com a moldura e o corte reto por cima de Pinhaprata, o mar em blocos): a zona aberta também recortada no território dela; os níveis das camadas tirados do quadro do mapa a cada troca (o miolo das vizinhas estava ficando por baixo da zona aberta); o mar além da borda como o do OpenMap, um campo liso da cor dele (`MapSeaField`) com o papel do mar (`MapSeaDark`, `MapSeaLight`), e a arte do continente só na terra e na costa (`MapBackLand`); as áreas não exploradas das vizinhas pintadas (`MapReveal`), um pouco mais escuras. Terceira rodada, depois dos prints de Orgrimmar, Sertões e Vale Gris: nada além da borda nas capitais (o retângulo pequeno delas ampliava a Durotar em blocos por cima de Orgrimmar); a arte do continente ampliada saiu de vez, trocada pelos campos lisos de cor do OpenMap (`MapLand` para a terra, `MapSeaField` para o mar); as não exploradas na cor normal; o papel do mar mais leve; nada da rota B numa zona sem as máscaras dela (fica a rota A). Mídia em `Map/Media/Stitch` (5 MB). Fica para depois, se o teste pedir: o acerto de cores entre zonas (`MapBand` e a paleta `MapGrade` do OpenMap) e os traços das ondas na costa (`MapHatch`).

- A pintura das zonas vizinhas também aparece além da borda, recortada no contorno da terra, com as cores casando entre zonas: igual ao OpenMap.
- Usaria as máscaras do OpenMap (cerca de 17 MB: `MapTerritory`, `MapCore`, `MapBand`). O código dele é MIT; as máscaras vêm da arte da Blizzard, o que serve para o nosso uso interno (o addon não é comercializado).
- 2 a 3 rodadas; é a parte mais delicada do mapa (camadas, máscaras, cores) e mexe fundo no `Map/OwnMap.lua`. Nada da rota A se perde: a B substitui o fundo borrado do continente pela pintura das vizinhas.
