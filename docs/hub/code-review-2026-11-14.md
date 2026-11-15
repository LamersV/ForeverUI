# Revisão completa do ForeverHub

**Data:** 2026-11-14

**Escopo:**
- **Lido:** o ForeverHub inteiro, 50 arquivos e cerca de 17 mil linhas, linha por linha.
- **Como:** sete revisores, cada um com um grupo de módulos:
  1. Core, opções e erros
  2. Bolsas
  3. Utilidades
  4. Missões e profissões
  5. Chat
  6. Brilho, parte principal
  7. Brilho, efeitos e janela

  Cada achado foi conferido no código antes da correção. No fim, um verificador independente revisou o diff inteiro.
- **Referência:** o código da Blizzard no ramo `classic_era` do wow-ui-source.
- **Fora do escopo:** o ForeverMap e o ForeverGroups.
- **Nada foi testado no jogo.**

## Resumo executivo

Os problemas mais graves eram de **contaminação (taint) no chat**:
- A barra de canais gravava o tipo de chat na caixa de texto pelo código do addon.
- O ForeverHub trocava o `AddMessage` de cada janela de chat.

O jogo lê o tipo de chat da caixa padrão antes de rodar cada linha de macro (`MacroExecutionManager`). Por isso, depois de usar a barra, ou depois de responder um sussurro, macros com `/cast` e `/use` podiam ser bloqueadas em combate, com a culpa no ForeverHub.

Também havia problemas que causam perda real:
- O botão "abrir caixa" **vendia a caixa** se fosse clicado com o vendedor aberto.
- O reabastecimento gastava o dinheiro que o conserto ainda ia usar.
- O "Pegar tudo" do correio podia travar numa carta que não podia ser pega.

## Correções

### Chat (contaminação)
- **Linhas do chat:** o `AddMessage` agora só recebe um gancho. A linha é reescrita (canais abreviados, ícone e nível) com `TransformMessages`, a barreira segura que o próprio jogo oferece aos addons.
- **Barra de canais:** o clique não abre mais a caixa de texto num canal. Nenhum caminho do addon faz isso sem contaminar. Decisão do usuário: o clique, esquerdo ou direito, agora abre a aba só daquele canal.
- **Alt+clique para convidar:** nunca funcionava, porque os links de jogador não chegam ao `SetItemRef`. Agora usa o evento `ChatFrame.OnHyperlinkClick`. A janela de sussurro que o jogo abre fica aberta (Esc fecha): fechá-la pelo addon contaminaria a caixa.
- **Opção "abas só com o mouse em cima":** removida. Os valores já são 0 neste cliente, e gravar as globais só contaminava.
- **Abas de canal:**
  - usam os métodos da própria janela (os `ChatFrame_*` são só apelidos obsoletos);
  - não tomam mais a janela 10 quando todas estão em uso.
- **Histórico:**
  - não acumula mais a linha "mensagens anteriores";
  - não guarda mais os nomes Battle.net (`|K`), que só valem na sessão.
- **Destaque e nomes:**
  - o destaque do nome e das palavras só pega palavras inteiras;
  - `|r` foi adicionado aos trechos ignorados;
  - o ícone de classe não é mais adicionado duas vezes.

### Bolsas
- **Abrir caixa:** o botão fica escondido e bloqueado com vendedor, banco, correio, troca ou leilão abertos.
- **Rodapé:** as moedas não ficam mais por cima do botão de abrir caixas e da munição. O rodapé agora divide o espaço.
- **Reabastecer:** respeita o dinheiro reservado para o conserto, incluindo a volta para o próprio ouro quando o conserto pela guilda falha.
- **Fechar a janela:** esconde os quadros do jogo diretamente, sem `CloseAllBags()` (que gravava `FRAME_THAT_OPENED_BAGS` pelo addon).
- **Erro de Lua:** apagar um personagem que a outra janela estava mostrando dava erro.
- **Itens inutilizáveis:** a marca não aparece mais nas bolsas de outro personagem, e itens ainda não carregados não ficam em cache.
- **Moedas:** desmarcar moedas pelo menu funciona também no caminho antigo da API.
- **Outros:**
  - a aba de moedas é carregada sob demanda;
  - "organizar" verifica se a função existe;
  - os botões novos não ficam com âncora do modelo;
  - aviso de munição quando o espaço fica vazio.

### Utilidades
- **Correio, "Pegar tudo":**
  - espera o servidor responder;
  - pula só o tipo de retirada que falhou (item único, limite de ouro), sem pular cartas idênticas;
  - uma segunda execução não corre junto com a primeira.
- **Automação:**
  - não fecha mais o pedido de ressurreição pelo addon (o jogo fecha sozinho);
  - verifica valor secreto;
  - não lê a dica do saque com as duas opções desligadas.
- **Níveis de item:** não aparecem mais nos botões da barra de bolsas.
- **Mover janelas:** Shift+clique direito restaura também as posições salvas antes de um `/reload`; "restaurar tudo" em combate espera o combate acabar.
- **Melhoria:** uma arma de duas mãos não é mais comparada com metade do nível da mão secundária.
- **`/fh disableold`:**
  - não desativa mais o Leatrix Plus;
  - não desativa o addon substituto de um módulo que está desligado no ForeverHub.
- **`/fh cvars reset`:** só restaura os valores mudados pelo ForeverHub.

### Core, opções e erros
- **Eventos, fila de combate e chamadas adiadas:** o erro de um módulo não interrompe mais os outros. A chamada adiada pedida durante outra fica para o quadro seguinte.
- **Inicialização dos módulos:** os erros guardam a pilha e as variáveis do ponto onde aconteceram.
- **Capturador de erros:**
  - um erro repetido só é contado, sem limite;
  - o limite vale para erros novos;
  - o aviso de "erros demais" aparece uma vez por enxurrada.
- **Janela de erros:** não volta ao topo nem perde a seleção quando o mesmo erro se repete.
- **Barras deslizantes:**
  - a rodinha rola a página e não muda mais o valor que passa embaixo do cursor;
  - ao arrastar, o valor é aplicado ao soltar.

### Missões, profissões e lembretes
- **Melhor recompensa:**
  - as marcas saem quando a janela fecha;
  - os botões não são mais criados pelo addon.
- **Opção de nível das missões:** não manda mais o rastreador do jogo se redesenhar a partir do addon.
- **Lembretes:**
  - reconhecem os buffs de grupo (Brilho Arcano, Prece de Fortitude, Dádiva da Natureza, Bênçãos Maiores);
  - lançam sempre em você mesmo;
  - somem no voo e no Sacrifício Demoníaco;
  - lembram a armadura de mago usada por último.
- **Farol de missão:** não faz trabalho com a opção desligada e não relê as criaturas a cada mudança de cor ou tamanho.
- **Lista de compras:**
  - o botão Comprar espera as bolsas atualizarem;
  - as receitas usam no máximo metade das linhas;
  - a dica e o consumo da lista respeitam a opção desligada.

### Brilho dos objetos
- **Configurações do jogo (CVars):**
  - voltam ao valor do jogador também quando o módulo começa desligado (por exemplo, depois de um `/reload` em combate);
  - uma mudança feita pelo jogador nas opções do jogo passa a ser o valor devolvido.
- **Combate em instância:** com "esconder em instâncias", a placa do jogo não é mais aberta.
- **Botão da tecla de interação:** a rodinha não troca mais a tecla sem querer.
- **Remover a tecla:** remove as duas.
- **Prévia 3D:**
  - lê a caixa do modelo no formato atual (`Vector3D`);
  - mostra o aviso quando o modelo não carrega.
- **Cor:** cancelar restaura a cor original.
- **Placas de nome depois de `/reload`:** voltam a ser lidas (`unitToken`).
- **"Restaurar padrão":** não deixa mais a silhueta rodando.

## Segunda leva (2026-11-15): os itens que tinham ficado de fora

- **Brilho:**
  - **Verificação:** o laço dorme quando não há objeto mirado e acorda com o evento de novo alvo, com qualquer reavaliação ou com o registro de missões.
  - **Eventos:**
    - em combate, só a placa do alvo (ou de um objeto) é avaliada;
    - os eventos de canalização são só do jogador.
  - **"Esconder trancados":** respeita a espera anti-piscar na beira do alcance.
  - **Placas:** a placa do próprio alvo vem antes da de qualquer objeto.
  - **Baús aprendidos:** objetos de missão saqueados não viram "baú", e a lista salva tem limite.
  - **Limpeza:**
    - os acentos maiúsculos estão completos;
    - "jardas" no português;
    - código morto removido;
    - a confirmação do "Restaurar padrão" usa um timer em vez de rodar a cada quadro;
    - o arrastar da prévia não cria tabelas.
- **Bolsas:**
  - `BAG_UPDATE` redesenha só os espaços que mudaram;
  - o `/fh bankinfo` mostra todos os retornos;
  - código morto removido.
- **Desencantar:** tem interruptor próprio, que vale para o ícone nas bolsas e para as linhas da dica.
- **Profissões:**
  - o guia e a lista se limpam ao abrir a profissão de outra pessoa;
  - o índice de receitas só é refeito quando as receitas mudam;
  - código morto removido.
- **Chat:**
  - as janelas de sussurro temporárias (ChatFrame11 e seguintes) recebem visual, botões e ajuste de tamanho;
  - as abas de canal seguem o canal pelo nome, não pelo número, que muda entre sessões;
  - a verificação de janela livre ignora as janelas internas do jogo.

## Pendências conhecidas

- **Abas de canal (`FCF_OpenNewWindow`):** abrir uma aba pelo addon ainda grava `LAST_ACTIVE_CHAT_EDIT_BOX`. É um risco menor e não há caminho seguro neste cliente; foi mantido por decisão do usuário.
- **Título das missões:** com o nível na frente, um título longo pode passar de uma linha no rastreador. É só visual; impedir a quebra cortaria títulos que o jogo quebra de propósito.
