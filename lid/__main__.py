"""Comandos da Lid.

    uv run python -m lid chave         guarda a chave da API no cofre do sistema
    uv run python -m lid testar        faz uma chamada de teste ("diga oi")
    uv run python -m lid apagar-chave  remove a chave do cofre
"""
import getpass
import sys

import anthropic

from lid import cerebro, cofre


def cmd_chave() -> int:
    print("Cole a chave da Anthropic e aperte Enter.")
    print("(Por segurança, nada aparece na tela enquanto você cola. É normal.)")
    chave = getpass.getpass("Chave: ").strip()
    if not chave.startswith("sk-ant-"):
        print("Isso não parece uma chave da Anthropic (ela começa com sk-ant-). Nada foi guardado.")
        return 1
    cofre.guardar(chave)
    if not cofre.existe():
        print("Tentei guardar, mas não achei a chave no cofre depois. Me avise deste erro.")
        return 1
    print(f"Chave guardada no cofre do sistema (termina em ...{chave[-4:]}).")
    return 0


def cmd_testar() -> int:
    try:
        r = cerebro.pensar([{"role": "user", "content": "Diga oi para o Pedro em uma frase curta."}])
    except cofre.ChaveAusente as e:
        print(e)
        return 1
    except anthropic.AuthenticationError:
        print("A Anthropic recusou a chave (erro 401). Ela pode ter sido colada errada ou revogada.")
        print("Crie outra no painel e rode: uv run python -m lid chave")
        return 1
    except anthropic.PermissionDeniedError:
        print("A chave não tem permissão (erro 403). Confira o workspace da chave no painel.")
        return 1
    except anthropic.NotFoundError:
        print(f"O modelo {cerebro.MODELO} não foi encontrado (erro 404). Me avise para eu trocar.")
        return 1
    except anthropic.RateLimitError:
        print("Limite de uso atingido (erro 429). Espere um minuto e tente de novo.")
        return 1
    except anthropic.APIStatusError as e:
        if e.status_code == 402:
            print("Problema de pagamento (erro 402). Confira o cartão e os créditos no painel.")
        else:
            print(f"A Anthropic respondeu com erro {e.status_code}: {e.message}")
        return 1
    except anthropic.APIConnectionError:
        print("Não consegui falar com a Anthropic. Confira a internet e tente de novo.")
        return 1
    print(f"Lid: {r.texto}")
    print(f"(modelo {r.modelo} · {r.tokens_entrada} tokens de entrada, "
          f"{r.tokens_saida} de saída · custo ≈ US$ {r.custo_usd:.5f})")
    return 1 if r.recusada else 0


def cmd_apagar_chave() -> int:
    if not cofre.existe():
        print("Não há chave da Lid no cofre.")
        return 0
    cofre.apagar()
    print("Chave removida do cofre. Lembre de revogá-la também no painel da Anthropic.")
    return 0


COMANDOS = {"chave": cmd_chave, "testar": cmd_testar, "apagar-chave": cmd_apagar_chave}


def main() -> int:
    if len(sys.argv) != 2 or sys.argv[1] not in COMANDOS:
        print(__doc__)
        return 2
    try:
        return COMANDOS[sys.argv[1]]()
    except cofre.CofreIndisponivel as e:
        print(e)
        return 1


if __name__ == "__main__":
    sys.exit(main())
