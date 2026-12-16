"""Roda pensar_aos_poucos() de verdade pelo SDK, com a API simulada (sem internet)."""
import json

import anthropic
import pytest
import httpx2

from lid import cerebro

EVENTOS = [
    ("message_start", {"type": "message_start", "message": {
        "id": "msg_1", "type": "message", "role": "assistant", "model": "claude-sonnet-5-5",
        "content": [], "stop_reason": None, "stop_sequence": None,
        "usage": {"input_tokens": 50, "output_tokens": 1, "cache_creation_input_tokens": 900,
                  "cache_read_input_tokens": 0}}}),
    ("content_block_start", {"type": "content_block_start", "index": 0,
                             "content_block": {"type": "text", "text": ""}}),
    ("content_block_delta", {"type": "content_block_delta", "index": 0,
                             "delta": {"type": "text_delta", "text": "Oi, "}}),
    ("content_block_delta", {"type": "content_block_delta", "index": 0,
                             "delta": {"type": "text_delta", "text": "Pedro!"}}),
    ("content_block_stop", {"type": "content_block_stop", "index": 0}),
    ("message_delta", {"type": "message_delta", "delta": {"stop_reason": "end_turn", "stop_sequence": None},
                       "usage": {"output_tokens": 20}}),
    ("message_stop", {"type": "message_stop"}),
]


def test_fluxo_pelo_sdk():
    pedidos = []

    def responder(pedido: httpx2.Request) -> httpx2.Response:
        pedidos.append(pedido)
        corpo = "".join(f"event: {nome}\ndata: {json.dumps(dados)}\n\n" for nome, dados in EVENTOS)
        return httpx2.Response(200, headers={"content-type": "text/event-stream"}, content=corpo.encode())

    cliente = anthropic.Anthropic(api_key="sk-ant-teste",
                                  http_client=anthropic.DefaultHttpxClient(transport=httpx2.MockTransport(responder)))
    itens = list(cerebro.pensar_aos_poucos([{"role": "user", "content": "oi"}], "sistema", cliente=cliente))

    assert itens[:2] == ["Oi, ", "Pedro!"]
    final = itens[-1]
    assert final.texto == "Oi, Pedro!" and not final.recusada
    # 50 de entrada a US$ 2/M + 900 escritos no cache a US$ 2,50/M + 20 de saída a US$ 10/M
    assert final.custo_usd == pytest.approx(50 * 2e-6 + 900 * 2.5e-6 + 20 * 10e-6)
    assert final.conteudo == [{"type": "text", "text": "Oi, Pedro!"}]

    corpo = json.loads(pedidos[0].content)
    assert corpo["fallbacks"] == "default" and corpo["cache_control"] == {"type": "ephemeral"}
    assert "server-side-fallback-2026-07-01" in pedidos[0].headers["anthropic-beta"]
