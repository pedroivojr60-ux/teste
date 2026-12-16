"""Ferramentas que a Lid pode usar. Todas passam pelo portão de risco (gate.py).

A lista é sempre a mesma, na mesma ordem: mudar no meio da conversa quebra o cache.
"""
from collections.abc import Callable

from lid import gate, maos, memoria
from lid.gate import Ferramenta, Risco

TIPOS = {"string": str, "boolean": bool}


def _esquema(campos: dict, obrigatorios: list[str]) -> dict:
    return {"type": "object", "properties": campos, "required": obrigatorios}


def _texto(descricao: str) -> dict:
    return {"type": "string", "description": descricao}


# ---------- memória ----------

def _lembrar(chave: str, valor: str, substituir: bool = False) -> str:
    return memoria.lembrar(chave, valor, substituir=substituir)


def _buscar(termos: str) -> str:
    trechos = memoria.buscar(termos, limite=8)
    if not trechos:
        return "Nada encontrado nas conversas antigas."
    return "\n".join(f"- {memoria.data_curta(t['quando'])}, {'Pedro' if t['quem'] == 'voce' else 'Lid'}: {t['trecho']}"
                     for t in trechos)


def _frase_esquecer(chave: str) -> str:
    atual = next((f["valor"] for f in memoria.fatos() if f["chave"] == chave.strip().lower()), None)
    return f"Esquecer o fato '{chave}'" + (f" (hoje: {atual})" if atual else "")


def _ver_registro(dia: str = "") -> str:
    eventos = gate.ler_registro(dia or None, limite=50)
    if not eventos:
        return "Nenhuma ação registrada nesse dia."
    return "\n".join(f"- {e['quando'][11:16]} [{e['risco']}] {e['acao']}: {e['resultado']}" for e in eventos)


REGISTRO: list[Ferramenta] = [
    Ferramenta(
        "lembrar", Risco.VERDE,
        "Guarda um fato curto e durável sobre o Pedro (gosto, pessoa, preferência, compromisso fixo). "
        "Use quando ele pedir para lembrar de algo, ou quando contar algo claramente duradouro. "
        "A chave é um rótulo curto em minúsculas, como 'restaurante favorito'. "
        "Se a ferramenta responder CONTRADIÇÃO, pergunte ao Pedro qual informação vale antes de "
        "chamar de novo com substituir=true. Nunca guarde senhas, chaves, documentos ou cartões; "
        "dados de saúde só se o Pedro pedir explicitamente.",
        _esquema({"chave": _texto("Rótulo curto, ex.: 'café favorito'."),
                  "valor": _texto("O fato, ex.: 'espresso sem açúcar'."),
                  "substituir": {"type": "boolean",
                                 "description": "true só depois de o Pedro confirmar que o novo valor vale."}},
                 ["chave", "valor"]),
        _lembrar, lambda chave, valor, substituir=False: f"Guardar na memória: {chave} = {valor}"),
    Ferramenta(
        "esquecer", Risco.AMARELO,
        "Apaga um fato guardado, quando o Pedro pedir para esquecer. Use a chave exata da lista de fatos. "
        "O Pedro confirma na tela antes.",
        _esquema({"chave": _texto("A chave exata do fato.")}, ["chave"]),
        memoria.esquecer, _frase_esquecer),
    Ferramenta(
        "buscar_memoria", Risco.VERDE,
        "Procura palavras nas conversas antigas com o Pedro. Use quando ele perguntar sobre algo dito "
        "antes e os trechos da <memoria> não bastarem. Devolve trechos com a data.",
        _esquema({"termos": _texto("Palavras-chave, ex.: 'reunião dentista'.")}, ["termos"]),
        _buscar, lambda termos: f"Procurar '{termos}' nas conversas antigas"),
    Ferramenta(
        "listar_pasta", Risco.VERDE,
        "Lista os arquivos e pastas de uma pasta permitida (nome, tamanho, data). Só lê. "
        "Sem 'subpasta', lista a pasta permitida principal. Fora das pastas permitidas, a leitura é recusada.",
        _esquema({"subpasta": _texto("Caminho dentro da pasta permitida, ou vazio.")}, []),
        maos.listar_pasta, lambda subpasta="": f"Listar a pasta {subpasta or 'permitida'}"),
    Ferramenta(
        "espaco_em_disco", Risco.VERDE,
        "Mostra o espaço livre no disco e o que mais ocupa espaço dentro de uma pasta permitida: "
        "maiores arquivos, maiores pastas e caches que o programa recria sozinho. Só mostra, nunca apaga.",
        _esquema({"subpasta": _texto("Caminho dentro da pasta permitida, ou vazio.")}, []),
        maos.espaco, lambda subpasta="": f"Ver o que ocupa espaço em {subpasta or 'pasta permitida'}"),
    Ferramenta(
        "programas_abertos", Risco.VERDE,
        "Lista os programas rodando no computador que mais usam memória.",
        _esquema({}, []), maos.programas_abertos, lambda: "Ver os programas abertos"),
    Ferramenta(
        "uso_do_computador", Risco.VERDE,
        "Mostra o uso de processador, memória, disco, bateria e há quanto tempo o computador está ligado.",
        _esquema({}, []), maos.uso_do_computador, lambda: "Ver o uso do computador"),
    Ferramenta(
        "ver_registro", Risco.VERDE,
        "Mostra o registro do que a Lid fez num dia (todas as ferramentas usadas, com hora e resultado). "
        "Use para responder 'o que você fez hoje?'.",
        _esquema({"dia": _texto("Data no formato AAAA-MM-DD, ou vazio para hoje.")}, []),
        _ver_registro, lambda dia="": f"Ver o registro de {dia or 'hoje'}"),
]

POR_NOME = {f.nome: f for f in REGISTRO}

FERRAMENTAS = [{"name": f.nome, "description": f.descricao, "input_schema": f.esquema,
                "eager_input_streaming": True} for f in REGISTRO]

# frases curtas para a tela, por ferramenta
ICONES = {"lembrar": "🧠", "esquecer": "🧹", "buscar_memoria": "🔎", "ver_registro": "📋"}


def validar(f: Ferramenta, entrada: dict) -> dict | str:
    """Confere a entrada com o esquema. Devolve os argumentos limpos ou uma mensagem de erro."""
    if not isinstance(entrada, dict):
        return "a entrada não é um objeto"
    campos = f.esquema["properties"]
    args = {}
    for nome, valor in entrada.items():
        if nome not in campos:
            continue
        tipo = TIPOS[campos[nome]["type"]]
        if not isinstance(valor, tipo):
            return f"'{nome}' precisa ser {campos[nome]['type']}"
        args[nome] = valor
    faltando = [n for n in f.esquema["required"] if not (isinstance(args.get(n), str) and args[n].strip())]
    if faltando:
        return "faltou: " + ", ".join(faltando)
    return args


def executar(nome: str, entrada: dict, confirmar: gate.Confirmar, sempre: set[str],
             limite_usd: float) -> tuple[str, str]:
    """Roda a ferramenta pelo portão. Devolve (resultado para o modelo, frase para a tela)."""
    f = POR_NOME.get(nome)
    if f is None:
        return f"Ferramenta desconhecida: {nome}", f"⚠️ Ferramenta desconhecida: {nome}"
    args = validar(f, entrada)
    if isinstance(args, str):
        return f"Erro: {args}.", f"⚠️ A Lid tentou usar '{nome}', mas o pedido veio incompleto."
    r = gate.rodar(f, args, confirmar, sempre, limite_usd)
    icone = ICONES.get(nome, "👀")
    if not r["ok"]:
        motivo = r["motivo"]
        if motivo == "a pessoa não confirmou":
            return "O Pedro não confirmou. Nada foi feito.", f"✋ Você não confirmou: {f.frase(**args)}."
        if motivo == "parado pela pessoa":
            return "Parado pelo Pedro.", "✋ Parado."
        return f"Não foi feito: {motivo}", f"⚠️ {f.frase(**args)}: não deu ({motivo})."
    saida = str(r["saida"])
    if nome == "lembrar":
        if saida.startswith("CONTRADIÇÃO"):
            return saida, f"🧠 Já tenho outra informação sobre '{args['chave'].lower()}': vou te perguntar qual vale."
        if saida.startswith("Não guardei"):
            return saida, "🔒 Não guardei: parecia um dado sensível."
        return saida, f"🧠 {saida}"
    if nome == "esquecer":
        return saida, f"🧹 {saida}"
    return saida, f"{icone} {f.frase(**args)}"


Executor = Callable[[str, dict], tuple[str, str]]
