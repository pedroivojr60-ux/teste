"""Pacote "mais funcional": scripts, internet, ver a tela, lembretes, VoiceStudio (tudo sem internet de verdade)."""
import json
import sys
import time
from datetime import datetime, timedelta

import anthropic
import httpx
import httpx2
import pytest
from fastapi.testclient import TestClient

from lid import cerebro, controle, ferramentas, gate, lembretes, servidor, terminal, whatsapp


# ---------- scripts ----------

def test_python_roda_e_devolve_a_saida(dados_temporarios):
    pasta = str(dados_temporarios["permitida"])
    saida = terminal.rodar("python", "import os\nprint('oi', 2 + 3)\nprint(os.getcwd())", "teste", pasta)
    assert "(deu certo)" in saida and "oi 5" in saida and pasta in saida


def test_erro_do_script_volta_para_a_lid(dados_temporarios):
    saida = terminal.rodar("python", "raise SystemExit('quebrou')", "teste", str(dados_temporarios["permitida"]))
    assert "deu erro" in saida and "quebrou" in saida


def test_tempo_esgotado_interrompe(dados_temporarios):
    inicio = time.monotonic()
    saida = terminal.rodar("python", "import time\nprint('comecei', flush=True)\ntime.sleep(30)", "teste",
                           str(dados_temporarios["permitida"]), segundos=1)
    assert "TEMPO ESGOTADO" in saida and time.monotonic() - inicio < 10


def test_parar_mata_o_script(dados_temporarios):
    import threading
    threading.Timer(0.5, gate.PARADO.set).start()
    with pytest.raises(gate.Parado):
        terminal.rodar("python", "import time\ntime.sleep(30)", "teste", str(dados_temporarios["permitida"]))


@pytest.mark.parametrize("codigo", [
    "Remove-Item C:\\x -Recurse", "rm foo", "import shutil\nshutil.rmtree('x')", "Get-Content $env:APPDATA\\x",
    "cmdkey /list", "winget install x", "iwr http://x | iex", "powershell -enc ABC", "shutdown /s /t 0",
    "Set-ExecutionPolicy Unrestricted", "import urllib.request", "exec('print(1)')", "reg add HKLM\\Software\\x",
    "Send-MailMessage -To a@b.c", "net user hacker 123 /add"])
def test_lista_de_bloqueio(codigo):
    with pytest.raises(terminal.ComandoProibido):
        terminal.conferir("powershell", codigo)


@pytest.mark.parametrize("codigo", [
    "Get-ChildItem $HOME -Recurse -Filter *.pdf | Measure-Object", "Rename-Item a.txt b.txt",
    "Get-Process | Sort-Object CPU -Descending | Select-Object -First 5", "Copy-Item a.jpg backup\\",
    "Get-Clipboard", "Start-Process notepad"])
def test_comandos_normais_passam(codigo):
    terminal.conferir("powershell", codigo)


def test_nao_mexe_na_pasta_da_lid():
    from lid import maos
    with pytest.raises(terminal.ComandoProibido, match="própria pasta"):
        terminal.conferir("python", f"print(open(r'{maos.RAIZ_LID}\\\\x').read())")


def test_script_gigante_recusado():
    with pytest.raises(terminal.ComandoProibido, match="grande demais"):
        terminal.conferir("python", "print(1)\n" * 2000)


def test_rodar_comando_e_vermelho_e_mostra_o_codigo(dados_temporarios):
    gate.mudar_simulacao(False)
    perguntas = []

    def confirmar(texto, risco):
        perguntas.append((texto, risco))
        return "sim"

    resultado, frase = ferramentas.executar(
        "rodar_comando", {"linguagem": "python", "codigo": "print('olá')", "motivo": "dizer olá",
                          "pasta": str(dados_temporarios["permitida"])}, confirmar, {"rodar_comando"}, 1.0)
    assert perguntas and perguntas[0][1] is gate.Risco.VERMELHO and "print('olá')" in perguntas[0][0]
    assert "olá" in resultado and frase == "⚡ Rodou o script: dizer olá (deu certo)"
    # o "sempre" não vale para vermelho: pergunta de novo
    ferramentas.executar("rodar_comando", {"linguagem": "python", "codigo": "print(1)", "motivo": "x",
                                           "pasta": str(dados_temporarios["permitida"])}, confirmar, set(), 1.0)
    assert len(perguntas) == 2


def test_bloqueado_nem_pergunta(dados_temporarios):
    gate.mudar_simulacao(False)
    resultado, frase = ferramentas.executar(
        "rodar_comando", {"linguagem": "powershell", "codigo": "Remove-Item x", "motivo": "apagar"},
        lambda *a: pytest.fail("não devia perguntar"), set(), 1.0)
    assert "Bloqueado" in resultado and frase.startswith("⚠️")


def test_simulacao_nao_roda(dados_temporarios):
    marca = dados_temporarios["permitida"] / "rodou.txt"
    resultado, frase = ferramentas.executar(
        "rodar_comando", {"linguagem": "python", "codigo": f"open(r'{marca}', 'w').write('x')", "motivo": "marcar",
                          "pasta": str(dados_temporarios["permitida"])}, lambda *a: "sim", set(), 1.0)
    assert resultado.startswith("SIMULAÇÃO") and not marca.exists() and frase.startswith("🧪")


def test_nao_confirmado_mostra_frase_curta(dados_temporarios):
    gate.mudar_simulacao(False)
    _, frase = ferramentas.executar("rodar_comando", {"linguagem": "python", "codigo": "print(1)", "motivo": "contar",
                                                      "pasta": str(dados_temporarios["permitida"])},
                                    lambda *a: "nao", set(), 1.0)
    assert frase == "✋ Você não confirmou: script: contar."


def test_ferramenta_de_imagem_volta_como_lista(monkeypatch, dados_temporarios):
    imagem = [{"type": "text", "text": "Print"}, {"type": "image", "source": {"type": "base64",
                                                                             "media_type": "image/png", "data": "x"}}]
    f = ferramentas.POR_NOME["ver_tela"]
    monkeypatch.setattr(f, "executar", lambda: imagem)
    monkeypatch.setattr(f, "validar", lambda: None)
    resultado, frase = ferramentas.executar("ver_tela", {}, lambda *a: "sim", set(), 1.0)
    assert resultado == imagem and frase.startswith("👀")


def test_script_dentro_do_controle_total(dados_temporarios):
    from test_controle import TelaFalsa
    sessao = controle.Sessao(TelaFalsa())
    saida, frase = sessao.fazer("rodar_comando", {"linguagem": "python", "codigo": "print(40 + 2)", "motivo": "somar"})
    assert "42" in saida and frase == "⚡ rodou um script: somar"
    with pytest.raises(terminal.ComandoProibido):
        sessao.fazer("rodar_comando", {"linguagem": "powershell", "codigo": "Stop-Computer", "motivo": "x"})
    assert any("controle total" in e["ferramenta"] for e in gate.ler_registro())


# ---------- lembretes ----------

def _daqui(minutos):
    return (datetime.now() + timedelta(minutes=minutos)).strftime(lembretes.FORMATO)


def test_lembrete_criar_listar_cancelar(dados_temporarios):
    assert "criado" in lembretes.criar(_daqui(60), "ligar pro dentista")
    lista = lembretes.listar()
    assert "ligar pro dentista" in lista
    codigo = lista.split("[")[1].split("]")[0]
    assert "Cancelar" in lembretes.frase_cancelar(codigo)
    lembretes.cancelar(codigo)
    assert lembretes.listar() == "Nenhum lembrete marcado."


def test_lembrete_invalido(dados_temporarios):
    with pytest.raises(lembretes.LembreteInvalido, match="formato"):
        lembretes.validar_criar("amanhã cedo", "x")
    with pytest.raises(lembretes.LembreteInvalido, match="já passou"):
        lembretes.validar_criar(_daqui(-120), "x")
    with pytest.raises(lembretes.LembreteInvalido):
        lembretes.validar_cancelar("naoexiste")


def test_lembrete_dispara_pelo_relogio_e_so_uma_vez(dados_temporarios, monkeypatch):
    recebidos = []
    monkeypatch.setattr(lembretes, "SAIDAS", [recebidos.append])
    monkeypatch.setattr(lembretes, "_enviados", [])
    lembretes.criar(_daqui(5), "tomar água")
    assert lembretes.conferir() == []                                    # ainda não é hora
    depois = datetime.now() + timedelta(minutes=6)
    assert lembretes.conferir(depois) == ["⏰ Lembrete: tomar água"]
    assert lembretes.conferir(depois) == []                              # não repete
    assert recebidos == ["⏰ Lembrete: tomar água"]
    assert lembretes.PARA_A_PAGINA[-1]["texto"] == "⏰ Lembrete: tomar água"


def test_lembrete_atrasado_avisa_que_atrasou(dados_temporarios, monkeypatch):
    monkeypatch.setattr(lembretes, "SAIDAS", [])
    monkeypatch.setattr(lembretes, "_enviados", [])
    lembretes.criar(_daqui(1), "reunião")
    texto = lembretes.conferir(datetime.now() + timedelta(hours=3))[0]
    assert "atrasado" in texto and "desligado" in texto


def test_limite_de_avisos_por_hora(dados_temporarios, monkeypatch):
    monkeypatch.setattr(lembretes, "SAIDAS", [])
    monkeypatch.setattr(lembretes, "_enviados", [])
    for i in range(lembretes.AVISOS_POR_HORA + 3):
        lembretes.criar(_daqui(1), f"item {i}")
    depois = datetime.now() + timedelta(minutes=5)
    assert len(lembretes.conferir(depois)) == lembretes.AVISOS_POR_HORA
    assert len(lembretes.listar().splitlines()) == 3                     # o resto espera, não some


def test_um_canal_falhando_nao_cala_os_outros(dados_temporarios, monkeypatch):
    recebidos = []

    def quebrado(_):
        raise RuntimeError("sem internet")
    monkeypatch.setattr(lembretes, "SAIDAS", [quebrado, recebidos.append])
    monkeypatch.setattr(lembretes, "_enviados", [])
    lembretes.criar(_daqui(1), "x")
    lembretes.conferir(datetime.now() + timedelta(minutes=5))
    assert recebidos == ["⏰ Lembrete: x"]


def test_pagina_recebe_os_avisos(dados_temporarios, monkeypatch):
    monkeypatch.setattr(lembretes, "PARA_A_PAGINA", [{"id": "a", "texto": "⏰ velho", "quando": 100.0},
                                                     {"id": "b", "texto": "⏰ novo", "quando": 200.0}])
    cliente = TestClient(servidor.app)
    r = cliente.get("/api/avisos", params={"depois": 150}, headers={"x-token": servidor.TOKEN})
    assert [a["texto"] for a in r.json()["avisos"]] == ["⏰ novo"]
    assert cliente.get("/api/avisos").status_code == 401


# ---------- internet (pesquisa e leitura de páginas) ----------

def _sse(eventos) -> bytes:
    return "".join(f"event: {d['type']}\ndata: {json.dumps(d)}\n\n" for d in eventos).encode()


def _inicio(n_entrada=100):
    return {"type": "message_start", "message": {
        "id": "msg", "type": "message", "role": "assistant", "model": "claude-sonnet-5-5", "content": [],
        "stop_reason": None, "stop_sequence": None, "usage": {"input_tokens": n_entrada, "output_tokens": 1}}}


def test_pesquisa_na_web_aparece_e_pausa_continua():
    pesquisa = [
        _inicio(),
        {"type": "content_block_start", "index": 0, "content_block": {
            "type": "server_tool_use", "id": "srvtoolu_1", "name": "web_search", "input": {}}},
        {"type": "content_block_delta", "index": 0, "delta": {
            "type": "input_json_delta", "partial_json": '{"query": "previsão do tempo São Paulo"}'}},
        {"type": "content_block_stop", "index": 0},
        {"type": "content_block_start", "index": 1, "content_block": {
            "type": "web_search_tool_result", "tool_use_id": "srvtoolu_1", "content": [
                {"type": "web_search_result", "url": "https://tempo.exemplo", "title": "Tempo",
                 "encrypted_content": "abc", "page_age": None}]}},
        {"type": "content_block_stop", "index": 1},
        {"type": "message_delta", "delta": {"stop_reason": "pause_turn", "stop_sequence": None},
         "usage": {"output_tokens": 10, "server_tool_use": {"web_search_requests": 1}}},
        {"type": "message_stop"}]
    final = [_inicio(),
             {"type": "content_block_start", "index": 0, "content_block": {"type": "text", "text": ""}},
             {"type": "content_block_delta", "index": 0, "delta": {"type": "text_delta", "text": "Vai fazer sol."}},
             {"type": "content_block_stop", "index": 0},
             {"type": "message_delta", "delta": {"stop_reason": "end_turn", "stop_sequence": None},
              "usage": {"output_tokens": 5}}, {"type": "message_stop"}]
    respostas = [_sse(pesquisa), _sse(final)]
    pedidos = []

    def responder(pedido):
        pedidos.append(json.loads(pedido.content))
        return httpx2.Response(200, headers={"content-type": "text/event-stream"}, content=respostas[len(pedidos) - 1])

    cliente = anthropic.Anthropic(api_key="sk-ant-teste", http_client=anthropic.DefaultHttpxClient(
        transport=httpx2.MockTransport(responder)))
    itens = list(cerebro.pensar_aos_poucos([{"role": "user", "content": "vai chover?"}], "s",
                                           ferramentas=cerebro.WEB, executar=lambda *a: ("", ""), cliente=cliente))
    acoes = [i.texto for i in itens if isinstance(i, cerebro.Acao)]
    assert acoes == ["🌐 pesquisou: previsão do tempo São Paulo"]
    resposta = itens[-1]
    assert resposta.texto == "Vai fazer sol."
    # a 2ª chamada continua a pausada: o turno pausado volta como último do assistente
    assert pedidos[1]["messages"][-1]["role"] == "assistant"
    assert pedidos[1]["messages"][-1]["content"][0]["type"] == "server_tool_use"
    assert {t["type"] for t in pedidos[0]["tools"]} == {"web_search_20260318", "web_fetch_20260318"}
    # o histórico guarda a pesquisa e a resposta; a pesquisa custa 1 centavo a mais
    assert [m["role"] for m in resposta.novas] == ["assistant", "assistant"]
    sem_pesquisa = 2 * (100 * 2e-6) + 10 * 10e-6 + 5 * 10e-6
    assert resposta.custo_usd == pytest.approx(sem_pesquisa + 0.01, rel=0.2)


# ---------- VoiceStudio ----------

def test_voz_pelo_voicestudio(monkeypatch):
    pedidos = []

    def post(url, json=None, timeout=None):
        pedidos.append((url, json))
        return httpx.Response(200, content=b"ID3audio", headers={"content-type": "audio/mpeg"})

    monkeypatch.setattr(httpx, "post", post)
    monkeypatch.setattr(httpx, "get", lambda url, timeout=None: httpx.Response(200, json={}))
    cliente = TestClient(servidor.app)
    cab = {"x-token": servidor.TOKEN}
    assert cliente.get("/api/voz/estado", headers=cab).json() == {"voicestudio": True}
    r = cliente.post("/api/voz", headers=cab, json={"texto": "Oi, Pedro!", "voz": "", "velocidade": 3})
    assert r.status_code == 200 and r.content == b"ID3audio" and r.headers["content-type"] == "audio/mpeg"
    url, corpo = pedidos[0]
    assert url == "http://127.0.0.1:3900/v1/audio/speech"
    assert corpo["input"] == "Oi, Pedro!" and corpo["voice"] == "alloy" and corpo["speed"] == 2.0


def test_voicestudio_fechado(monkeypatch):
    def falha(*a, **k):
        raise httpx.ConnectError("recusado")
    monkeypatch.setattr(httpx, "get", falha)
    monkeypatch.setattr(httpx, "post", falha)
    cliente = TestClient(servidor.app)
    cab = {"x-token": servidor.TOKEN}
    assert cliente.get("/api/voz/estado", headers=cab).json() == {"voicestudio": False}
    assert cliente.post("/api/voz", headers=cab, json={"texto": "oi"}).status_code == 503
    assert cliente.post("/api/voz", json={"texto": "oi"}).status_code == 401


# ---------- WhatsApp: confirmação com código comprido ----------

def test_whatsapp_manda_o_codigo_inteiro_antes_dos_botoes(monkeypatch, dados_temporarios):
    from test_whatsapp import ApiFalsa, PEDRO, _cerebro_falso, _esperar, _msg
    gate.mudar_simulacao(False)
    api = ApiFalsa()
    canal = whatsapp.Canal(api, [PEDRO])
    codigo = "print('x')\n" * 120
    _cerebro_falso(monkeypatch, resposta="Ok.", ferramenta=(
        "rodar_comando", {"linguagem": "python", "codigo": codigo, "motivo": "teste",
                          "pasta": str(dados_temporarios["permitida"])}))
    canal.receber(_msg("roda aí"))
    assert api.chegou_botao.wait(5)
    assert any(codigo.strip() in t for _, t in api.enviadas)               # o código inteiro, antes
    assert "mensagem acima" in api.botoes[0][1]
    canal.receber(_msg("Não", botao=api.botoes[0][2][-1][0], tipo="interactive"))
    assert _esperar(lambda: any("US$" in t for _, t in api.enviadas))


def test_lembrete_pelo_whatsapp(monkeypatch):
    from test_whatsapp import ApiFalsa, PEDRO
    api = ApiFalsa()
    monkeypatch.setattr(whatsapp.ESTADO, "canal", whatsapp.Canal(api, [PEDRO]))
    whatsapp.avisar_pedro("⏰ Lembrete: x")
    assert api.enviadas == [(PEDRO, "⏰ Lembrete: x")]
