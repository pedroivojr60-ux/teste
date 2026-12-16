"""Portão de risco (Apêndice B do manual). Toda ferramenta da Lid passa por aqui.

V verde: só lê. Executa e registra.
A amarelo: muda algo que dá para desfazer. Confirma na 1ª vez; depois pode virar "sempre".
R vermelho: apaga, envia, gasta, sem volta. Confirma SEMPRE, com os valores reais.
Quem confirma é a PESSOA (clique na tela), nunca o modelo.
"""
import json
import threading
import time
from collections.abc import Callable
from dataclasses import dataclass
from enum import Enum
from typing import Any

from lid import memoria


class Risco(str, Enum):
    VERDE = "V"
    AMARELO = "A"
    VERMELHO = "R"


@dataclass
class Ferramenta:
    nome: str
    risco: Risco
    descricao: str
    esquema: dict
    executar: Callable[..., Any]
    frase: Callable[..., str]          # descreve a ação em português claro, com os valores reais


class Parado(Exception):
    """Levantada por uma ferramenta demorada quando a pessoa aperta Parar."""


PARADO = threading.Event()             # botão de parada: qualquer ponto do código checa


def checar_parada() -> None:
    if PARADO.is_set():
        raise Parado()


def _log():
    return memoria.PASTA_DADOS / "auditoria.jsonl"


def _gasto():
    return memoria.PASTA_DADOS / "gasto.json"


def registrar(evento: dict) -> None:
    arquivo = _log()
    arquivo.parent.mkdir(parents=True, exist_ok=True)
    evento = {"quando": time.strftime("%Y-%m-%d %H:%M:%S"), **evento}
    with arquivo.open("a", encoding="utf-8") as f:   # só acrescenta; nunca reescreve
        f.write(json.dumps(evento, ensure_ascii=False) + "\n")


def ler_registro(dia: str | None = None, limite: int = 200) -> list[dict]:
    """Eventos de um dia (AAAA-MM-DD; hoje se vazio), do mais novo para o mais antigo."""
    dia = dia or time.strftime("%Y-%m-%d")
    arquivo = _log()
    if not arquivo.exists():
        return []
    eventos = []
    with arquivo.open(encoding="utf-8") as f:
        for linha in f:
            try:
                evento = json.loads(linha)
            except json.JSONDecodeError:
                continue
            if evento.get("quando", "").startswith(dia):
                eventos.append(evento)
    return eventos[::-1][:limite]


def gasto_hoje() -> float:
    try:
        dados = json.loads(_gasto().read_text(encoding="utf-8"))
    except (FileNotFoundError, json.JSONDecodeError):
        return 0.0
    return dados.get("usd", 0.0) if dados.get("dia") == time.strftime("%Y-%m-%d") else 0.0


def somar_gasto(usd: float) -> None:
    arquivo = _gasto()
    arquivo.parent.mkdir(parents=True, exist_ok=True)
    total = gasto_hoje() + usd
    arquivo.write_text(json.dumps({"dia": time.strftime("%Y-%m-%d"), "usd": total}), encoding="utf-8")


Confirmar = Callable[[str, Risco], str]   # devolve "sim", "sempre" ou "nao"


def rodar(f: Ferramenta, args: dict, confirmar: Confirmar, sempre: set[str], limite_usd: float) -> dict:
    """confirmar() pergunta à PESSOA. 'sempre' guarda os tipos amarelos já liberados nesta sessão."""
    if PARADO.is_set():
        return {"ok": False, "motivo": "parado pela pessoa"}
    if gasto_hoje() >= limite_usd:
        return {"ok": False, "motivo": "limite diário de gasto atingido"}
    try:
        texto = f.frase(**args)
    except TypeError as e:                       # argumentos errados vindos do modelo
        return {"ok": False, "motivo": f"argumentos inválidos: {e}"}
    precisa = f.risco is Risco.VERMELHO or (f.risco is Risco.AMARELO and f.nome not in sempre)
    if precisa:
        resposta = confirmar(texto, f.risco)
        if resposta not in ("sim", "sempre"):
            registrar({"ferramenta": f.nome, "risco": f.risco.value, "acao": texto, "resultado": "recusado"})
            return {"ok": False, "motivo": "a pessoa não confirmou"}
        if resposta == "sempre" and f.risco is Risco.AMARELO:
            sempre.add(f.nome)
    try:
        saida = f.executar(**args)
        resultado = {"ok": True, "saida": saida}
    except Parado:
        resultado = {"ok": False, "motivo": "parado pela pessoa"}
    except Exception as e:                       # erro vira dado, não vira "concluído"
        resultado = {"ok": False, "motivo": f"{type(e).__name__}: {e}"}
    registrar({"ferramenta": f.nome, "risco": f.risco.value, "acao": texto,
               "resultado": "ok" if resultado["ok"] else resultado["motivo"]})
    return resultado
