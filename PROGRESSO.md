# Progresso da Lid

## Fase 0 · Preparação (portão passou em dez/2026)
**Pronto:** comando para guardar a chave no cofre do sistema, teste do "oi" com custo, mensagens de erro em português, guia no LEIA-ME.

**Testado e funcionou (no computador da nuvem, Linux):** os 5 testes automáticos (custo, junção do texto, recusa, cofre falso, chave ausente) e a mensagem clara quando o cofre não está disponível.

**Testado pelo Pedro no Windows:** instalação com `uv`, chave guardada no cofre do Windows e o teste do "oi" respondendo.

**Escolhas:** modelo `claude-sonnet-5-5` (US$ 2 / US$ 10 por milhão de tokens), esforço baixo para respostas curtas. Se o modelo recusar um pedido, a API tenta de novo em um modelo reserva (`fallbacks: "default"`).

**Custo medido:** o Pedro não informou o valor exato do teste do "oi".

**Pendente de confirmação:** limite de US$ 5 ativo no painel da Anthropic.
