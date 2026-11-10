# Progresso da Lid

## Fase 0 · Preparação (em andamento)
**Pronto:** comando para guardar a chave no cofre do sistema, teste do "oi" com custo, mensagens de erro em português, guia no LEIA-ME.

**Testado e funcionou (no computador da nuvem, Linux):** os 5 testes automáticos (custo, junção do texto, recusa, cofre falso, chave ausente) e a mensagem clara quando o cofre não está disponível.

**Ainda não testado:** a chamada real à Anthropic, o cofre do Windows e o `uv` no Windows. Isso é o portão, feito pelo Pedro no PC dele.

**Escolhas:** modelo `claude-sonnet-5-5` (US$ 2 / US$ 10 por milhão de tokens), esforço baixo para respostas curtas. Se o modelo recusar um pedido, a API tenta de novo em um modelo reserva (`fallbacks: "default"`).

**Custo medido:** ainda não medido.
