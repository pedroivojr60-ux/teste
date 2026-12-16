"""Ferramentas que a Lid pode usar sozinha. Por enquanto, só as da memória.

A lista é sempre a mesma, na mesma ordem: mudar no meio da conversa quebra o cache.
"""
from lid import memoria

FERRAMENTAS = [
    {
        "name": "lembrar",
        "description": (
            "Guarda um fato curto e durável sobre o Pedro (gosto, pessoa, preferência, compromisso fixo). "
            "Use quando ele pedir para lembrar de algo, ou quando contar algo claramente duradouro. "
            "A chave é um rótulo curto em minúsculas, como 'restaurante favorito'. "
            "Se a ferramenta responder CONTRADIÇÃO, pergunte ao Pedro qual informação vale antes de "
            "chamar de novo com substituir=true. Nunca guarde senhas, chaves, documentos ou cartões; "
            "dados de saúde só se o Pedro pedir explicitamente."),
        "input_schema": {
            "type": "object",
            "properties": {
                "chave": {"type": "string", "description": "Rótulo curto, ex.: 'café favorito'."},
                "valor": {"type": "string", "description": "O fato, ex.: 'espresso sem açúcar'."},
                "substituir": {"type": "boolean",
                               "description": "true só depois de o Pedro confirmar que o novo valor vale."},
            },
            "required": ["chave", "valor"],
        },
        "eager_input_streaming": True,
    },
    {
        "name": "esquecer",
        "description": "Apaga um fato guardado, quando o Pedro pedir para esquecer. Use a chave exata da lista de fatos.",
        "input_schema": {
            "type": "object",
            "properties": {"chave": {"type": "string"}},
            "required": ["chave"],
        },
        "eager_input_streaming": True,
    },
    {
        "name": "buscar_memoria",
        "description": (
            "Procura palavras nas conversas antigas com o Pedro. Use quando ele perguntar sobre algo dito "
            "antes e os trechos da <memoria> não bastarem. Devolve trechos com a data."),
        "input_schema": {
            "type": "object",
            "properties": {"termos": {"type": "string", "description": "Palavras-chave, ex.: 'reunião dentista'."}},
            "required": ["termos"],
        },
        "eager_input_streaming": True,
    },
]


def _texto(entrada: dict, campo: str) -> str | None:
    valor = entrada.get(campo)
    return valor if isinstance(valor, str) and valor.strip() else None


def executar(nome: str, entrada: dict) -> tuple[str, str]:
    """Roda a ferramenta. Devolve (resultado para o modelo, frase para a tela)."""
    if nome == "lembrar":
        chave, valor = _texto(entrada, "chave"), _texto(entrada, "valor")
        if not chave or not valor:
            return "Erro: chave e valor precisam ser textos.", "⚠️ Tentei guardar um fato, mas veio incompleto."
        resultado = memoria.lembrar(chave, valor, substituir=entrada.get("substituir") is True)
        if resultado.startswith("CONTRADIÇÃO"):
            return resultado, f"🧠 Já tenho outra informação sobre '{chave.lower()}': vou te perguntar qual vale."
        if resultado.startswith("Não guardei"):
            return resultado, "🔒 Não guardei: parecia um dado sensível."
        return resultado, f"🧠 {resultado}"
    if nome == "esquecer":
        chave = _texto(entrada, "chave")
        if not chave:
            return "Erro: a chave precisa ser um texto.", "⚠️ Tentei esquecer um fato, mas veio incompleto."
        resultado = memoria.esquecer(chave)
        return resultado, f"🧹 {resultado}"
    if nome == "buscar_memoria":
        termos = _texto(entrada, "termos")
        if not termos:
            return "Erro: termos precisa ser um texto.", "⚠️ Tentei procurar na memória, mas veio incompleto."
        trechos = memoria.buscar(termos, limite=8)
        if not trechos:
            return "Nada encontrado nas conversas antigas.", f"🔎 Procurei '{termos}' na memória: nada encontrado."
        linhas = [f"- {memoria.data_curta(t['quando'])}, {'Pedro' if t['quem'] == 'voce' else 'Lid'}: {t['trecho']}"
                  for t in trechos]
        return "\n".join(linhas), f"🔎 Procurei '{termos}' na memória: {len(trechos)} trecho(s)."
    return f"Ferramenta desconhecida: {nome}", f"⚠️ Ferramenta desconhecida: {nome}"
