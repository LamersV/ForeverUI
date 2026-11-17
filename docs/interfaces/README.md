# Mockups HTML das interfaces

Uma página HTML por interface do ForeverUI, desenhada 1:1 com o jogo (escala de interface 1.0), para
conferir o visual e pedir ajustes citando os marcadores numerados. Abra `index.html` no navegador.

Não é código do addon: nada aqui é carregado pelo jogo. Quando uma interface mudar no Lua, atualize a
página dela.

## Estrutura

```
docs/interfaces/
  index.html            navegação (lista à esquerda, página num quadro à direita; #arquivo abre direto)
  <interface>.html      uma página por interface (a lista está no GROUPS do index.html)
  assets/foui.css       tokens (cópia de Theme/Tokens.lua) e peças do tema
  assets/foui.js        botão que mostra/esconde os marcadores
  assets/fonts/         fontes do jogo extraídas (fora do git e nunca publicadas)
  img/<caminho>.png     a arte do addon (todo .tga), no mesmo caminho do addon: img/Media/Tabs/char_pvp.png
  img/game/<nome>.png   ícones e texturas do jogo, extraídos sob demanda
```

## Ferramentas (rodar na raiz do addon)

| Comando | O que faz |
|---|---|
| `python -I tools/html/assets.py` | converte toda a arte .tga do addon para `img/` (só o que mudou) |
| `python -I tools/html/assets.py icon INV_Misc_Bag_08 Spell_Holy_Heal …` | extrai ícones do jogo (`Interface\Icons\NOME`) para `img/game/<nome minúsculo>.png` |
| `python -I tools/html/assets.py file interface/buttons/ui-checkbox-check …` | extrai qualquer textura do jogo pelo caminho (vai para `img/game/<nome do arquivo>.png`) |
| `python -I tools/html/l10n.py CHAVE …` / `--grep palavra` / `--file Hub/Locale.lua` | o texto em português das strings `L.CHAVE` |
| `sh tools/html/shot.sh docs/interfaces/x.html saida.png 1400 1600` | captura de tela da página (Chrome sem janela) |

## Como montar uma página

Copie a estrutura de `opcoes.html` (é o modelo):

1. `<head>` com `<title>` (nome da interface), `assets/foui.css`, `assets/foui.js` e um `<style>` só da página.
2. `header.page-head`: migalha (`Interfaces do ForeverUI · grupo`), `h1`, como abrir no jogo, arquivos de código, botão `#toggle-mk`.
3. `p.intro`: 2 ou 3 frases sobre o que é a interface.
4. Uma ou mais `section.scene`, cada uma com `h2` (+ `small` com o estado mostrado), `div.stage` com a interface e `ol.legend`.
5. `div.notes` com "O que o HTML não mostra" (animações, 3D, estados que dependem do jogo).

Regras:

- **Medidas do código.** Larguras, alturas, espaços e cores vêm das constantes do Lua (`WIDTH`, `T.size.row`, `SetSize`...). Na dúvida, aproxime e diga na nota.
- **Textos do código, em português.** Use `tools/html/l10n.py`; textos do próprio jogo (nomes de abas da Blizzard etc.) em português do cliente. Dados de exemplo (nomes de jogadores, itens, missões) realistas para o WoW clássico.
- **Peças do tema primeiro.** Use as classes de `foui.css` (`.fw` janela, `.fb` botão, `.fc` caixa, `.fs` slider, `.fi` campo, `.fd` menu, `.ftabs`, `.fnav`, `.flist`/`.frow`, `.fcard`, `.fhead`, `.slot`, `.fbar`, `.ftip`, `.medal`, `.sidetab`, `.money`, `.glyph g-*`). O que for só da página vai no `<style>` dela; não edite `foui.css` sem necessidade geral.
- **Ícones de verdade.** Arte do addon em `img/...`; ícones do jogo extraídos com `assets.py icon`. Sem o ícone, `<span class="ico ph">X</span>`.
- **Marcadores.** `<span class="mk" style="left:Xpx;top:Ypx">N</span>` dentro de um elemento com `position: relative` (a janela `.fw`, a barra de título e `.has-mk` já são). Cada número tem uma linha na `ol.legend`: nome da peça em negrito, o que faz e `span.src` com arquivo:linha.
- Sem bibliotecas externas e sem caminhos absolutos: tudo relativo à pasta, para funcionar aberto do disco e publicado.
