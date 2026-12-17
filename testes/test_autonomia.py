"""Modo "só pergunta o importante" (padrão), o botão 🛡️ e o atalho para abrir a Lid."""
import json

import pytest
from fastapi.testclient import TestClient

from lid import atalho, ferramentas, gate, servidor


@pytest.fixture
def so_o_importante(dados_temporarios):
    gate.mudar_simulacao(False)
    gate.mudar_modo_perguntar("importante")
    return dados_temporarios


def _nunca_pergunta(*_):
    pytest.fail("não devia perguntar")


def test_padrao_e_so_o_importante(dados_temporarios):
    (dados_temporarios["dados"] / "estado.json").unlink()
    assert gate.modo_perguntar() == "importante"
    assert gate.simulacao() is True                    # a simulação continua começando ligada


def test_tarefas_comuns_nao_perguntam(so_o_importante):
    pasta = so_o_importante["permitida"]
    _, frase = ferramentas.executar("criar_pasta", {"caminho": str(pasta / "Compras")}, _nunca_pergunta, set(), 1.0)
    assert (pasta / "Compras").is_dir() and frase.startswith("📁")
    resultado, _ = ferramentas.executar(
        "rodar_comando", {"linguagem": "python", "codigo": "print(6 * 7)", "motivo": "conta", "pasta": str(pasta)},
        _nunca_pergunta, set(), 1.0)
    assert "42" in resultado


def test_apagar_continua_perguntando(so_o_importante):
    alvo = so_o_importante["permitida"] / "velho.txt"
    alvo.write_text("x", encoding="utf-8")
    perguntas = []

    def confirmar(texto, risco):
        perguntas.append(texto)
        return "sempre"                                # nem o "sempre" vale para o importante

    for _ in range(2):
        alvo.write_text("x", encoding="utf-8")
        ferramentas.executar("mandar_para_quarentena", {"caminho": str(alvo)}, confirmar, set(), 1.0)
    assert len(perguntas) == 2 and not alvo.exists()


def test_bloqueios_continuam_valendo(so_o_importante):
    resultado, _ = ferramentas.executar(
        "rodar_comando", {"linguagem": "powershell", "codigo": "Remove-Item x -Recurse", "motivo": "apagar"},
        _nunca_pergunta, set(), 1.0)
    assert "Bloqueado" in resultado


def test_depois_de_ler_a_internet_volta_a_perguntar(so_o_importante):
    pasta = so_o_importante["permitida"]
    perguntas = []
    gate.LEU_A_INTERNET.set()
    ferramentas.executar("criar_pasta", {"caminho": str(pasta / "X")}, lambda t, r: perguntas.append(t) or "nao",
                         set(), 1.0)
    assert perguntas and not (pasta / "X").exists()
    # ler (verde) continua livre
    ferramentas.executar("listar_pasta", {"caminho": str(pasta)}, _nunca_pergunta, set(), 1.0)


def test_cada_resposta_comeca_sem_internet():
    from lid import cerebro
    gate.LEU_A_INTERNET.set()

    class Falha(Exception):
        pass

    class ClienteQuebrado:
        class beta:
            class messages:
                @staticmethod
                def stream(**_):
                    raise Falha()

    with pytest.raises(Falha):
        list(cerebro.pensar_aos_poucos([{"role": "user", "content": "oi"}], "s", cliente=ClienteQuebrado()))
    assert not gate.LEU_A_INTERNET.is_set()


def test_modo_sempre_volta_ao_jeito_antigo(so_o_importante):
    gate.mudar_modo_perguntar("sempre")
    perguntas = []
    ferramentas.executar("criar_pasta", {"caminho": str(so_o_importante["permitida"] / "Y")},
                         lambda t, r: perguntas.append(t) or "sim", set(), 1.0)
    assert perguntas
    with pytest.raises(ValueError):
        gate.mudar_modo_perguntar("nunca")


def test_botao_da_pagina(so_o_importante):
    cliente = TestClient(servidor.app)
    cab = {"x-token": servidor.TOKEN}
    assert cliente.get("/api/perguntar", headers=cab).json() == {"modo": "importante"}
    assert cliente.post("/api/perguntar", headers=cab, json={"modo": "sempre"}).json() == {"modo": "sempre"}
    assert gate.simulacao() is False                   # mudar o modo não mexe na simulação
    assert cliente.post("/api/perguntar", headers=cab, json={"modo": "nunca"}).status_code == 400
    assert cliente.get("/api/perguntar").status_code == 401
    assert any("Perguntar antes de agir" in e["acao"] for e in gate.ler_registro())


# ---------- atalho para abrir ----------

def test_ja_aberta_so_mostra_a_pagina(monkeypatch, dados_temporarios):
    abertos = []
    monkeypatch.setattr(servidor.cofre, "ler", lambda: "sk-ant-x")
    monkeypatch.setattr(servidor, "_porta_livre", lambda: False)
    monkeypatch.setattr(servidor, "_abrir_navegador", abertos.append)
    servidor._salvar_endereco(f"http://127.0.0.1:{servidor.PORTA}/?t=abc")
    assert servidor.iniciar() == 0 and abertos == [f"http://127.0.0.1:{servidor.PORTA}/?t=abc"]


def test_porta_ocupada_por_outro_programa(monkeypatch, dados_temporarios):
    monkeypatch.setattr(servidor.cofre, "ler", lambda: "sk-ant-x")
    monkeypatch.setattr(servidor, "_porta_livre", lambda: False)
    monkeypatch.setattr(servidor, "_abrir_navegador", lambda u: pytest.fail("não devia abrir"))
    assert servidor.iniciar() == 1
    servidor._salvar_endereco("https://site-estranho.com/")     # endereço que não é da Lid: ignora
    assert servidor.iniciar() == 1


def test_icone(tmp_path):
    from PIL import Image
    arquivo = atalho.fazer_icone(tmp_path / "lid.ico")
    with Image.open(arquivo) as img:
        assert img.format == "ICO" and (256, 256) in img.info["sizes"]


def test_atalho_fora_do_windows(monkeypatch):
    monkeypatch.setattr(atalho.sys, "platform", "linux")
    assert atalho.criar() == 1


def test_atalho_no_windows_chama_o_powershell(monkeypatch, dados_temporarios):
    chamadas = []

    class Resultado:
        returncode = 0
        stdout = "C:\\Users\\Pedro\\Desktop\\Lid.lnk\n"
        stderr = ""

    def rodar(cmd, env, **_):
        chamadas.append((cmd, env))
        return Resultado()

    monkeypatch.setattr(atalho.sys, "platform", "win32")
    monkeypatch.setattr(atalho.subprocess, "run", rodar)
    assert atalho.criar() == 0
    cmd, env = chamadas[0]
    assert cmd[0] == "powershell" and "CreateShortcut" in cmd[-1]
    assert env["LID_ALVO"].endswith("iniciar.bat") and env["LID_TECLA"] == "CTRL+ALT+L"
    assert (dados_temporarios["dados"] / "lid.ico").exists()
    assert json.dumps(cmd).count("LID_") >= 4                   # caminhos vão por variável, não no texto
