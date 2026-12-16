"""Testes da Fase 1 (chat no navegador), sem internet e sem chave de verdade."""
import json

import anthropic
import httpx
import pytest
from fastapi.testclient import TestClient

from lid import cerebro, memoria, servidor


@pytest.fixture
def cliente(monkeypatch, tmp_path):
    monkeypatch.setattr(memoria, "ARQUIVO", tmp_path / "memoria.db")
    servidor.conversa.zerar()
    return TestClient(servidor.app)


def _eventos(resposta) -> list[dict]:
    return [json.loads(linha[6:]) for linha in resposta.text.split("\n\n") if linha.startswith("data: ")]


def _cerebro_falso(monkeypatch, recusada=False, erro=None):
    def falso(mensagens, sistema="", esforco="low", ferramentas=None, executar=None, cliente=None, parar=None):
        if erro:
            raise erro
        yield "Oi, "
        yield "Pedro!"
        conteudo = [{"type": "thinking", "thinking": "", "signature": "x"}, {"type": "text", "text": "Oi, Pedro!"}]
        yield cerebro.Resposta(cerebro.RECUSA if recusada else "Oi, Pedro!", "claude-sonnet-5-5",
                               100, 10, 0.0003, recusada=recusada, conteudo=conteudo,
                               novas=[{"role": "assistant", "content": conteudo}])
    monkeypatch.setattr(cerebro, "pensar_aos_poucos", falso)


def test_sem_token_e_recusado(cliente):
    r = cliente.post("/api/mensagem", json={"texto": "oi"})
    assert r.status_code == 401
    r = cliente.post("/api/mensagem", json={"texto": "oi"}, headers={"x-token": "errado"})
    assert r.status_code == 401


def test_pagina_abre(cliente):
    r = cliente.get("/")
    assert r.status_code == 200 and "<title>Lid</title>" in r.text


def test_conversa_em_pedacos_com_custo(cliente, monkeypatch):
    _cerebro_falso(monkeypatch)
    r = cliente.post("/api/mensagem", json={"texto": "oi"}, headers={"x-token": servidor.TOKEN})
    eventos = _eventos(r)
    assert [e["texto"] for e in eventos if e["tipo"] == "texto"] == ["Oi, ", "Pedro!"]
    fim = eventos[-1]
    assert fim["tipo"] == "fim" and fim["custo"] == pytest.approx(0.0003)
    # o histórico guarda a resposta inteira, com o bloco de pensamento, para o próximo pedido
    assert servidor.conversa.mensagens[0]["content"][-1] == {"type": "text", "text": "oi"}
    assert servidor.conversa.mensagens[1]["content"][0]["type"] == "thinking"


def test_custo_total_soma_as_trocas(cliente, monkeypatch):
    _cerebro_falso(monkeypatch)
    for _ in range(10):
        r = cliente.post("/api/mensagem", json={"texto": "oi"}, headers={"x-token": servidor.TOKEN})
    assert _eventos(r)[-1]["custo_total"] == pytest.approx(0.003)
    assert len(servidor.conversa.mensagens) == 20


def test_recusa_nao_entra_no_historico(cliente, monkeypatch):
    _cerebro_falso(monkeypatch, recusada=True)
    r = cliente.post("/api/mensagem", json={"texto": "oi"}, headers={"x-token": servidor.TOKEN})
    assert _eventos(r)[-1]["recusada"] is True
    assert servidor.conversa.mensagens == []


def test_internet_caida_vira_mensagem_clara(cliente, monkeypatch):
    erro = anthropic.APIConnectionError(request=httpx.Request("POST", "https://api.anthropic.com"))
    _cerebro_falso(monkeypatch, erro=erro)
    r = cliente.post("/api/mensagem", json={"texto": "oi"}, headers={"x-token": servidor.TOKEN})
    assert _eventos(r) == [{"tipo": "erro", "texto": "Não consegui falar com a Anthropic. Confira a internet e tente de novo."}]
    # depois do erro a Lid continua aceitando mensagens
    _cerebro_falso(monkeypatch)
    r = cliente.post("/api/mensagem", json={"texto": "oi"}, headers={"x-token": servidor.TOKEN})
    assert _eventos(r)[-1]["tipo"] == "fim"


def test_nova_conversa_zera(cliente, monkeypatch):
    _cerebro_falso(monkeypatch)
    cliente.post("/api/mensagem", json={"texto": "oi"}, headers={"x-token": servidor.TOKEN})
    assert cliente.post("/api/nova", headers={"x-token": servidor.TOKEN}).status_code == 200
    assert servidor.conversa.mensagens == [] and servidor.conversa.custo_total == 0


def test_historico_depois_de_troca_de_modelo():
    blocos = [{"type": "thinking", "thinking": ""}, {"type": "text", "text": "Começo"},
              {"type": "fallback", "from": {"model": "a"}, "to": {"model": "b"}},
              {"type": "thinking", "thinking": ""}, {"type": "text", "text": " e fim"}]
    tipos = [b["type"] for b in cerebro.para_historico(blocos)]
    assert tipos == ["text", "fallback", "thinking", "text"]
