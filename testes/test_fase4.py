"""Testes da Fase 4 (mãos que agem): criar, mover, quarentena, restaurar, simulação e confirmação."""
import json

import pytest
from fastapi.testclient import TestClient

from lid import acoes, ferramentas, gate, maos, servidor


@pytest.fixture
def pasta(dados_temporarios):
    p = dados_temporarios["permitida"]
    (p / "fotos").mkdir()
    (p / "fotos" / "praia.jpg").write_bytes(b"x" * 2048)
    (p / "nota.txt").write_text("antiga", encoding="utf-8")
    return p


@pytest.fixture
def de_verdade():
    gate.mudar_simulacao(False)


def _executar(nome, entrada, resposta="sim", sempre=None):
    perguntas = []
    r = ferramentas.executar(nome, entrada, lambda texto, risco: perguntas.append((texto, risco)) or resposta,
                             set() if sempre is None else sempre, 0.50)
    return r, perguntas


# ---------- simulação ----------

def test_simulacao_comeca_ligada_e_nao_mexe_em_nada(pasta):
    assert gate.simulacao()
    (resultado, frase), perguntas = _executar("criar_pasta", {"caminho": "nova"})
    assert resultado.startswith("SIMULAÇÃO") and frase.startswith("🧪") and perguntas == []
    assert not (pasta / "nova").exists()
    (resultado, _), _ = _executar("mandar_para_quarentena", {"caminho": "fotos"})
    assert resultado.startswith("SIMULAÇÃO") and (pasta / "fotos" / "praia.jpg").exists()
    assert gate.ler_registro()[0]["resultado"] == "simulado"


def test_simulacao_ainda_confere_o_caminho(pasta, tmp_path):
    (resultado, _), perguntas = _executar("criar_pasta", {"caminho": str(tmp_path / "fora")})
    assert "fora das pastas permitidas" in resultado and perguntas == []


# ---------- de verdade ----------

def test_criar_pasta_e_nota(pasta, de_verdade):
    (resultado, frase), perguntas = _executar("criar_pasta", {"caminho": "Compras"})
    assert (pasta / "Compras").is_dir() and frase.startswith("📁")
    assert perguntas == [(f"Criar a pasta '{pasta / 'Compras'}'", gate.Risco.AMARELO)]
    (resultado, _), perguntas = _executar("criar_nota", {"caminho": "Compras/lista.txt", "texto": "pão\nleite"})
    assert (pasta / "Compras" / "lista.txt").read_text(encoding="utf-8") == "pão\nleite"
    assert "pão" in perguntas[0][0]


def test_nunca_sobrescreve(pasta, de_verdade):
    (resultado, _), perguntas = _executar("criar_nota", {"caminho": "nota.txt", "texto": "nova"})
    assert "Já existe" in resultado and perguntas == []       # nem chega a perguntar
    assert (pasta / "nota.txt").read_text(encoding="utf-8") == "antiga"
    (resultado, _), _ = _executar("mover", {"origem": "fotos/praia.jpg", "destino": "nota.txt"})
    assert "Já existe" in resultado and (pasta / "fotos" / "praia.jpg").exists()


def test_nota_so_de_texto(pasta, de_verdade):
    (resultado, _), _ = _executar("criar_nota", {"caminho": "script.bat", "texto": "del *"})
    assert ".txt ou .md" in resultado and not (pasta / "script.bat").exists()


def test_mover_renomear_e_para_dentro(pasta, de_verdade):
    (_, _), perguntas = _executar("mover", {"origem": "nota.txt", "destino": "nota velha.txt"})
    assert perguntas[0][0].startswith("Renomear") and (pasta / "nota velha.txt").exists()
    (_, _), perguntas = _executar("mover", {"origem": "nota velha.txt", "destino": "fotos"})
    assert perguntas[0][0].startswith("Mover") and (pasta / "fotos" / "nota velha.txt").exists()
    (resultado, _), _ = _executar("mover", {"origem": "fotos", "destino": "fotos/sub"})
    assert "dentro dela mesma" in resultado


def test_nao_confirmado_nao_mexe(pasta, de_verdade):
    (resultado, frase), _ = _executar("mover", {"origem": "nota.txt", "destino": "outra.txt"}, resposta="nao")
    assert "não confirmou" in resultado and (pasta / "nota.txt").exists() and not (pasta / "outra.txt").exists()


def test_nao_mexe_fora_nem_na_pasta_inteira_nem_na_lid(pasta, de_verdade, tmp_path):
    (tmp_path / "fora.txt").write_text("x", encoding="utf-8")
    for entrada in ({"origem": str(tmp_path / "fora.txt"), "destino": "fora.txt"},
                    {"origem": "nota.txt", "destino": str(tmp_path / "nota.txt")},
                    {"origem": "nota.txt", "destino": "../nota.txt"}):
        (resultado, _), perguntas = _executar("mover", entrada)
        assert "fora das pastas permitidas" in resultado and perguntas == []
    (resultado, _), _ = _executar("mandar_para_quarentena", {"caminho": str(pasta)})
    assert "pastas liberadas inteira" in resultado and pasta.exists()
    with pytest.raises(maos.ForaDaPasta):
        maos.caminho_seguro(str(maos.RAIZ_LID / "lid" / "gate.py"))


def test_quarentena_pede_toda_vez_e_restaura(pasta, de_verdade):
    sempre = set()
    (resultado, frase), perguntas = _executar("mandar_para_quarentena", {"caminho": "fotos"},
                                              resposta="sempre", sempre=sempre)
    texto, risco = perguntas[0]
    assert risco is gate.Risco.VERMELHO and "2.0 KB" in texto and "restaurar" in texto
    assert not (pasta / "fotos").exists() and sempre == set()
    itens = acoes.listar_quarentena()
    assert len(itens) == 1 and itens[0]["origem"] == str(pasta / "fotos")
    assert (acoes._pasta_quarentena() / itens[0]["id"] / "item" / "praia.jpg").exists()   # nada foi apagado

    # o "sempre" não vale para vermelho: pergunta de novo
    (_, _), perguntas = _executar("mandar_para_quarentena", {"caminho": "nota.txt"}, sempre=sempre)
    assert len(perguntas) == 1

    (resultado, frase), _ = _executar("restaurar", {"id": itens[0]["id"]})
    assert (pasta / "fotos" / "praia.jpg").exists() and frase.startswith("↩️")
    (resultado, _), _ = _executar("restaurar", {"id": itens[0]["id"]})
    assert "já foi restaurado" in resultado


def test_restaurar_nao_sobrescreve_e_nao_aceita_caminho(pasta, de_verdade):
    _executar("mandar_para_quarentena", {"caminho": "nota.txt"})
    (pasta / "nota.txt").write_text("outra", encoding="utf-8")
    ident = acoes.listar_quarentena()[0]["id"]
    (resultado, _), _ = _executar("restaurar", {"id": ident})
    assert "Já existe" in resultado and (pasta / "nota.txt").read_text(encoding="utf-8") == "outra"
    (resultado, _), _ = _executar("restaurar", {"id": "../../segredo"})
    assert "inválido" in resultado


def test_parar_antes_de_agir(pasta, de_verdade):
    gate.PARADO.set()
    (resultado, _), _ = _executar("criar_pasta", {"caminho": "nova"})
    assert resultado == "Parado pelo Pedro." and not (pasta / "nova").exists()


# ---------- servidor ----------

CAB = {"x-token": servidor.TOKEN}


def test_servidor_simulacao_e_quarentena(pasta):
    cliente = TestClient(servidor.app)
    assert cliente.get("/api/simulacao", headers=CAB).json() == {"ligada": True}
    assert cliente.post("/api/simulacao", json={"ligada": False}).status_code == 401
    assert cliente.post("/api/simulacao", json={"ligada": False}, headers=CAB).json() == {"ligada": False}
    assert gate.ler_registro()[0]["acao"] == "Modo simulação desligado"

    _executar("mandar_para_quarentena", {"caminho": "nota.txt"})
    itens = cliente.get("/api/quarentena", headers=CAB).json()["itens"]
    assert itens[0]["nome"] == "nota.txt"
    r = cliente.post("/api/quarentena/restaurar", json={"id": itens[0]["id"]}, headers=CAB)
    assert r.status_code == 200 and (pasta / "nota.txt").exists()
    r = cliente.post("/api/quarentena/restaurar", json={"id": itens[0]["id"]}, headers=CAB)
    assert r.status_code == 400 and "já foi restaurado" in r.json()["detail"]
    assert json.loads((gate._log()).read_text(encoding="utf-8").splitlines()[-1])["ferramenta"] == "restaurar (painel)"


# ---------- pasta de usuário inteira, com o sistema bloqueado ----------

@pytest.fixture
def casa(dados_temporarios, tmp_path, monkeypatch):
    home = tmp_path / "Users" / "Pedro"
    for nome in ("Documents", "Desktop", "AppData/Local/Google/Chrome/User Data/Default", "Projetos"):
        (home / nome).mkdir(parents=True)
    (home / "Documents" / "carta.txt").write_text("oi", encoding="utf-8")
    (home / "NTUSER.DAT").write_text("registro", encoding="utf-8")
    sistema = tmp_path / "Windows"
    (sistema / "System32").mkdir(parents=True)
    monkeypatch.setenv("HOME", str(home))
    monkeypatch.setenv("USERPROFILE", str(home))
    monkeypatch.setenv("SystemRoot", str(sistema))
    (dados_temporarios["dados"] / "config.toml").write_text(f"pastas = ['~', '{sistema}']\n", encoding="utf-8")
    gate.mudar_simulacao(False)
    return home, sistema


def test_til_libera_a_pasta_de_usuario(casa):
    home, _ = casa
    assert maos.pastas_permitidas()[0] == home.resolve()
    assert "carta.txt" in maos.listar_pasta("Documents")


def test_appdata_e_registro_bloqueados_e_sistema_liberado(casa, monkeypatch):
    home, sistema = casa
    texto = maos.listar_pasta()
    assert "Documents" in texto and "AppData" not in texto and "NTUSER" not in texto
    for pedido in ("AppData", "AppData/Local/Google/Chrome/User Data/Default", "NTUSER.DAT"):
        with pytest.raises(maos.ForaDaPasta):
            maos.caminho_seguro(pedido)
    # AppData fora do lugar de sempre também (pela variável do Windows)
    monkeypatch.setenv("LOCALAPPDATA", str(home / "Projetos"))
    with pytest.raises(maos.ForaDaPasta):
        maos.caminho_seguro("Projetos")
    # a pasta do Windows foi liberada a pedido do Pedro (dez/2026)
    assert maos.caminho_seguro(str(sistema / "System32")) == (sistema / "System32").resolve()
    assert "AppData" not in maos.espaco()


def test_pastas_especiais_nao_saem_do_lugar(casa):
    home, _ = casa
    (resultado, _), perguntas = _executar("mandar_para_quarentena", {"caminho": "Documents"})
    assert "pasta especial do Windows" in resultado and perguntas == [] and (home / "Documents").is_dir()
    (resultado, _), _ = _executar("mover", {"origem": "Desktop", "destino": "Projetos"})
    assert "pasta especial" in resultado
    # dentro delas, pode
    (resultado, _), _ = _executar("mover", {"origem": "Documents/carta.txt", "destino": "Desktop"})
    assert (home / "Desktop" / "carta.txt").exists()


def test_config_antiga_so_com_downloads_vira_pasta_de_usuario(dados_temporarios, monkeypatch, tmp_path):
    from lid import config
    monkeypatch.setenv("HOME", str(tmp_path))
    downloads = tmp_path / "Downloads"
    antiga = ("# Pastas que a Lid pode LER (ela nunca lê fora delas, e nunca apaga nem muda nada).\n"
              f"pastas = ['{downloads}']\nlimite_diario_usd = 0.3\n")
    config.arquivo().write_text(antiga, encoding="utf-8")
    dados = config.ler()
    # o Pedro pediu tudo liberado (dez/2026): o padrão antigo vira '*' (todos os discos)
    assert "pastas = ['*']" in config.arquivo().read_text(encoding="utf-8")
    assert dados["pastas"] == config._todos_os_discos() and dados["limite_diario_usd"] == 0.3
    # editada pelo Pedro: não mexe
    editada = antiga.replace(f"['{downloads}']", f"['{downloads}', 'D:\\\\Fotos']")
    config.arquivo().write_text(editada, encoding="utf-8")
    config.ler()
    assert config.arquivo().read_text(encoding="utf-8") == editada


# ---------- abrir arquivos e programas ----------

@pytest.fixture
def abertos(monkeypatch):
    lista = []
    monkeypatch.setattr(acoes, "_abrir", lambda alvo: lista.append(alvo))
    return lista


def test_abrir_arquivo_pede_e_abre(pasta, de_verdade, abertos):
    (resultado, frase), perguntas = _executar("abrir_arquivo", {"caminho": "fotos/praia.jpg"})
    assert abertos == [str(pasta / "fotos" / "praia.jpg")] and frase.startswith("📂")
    assert perguntas[0][0] == f"Abrir o arquivo '{pasta / 'fotos' / 'praia.jpg'}'"


@pytest.mark.parametrize("nome", ["instalador.exe", "limpar.bat", "atalho.lnk", "script.ps1", "x.vbs"])
def test_nao_abre_programa_nem_atalho(pasta, de_verdade, abertos, nome):
    (pasta / nome).write_text("x", encoding="utf-8")
    (resultado, _), perguntas = _executar("abrir_arquivo", {"caminho": nome})
    assert "não roda arquivos assim" in resultado and abertos == [] and perguntas == []


def test_abrir_em_simulacao_nao_abre(pasta, abertos):
    (resultado, frase), _ = _executar("abrir_arquivo", {"caminho": "nota.txt"})
    assert resultado.startswith("SIMULAÇÃO") and abertos == []


@pytest.fixture
def menu(monkeypatch):
    monkeypatch.setattr(acoes, "_PROGRAMAS", None)
    monkeypatch.setattr(acoes, "_ler_menu_iniciar", lambda: [
        {"nome": "Spotify", "id": "SpotifyAB.SpotifyMusic!Spotify"},
        {"nome": "Calculadora", "id": "Microsoft.WindowsCalculator!App"},
        {"nome": "Google Chrome", "id": "Chrome"},
        {"nome": "Windows PowerShell", "id": "ps"},
        {"nome": "Prompt de Comando", "id": "cmd"},
        {"nome": "Editor do Registro", "id": "regedit"},
        {"nome": "Terminal", "id": "wt"},
        {"nome": "Microsoft Teams", "id": "teams"},
        {"nome": "Microsoft Edge", "id": "edge"},
    ])
    chamadas = []
    monkeypatch.setattr(acoes.subprocess, "Popen", lambda args, **k: chamadas.append(args))
    monkeypatch.setattr(acoes.sys, "platform", "win32")
    return chamadas


def test_lista_de_programas_sem_os_perigosos(menu):
    texto = acoes.listar_programas()
    assert "Spotify" in texto and "Calculadora" in texto
    for perigoso in ("PowerShell", "Prompt de Comando", "Registro", "Terminal"):
        assert perigoso not in texto


def test_abrir_programa_sempre_vale_so_para_aquele(dados_temporarios, de_verdade, menu):
    sempre = set()
    (_, frase), perguntas = _executar("abrir_programa", {"nome": "spotify"}, resposta="sempre", sempre=sempre)
    assert menu == [["explorer.exe", "shell:AppsFolder\\SpotifyAB.SpotifyMusic!Spotify"]] and frase.startswith("🚀")
    assert perguntas[0][0] == "Abrir o programa Spotify"
    (_, _), perguntas = _executar("abrir_programa", {"nome": "Spotify"}, sempre=sempre)
    assert perguntas == []                                   # o Spotify já foi liberado
    (_, _), perguntas = _executar("abrir_programa", {"nome": "calculadora"}, sempre=sempre)
    assert len(perguntas) == 1                               # outro programa: pergunta


def test_programa_ambiguo_bloqueado_ou_inexistente(dados_temporarios, de_verdade, menu):
    (resultado, _), _ = _executar("abrir_programa", {"nome": "microsoft"})
    assert "mais de um" in resultado and "Teams" in resultado
    (resultado, _), perguntas = _executar("abrir_programa", {"nome": "PowerShell"})
    assert "Não achei" in resultado and perguntas == [] and menu == []
