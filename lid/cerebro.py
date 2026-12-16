"""Cérebro da Lid: uma interface única, pensar(), para poder trocar de provedor depois."""
from collections.abc import Iterator
from dataclasses import dataclass, field

import anthropic

from lid import cofre

MODELO = "claude-sonnet-5-5"

# US$ por 1 milhão de tokens: (entrada, saída, leitura de cache). Escrita de cache custa
# 1,25x a entrada. Conferido em dez/2026; reconfira em
# https://platform.claude.com/docs/en/about-claude/pricing antes de confiar.
# claude-sonnet-5 está aqui porque é para onde a API manda o pedido se o Sonnet 5.5 recusar.
PRECOS = {
    "claude-sonnet-5-5": (2.00, 10.00, 0.10),
    "claude-sonnet-5": (2.00, 10.00, 0.20),
    "claude-haiku-5-5": (0.10, 0.50, 0.01),
}
ESCRITA_CACHE = 1.25

RECUSA = "Desculpa, não consigo ajudar com esse pedido."


@dataclass
class Resposta:
    texto: str
    modelo: str
    tokens_entrada: int
    tokens_saida: int
    custo_usd: float
    recusada: bool = False
    # blocos da resposta como a API devolveu, para guardar no histórico da conversa
    conteudo: list[dict] = field(default_factory=list)


def custo(modelo: str, tokens_entrada: int, tokens_saida: int,
          cache_escrita: int = 0, cache_leitura: int = 0) -> float:
    entrada, saida, leitura = PRECOS.get(modelo, PRECOS[MODELO])
    return (tokens_entrada * entrada + cache_escrita * entrada * ESCRITA_CACHE
            + cache_leitura * leitura + tokens_saida * saida) / 1_000_000


def _custo_da_resposta(resposta) -> tuple[int, int, float]:
    """Soma todas as tentativas (a do modelo que recusou e a do reserva, se houve)."""
    tentativas = resposta.usage.iterations or [resposta.usage]
    entrada = saida = 0
    gasto = 0.0
    for t in tentativas:
        escrita = t.cache_creation_input_tokens or 0
        leitura = t.cache_read_input_tokens or 0
        entrada += t.input_tokens + escrita + leitura
        saida += t.output_tokens
        gasto += custo(getattr(t, "model", None) or resposta.model,
                       t.input_tokens, t.output_tokens, escrita, leitura)
    return entrada, saida, gasto


def para_historico(blocos: list[dict]) -> list[dict]:
    """Prepara a resposta para voltar no próximo pedido.

    Os blocos vão de volta como vieram, inclusive os de pensamento. A exceção: se um
    modelo recusou no meio e o reserva continuou, o pensamento e as ferramentas de antes
    da marca 'fallback' não podem voltar. A marca em si fica onde estava.
    """
    marcas = [i for i, b in enumerate(blocos) if b["type"] == "fallback"]
    if not marcas:
        return blocos
    ultima = marcas[-1]
    proibidos = {"thinking", "redacted_thinking", "tool_use"}
    return [b for i, b in enumerate(blocos) if i >= ultima or b["type"] not in proibidos]


def _cliente() -> anthropic.Anthropic:
    return anthropic.Anthropic(api_key=cofre.ler(), max_retries=3)


def _parametros(mensagens: list[dict], sistema: str, esforco: str) -> dict:
    return dict(
        model=MODELO,
        max_tokens=16000,
        system=sistema or anthropic.omit,
        messages=mensagens,
        output_config={"effort": esforco},
        # guarda o começo da conversa em cache: as próximas mensagens saem mais baratas
        cache_control={"type": "ephemeral"},
        # se o modelo recusar por segurança, a API tenta de novo num modelo reserva
        betas=["server-side-fallback-2026-07-01"],
        fallbacks="default",
    )


def _montar(resposta) -> Resposta:
    entrada, saida, gasto = _custo_da_resposta(resposta)
    blocos = [b.model_dump(mode="json", exclude_none=True) for b in resposta.content]
    if resposta.stop_reason == "refusal":
        return Resposta(RECUSA, resposta.model, entrada, saida, gasto, recusada=True, conteudo=blocos)
    texto = "".join(b.text for b in resposta.content if b.type == "text").strip()
    return Resposta(texto, resposta.model, entrada, saida, gasto, conteudo=blocos)


def pensar(mensagens: list[dict], sistema: str = "", esforco: str = "low",
           cliente: anthropic.Anthropic | None = None) -> Resposta:
    cliente = cliente or _cliente()
    return _montar(cliente.beta.messages.create(**_parametros(mensagens, sistema, esforco)))


def pensar_aos_poucos(mensagens: list[dict], sistema: str = "", esforco: str = "low",
                      cliente: anthropic.Anthropic | None = None) -> Iterator[str | Resposta]:
    """Igual a pensar(), mas entrega o texto em pedaços enquanto a resposta é escrita.

    Os itens são str (um pedaço de texto) e, por último, a Resposta completa.
    """
    cliente = cliente or _cliente()
    with cliente.beta.messages.stream(**_parametros(mensagens, sistema, esforco)) as fluxo:
        yield from fluxo.text_stream
        final = fluxo.get_final_message()
    yield _montar(final)
