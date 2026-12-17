"""Cérebro da Lid: uma interface única, pensar(), para poder trocar de provedor depois."""
from collections.abc import Callable, Iterator
from dataclasses import dataclass, field

import anthropic

from lid import cofre, gate

MODELO = "claude-sonnet-5-5"

# US$ por 1 milhão de tokens: (entrada, saída, leitura de cache). Escrita de cache custa
# 1,25x a entrada. Conferido em dez/2026; reconfira em
# https://platform.claude.com/docs/en/about-claude/pricing antes de confiar.
# claude-sonnet-5 está aqui porque é para onde a API manda o pedido se o Sonnet 5.5 recusar.
PRECOS = {
    "claude-sonnet-5-5": (2.00, 10.00, 0.10),
    "claude-sonnet-5": (2.00, 10.00, 0.20),
    "claude-haiku-5-5": (0.10, 0.50, 0.01),
}
ESCRITA_CACHE = 1.25
PRECO_PESQUISA = 10.00 / 1000        # US$ por pesquisa na web (ler páginas não é cobrado à parte)

# ferramentas que rodam nos servidores da Anthropic: a Lid pesquisa e lê páginas sozinha
WEB = [{"type": "web_search_20260318", "name": "web_search", "max_uses": 5},
       {"type": "web_fetch_20260318", "name": "web_fetch", "max_uses": 5}]

RECUSA = "Desculpa, não consigo ajudar com esse pedido."


@dataclass
class Resposta:
    texto: str
    modelo: str
    tokens_entrada: int
    tokens_saida: int
    custo_usd: float
    recusada: bool = False
    # blocos da resposta como a API devolveu, para guardar no histórico da conversa
    conteudo: list[dict] = field(default_factory=list)
    # mensagens que esta resposta acrescenta depois da pergunta (idas e vindas com ferramentas
    # e a resposta final), prontas para o histórico
    novas: list[dict] = field(default_factory=list)
    # a pessoa apertou Parar: a resposta fica pela metade e não entra no histórico
    parada: bool = False


@dataclass
class Acao:
    """Uma ferramenta que a Lid usou, para mostrar na tela."""
    texto: str


def custo(modelo: str, tokens_entrada: int, tokens_saida: int,
          cache_escrita: int = 0, cache_leitura: int = 0) -> float:
    entrada, saida, leitura = PRECOS.get(modelo, PRECOS[MODELO])
    return (tokens_entrada * entrada + cache_escrita * entrada * ESCRITA_CACHE
            + cache_leitura * leitura + tokens_saida * saida) / 1_000_000


def _custo_da_resposta(resposta) -> tuple[int, int, float]:
    """Soma todas as tentativas (a do modelo que recusou e a do reserva, se houve)."""
    tentativas = getattr(resposta.usage, "iterations", None) or [resposta.usage]
    entrada = saida = 0
    gasto = 0.0
    for t in tentativas:
        escrita = t.cache_creation_input_tokens or 0
        leitura = t.cache_read_input_tokens or 0
        entrada += t.input_tokens + escrita + leitura
        saida += t.output_tokens
        gasto += custo(getattr(t, "model", None) or resposta.model,
                       t.input_tokens, t.output_tokens, escrita, leitura)
    servidor = getattr(resposta.usage, "server_tool_use", None)
    pesquisas = getattr(servidor, "web_search_requests", 0) or 0
    return entrada, saida, gasto + pesquisas * PRECO_PESQUISA


def para_historico(blocos: list[dict]) -> list[dict]:
    """Prepara a resposta para voltar no próximo pedido.

    Os blocos vão de volta como vieram, inclusive os de pensamento. A exceção: se um
    modelo recusou no meio e o reserva continuou, o pensamento e as ferramentas de antes
    da marca 'fallback' não podem voltar. A marca em si fica onde estava.
    """
    marcas = [i for i, b in enumerate(blocos) if b["type"] == "fallback"]
    if not marcas:
        return blocos
    ultima = marcas[-1]
    proibidos = {"thinking", "redacted_thinking", "tool_use"}
    return [b for i, b in enumerate(blocos) if i >= ultima or b["type"] not in proibidos]


def _cliente() -> anthropic.Anthropic:
    return anthropic.Anthropic(api_key=cofre.ler(), max_retries=3)


def _parametros(mensagens: list[dict], sistema: str, esforco: str, ferramentas: list[dict] | None = None) -> dict:
    return dict(
        model=MODELO,
        max_tokens=16000,
        system=sistema or anthropic.omit,
        messages=mensagens,
        output_config={"effort": esforco},
        # guarda o começo da conversa em cache: as próximas mensagens saem mais baratas
        cache_control={"type": "ephemeral"},
        # se o modelo recusar por segurança, a API tenta de novo num modelo reserva
        betas=["server-side-fallback-2026-07-01"],
        fallbacks="default",
        tools=ferramentas or anthropic.omit,
    )


def _montar(resposta) -> Resposta:
    entrada, saida, gasto = _custo_da_resposta(resposta)
    blocos = [b.model_dump(mode="json", exclude_none=True) for b in resposta.content]
    if resposta.stop_reason == "refusal":
        return Resposta(RECUSA, resposta.model, entrada, saida, gasto, recusada=True, conteudo=blocos)
    texto = "".join(b.text for b in resposta.content if b.type == "text").strip()
    return Resposta(texto, resposta.model, entrada, saida, gasto, conteudo=blocos)


def pensar(mensagens: list[dict], sistema: str = "", esforco: str = "low",
           cliente: anthropic.Anthropic | None = None) -> Resposta:
    cliente = cliente or _cliente()
    return _montar(cliente.beta.messages.create(**_parametros(mensagens, sistema, esforco)))


Executor = Callable[[str, dict], tuple[str, str]]
MAX_RODADAS = 25          # idas e vindas com ferramentas numa resposta (tarefas grandes de uma vez)


def pensar_aos_poucos(mensagens: list[dict], sistema: str = "", esforco: str = "low",
                      ferramentas: list[dict] | None = None, executar: Executor | None = None,
                      cliente: anthropic.Anthropic | None = None,
                      parar: Callable[[], bool] | None = None) -> Iterator[str | Acao | Resposta]:
    """Igual a pensar(), mas entrega o texto em pedaços enquanto a resposta é escrita.

    Os itens são str (um pedaço de texto), Acao (uma ferramenta que foi usada) e, por
    último, a Resposta completa. executar(nome, entrada) roda a ferramenta e devolve
    (resultado para o modelo, frase para mostrar ao Pedro). Se parar() ficar verdadeiro,
    a Lid para no meio e devolve uma Resposta com parada=True.
    """
    parar = parar or (lambda: False)
    gate.LEU_A_INTERNET.clear()                        # cada resposta começa sem ter lido a internet
    cliente = cliente or _cliente()
    conversa = list(mensagens)
    novas: list[dict] = []
    entrada_total = saida_total = 0
    gasto_total = 0.0
    textos: list[str] = []
    for _ in range(MAX_RODADAS):
        interrompida = False
        with cliente.beta.messages.stream(**_parametros(conversa, sistema, esforco, ferramentas)) as fluxo:
            for pedaco in fluxo.text_stream:
                if parar():
                    interrompida = True
                    break
                yield pedaco
            final = fluxo.current_message_snapshot if interrompida else fluxo.get_final_message()
        if interrompida or parar():
            # paga o que já veio (a conta é aproximada: a saída só é contada no fim do envio)
            parcial = _montar(final)
            yield Resposta("", final.model, entrada_total + parcial.tokens_entrada,
                           saida_total + parcial.tokens_saida, gasto_total + parcial.custo_usd,
                           parada=True)
            return
        resposta = _montar(final)
        entrada_total += resposta.tokens_entrada
        saida_total += resposta.tokens_saida
        gasto_total += resposta.custo_usd
        if resposta.texto and not resposta.recusada:
            textos.append(resposta.texto)
        turno = {"role": "assistant", "content": para_historico(resposta.conteudo)}
        for bloco in final.content:                    # pesquisas na web: aparecem na conversa
            if bloco.type == "server_tool_use":
                gate.LEU_A_INTERNET.set()              # daqui em diante, agir pede o "sim" do Pedro
                pedido = bloco.input if isinstance(bloco.input, dict) else {}
                if bloco.name == "web_search":
                    yield Acao(f"🌐 pesquisou: {pedido.get('query', '')}")
                elif bloco.name == "web_fetch":
                    yield Acao(f"🌐 leu a página: {pedido.get('url', '')}")
        if final.stop_reason == "pause_turn":          # a API pausou uma pesquisa longa: continua
            novas.append(turno)
            conversa.append(turno)
            continue
        usos = [b for b in final.content if b.type == "tool_use"]
        if final.stop_reason != "tool_use" or not usos or executar is None:
            break
        resultados = []
        for uso in usos:
            resultado, frase = executar(uso.name, uso.input if isinstance(uso.input, dict) else {})
            yield Acao(frase)
            resultados.append({"type": "tool_result", "tool_use_id": uso.id, "content": resultado})
        novas += [turno, {"role": "user", "content": resultados}]
        conversa += novas[-2:]
        if parar():
            yield Resposta("", final.model, entrada_total, saida_total, gasto_total, parada=True)
            return
    else:
        # a Lid ficou usando ferramentas sem parar: encerra com um aviso, sem guardar a rodada
        yield Resposta("Me enrolei usando as ferramentas. Pode repetir o pedido?", final.model,
                       entrada_total, saida_total, gasto_total, recusada=True)
        return
    resposta.tokens_entrada, resposta.tokens_saida, resposta.custo_usd = entrada_total, saida_total, gasto_total
    if not resposta.recusada:
        resposta.texto = "\n".join(textos)
    resposta.novas = novas + [turno]
    yield resposta
