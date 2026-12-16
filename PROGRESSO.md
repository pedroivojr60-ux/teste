# Progresso da Lid

## Fase 0 · Preparação (portão passou em dez/2026)
**Pronto:** comando para guardar a chave no cofre do sistema, teste do "oi" com custo, mensagens de erro em português, guia no LEIA-ME.

**Testado e funcionou (no computador da nuvem, Linux):** os 5 testes automáticos (custo, junção do texto, recusa, cofre falso, chave ausente) e a mensagem clara quando o cofre não está disponível.

**Testado pelo Pedro no Windows:** instalação com `uv`, chave guardada no cofre do Windows e o teste do "oi" respondendo.

**Escolhas:** modelo `claude-sonnet-5-5` (US$ 2 / US$ 10 por milhão de tokens), esforço baixo para respostas curtas. Se o modelo recusar um pedido, a API tenta de novo em um modelo reserva (`fallbacks: "default"`).

**Custo medido:** o Pedro não informou o valor exato do teste do "oi".

**Pendente de confirmação:** limite de US$ 5 ativo no painel da Anthropic.

## Fase 1 · Chat no navegador (portão passou em dez/2026)
**Pronto:** `iniciar.bat`, servidor local (só `127.0.0.1`, com senha nova a cada vez que liga), página de conversa com resposta em pedaços, custo por resposta e total da conversa, botão de nova conversa, avisos claros quando a internet cai ou a Lid está desligada, persona da Lid (Apêndice A).

**Testado e funcionou (no computador da nuvem):** 15 testes automáticos, incluindo o fluxo real do SDK com a API simulada, senha obrigatória, 10 trocas somando o custo, recusa fora do histórico e internet caída. A página foi aberta num navegador de teste: a resposta apareceu com o custo, e com o servidor desligado apareceu o aviso.

**Testado pelo Pedro no Windows:** o `iniciar.bat` e a conversa real pela página ("deu certo, funcionou").

**Ainda não medido:** o cache de prompt reduzindo o custo de verdade (a persona é curta: o cache só deve começar a valer quando a conversa crescer).

**Escolhas:** o histórico guarda a resposta inteira da API (inclusive os blocos de pensamento, como a API exige); uma resposta recusada sai do histórico junto com a pergunta. Data e hora ficaram de fora da persona por enquanto, para não quebrar o cache.

## Fase 2 · Memória (portão passou em dez/2026)
**Pronto:** memória em `dados/memoria.db` (SQLite, fora do git) com fatos e registro das conversas com busca sem acento; ferramentas `lembrar`, `esquecer` e `buscar_memoria`; detecção de contradição (a Lid pergunta qual vale antes de trocar um fato); bloqueio de senha, chave, CPF e cartão no código; data de hoje, fatos e os 5 trechos mais parecidos de conversas anteriores vão junto de cada mensagem, marcados como dado; painel **Memória** na página para ver, esquecer, apagar um período e exportar; cada ferramenta usada aparece na resposta (🧠, 🧹, 🔎).

**Testado e funcionou (no computador da nuvem):** 29 testes automáticos, incluindo uma rodada completa com ferramenta pelo SDK (API simulada), contradição, busca "reuniao" → "reunião", segredos recusados e o fato continuando lá depois de reabrir o arquivo. O painel foi usado num navegador de teste: guardar, listar, esquecer e apagar período funcionaram.

**Testado pelo Pedro no Windows:** o portão da memória com o Claude de verdade ("deu certo, próximo passo").

**Escolhas:** as lembranças vão dentro da mensagem do Pedro (e não no prompt de sistema), para não quebrar o cache nem o pensamento guardado. A Lid não tem ferramenta para apagar conversas: só o Pedro, pelo painel, com confirmação. A camada de resumos diários do manual ficou para depois: com poucas conversas, a busca basta.

**Pendente:** reduzir o tamanho do bloco de memória quando houver muitos fatos (hoje vão até 100 por mensagem).

## Fase 3 · Mãos que só leem (aguardando o portão)
**Pronto:** portão de risco no código (`lid/gate.py`, Apêndice B): toda ferramenta tem cor (V só lê, A muda algo que dá para desfazer, R sem volta) e quem confirma é o Pedro, com um clique na página; registro de tudo em `dados/auditoria.jsonl`, só acrescentando; teto de gasto diário (`dados/gasto.json`, padrão US$ 0,50); botão **Parar ✋** e tecla Esc que interrompem a resposta e as ferramentas no meio; ferramentas de leitura: listar pasta, o que ocupa espaço (só mostra), programas abertos, uso do computador e ver o registro; pastas permitidas em `dados/config.toml` (padrão: Downloads), com o caminho real conferido (sem `..` nem atalhos para fora) e bloqueio de `.env`, `.ssh`, chaves e dados do navegador; painel **Registro** na página; `esquecer` virou amarelo e pede confirmação.

**Testado e funcionou (no computador da nuvem):** 55 testes automáticos (26 novos): caminhos proibidos recusados (`..`, absoluto fora, `.env`, `.ssh`, atalho para fora), espaço sem apagar nada, cores do portão (verde direto, amarelo com "sempre", vermelho toda vez), teto diário, registro só acrescentando, Parar no meio da varredura, do texto (pelo SDK com API simulada) e do servidor, e o cartão de confirmação esperando o clique. Num navegador de teste: o botão Parar e o Esc pararam a resposta, o cartão apareceu e o "Sim" funcionou, e o Registro mostrou tudo.

**Ainda não testado:** no Windows de verdade (caminhos `C:\`, pasta Downloads, `psutil` lendo os programas) e o Claude de verdade escolhendo as ferramentas. Isso é o portão.

**Escolhas:** nenhuma ferramenta desta fase muda arquivos. O "sim, sempre" vale só até fechar a Lid. Sem clique em 5 minutos, a confirmação conta como "não". Ao apertar Parar, a resposta pela metade não entra no histórico, e o custo dela é aproximado (a API só conta a saída no fim).

**Pendente para a Fase 4:** ações amarelas e vermelhas de verdade (mover para a quarentena, criar arquivos), modo simulação e perfil separado do navegador.

