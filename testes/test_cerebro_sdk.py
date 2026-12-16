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


def _sse(eventos) -> bytes:
    return "".join(f"event: {d['type']}\ndata: {json.dumps(d)}\n\n" for d in eventos).encode()


def _mensagem(blocos, deltas, motivo):
    eventos = [{"type": "message_start", "message": {
        "id": "msg", "type": "message", "role": "assistant", "model": "claude-sonnet-5-5", "content": [],
        "stop_reason": None, "stop_sequence": None, "usage": {"input_tokens": 100, "output_tokens": 1}}}]
    for i, (bloco, delta) in enumerate(zip(blocos, deltas)):
        eventos += [{"type": "content_block_start", "index": i, "content_block": bloco},
                    {"type": "content_block_delta", "index": i, "delta": delta},
                    {"type": "content_block_stop", "index": i}]
    eventos += [{"type": "message_delta", "delta": {"stop_reason": motivo, "stop_sequence": None},
                 "usage": {"output_tokens": 10}}, {"type": "message_stop"}]
    return _sse(eventos)


def test_rodada_com_ferramenta_pelo_sdk():
    respostas = [
        _mensagem([{"type": "text", "text": ""}, {"type": "tool_use", "id": "toolu_1", "name": "lembrar", "input": {}}],
                  [{"type": "text_delta", "text": "Vou anotar."},
                   {"type": "input_json_delta", "partial_json": '{"chave": "cor", "valor": "azul"}'}],
                  "tool_use"),
        _mensagem([{"type": "text", "text": ""}], [{"type": "text_delta", "text": "Pronto!"}], "end_turn"),
    ]
    pedidos = []

    def responder(pedido: httpx2.Request) -> httpx2.Response:
        pedidos.append(json.loads(pedido.content))
        return httpx2.Response(200, headers={"content-type": "text/event-stream"}, content=respostas[len(pedidos) - 1])

    chamadas = []

    def executar(nome, entrada):
        chamadas.append((nome, entrada))
        return "Guardado: cor = azul.", "🧠 Guardado: cor = azul."

    cliente = anthropic.Anthropic(api_key="sk-ant-teste",
                                  http_client=anthropic.DefaultHttpxClient(transport=httpx2.MockTransport(responder)))
    itens = list(cerebro.pensar_aos_poucos([{"role": "user", "content": "lembra que gosto de azul"}],
                                           ferramentas=[{"name": "lembrar", "input_schema": {"type": "object"}}],
                                           executar=executar, cliente=cliente))

    assert chamadas == [("lembrar", {"chave": "cor", "valor": "azul"})]
    assert itens[0] == "Vou anotar." and isinstance(itens[1], cerebro.Acao) and itens[2] == "Pronto!"
    final = itens[-1]
    assert final.texto == "Vou anotar.\nPronto!"
    assert final.custo_usd == pytest.approx(2 * (100 * 2e-6 + 10 * 10e-6))
    # o segundo pedido leva a ida (com o tool_use) e a volta (com o resultado)
    assert [m["role"] for m in pedidos[1]["messages"]] == ["user", "assistant", "user"]
    assert pedidos[1]["messages"][2]["content"][0]["tool_use_id"] == "toolu_1"
    assert [m["role"] for m in final.novas] == ["assistant", "user", "assistant"]
