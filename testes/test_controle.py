"""Testes do modo controle total e da senha: tela falsa e API simulada (nada mexe no mouse de verdade)."""
import json

import anthropic
import httpx2
import pytest
from fastapi.testclient import TestClient
from PIL import Image

from lid import controle, ferramentas, gate, senha, servidor


# ---------- senha ----------

def test_senha_guardada_so_como_resumo(dados_temporarios):
    senha.criar("Lua123")
    conteudo = (dados_temporarios["dados"] / "senha.json").read_text(encoding="utf-8")
    assert "Lua123" not in conteudo
    assert senha.confere("Lua123") and not senha.confere("lua123") and not senha.confere("")
    with pytest.raises(ValueError):
        senha.criar("outra")                      # não troca sem apagar antes
    assert senha.apagar() and not senha.existe()
    with pytest.raises(ValueError):
        senha.criar("ab")                         # curta demais


def test_entrar_pela_pagina(dados_temporarios, monkeypatch):
    monkeypatch.setattr(servidor, "SESSOES", set())
    monkeypatch.setattr(servidor, "FALHAS", {"seguidas": 0, "total": 0, "espera_ate": 0.0})
    cliente = TestClient(servidor.app)
    convite = {"x-convite": servidor.TOKEN}
    assert cliente.get("/api/senha", headers={"x-convite": "errado"}).status_code == 401
    assert cliente.get("/api/senha", headers=convite).json() == {"existe": False}
    # sem sessão, o convite sozinho não abre nada
    assert cliente.get("/api/memoria", headers={"x-token": servidor.TOKEN}).status_code == 401

    sessao = cliente.post("/api/entrar", json={"senha": "Lua123", "criar": True}, headers=convite).json()["sessao"]
    assert cliente.get("/api/memoria", headers={"x-token": sessao}).status_code == 200
    assert cliente.post("/api/entrar", json={"senha": "x", "criar": True}, headers=convite).status_code == 400

    for _ in range(5):
        assert cliente.post("/api/entrar", json={"senha": "errada"}, headers=convite).status_code == 401
    r = cliente.post("/api/entrar", json={"senha": "Lua123"}, headers=convite)
    assert r.status_code == 429                    # depois de 5 erros, espera 30 segundos
    servidor.FALHAS["espera_ate"] = 0
    assert cliente.post("/api/entrar", json={"senha": "Lua123"}, headers=convite).status_code == 200
    assert gate.ler_registro()[0]["acao"] == "Tentativa de entrar"


# ---------- tela falsa ----------

class TelaFalsa:
    def __init__(self, w=2560, h=1440):
        self.w, self.h = w, h
        self.feito = []
        self.esc = False

    def tamanho(self):
        return self.w, self.h

    def capturar(self):
        return Image.new("RGB", (self.w, self.h), "white")

    def esc_apertado(self):
        return self.esc

    def clicar(self, x, y, botao="left", vezes=1, teclas=()):
        self.feito.append(("clicar", x, y, botao, vezes, tuple(teclas)))

    def arrastar(self, x0, y0, x1, y1, teclas=()):
        self.feito.append(("arrastar", x0, y0, x1, y1))

    def mover(self, x, y):
        self.feito.append(("mover", x, y))

    def botao(self, baixo):
        self.feito.append(("botao", baixo))

    def posicao(self):
        return 1280, 720

    def rolar(self, direcao, quanto, x=None, y=None):
        self.feito.append(("rolar", direcao, quanto))

    def digitar(self, texto):
        self.feito.append(("digitar", texto))

    def apertar(self, teclas, vezes=1):
        self.feito.append(("apertar", tuple(teclas), vezes))

    def segurar(self, teclas, segundos):
        self.feito.append(("segurar", tuple(teclas)))


def _sse_nao(blocos, motivo):
    return {"id": "msg", "type": "message", "role": "assistant", "model": "claude-sonnet-5-5",
            "content": blocos, "stop_reason": motivo, "stop_sequence": None,
            "usage": {"input_tokens": 3000, "output_tokens": 50}}


def _uso(i, nome, entrada):
    return {"type": "tool_use", "id": f"toolu_{i}", "name": nome, "toolset_name": "computer", "input": entrada}


def _cliente(respostas, pedidos):
    def responder(pedido):
        pedidos.append(json.loads(pedido.content))
        return httpx2.Response(200, json=respostas[len(pedidos) - 1])
    return anthropic.Anthropic(api_key="sk-ant-teste", http_client=anthropic.DefaultHttpxClient(
        transport=httpx2.MockTransport(responder)))


def test_tamanho_do_print_cabe_no_limite():
    w, h = controle.tamanho_do_print(2560, 1440)
    assert w == 1366 and h == 768
    assert controle.tamanho_do_print(1280, 720) == (1280, 720)


def test_teclas_do_claude_viram_teclas_do_windows():
    assert controle.combinacao("ctrl+s") == ["ctrl", "s"]
    assert controle.combinacao("Return") == ["enter"]
    assert controle.combinacao("super+r") == ["win", "r"]
    assert controle.combinacao("alt+Tab") == ["alt", "tab"]


def test_tarefa_completa_com_lote_e_escala(dados_temporarios):
    tela = TelaFalsa()
    pedidos = []
    respostas = [
        _sse_nao([_uso(1, "key", {"text": "super+r"}), _uso(2, "type", {"text": "mspaint\n"}),
                  _uso(3, "left_click_drag", {"start_coordinate": [100, 100], "coordinate": [683, 384]}),
                  _uso(4, "left_click", {"coordinate": [683, 384], "text": "shift"})], "tool_use"),
        _sse_nao([{"type": "text", "text": "Desenhei a casa no Paint."}], "end_turn"),
    ]
    avisos = []
    controle.AVISAR = avisos.append
    try:
        resumo = controle.executar_tarefa("desenhar uma casa", tela=tela, cliente=_cliente(respostas, pedidos),
                                          limite_usd=1)
    finally:
        controle.AVISAR = None
    assert resumo.startswith("Desenhei a casa no Paint.")
    fator = 2560 / 1366
    assert tela.feito[0] == ("apertar", ("win", "r"), 1)
    assert tela.feito[1] == ("digitar", "mspaint\n")
    assert tela.feito[2] == ("arrastar", round(100 * fator), round(100 * fator / (2560 / 1366) * (1440 / 768)),
                             round(683 * fator), round(384 * 1440 / 768))
    assert tela.feito[3] == ("clicar", round(683 * fator), round(384 * 1440 / 768), "left", 1, ("shift",))
    assert avisos[0] == "⌨️ apertou win+r"

    primeiro = pedidos[0]
    assert primeiro["tools"] == [{"type": "computer_toolset_20260801"}]
    assert primeiro["messages"][0]["content"][1]["type"] == "image"
    segundo = pedidos[1]["messages"][-1]["content"]
    assert [r["tool_use_id"] for r in segundo] == ["toolu_1", "toolu_2", "toolu_3", "toolu_4"]
    assert all(r["toolset_name"] == "computer" for r in segundo)
    assert segundo[-1]["content"][1]["type"] == "image"       # print extra no fim do lote
    assert gate.gasto_hoje() > 0


def test_erro_no_meio_do_lote_pula_o_resto(dados_temporarios):
    tela = TelaFalsa()
    pedidos = []
    respostas = [
        _sse_nao([_uso(1, "teleportar", {}), _uso(2, "left_click", {"coordinate": [1, 1]})], "tool_use"),
        _sse_nao([{"type": "text", "text": "Não deu."}], "end_turn"),
    ]
    controle.executar_tarefa("x", tela=tela, cliente=_cliente(respostas, pedidos), limite_usd=1)
    resultados = pedidos[1]["messages"][-1]["content"]
    assert resultados[0]["is_error"] and "ação desconhecida" in resultados[0]["content"]
    assert resultados[1]["content"] == "Not executed: an earlier computer action in this turn failed."
    assert tela.feito == []


def test_freio_esc_para_na_hora(dados_temporarios):
    tela = TelaFalsa()
    tela.esc = True
    pedidos = []
    respostas = [_sse_nao([_uso(1, "left_click", {"coordinate": [10, 10]})], "tool_use")] * 3
    import time
    time.sleep(0)  # o vigia do Esc roda numa linha separada
    resumo = controle.executar_tarefa("x", tela=tela, cliente=_cliente(respostas, pedidos), limite_usd=1)
    assert "Freio" in resumo and gate.PARADO.is_set()
    assert len(pedidos) <= 1


def test_teto_diario_para_o_controle(dados_temporarios):
    gate.somar_gasto(1.0)
    resumo = controle.executar_tarefa("x", tela=TelaFalsa(), cliente=_cliente([], []), limite_usd=0.5)
    assert "teto de gasto" in resumo


def test_ferramenta_e_vermelha_e_pede_toda_vez(dados_temporarios, monkeypatch):
    gate.mudar_simulacao(False)
    monkeypatch.setattr(controle, "disponivel", lambda: None)
    monkeypatch.setattr(controle, "executar_tarefa", lambda tarefa: "Pronto.")
    f = ferramentas.POR_NOME["controlar_computador"]
    assert f.risco is gate.Risco.VERMELHO
    sempre, perguntas = set(), []
    for _ in range(2):
        r = ferramentas.executar("controlar_computador", {"tarefa": "desenhar uma casa no Paint"},
                                 lambda texto, risco: perguntas.append(texto) or "sempre", sempre, 1)
    assert len(perguntas) == 2 and "desenhar uma casa no Paint" in perguntas[0] and "Esc" in perguntas[0]
    assert r[0] == "Pronto."


def test_fora_do_windows_avisa(dados_temporarios):
    gate.mudar_simulacao(False)
    (resultado, _) = ferramentas.executar("controlar_computador", {"tarefa": "x"}, lambda *a: "sim", set(), 1)
    assert "só funciona no Windows" in resultado
