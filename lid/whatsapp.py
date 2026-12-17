"""WhatsApp da Lid pela API oficial da Meta (Cloud API), com o número de teste grátis.

Como funciona:
- A Meta entrega cada mensagem num endereço na internet (o "webhook").
- Um túnel (cloudflared) leva esse endereço até o seu PC, só para a porta 8766,
  que só entende /whatsapp. O chat da página continua só no próprio PC.
- Toda entrega vem assinada pela Meta com o segredo do app. Assinatura errada: ignorada.
- Só os números autorizados falam com a Lid. Os outros são ignorados e registrados.
- Mensagens velhas (o PC estava desligado e a Meta entregou depois) não viram ordem.
- Ações continuam passando pelo portão: o "sim" chega como botão no WhatsApp.
"""
import atexit
import hashlib
import hmac
import queue
import re
import secrets
import shutil
import subprocess
import sys
import threading
import time
import tomllib
from collections import deque
from pathlib import Path

import httpx
import uvicorn
from fastapi import FastAPI, HTTPException, Request
from fastapi.responses import PlainTextResponse

from lid import cofre, config, gate

PORTA = 8766
VERSAO_PADRAO = "v25.0"
CONTA_TOKEN = "whatsapp-token"
CONTA_SEGREDO = "whatsapp-segredo-do-app"
IDADE_MAXIMA = 10 * 60          # segundos: mensagem mais velha que isso não vira ordem
LIMITE_TEXTO = 3800             # o WhatsApp aceita até 4096 por mensagem; sobra folga
ESPERA_TUNEL = 40               # segundos esperando o cloudflared dar o endereço


class WhatsAppErro(Exception):
    pass


# ---------- configuração ----------

def ler_config() -> dict | None:
    """A seção [whatsapp] do config.toml, ou None se o WhatsApp não foi configurado."""
    caminho = config.arquivo()
    if not caminho.exists():
        return None
    try:
        dados = tomllib.loads(caminho.read_text(encoding="utf-8")).get("whatsapp")
    except tomllib.TOMLDecodeError as e:
        raise config.ConfigErrada(f"O arquivo {caminho} tem um erro ({e}).") from e
    if not dados:
        return None
    autorizados = dados.get("autorizados", [])
    if isinstance(autorizados, str):
        autorizados = [autorizados]
    return {"app_id": str(dados.get("app_id", "")), "waba_id": str(dados.get("waba_id", "")),
            "numero_id": str(dados.get("numero_id", "")), "versao": str(dados.get("versao", VERSAO_PADRAO)),
            "autorizados": [_so_digitos(n) for n in autorizados if _so_digitos(n)]}


def salvar_config(app_id: str, waba_id: str, numero_id: str, autorizados: list[str]) -> None:
    caminho = config.arquivo()
    config.ler()                                   # cria o arquivo padrão se ainda não existe
    texto = caminho.read_text(encoding="utf-8")
    texto = re.sub(r"\n*# ---------- WhatsApp ----------.*\Z", "", texto, flags=re.S).rstrip() + "\n"
    lista = ", ".join(f"'{_so_digitos(n)}'" for n in autorizados)
    texto += f"""
# ---------- WhatsApp ----------
# Criado por: uv run python -m lid whatsapp. Os segredos (token e segredo do app) ficam no cofre.
[whatsapp]
app_id = '{app_id}'
waba_id = '{waba_id}'
numero_id = '{numero_id}'
# Só estes números falam com a Lid (com 55 e DDD, só números).
autorizados = [{lista}]
versao = '{VERSAO_PADRAO}'
"""
    caminho.write_text(texto, encoding="utf-8")


def apagar_config() -> None:
    caminho = config.arquivo()
    if caminho.exists():
        texto = caminho.read_text(encoding="utf-8")
        texto = re.sub(r"\n*# ---------- WhatsApp ----------.*\Z", "", texto, flags=re.S).rstrip() + "\n"
        caminho.write_text(texto, encoding="utf-8")


# ---------- números ----------

def _so_digitos(numero: str) -> str:
    return re.sub(r"\D", "", str(numero))


def _variantes(numero: str) -> set[str]:
    """No Brasil, o WhatsApp às vezes identifica o celular sem o 9 da frente. Aceita os dois jeitos."""
    n = _so_digitos(numero)
    jeitos = {n}
    if n.startswith("55") and len(n) == 13 and n[4] == "9":
        jeitos.add(n[:4] + n[5:])
    if n.startswith("55") and len(n) == 12:
        jeitos.add(n[:4] + "9" + n[4:])
    return jeitos


def autorizado(numero: str, autorizados: list[str]) -> bool:
    return any(_variantes(numero) & _variantes(a) for a in autorizados)


# ---------- o que a Meta manda ----------

def assinatura_valida(corpo: bytes, cabecalho: str | None, segredo: str) -> bool:
    if not cabecalho or not cabecalho.startswith("sha256=") or not segredo:
        return False
    esperado = hmac.new(segredo.encode(), corpo, hashlib.sha256).hexdigest()
    return hmac.compare_digest(esperado, cabecalho.removeprefix("sha256="))


def extrair(payload: dict) -> list[dict]:
    """Tira as mensagens recebidas do pacote da Meta (ignora avisos de entregue/lido)."""
    mensagens = []
    for entrada in payload.get("entry", []) or []:
        for mudanca in entrada.get("changes", []) or []:
            valor = mudanca.get("value", {}) or {}
            for m in valor.get("messages", []) or []:
                tipo = m.get("type", "")
                texto, botao = "", ""
                if tipo == "text":
                    texto = (m.get("text") or {}).get("body", "")
                elif tipo == "interactive":
                    resposta = (m.get("interactive") or {}).get("button_reply") or {}
                    botao, texto = resposta.get("id", ""), resposta.get("title", "")
                elif tipo == "button":
                    botao = (m.get("button") or {}).get("payload", "")
                    texto = (m.get("button") or {}).get("text", "")
                try:
                    quando = int(m.get("timestamp", 0))
                except (TypeError, ValueError):
                    quando = 0
                mensagens.append({"id": m.get("id", ""), "de": _so_digitos(m.get("from", "")), "tipo": tipo,
                                  "texto": texto or "", "botao": botao or "", "quando": quando})
    return mensagens


# ---------- falar com a API da Meta ----------

def para_whatsapp(texto: str) -> str:
    """Markdown da Lid → formatação do WhatsApp."""
    texto = re.sub(r"\*\*(.+?)\*\*", r"*\1*", texto)
    texto = re.sub(r"^#{1,6}\s*(.+)$", r"*\1*", texto, flags=re.M)
    texto = re.sub(r"```\w*\n?", "```", texto)
    return texto.strip()


def _pedacos(texto: str, limite: int = LIMITE_TEXTO) -> list[str]:
    pedacos = []
    while len(texto) > limite:
        corte = texto.rfind("\n", 0, limite)
        corte = corte if corte > limite // 2 else limite
        pedacos.append(texto[:corte].rstrip())
        texto = texto[corte:].lstrip()
    if texto:
        pedacos.append(texto)
    return pedacos


class Api:
    def __init__(self, token: str, numero_id: str, versao: str = VERSAO_PADRAO,
                 http: httpx.Client | None = None) -> None:
        self.token = token
        self.numero_id = numero_id
        self.base = f"https://graph.facebook.com/{versao}"
        self.http = http or httpx.Client(timeout=30)

    def _post(self, caminho: str, json: dict | None = None, params: dict | None = None,
              autenticar: bool = True) -> dict:
        cabecalhos = {"Authorization": f"Bearer {self.token}"} if autenticar else {}
        r = self.http.post(f"{self.base}/{caminho}", json=json, params=params, headers=cabecalhos)
        return self._ler(r)

    def _ler(self, r: httpx.Response) -> dict:
        try:
            dados = r.json()
        except ValueError:
            dados = {}
        if r.status_code >= 400:
            erro = dados.get("error", {}) if isinstance(dados, dict) else {}
            raise WhatsAppErro(explicar_erro(r.status_code, erro))
        return dados

    def ver_numero(self) -> dict:
        r = self.http.get(f"{self.base}/{self.numero_id}",
                          params={"fields": "display_phone_number,verified_name"},
                          headers={"Authorization": f"Bearer {self.token}"})
        return self._ler(r)

    def enviar_texto(self, para: str, texto: str) -> None:
        for pedaco in _pedacos(para_whatsapp(texto)):
            self._post(f"{self.numero_id}/messages", json={
                "messaging_product": "whatsapp", "to": para, "type": "text",
                "text": {"body": pedaco, "preview_url": False}})

    def enviar_botoes(self, para: str, texto: str, botoes: list[tuple[str, str]]) -> None:
        self._post(f"{self.numero_id}/messages", json={
            "messaging_product": "whatsapp", "to": para, "type": "interactive",
            "interactive": {"type": "button", "body": {"text": para_whatsapp(texto)[:1000]},
                            "action": {"buttons": [{"type": "reply", "reply": {"id": i, "title": t[:20]}}
                                                   for i, t in botoes[:3]]}}})

    def enviar_modelo_teste(self, para: str) -> None:
        """O modelo 'hello_world' que vem pronto no app: serve para testar antes da 1ª conversa."""
        self._post(f"{self.numero_id}/messages", json={
            "messaging_product": "whatsapp", "to": para, "type": "template",
            "template": {"name": "hello_world", "language": {"code": "en_US"}}})

    def inscrever(self, app_id: str, segredo: str, waba_id: str, endereco: str, verificacao: str) -> None:
        """Diz à Meta para onde mandar as mensagens (muda a cada vez que o túnel abre).
        Primeiro pelo app; se a Meta recusar, pelo endereço próprio da conta do WhatsApp."""
        try:
            self._post(f"{app_id}/subscriptions", params={
                "object": "whatsapp_business_account", "callback_url": endereco, "verify_token": verificacao,
                "fields": "messages", "include_values": "true", "access_token": f"{app_id}|{segredo}"},
                autenticar=False)
        except WhatsAppErro:
            if not waba_id:
                raise
            self._post(f"{waba_id}/subscribed_apps",
                       json={"override_callback_uri": endereco, "verify_token": verificacao})
            return
        if waba_id:
            self._post(f"{waba_id}/subscribed_apps")


def explicar_erro(status: int, erro: dict) -> str:
    codigo = erro.get("code")
    mensagem = erro.get("message", "")
    if codigo == 190 or status == 401:
        return ("O token do WhatsApp venceu ou está errado. Crie um token permanente (usuário do sistema) "
                "e rode: uv run python -m lid whatsapp")
    if codigo == 131030:
        return ("Esse número não está na lista de destinatários do número de teste. "
                "No painel da Meta, em WhatsApp → Configuração da API, adicione e verifique o número.")
    if codigo in (131047, 131026):
        return ("Passaram mais de 24 horas desde a sua última mensagem para a Lid, ou o número não "
                "recebe mensagens. Mande um 'oi' para ela no WhatsApp e tente de novo.")
    if codigo == 100:
        return f"A Meta não entendeu um dos números de identificação (app, conta ou telefone): {mensagem}"
    if codigo in (4, 80007, 130429):
        return "A Meta pediu para ir mais devagar (limite de mensagens). Tente daqui a pouco."
    return f"A Meta recusou o pedido (erro {codigo or status}): {mensagem}"


# ---------- o canal: recebe, pergunta e responde ----------

def _normal(texto: str) -> str:
    import unicodedata
    texto = unicodedata.normalize("NFKD", texto.strip().lower())
    return "".join(c for c in texto if not unicodedata.combining(c)).strip(" .!?")


SIM = {"sim", "s", "pode", "ok", "isso", "confirmo", "pode sim"}
NAO = {"nao", "n", "não", "cancela", "cancelar", "nao pode"}


class Canal:
    def __init__(self, api: Api, autorizados: list[str], conversa=None, relogio=time.time) -> None:
        from lid import servidor
        self.api = api
        self.autorizados = autorizados
        self.conversa = conversa or servidor.Conversa()
        self.relogio = relogio
        self.vistas: deque[str] = deque(maxlen=500)
        self.entrada: queue.Queue = queue.Queue()
        self.ocupada = threading.Event()
        self._linha: threading.Thread | None = None

    # chamado pelo webhook: precisa ser rápido (a Meta espera resposta em segundos)
    def receber(self, m: dict) -> None:
        if not autorizado(m["de"], self.autorizados):
            gate.registrar({"ferramenta": "whatsapp", "risco": "-", "acao": f"Mensagem de {m['de']}",
                            "resultado": "ignorada: número não autorizado"})
            return
        if m["id"] in self.vistas:
            return                                   # a Meta às vezes entrega duas vezes
        self.vistas.append(m["id"])
        if m["quando"] and self.relogio() - m["quando"] > IDADE_MAXIMA:
            gate.registrar({"ferramenta": "whatsapp", "risco": "-", "acao": "Mensagem atrasada",
                            "resultado": "ignorada: chegou muito depois de enviada"})
            self._enviar(m["de"], "Recebi uma mensagem sua que chegou muito atrasada (eu devia estar "
                                  "desligada). Por segurança, não fiz nada. Se ainda quiser, manda de novo 😊")
            return
        texto = _normal(m["texto"])
        if m["botao"] or (self.conversa.pendentes and texto in SIM | NAO | {"sempre"}):
            self._responder_pergunta(m)
            return
        if texto in ("parar", "para", "pare", "stop"):
            gate.PARADO.set()
            self._enviar(m["de"], "Parei ✋")
            return
        if texto in ("nova conversa", "/nova"):
            gate.PARADO.set()
            self.entrada.put(("nova", m["de"], ""))
            return
        if m["tipo"] not in ("text", "interactive", "button"):
            self._enviar(m["de"], "Por enquanto eu só leio mensagens de texto por aqui 😊")
            return
        if not m["texto"].strip():
            return
        if self.ocupada.is_set():
            self._enviar(m["de"], "Ainda estou terminando a anterior. Já já respondo esta 😊")
        self.entrada.put(("texto", m["de"], m["texto"].strip()))
        self._garantir_linha()

    def _responder_pergunta(self, m: dict) -> None:
        if m["botao"]:
            pid, _, resposta = m["botao"].partition(":")
        elif len(self.conversa.pendentes) == 1:
            pid = next(iter(self.conversa.pendentes))
            texto = _normal(m["texto"])
            resposta = "sim" if texto in SIM else "sempre" if texto == "sempre" else "nao"
        else:
            return
        pendente = self.conversa.pendentes.get(pid)
        if pendente is None:
            self._enviar(m["de"], "Essa pergunta já foi respondida ou expirou.")
            return
        pendente[1] = resposta if resposta in ("sim", "sempre", "nao") else "nao"
        pendente[0].set()

    def _garantir_linha(self) -> None:
        if self._linha is None or not self._linha.is_alive():
            self._linha = threading.Thread(target=self._trabalhar, daemon=True)
            self._linha.start()

    def _enviar(self, para: str, texto: str) -> None:
        try:
            self.api.enviar_texto(para, texto)
        except (WhatsAppErro, httpx.HTTPError) as e:
            gate.registrar({"ferramenta": "whatsapp", "risco": "-", "acao": "Enviar resposta",
                            "resultado": f"falhou: {e}"})

    def _trabalhar(self) -> None:
        while True:
            try:
                tipo, de, texto = self.entrada.get(timeout=60)
            except queue.Empty:
                return
            if tipo == "nova":
                with self.conversa.trava:
                    self.conversa.zerar()
                self._enviar(de, "Pronto, comecei uma conversa nova 🌱")
                continue
            self.ocupada.set()
            try:
                self.processar(de, texto)
            finally:
                self.ocupada.clear()

    def processar(self, de: str, texto: str) -> None:
        """Roda uma mensagem pelo mesmo motor da página e devolve tudo pelo WhatsApp."""
        from lid import servidor
        if not self.conversa.trava.acquire(timeout=600):
            self._enviar(de, "A Lid ficou ocupada com outra coisa por muito tempo. Tenta de novo?")
            return
        gate.PARADO.clear()
        fila: queue.Queue = queue.Queue()
        threading.Thread(target=servidor._trabalhar, args=(texto, fila, self.conversa, "whatsapp"),
                         daemon=True).start()
        parcial, acoes = "", []
        while (ev := fila.get()) is not None:
            tipo = ev["tipo"]
            if tipo == "texto":
                parcial += ev["texto"]
            elif tipo == "acao":
                acoes.append(ev["texto"])
            elif tipo == "confirmar":
                if parcial.strip():
                    self._enviar(de, parcial)
                    parcial = ""
                botoes = [(f"{ev['id']}:sim", "Sim"), (f"{ev['id']}:nao", "Não")]
                if ev.get("sempre"):
                    botoes.insert(1, (f"{ev['id']}:sempre", "Sim, sempre"))
                cor = "🔴" if ev["risco"] == "R" else "🟡"
                pergunta = f"{cor} Posso fazer isto?\n\n{ev['texto']}"
                if len(pergunta) > 900:              # os botões só levam 1000 letras: o texto vai antes, inteiro
                    self._enviar(de, pergunta)
                    pergunta = f"{cor} Posso fazer o que está na mensagem acima?"
                try:
                    self.api.enviar_botoes(de, pergunta, botoes)
                except (WhatsAppErro, httpx.HTTPError) as e:
                    gate.registrar({"ferramenta": "whatsapp", "risco": "-", "acao": "Enviar pergunta",
                                    "resultado": f"falhou: {e}"})
                    self._responder_pergunta({"botao": f"{ev['id']}:nao", "texto": "", "de": de})
            elif tipo == "fim":
                final = (parcial or ev.get("texto") or "").strip()
                if ev.get("parada"):
                    final = (final + "\n\n✋ Parei aqui.").strip()
                feitas = [a for a in acoes if not a.startswith(("👀", "🔎"))][-5:]
                if feitas:
                    final = "\n".join(feitas) + ("\n\n" + final if final else "")
                if final:
                    self._enviar(de, final + f"\n\n_US$ {ev['custo']:.4f}_")
            elif tipo == "erro":
                self._enviar(de, "⚠️ " + ev["texto"])


def avisar_pedro(texto: str) -> None:
    """Lembretes: manda para o primeiro número autorizado. A Meta só entrega se o Pedro falou com a
    Lid nas últimas 24 horas (fora disso, precisaria de um modelo de mensagem aprovado)."""
    canal = ESTADO.canal
    if canal is None or not canal.autorizados:
        return
    canal.api.enviar_texto(canal.autorizados[0], texto)


# ---------- o endereço que a Meta chama ----------

class _Estado:
    canal: Canal | None = None
    segredo: str = ""
    verificacao: str = secrets.token_urlsafe(24)


ESTADO = _Estado()
app = FastAPI(docs_url=None, redoc_url=None, openapi_url=None)


@app.get("/whatsapp")
def verificar(request: Request) -> PlainTextResponse:
    p = request.query_params
    if p.get("hub.mode") == "subscribe" and secrets.compare_digest(p.get("hub.verify_token", ""),
                                                                   ESTADO.verificacao):
        return PlainTextResponse(p.get("hub.challenge", ""))
    raise HTTPException(403, "não")


@app.post("/whatsapp")
async def chegou(request: Request) -> dict:
    corpo = await request.body()
    if not assinatura_valida(corpo, request.headers.get("x-hub-signature-256"), ESTADO.segredo):
        gate.registrar({"ferramenta": "whatsapp", "risco": "-", "acao": "Entrega no endereço do WhatsApp",
                        "resultado": "recusada: assinatura inválida"})
        raise HTTPException(403, "assinatura inválida")
    try:
        import json
        payload = json.loads(corpo)
    except ValueError:
        return {"ok": True}
    if ESTADO.canal:
        for m in extrair(payload):
            ESTADO.canal.receber(m)
    return {"ok": True}


# ---------- túnel ----------

def achar_cloudflared() -> str | None:
    caminho = shutil.which("cloudflared")
    if caminho:
        return caminho
    for pasta in (r"C:\Program Files (x86)\cloudflared", r"C:\Program Files\cloudflared"):
        candidato = Path(pasta) / "cloudflared.exe"
        if candidato.exists():
            return str(candidato)
    return None


def abrir_tunel(porta: int = PORTA) -> tuple[subprocess.Popen, str]:
    exe = achar_cloudflared()
    if not exe:
        raise WhatsAppErro("Não achei o cloudflared. Instale com: winget install Cloudflare.cloudflared "
                           "(depois feche e abra a janela preta).")
    processo = subprocess.Popen([exe, "tunnel", "--no-autoupdate", "--url", f"http://127.0.0.1:{porta}"],
                                stdout=subprocess.DEVNULL, stderr=subprocess.PIPE, text=True,
                                encoding="utf-8", errors="replace")
    atexit.register(processo.terminate)
    achado: queue.Queue = queue.Queue()

    def ler():
        for linha in processo.stderr:           # o cloudflared escreve o endereço no stderr
            m = re.search(r"https://[a-z0-9-]+\.trycloudflare\.com", linha)
            if m:
                achado.put(m.group(0))
    threading.Thread(target=ler, daemon=True).start()
    try:
        return processo, achado.get(timeout=ESPERA_TUNEL)
    except queue.Empty:
        processo.terminate()
        raise WhatsAppErro("O túnel não abriu a tempo. Confira a internet e abra a Lid de novo.") from None


def _servidor_local() -> None:
    servidor = uvicorn.Server(uvicorn.Config(app, host="127.0.0.1", port=PORTA, log_level="warning"))
    threading.Thread(target=servidor.run, daemon=True).start()
    for _ in range(50):
        if servidor.started:
            return
        time.sleep(0.1)


def ligar_se_configurado() -> bool:
    """Chamado ao abrir a Lid. Se o WhatsApp não foi configurado, não faz nada."""
    try:
        ajustes = ler_config()
    except config.ConfigErrada as e:
        print(f"WhatsApp: {e}")
        return False
    if not ajustes:
        return False
    print("Ligando o WhatsApp… (leva uns segundos)")
    try:
        token = cofre.ler_segredo(CONTA_TOKEN)
        segredo = cofre.ler_segredo(CONTA_SEGREDO)
    except cofre.CofreIndisponivel as e:
        print(f"WhatsApp desligado: {e}")
        return False
    if not token or not segredo or not ajustes["autorizados"]:
        print("WhatsApp desligado: falta configurar. Rode: uv run python -m lid whatsapp")
        return False
    api = Api(token, ajustes["numero_id"], ajustes["versao"])
    ESTADO.segredo = segredo
    ESTADO.canal = Canal(api, ajustes["autorizados"])
    try:
        _servidor_local()
        _, url = abrir_tunel()
        time.sleep(3)                            # dá tempo do endereço novo existir na internet
        for tentativa in range(3):
            try:
                api.inscrever(ajustes["app_id"], segredo, ajustes["waba_id"], url + "/whatsapp",
                              ESTADO.verificacao)
                break
            except (WhatsAppErro, httpx.HTTPError):
                if tentativa == 2:
                    raise
                time.sleep(5)
    except (WhatsAppErro, httpx.HTTPError, OSError) as e:
        print(f"WhatsApp desligado: {e}")
        gate.registrar({"ferramenta": "whatsapp", "risco": "-", "acao": "Ligar o WhatsApp", "resultado": str(e)})
        return False
    print("WhatsApp ligado! Mande uma mensagem para o número de teste da Lid. 💬")
    gate.registrar({"ferramenta": "whatsapp", "risco": "-", "acao": "Ligar o WhatsApp", "resultado": "ok"})
    return True


# ---------- configuração pelo terminal ----------

def configurar() -> int:
    import getpass
    print("Vamos ligar a Lid ao WhatsApp. Os números ficam no painel da Meta, em WhatsApp → Configuração da API.")
    print("(Os dois segredos não aparecem na tela enquanto você cola. É normal.)\n")
    app_id = _so_digitos(input("Identificação do app (App ID): "))
    waba_id = _so_digitos(input("Identificação da conta do WhatsApp Business (WABA ID): "))
    numero_id = _so_digitos(input("Identificação do número de telefone (Phone number ID): "))
    meu = _so_digitos(input("Seu WhatsApp, com 55 e DDD (ex.: 5511912345678): "))
    token = getpass.getpass("Token permanente (do usuário do sistema): ").strip()
    segredo = getpass.getpass("Chave secreta do app (App secret): ").strip()
    if not all((app_id, waba_id, numero_id, meu, token, segredo)):
        print("Faltou algum campo. Nada foi guardado.")
        return 1
    if not meu.startswith("55") or len(meu) not in (12, 13):
        print("Esse número não parece um celular do Brasil com 55 e DDD. Nada foi guardado.")
        return 1
    api = Api(token, numero_id)
    try:
        info = api.ver_numero()
    except (WhatsAppErro, httpx.HTTPError) as e:
        print(f"Não consegui conferir na Meta: {e}\nNada foi guardado.")
        return 1
    cofre.guardar_segredo(CONTA_TOKEN, token)
    cofre.guardar_segredo(CONTA_SEGREDO, segredo)
    salvar_config(app_id, waba_id, numero_id, [meu])
    print(f"\nTudo guardado! Número da Lid: {info.get('display_phone_number', '?')}")
    try:
        api.enviar_modelo_teste(meu)
        print("Mandei um 'Hello World' de teste para o seu WhatsApp. Chegou?")
    except (WhatsAppErro, httpx.HTTPError) as e:
        print(f"O teste de envio não foi: {e}")
    print("Agora feche esta janela e abra o iniciar.bat: o WhatsApp liga junto com a Lid.")
    return 0


def desligar() -> int:
    apagou = cofre.apagar_segredo(CONTA_TOKEN) | cofre.apagar_segredo(CONTA_SEGREDO)
    apagar_config()
    print("WhatsApp desligado: segredos tirados do cofre e configuração apagada." if apagou
          else "Configuração do WhatsApp apagada (não havia segredos no cofre).")
    print("Para cortar de vez, apague também o token no painel da Meta (Usuários do sistema).")
    return 0


if __name__ == "__main__":                       # pragma: no cover
    sys.exit(configurar())
