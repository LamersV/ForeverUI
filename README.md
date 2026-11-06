# ForeverMap

Mapa leve para o WoW Forever, feito para substituir o MapUtils no dia a dia.

> **Uso pessoal.** As localizações de entradas, portos e NPCs de missão vêm do MapUtils (D4KiR, "todos os direitos reservados"). Este addon não deve ser distribuído.

## Como usar

- `/fmap` abre as opções (também pelo menu de addons do minimapa).
- `/way 45,2 33,1` marca um destino na sua zona; `/way <ID do mapa> 45,2 33,1` em outro mapa; `/way clear` tira. Se o TomTom estiver ativo, use `/fmap way ...`.

## Recursos

- **No mapa**, com clique para marcar o destino (o marcador e a seta são os do próprio jogo):
  - entradas de masmorras e raides, com a faixa de nível na cor da dificuldade;
  - barcos, zepelins e o metrô, com os destinos (clique direito abre o mapa do destino);
  - mestres de voo; os não descobertos ficam apagados depois que você fala com um mestre de voo daquele continente;
  - NPCs com missões que o personagem pode pegar agora (nível, facção, raça, classe, missões anteriores, profissões e reputação) e onde entregar as concluídas. Ícones próximos se agrupam com um número.
- **Coordenadas** do jogador e do cursor no mapa-múndi, e do jogador no minimapa.
- **Mapa-múndi** transparente enquanto anda (opaco com o mouse em cima). Mover e escalar o mapa: pelo ForeverHub quando o mover dele está ligado; senão, pelo título do mapa e pela escala nas opções.

- **Minimapa** (`Minimap.lua`):
  - quadrado, com a borda das janelas do jogo e tamanho ajustável; a barra da zona da Blizzard fica (ela já colore a zona pelo JxJ);
  - rastreamento, calendário, relógio e menu de addons só aparecem com o mouse em cima, nos lugares de sempre;
  - os botões de addons saem do minimapa (ficam escondidos mesmo se o addon tentar devolvê-los); o botão de bolsa no canto inferior direito abre o menu de addons do jogo, com qualquer clique, e mostra quantos addons há nele;
  - zoom com a roda do mouse, que volta ao normal depois de alguns segundos;
  - clique direito abre o menu de rastreamento;
  - os ícones do mapa (entradas, barcos, mestres de voo, NPCs de missão) aparecem por perto, com clique para marcar o destino;
  - quem deu ping aparece com o nome.

  As opções com * na página de opções valem depois de `/reload`.

## Notas técnicas

- Os ícones são botões próprios sobre o mapa, sem registrar nada no código do mapa da Blizzard (só ganchos). Assim o mapa não fica "contaminado".
- Tudo só roda com o mapa aberto: a lista é montada ao trocar de mapa e só reposicionada ao dar zoom.
- Os dados dos NPCs de missão (cerca de 480 KB) só viram tabelas quando os ícones de missão estão ligados e são mostrados pela primeira vez. Com os ícones no minimapa, isso espera 5 segundos depois do login e o fim do combate (o mapa-múndi aberto carrega na hora).
- O registro de missões é lido por diferença: um objetivo cumprido só redesenha se alguma missão ficou pronta para entregar, e a disponibilidade só é recalculada ao aceitar, entregar ou abandonar missões, subir de nível, mudar perícias, reputação ou magias.
- As coordenadas do minimapa são calculadas sem criar tabelas a cada atualização.
- Ícones no minimapa: a lista e as posições no mundo são montadas só ao trocar de zona ou quando as missões mudam. As posições na tela são refeitas no máximo 20 vezes por segundo, e só se você andou, girou ou mudou o zoom.
- Dados gerados por um script a partir dos arquivos do MapUtils: `Data\Dungeons.lua`, `Data\Piers.lua`, `Data\Names.lua` e `Data\QuestGivers.lua`.
