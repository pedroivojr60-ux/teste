"""Chat da Lid no navegador.

Só atende o próprio computador (127.0.0.1) e só responde a quem tem o token criado
a cada vez que o servidor abre. O token vai no endereço que o iniciar.bat abre.
"""
import json
import os
import queue
import re
import secrets
import socket
import sys
import threading
import time
import webbrowser
from pathlib import Path

import anthropic
import uvicorn
from fastapi import FastAPI, Header, HTTPException
from fastapi.responses import FileResponse, JSONResponse, StreamingResponse
from pydantic import BaseModel

from lid import (acoes, cerebro, cofre, config, controle, erros, ferramentas, gate, lembretes, maos, memoria,
                 persona, senha)

ENDERECO = "127.0.0.1"
PORTA = 8765
PAGINA = Path(__file__).parent / "web" / "index.html"

# convite: vai no endereço que o iniciar.bat abre e só serve para chegar na tela da senha
TOKEN = secrets.token_urlsafe(24)
# quem acertou a senha ganha uma sessão (vale até fechar a Lid)
SESSOES: set[str] = set()
FALHAS = {"seguidas": 0, "total": 0, "espera_ate": 0.0}
app = FastAPI(docs_url=None, redoc_url=None, openapi_url=None)
# a Lid faz uma coisa de cada vez, venha o pedido da página ou do WhatsApp
TRAVA_GERAL = threading.Lock()


class Conversa:
    def __init__(self) -> None:
        self.mensagens: list[dict] = []
        self.custo_total = 0.0
        self.trava = TRAVA_GERAL
        # identifica esta conversa no registro, para a busca não devolver o que já está na tela
        self.sessao = secrets.token_hex(8)
        # ações amarelas que o Pedro liberou com "Sim, sempre" (valem até fechar a Lid)
        self.sempre: set[str] = set()
        # perguntas de confirmação esperando um clique: id -> [evento, resposta]
        self.pendentes: dict[str, list] = {}

    def zerar(self) -> None:
        self.mensagens = []
        self.custo_total = 0.0
        self.sessao = secrets.token_hex(8)


conversa = Conversa()


class Pedido(BaseModel):
    texto: str


class Esquecer(BaseModel):
    chave: str


class Periodo(BaseModel):
    de: str
    ate: str


class Resposta(BaseModel):
    id: str
    resposta: str


class Simulacao(BaseModel):
    ligada: bool


class Perguntar(BaseModel):
    modo: str


class Restaurar(BaseModel):
    id: str


ESPERA_CONFIRMACAO = 300   # segundos; sem clique, conta como "não"


def _checar(token: str | None) -> None:
    if not token or not any(secrets.compare_digest(token, s) for s in SESSOES):
        raise HTTPException(401, "Digite a senha da Lid de novo (a sessão acabou ou a Lid foi reaberta).")


def _checar_convite(convite: str | None) -> None:
    if not secrets.compare_digest(convite or "", TOKEN):
        raise HTTPException(401, "Abra a Lid pelo iniciar.bat: é ele que cria o endereço certo.")


class Entrar(BaseModel):
    senha: str
    criar: bool = False


@app.get("/api/senha")
def estado_senha(x_convite: str | None = Header(None)) -> dict:
    _checar_convite(x_convite)
    return {"existe": senha.existe()}


@app.post("/api/entrar")
def entrar(pedido: Entrar, x_convite: str | None = Header(None)) -> dict:
    _checar_convite(x_convite)
    agora = time.monotonic()
    if FALHAS["total"] >= 20:
        raise HTTPException(429, "Senha errada vezes demais. Feche a janela preta e abra o iniciar.bat de novo.")
    if agora < FALHAS["espera_ate"]:
        raise HTTPException(429, f"Muitas tentativas. Espere {int(FALHAS['espera_ate'] - agora) + 1} segundos.")
    if pedido.criar:
        try:
            senha.criar(pedido.senha)
        except ValueError as e:
            raise HTTPException(400, str(e)) from None
        gate.registrar({"ferramenta": "-", "risco": "-", "acao": "Senha da Lid criada", "resultado": "ok"})
    elif not senha.confere(pedido.senha):
        FALHAS["seguidas"] += 1
        FALHAS["total"] += 1
        if FALHAS["seguidas"] >= 5:
            FALHAS["espera_ate"] = agora + 30
            FALHAS["seguidas"] = 0
        gate.registrar({"ferramenta": "-", "risco": "-", "acao": "Tentativa de entrar", "resultado": "senha errada"})
        raise HTTPException(401, "Senha errada.")
    FALHAS["seguidas"] = 0
    sessao = secrets.token_urlsafe(24)
    SESSOES.add(sessao)
    return {"sessao": sessao}


def _evento(dados: dict) -> str:
    return f"data: {json.dumps(dados, ensure_ascii=False)}\n\n"


@app.get("/")
def pagina() -> FileResponse:
    return FileResponse(PAGINA, headers={"Cache-Control": "no-store"})


AVISO_WHATSAPP = ("(Sistema: esta mensagem veio pelo WhatsApp do Pedro. Responda curto, sem títulos, "
                  "tabelas nem blocos de código; no WhatsApp o negrito é *assim*. Os cartões de "
                  "confirmação chegam para ele como botões no WhatsApp.)")


def _trabalhar(texto: str, fila: queue.Queue, conversa: Conversa | None = None, canal: str = "pagina") -> None:
    """Roda numa linha de execução separada, para a página poder confirmar e parar no meio.
    Quem chama já pegou conversa.trava; ela é solta no fim."""
    conversa = conversa or globals()["conversa"]

    def confirmar(acao: str, risco: gate.Risco) -> str:
        pid = secrets.token_hex(6)
        pronto = threading.Event()
        conversa.pendentes[pid] = [pronto, "nao"]
        fila.put({"tipo": "confirmar", "id": pid, "texto": acao, "risco": risco.value,
                  "sempre": risco is gate.Risco.AMARELO})
        limite = time.monotonic() + ESPERA_CONFIRMACAO
        while not pronto.wait(0.2):
            if gate.PARADO.is_set() or time.monotonic() > limite:
                break
        resposta = conversa.pendentes.pop(pid)[1]
        fila.put({"tipo": "confirmado", "id": pid})
        return resposta if pronto.is_set() and not gate.PARADO.is_set() else "nao"

    try:
        ajustes = config.ler()
        if gate.gasto_hoje() >= ajustes["limite_diario_usd"]:
            fila.put({"tipo": "erro", "texto": (
                f"Chegamos no teto de gasto de hoje (US$ {ajustes['limite_diario_usd']:.2f}). "
                f"A Lid volta amanhã. Para mudar o teto, edite {config.arquivo()}.")})
            return

        def executar(nome: str, entrada: dict) -> tuple[str, str]:
            return ferramentas.executar(nome, entrada, confirmar, conversa.sempre,
                                        ajustes["limite_diario_usd"])

        antes = gate.gasto_hoje()
        controle.AVISAR = lambda frase: fila.put({"tipo": "acao", "texto": frase})
        # as lembranças vão junto da mensagem, como dado, sem mexer no prompt de sistema
        blocos = [{"type": "text", "text": memoria.contexto(texto, conversa.sessao)}]
        if canal == "whatsapp":
            blocos.append({"type": "text", "text": AVISO_WHATSAPP})
        pergunta = {"role": "user", "content": blocos + [{"type": "text", "text": texto}]}
        mensagens = conversa.mensagens + [pergunta]
        resposta = None
        for item in cerebro.pensar_aos_poucos(mensagens, persona.SISTEMA, esforco="medium",
                                              ferramentas=ferramentas.FERRAMENTAS + cerebro.WEB,
                                              executar=executar, parar=gate.PARADO.is_set):
            if isinstance(item, str):
                fila.put({"tipo": "texto", "texto": item})
            elif isinstance(item, cerebro.Acao):
                fila.put({"tipo": "acao", "texto": item.texto})
            else:
                resposta = item
        gate.somar_gasto(resposta.custo_usd)
        # o modo controle total soma o gasto dele direto no dia: entra no custo desta resposta também
        resposta.custo_usd = max(resposta.custo_usd, gate.gasto_hoje() - antes)
        conversa.custo_total += resposta.custo_usd
        # uma resposta recusada ou parada não entra no histórico, nem a pergunta que a causou
        if not (resposta.recusada or resposta.parada):
            conversa.mensagens = mensagens + resposta.novas
            memoria.registrar(conversa.sessao, "voce", texto)
            if resposta.texto:
                memoria.registrar(conversa.sessao, "assistente", resposta.texto)
        if resposta.parada:
            gate.registrar({"ferramenta": "-", "risco": "-", "acao": "Pedro apertou Parar", "resultado": "parado"})
        fila.put({"tipo": "fim", "texto": resposta.texto, "recusada": resposta.recusada,
                  "parada": resposta.parada, "modelo": resposta.modelo, "custo": resposta.custo_usd,
                  "custo_total": conversa.custo_total})
    except (cofre.ChaveAusente, cofre.CofreIndisponivel, anthropic.APIError) as e:
        fila.put({"tipo": "erro", "texto": erros.explicar(e)})
    except config.ConfigErrada as e:
        fila.put({"tipo": "erro", "texto": str(e)})
    except ValueError:
        # o SDK não conseguiu ler o pedido de ferramenta que o modelo mandou
        fila.put({"tipo": "erro", "texto": "A resposta veio embaralhada. Pode mandar de novo?"})
    except Exception as e:                       # nada de travar a Lid por um erro inesperado
        fila.put({"tipo": "erro", "texto": f"Deu um erro inesperado ({type(e).__name__}). Pode tentar de novo?"})
    finally:
        fila.put(None)
        conversa.trava.release()


@app.post("/api/mensagem")
def mensagem(pedido: Pedido, x_token: str | None = Header(None)) -> StreamingResponse:
    _checar(x_token)
    texto = pedido.texto.strip()
    if not texto:
        raise HTTPException(400, "Mensagem vazia.")
    if not conversa.trava.acquire(blocking=False):
        raise HTTPException(409, "A Lid ainda está respondendo a mensagem anterior.")
    gate.PARADO.clear()
    fila: queue.Queue = queue.Queue()
    threading.Thread(target=_trabalhar, args=(texto, fila), daemon=True).start()

    def eventos():
        terminou = False
        try:
            while (item := fila.get()) is not None:
                yield _evento(item)
            terminou = True
        finally:
            if not terminou:            # a página fechou no meio: para tudo
                gate.PARADO.set()

    return StreamingResponse(eventos(), media_type="text/event-stream",
                             headers={"Cache-Control": "no-store"})


@app.post("/api/confirmar")
def confirmar(pedido: Resposta, x_token: str | None = Header(None)) -> dict:
    _checar(x_token)
    pendente = conversa.pendentes.get(pedido.id)
    if pendente is None:
        raise HTTPException(404, "Essa pergunta já foi respondida ou expirou.")
    pendente[1] = pedido.resposta if pedido.resposta in ("sim", "sempre", "nao") else "nao"
    pendente[0].set()
    return {"ok": True}


@app.post("/api/parar")
def parar(x_token: str | None = Header(None)) -> dict:
    _checar(x_token)
    gate.PARADO.set()
    return {"ok": True}


@app.get("/api/registro")
def registro(dia: str = "", x_token: str | None = Header(None)) -> dict:
    _checar(x_token)
    if dia and not re.fullmatch(r"\d{4}-\d{2}-\d{2}", dia):
        raise HTTPException(400, "Data inválida.")
    return {"eventos": gate.ler_registro(dia or None), "arquivo": str(memoria.PASTA_DADOS / "auditoria.jsonl"),
            "gasto_hoje": gate.gasto_hoje()}


@app.get("/api/simulacao")
def ver_simulacao(x_token: str | None = Header(None)) -> dict:
    _checar(x_token)
    return {"ligada": gate.simulacao()}


@app.post("/api/simulacao")
def mudar_simulacao(pedido: Simulacao, x_token: str | None = Header(None)) -> dict:
    _checar(x_token)
    gate.mudar_simulacao(pedido.ligada)
    return {"ligada": gate.simulacao()}


@app.get("/api/perguntar")
def ver_perguntar(x_token: str | None = Header(None)) -> dict:
    _checar(x_token)
    return {"modo": gate.modo_perguntar()}


@app.post("/api/perguntar")
def mudar_perguntar(pedido: Perguntar, x_token: str | None = Header(None)) -> dict:
    _checar(x_token)
    if pedido.modo not in gate.MODOS_DE_PERGUNTAR:
        raise HTTPException(400, "Modo inválido.")
    gate.mudar_modo_perguntar(pedido.modo)
    return {"modo": gate.modo_perguntar()}


@app.get("/api/quarentena")
def ver_quarentena(x_token: str | None = Header(None)) -> dict:
    _checar(x_token)
    return {"itens": acoes.listar_quarentena(), "pasta": str(memoria.PASTA_DADOS / "quarentena")}


@app.post("/api/quarentena/restaurar")
def restaurar(pedido: Restaurar, x_token: str | None = Header(None)) -> dict:
    """O Pedro clicou em Restaurar no painel (e confirmou na página): é ação dele, não da Lid."""
    _checar(x_token)
    try:
        texto = acoes.restaurar(pedido.id)
    except (acoes.AcaoInvalida, maos.ForaDaPasta, config.ConfigErrada, OSError) as e:
        gate.registrar({"ferramenta": "restaurar (painel)", "risco": "A", "acao": f"Restaurar {pedido.id}",
                        "resultado": str(e)})
        raise HTTPException(400, str(e)) from None
    gate.registrar({"ferramenta": "restaurar (painel)", "risco": "A", "acao": f"Restaurar {pedido.id}",
                    "resultado": "ok"})
    return {"texto": texto}


# ---------- lembretes e avisos ----------

@app.get("/api/avisos")
def avisos(depois: float = 0, x_token: str | None = Header(None)) -> dict:
    _checar(x_token)
    return {"avisos": [a for a in lembretes.PARA_A_PAGINA if a["quando"] > depois]}


# ---------- voz pelo VoiceStudio (programa de voz no próprio PC) ----------
VOICESTUDIO = "http://127.0.0.1:3900"


class Fala(BaseModel):
    texto: str
    voz: str = ""
    velocidade: float = 1.0


@app.get("/api/voz/estado")
def voz_estado(x_token: str | None = Header(None)) -> dict:
    _checar(x_token)
    import httpx
    try:
        r = httpx.get(f"{VOICESTUDIO}/.well-known/voicestudio-speech", timeout=1.5)
        return {"voicestudio": r.status_code == 200}
    except httpx.HTTPError:
        return {"voicestudio": False}


@app.post("/api/voz")
def voz(pedido: Fala, x_token: str | None = Header(None)):
    _checar(x_token)
    import httpx
    from fastapi.responses import Response
    texto = pedido.texto.strip()[:1500]
    if not texto:
        raise HTTPException(400, "Nada para falar.")
    try:
        r = httpx.post(f"{VOICESTUDIO}/v1/audio/speech", timeout=120, json={
            "model": "tts-1", "input": texto, "voice": pedido.voz.strip() or "alloy",
            "response_format": "mp3", "speed": min(max(pedido.velocidade, 0.5), 2.0)})
    except httpx.HTTPError:
        raise HTTPException(503, "O VoiceStudio não respondeu.") from None
    if r.status_code != 200:
        raise HTTPException(502, f"O VoiceStudio recusou ({r.status_code}).")
    return Response(r.content, media_type=r.headers.get("content-type", "audio/mpeg"))


@app.get("/api/config")
def ver_config(x_token: str | None = Header(None)) -> dict:
    _checar(x_token)
    try:
        ajustes = config.ler()
    except config.ConfigErrada as e:
        return {"erro": str(e), "arquivo": str(config.arquivo())}
    return {"pastas": [str(p) for p in ajustes["pastas"]], "limite_diario_usd": ajustes["limite_diario_usd"],
            "arquivo": str(config.arquivo())}


@app.post("/api/nova")
def nova(x_token: str | None = Header(None)) -> dict:
    _checar(x_token)
    gate.PARADO.set()                    # se ainda estiver respondendo, para antes de zerar
    with conversa.trava:
        conversa.zerar()
    return {"ok": True}


@app.get("/api/memoria")
def ver_memoria(x_token: str | None = Header(None)) -> dict:
    _checar(x_token)
    return {"fatos": [{**f, "quando": memoria.data_curta(f["atualizado_em"])} for f in memoria.fatos()],
            "arquivo": str(memoria.ARQUIVO)}


@app.post("/api/memoria/esquecer")
def esquecer_fato(pedido: Esquecer, x_token: str | None = Header(None)) -> dict:
    _checar(x_token)
    return {"texto": memoria.esquecer(pedido.chave)}


@app.post("/api/memoria/apagar-periodo")
def apagar_periodo(pedido: Periodo, x_token: str | None = Header(None)) -> dict:
    _checar(x_token)
    data = re.compile(r"\d{4}-\d{2}-\d{2}")
    if not (data.fullmatch(pedido.de) and data.fullmatch(pedido.ate)) or pedido.de > pedido.ate:
        raise HTTPException(400, "Escolha as duas datas, com a primeira antes da segunda.")
    apagadas = memoria.apagar_periodo(pedido.de, pedido.ate)
    return {"texto": f"{apagadas} mensagem(ns) apagada(s) do registro de conversas."}


@app.get("/api/memoria/exportar")
def exportar_memoria(x_token: str | None = Header(None)) -> JSONResponse:
    _checar(x_token)
    return JSONResponse(memoria.exportar(),
                        headers={"Content-Disposition": 'attachment; filename="memoria-da-lid.json"'})


def _porta_livre() -> bool:
    with socket.socket(socket.AF_INET, socket.SOCK_STREAM) as s:
        return s.connect_ex((ENDERECO, PORTA)) != 0


def _abrir_navegador(url: str) -> None:
    """No Windows, abre no Edge: é o navegador que entende fala e tem as vozes mais bonitas.
    Se não der, usa o navegador padrão."""
    if sys.platform == "win32":
        try:
            os.startfile("microsoft-edge:" + url)       # noqa: S606 - endereço local da própria Lid
            return
        except OSError:
            pass
    webbrowser.open(url)


def _arquivo_endereco():
    return memoria.PASTA_DADOS / "endereco.txt"


def _salvar_endereco(url: str) -> None:
    """Guarda o endereço da Lid aberta, para o atalho reabrir a página sem abrir outra Lid.
    Fica só na pasta dados (que nunca vai para o GitHub); entrar continua pedindo a senha."""
    arquivo = _arquivo_endereco()
    arquivo.parent.mkdir(parents=True, exist_ok=True)
    arquivo.write_text(url, encoding="utf-8")


def _endereco_salvo() -> str | None:
    try:
        url = _arquivo_endereco().read_text(encoding="utf-8").strip()
    except OSError:
        return None
    return url if url.startswith(f"http://{ENDERECO}:{PORTA}/") else None


def iniciar(abrir_navegador: bool = True) -> int:
    try:
        cofre.ler()
    except (cofre.ChaveAusente, cofre.CofreIndisponivel) as e:
        print(e)
        return 1
    if not _porta_livre():
        # a Lid já está aberta (ex.: apertou Ctrl+Alt+L de novo): só mostra a página dela
        url = _endereco_salvo()
        if url:
            print("A Lid já estava aberta: abrindo a página dela.")
            if abrir_navegador:
                _abrir_navegador(url)
            return 0
        print(f"A porta {PORTA} já está em uso por outro programa. Feche a outra janela preta")
        print("da Lid (se tiver) e abra o iniciar.bat de novo.")
        return 1
    url = f"http://{ENDERECO}:{PORTA}/?t={TOKEN}"
    _salvar_endereco(url)
    from lid import whatsapp
    threading.Thread(target=whatsapp.ligar_se_configurado, daemon=True).start()
    lembretes.SAIDAS[:] = [lembretes.janelinha_do_windows, whatsapp.avisar_pedro]
    lembretes.ligar_vigia()
    print("A Lid está no ar! O Microsoft Edge vai abrir sozinho.")
    print(f"Se não abrir, copie este endereço no Edge ou no Chrome: {url}")
    print("Para desligar a Lid, feche esta janela.")
    if abrir_navegador:
        threading.Timer(1.0, _abrir_navegador, args=[url]).start()
    uvicorn.run(app, host=ENDERECO, port=PORTA, log_level="warning")
    return 0
