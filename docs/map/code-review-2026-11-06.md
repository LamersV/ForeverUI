# Revisão: desempenho e opções do ForeverMap

**Data:** 2026-11-06

**Escopo:**
- O ForeverMap inteiro (cerca de 3,6 mil linhas, sem contar os dados gerados): desempenho e a página de opções (UX).
- As correções da revisão de 05/11 (no ForeverHub, `docs/code-review-2026-11-05.md`) foram conferidas e continuam no lugar: registro de missões lido por diferença, ícones do minimapa refeitos só ao trocar de zona, atualizações agrupadas.
- **Nada foi medido no jogo.**

## Resumo

O código continua bem. Tudo que roda por quadro só roda com o mapa aberto ou com o jogador andando, e com limite de frequência.

Sobrou um ponto relevante: dois eventos frequentes refaziam a avaliação de todas as missões da zona e a reconstrução dos ícones do minimapa. O resto são ajustes pequenos.

A página de opções era uma só e misturava assuntos. Agora segue o mesmo modelo do ForeverHub.

## Achados e status

| | Achado | Local | Status |
|---|---|---|---|
| 🟠 A-01 | `SKILL_LINES_CHANGED` (perícia de arma sobe a cada poucos golpes) e `UPDATE_FACTION` (reputação a cada abate em algumas zonas) marcavam a disponibilidade como velha e reconstruíam os ícones do minimapa a cada vez. | `Quests.lua` | ✅ Os dois passam a ser lidos no máximo a cada 10 s. Aceitar, entregar ou abandonar missões e subir de nível continuam na hora. |
| 🟡 M-01 | O nível das zonas perguntava ao jogo a faixa de nível e a zona sob o cursor 10 vezes por segundo, mesmo com o cursor parado. Cada `GetMapInfoAtPosition` cria uma tabela. | `ZoneLevels.lua` | ✅ Faixa guardada por mapa. A zona sob o cursor só é perguntada de novo quando o cursor anda ou o mapa muda. |
| 🟢 B-01 | A linha de coordenadas do mapa montava o texto 20 vezes por segundo para depois comparar. | `Coords.lua` | ✅ Compara primeiro as posições, na precisão mostrada (0,1); só monta o texto quando um número muda. |
| 🟢 B-02 | O dia do mês no calendário era reescrito a cada segundo. | `Minimap.lua` | ✅ Só quando muda. |
| — | Ícones do minimapa ao andar: até 20 passadas por segundo, só com movimento, giro ou zoom. | `Minimap.lua` | Conferido: custo proporcional aos ícones da zona, sem lixo. Sem mudança. |

## Opções

**Problemas:**
1. **Assuntos misturados:**
   - as coordenadas do minimapa ficavam na seção do mapa;
   - o nível das zonas ficava junto com a transparência;
   - não estava claro que os ícones do minimapa seguem as escolhas do mapa.
2. **O "*" para opções de recarregar,** com aviso no chat, sem botão.
3. **Dependências não apareciam:** a opacidade sem a transparência, a volta do zoom sem o zoom pela roda.
4. **Rótulos longos** com a explicação dentro do rótulo.

**Feito:**
- **Página inicial:** comandos, `/way` e o crédito dos dados.
- **Subpágina Mapa-múndi:**
  - **Ícones:** entradas, transportes, mestres de voo, NPCs de missão e entregas, além do tamanho dos ícones;
  - **Informações:** coordenadas e nível das zonas;
  - **Janela:** transparência, opacidade, escala e posição.
- **Subpágina Minimapa:**
  - **Formato e botões:** quadrado, tamanho, botões só com o mouse em cima e esconder os botões de addons;
  - **Zoom:** roda do mouse e tempo de volta;
  - **Ícones e informações:** ícones por perto, menu de rastreamento, ping e coordenadas.
- **Mesmo comportamento do ForeverHub:**
  - opções filhas apagadas quando a mãe está desligada;
  - explicações na dica de cada opção;
  - faixa "Recarregar" no pé das páginas quando uma opção que precisa de /reload muda.
