"""Testes da Fase 0, sem internet e sem chave de verdade."""
from types import SimpleNamespace

import pytest

from lid import cerebro, cofre


@pytest.fixture
def cofre_falso(monkeypatch):
    guardado = {}
    monkeypatch.setattr(cofre.keyring, "set_password", lambda s, c, v: guardado.__setitem__((s, c), v))
    monkeypatch.setattr(cofre.keyring, "get_password", lambda s, c: guardado.get((s, c)))
    monkeypatch.setattr(cofre.keyring, "delete_password", lambda s, c: guardado.pop((s, c)))
    return guardado


class _Bloco(SimpleNamespace):
    def model_dump(self, **_):
        return dict(vars(self))


class ClienteFalso:
    def __init__(self, stop_reason="end_turn", modelo="claude-sonnet-5-5"):
        self.pedidos = []
        resposta = SimpleNamespace(
            model=modelo,
            stop_reason=stop_reason,
            content=[_Bloco(type="thinking", thinking=""), _Bloco(type="text", text=" Oi, Pedro! ")],
            usage=SimpleNamespace(input_tokens=1000, output_tokens=100, iterations=None,
                                  cache_creation_input_tokens=None, cache_read_input_tokens=None),
        )
        self.beta = SimpleNamespace(messages=SimpleNamespace(create=lambda **kw: self.pedidos.append(kw) or resposta))


def test_custo_sonnet():
    # 1000 de entrada a US$ 2/M + 100 de saída a US$ 10/M
    assert cerebro.custo("claude-sonnet-5-5", 1000, 100) == pytest.approx(0.003)


def test_custo_com_cache():
    # 1000 escritos no cache (1,25 x US$ 2/M) + 1000 lidos do cache (US$ 0,10/M)
    assert cerebro.custo("claude-sonnet-5-5", 0, 0, 1000, 1000) == pytest.approx(0.0026)


def test_pensar_junta_o_texto_e_calcula_o_custo():
    cliente = ClienteFalso()
    r = cerebro.pensar([{"role": "user", "content": "oi"}], cliente=cliente)
    assert r.texto == "Oi, Pedro!"
    assert r.custo_usd == pytest.approx(0.003)
    pedido = cliente.pedidos[0]
    assert pedido["model"] == "claude-sonnet-5-5"
    assert pedido["fallbacks"] == "default"
    # parâmetros que dão erro 400 nos modelos 5.x não podem ir no pedido
    assert "temperature" not in pedido and "thinking" not in pedido


def test_recusa_vira_mensagem_clara():
    r = cerebro.pensar([{"role": "user", "content": "oi"}], cliente=ClienteFalso(stop_reason="refusal"))
    assert r.recusada and "não consigo" in r.texto


def test_sem_chave_avisa_como_resolver(cofre_falso):
    with pytest.raises(cofre.ChaveAusente, match="python -m lid chave"):
        cofre.ler()


def test_guardar_e_apagar_chave(cofre_falso):
    cofre.guardar("sk-ant-teste")
    assert cofre.ler() == "sk-ant-teste"
    cofre.apagar()
    assert not cofre.existe()
