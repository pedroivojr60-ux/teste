"""WhatsApp: tudo com a Meta e o cérebro simulados (sem internet, sem gastar nada)."""
import hashlib
import hmac
import json
import threading
import time

import httpx
import pytest
from fastapi.testclient import TestClient

from lid import cerebro, cofre, config, ferramentas, gate, servidor, whatsapp

PEDRO = "5511912345678"


class ApiFalsa:
    def __init__(self):
        self.enviadas = []
        self.botoes = []
        self.chegou_botao = threading.Event()

    def enviar_texto(self, para, texto):
        self.enviadas.append((para, texto))

    def enviar_botoes(self, para, texto, botoes):
        self.botoes.append((para, texto, botoes))
        self.chegou_botao.set()


def _msg(texto="oi", de=PEDRO, mid=None, botao="", tipo="text", quando=None):
    return {"id": mid or f"wamid.{time.monotonic_ns()}", "de": de, "tipo": tipo, "texto": texto,
            "botao": botao, "quando": int(time.time()) if quando is None else quando}


def _esperar(condicao, segundos=5):
    limite = time.monotonic() + segundos
    while time.monotonic() < limite:
        if condicao():
            return True
        time.sleep(0.02)
    return False


@pytest.fixture
def canal():
    api = ApiFalsa()
    return whatsapp.Canal(api, [PEDRO]), api


def _cerebro_falso(monkeypatch, resposta="Oi, Pedro!", ferramenta=None, vistos=None):
    def falso(mensagens, sistema="", esforco="low", ferramentas=None, executar=None, cliente=None, parar=None):
        if vistos is not None:
            vistos.append(mensagens)
        texto = resposta
        if ferramenta:
            _, frase = executar(*ferramenta)
            yield cerebro.Acao(frase)
            texto = resposta + " " + frase
        yield texto
        yield cerebro.Resposta(texto=texto, modelo="claude-sonnet-5-5", tokens_entrada=10, tokens_saida=5,
                               custo_usd=0.001, novas=[{"role": "assistant", "content": texto}])
    monkeypatch.setattr(cerebro, "pensar_aos_poucos", falso)


# ---------- números e assinatura ----------

def test_numero_brasileiro_com_e_sem_o_nove():
    assert whatsapp.autorizado("5511912345678", [PEDRO])
    assert whatsapp.autorizado("551112345678", [PEDRO])          # como o WhatsApp às vezes manda
    assert whatsapp.autorizado("+55 (11) 91234-5678", [PEDRO])
    assert not whatsapp.autorizado("5511987654321", [PEDRO])
    assert not whatsapp.autorizado("", [PEDRO])


def test_assinatura_da_meta():
    corpo = b'{"entry": []}'
    certo = "sha256=" + hmac.new(b"segredo", corpo, hashlib.sha256).hexdigest()
    assert whatsapp.assinatura_valida(corpo, certo, "segredo")
    assert not whatsapp.assinatura_valida(corpo + b" ", certo, "segredo")
    assert not whatsapp.assinatura_valida(corpo, certo, "outro")
    assert not whatsapp.assinatura_valida(corpo, None, "segredo")
    assert not whatsapp.assinatura_valida(corpo, certo, "")


def test_extrai_texto_e_botao_e_ignora_status():
    payload = {"entry": [{"changes": [{"value": {
        "statuses": [{"id": "x", "status": "read"}],
        "messages": [
            {"id": "a", "from": PEDRO, "timestamp": "1700000000", "type": "text", "text": {"body": "oi"}},
            {"id": "b", "from": PEDRO, "timestamp": "1700000001", "type": "interactive",
             "interactive": {"type": "button_reply", "button_reply": {"id": "p1:sim", "title": "Sim"}}},
            {"id": "c", "from": PEDRO, "timestamp": "1700000002", "type": "audio", "audio": {}}]}}]}]}
    m = whatsapp.extrair(payload)
    assert [x["id"] for x in m] == ["a", "b", "c"]
    assert m[0]["texto"] == "oi" and m[0]["quando"] == 1700000000
    assert m[1]["botao"] == "p1:sim"
    assert m[2]["tipo"] == "audio"
    assert whatsapp.extrair({}) == [] and whatsapp.extrair({"entry": [{"changes": [{"value": {}}]}]}) == []


def test_formatacao_e_pedacos():
    assert whatsapp.para_whatsapp("## Título\n**negrito**") == "*Título*\n*negrito*"
    longo = ("linha\n" * 2000).strip()
    pedacos = whatsapp._pedacos(longo, 1000)
    assert all(len(p) <= 1000 for p in pedacos) and "\n".join(pedacos).count("linha") == 2000


# ---------- o endereço que a Meta chama ----------

@pytest.fixture
def webhook(monkeypatch, canal):
    monkeypatch.setattr(whatsapp.ESTADO, "segredo", "segredo")
    monkeypatch.setattr(whatsapp.ESTADO, "verificacao", "palavra")
    monkeypatch.setattr(whatsapp.ESTADO, "canal", canal[0])
    return TestClient(whatsapp.app), canal


def _assinado(cliente, payload, segredo="segredo"):
    corpo = json.dumps(payload).encode()
    assinatura = "sha256=" + hmac.new(segredo.encode(), corpo, hashlib.sha256).hexdigest()
    return cliente.post("/whatsapp", content=corpo, headers={"x-hub-signature-256": assinatura,
                                                             "content-type": "application/json"})


def test_verificacao_do_endereco(webhook):
    cliente, _ = webhook
    ok = cliente.get("/whatsapp", params={"hub.mode": "subscribe", "hub.verify_token": "palavra",
                                          "hub.challenge": "123"})
    assert ok.status_code == 200 and ok.text == "123"
    assert cliente.get("/whatsapp", params={"hub.mode": "subscribe", "hub.verify_token": "errada",
                                            "hub.challenge": "123"}).status_code == 403


def test_entrega_sem_assinatura_certa_e_recusada(webhook, monkeypatch):
    cliente, (canal, api) = webhook
    _cerebro_falso(monkeypatch)
    payload = {"entry": [{"changes": [{"value": {"messages": [
        {"id": "z", "from": PEDRO, "timestamp": str(int(time.time())), "type": "text", "text": {"body": "oi"}}]}}]}]}
    assert _assinado(cliente, payload, segredo="falso").status_code == 403
    assert cliente.post("/whatsapp", json=payload).status_code == 403
    time.sleep(0.2)
    assert api.enviadas == []
    assert any("assinatura inválida" in e["resultado"] for e in gate.ler_registro())


def test_so_o_endereco_do_whatsapp_existe(webhook):
    cliente, _ = webhook
    assert cliente.get("/").status_code == 404
    assert cliente.post("/api/mensagem", json={"texto": "oi"}).status_code == 404


def test_conversa_de_ponta_a_ponta(webhook, monkeypatch):
    cliente, (canal, api) = webhook
    vistos = []
    _cerebro_falso(monkeypatch, vistos=vistos)
    payload = {"entry": [{"changes": [{"value": {"messages": [
        {"id": "m1", "from": PEDRO, "timestamp": str(int(time.time())), "type": "text",
         "text": {"body": "oi Lid"}}]}}]}]}
    assert _assinado(cliente, payload).status_code == 200
    assert _esperar(lambda: api.enviadas)
    para, texto = api.enviadas[0]
    assert para == PEDRO and "Oi, Pedro!" in texto and "US$" in texto
    # a Lid sabe que a mensagem veio pelo WhatsApp, e a conversa fica guardada
    assert "WhatsApp" in json.dumps(vistos[0][-1]["content"], ensure_ascii=False)
    assert _esperar(lambda: len(canal.conversa.mensagens) == 2)


# ---------- quem pode falar e quando ----------

def test_numero_estranho_e_ignorado(canal, monkeypatch):
    c, api = canal
    monkeypatch.setattr(cerebro, "pensar_aos_poucos", lambda *a, **k: pytest.fail("não devia chamar a API"))
    c.receber(_msg("apaga tudo", de="5521999999999"))
    time.sleep(0.2)
    assert api.enviadas == []
    assert any("não autorizado" in e["resultado"] for e in gate.ler_registro())


def test_mensagem_repetida_responde_uma_vez(canal, monkeypatch):
    c, api = canal
    _cerebro_falso(monkeypatch)
    c.receber(_msg("oi", mid="igual"))
    c.receber(_msg("oi", mid="igual"))
    assert _esperar(lambda: api.enviadas)
    time.sleep(0.3)
    assert len(api.enviadas) == 1


def test_mensagem_atrasada_nao_vira_ordem(canal, monkeypatch):
    c, api = canal
    monkeypatch.setattr(cerebro, "pensar_aos_poucos", lambda *a, **k: pytest.fail("não devia chamar a API"))
    c.receber(_msg("apaga a pasta", quando=int(time.time()) - 3600))
    assert "atrasada" in api.enviadas[0][1]


def test_audio_ainda_nao(canal, monkeypatch):
    c, api = canal
    monkeypatch.setattr(cerebro, "pensar_aos_poucos", lambda *a, **k: pytest.fail("não devia chamar a API"))
    c.receber(_msg("", tipo="audio"))
    assert "texto" in api.enviadas[0][1]


# ---------- confirmação pelo WhatsApp ----------

def _criar_nota(c, api, monkeypatch, permitida, resposta_do_pedro):
    gate.mudar_simulacao(False)
    alvo = permitida / "oi.txt"
    _cerebro_falso(monkeypatch, resposta="Feito.",
                   ferramenta=("criar_nota", {"caminho": str(alvo), "texto": "olá"}))
    c.receber(_msg("cria uma nota oi.txt"))
    assert api.chegou_botao.wait(5)
    para, texto, botoes = api.botoes[0]
    assert para == PEDRO and "Posso fazer isto?" in texto and str(alvo) in texto
    assert [t for _, t in botoes] == ["Sim", "Sim, sempre", "Não"]
    resposta_do_pedro(botoes)
    assert _esperar(lambda: any("US$" in t for _, t in api.enviadas))
    return alvo


def test_botao_sim_faz_a_acao(canal, monkeypatch, dados_temporarios):
    c, api = canal
    alvo = _criar_nota(c, api, monkeypatch, dados_temporarios["permitida"],
                       lambda botoes: c.receber(_msg("Sim", botao=botoes[0][0], tipo="interactive")))
    assert alvo.read_text(encoding="utf-8") == "olá"


def test_botao_nao_nao_faz_nada(canal, monkeypatch, dados_temporarios):
    c, api = canal
    alvo = _criar_nota(c, api, monkeypatch, dados_temporarios["permitida"],
                       lambda botoes: c.receber(_msg("Não", botao=botoes[2][0], tipo="interactive")))
    assert not alvo.exists()


def test_sim_digitado_tambem_vale(canal, monkeypatch, dados_temporarios):
    c, api = canal
    alvo = _criar_nota(c, api, monkeypatch, dados_temporarios["permitida"], lambda _: c.receber(_msg("sim!")))
    assert alvo.exists()


def test_parar_pelo_whatsapp_cancela_a_pergunta(canal, monkeypatch, dados_temporarios):
    c, api = canal
    alvo = _criar_nota(c, api, monkeypatch, dados_temporarios["permitida"], lambda _: c.receber(_msg("parar")))
    assert not alvo.exists()
    assert any(t == "Parei ✋" for _, t in api.enviadas)


def test_botao_velho_nao_confirma_nada(canal):
    c, api = canal
    c.receber(_msg("Sim", botao="naoexiste:sim", tipo="interactive"))
    assert "expirou" in api.enviadas[0][1]


def test_vermelho_nao_tem_sempre(canal, monkeypatch, dados_temporarios):
    c, api = canal
    gate.mudar_simulacao(False)
    arquivo = dados_temporarios["permitida"] / "velho.txt"
    arquivo.write_text("x", encoding="utf-8")
    _cerebro_falso(monkeypatch, resposta="Ok.", ferramenta=("mandar_para_quarentena", {"caminho": str(arquivo)}))
    c.receber(_msg("apaga o velho.txt"))
    assert api.chegou_botao.wait(5)
    _, texto, botoes = api.botoes[0]
    assert texto.startswith("🔴") and [t for _, t in botoes] == ["Sim", "Não"]
    c.receber(_msg("Não", botao=botoes[1][0], tipo="interactive"))
    assert _esperar(lambda: any("US$" in t for _, t in api.enviadas))
    assert arquivo.exists()


# ---------- configuração e API ----------

def test_config_salva_e_le_sem_estragar_o_resto(dados_temporarios):
    assert whatsapp.ler_config() is None
    whatsapp.salvar_config("111", "222", "333", ["+55 11 91234-5678"])
    ajustes = whatsapp.ler_config()
    assert ajustes["app_id"] == "111" and ajustes["autorizados"] == [PEDRO]
    assert config.ler()["limite_diario_usd"] == 0.50                 # o resto continua lá
    whatsapp.salvar_config("111", "222", "444", [PEDRO])              # salvar de novo troca, não duplica
    texto = config.arquivo().read_text(encoding="utf-8")
    assert texto.count("[whatsapp]") == 1 and whatsapp.ler_config()["numero_id"] == "444"
    whatsapp.apagar_config()
    assert whatsapp.ler_config() is None and config.ler()["limite_diario_usd"] == 0.50


def test_api_envia_no_formato_da_meta():
    pedidos = []

    def responder(pedido: httpx.Request):
        pedidos.append(pedido)
        if pedido.url.path.endswith("/subscriptions"):
            return httpx.Response(200, json={"success": True})
        return httpx.Response(200, json={"messages": [{"id": "x"}]})

    api = whatsapp.Api("tok", "333", http=httpx.Client(transport=httpx.MockTransport(responder)))
    api.enviar_texto(PEDRO, "**oi**")
    api.enviar_botoes(PEDRO, "Posso?", [("p:sim", "Sim"), ("p:nao", "Não")])
    api.inscrever("111", "seg", "222", "https://x.trycloudflare.com/whatsapp", "palavra")
    texto = json.loads(pedidos[0].content)
    assert pedidos[0].url.path.endswith("/333/messages") and pedidos[0].headers["authorization"] == "Bearer tok"
    assert texto["text"]["body"] == "*oi*" and texto["to"] == PEDRO
    botoes = json.loads(pedidos[1].content)["interactive"]["action"]["buttons"]
    assert [b["reply"]["id"] for b in botoes] == ["p:sim", "p:nao"]
    inscricao = pedidos[2]
    assert inscricao.url.path.endswith("/111/subscriptions") and "authorization" not in inscricao.headers
    assert inscricao.url.params["callback_url"] == "https://x.trycloudflare.com/whatsapp"
    assert inscricao.url.params["access_token"] == "111|seg"
    assert pedidos[3].url.path.endswith("/222/subscribed_apps")


def test_erro_da_meta_explicado():
    api = whatsapp.Api("tok", "333", http=httpx.Client(transport=httpx.MockTransport(
        lambda r: httpx.Response(400, json={"error": {"code": 131030, "message": "not in allowed list"}}))))
    with pytest.raises(whatsapp.WhatsAppErro, match="lista de destinatários"):
        api.enviar_texto(PEDRO, "oi")


def test_sem_configurar_nao_liga(monkeypatch):
    assert whatsapp.ligar_se_configurado() is False


def test_falta_segredo_nao_liga(monkeypatch, capsys):
    whatsapp.salvar_config("111", "222", "333", [PEDRO])
    monkeypatch.setattr(cofre, "ler_segredo", lambda conta: None)
    assert whatsapp.ligar_se_configurado() is False
    assert "falta configurar" in capsys.readouterr().out


def test_web_e_whatsapp_dividem_a_mesma_trava():
    assert whatsapp.Canal(ApiFalsa(), [PEDRO]).conversa.trava is servidor.conversa.trava


def test_ferramentas_continuam_iguais():
    assert "criar_nota" in ferramentas.POR_NOME and "mandar_para_quarentena" in ferramentas.POR_NOME


def test_plano_b_da_inscricao():
    pedidos = []

    def responder(pedido: httpx.Request):
        pedidos.append(pedido)
        if pedido.url.path.endswith("/subscriptions"):
            return httpx.Response(400, json={"error": {"code": 100, "message": "object not allowed"}})
        return httpx.Response(200, json={"success": True})

    api = whatsapp.Api("tok", "333", http=httpx.Client(transport=httpx.MockTransport(responder)))
    api.inscrever("111", "seg", "222", "https://x.trycloudflare.com/whatsapp", "palavra")
    plano_b = json.loads(pedidos[1].content)
    assert pedidos[1].url.path.endswith("/222/subscribed_apps")
    assert plano_b == {"override_callback_uri": "https://x.trycloudflare.com/whatsapp", "verify_token": "palavra"}


def test_tunel_pega_o_endereco(monkeypatch, tmp_path):
    falso = tmp_path / "cloudflared"
    falso.write_text("#!/bin/sh\necho 'INF Requesting new quick Tunnel' >&2\n"
                     "echo 'INF |  https://abc-def-123.trycloudflare.com  |' >&2\nsleep 5\n")
    falso.chmod(0o755)
    monkeypatch.setattr(whatsapp, "achar_cloudflared", lambda: str(falso))
    processo, url = whatsapp.abrir_tunel()
    processo.terminate()
    assert url == "https://abc-def-123.trycloudflare.com"


def test_sem_cloudflared_explica(monkeypatch):
    monkeypatch.setattr(whatsapp, "achar_cloudflared", lambda: None)
    with pytest.raises(whatsapp.WhatsAppErro, match="winget install Cloudflare.cloudflared"):
        whatsapp.abrir_tunel()
