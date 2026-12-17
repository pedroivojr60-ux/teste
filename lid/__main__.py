"""Comandos da Lid.

    uv run python -m lid chave         guarda a chave da API no cofre do sistema
    uv run python -m lid testar        faz uma chamada de teste ("diga oi")
    uv run python -m lid servidor      abre o chat da Lid no navegador (é o que o iniciar.bat faz)
    uv run python -m lid apagar-chave  remove a chave do cofre
    uv run python -m lid apagar-senha  apaga a senha da Lid (para criar outra na página)
    uv run python -m lid whatsapp      liga a Lid ao WhatsApp (número de teste da Meta)
    uv run python -m lid desligar-whatsapp  tira os segredos do WhatsApp do cofre
    uv run python -m lid atalho        cria o ícone da Lid e a tecla Ctrl+Alt+L para abrir
"""
import getpass
import sys

import anthropic

from lid import cerebro, cofre, erros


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
    except (cofre.ChaveAusente, anthropic.APIError) as e:
        print(erros.explicar(e))
        return 1
    print(f"Lid: {r.texto}")
    print(f"(modelo {r.modelo} · {r.tokens_entrada} tokens de entrada, "
          f"{r.tokens_saida} de saída · custo ≈ US$ {r.custo_usd:.5f})")
    return 1 if r.recusada else 0


def cmd_servidor() -> int:
    from lid import servidor
    return servidor.iniciar()


def cmd_apagar_chave() -> int:
    if not cofre.existe():
        print("Não há chave da Lid no cofre.")
        return 0
    cofre.apagar()
    print("Chave removida do cofre. Lembre de revogá-la também no painel da Anthropic.")
    return 0


def cmd_apagar_senha() -> int:
    from lid import senha
    if senha.apagar():
        print("Senha apagada. Na próxima vez que abrir a Lid, a página pede para criar uma nova.")
    else:
        print("A Lid ainda não tinha senha.")
    return 0


def cmd_whatsapp() -> int:
    from lid import whatsapp
    return whatsapp.configurar()


def cmd_desligar_whatsapp() -> int:
    from lid import whatsapp
    return whatsapp.desligar()


def cmd_atalho() -> int:
    from lid import atalho
    return atalho.criar()


COMANDOS = {"atalho": cmd_atalho, "whatsapp": cmd_whatsapp, "desligar-whatsapp": cmd_desligar_whatsapp,
            "chave": cmd_chave, "testar": cmd_testar, "servidor": cmd_servidor,
            "apagar-chave": cmd_apagar_chave, "apagar-senha": cmd_apagar_senha}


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
