"""Traduz os erros da API e do cofre em frases claras para o Pedro."""
import anthropic

from lid import cerebro, cofre


def explicar(erro: Exception) -> str:
    if isinstance(erro, (cofre.ChaveAusente, cofre.CofreIndisponivel)):
        return str(erro)
    if isinstance(erro, anthropic.AuthenticationError):
        return ("A Anthropic recusou a chave (erro 401). Ela pode ter sido colada errada ou revogada. "
                "Crie outra no painel e rode: uv run python -m lid chave")
    if isinstance(erro, anthropic.PermissionDeniedError):
        return "A chave não tem permissão (erro 403). Confira o workspace da chave no painel."
    if isinstance(erro, anthropic.NotFoundError):
        return f"O modelo {cerebro.MODELO} não foi encontrado (erro 404). Avise a Claude para trocar."
    if isinstance(erro, anthropic.RateLimitError):
        return "Limite de uso atingido (erro 429). Espere um minuto e tente de novo."
    if isinstance(erro, anthropic.APIStatusError):
        if erro.status_code == 402:
            return "Problema de pagamento (erro 402). Confira o cartão, os créditos e o limite de gasto no painel."
        if erro.status_code >= 500:
            return f"A Anthropic está com instabilidade (erro {erro.status_code}). Tente de novo daqui a pouco."
        return f"A Anthropic respondeu com erro {erro.status_code}: {erro.message}"
    if isinstance(erro, anthropic.APIConnectionError):
        return "Não consegui falar com a Anthropic. Confira a internet e tente de novo."
    raise erro
