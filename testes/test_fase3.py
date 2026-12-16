"""Testes da Fase 3 (mãos que só leem): pastas permitidas, portão de risco, registro, Parar e teto diário."""
import json
import os
import threading

import anthropic
import httpx2
import pytest
from fastapi.testclient import TestClient

from lid import cerebro, config, ferramentas, gate, maos, servidor
from lid.gate import Ferramenta, Risco


@pytest.fixture
def pastas(dados_temporarios, tmp_path):
    permitida = dados_temporarios["permitida"]
    (permitida / "fotos").mkdir()
    (permitida / "fotos" / "praia.jpg").write_bytes(b"x" * 5000)
    (permitida / "nota.txt").write_text("oi", encoding="utf-8")
    (permitida / ".env").write_text("SEGREDO=1", encoding="utf-8")
    (permitida / ".ssh").mkdir()
    (permitida / ".ssh" / "id_rsa").write_text("chave", encoding="utf-8")
    (permitida / "node_modules").mkdir()
    (permitida / "node_modules" / "pacote.js").write_bytes(b"y" * 3000)
    fora = tmp_path / "fora"
    fora.mkdir()
    (fora / "segredo.txt").write_text("não", encoding="utf-8")
    return permitida, fora


# ---------- pastas permitidas ----------

def test_le_dentro_da_pasta_permitida(pastas):
    permitida, _ = pastas
    texto = maos.listar_pasta()
    assert "fotos" in texto and "nota.txt" in texto
    assert ".env" not in texto and ".ssh" not in texto       # segredos nem aparecem na lista
    assert "praia.jpg" in maos.listar_pasta("fotos")


@pytest.mark.parametrize("pedido", ["..", "../fora", "fotos/../../fora/segredo.txt", ".env", ".ssh/id_rsa"])
def test_recusa_caminho_proibido(pastas, pedido):
    with pytest.raises(maos.ForaDaPasta):
        maos.caminho_seguro(pedido)


def test_recusa_caminho_absoluto_fora(pastas):
    _, fora = pastas
    with pytest.raises(maos.ForaDaPasta):
        maos.listar_pasta(str(fora))


def test_atalho_que_aponta_para_fora_e_recusado(pastas):
    permitida, fora = pastas
    try:
        os.symlink(fora, permitida / "atalho", target_is_directory=True)
    except OSError:
        pytest.skip("este sistema não deixa criar atalhos")
    with pytest.raises(maos.ForaDaPasta):
        maos.listar_pasta("atalho")


def test_espaco_so_mostra_e_nao_apaga(pastas):
    permitida, _ = pastas
    texto = maos.espaco()
    assert "praia.jpg" in texto and "node_modules" in texto and "Nada foi apagado." in texto
    assert "id_rsa" not in texto
    assert (permitida / "fotos" / "praia.jpg").exists() and (permitida / "node_modules" / "pacote.js").exists()


def test_programas_e_uso_do_computador():
    assert "programas diferentes rodando" in maos.programas_abertos()
    assert "Memória:" in maos.uso_do_computador()


def test_config_quebrada_vira_mensagem_clara(dados_temporarios):
    config.arquivo().write_text("pastas = [C:\\sem aspas]", encoding="utf-8")
    with pytest.raises(config.ConfigErrada):
        config.ler()


# ---------- portão de risco ----------

def _ferramenta(risco, executou):
    return Ferramenta("teste", risco, "", {"type": "object", "properties": {}, "required": []},
                      lambda: executou.append(1) or "feito", lambda: "Fazer o teste")


def test_verde_roda_sem_perguntar():
    executou = []
    r = gate.rodar(_ferramenta(Risco.VERDE, executou), {}, lambda *a: pytest.fail("não devia perguntar"), set(), 1)
    assert r == {"ok": True, "saida": "feito"} and executou == [1]
    assert gate.ler_registro()[0]["resultado"] == "ok"


def test_amarelo_nao_confirmado_nao_roda():
    executou = []
    r = gate.rodar(_ferramenta(Risco.AMARELO, executou), {}, lambda *a: "nao", set(), 1)
    assert not r["ok"] and executou == []
    assert gate.ler_registro()[0]["resultado"] == "recusado"


def test_amarelo_sempre_vale_para_a_proxima():
    executou, sempre, perguntas = [], set(), []
    f = _ferramenta(Risco.AMARELO, executou)
    gate.rodar(f, {}, lambda texto, risco: perguntas.append(texto) or "sempre", sempre, 1)
    gate.rodar(f, {}, lambda texto, risco: perguntas.append(texto) or "sempre", sempre, 1)
    assert perguntas == ["Fazer o teste"] and executou == [1, 1]


def test_vermelho_pergunta_toda_vez():
    executou, sempre, perguntas = [], set(), []
    f = _ferramenta(Risco.VERMELHO, executou)
    for _ in range(2):
        gate.rodar(f, {}, lambda texto, risco: perguntas.append(risco) or "sempre", sempre, 1)
    assert perguntas == [Risco.VERMELHO, Risco.VERMELHO] and sempre == set()


def test_teto_diario_bloqueia():
    gate.somar_gasto(0.60)
    executou = []
    r = gate.rodar(_ferramenta(Risco.VERDE, executou), {}, lambda *a: "sim", set(), 0.50)
    assert r["motivo"] == "limite diário de gasto atingido" and executou == []


def test_registro_so_acrescenta(dados_temporarios):
    gate.registrar({"acao": "um"})
    gate.registrar({"acao": "dois"})
    linhas = (dados_temporarios["dados"] / "auditoria.jsonl").read_text(encoding="utf-8").splitlines()
    assert [json.loads(l)["acao"] for l in linhas] == ["um", "dois"]
    assert [e["acao"] for e in gate.ler_registro()] == ["dois", "um"]


def test_parar_interrompe_a_varredura(pastas):
    permitida, _ = pastas
    for i in range(50):
        (permitida / f"p{i}").mkdir()
    gate.PARADO.set()
    with pytest.raises(gate.Parado):
        maos.espaco()


# ---------- ferramentas pelo portão ----------

def _executar(nome, entrada, resposta="sim"):
    perguntas = []
    r = ferramentas.executar(nome, entrada, lambda texto, risco: perguntas.append(texto) or resposta, set(), 0.50)
    return r, perguntas


def test_esquecer_pede_confirmacao():
    _executar("lembrar", {"chave": "cor", "valor": "azul"})
    (resultado, frase), perguntas = _executar("esquecer", {"chave": "cor"}, resposta="nao")
    assert perguntas == ["Esquecer o fato 'cor' (hoje: azul)"] and "não confirmou" in resultado
    (resultado, frase), _ = _executar("esquecer", {"chave": "cor"})
    assert resultado == "Esquecido: cor." and frase.startswith("🧹")


def test_pasta_fora_vira_aviso_e_fica_no_registro(pastas):
    _, fora = pastas
    (resultado, frase), perguntas = _executar("listar_pasta", {"subpasta": str(fora)})
    assert "fora das pastas permitidas" in resultado and frase.startswith("⚠️") and perguntas == []
    assert "fora das pastas permitidas" in gate.ler_registro()[0]["resultado"]


def test_ferramentas_de_leitura_sao_verdes():
    for nome in ("listar_pasta", "espaco_em_disco", "programas_abertos", "uso_do_computador", "ver_registro"):
        assert ferramentas.POR_NOME[nome].risco is Risco.VERDE
    # nenhuma ferramenta desta fase muda arquivos
    assert {f.nome for f in ferramentas.REGISTRO} == {
        "lembrar", "esquecer", "buscar_memoria", "listar_pasta", "espaco_em_disco",
        "programas_abertos", "uso_do_computador", "ver_registro"}


# ---------- cérebro para no meio ----------

def _sse(eventos) -> bytes:
    return "".join(f"event: {d['type']}\ndata: {json.dumps(d)}\n\n" for d in eventos).encode()


def test_cerebro_para_no_meio_do_texto():
    eventos = [{"type": "message_start", "message": {
        "id": "msg", "type": "message", "role": "assistant", "model": "claude-sonnet-5-5", "content": [],
        "stop_reason": None, "stop_sequence": None, "usage": {"input_tokens": 100, "output_tokens": 1}}},
        {"type": "content_block_start", "index": 0, "content_block": {"type": "text", "text": ""}}]
    eventos += [{"type": "content_block_delta", "index": 0, "delta": {"type": "text_delta", "text": f"{i} "}}
                for i in range(20)]
    eventos += [{"type": "content_block_stop", "index": 0},
                {"type": "message_delta", "delta": {"stop_reason": "end_turn", "stop_sequence": None},
                 "usage": {"output_tokens": 30}}, {"type": "message_stop"}]
    cliente = anthropic.Anthropic(api_key="sk-ant-teste", http_client=anthropic.DefaultHttpxClient(
        transport=httpx2.MockTransport(lambda p: httpx2.Response(
            200, headers={"content-type": "text/event-stream"}, content=_sse(eventos)))))
    recebidos = []

    def parar():
        return len(recebidos) >= 3

    for item in cerebro.pensar_aos_poucos([{"role": "user", "content": "conta até 20"}], cliente=cliente, parar=parar):
        recebidos.append(item)
    final = recebidos[-1]
    assert recebidos[:3] == ["0 ", "1 ", "2 "] and final.parada and final.novas == []
    assert final.custo_usd > 0                     # a entrada já foi cobrada


# ---------- servidor: confirmar, parar, teto ----------

def _eventos(texto):
    return [json.loads(l[6:]) for l in texto.split("\n\n") if l.startswith("data: ")]


@pytest.fixture
def cliente():
    servidor.conversa.zerar()
    servidor.conversa.sempre.clear()
    return TestClient(servidor.app)


CAB = {"x-token": servidor.TOKEN}


def test_servidor_pede_confirmacao_e_espera_o_clique(cliente, monkeypatch):
    def falso(mensagens, sistema="", esforco="low", ferramentas=None, executar=None, cliente=None, parar=None):
        executar("lembrar", {"chave": "cor", "valor": "azul"})
        yield cerebro.Acao(executar("esquecer", {"chave": "cor"})[1])
        yield cerebro.Resposta("Pronto.", "claude-sonnet-5-5", 10, 5, 0.0001,
                               novas=[{"role": "assistant", "content": [{"type": "text", "text": "Pronto."}]}])
    monkeypatch.setattr(cerebro, "pensar_aos_poucos", falso)

    recebidos = []
    with cliente.stream("POST", "/api/mensagem", json={"texto": "esquece minha cor"}, headers=CAB) as r:
        for linha in r.iter_lines():
            if not linha.startswith("data: "):
                continue
            ev = json.loads(linha[6:])
            recebidos.append(ev)
            if ev["tipo"] == "confirmar":
                assert ev["texto"] == "Esquecer o fato 'cor' (hoje: azul)" and ev["risco"] == "A" and ev["sempre"]
                # o clique vem da página, por outro caminho
                threading.Thread(target=lambda: cliente.post(
                    "/api/confirmar", json={"id": ev["id"], "resposta": "sim"}, headers=CAB)).start()
    tipos = [e["tipo"] for e in recebidos]
    assert tipos == ["confirmar", "confirmado", "acao", "fim"]
    assert recebidos[2]["texto"] == "🧹 Esquecido: cor."
    assert cliente.post("/api/confirmar", json={"id": "x", "resposta": "sim"}, headers=CAB).status_code == 404


def test_servidor_botao_parar(cliente, monkeypatch):
    def falso(mensagens, sistema="", esforco="low", ferramentas=None, executar=None, cliente=None, parar=None):
        for i in range(10_000):
            if parar():
                yield cerebro.Resposta("", "claude-sonnet-5-5", 10, 0, 0.00002, parada=True)
                return
            yield f"{i} "
            threading.Event().wait(0.01)
    monkeypatch.setattr(cerebro, "pensar_aos_poucos", falso)

    recebidos = []
    with cliente.stream("POST", "/api/mensagem", json={"texto": "conta até mil"}, headers=CAB) as r:
        for linha in r.iter_lines():
            if linha.startswith("data: "):
                recebidos.append(json.loads(linha[6:]))
                if len(recebidos) == 3:
                    assert cliente.post("/api/parar", headers=CAB).status_code == 200
    assert recebidos[-1]["tipo"] == "fim" and recebidos[-1]["parada"]
    assert len(recebidos) < 100
    assert servidor.conversa.mensagens == []          # resposta parada não entra no histórico
    assert gate.ler_registro()[0]["acao"] == "Pedro apertou Parar"
    registro = cliente.get("/api/registro", headers=CAB).json()
    assert registro["eventos"][0]["resultado"] == "parado" and registro["gasto_hoje"] > 0


def test_servidor_respeita_o_teto_diario(cliente, monkeypatch):
    monkeypatch.setattr(cerebro, "pensar_aos_poucos", lambda *a, **k: pytest.fail("não devia chamar a API"))
    gate.somar_gasto(0.51)
    r = cliente.post("/api/mensagem", json={"texto": "oi"}, headers=CAB)
    ev = _eventos(r.text)
    assert ev[0]["tipo"] == "erro" and "teto de gasto" in ev[0]["texto"]
    # a trava foi liberada: dá para mandar outra
    assert cliente.post("/api/mensagem", json={"texto": "oi"}, headers=CAB).status_code == 200


def test_servidor_mostra_a_config(cliente, dados_temporarios):
    dados = cliente.get("/api/config", headers=CAB).json()
    assert dados["pastas"] == [str(dados_temporarios["permitida"])] and dados["limite_diario_usd"] == 0.5
    assert cliente.get("/api/config").status_code == 401
    assert cliente.get("/api/registro?dia=ontem", headers=CAB).status_code == 400
