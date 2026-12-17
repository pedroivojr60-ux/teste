"""Portão de risco (Apêndice B do manual). Toda ferramenta da Lid passa por aqui.

V verde: só lê. Executa e registra.
A amarelo: muda algo que dá para desfazer.
R vermelho: muda muito ou mexe no PC inteiro (scripts, mouse e teclado, apagar).

Quanto perguntar é escolha do Pedro (botão 🛡️ na página):
- "importante" (padrão, pedido dele em dez/2026): a Lid só pergunta antes do que é muito importante
  (apagar, e no futuro enviar para outras pessoas ou gastar dinheiro), e também quando leu a internet
  na mesma resposta (uma página pode tentar dar ordens escondidas).
- "sempre": amarelo pergunta na 1ª vez (pode virar "sempre"), vermelho pergunta toda vez.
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
    # confere os argumentos ANTES de perguntar à pessoa (ex.: caminho fora da pasta); levanta erro se não der
    validar: Callable[..., None] | None = None
    # mexe em arquivos do computador: no modo simulação, só diz o que faria
    mexe_no_pc: bool = False
    # o "sim, sempre" vale para quê: por padrão, para a ferramenta toda; abrir_programa usa o nome do programa
    chave_sempre: Callable[..., str] | None = None
    # muito importante: pergunta mesmo no modo "só o importante" (ex.: apagar)
    importante: bool = False


class Parado(Exception):
    """Levantada por uma ferramenta demorada quando a pessoa aperta Parar."""


PARADO = threading.Event()             # botão de parada: qualquer ponto do código checa
# ligado quando a Lid leu a internet nesta resposta: aí ela volta a perguntar antes de agir
LEU_A_INTERNET = threading.Event()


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


def _estado():
    return memoria.PASTA_DADOS / "estado.json"


def _ler_estado() -> dict:
    try:
        dados = json.loads(_estado().read_text(encoding="utf-8"))
        return dados if isinstance(dados, dict) else {}
    except (FileNotFoundError, json.JSONDecodeError):
        return {}


def _gravar_estado(**mudancas) -> None:
    arquivo = _estado()
    arquivo.parent.mkdir(parents=True, exist_ok=True)
    arquivo.write_text(json.dumps({**_ler_estado(), **mudancas}), encoding="utf-8")


def simulacao() -> bool:
    """Modo simulação: ações amarelas e vermelhas só dizem o que fariam. Começa LIGADO."""
    return bool(_ler_estado().get("simulacao", True))


def mudar_simulacao(ligada: bool) -> None:
    _gravar_estado(simulacao=ligada)
    registrar({"ferramenta": "-", "risco": "-", "acao": "Modo simulação " + ("ligado" if ligada else "desligado"),
               "resultado": "ok"})


MODOS_DE_PERGUNTAR = ("importante", "sempre")


def modo_perguntar() -> str:
    modo = _ler_estado().get("perguntar", "importante")
    return modo if modo in MODOS_DE_PERGUNTAR else "importante"


def mudar_modo_perguntar(modo: str) -> None:
    if modo not in MODOS_DE_PERGUNTAR:
        raise ValueError(f"modo desconhecido: {modo}")
    _gravar_estado(perguntar=modo)
    registrar({"ferramenta": "-", "risco": "-", "resultado": "ok",
               "acao": "Perguntar antes de agir: " + ("só o importante" if modo == "importante" else "sempre")})


def precisa_perguntar(f: Ferramenta, chave: str, sempre: set[str]) -> bool:
    if f.risco is Risco.VERDE:
        return False
    if f.importante or LEU_A_INTERNET.is_set():
        return True
    if modo_perguntar() == "importante":
        return False
    return f.risco is Risco.VERMELHO or chave not in sempre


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
        if f.validar:
            f.validar(**args)
        texto = f.frase(**args)
    except TypeError as e:                       # argumentos errados vindos do modelo
        return {"ok": False, "motivo": f"argumentos inválidos: {e}"}
    except Exception as e:                       # ex.: caminho fora da pasta: nem pergunta
        registrar({"ferramenta": f.nome, "risco": f.risco.value, "acao": f.nome, "resultado": str(e)})
        return {"ok": False, "motivo": str(e)}
    if f.mexe_no_pc and simulacao():
        registrar({"ferramenta": f.nome, "risco": f.risco.value, "acao": texto, "resultado": "simulado"})
        return {"ok": True, "simulado": True,
                "saida": f"SIMULAÇÃO (nada foi feito): eu faria isto → {texto}. "
                         "Para fazer de verdade, o Pedro desliga o modo simulação no topo da página."}
    chave = f.nome + (":" + f.chave_sempre(**args).lower() if f.chave_sempre else "")
    if precisa_perguntar(f, chave, sempre):
        resposta = confirmar(texto, f.risco)
        if resposta not in ("sim", "sempre"):
            registrar({"ferramenta": f.nome, "risco": f.risco.value, "acao": texto, "resultado": "recusado"})
            return {"ok": False, "motivo": "a pessoa não confirmou"}
        if resposta == "sempre" and f.risco is Risco.AMARELO and not f.importante:
            sempre.add(chave)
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
