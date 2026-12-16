"""Testes da Fase 2 (memória). Cada teste usa um arquivo de memória novo, numa pasta temporária."""
import json

import pytest
from fastapi.testclient import TestClient

from lid import cerebro, ferramentas, memoria, servidor


def _executar(nome, entrada):
    return ferramentas.executar(nome, entrada, lambda texto, risco: "sim", set(), 0.50)


@pytest.fixture(autouse=True)
def arquivo(monkeypatch, tmp_path):
    caminho = tmp_path / "memoria.db"
    monkeypatch.setattr(memoria, "ARQUIVO", caminho)
    return caminho


def test_fato_sobrevive_a_fechar_e_abrir(arquivo):
    memoria.lembrar("café favorito", "espresso")
    # cada função abre e fecha o arquivo: ler de novo é como reabrir o programa
    assert arquivo.exists()
    assert memoria.fatos()[0]["valor"] == "espresso"


def test_contradicao_pergunta_antes_de_trocar():
    memoria.lembrar("restaurante favorito", "Ostradamus")
    resultado = memoria.lembrar("restaurante favorito", "Coco Bambu")
    assert resultado.startswith("CONTRADIÇÃO") and "Ostradamus" in resultado
    assert memoria.fatos()[0]["valor"] == "Ostradamus"
    assert "Atualizado" in memoria.lembrar("restaurante favorito", "Coco Bambu", substituir=True)
    assert memoria.fatos()[0]["valor"] == "Coco Bambu"


@pytest.mark.parametrize("valor", ["minha senha é 1234", "sk-ant-api03-abcdefghij", "123.456.789-09"])
def test_nao_guarda_segredo(valor):
    assert memoria.lembrar("algo", valor).startswith("Não guardei")
    assert memoria.fatos() == []


def test_esquecer():
    memoria.lembrar("time", "Avaí")
    assert memoria.esquecer("Time") == "Esquecido: time."
    assert memoria.fatos() == []


def test_busca_sem_acento_acha_com_acento():
    memoria.registrar("s1", "voce", "Tenho reunião com o contador na sexta")
    trechos = memoria.buscar("que dia é a reuniao?")
    assert len(trechos) == 1 and "[reunião]" in trechos[0]["trecho"]


def test_busca_ignora_a_conversa_atual():
    memoria.registrar("antiga", "voce", "meu cachorro se chama Thor")
    memoria.registrar("atual", "voce", "como se chama meu cachorro?")
    trechos = memoria.buscar("como se chama meu cachorro?", fora_da_sessao="atual")
    assert [t["trecho"] for t in trechos] == ["meu [cachorro] se [chama] Thor"]


def test_contexto_traz_data_fatos_e_trechos():
    memoria.lembrar("café favorito", "espresso")
    memoria.registrar("antiga", "voce", "amanhã vou ao dentista")
    texto = memoria.contexto("quando é o dentista?", "atual")
    assert texto.startswith("<memoria>") and "HOJE:" in texto
    assert "café favorito: espresso (guardado em" in texto
    assert "Pedro: amanhã vou ao [dentista]" in texto


def test_apagar_periodo_e_exportar():
    memoria.registrar("s", "voce", "oi")
    memoria.lembrar("cor", "azul")
    assert memoria.apagar_periodo("2000-01-01", "2999-12-31") == 1
    dados = memoria.exportar()
    assert dados["conversa"] == [] and dados["fatos"][0]["chave"] == "cor"


def test_ferramenta_lembrar_e_frase_na_tela():
    resultado, frase = _executar("lembrar", {"chave": "Café", "valor": "espresso"})
    assert resultado == "Guardado: café = espresso." and frase.startswith("🧠")
    resultado, frase = _executar("lembrar", {"chave": "café", "valor": "coado"})
    assert resultado.startswith("CONTRADIÇÃO") and "qual vale" in frase


def test_ferramenta_com_entrada_quebrada():
    resultado, _ = _executar("lembrar", {"chave": 5})
    assert resultado.startswith("Erro")
    assert _executar("apagar_tudo", {})[0].startswith("Ferramenta desconhecida")


def test_servidor_guarda_a_conversa_e_mostra_a_memoria(monkeypatch):
    def falso(mensagens, sistema="", esforco="low", ferramentas=None, executar=None, cliente=None, parar=None):
        # a mensagem chega com o bloco de memória antes do texto do Pedro
        assert mensagens[-1]["content"][0]["text"].startswith("<memoria>")
        yield cerebro.Acao(executar("lembrar", {"chave": "café favorito", "valor": "espresso"})[1])
        yield "Anotado!"
        yield cerebro.Resposta("Anotado!", "claude-sonnet-5-5", 10, 5, 0.0001,
                               novas=[{"role": "assistant", "content": [{"type": "text", "text": "Anotado!"}]}])
    monkeypatch.setattr(cerebro, "pensar_aos_poucos", falso)
    servidor.conversa.zerar()
    cliente = TestClient(servidor.app)
    cabecalho = {"x-token": servidor.TOKEN}

    r = cliente.post("/api/mensagem", json={"texto": "lembra que meu café favorito é espresso"}, headers=cabecalho)
    eventos = [json.loads(l[6:]) for l in r.text.split("\n\n") if l.startswith("data: ")]
    assert eventos[0] == {"tipo": "acao", "texto": "🧠 Guardado: café favorito = espresso."}

    assert cliente.get("/api/memoria").status_code == 401
    fatos = cliente.get("/api/memoria", headers=cabecalho).json()["fatos"]
    assert fatos[0]["chave"] == "café favorito"
    assert [c["texto"] for c in memoria.exportar()["conversa"]] == ["lembra que meu café favorito é espresso", "Anotado!"]

    assert cliente.post("/api/memoria/esquecer", json={"chave": "café favorito"}, headers=cabecalho).status_code == 200
    assert memoria.fatos() == []
    r = cliente.post("/api/memoria/apagar-periodo", json={"de": "2026-12-31", "ate": "2026-01-01"}, headers=cabecalho)
    assert r.status_code == 400
