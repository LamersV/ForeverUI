# ForeverMap

Mapa leve para o WoW Forever, feito para substituir o MapUtils no dia a dia.

> **Uso pessoal.** As localizações de entradas, portos, NPCs de missão e convergências vêm do MapUtils (D4KiR, "todos os direitos reservados"); as dos serviços das cidades, do QuestieDB (Questie, GPL-3.0). Este addon não deve ser distribuído.

## Como usar

- `/fmap` abre as opções (também pelo menu de addons do minimapa).
- `/way 45,2 33,1` marca um destino na sua zona; `/way <ID do mapa> 45,2 33,1` em outro mapa; `/way clear` tira. Se o TomTom estiver ativo, use `/fmap way ...`.

## Recursos

- **No mapa**, com clique para marcar o destino (o marcador e a seta são os do próprio jogo):
  - entradas de masmorras e raides, com a faixa de nível na cor da dificuldade;
  - barcos, zepelins e o metrô, com os destinos (clique direito abre o mapa do destino);
  - mestres de voo, com a asa na cor da facção; os não descobertos ficam cinza depois que você fala com um mestre de voo daquele continente;
  - NPCs com missões que o personagem pode pegar agora (nível, facção, raça, classe, missões anteriores, profissões e reputação), onde entregar as concluídas e, em cinza (desligado de início), onde entregar as que ainda estão em andamento. Em azul, as repetíveis (recompensas e entregas de reputação, desligável) e a entrega de diárias e repetíveis do registro. Com o mouse em cima ou como destino, a marca ganha um anel de seleção em volta. Ícones próximos se agrupam com um número;
  - convergências elementais (Horda) e linhas de Ley (Aliança), para personagens Skyborne (ou todos, por opção).
- **Serviços das cidades** (`Services.lua`): estalajadeiros, banqueiros, leiloeiros, correios, instrutores, estábulos, mestres de batalha, conserto, comida e reagentes do seu lado, nos mapas das zonas e cidades, cada tipo ligado ou não nas opções (conserto, comida e reagentes começam desligados). Ícones do mesmo tipo próximos se agrupam com um número.
- **Pontos do jogo** (`GamePins.lua`, desligável): as missões do registro no mapa-múndi ("..." em andamento, "?" dourado prontas, anel na rastreada) e as capitais (casa) ganham a arte pintada, em tamanho fixo na tela; clique e tooltip continuam os do jogo. `/fmap pinos` mostra o que o jogo desenha sob o cursor.
- **Mapa próprio** (`OwnMap.lua`, liga e desliga pelo botão junto do zoom, nas opções ou com `/fmap mapa`): o ForeverMap desenha o mapa por cima do do jogo, com a mesma arte, as áreas exploradas e o destaque da zona sob o cursor (as mesmas APIs que o jogo usa). Zoom suave, arrastar, seguir o personagem; clique numa zona abre, clique direito volta, Ctrl+clique marca o destino. Mostra os nossos pinos e, no nosso visual, as missões do registro (clique acompanha), os pontos de interesse, o destino, o personagem e o grupo. A janela e o registro de missões continuam os do jogo, cujo quadro do mapa fica escondido. O mapa próprio navega sozinho, sem trocar o mapa do jogo (um mapa trocado por um addon fica "contaminado" pelo resto da sessão e o jogo bloqueia os pinos em combate); a barra de navegação do jogo continua funcionando e o mapa próprio a acompanha. Desenha as áreas de todas as missões em andamento (`QuestAreas.lua`, com o quadro do próprio jogo para isso; o mapa do jogo mostra só a rastreada), com o tooltip dos objetivos, também no minimapa próprio (menos quando ele gira). Ainda não desenha as entradas de masmorra e as vinhetas do próprio jogo.
- **Minimapa próprio** (`OwnMinimap.lua`, liga e desliga nas opções do minimapa ou com `/fmap minimapa`): o ForeverMap desenha o minimapa por cima do do jogo, com as mesmas imagens (uma por quadrado de 533 jardas, listadas em `Data\MinimapTiles.lua` por `tools\game\minimap_tiles.py`), no zoom do jogo e girando com ele. Mostra os nossos ícones, a seta, o grupo, o destino (na borda quando está longe), a seta dourada na borda apontando para o que o jogo rastreia (o destino ou a missão selecionada) quando está fora de vista, o "?" das missões concluídas do registro (o do jogo fica coberto), e uma onda onde deram ping. No lugar dos pontinhos antigos do jogo, que não podem ser trocados, mostra os serviços das cidades (estalajadeiro, banqueiro, leiloeiro, conserto, correio, instrutores, comida e bebida, reagentes, estábulo, mestre de batalha) com os nossos ícones de rastreamento, só os que estão ligados no menu de rastreamento, do seu lado e, nos instrutores de classe, da sua classe. As posições vêm do banco do QuestieDB para o Forever (GPL-3.0), convertidas por `tools\convert_questie.py` para `Data\Services.lua`: baixe o .zip da versão mais recente do Questie (github.com/Questie/Questie/releases) e rode `python -I tools\convert_questie.py <zip>`. Vendedores de comida e de reagentes são os que vendem os itens dessas listas do Questie (comida, água, reagentes e venenos). O banco só tem os nomes em inglês: o nome e o título no idioma do jogo são pedidos ao servidor (por um link de criatura, como o tooltip do jogo) para os NPCs da zona, e guardados em `ForeverMapDB.npcNames`. O minimapa do jogo continua embaixo (zoom, clique para ping, menu de rastreamento) e volta sozinho em lugares fechados, em masmorras, fora dos dois continentes, enquanto você é um fantasma e, por opção, com um rastreamento de magia ligado (ervas, minérios, criaturas), porque esses pontos só ele desenha.
- **Filtro do mapa** (`MapFilter.lua`, botão da lupa junto do zoom): um menu para ligar e desligar cada tipo de ícone no mapa-múndi (entradas, transportes, voo, missões, entregas, repetíveis, convergências, raros, marcadores, áreas das missões e cada serviço das cidades), sem abrir as opções.
- **Zoom do mapa-múndi** (`MapZoom.lua`): rodinha, arraste, seguir o personagem, botões e alça de redimensionar, que mantém o formato do mapa (a altura acompanha a largura).
- **Painel de missões** ao lado do mapa (`QuestLog.lua`, desligável): os detalhes e o pergaminho ocupam toda a altura da janela; títulos e texto na fonte padrão do jogo; sob o título, nível na cor da dificuldade (e o mínimo para pegar), zona, XP e quanto do nível ela vale, e "pronta para entregar"; na lista, faixa verde nas prontas e objetivos feitos (2/3) nas outras.
- **Ícones pintados** (`Media\`), num estilo simples de contorno grosso para ler em 14-30 px: marcadores, rastreamento, entradas de masmorras e raides, barcos, zepelins, metrô, raros, mestres de voo, missões, convergências, botões do minimapa e a seta do personagem no mapa e no minimapa (desligável). Vêm de folhas PNG convertidas por `tools\import_icon_sheets.py`, que também grava os ícones do ForeverHub e do ForeverGroups nas pastas deles.
- **Raros vistos** (`Rares.lua`, desligável nas opções): o jogo só informa criaturas perto de você, então o mapa e o minimapa mostram os raros que você viu: vivos (há quanto tempo) ou mortos (desde quando). Eles vêm das vinhetas do jogo, quando o servidor as envia (posição exata), e das placas de nome, do alvo e do mouse (posição aproximada: onde você estava). A morte vem do registro de combate e da vida do raro à vista. Opcionalmente, aviso na tela e som quando um raro vivo aparece. Vivos ficam 30 min no mapa depois da última vez vistos; mortos, 1 h. `/fmap raros` lista os raros e as vinhetas que o jogo informa; `/fmap raros limpar` esquece todos. O registro de combate só é lido enquanto há um raro vivo no mapa.
- **Coordenadas** do jogador e do cursor no mapa-múndi, e do jogador no minimapa.
- **Nível das zonas** no mapa-múndi: a zona sob o cursor (num continente) ou a zona aberta, com a faixa de nível na cor da dificuldade para o personagem.
- **Mapa-múndi** transparente enquanto anda (opaco com o mouse em cima). Mover e escalar o mapa: pelo ForeverHub quando o mover dele está ligado; senão, pelo título do mapa e pela escala nas opções.

- **Minimapa** (`Minimap.lua`):
  - quadrado, num bloco com a borda das janelas do jogo e tamanho ajustável (o dos ícones também, à parte do mapa grande);
  - barra no topo: dia e noite, zona (colorida pelo JxJ), hora real e do jogo, calendário;
  - cantos com botões do mesmo tamanho e visual: rastreamento (com o correio embaixo), ForeverHub, ForeverGroups e o menu de addons do jogo, que mostra quantos addons há nele;
  - os botões de addons saem do minimapa e ficam no menu de addons (escondidos mesmo se o addon tentar devolvê-los);
  - menu de rastreamento sem opções que não existem no Forever nem nomes repetidos; clicar no botão com o menu aberto fecha;
  - zoom com a roda do mouse, que volta ao normal depois de alguns segundos;
  - clique direito no mapa também abre o menu de rastreamento;
  - os ícones do mapa (entradas, barcos, mestres de voo, NPCs de missão, raros) aparecem por perto, com clique para marcar o destino;
  - quem deu ping aparece com o nome.

  As opções que só valem depois de recarregar a interface dizem isso na dica, e a página mostra uma faixa com o botão Recarregar quando uma delas muda.

## Notas técnicas

- Os ícones são botões próprios sobre o mapa, sem registrar nada no código do mapa da Blizzard (só ganchos). Assim o mapa não fica "contaminado".
- Tudo só roda com o mapa aberto: a lista é montada ao trocar de mapa e só reposicionada ao dar zoom.
- Os dados dos NPCs de missão (cerca de 480 KB) só viram tabelas quando os ícones de missão estão ligados e são mostrados pela primeira vez. Com os ícones no minimapa, isso espera 5 segundos depois do login e o fim do combate (o mapa-múndi aberto carrega na hora).
- O registro de missões é lido por diferença: um objetivo cumprido só redesenha se alguma missão ficou pronta para entregar, e a disponibilidade só é recalculada ao aceitar, entregar ou abandonar missões, subir de nível, mudar perícias, reputação ou magias.
- As coordenadas do minimapa são calculadas sem criar tabelas a cada atualização.
- Ícones no minimapa: a lista e as posições no mundo são montadas só ao trocar de zona ou quando as missões mudam. As posições na tela são refeitas no máximo 20 vezes por segundo, e só se você andou, girou ou mudou o zoom.
- Dados gerados a partir dos arquivos do MapUtils por `tools\convert_maputils.py` (rodar de novo quando o MapUtils for atualizado: `python -I tools\convert_maputils.py`): `Data\Dungeons.lua`, `Data\Piers.lua`, `Data\Names.lua`, `Data\QuestGivers.lua` e `Data\Convergences.lua`. As regras do Forever do MapUtils já vêm aplicadas (entradas só do Forever, posições próprias do Forever, sem TBC). As convergências trazem os pontos próprios do MapUtils e os do Wowhead separados e são juntadas no jogo como ele faz: um ponto do Wowhead substitui os próprios a até 40 jardas.
