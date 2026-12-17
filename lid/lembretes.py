"""Lembretes pelo relógio de parede (Fase 7 do manual).

Nada de "dormir N minutos": o computador dorme e o tempo se perde. Um vigia confere a hora
atual a cada poucos segundos; se o PC acordou depois da hora, o lembrete dispara atrasado
e avisa que atrasou. Proatividade só AVISA, nunca age. No máximo AVISOS_POR_HORA por hora.

Onde o aviso aparece: na página da Lid (se estiver aberta), numa janelinha do Windows e no
WhatsApp (se estiver ligado e o Pedro tiver falado com a Lid nas últimas 24 horas, regra da Meta).
"""
import json
import secrets
import sys
import threading
import time
from collections.abc import Callable
from datetime import datetime, timedelta

from lid import gate, memoria

FORMATO = "%Y-%m-%d %H:%M"
ATRASO_AVISADO = timedelta(minutes=10)
AVISOS_POR_HORA = 6
INTERVALO = 15                  # segundos entre conferências do relógio


class LembreteInvalido(Exception):
    pass


def _arquivo():
    return memoria.PASTA_DADOS / "lembretes.json"


_trava = threading.Lock()


def _ler() -> list[dict]:
    try:
        return json.loads(_arquivo().read_text(encoding="utf-8"))
    except (FileNotFoundError, json.JSONDecodeError):
        return []


def _gravar(itens: list[dict]) -> None:
    arquivo = _arquivo()
    arquivo.parent.mkdir(parents=True, exist_ok=True)
    temporario = arquivo.with_suffix(".tmp")
    temporario.write_text(json.dumps(itens, ensure_ascii=False, indent=1), encoding="utf-8")
    temporario.replace(arquivo)


def _quando(texto: str, agora: datetime | None = None) -> datetime:
    agora = agora or datetime.now()
    try:
        alvo = datetime.strptime(texto.strip().replace("T", " ")[:16], FORMATO)
    except ValueError:
        raise LembreteInvalido("Use a data e hora no formato AAAA-MM-DD HH:MM, ex.: 2026-12-18 09:30.") from None
    if alvo < agora - timedelta(minutes=1):
        raise LembreteInvalido(f"Esse horário ({alvo.strftime('%d/%m %H:%M')}) já passou.")
    if alvo > agora + timedelta(days=366):
        raise LembreteInvalido("No máximo um ano para a frente.")
    return alvo


def validar_criar(quando: str, texto: str) -> None:
    _quando(quando)
    if not texto.strip() or len(texto) > 500:
        raise LembreteInvalido("O texto do lembrete precisa ter entre 1 e 500 caracteres.")


def frase_criar(quando: str, texto: str) -> str:
    return f"Criar um lembrete para {_quando(quando).strftime('%d/%m/%Y às %H:%M')}: \"{texto.strip()}\""


def criar(quando: str, texto: str) -> str:
    alvo = _quando(quando)
    with _trava:
        itens = _ler()
        item = {"id": secrets.token_hex(3), "quando": alvo.strftime(FORMATO), "texto": texto.strip(),
                "criado": datetime.now().strftime(FORMATO), "disparado": False}
        itens.append(item)
        _gravar(itens)
    return f"Lembrete {item['id']} criado para {alvo.strftime('%d/%m/%Y às %H:%M')}."


def listar() -> str:
    pendentes = sorted((i for i in _ler() if not i["disparado"]), key=lambda i: i["quando"])
    if not pendentes:
        return "Nenhum lembrete marcado."
    return "\n".join(f"- [{i['id']}] {datetime.strptime(i['quando'], FORMATO).strftime('%d/%m %H:%M')}: {i['texto']}"
                     for i in pendentes)


def _achar(id: str) -> dict:
    item = next((i for i in _ler() if i["id"] == id.strip() and not i["disparado"]), None)
    if item is None:
        raise LembreteInvalido(f"Não achei o lembrete '{id}'. Use listar_lembretes para ver os códigos.")
    return item


def validar_cancelar(id: str) -> None:
    _achar(id)


def frase_cancelar(id: str) -> str:
    item = _achar(id)
    return f"Cancelar o lembrete de {item['quando'][8:10]}/{item['quando'][5:7]} {item['quando'][11:]}: \"{item['texto']}\""


def cancelar(id: str) -> str:
    with _trava:
        itens = [i for i in _ler() if not (i["id"] == id.strip() and not i["disparado"])]
        _gravar(itens)
    return f"Lembrete {id} cancelado."


# ---------- o vigia ----------

# quem recebe os avisos: o servidor coloca aqui a página, a janelinha do Windows e o WhatsApp
SAIDAS: list[Callable[[str], None]] = []
PARA_A_PAGINA: list[dict] = []          # a página busca de tempos em tempos
_enviados: list[float] = []


def conferir(agora: datetime | None = None) -> list[str]:
    """Dispara o que venceu. Devolve as mensagens enviadas (para os testes)."""
    agora = agora or datetime.now()
    enviadas = []
    with _trava:
        itens = _ler()
        mudou = False
        for item in sorted(itens, key=lambda i: i["quando"]):
            if item["disparado"]:
                continue
            alvo = datetime.strptime(item["quando"], FORMATO)
            if alvo > agora:
                continue
            limite = time.time() - 3600
            _enviados[:] = [t for t in _enviados if t > limite]
            if len(_enviados) >= AVISOS_POR_HORA:
                break                                  # espera a próxima hora; continua pendente
            item["disparado"] = True
            mudou = True
            atraso = agora - alvo
            texto = f"⏰ Lembrete: {item['texto']}"
            if atraso > ATRASO_AVISADO:
                texto += f" (atrasado: era para {alvo.strftime('%d/%m às %H:%M')}; o computador devia estar desligado)"
            _enviados.append(time.time())
            enviadas.append(texto)
        if mudou:
            _gravar(itens)
    for texto in enviadas:
        gate.registrar({"ferramenta": "lembrete", "risco": "V", "acao": texto, "resultado": "avisado"})
        PARA_A_PAGINA.append({"id": secrets.token_hex(4), "texto": texto, "quando": time.time()})
        del PARA_A_PAGINA[:-50]
        for saida in list(SAIDAS):
            try:
                saida(texto)
            except Exception as e:                    # um canal falhar não pode calar os outros
                gate.registrar({"ferramenta": "lembrete", "risco": "-", "acao": "Avisar", "resultado": f"falhou: {e}"})
    return enviadas


def janelinha_do_windows(texto: str) -> None:
    if sys.platform != "win32":
        return
    import ctypes

    def mostrar():
        # MB_OK | MB_ICONINFORMATION | MB_SYSTEMMODAL | MB_SETFOREGROUND | MB_TOPMOST
        ctypes.windll.user32.MessageBoxW(None, texto, "Lid", 0x0 | 0x40 | 0x1000 | 0x10000 | 0x40000)
    threading.Thread(target=mostrar, daemon=True).start()


def ligar_vigia() -> None:
    def vigiar():
        while True:
            try:
                conferir()
            except Exception:
                pass
            time.sleep(INTERVALO)
    threading.Thread(target=vigiar, daemon=True).start()
