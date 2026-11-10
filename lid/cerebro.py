"""Cérebro da Lid: uma interface única, pensar(), para poder trocar de provedor depois."""
from dataclasses import dataclass

import anthropic

from lid import cofre

MODELO = "claude-sonnet-5-5"

# US$ por 1 milhão de tokens (entrada, saída). Conferido em nov/2026; reconfira em
# https://platform.claude.com/docs/en/about-claude/pricing antes de confiar.
# claude-sonnet-5 está aqui porque é para onde a API manda o pedido se o Sonnet 5.5 recusar.
PRECOS = {
    "claude-sonnet-5-5": (2.00, 10.00),
    "claude-sonnet-5": (2.00, 10.00),
    "claude-haiku-5-5": (0.10, 0.50),
}


@dataclass
class Resposta:
    texto: str
    modelo: str
    tokens_entrada: int
    tokens_saida: int
    custo_usd: float
    recusada: bool = False


def custo(modelo: str, tokens_entrada: int, tokens_saida: int) -> float:
    entrada, saida = PRECOS.get(modelo, PRECOS[MODELO])
    return (tokens_entrada * entrada + tokens_saida * saida) / 1_000_000


def _cliente() -> anthropic.Anthropic:
    return anthropic.Anthropic(api_key=cofre.ler(), max_retries=3)


def pensar(mensagens: list[dict], sistema: str = "", esforco: str = "low",
           cliente: anthropic.Anthropic | None = None) -> Resposta:
    cliente = cliente or _cliente()
    resposta = cliente.beta.messages.create(
        model=MODELO,
        max_tokens=16000,
        system=sistema or anthropic.omit,
        messages=mensagens,
        output_config={"effort": esforco},
        # se o modelo recusar por segurança, a API tenta de novo num modelo reserva
        betas=["server-side-fallback-2026-07-01"],
        fallbacks="default",
    )
    uso = resposta.usage
    entrada = uso.input_tokens + (uso.cache_creation_input_tokens or 0) + (uso.cache_read_input_tokens or 0)
    gasto = custo(resposta.model, entrada, uso.output_tokens)
    if resposta.stop_reason == "refusal":
        return Resposta("Desculpa, não consigo ajudar com esse pedido.", resposta.model,
                        entrada, uso.output_tokens, gasto, recusada=True)
    texto = "".join(bloco.text for bloco in resposta.content if bloco.type == "text").strip()
    return Resposta(texto, resposta.model, entrada, uso.output_tokens, gasto)
