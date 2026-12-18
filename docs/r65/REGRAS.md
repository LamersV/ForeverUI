# Rodada R65: regras comuns a todos os agentes

Projeto: `D:\Programs\World of Warcraft\_forever_\Interface\AddOns\!ForeverUI` (addon WoW do cliente "WoW Forever",
Interface 16001). O `.claude/CLAUDE.md` do projeto vale inteiro. Leia antes de codar: `docs/ARQUITETURA.md` seção 2
(a tabela "um padrão para cada necessidade" é obrigatória) e, se mexer em visual, `docs/DESIGN.md`.

Vários agentes trabalham AO MESMO TEMPO na mesma árvore. Por isso:

1. **Edite só os arquivos do seu escopo** (listados no seu pedido). Fora dele, só leitura. Se precisar mudar algo
   fora do escopo, **não mude**: descreva a mudança exata no relatório.
2. **Arquivos compartilhados** (`!ForeverUI.toc`, `.luacheckrc`, `Theme/Tokens.lua`, `Theme/Fonts.lua`,
   `docs/DESIGN.md`, `Map/Locale.lua`, e outros que o seu pedido marcar como compartilhados): só com a ferramenta
   **Edit** (nunca Write), inserções mínimas, cada uma com âncora única. Se o Edit falhar porque o arquivo mudou,
   releia o trecho e tente de novo. Nunca desfaça nem "conserte" o que outro agente escreveu.
3. **Git só leitura** (`diff`, `log`, `show`, `status`). Nada de add/commit/stash/checkout/reset/restore.
4. **Não edite** `docs/FUNCIONALIDADES.md`, `docs/PENDENCIAS.md`, `.claude/CLAUDE.md`, `docs/interfaces/`: quem
   consolida sou eu. Tudo vai para o seu relatório.
5. **Relatório** em `docs/r65/<SUA-LETRA>.md`, em português:
   - o que mudou (arquivo:linha) e por quê, decisões tomadas e alternativas descartadas;
   - **roteiro de teste no jogo**, linhas de tabela prontas:
     `| R65-<LETRA>-01 | Onde | O que fazer e o que esperar | ⬜ |` (curto, verificável, uma coisa por linha);
   - arquivos novos (pedem **reiniciar o jogo**) e entradas novas no TOC;
   - APIs do cliente novas confirmadas (onde confirmou) e fatos do cliente aprendidos;
   - o que ficou de fora / pendências / riscos; mudanças pedidas fora do seu escopo;
   - maquetes de `docs/interfaces/` que ficaram desatualizadas (qual página e o quê).
6. **Verificação antes de terminar:** `tools\bin\luacheck.exe . -q` (0 warnings / 0 errors nos SEUS arquivos;
   problema em arquivo de outro agente: anote no relatório, não mexa) e `python -I tools/check_strings.py`
   (0 "defined twice").
7. **Código:** comentários e textos-base em inglês; o ptBR por `F.AddStrings(english, portuguese)` no próprio
   arquivo, chaves com prefixo do módulo (únicas no addon todo). Nada de cor/tamanho/fonte literal: tokens
   (`T.color`, `T.RGBA`, `T.space`, `T.size`, `T.font`, `T.Play`). Ícones nossos pintados, nunca arte de interface
   do jogo (ícone de item/magia pode). Nunca grave campos num frame do jogo (use tabela fraca, `Kit.parts`).
   Ganchos com `hooksecurefunc`/`HookScript`; ganchos quentes por `Kit.Safe`; `OnUpdate` só ligado quando
   preciso. Valores secretos: `F.IsSecret`/`F.Readable*` antes de comparar ou fazer conta.
8. **API do jogo nova:** confirme que existe NESTE cliente (`temp/jogo/codigo/addons/blizzard_apidocumentationgenerated`
   e o código em `temp/jogo/codigo/addons`; para extrair mais código do jogo: `tools/game/casc.py`, veja
   `tools/game/README.md`) e ponha em `read_globals` do `.luacheckrc`.
9. **Referências:** EllesmereUI, DaylightUI e MapWise são só ideias: nunca copie código, texto, arte ou layout.
   `temp/jogo` não pode ser distribuído (não copie trechos para o addon).
10. **Economia:** leia só o necessário (Grep, `offset`/`limit`), não releia arquivos grandes inteiros. O caminho já
    está decidido no seu pedido: se ele se provar inviável, **pare e reporte** com a evidência, sem inventar outra
    arquitetura. Teste no jogo é do usuário: não diga que algo "funciona", diga "não testado no jogo".
11. **Resposta final** ao coordenador: no máximo 25 linhas, apontando para o relatório.
