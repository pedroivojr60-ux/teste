# Progresso da Lid

## Fase 0 · Preparação (portão passou em dez/2026)
**Pronto:** comando para guardar a chave no cofre do sistema, teste do "oi" com custo, mensagens de erro em português, guia no LEIA-ME.

**Testado e funcionou (no computador da nuvem, Linux):** os 5 testes automáticos (custo, junção do texto, recusa, cofre falso, chave ausente) e a mensagem clara quando o cofre não está disponível.

**Testado pelo Pedro no Windows:** instalação com `uv`, chave guardada no cofre do Windows e o teste do "oi" respondendo.

**Escolhas:** modelo `claude-sonnet-5-5` (US$ 2 / US$ 10 por milhão de tokens), esforço baixo para respostas curtas. Se o modelo recusar um pedido, a API tenta de novo em um modelo reserva (`fallbacks: "default"`).

**Custo medido:** o Pedro não informou o valor exato do teste do "oi".

**Pendente de confirmação:** limite de US$ 5 ativo no painel da Anthropic.

## Fase 1 · Chat no navegador (aguardando o portão)
**Pronto:** `iniciar.bat`, servidor local (só `127.0.0.1`, com senha nova a cada vez que liga), página de conversa com resposta em pedaços, custo por resposta e total da conversa, botão de nova conversa, avisos claros quando a internet cai ou a Lid está desligada, persona da Lid (Apêndice A).

**Testado e funcionou (no computador da nuvem):** 15 testes automáticos, incluindo o fluxo real do SDK com a API simulada, senha obrigatória, 10 trocas somando o custo, recusa fora do histórico e internet caída. A página foi aberta num navegador de teste: a resposta apareceu com o custo, e com o servidor desligado apareceu o aviso.

**Ainda não testado:** conversa real com o Claude pela página, o `iniciar.bat` no Windows, e o cache de prompt reduzindo o custo de verdade (a persona é curta: o cache só deve começar a valer quando a conversa crescer).

**Escolhas:** o histórico guarda a resposta inteira da API (inclusive os blocos de pensamento, como a API exige); uma resposta recusada sai do histórico junto com a pergunta. Data e hora ficaram de fora da persona por enquanto, para não quebrar o cache.
