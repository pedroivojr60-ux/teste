"""Chat da Lid no navegador.

Só atende o próprio computador (127.0.0.1) e só responde a quem tem o token criado
a cada vez que o servidor abre. O token vai no endereço que o iniciar.bat abre.
"""
import json
import secrets
import socket
import threading
import webbrowser
from pathlib import Path

import anthropic
import uvicorn
from fastapi import FastAPI, Header, HTTPException
from fastapi.responses import FileResponse, StreamingResponse
from pydantic import BaseModel

from lid import cerebro, cofre, erros, persona

ENDERECO = "127.0.0.1"
PORTA = 8765
PAGINA = Path(__file__).parent / "web" / "index.html"

TOKEN = secrets.token_urlsafe(24)
app = FastAPI(docs_url=None, redoc_url=None, openapi_url=None)


class Conversa:
    def __init__(self) -> None:
        self.mensagens: list[dict] = []
        self.custo_total = 0.0
        self.trava = threading.Lock()


conversa = Conversa()


class Pedido(BaseModel):
    texto: str


def _checar(token: str | None) -> None:
    if not secrets.compare_digest(token or "", TOKEN):
        raise HTTPException(401, "Token inválido. Abra a Lid pelo iniciar.bat.")


def _evento(dados: dict) -> str:
    return f"data: {json.dumps(dados, ensure_ascii=False)}\n\n"


@app.get("/")
def pagina() -> FileResponse:
    return FileResponse(PAGINA, headers={"Cache-Control": "no-store"})


@app.post("/api/mensagem")
def mensagem(pedido: Pedido, x_token: str | None = Header(None)) -> StreamingResponse:
    _checar(x_token)
    texto = pedido.texto.strip()
    if not texto:
        raise HTTPException(400, "Mensagem vazia.")
    if not conversa.trava.acquire(blocking=False):
        raise HTTPException(409, "A Lid ainda está respondendo a mensagem anterior.")

    def eventos():
        try:
            mensagens = conversa.mensagens + [{"role": "user", "content": texto}]
            resposta = None
            for item in cerebro.pensar_aos_poucos(mensagens, persona.SISTEMA):
                if isinstance(item, str):
                    yield _evento({"tipo": "texto", "texto": item})
                else:
                    resposta = item
            # uma resposta recusada não entra no histórico, nem a pergunta que a causou
            if not resposta.recusada:
                conversa.mensagens = mensagens + [
                    {"role": "assistant", "content": cerebro.para_historico(resposta.conteudo)}]
            conversa.custo_total += resposta.custo_usd
            yield _evento({"tipo": "fim", "texto": resposta.texto, "recusada": resposta.recusada,
                           "modelo": resposta.modelo, "custo": resposta.custo_usd,
                           "custo_total": conversa.custo_total})
        except (cofre.ChaveAusente, cofre.CofreIndisponivel, anthropic.APIError) as e:
            yield _evento({"tipo": "erro", "texto": erros.explicar(e)})
        finally:
            conversa.trava.release()

    return StreamingResponse(eventos(), media_type="text/event-stream",
                             headers={"Cache-Control": "no-store"})


@app.post("/api/nova")
def nova(x_token: str | None = Header(None)) -> dict:
    _checar(x_token)
    with conversa.trava:
        conversa.mensagens = []
        conversa.custo_total = 0.0
    return {"ok": True}


def _porta_livre() -> bool:
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
        return s.connect_ex((ENDERECO, PORTA)) != 0


def iniciar(abrir_navegador: bool = True) -> int:
    try:
        cofre.ler()
    except (cofre.ChaveAusente, cofre.CofreIndisponivel) as e:
        print(e)
        return 1
    if not _porta_livre():
        print(f"A porta {PORTA} já está em uso. A Lid já pode estar aberta em outra janela:")
        print("feche a outra janela preta e abra o iniciar.bat de novo.")
        return 1
    url = f"http://{ENDERECO}:{PORTA}/?t={TOKEN}"
    print("A Lid está no ar! O navegador vai abrir sozinho.")
    print(f"Se não abrir, copie este endereço no navegador: {url}")
    print("Para desligar a Lid, feche esta janela.")
    if abrir_navegador:
        threading.Timer(1.0, webbrowser.open, args=[url]).start()
    uvicorn.run(app, host=ENDERECO, port=PORTA, log_level="warning")
    return 0
